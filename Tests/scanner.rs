// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

use super::*;
use std::os::unix::fs::symlink;
struct Fixture(PathBuf);
impl Fixture {
    fn new() -> Self {
        let path = std::env::temp_dir().canonicalize().unwrap().join(format!("cove-{}-{:?}",std::process::id(),std::thread::current().id()));
        fs::create_dir(&path).unwrap();
        Self(path)
    }
    fn put(&self,name:&str,bytes:&[u8]) -> PathBuf {
        let p=self.0.join(name);
        fs::create_dir_all(p.parent().unwrap()).unwrap();
        fs::write(&p,bytes).unwrap();
        p
    }
    fn collect(&self,min:u64) -> Vec<(u32,PathBuf,u64,u64,u64)> {
        let mut data=Vec::new();
        scan(&self.0,min,|k,p,b,s,g|{data.push((k,p.into(),b,s,g));true}).unwrap();
        data
    }
}
impl Drop for Fixture {
    fn drop(&mut self){ fs::remove_dir_all(&self.0).unwrap(); }
}

#[test]
fn groups_only_exact_duplicates() {
    let f=Fixture::new();
    let mut bytes=vec![66;1_100_100];
    f.put("one/a",&bytes); f.put("two/a",&bytes); f.put("copy",&bytes);
    bytes[1_100_099]=44;
    f.put("three/a",&bytes);
    f.put("empty",&[]); f.put("empty2",&[]);
    let d=f.collect(1);
    assert_eq!(d.iter().filter(|r|r.0==DUPLICATE).count(),3);
    assert!(d.iter().filter(|r|r.0==DUPLICATE).all(|r|r.4==1 && !r.1.ends_with("three/a")));
    assert_eq!(d.iter().filter(|r|r.0==LARGE).count(),4);
    assert!(!f.collect(0).iter().any(|r|r.0==DUPLICATE));
}
#[test]
fn protects_links_and_packages() {
    let f=Fixture::new();
    let a=f.put("a",&[1;50]);
    fs::hard_link(&a,f.0.join("hard")).unwrap();
    symlink(&f.0,f.0.join("cycle")).unwrap();
    f.put("Test.app/Contents/binary",&vec![42;1_000_005]);
    f.put(".git/objects/object",&[1;50]);
    let d=f.collect(1);
    let measured = ["a","Test.app/Contents/binary",".git/objects/object"].iter()
        .map(|name| fs::metadata(f.0.join(name)).unwrap().blocks()*512).sum::<u64>();
    assert_eq!(d.last().unwrap().2,measured);
    assert!(!d.iter().any(|r|matches!(r.0,LARGE|DUPLICATE)));
}
#[test]
fn cache_stamp_and_nested_caches() {
    let f=Fixture::new();
    let file=f.put("src/__pycache__/nested/__pycache__/test.pyc",b"abc");
    f.put("node_modules/.pytest_cache/x",b"1");
    f.put("project/target/test",b"2");
    let d=f.collect(0);
    let rows:Vec<_>=d.iter().filter(|r|r.0==CACHE).collect();
    assert_eq!(rows.len(),1);
    assert_eq!(d.iter().filter(|r|r.0==DEPENDENCY).count(),1);
    let p=CString::new(rows[0].1.to_str().unwrap()).unwrap();
    assert!(unsafe {cove_unchanged(p.as_ptr(),rows[0].3,true)});
    fs::write(file,b"new contents").unwrap();
    assert!(!unsafe {cove_unchanged(p.as_ptr(),rows[0].3,true)});
}
#[test]
fn rejects_changed_files() {
    let f=Fixture::new();
    let path=f.put("opaque",&vec![0;1_000_001]);
    let stamp=f.collect(0).into_iter().find(|r|r.0==LARGE).unwrap().3;
    let p=CString::new(path.to_str().unwrap()).unwrap();
    assert!(unsafe {cove_unchanged(p.as_ptr(),stamp,false)});
    fs::rename(&path,f.0.join("old")).unwrap();
    symlink(f.0.join("old"),path).unwrap();
    assert!(!unsafe {cove_unchanged(p.as_ptr(),stamp,false)});
}
#[test]
fn cancellable() {
    let f=Fixture::new();
    f.put("a",b"a"); f.put("b",b"a");
    assert_eq!(scan(&f.0,1,|k,_,_,_,_|k!=VERIFY).unwrap_err().kind(),io::ErrorKind::Interrupted);
}

#[test]
fn dependency_contents_are_inspection_only() {
    let f=Fixture::new();
    let a=f.put("node_modules/vendor/code.js",&vec![3;1_500_000]);
    f.put("node_modules/vendor/other.js",&vec![3;1_500_000]);
    f.put("__pycache__/nested/Important.app/data",&[7;50]);
    let d=f.collect(1);
    assert_eq!(d.iter().filter(|r|r.0==DEPENDENCY).count(),2);
    assert!(!d.iter().any(|r|matches!(r.0,LARGE|DUPLICATE|CACHE)));
    let mut found=false;
    scan(a.parent().unwrap(),1,|k,_,_,_,_| {found |= matches!(k,LARGE|DUPLICATE|CACHE); true}).unwrap();
    assert!(!found);
}

#[test]
fn sparse_image_is_not_charged_for_holes() {
    let f=Fixture::new();
    let image=f.put("Docker.raw",b"header");
    File::options().write(true).open(&image).unwrap().set_len(245_106_737_152).unwrap();
    let actual=fs::metadata(image).unwrap().blocks()*512;
    let d=f.collect(0);
    assert!(actual<LIMIT);
    assert_eq!(d.last().unwrap().2,actual);
    assert_eq!(d.iter().find(|r|r.0==FILE).unwrap().2,actual);
    assert!(!d.iter().any(|r|r.0==LARGE));
}

#[test]
fn identical_content_can_have_different_allocations() {
    let f=Fixture::new();
    let sparse=f.put("sparse",b"");
    File::options().write(true).open(&sparse).unwrap().set_len(2_000_000).unwrap();
    let dense=f.put("dense",&vec![0;2_000_000]);
    let d=f.collect(1_000_000);
    assert_eq!(d.iter().filter(|r|r.0==DUPLICATE).count(),2);
    for path in [dense,sparse] {
        let row=d.iter().find(|r|r.0==DUPLICATE && r.1==path).unwrap();
        assert_eq!(row.2,fs::metadata(path).unwrap().blocks()*512);
    }
}

#[test]
fn system_data_alias_is_not_an_independent_tree() {
    assert!(data_mirror(Path::new("/System/Volumes/Data")));
    assert!(!data_mirror(Path::new("/System/Volumes/Data/Users")));
    assert!(!data_mirror(Path::new("/Volumes/Example/System/Volumes/Data")));
}

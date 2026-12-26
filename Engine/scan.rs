// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

// Dependency-free macOS scanner. Only the Swift host can perform a Trash operation.
use std::{
    collections::{HashMap, HashSet},
    ffi::{c_char, c_void, CStr, CString},
    fs::{self, File, Metadata, OpenOptions},
    hash::{DefaultHasher, Hash, Hasher},
    io::{self, Read},
    os::unix::fs::{MetadataExt, OpenOptionsExt},
    path::{Path, PathBuf},
};

const PROGRESS: u32 = 0;
const FILE: u32 = 1;
const DIR: u32 = 2;
const LARGE: u32 = 3;
const DUPLICATE: u32 = 4;
const CACHE: u32 = 5;
const DEPENDENCY: u32 = 6;
const VERIFY: u32 = 7;
const SEALED: u32 = 8;
const LIMIT: u64 = 1_000_000;
type Sink = extern "C" fn(*mut c_void, u32, *const c_char, u64, u64, u64) -> bool;

// Darwin st_blocks uses 512-byte units, independent of the volume block size.
// st_size includes holes in sparse images. Use it only for content comparison.
fn allocated(meta: &Metadata) -> u64 {
    meta.blocks().saturating_mul(512)
}

fn data_mirror(path: &Path) -> bool {
    // Firmlinks expose the Data tree through /Users, /Applications, etc.
    // Do not enter the mirror while descending. Scanning Data directly is OK.
    path == Path::new("/System/Volumes/Data")
}

fn signature(path: &Path, m: &Metadata) -> u64 {
    let mut h = DefaultHasher::new();
    (path, m.dev(), m.ino(), m.mode(), m.len(), m.mtime(), m.mtime_nsec(),
     m.ctime(), m.ctime_nsec(), m.nlink()).hash(&mut h);
    h.finish()
}

fn protected(p: &Path) -> bool {
    matches!(p.file_name().and_then(|n| n.to_str()),
        Some(".git"|".Trash"|".Trashes"|".Spotlight-V100"|".fseventsd"|".DocumentRevisions-V100")) ||
    matches!(p.extension().and_then(|s| s.to_str()).unwrap_or("").to_ascii_lowercase().as_str(),
        "app"|"framework"|"bundle"|"plugin"|"photoslibrary"|"photolibrary"|"backupbundle"|"sparsebundle"|"xcodeproj"|"xcworkspace"|"library")
}
fn dev_folder(p: &Path) -> Option<u32> {
    let parent = p.parent()?;
    let name = parent.file_name().and_then(|s|s.to_str()).unwrap_or("");
    match p.file_name()?.to_str()? {
        "__pycache__"|".pytest_cache"|".ruff_cache"|".mypy_cache" => Some(CACHE),
        "cache" if name == ".next" => Some(CACHE),
        "DerivedData" if name == "Xcode" => Some(CACHE),
        "target" if parent.join("Cargo.toml").is_file() && p.join("CACHEDIR.TAG").is_file() => Some(CACHE),
        "node_modules" => Some(DEPENDENCY),
        ".build" if parent.join("Package.swift").is_file() => Some(DEPENDENCY),
        _ => None,
    }
}

#[derive(Clone)]
struct Candidate { path: PathBuf, stamp: u64, allocated: u64 }
impl Candidate {
    fn open(&self) -> io::Result<File> {
        // Darwin O_NOFOLLOW | O_NONBLOCK. Check the descriptor before reading.
        let f = OpenOptions::new().read(true).custom_flags(0x100 | 0x04).open(&self.path)?;
        self.check(&f)?;
        Ok(f)
    }
    fn check(&self, f: &File) -> io::Result<()> {
        let m = f.metadata()?;
        if !m.is_file() || signature(&self.path, &m) != self.stamp {
            return Err(io::Error::other("file changed"));
        }
        Ok(())
    }
}
struct Scan<F> {
    send: F, device: u64, minimum: u64, count: u64, bytes: u64, skipped: u64,
    visited: u64, directories: HashSet<u64>, links: HashSet<u64>, candidates: HashMap<u64,Vec<Candidate>>,
}
impl<F: FnMut(u32,&Path,u64,u64,u64)->bool> Scan<F> {
    fn emit(&mut self, kind:u32, path:&Path, size:u64, stamp:u64, group:u64) -> io::Result<()> {
        if !(self.send)(kind,path,size,stamp,group) {
            return Err(io::Error::new(io::ErrorKind::Interrupted,"cancelled"));
        }
        Ok(())
    }
    fn progress(&mut self, kind:u32) -> io::Result<()> {
        self.emit(kind,Path::new(""),self.bytes,self.count,self.skipped)
    }
    fn walk(&mut self, path:&Path, meta:&Metadata, depth:usize, sealed:bool, nested:bool) -> io::Result<(u64,u64)> {
        let before = self.bytes;
        let errors = self.skipped;
        let mut stamp = signature(path,meta);
        let category = if sealed || nested || depth == 0 { None } else { dev_folder(path) };
        let in_cache = nested || category.is_some() || (depth == 0 && dev_folder(path)==Some(CACHE));
        for item in fs::read_dir(path)? {
            self.visited += 1;
            if self.visited % 256 == 0 { self.progress(PROGRESS)?; }
            let Ok(item) = item else { self.skipped+=1; continue };
            let child = item.path();
            let Ok(m) = item.metadata() else { self.skipped+=1; continue };
            if m.dev()!=self.device || child.to_str().is_none() || depth > 400 {
                self.skipped+=1; continue;
            }
            // Device identity was checked above. The same directory can have
            // multiple paths even when its files have a single hard link.
            if m.is_dir() && (data_mirror(&child) || !self.directories.insert(m.ino())) {
                continue;
            }
            let mut key = signature(&child,&m);
            let mut size = 0;
            let protect_child = protected(&child);
            let blocked = sealed || protect_child;
            if protect_child && in_cache {
                // A cache containing a protected subtree must remain inspection-only.
                self.skipped += 1;
            }
            let kind;
            if m.is_dir() {
                match self.walk(&child,&m,depth+1,blocked,in_cache) {
                    Ok((s,k)) => { size=s; key=k; },
                    Err(e) if e.kind()==io::ErrorKind::Interrupted => return Err(e),
                    Err(_) => { self.skipped+=1; continue; }
                }
                kind = if blocked { SEALED } else { DIR };
            } else if m.is_file() {
                if m.nlink()==1 || self.links.insert(m.ino()) {
                    size=allocated(&m);
                    self.bytes = self.bytes.saturating_add(size);
                    self.count+=1;
                    if !blocked && !nested && category.is_none() && m.nlink()==1 && !item.file_name().as_encoded_bytes().starts_with(b"._") {
                        if size >= LIMIT { self.emit(LARGE,&child,size,key,0)?; }
                        if self.minimum>0 && m.len()>=self.minimum {
                            self.candidates.entry(m.len()).or_default().push(Candidate { path:child.clone(),stamp:key,allocated:size });
                        }
                    }
                }
                kind=FILE;
            } else {
                // Symbolic links and special files count toward a tree's stamp, never its size.
                stamp ^= key; continue;
            }
            stamp ^= key;
            if depth==0 { self.emit(kind,&child,size,key,0)?; }
        }
        let size=self.bytes-before;
        if let Some(k)=category {
            if size>0 { self.emit(if errors==self.skipped {k} else {DEPENDENCY},path,size,stamp,0)?; }
        }
        Ok((size,stamp))
    }

    // Cheap prefix bucketing, then compare all bytes. No hash is used as proof of equality.
    fn equal(&mut self,a:&Candidate,b:&Candidate,len:u64) -> io::Result<bool> {
        let (mut x,mut y)=(a.open()?,b.open()?);
        let (mut ax,mut by)=(vec![0;131072],vec![0;131072]);
        let mut remaining=len;
        while remaining>0 {
            self.progress(VERIFY)?;
            let n=remaining.min(ax.len() as u64) as usize;
            x.read_exact(&mut ax[..n])?; y.read_exact(&mut by[..n])?;
            if ax[..n]!=by[..n] { return Ok(false); }
            remaining-=n as u64;
        }
        a.check(&x)?; b.check(&y)?;
        Ok(true)
    }
    fn duplicates(&mut self) -> io::Result<()> {
        let mut id=0;
        self.progress(VERIFY)?;
        for (size, list) in std::mem::take(&mut self.candidates) {
            if list.len()<2 { continue; }
            let mut buckets:HashMap<u64,Vec<Candidate>>=HashMap::new();
            let mut buf=vec![0;size.min(65536) as usize];
            for f in list {
                self.progress(VERIFY)?;
                if f.open().and_then(|mut fd|fd.read_exact(&mut buf)).is_err() {
                    self.skipped+=1; continue;
                }
                let mut hash=DefaultHasher::new();
                hash.write(&buf);
                buckets.entry(hash.finish()).or_default().push(f);
            }
            for mut bucket in buckets.into_values().filter(|b|b.len()>1) {
                bucket.sort_by(|a,b|b.path.cmp(&a.path));
                while let Some(first)=bucket.pop() {
                    let mut others=Vec::new();
                    let mut found=false;
                    for next in bucket.drain(..) {
                        match self.equal(&first,&next,size) {
                            Ok(true) => {
                                if !found {
                                    found=true; id+=1;
                                    self.emit(DUPLICATE,&first.path,first.allocated,first.stamp,id)?;
                                }
                                self.emit(DUPLICATE,&next.path,next.allocated,next.stamp,id)?;
                            },
                            Ok(false) => others.push(next),
                            Err(e) if e.kind()==io::ErrorKind::Interrupted => return Err(e),
                            Err(_) => self.skipped+=1,
                        }
                    }
                    bucket=others;
                }
            }
        }
        self.progress(VERIFY)
    }
}
fn scan(root:&Path, minimum:u64, send:impl FnMut(u32,&Path,u64,u64,u64)->bool) -> io::Result<u64> {
    let m=fs::symlink_metadata(root)?;
    if !m.is_dir() || root.canonicalize()? != root { return Err(io::Error::other("invalid root")); }
    let mut s=Scan {send,device:m.dev(),minimum,count:0,bytes:0,skipped:0,visited:0,directories:HashSet::from([m.ino()]),links:HashSet::new(),candidates:HashMap::new()};
    s.progress(PROGRESS)?;
    let (_,key)=s.walk(root,&m,0,root.ancestors().any(|p| protected(p) || dev_folder(p).is_some()),false)?;
    s.progress(PROGRESS)?;
    if minimum>0 { s.duplicates()?; }
    Ok(key)
}

#[no_mangle]
pub unsafe extern "C" fn cove_scan(path:*const c_char, minimum:u64, context:*mut c_void, sink:Sink) -> i32 {
    let Ok(text)=CStr::from_ptr(path).to_str() else {return -1};
    match scan(Path::new(text),minimum,|kind,p,bytes,stamp,id| {
        let name=CString::new(p.as_os_str().as_encoded_bytes()).unwrap();
        sink(context,kind,name.as_ptr(),bytes,stamp,id)
    }) {
        Ok(_) => 0,
        Err(e) if e.kind()==io::ErrorKind::Interrupted => 1,
        Err(_) => -1,
    }
}

#[no_mangle]
pub unsafe extern "C" fn cove_unchanged(path:*const c_char, stamp:u64, directory:bool) -> bool {
    let Ok(text)=CStr::from_ptr(path).to_str() else {return false};
    let p=Path::new(text);
    if p.ancestors().any(protected) || p.canonicalize().as_deref().ok()!=Some(p) { return false; }
    if p.ancestors().skip(1).any(|dir| dev_folder(dir).is_some()) { return false; }
    if directory {
        dev_folder(p)==Some(CACHE) && scan(p,0,|k,_,_,_,errors| k!=PROGRESS || errors==0).ok()==Some(stamp)
    } else {
        fs::symlink_metadata(p).is_ok_and(|m|m.is_file() && m.nlink()==1 && signature(p,&m)==stamp)
    }
}

#[cfg(test)]
#[path = "../Tests/scanner.rs"]
mod tests;

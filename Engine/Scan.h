// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

#include <stdint.h>
#include <stdbool.h>

// Paths are borrowed for the duration of each call. Returning false cancels the scan.
typedef bool (*ScanSink)(void *, uint32_t kind, const char *path, uint64_t bytes, uint64_t stamp, uint64_t group);
int32_t cove_scan(const char *path, uint64_t duplicate_min, void *context, ScanSink sink);
bool cove_unchanged(const char *path, uint64_t stamp, bool directory);

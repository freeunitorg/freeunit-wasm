/* SPDX-License-Identifier: Apache-2.0 */

/*
 * Copyright (C) Andrew Clayton
 * Copyright (C) F5, Inc.
 */

pub const LUW_VERSION_MAJOR: i32 = 0;
pub const LUW_VERSION_MINOR: i32 = 6;
pub const LUW_VERSION_PATCH: i32 = 0;

pub const LUW_VERSION_NUMBER: i32 =
    (LUW_VERSION_MAJOR << 24) |
    (LUW_VERSION_MINOR << 16) |
    (LUW_VERSION_PATCH << 8);

pub const LUW_SRB_NONE:      u32 = luw_srb_flags_t::LUW_SRB_NONE as u32;
pub const LUW_SRB_APPEND:    u32 = luw_srb_flags_t::LUW_SRB_APPEND as u32;
pub const LUW_SRB_ALLOC:     u32 = luw_srb_flags_t::LUW_SRB_ALLOC as u32;
pub const LUW_SRB_FULL_SIZE: u32 = luw_srb_flags_t::LUW_SRB_FULL_SIZE as u32;

// The values from unit-wasm.h.  LUW_SRB_FULL_SIZE was once mapped to
// LUW_SRB_FLAGS_ALL (0x07) and nothing failed.
const _: () = assert!(LUW_SRB_NONE == 0x00);
const _: () = assert!(LUW_SRB_APPEND == 0x01);
const _: () = assert!(LUW_SRB_ALLOC == 0x02);
const _: () = assert!(LUW_SRB_FULL_SIZE == 0x04);

//! C ABI of the engine for D2O Studio. All `unsafe` of the bridge lives here.
//!
//! The contract is written in `include/d2o_engine.h`. In short: main thread
//! only, status codes instead of exceptions, no panic crosses the boundary.

use std::cell::RefCell;
use std::ffi::{CStr, CString, c_char, c_void};
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::Path;
use std::ptr::NonNull;

use engine_editor_api::{EditorSession, PointerButton, ViewportInput, ViewportSize};

pub const D2O_ABI_VERSION: u32 = 2;

#[repr(i32)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum D2OStatus {
    Ok = 0,
    NullArgument = 1,
    InvalidUtf8 = 2,
    InvalidArgument = 3,
    EngineError = 4,
    Panicked = 5,
    WrongThread = 6,
    SessionDead = 7,
}

/// Opaque to C. `inner` is dropped for good after a panic.
pub struct D2OSession {
    inner: Option<EditorSession>,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default, PartialEq)]
pub struct D2OStats {
    pub ticks: u64,
    pub fixed_ticks: u64,
    pub objects: u32,
    pub tick_ms_p50: f32,
    pub tick_ms_p95: f32,
    pub tick_ms_max: f32,
    pub viewport_attached: u32,
    pub viewport_width_px: u32,
    pub viewport_height_px: u32,
    /// Explicit padding, always 0.
    pub reserved: u32,
    pub scene_revision: u64,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default, PartialEq)]
pub struct D2OCameraState {
    pub pivot_x: f32,
    pub pivot_y: f32,
    pub pivot_z: f32,
    pub yaw: f32,
    pub pitch: f32,
    pub distance: f32,
}

thread_local! {
    static LAST_ERROR: RefCell<CString> = RefCell::new(CString::default());
}

fn fail(status: D2OStatus, message: impl Into<String>) -> i32 {
    let text = message.into().replace('\0', " ");
    LAST_ERROR.with(|slot| *slot.borrow_mut() = CString::new(text).unwrap_or_default());
    status as i32
}

fn succeed() -> i32 {
    LAST_ERROR.with(|slot| *slot.borrow_mut() = CString::default());
    D2OStatus::Ok as i32
}

#[cfg(target_os = "macos")]
fn on_main_thread() -> bool {
    unsafe extern "C" {
        safe fn pthread_main_np() -> std::ffi::c_int;
    }
    pthread_main_np() != 0
}

#[cfg(not(target_os = "macos"))]
fn on_main_thread() -> bool {
    true
}

fn panic_text(payload: Box<dyn std::any::Any + Send>) -> String {
    payload
        .downcast_ref::<&str>()
        .map(|text| (*text).to_owned())
        .or_else(|| payload.downcast_ref::<String>().cloned())
        .unwrap_or_else(|| "unknown panic".to_owned())
}

/// Reads a C string argument.
///
/// # Safety
/// `text` is null or points to a NUL-terminated string.
unsafe fn read_str<'a>(text: *const c_char, name: &str) -> Result<&'a str, i32> {
    if text.is_null() {
        return Err(fail(D2OStatus::NullArgument, format!("{name} is NULL")));
    }
    // SAFETY: checked non-null; NUL termination is the caller's contract.
    unsafe { CStr::from_ptr(text) }
        .to_str()
        .map_err(|_| fail(D2OStatus::InvalidUtf8, format!("{name} is not valid UTF-8")))
}

/// Runs `body` on a live session, turning errors and panics into status codes.
///
/// # Safety
/// `session` is null or a pointer returned by `d2o_session_create` and not yet destroyed.
unsafe fn with_session(
    session: *mut D2OSession,
    body: impl FnOnce(&mut EditorSession) -> Result<(), String>,
) -> i32 {
    if !on_main_thread() {
        return fail(
            D2OStatus::WrongThread,
            "call the engine from the main thread",
        );
    }
    // SAFETY: see the function contract.
    let Some(session) = (unsafe { session.as_mut() }) else {
        return fail(D2OStatus::NullArgument, "session is NULL");
    };
    let Some(inner) = session.inner.as_mut() else {
        return fail(
            D2OStatus::SessionDead,
            "the session stopped after an internal error; destroy it and create a new one",
        );
    };
    match catch_unwind(AssertUnwindSafe(|| body(inner))) {
        Ok(Ok(())) => succeed(),
        Ok(Err(message)) => fail(D2OStatus::EngineError, message),
        Err(payload) => {
            // The world may be half updated: never touch it again. Leaking it is
            // safer than running destructors on inconsistent state.
            std::mem::forget(session.inner.take());
            fail(
                D2OStatus::Panicked,
                format!("internal engine error: {}", panic_text(payload)),
            )
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn d2o_abi_version() -> u32 {
    D2O_ABI_VERSION
}

#[unsafe(no_mangle)]
pub extern "C" fn d2o_last_error_message() -> *const c_char {
    LAST_ERROR.with(|slot| slot.borrow().as_ptr())
}

/// # Safety
/// `project_root` is null or a NUL-terminated string; `out_session` is null or writable.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_session_create(
    project_root: *const c_char,
    out_session: *mut *mut D2OSession,
) -> i32 {
    if out_session.is_null() {
        return fail(D2OStatus::NullArgument, "out_session is NULL");
    }
    // SAFETY: checked non-null and writable per contract.
    unsafe { out_session.write(std::ptr::null_mut()) };
    if !on_main_thread() {
        return fail(
            D2OStatus::WrongThread,
            "call the engine from the main thread",
        );
    }
    // SAFETY: forwarded contract.
    let root = match unsafe { read_str(project_root, "project_root") } {
        Ok(root) => root,
        Err(status) => return status,
    };
    match catch_unwind(|| EditorSession::new(Path::new(root))) {
        Ok(Ok(session)) => {
            let boxed = Box::new(D2OSession {
                inner: Some(session),
            });
            // SAFETY: checked non-null and writable per contract.
            unsafe { out_session.write(Box::into_raw(boxed)) };
            succeed()
        }
        Ok(Err(message)) => fail(D2OStatus::EngineError, message),
        Err(payload) => fail(
            D2OStatus::Panicked,
            format!("internal engine error: {}", panic_text(payload)),
        ),
    }
}

/// # Safety
/// `session` is null or a pointer from `d2o_session_create`, not used again afterwards.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_session_destroy(session: *mut D2OSession) {
    if session.is_null() || !on_main_thread() {
        return;
    }
    // SAFETY: ownership comes back from the pointer handed out by create.
    let mut session = unsafe { Box::from_raw(session) };
    if let Some(mut inner) = session.inner.take()
        && catch_unwind(AssertUnwindSafe(|| {
            inner.detach_viewport();
            drop(inner);
        }))
        .is_err()
    {
        fail(D2OStatus::Panicked, "internal engine error while closing");
    }
}

/// # Safety
/// `session` as in [`with_session`]; `ns_view` is null or a live `NSView`
/// kept alive until detach returns.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_viewport_attach(
    session: *mut D2OSession,
    ns_view: *mut c_void,
    width_px: u32,
    height_px: u32,
    scale: f32,
) -> i32 {
    let Some(ns_view) = NonNull::new(ns_view) else {
        return fail(D2OStatus::NullArgument, "ns_view is NULL");
    };
    let size = ViewportSize {
        width_px,
        height_px,
        scale,
    };
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            // SAFETY: the caller guarantees a live NSView on the main thread.
            session.attach_viewport(ns_view, size)
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_viewport_resize(
    session: *mut D2OSession,
    width_px: u32,
    height_px: u32,
    scale: f32,
) -> i32 {
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.resize_viewport(ViewportSize {
                width_px,
                height_px,
                scale,
            })
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_viewport_detach(session: *mut D2OSession) -> i32 {
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.detach_viewport();
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_session_tick(session: *mut D2OSession) -> i32 {
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.tick();
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_input_pointer_moved(session: *mut D2OSession, x: f32, y: f32) -> i32 {
    if !(x.is_finite() && y.is_finite()) {
        return fail(
            D2OStatus::InvalidArgument,
            "pointer position must be finite",
        );
    }
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.push_input(ViewportInput::PointerMoved { x, y });
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_input_pointer_button(
    session: *mut D2OSession,
    button: u32,
    pressed: u32,
) -> i32 {
    let button = match button {
        0 => PointerButton::Primary,
        1 => PointerButton::Secondary,
        2 => PointerButton::Middle,
        other => {
            return fail(
                D2OStatus::InvalidArgument,
                format!("unknown pointer button {other}"),
            );
        }
    };
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.push_input(ViewportInput::PointerButton {
                button,
                pressed: pressed != 0,
            });
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_input_scroll(session: *mut D2OSession, dx: f32, dy: f32) -> i32 {
    if !(dx.is_finite() && dy.is_finite()) {
        return fail(D2OStatus::InvalidArgument, "scroll amount must be finite");
    }
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.push_input(ViewportInput::Scroll { dx, dy });
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`]; `out_stats` is null or writable.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_session_stats(
    session: *mut D2OSession,
    out_stats: *mut D2OStats,
) -> i32 {
    if out_stats.is_null() {
        return fail(D2OStatus::NullArgument, "out_stats is NULL");
    }
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            let stats = session.stats();
            // SAFETY: checked non-null and writable per contract.
            out_stats.write(D2OStats {
                ticks: stats.ticks,
                fixed_ticks: stats.fixed_ticks,
                objects: stats.objects,
                tick_ms_p50: stats.tick_ms_p50,
                tick_ms_p95: stats.tick_ms_p95,
                tick_ms_max: stats.tick_ms_max,
                viewport_attached: u32::from(stats.viewport_attached),
                viewport_width_px: stats.viewport_width_px,
                viewport_height_px: stats.viewport_height_px,
                reserved: 0,
                scene_revision: stats.scene_revision,
            });
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`]; `out_json` is null or writable.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_scene_snapshot_json(
    session: *mut D2OSession,
    out_json: *mut *mut c_char,
) -> i32 {
    if out_json.is_null() {
        return fail(D2OStatus::NullArgument, "out_json is NULL");
    }
    // SAFETY: checked non-null and writable per contract.
    unsafe { out_json.write(std::ptr::null_mut()) };
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            let json = session.scene_snapshot_json()?;
            let text = CString::new(json).map_err(|_| "the scene contains a NUL character")?;
            // SAFETY: checked non-null and writable per contract.
            out_json.write(text.into_raw());
            Ok(())
        })
    }
}

/// Frees a string returned by the engine. NULL is ignored.
///
/// # Safety
/// `text` is null or a pointer returned through an `out_json` argument, freed once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_string_free(text: *mut c_char) {
    if !text.is_null() {
        // SAFETY: the pointer comes from `CString::into_raw` per contract.
        drop(unsafe { CString::from_raw(text) });
    }
}

/// # Safety
/// `session` as in [`with_session`]; `out_state` is null or writable.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_camera_state(
    session: *mut D2OSession,
    out_state: *mut D2OCameraState,
) -> i32 {
    if out_state.is_null() {
        return fail(D2OStatus::NullArgument, "out_state is NULL");
    }
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            let camera = session
                .orbit_camera()
                .ok_or("the editor camera is missing")?;
            // SAFETY: checked non-null and writable per contract.
            out_state.write(D2OCameraState {
                pivot_x: camera.pivot.x,
                pivot_y: camera.pivot.y,
                pivot_z: camera.pivot.z,
                yaw: camera.yaw,
                pitch: camera.pitch,
                distance: camera.distance,
            });
            Ok(())
        })
    }
}

/// # Safety
/// `session` as in [`with_session`]; `png_path` is null or a NUL-terminated string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn d2o_viewport_screenshot(
    session: *mut D2OSession,
    png_path: *const c_char,
) -> i32 {
    // SAFETY: forwarded contract.
    let path = match unsafe { read_str(png_path, "png_path") } {
        Ok(path) => path,
        Err(status) => return status,
    };
    // SAFETY: forwarded contract.
    unsafe {
        with_session(session, |session| {
            session.request_screenshot(Path::new(path))
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const HEADER: &str = include_str!("../include/d2o_engine.h");

    fn last_error() -> String {
        // SAFETY: the pointer is valid until the next call on this thread.
        unsafe { CStr::from_ptr(d2o_last_error_message()) }
            .to_string_lossy()
            .into_owned()
    }

    #[test]
    fn header_declares_every_exported_function() {
        for name in [
            "d2o_abi_version",
            "d2o_last_error_message",
            "d2o_session_create",
            "d2o_session_destroy",
            "d2o_viewport_attach",
            "d2o_viewport_resize",
            "d2o_viewport_detach",
            "d2o_session_tick",
            "d2o_input_pointer_moved",
            "d2o_input_pointer_button",
            "d2o_input_scroll",
            "d2o_session_stats",
            "d2o_camera_state",
            "d2o_viewport_screenshot",
            "d2o_scene_snapshot_json",
            "d2o_string_free",
        ] {
            assert!(
                HEADER.contains(&format!("{name}(")),
                "{name} is missing from the header"
            );
        }
        // Every function exported by this file must be in the list above.
        let exported = include_str!("lib.rs")
            .matches("extern \"C\" fn d2o_")
            .count();
        assert_eq!(exported, 16, "update the header and this test together");
    }

    #[test]
    fn header_matches_version_and_status_codes() {
        assert!(HEADER.contains(&format!("#define D2O_ABI_VERSION {D2O_ABI_VERSION}u")));
        for (name, value) in [
            ("D2O_OK", D2OStatus::Ok),
            ("D2O_NULL_ARGUMENT", D2OStatus::NullArgument),
            ("D2O_INVALID_UTF8", D2OStatus::InvalidUtf8),
            ("D2O_INVALID_ARGUMENT", D2OStatus::InvalidArgument),
            ("D2O_ENGINE_ERROR", D2OStatus::EngineError),
            ("D2O_PANICKED", D2OStatus::Panicked),
            ("D2O_WRONG_THREAD", D2OStatus::WrongThread),
            ("D2O_SESSION_DEAD", D2OStatus::SessionDead),
        ] {
            assert!(
                HEADER.contains(&format!("{name} = {}", value as i32)),
                "{name} differs from the header"
            );
        }
        assert_eq!(std::mem::size_of::<D2OStats>(), 56);
        assert_eq!(std::mem::size_of::<D2OCameraState>(), 24);
    }

    #[test]
    fn null_arguments_are_reported_not_dereferenced() {
        // SAFETY: null pointers are part of the tested contract.
        unsafe {
            assert_eq!(
                d2o_session_create(c"/tmp".as_ptr(), std::ptr::null_mut()),
                D2OStatus::NullArgument as i32
            );
            assert_eq!(last_error(), "out_session is NULL");
            d2o_session_destroy(std::ptr::null_mut());
            assert_eq!(
                d2o_viewport_attach(std::ptr::null_mut(), std::ptr::null_mut(), 1, 1, 1.0),
                D2OStatus::NullArgument as i32
            );
            assert_eq!(
                d2o_session_stats(std::ptr::null_mut(), std::ptr::null_mut()),
                D2OStatus::NullArgument as i32
            );
            assert_eq!(
                d2o_input_pointer_button(std::ptr::null_mut(), 9, 1),
                D2OStatus::InvalidArgument as i32
            );
            assert_eq!(
                d2o_scene_snapshot_json(std::ptr::null_mut(), std::ptr::null_mut()),
                D2OStatus::NullArgument as i32
            );
            d2o_string_free(std::ptr::null_mut());
            assert_eq!(
                d2o_input_scroll(std::ptr::null_mut(), f32::NAN, 0.0),
                D2OStatus::InvalidArgument as i32
            );
        }
    }

    #[test]
    fn engine_calls_off_the_main_thread_are_refused() {
        // The test harness runs tests on worker threads.
        let mut session = std::ptr::null_mut();
        // SAFETY: valid arguments; the call must refuse before using them.
        let status = unsafe { d2o_session_create(c"/tmp".as_ptr(), &mut session) };
        if cfg!(target_os = "macos") {
            assert_eq!(status, D2OStatus::WrongThread as i32);
            assert!(session.is_null());
            assert_eq!(last_error(), "call the engine from the main thread");
        }
    }
}

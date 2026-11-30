//! Safe Rust API used by D2O Studio to drive the engine.
//!
//! The session owns a Bevy app with no window system of its own. The host
//! application gives it a native view to draw into and calls [`EditorSession::tick`]
//! once per display refresh, on the main thread. Nothing here knows about
//! Swift or AppKit beyond the opaque view pointer.

mod camera;
mod session;
mod viewport;

pub use camera::OrbitCamera;
pub use session::{EditorSession, SessionStats};
pub use viewport::{PointerButton, ViewportInput, ViewportSize};

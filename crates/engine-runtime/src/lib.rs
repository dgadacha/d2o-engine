//! Engine runtime: simulation loop, physics and script host.
//!
//! This crate never depends on the editor. The `player` binary and the editor
//! both build on it.

pub mod launch;
pub mod scripting;
pub mod simulation;
pub mod spike;

pub use launch::{LaunchOptions, SmokeOptions};
pub use scripting::{ScriptHost, ScriptingPlugin};
pub use simulation::{FIXED_HZ, MAX_CATCH_UP_TICKS, SimulationPlugin, SimulationStats};

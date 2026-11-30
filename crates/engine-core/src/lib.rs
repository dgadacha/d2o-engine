//! Project data shared by the runtime and the editor: scene files, typed
//! component data, validation and safe file writes.
//!
//! Nothing here depends on Bevy. Files on disk only hold stable UUIDs, never
//! ECS entities.

pub mod components;
pub mod io;
pub mod paths;
pub mod project;
pub mod scene;

pub use project::ProjectFile;
pub use scene::{SceneError, SceneFile, SceneObject};
pub use uuid::Uuid;

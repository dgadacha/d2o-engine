//! Native behaviors: gameplay components run by generic systems.
//!
//! A behavior is described in the catalog of `engine-core` (identifier,
//! properties, events, actions) and lives here as plain ECS data. Nothing
//! in this module knows a game or a template.

pub mod first_person;
pub mod health;
pub mod input;
pub mod motor;
pub mod world;

#[cfg(test)]
mod controller_tests;
#[cfg(test)]
mod tests;

use bevy::prelude::*;
use serde_json::{Map, Value, json};

use crate::scene::ObjectId;
pub use first_person::FirstPersonCamera;
pub use health::{DamageApplied, DamageRequest, Died, HealRequest, Healed, Health, ReviveRequest};
pub use input::{ActionMap, LookInput, MoveIntent, PlayerInput, PointerCapture};
pub use motor::{CharacterMotor, MotorSettings, PhysicsPose};
pub use world::{
    Checkpoint, EnteredKillZone, KillZone, ReachedCheckpoint, RespawnPoint, Respawned,
};

/// Adds the systems of every native behavior. The editing world does not
/// have it: behaviors only run while the game runs.
pub struct BehaviorsPlugin;

impl Plugin for BehaviorsPlugin {
    fn build(&self, app: &mut App) {
        app.add_plugins((
            health::HealthPlugin,
            input::InputPlugin,
            motor::MotorPlugin,
            first_person::FirstPersonPlugin,
            world::WorldPlugin,
        ));
    }
}

/// Values that only exist while the game runs, by object id then by
/// component name:
/// `{"<uuid>": {"Transform": {"position": [0, 1, 0]}, "Health": {"current": 80.0, "dead": false}}}`.
/// Every object has its current position; behaviors add their own state.
/// For the inspector during Play.
pub fn live_values(world: &mut World) -> Value {
    let mut objects = Map::new();
    let mut query = world.query::<(
        &ObjectId,
        &Transform,
        Option<&Health>,
        Option<&CharacterMotor>,
    )>();
    for (id, transform, health, motor) in query.iter(world) {
        let mut components = Map::new();
        components.insert(
            "Transform".into(),
            json!({"position": transform.translation.to_array()}),
        );
        if let Some(health) = health {
            components.insert(
                "Health".into(),
                json!({"current": health.current(), "dead": health.is_dead()}),
            );
        }
        if let Some(motor) = motor {
            // Under the name of the component the motor comes from.
            components.insert(
                motor.source.into(),
                json!({
                    "grounded": motor.is_grounded(),
                    "speed": (motor.ground_speed() * 100.0).round() / 100.0,
                    "crouched": motor.is_crouched(),
                }),
            );
        }
        objects.insert(id.0.to_string(), Value::Object(components));
    }
    Value::Object(objects)
}

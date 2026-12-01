//! Native behaviors: gameplay components run by generic systems.
//!
//! A behavior is described in the catalog of `engine-core` (identifier,
//! properties, events, actions) and lives here as plain ECS data. Nothing
//! in this module knows a game or a template.

pub mod aim;
pub mod bindings;
pub mod cameras;
pub mod combat;
pub mod death;
pub mod first_person;
pub mod follow;
pub mod gameplay;
pub mod health;
pub mod input;
pub mod motor;
pub mod world;

#[cfg(test)]
mod bindings_tests;
#[cfg(test)]
mod camera_tests;
#[cfg(test)]
mod combat_tests;
#[cfg(test)]
mod controller_tests;
#[cfg(test)]
mod follow_tests;
#[cfg(test)]
mod tests;
#[cfg(test)]
mod world_tests;

use bevy::prelude::*;
use serde_json::{Map, Value, json};

use crate::scene::ObjectId;
pub use aim::{AimController, PointerPosition};
pub use bindings::{ActionRequest, BehaviorEvent, BindingStats, Bindings};
pub use cameras::{ThirdPersonCamera, TopDownCamera};
pub use combat::{ContactDamage, Weapon};
pub use death::DeathAction;
pub use first_person::FirstPersonCamera;
pub use follow::FollowTarget;
pub use gameplay::{Collectible, GameTimer, Interactable, Score};
pub use health::{DamageApplied, DamageRequest, Died, HealRequest, Healed, Health, ReviveRequest};
pub use input::{ActionMap, LookInput, MoveIntent, PlayerInput, PointerCapture};
pub use motor::{CharacterMotor, MotorSettings, PhysicsPose};
pub use world::{
    Checkpoint, EnteredKillZone, KillZone, Layer, ReachedCheckpoint, RespawnPoint, Respawned,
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
            cameras::CamerasPlugin,
            aim::AimPlugin,
            bindings::BindingsPlugin,
            gameplay::GameplayPlugin,
            death::DeathPlugin,
            combat::CombatPlugin,
            follow::FollowPlugin,
            world::WorldPlugin,
        ))
        .add_systems(Update, cameras::want_pointer);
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
        Option<&AimController>,
        Option<&Score>,
        Option<&GameTimer>,
        Option<&Weapon>,
        Option<&FollowTarget>,
    )>();
    for (id, transform, health, motor, aim, score, timer, weapon, follow) in query.iter(world) {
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
        if let Some(score) = score {
            components.insert("Score".into(), json!({"value": score.value()}));
        }
        if let Some(timer) = timer {
            components.insert(
                "Timer".into(),
                json!({
                    "time": (timer.time() * 10.0).round() / 10.0,
                    "running": timer.is_running(),
                }),
            );
        }
        if let Some(follow) = follow {
            components.insert(
                "FollowTarget".into(),
                json!({"chasing": follow.is_chasing()}),
            );
        }
        if let Some(weapon) = weapon {
            // A weapon that never reloads has no ammo to show.
            let mut values = Map::new();
            if let Some(ammo) = weapon.ammo() {
                values.insert("ammo".into(), json!(ammo));
            }
            values.insert("reloading".into(), json!(weapon.is_reloading()));
            components.insert("Weapon".into(), Value::Object(values));
        }
        if let Some(aim) = world_aim(aim) {
            components.insert("AimController".into(), aim);
        }
        objects.insert(id.0.to_string(), Value::Object(components));
    }
    Value::Object(objects)
}

/// Where an Aim Controller faces, in degrees around the vertical: 0 faces
/// -Z, 90 faces -X, -90 faces +X.
fn world_aim(aim: Option<&AimController>) -> Option<Value> {
    aim.map(|aim| json!({"facing": (aim.yaw().to_degrees() * 10.0).round() / 10.0}))
}

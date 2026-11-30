//! Native behaviors: gameplay components run by generic systems.
//!
//! A behavior is described in the catalog of `engine-core` (identifier,
//! properties, events, actions) and lives here as plain ECS data. Nothing
//! in this module knows a game or a template.

pub mod health;

use bevy::prelude::*;
use serde_json::{Map, Value, json};

use crate::scene::ObjectId;
pub use health::{DamageApplied, DamageRequest, Died, HealRequest, Healed, Health, ReviveRequest};

/// Adds the systems of every native behavior. The editing world does not
/// have it: behaviors only run while the game runs.
pub struct BehaviorsPlugin;

impl Plugin for BehaviorsPlugin {
    fn build(&self, app: &mut App) {
        app.add_plugins(health::HealthPlugin);
    }
}

/// Values that only exist while the game runs, by object id then by
/// component name:
/// `{"<uuid>": {"Transform": {"position": [0, 1, 0]}, "Health": {"current": 80.0, "dead": false}}}`.
/// Every object has its current position; behaviors add their own state.
/// For the inspector during Play.
pub fn live_values(world: &mut World) -> Value {
    let mut objects = Map::new();
    let mut query = world.query::<(&ObjectId, &Transform, Option<&Health>)>();
    for (id, transform, health) in query.iter(world) {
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
        objects.insert(id.0.to_string(), Value::Object(components));
    }
    Value::Object(objects)
}

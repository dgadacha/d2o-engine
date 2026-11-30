//! Description of the built-in components: what they are for, their default
//! data and how each property is edited. The editor builds its inspector and
//! its Add Component list from this, so it never hard-codes a component.

use std::sync::OnceLock;

use serde::Serialize;
use serde_json::{Value, json};

use crate::components::{
    BodyKind, CameraData, CharacterMotorData, CheckpointData, ColliderData, ColliderShape,
    ComponentData, DirectionalLightData, ENABLED_KEY, FirstPersonCameraData, HealthData,
    KillZoneData, MeshRendererData, MeshSource, PlayerInputData, PrimitiveShape, RigidBodyData,
    TransformData, to_value,
};

/// Bumped when the shape of the catalog changes.
pub const CATALOG_VERSION: u32 = 4;

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ComponentInfo {
    /// Stable identifier, never reused for something else: `d2o.health`.
    pub id: &'static str,
    /// Version of the data of this component; a change comes with a migration.
    pub version: u32,
    /// Key of the component in the `components` table of an object.
    pub name: &'static str,
    pub title: &'static str,
    pub category: &'static str,
    pub description: &'static str,
    /// Data given to a new component.
    pub default: Value,
    /// Components added along with this one when missing.
    pub requires: Vec<&'static str>,
    /// Components that cannot be on the same object.
    pub conflicts: Vec<&'static str>,
    /// False for components every object has and keeps.
    pub removable: bool,
    /// A behavior can be switched off with `"enabled": false`.
    pub behavior: bool,
    /// Other words a user may search for.
    pub synonyms: Vec<&'static str>,
    pub fields: Vec<FieldInfo>,
    /// Values that only exist while the game runs, shown during Play.
    pub live: Vec<LiveInfo>,
    /// What the behavior announces while the game runs.
    pub events: Vec<SignalInfo>,
    /// What can be asked of the behavior while the game runs.
    pub actions: Vec<SignalInfo>,
}

/// A value of the running game, read-only in the inspector.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct LiveInfo {
    pub key: &'static str,
    pub label: &'static str,
    pub unit: &'static str,
}

/// An event or an action of a behavior, with a stable identifier.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct SignalInfo {
    pub id: &'static str,
    pub label: &'static str,
    pub description: &'static str,
    pub parameters: Vec<ParameterInfo>,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct ParameterInfo {
    pub name: &'static str,
    pub label: &'static str,
    /// `number` is the only kind so far.
    pub kind: &'static str,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FieldInfo {
    /// Where the value lives inside the component data.
    pub path: Vec<&'static str>,
    pub label: &'static str,
    #[serde(flatten)]
    pub kind: FieldKind,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(tag = "kind", rename_all = "camelCase")]
pub enum FieldKind {
    /// One number. `unit` is shown after it; `min` is the smallest accepted value.
    Number {
        unit: &'static str,
        #[serde(skip_serializing_if = "Option::is_none")]
        min: Option<f64>,
    },
    /// An angle stored in radians and edited in degrees.
    Angle,
    /// Three numbers edited as X, Y, Z.
    Vector3 {
        unit: &'static str,
    },
    /// Euler angles in degrees, backed by the quaternion of the transform.
    RotationDegrees,
    /// sRGB components from 0 to 1.
    Color {
        alpha: bool,
    },
    Bool,
    /// One of a few text values.
    Choice {
        options: Vec<ChoiceOption>,
    },
    /// A primitive shape or a model file: `{"primitive": …}` or `{"model": …}`.
    Mesh {
        primitives: Vec<ChoiceOption>,
    },
    /// Another object of the scene, stored as its id or `null`. A required
    /// reference must be set, and its object must exist, for the game to start.
    Object {
        required: bool,
    },
    /// One of several shapes, each with its own properties:
    /// `{"box": {"size": […]}}`.
    Variant {
        options: Vec<VariantOption>,
    },
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct ChoiceOption {
    pub value: &'static str,
    pub label: &'static str,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct VariantOption {
    pub key: &'static str,
    pub label: &'static str,
    /// Data of the variant when the user switches to it.
    pub default: Value,
    /// Paths are relative to the data of the variant.
    pub fields: Vec<FieldInfo>,
}

fn field(path: &[&'static str], label: &'static str, kind: FieldKind) -> FieldInfo {
    FieldInfo {
        path: path.to_vec(),
        label,
        kind,
    }
}

fn length(min: Option<f64>) -> FieldKind {
    FieldKind::Number { unit: "m", min }
}

fn choice(value: &'static str, label: &'static str) -> ChoiceOption {
    ChoiceOption { value, label }
}

fn build() -> Vec<ComponentInfo> {
    vec![
        ComponentInfo {
            id: "d2o.transform",
            version: 1,
            name: TransformData::NAME,
            title: "Transform",
            category: "General",
            description: "Position, rotation and scale relative to the parent.",
            default: to_value(&TransformData::default()),
            requires: vec![],
            conflicts: vec![],
            removable: false,
            behavior: false,
            synonyms: vec!["position", "rotation", "scale"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(&["position"], "Position", FieldKind::Vector3 { unit: "" }),
                field(
                    &[crate::commands::ROTATION_DEGREES],
                    "Rotation",
                    FieldKind::RotationDegrees,
                ),
                field(&["scale"], "Scale", FieldKind::Vector3 { unit: "" }),
            ],
        },
        ComponentInfo {
            id: "d2o.mesh_renderer",
            version: 1,
            name: MeshRendererData::NAME,
            title: "Mesh Renderer",
            category: "Rendering",
            description: "Draws a primitive shape or a 3D model.",
            default: to_value(&MeshRendererData {
                mesh: MeshSource::Primitive(PrimitiveShape::Cube),
                color: [0.8, 0.8, 0.8, 1.0],
            }),
            requires: vec![],
            conflicts: vec![],
            removable: true,
            behavior: false,
            synonyms: vec!["model", "shape", "cube", "sphere"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(
                    &["mesh"],
                    "Mesh",
                    FieldKind::Mesh {
                        primitives: vec![
                            choice("cube", "Cube"),
                            choice("sphere", "Sphere"),
                            choice("plane", "Plane"),
                            choice("capsule", "Capsule"),
                            choice("cylinder", "Cylinder"),
                        ],
                    },
                ),
                field(&["color"], "Color", FieldKind::Color { alpha: true }),
            ],
        },
        ComponentInfo {
            id: "d2o.camera",
            version: 1,
            name: CameraData::NAME,
            title: "Camera",
            category: "Rendering",
            description: "The point of view the game is drawn from.",
            default: to_value(&CameraData::default()),
            requires: vec![],
            conflicts: vec![],
            removable: true,
            behavior: false,
            synonyms: vec!["view", "lens"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(&["fovY"], "Field of View", FieldKind::Angle),
                field(&["near"], "Near", length(Some(0.001))),
                field(&["far"], "Far", length(Some(0.001))),
            ],
        },
        ComponentInfo {
            id: "d2o.directional_light",
            version: 1,
            name: DirectionalLightData::NAME,
            title: "Directional Light",
            category: "Rendering",
            description: "Light from one direction, like the sun.",
            default: to_value(&DirectionalLightData::default()),
            requires: vec![],
            conflicts: vec![],
            removable: true,
            behavior: false,
            synonyms: vec!["sun", "lamp"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(&["color"], "Color", FieldKind::Color { alpha: false }),
                field(
                    &["illuminance"],
                    "Illuminance",
                    FieldKind::Number {
                        unit: "lx",
                        min: Some(0.0),
                    },
                ),
                field(&["shadows"], "Shadows", FieldKind::Bool),
            ],
        },
        ComponentInfo {
            id: "d2o.collider",
            version: 1,
            name: ColliderData::NAME,
            title: "Collider",
            category: "Physics",
            description: "The shape other objects collide with.",
            default: to_value(&ColliderData {
                shape: ColliderShape::Box {
                    size: [1.0, 1.0, 1.0],
                },
                sensor: false,
            }),
            requires: vec![],
            conflicts: vec![],
            removable: true,
            behavior: false,
            synonyms: vec!["collision", "trigger", "hitbox"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(
                    &["shape"],
                    "Shape",
                    FieldKind::Variant {
                        options: vec![
                            VariantOption {
                                key: "box",
                                label: "Box",
                                default: json!({"size": [1.0, 1.0, 1.0]}),
                                fields: vec![field(
                                    &["size"],
                                    "Size",
                                    FieldKind::Vector3 { unit: "m" },
                                )],
                            },
                            VariantOption {
                                key: "sphere",
                                label: "Sphere",
                                default: json!({"radius": 0.5}),
                                fields: vec![field(&["radius"], "Radius", length(Some(0.001)))],
                            },
                            VariantOption {
                                key: "capsule",
                                label: "Capsule",
                                default: json!({"radius": 0.25, "height": 1.0}),
                                fields: vec![
                                    field(&["radius"], "Radius", length(Some(0.001))),
                                    field(&["height"], "Height", length(Some(0.001))),
                                ],
                            },
                        ],
                    },
                ),
                field(&["sensor"], "Sensor", FieldKind::Bool),
            ],
        },
        ComponentInfo {
            id: "d2o.rigid_body",
            version: 1,
            name: RigidBodyData::NAME,
            title: "Rigid Body",
            category: "Physics",
            description: "Lets physics move the object. Needs a collider.",
            default: to_value(&RigidBodyData {
                kind: BodyKind::Dynamic,
            }),
            requires: vec![ColliderData::NAME],
            conflicts: vec![CharacterMotorData::NAME],
            removable: true,
            behavior: false,
            synonyms: vec!["physics", "gravity", "mass"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![field(
                &["type"],
                "Body Type",
                FieldKind::Choice {
                    options: vec![
                        choice("dynamic", "Dynamic"),
                        choice("static", "Static"),
                        choice("kinematic", "Kinematic"),
                    ],
                },
            )],
        },
        ComponentInfo {
            id: "d2o.health",
            version: 1,
            name: HealthData::NAME,
            title: "Health",
            category: "Combat",
            description: "Hit points. The object dies once when they reach zero.",
            default: to_value(&HealthData::default()),
            requires: vec![],
            conflicts: vec![],
            removable: true,
            behavior: true,
            synonyms: vec!["hp", "life", "hit points", "damage"],
            live: vec![LiveInfo {
                key: "current",
                label: "Current",
                unit: "",
            }],
            events: vec![
                SignalInfo {
                    id: "damaged",
                    label: "On Damaged",
                    description: "Health went down.",
                    parameters: vec![amount()],
                },
                SignalInfo {
                    id: "healed",
                    label: "On Healed",
                    description: "Health went up.",
                    parameters: vec![amount()],
                },
                SignalInfo {
                    id: "died",
                    label: "On Died",
                    description: "Health reached zero. Sent once per life.",
                    parameters: vec![],
                },
            ],
            actions: vec![
                SignalInfo {
                    id: "damage",
                    label: "Damage",
                    description: "Removes health, unless the object is invulnerable.",
                    parameters: vec![amount()],
                },
                SignalInfo {
                    id: "heal",
                    label: "Heal",
                    description: "Adds health, up to the maximum.",
                    parameters: vec![amount()],
                },
                SignalInfo {
                    id: "kill",
                    label: "Kill",
                    description: "Sets health to zero.",
                    parameters: vec![],
                },
                SignalInfo {
                    id: "revive",
                    label: "Revive",
                    description: "Gives back the initial health and starts a new life.",
                    parameters: vec![],
                },
            ],
            fields: vec![
                field(
                    &["max"],
                    "Maximum",
                    FieldKind::Number {
                        unit: "",
                        min: Some(0.001),
                    },
                ),
                field(
                    &["initial"],
                    "Initial",
                    FieldKind::Number {
                        unit: "",
                        min: Some(0.001),
                    },
                ),
                field(
                    &["invulnerability"],
                    "Invulnerability",
                    FieldKind::Number {
                        unit: "s",
                        min: Some(0.0),
                    },
                ),
            ],
        },
        ComponentInfo {
            id: "d2o.character_motor",
            version: 1,
            name: CharacterMotorData::NAME,
            title: "Character Motor",
            category: "Movement",
            description: "Moves the object like a character: ground, slopes, steps, walls, gravity and jumps.",
            default: to_value(&CharacterMotorData::default()),
            requires: vec![ColliderData::NAME],
            conflicts: vec![RigidBodyData::NAME],
            removable: true,
            behavior: true,
            synonyms: vec!["controller", "walk", "run", "jump", "player", "movement"],
            live: vec![
                LiveInfo {
                    key: "grounded",
                    label: "On Ground",
                    unit: "",
                },
                LiveInfo {
                    key: "speed",
                    label: "Speed",
                    unit: " m/s",
                },
            ],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(&["speed"], "Speed", speed()),
                field(&["sprintSpeed"], "Sprint Speed", speed()),
                field(
                    &["acceleration"],
                    "Acceleration",
                    FieldKind::Number {
                        unit: "m/s²",
                        min: Some(0.001),
                    },
                ),
                field(
                    &["gravity"],
                    "Gravity",
                    FieldKind::Number {
                        unit: "m/s²",
                        min: Some(0.001),
                    },
                ),
                field(&["jumpSpeed"], "Jump Speed", speed()),
                field(&["stepHeight"], "Step Height", length(Some(0.0))),
                field(&["slopeLimit"], "Slope Limit", FieldKind::Angle),
            ],
        },
        ComponentInfo {
            id: "d2o.player_input",
            version: 1,
            name: PlayerInputData::NAME,
            title: "Player Input",
            category: "Movement",
            description: "Lets the player drive the Character Motor: move with W A S D or the arrows, Space to jump, Shift to sprint.",
            default: to_value(&PlayerInputData::default()),
            requires: vec![CharacterMotorData::NAME, ColliderData::NAME],
            conflicts: vec![],
            removable: true,
            behavior: true,
            synonyms: vec!["keyboard", "controls", "wasd", "zqsd"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![],
        },
        ComponentInfo {
            id: "d2o.first_person_camera",
            version: 1,
            name: FirstPersonCameraData::NAME,
            title: "First Person Camera",
            category: "Camera",
            description: "Puts the camera at the eyes of a target and turns it with the mouse. The target turns with the view.",
            default: to_value(&FirstPersonCameraData::default()),
            requires: vec![CameraData::NAME],
            conflicts: vec![],
            removable: true,
            behavior: true,
            synonyms: vec!["fps", "look", "mouse look", "view"],
            live: vec![],
            events: vec![],
            actions: vec![],
            fields: vec![
                field(&["target"], "Target", FieldKind::Object { required: true }),
                field(&["eyeHeight"], "Eye Height", length(Some(0.0))),
                field(
                    &["sensitivity"],
                    "Sensitivity",
                    FieldKind::Number {
                        unit: "",
                        min: Some(0.001),
                    },
                ),
                field(&["pitchLimit"], "Pitch Limit", FieldKind::Angle),
            ],
        },
        ComponentInfo {
            id: "d2o.kill_zone",
            version: 1,
            name: KillZoneData::NAME,
            title: "Kill Zone",
            category: "World",
            description: "A volume characters must not stay in. Entering it sends them back to their last checkpoint, or takes all their health. Its collider becomes a trigger.",
            default: to_value(&KillZoneData::default()),
            requires: vec![ColliderData::NAME],
            conflicts: vec![CharacterMotorData::NAME, CheckpointData::NAME],
            removable: true,
            behavior: true,
            synonyms: vec!["death", "pit", "void", "respawn", "fall", "out of bounds"],
            live: vec![],
            events: vec![SignalInfo {
                id: "entered",
                label: "On Entered",
                description: "A character entered the zone.",
                parameters: vec![],
            }],
            actions: vec![],
            fields: vec![field(
                &["mode"],
                "Mode",
                FieldKind::Choice {
                    options: vec![choice("respawn", "Respawn"), choice("kill", "Kill")],
                },
            )],
        },
        ComponentInfo {
            id: "d2o.checkpoint",
            version: 1,
            name: CheckpointData::NAME,
            title: "Checkpoint",
            category: "World",
            description: "A place a character comes back to. Entering its volume makes it the respawn point. Its collider becomes a trigger.",
            default: to_value(&CheckpointData::default()),
            requires: vec![ColliderData::NAME],
            conflicts: vec![CharacterMotorData::NAME, KillZoneData::NAME],
            removable: true,
            behavior: true,
            synonyms: vec!["spawn", "respawn", "save point", "start"],
            live: vec![],
            events: vec![SignalInfo {
                id: "reached",
                label: "On Reached",
                description: "A character made this its respawn point.",
                parameters: vec![],
            }],
            actions: vec![],
            fields: vec![],
        },
    ]
}

fn speed() -> FieldKind {
    FieldKind::Number {
        unit: "m/s",
        min: Some(0.0),
    }
}

fn amount() -> ParameterInfo {
    ParameterInfo {
        name: "amount",
        label: "Amount",
        kind: "number",
    }
}

/// Every built-in component, in the order the editor lists them.
pub fn components() -> &'static [ComponentInfo] {
    static CATALOG: OnceLock<Vec<ComponentInfo>> = OnceLock::new();
    CATALOG.get_or_init(build)
}

pub fn component(name: &str) -> Option<&'static ComponentInfo> {
    components().iter().find(|info| info.name == name)
}

/// The object references of a scene that cannot be followed: a required
/// one left empty, or one that names an object that is gone. In words, for
/// the user, with the object and the property to fix.
pub fn broken_references(scene: &crate::SceneFile) -> Vec<String> {
    let mut problems = Vec::new();
    for object in &scene.objects {
        for (name, data) in &object.components {
            let Some(info) = component(name) else {
                continue;
            };
            if !crate::components::is_enabled(data) || !scene.is_active_in_hierarchy(object.id) {
                continue;
            }
            for field in &info.fields {
                let FieldKind::Object { required } = field.kind else {
                    continue;
                };
                let value = field
                    .path
                    .iter()
                    .try_fold(data, |value, key| value.get(key));
                let id = value
                    .and_then(Value::as_str)
                    .and_then(|text| uuid::Uuid::parse_str(text).ok());
                match id {
                    None if required => problems.push(format!(
                        "{} of “{}” has no {}. Choose one in the inspector.",
                        info.title, object.name, field.label
                    )),
                    Some(id) if scene.object(id).is_none() => problems.push(format!(
                        "{} of “{}”: its {} was deleted. Choose another one in the inspector.",
                        info.title, object.name, field.label
                    )),
                    _ => {}
                }
            }
        }
    }
    problems
}

/// `{"version": 1, "components": […]}` for the editor.
pub fn to_json() -> String {
    json!({"version": CATALOG_VERSION, "components": components()}).to_string()
}

/// The data of a built-in component with every defaulted property written
/// out. Data that does not have the expected shape, and unknown components,
/// come back unchanged.
pub fn normalized(name: &str, value: &Value) -> Value {
    fn through<T: ComponentData>(value: &Value) -> Value {
        let Ok(data) = serde_json::from_value::<T>(value.clone()) else {
            return value.clone();
        };
        let mut written = to_value(&data);
        // The typed data does not know the on/off switch: carry it over.
        if let (Some(enabled), Value::Object(fields)) = (value.get(ENABLED_KEY), &mut written) {
            fields.insert(ENABLED_KEY.to_owned(), enabled.clone());
        }
        written
    }
    match name {
        HealthData::NAME => through::<HealthData>(value),
        CharacterMotorData::NAME => through::<CharacterMotorData>(value),
        PlayerInputData::NAME => through::<PlayerInputData>(value),
        FirstPersonCameraData::NAME => through::<FirstPersonCameraData>(value),
        KillZoneData::NAME => through::<KillZoneData>(value),
        CheckpointData::NAME => through::<CheckpointData>(value),
        TransformData::NAME => through::<TransformData>(value),
        MeshRendererData::NAME => through::<MeshRendererData>(value),
        CameraData::NAME => through::<CameraData>(value),
        DirectionalLightData::NAME => through::<DirectionalLightData>(value),
        ColliderData::NAME => through::<ColliderData>(value),
        RigidBodyData::NAME => through::<RigidBodyData>(value),
        _ => value.clone(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::components::validate_component;

    #[test]
    fn every_default_is_valid_data_of_its_component() {
        for info in components() {
            validate_component(info.name, &info.default)
                .unwrap_or_else(|error| panic!("{}: {error}", info.name));
            assert_eq!(
                normalized(info.name, &info.default),
                info.default,
                "{}",
                info.name
            );
        }
    }

    #[test]
    fn every_field_points_at_existing_data() {
        fn lookup<'a>(mut value: &'a Value, path: &[&str]) -> Option<&'a Value> {
            for key in path {
                value = value.get(key)?;
            }
            Some(value)
        }
        for info in components() {
            for field in &info.fields {
                if matches!(field.kind, FieldKind::RotationDegrees) {
                    continue; // backed by `rotation`
                }
                let value = lookup(&info.default, &field.path)
                    .unwrap_or_else(|| panic!("{}.{:?} is missing", info.name, field.path));
                if let FieldKind::Variant { options } = &field.kind {
                    for option in options {
                        let mut data = info.default.clone();
                        data[field.path[0]] = json!({option.key: option.default});
                        validate_component(info.name, &data).unwrap_or_else(|error| {
                            panic!("{} {}: {error}", info.name, option.key)
                        });
                        for inner in &option.fields {
                            assert!(lookup(&option.default, &inner.path).is_some());
                        }
                    }
                    assert!(value.is_object());
                }
            }
            for needed in &info.requires {
                assert!(component(needed).is_some(), "{needed}");
            }
        }
    }

    #[test]
    fn normalizing_writes_defaults_and_leaves_the_unknown_alone() {
        assert_eq!(
            normalized("Transform", &json!({"position": [1, 2, 3]})),
            json!({"position": [1.0, 2.0, 3.0], "rotation": [0.0, 0.0, 0.0, 1.0], "scale": [1.0, 1.0, 1.0]})
        );
        let odd = json!({"position": "nowhere"});
        assert_eq!(normalized("Transform", &odd), odd);
        assert_eq!(normalized("Mystery", &odd), odd);
    }

    #[test]
    fn normalizing_keeps_decimal_numbers_short() {
        // A save must not turn 0.1 into 0.10000000149011612.
        let text = normalized("Transform", &json!({"position": [0.1, -2.35, 1e-3]})).to_string();
        assert!(text.contains("[0.1,-2.35,0.001]"), "{text}");
        // What `to_value` works around:
        assert_ne!(json!(0.1_f32).to_string(), "0.1");
    }

    #[test]
    fn catalog_serializes_with_its_version() {
        let value: Value = serde_json::from_str(&to_json()).unwrap();
        assert_eq!(value["version"], CATALOG_VERSION);
        assert_eq!(value["components"][0]["name"], "Transform");
        assert_eq!(value["components"][0]["fields"][0]["kind"], "vector3");
        assert_eq!(value["components"][0]["removable"], false);
    }

    #[test]
    fn identifiers_are_stable_unique_and_namespaced() {
        let mut seen = std::collections::HashSet::new();
        for info in components() {
            assert!(info.id.starts_with("d2o."), "{}", info.id);
            assert!(info.version >= 1);
            assert!(seen.insert(info.id), "{} is used twice", info.id);
            for signal in info.events.iter().chain(&info.actions) {
                assert!(!signal.id.is_empty() && !signal.label.is_empty());
            }
        }
        assert_eq!(component("Health").unwrap().id, "d2o.health");
    }

    #[test]
    fn only_behaviors_declare_events_actions_and_live_values() {
        for info in components() {
            if !info.behavior {
                assert!(info.events.is_empty() && info.actions.is_empty() && info.live.is_empty());
            }
        }
        let health = component("Health").unwrap();
        assert!(health.behavior);
        assert!(health.events.iter().any(|event| event.id == "died"));
        assert!(health.actions.iter().any(|action| action.id == "damage"));
    }

    #[test]
    fn normalizing_keeps_the_enabled_switch() {
        let written = normalized("Health", &json!({"max": 50, "enabled": false}));
        assert_eq!(written["enabled"], false);
        assert_eq!(written["max"], 50.0);
        assert_eq!(written["initial"], 100.0);
        assert!(normalized("Health", &json!({})).get("enabled").is_none());
    }
}

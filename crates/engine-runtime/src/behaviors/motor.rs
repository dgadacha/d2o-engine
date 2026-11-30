//! Character Motor: moves an object like a character, through the physics
//! engine's character controller. It receives a [`MoveIntent`] and is the
//! only thing that moves the object: nothing pushes a character through a wall.
//!
//! The simulation runs 60 times a second and the picture can be drawn more
//! often. Between two steps the object is drawn where it would be in between
//! ([`sync_render_pose`]), so a camera that follows it does not stutter.

use bevy::prelude::*;
use bevy_rapier3d::prelude::*;
use engine_core::components::CharacterMotorData;

use super::input::MoveIntent;

/// Runtime state of the `CharacterMotor` component.
#[derive(Component, Debug, Clone, PartialEq)]
pub struct CharacterMotor {
    pub speed: f32,
    pub sprint_speed: f32,
    pub acceleration: f32,
    pub gravity: f32,
    pub jump_speed: f32,
    /// Speed on the ground plane (x, z) in m/s.
    horizontal: Vec2,
    /// Upward speed in m/s.
    vertical: f32,
    grounded: bool,
    /// What the last step asked of the controller, to compare with what it got.
    asked: Vec3,
    /// Speed on the ground plane really reached at the last step, in m/s.
    measured: f32,
}

impl CharacterMotor {
    pub fn new(data: &CharacterMotorData) -> Self {
        Self {
            speed: data.speed,
            sprint_speed: data.sprint_speed,
            acceleration: data.acceleration,
            gravity: data.gravity,
            jump_speed: data.jump_speed,
            horizontal: Vec2::ZERO,
            vertical: 0.0,
            grounded: false,
            asked: Vec3::ZERO,
            measured: 0.0,
        }
    }

    pub fn is_grounded(&self) -> bool {
        self.grounded
    }

    /// Speed on the ground plane really reached, in m/s. Zero against a wall.
    pub fn ground_speed(&self) -> f32 {
        self.measured
    }

    pub fn vertical_speed(&self) -> f32 {
        self.vertical
    }

    /// Stops the character where it is. Used when it is moved somewhere else.
    pub fn halt(&mut self) {
        self.horizontal = Vec2::ZERO;
        self.vertical = 0.0;
        self.asked = Vec3::ZERO;
        self.measured = 0.0;
    }
}

/// The components the physics engine needs to move a character.
pub fn controller_bundle(data: &CharacterMotorData) -> impl Bundle {
    (
        // The motor owns the body: a character is moved, never pushed around.
        RigidBody::KinematicPositionBased,
        KinematicCharacterController {
            up: Vec3::Y,
            offset: CharacterLength::Absolute(0.02),
            slide: true,
            autostep: (data.step_height > 0.0).then_some(CharacterAutostep {
                max_height: CharacterLength::Absolute(data.step_height),
                min_width: CharacterLength::Absolute(0.2),
                include_dynamic_bodies: false,
            }),
            max_slope_climb_angle: data.slope_limit,
            min_slope_slide_angle: data.slope_limit,
            snap_to_ground: Some(CharacterLength::Absolute(0.2)),
            // Triggers are crossed, not bumped into.
            filter_flags: QueryFilterFlags::EXCLUDE_SENSORS,
            apply_impulse_to_dynamic_bodies: true,
            ..default()
        },
        // A kinematic body meeting a fixed trigger is reported too.
        ActiveCollisionTypes::default() | ActiveCollisionTypes::KINEMATIC_STATIC,
        ActiveEvents::COLLISION_EVENTS,
        MoveIntent::default(),
        PhysicsPose::default(),
    )
}

/// Where the simulation put the object at the last two steps.
#[derive(Component, Debug, Clone, Copy, Default, PartialEq)]
pub struct PhysicsPose {
    previous: Vec3,
    current: Vec3,
    known: bool,
}

impl PhysicsPose {
    /// Forgets the past after a teleport: no gliding from the old place.
    pub fn reset(&mut self, position: Vec3) {
        self.previous = position;
        self.current = position;
        self.known = true;
    }
}

pub struct MotorPlugin;

impl Plugin for MotorPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(FixedFirst, restore_physics_pose)
            .add_systems(
                FixedUpdate,
                (read_controller_output, drive_motors)
                    .chain()
                    .before(PhysicsSet::SyncBackend),
            )
            .add_systems(FixedLast, record_physics_pose)
            // After the fixed steps of this frame, before anything draws or follows.
            .add_systems(
                RunFixedMainLoop,
                sync_render_pose.in_set(RunFixedMainLoopSystems::AfterFixedMainLoop),
            );
    }
}

/// Before a step: put the object back exactly where the simulation left it.
fn restore_physics_pose(mut poses: Query<(&PhysicsPose, &mut Transform)>) {
    for (pose, mut transform) in &mut poses {
        if pose.known {
            transform.translation = pose.current;
        }
    }
}

fn record_physics_pose(mut poses: Query<(&mut PhysicsPose, &Transform)>) {
    for (mut pose, transform) in &mut poses {
        pose.previous = if pose.known {
            pose.current
        } else {
            transform.translation
        };
        pose.current = transform.translation;
        pose.known = true;
    }
}

/// Between two steps: draw the object part of the way.
fn sync_render_pose(time: Res<Time<Fixed>>, mut poses: Query<(&PhysicsPose, &mut Transform)>) {
    let fraction = time.overstep_fraction();
    for (pose, mut transform) in &mut poses {
        if pose.known {
            transform.translation = pose.previous.lerp(pose.current, fraction);
        }
    }
}

/// What the controller did with the last request: is the character on the
/// ground, did a wall or a ceiling stop it.
fn read_controller_output(
    time: Res<Time>,
    mut motors: Query<(&mut CharacterMotor, &KinematicCharacterControllerOutput)>,
) {
    let delta = time.delta_secs();
    if delta <= 0.0 {
        return;
    }
    for (mut motor, output) in &mut motors {
        motor.grounded = output.grounded;
        let moved = output.effective_translation;
        // The speed really reached: a wall brings it to zero. The speed asked
        // for is kept, because a character must keep pushing to get over the
        // edge of a step.
        motor.measured = Vec2::new(moved.x, moved.z).length() / delta;
        // Head against a ceiling: stop rising.
        if motor.vertical > 0.0 && moved.y < motor.asked.y * 0.5 {
            motor.vertical = 0.0;
        }
        if output.grounded && motor.vertical < 0.0 {
            motor.vertical = 0.0;
        }
    }
}

fn drive_motors(
    time: Res<Time>,
    mut motors: Query<(
        &mut CharacterMotor,
        &mut MoveIntent,
        &mut KinematicCharacterController,
    )>,
) {
    let delta = time.delta_secs();
    for (mut motor, mut intent, mut controller) in &mut motors {
        let top = if intent.sprint {
            motor.sprint_speed
        } else {
            motor.speed
        };
        let wanted = intent.direction.clamp_length_max(1.0) * top;
        let step = motor.acceleration * delta;
        let gap = wanted - motor.horizontal;
        motor.horizontal = if gap.length() <= step {
            wanted
        } else {
            motor.horizontal + gap.normalize() * step
        };

        if motor.grounded && intent.jump_buffer > 0.0 && motor.jump_speed > 0.0 {
            motor.vertical = motor.jump_speed;
            motor.grounded = false;
            intent.jump_buffer = 0.0;
        } else {
            motor.vertical -= motor.gravity * delta;
        }
        // On the ground the controller's own snapping keeps contact on slopes
        // and steps. Pushing down as well made it lose a whole step of
        // movement now and then, a stutter the player could feel.
        let vertical = if motor.grounded && motor.vertical <= 0.0 {
            0.0
        } else {
            motor.vertical
        };
        motor.asked = Vec3::new(motor.horizontal.x, vertical, motor.horizontal.y) * delta;
        controller.translation = Some(motor.asked);
    }
}

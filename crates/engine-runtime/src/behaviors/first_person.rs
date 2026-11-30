//! First Person Camera: the camera sits at the eyes of a target and turns
//! with the mouse. The target turns with the view, so that "forward" is
//! where the player looks.

use bevy::prelude::*;
use engine_core::components::FirstPersonCameraData;

use super::input::{LookInput, PointerCapture};
use super::motor::CharacterMotor;

/// Radians turned per point of mouse movement at sensitivity 1.
const RADIANS_PER_POINT: f32 = 0.0025;

/// Runtime state of the `FirstPersonCamera` component.
#[derive(Component, Debug, Clone, PartialEq)]
pub struct FirstPersonCamera {
    pub target: Option<Entity>,
    /// Height of the eyes above the origin of the target.
    pub eye_offset: f32,
    pub sensitivity: f32,
    pub pitch_limit: f32,
    yaw: f32,
    pitch: f32,
}

impl FirstPersonCamera {
    /// `feet_below_origin` is how far the feet of the target are under its
    /// origin: half the height of its collider. The eye height of the data
    /// is measured from the feet.
    pub fn new(
        data: &FirstPersonCameraData,
        target: Option<Entity>,
        feet_below_origin: f32,
        yaw: f32,
    ) -> Self {
        Self {
            target,
            eye_offset: data.eye_height - feet_below_origin,
            sensitivity: data.sensitivity,
            pitch_limit: data.pitch_limit,
            yaw,
            pitch: 0.0,
        }
    }

    pub fn yaw(&self) -> f32 {
        self.yaw
    }

    pub fn pitch(&self) -> f32 {
        self.pitch
    }

    /// Turns the view by a mouse movement in points. Moving right turns
    /// right; moving up looks up. No roll, and the pitch stays in its limit.
    pub fn turn(&mut self, points: Vec2) {
        self.yaw -= points.x * RADIANS_PER_POINT * self.sensitivity;
        self.pitch = (self.pitch - points.y * RADIANS_PER_POINT * self.sensitivity)
            .clamp(-self.pitch_limit, self.pitch_limit);
        // Keep the angle small whatever the number of turns.
        self.yaw = (self.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU)
            - std::f32::consts::PI;
    }
}

pub struct FirstPersonPlugin;

impl Plugin for FirstPersonPlugin {
    fn build(&self, app: &mut App) {
        // Update: after the character was placed for this frame, before the
        // transforms are sent to the renderer.
        app.add_systems(Update, follow_first_person);
    }
}

#[allow(clippy::type_complexity)]
fn follow_first_person(
    look: Res<LookInput>,
    mut capture: ResMut<PointerCapture>,
    mut cameras: Query<(&mut FirstPersonCamera, &mut Transform, &Camera), Without<CharacterMotor>>,
    mut targets: Query<&mut Transform, With<CharacterMotor>>,
    plain_targets: Query<&GlobalTransform, Without<CharacterMotor>>,
) {
    let mut wanted = false;
    for (mut view, mut transform, camera) in &mut cameras {
        if !camera.is_active {
            continue;
        }
        wanted = true;
        view.turn(look.0);
        transform.rotation = Quat::from_euler(EulerRot::YXZ, view.yaw, view.pitch, 0.0);
        let Some(target) = view.target else {
            continue;
        };
        if let Ok(mut body) = targets.get_mut(target) {
            // The character faces where the player looks, upright.
            body.rotation = Quat::from_rotation_y(view.yaw);
            transform.translation = body.translation + Vec3::Y * view.eye_offset;
        } else if let Ok(place) = plain_targets.get(target) {
            transform.translation = place.translation() + Vec3::Y * view.eye_offset;
        }
    }
    if capture.wanted != wanted {
        capture.wanted = wanted;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn camera() -> FirstPersonCamera {
        FirstPersonCamera::new(&FirstPersonCameraData::default(), None, 0.9, 0.0)
    }

    #[test]
    fn eye_height_is_measured_from_the_feet() {
        // Eyes at 1.65 m, feet 0.9 m under the origin: 0.75 m above the origin.
        assert!((camera().eye_offset - 0.75).abs() < 1e-6);
    }

    #[test]
    fn mouse_right_turns_right_and_mouse_up_looks_up() {
        let mut view = camera();
        view.turn(Vec2::new(100.0, -40.0));
        assert!(view.yaw() < 0.0, "turning right is a negative yaw around Y");
        assert!(
            view.pitch() > 0.0,
            "the mouse moving up (negative y) looks up"
        );
        let forward = Quat::from_euler(EulerRot::YXZ, view.yaw(), view.pitch(), 0.0) * Vec3::NEG_Z;
        assert!(forward.x > 0.0 && forward.y > 0.0);
    }

    #[test]
    fn pitch_stops_at_its_limit_and_yaw_wraps() {
        let mut view = camera();
        view.turn(Vec2::new(0.0, -100_000.0));
        assert!((view.pitch() - view.pitch_limit).abs() < 1e-6);
        view.turn(Vec2::new(0.0, 200_000.0));
        assert!((view.pitch() + view.pitch_limit).abs() < 1e-6);
        view.turn(Vec2::new(1_000_000.0, 0.0));
        assert!(view.yaw().abs() <= std::f32::consts::PI + 1e-4);
    }

    #[test]
    fn sensitivity_scales_the_turn() {
        let mut slow = camera();
        let mut fast = camera();
        fast.sensitivity = 2.0;
        slow.turn(Vec2::new(10.0, 0.0));
        fast.turn(Vec2::new(10.0, 0.0));
        assert!((fast.yaw() - 2.0 * slow.yaw()).abs() < 1e-6);
    }
}

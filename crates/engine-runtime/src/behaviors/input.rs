//! Player actions and the move intent they produce.
//!
//! Gameplay never reads a key by its letter. It reads actions (move, jump,
//! sprint) bound to physical key positions, so W A S D on a US keyboard and
//! Z Q S D on a French one are the same four keys. The keys come from Bevy's
//! input resources, which the window fills in the player and Studio fills
//! through the engine interface.

use bevy::input::ButtonState;
use bevy::input::keyboard::{Key, KeyboardFocusLost, KeyboardInput, NativeKey};
use bevy::input::mouse::{AccumulatedMouseMotion, MouseMotion};
use bevy::prelude::*;
use bevy::window::{CursorGrabMode, CursorOptions, PrimaryWindow};

/// Which physical keys trigger each action. The defaults are not yet
/// editable from Studio.
#[derive(Resource, Debug, Clone, PartialEq)]
pub struct ActionMap {
    pub forward: Vec<KeyCode>,
    pub backward: Vec<KeyCode>,
    pub left: Vec<KeyCode>,
    pub right: Vec<KeyCode>,
    pub jump: Vec<KeyCode>,
    pub sprint: Vec<KeyCode>,
}

impl Default for ActionMap {
    fn default() -> Self {
        Self {
            forward: vec![KeyCode::KeyW, KeyCode::ArrowUp],
            backward: vec![KeyCode::KeyS, KeyCode::ArrowDown],
            left: vec![KeyCode::KeyA, KeyCode::ArrowLeft],
            right: vec![KeyCode::KeyD, KeyCode::ArrowRight],
            jump: vec![KeyCode::Space],
            sprint: vec![KeyCode::ShiftLeft, KeyCode::ShiftRight],
        }
    }
}

/// What a character is asked to do. Player Input writes it; later an AI
/// behavior will too. The Character Motor is the only one that moves the object.
#[derive(Component, Debug, Clone, Copy, Default, PartialEq)]
pub struct MoveIntent {
    /// Direction on the ground in world space (x, z), length at most 1.
    pub direction: Vec2,
    pub sprint: bool,
    /// Seconds a jump request stays valid. A press made between two physics
    /// steps is kept until a step can use it.
    pub jump_buffer: f32,
}

/// How long a jump press waits for the character to be able to jump.
pub const JUMP_BUFFER_SECONDS: f32 = 0.15;

/// Marks an object driven by the player.
#[derive(Component, Debug, Clone, Copy, Default)]
pub struct PlayerInput;

/// The view moved this frame, in mouse points. Cameras turn with it.
#[derive(Resource, Debug, Clone, Copy, Default, PartialEq)]
pub struct LookInput(pub Vec2);

/// Whether the game wants the pointer hidden and locked. A camera asks for
/// it; the window, or Studio, grants it.
#[derive(Resource, Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct PointerCapture {
    /// A behavior needs relative mouse movement.
    pub wanted: bool,
    /// The host hides the pointer and sends relative movement. Look input is
    /// ignored while this is false, so moving the mouse over the window
    /// does not turn the view.
    pub granted: bool,
}

/// For a game that owns its window (the exported player): hides and locks
/// the pointer when a behavior wants it. Escape gives the pointer back; a
/// click in the window takes it again. Studio does this itself, on its side.
pub struct WindowPointerPlugin;

impl Plugin for WindowPointerPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(Update, capture_window_pointer);
    }
}

fn capture_window_pointer(
    mut capture: ResMut<PointerCapture>,
    keys: Option<Res<ButtonInput<KeyCode>>>,
    buttons: Option<Res<ButtonInput<MouseButton>>>,
    mut released_by_user: Local<bool>,
    mut windows: Query<&mut CursorOptions, With<PrimaryWindow>>,
) {
    if keys.is_some_and(|keys| keys.just_pressed(KeyCode::Escape)) {
        *released_by_user = true;
    }
    if buttons.is_some_and(|buttons| buttons.just_pressed(MouseButton::Left)) {
        *released_by_user = false;
    }
    let granted = capture.wanted && !*released_by_user;
    if capture.granted != granted {
        capture.granted = granted;
    }
    for mut cursor in &mut windows {
        let (mode, visible) = if granted {
            (CursorGrabMode::Locked, false)
        } else {
            (CursorGrabMode::None, true)
        };
        if cursor.grab_mode != mode || cursor.visible != visible {
            cursor.grab_mode = mode;
            cursor.visible = visible;
        }
    }
}

pub struct InputPlugin;

impl Plugin for InputPlugin {
    fn build(&self, app: &mut App) {
        app.init_resource::<ActionMap>()
            .init_resource::<LookInput>()
            .init_resource::<PointerCapture>()
            .add_systems(PreUpdate, read_look.after(bevy::input::InputSystems))
            // Before the physics steps of the frame, so that a key pressed
            // now is used now.
            .add_systems(
                RunFixedMainLoop,
                read_player_input.in_set(RunFixedMainLoopSystems::BeforeFixedMainLoop),
            );
    }
}

fn read_look(
    motion: Option<Res<AccumulatedMouseMotion>>,
    capture: Res<PointerCapture>,
    mut look: ResMut<LookInput>,
) {
    look.0 = match motion {
        Some(motion) if capture.granted => motion.delta,
        _ => Vec2::ZERO,
    };
}

/// Tells the game a key went down or up, by its physical position. This is
/// what a window does for the player; Studio and the tests call it.
pub fn send_key(world: &mut World, key_code: KeyCode, pressed: bool, window: Entity) {
    world.write_message(KeyboardInput {
        key_code,
        logical_key: Key::Unidentified(NativeKey::Unidentified),
        state: if pressed {
            ButtonState::Pressed
        } else {
            ButtonState::Released
        },
        text: None,
        repeat: false,
        window,
    });
}

/// Tells the game the mouse moved by this many points.
pub fn send_mouse_motion(world: &mut World, delta: Vec2) {
    world.write_message(MouseMotion { delta });
}

/// Tells the game it lost the keyboard: every key is released, so that none
/// stays stuck down.
pub fn release_all_keys(world: &mut World) {
    world.write_message(KeyboardFocusLost);
    for mut intent in world.query::<&mut MoveIntent>().iter_mut(world) {
        *intent = MoveIntent::default();
    }
}

/// Direction asked by the keys, as (right, forward), each from -1 to 1.
pub fn move_axes(map: &ActionMap, keys: &ButtonInput<KeyCode>) -> Vec2 {
    let axis = |positive: &[KeyCode], negative: &[KeyCode]| {
        f32::from(u8::from(keys.any_pressed(positive.iter().copied())))
            - f32::from(u8::from(keys.any_pressed(negative.iter().copied())))
    };
    Vec2::new(
        axis(&map.right, &map.left),
        axis(&map.forward, &map.backward),
    )
}

/// Turns the keys into a direction relative to where the active camera
/// looks, flattened on the ground. Diagonals are not faster.
fn read_player_input(
    time: Res<Time>,
    map: Res<ActionMap>,
    keys: Option<Res<ButtonInput<KeyCode>>>,
    cameras: Query<(&Camera, &GlobalTransform)>,
    mut players: Query<&mut MoveIntent, With<PlayerInput>>,
) {
    let Some(keys) = keys else {
        return;
    };
    let axes = move_axes(&map, &keys);
    let (forward, right) = cameras
        .iter()
        .find(|(camera, _)| camera.is_active)
        .map_or((Vec2::NEG_Y, Vec2::X), |(_, transform)| {
            ground_basis(transform.forward().as_vec3(), transform.up().as_vec3())
        });
    let direction = (right * axes.x + forward * axes.y).clamp_length_max(1.0);
    let jump = keys.any_just_pressed(map.jump.iter().copied());
    let sprint = keys.any_pressed(map.sprint.iter().copied());
    for mut intent in &mut players {
        intent.direction = direction;
        intent.sprint = sprint;
        if jump {
            intent.jump_buffer = JUMP_BUFFER_SECONDS;
        } else if intent.jump_buffer > 0.0 {
            intent.jump_buffer = (intent.jump_buffer - time.delta_secs()).max(0.0);
        }
    }
}

/// Forward and right of a view on the ground plane, as (x, z) unit vectors.
/// Looking straight down, the top of the screen is forward.
pub fn ground_basis(view_forward: Vec3, view_up: Vec3) -> (Vec2, Vec2) {
    let mut forward = Vec2::new(view_forward.x, view_forward.z);
    if forward.length_squared() < 1e-4 {
        forward = Vec2::new(view_up.x, view_up.z);
    }
    let forward = forward.normalize_or(Vec2::NEG_Y);
    // Right-handed, Y up: right = forward turned a quarter turn clockwise seen from above.
    (forward, Vec2::new(-forward.y, forward.x))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn keys(pressed: &[KeyCode]) -> ButtonInput<KeyCode> {
        let mut input = ButtonInput::default();
        for key in pressed {
            input.press(*key);
        }
        input
    }

    #[test]
    fn opposite_keys_cancel_and_arrows_work_like_letters() {
        let map = ActionMap::default();
        assert_eq!(
            move_axes(&map, &keys(&[KeyCode::KeyW])),
            Vec2::new(0.0, 1.0)
        );
        assert_eq!(
            move_axes(&map, &keys(&[KeyCode::ArrowUp, KeyCode::KeyD])),
            Vec2::new(1.0, 1.0)
        );
        assert_eq!(
            move_axes(&map, &keys(&[KeyCode::KeyA, KeyCode::KeyD])),
            Vec2::ZERO
        );
        assert_eq!(
            move_axes(&map, &keys(&[KeyCode::KeyW, KeyCode::ArrowUp])),
            Vec2::new(0.0, 1.0)
        );
    }

    #[test]
    fn ground_basis_follows_the_view() {
        // Looking along -Z (Bevy's default): forward is -Z, right is +X.
        let (forward, right) = ground_basis(Vec3::NEG_Z, Vec3::Y);
        assert!(
            forward.distance(Vec2::new(0.0, -1.0)) < 1e-5
                && right.distance(Vec2::new(1.0, 0.0)) < 1e-5
        );
        // Looking along +X: right is +Z.
        let (forward, right) = ground_basis(Vec3::X, Vec3::Y);
        assert!(
            forward.distance(Vec2::new(1.0, 0.0)) < 1e-5
                && right.distance(Vec2::new(0.0, 1.0)) < 1e-5
        );
        // Looking straight down with the top of the screen toward -Z.
        let (forward, _) = ground_basis(Vec3::NEG_Y, Vec3::NEG_Z);
        assert!(forward.distance(Vec2::new(0.0, -1.0)) < 1e-5);
        // A tilted view still gives unit vectors on the ground.
        let (forward, right) = ground_basis(Vec3::new(0.3, -0.8, -0.5).normalize(), Vec3::Y);
        assert!((forward.length() - 1.0).abs() < 1e-5 && forward.dot(right).abs() < 1e-5);
    }
}

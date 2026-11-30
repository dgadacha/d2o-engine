//! M0 spike scene. Temporary: it is replaced by scene files loaded from the
//! project at M1 and must not grow.
//!
//! Shows, in one window: a primitive cube falling under Rapier, a GLB model
//! loaded from the project, a JS function driving that model every frame and
//! a runaway script being interrupted.

use std::path::PathBuf;
use std::time::Instant;

use bevy::prelude::*;
use bevy::render::view::screenshot::{Screenshot, save_to_disk};
use bevy_rapier3d::prelude::*;
use engine_scripting::ScriptError;

use crate::launch::{LaunchOptions, SmokeOptions};
use crate::scripting::ScriptHost;
use crate::simulation::SimulationStats;

const BODY_START: Vec3 = Vec3::new(0.0, 4.0, 0.0);
const MODEL_PATH: &str = "models/gem.glb";
const SCRIPT_PATH: &str = "scripts/spike.js";
const RUNAWAY_SOURCE: &str = "while (true) {}";

/// Project folder of the running app.
#[derive(Resource, Debug, Clone)]
pub struct ProjectRoot(pub PathBuf);

/// Live state of the spike, read by the editor panel and by the smoke run.
#[derive(Resource, Debug, Default, Clone)]
pub struct SpikeStatus {
    pub body_height: f32,
    pub model_loaded: bool,
    /// Last value returned by the script's `spin` function.
    pub script_value: Option<f64>,
    /// Set when the script failed; the script is then disabled.
    pub script_error: Option<String>,
    /// Outcome of the last runaway-script run and how long it took, in ms.
    pub runaway: Option<(String, f32)>,
    pub runaway_was_interrupted: bool,
    pub script_logs: Vec<String>,
}

/// Actions asked by the UI or by the smoke run, consumed next frame.
#[derive(Resource, Debug, Default)]
pub struct SpikeRequests {
    pub run_runaway_script: bool,
    pub reset_body: bool,
}

#[derive(Component)]
struct SpikeBody;

#[derive(Component)]
struct SpikeModel;

#[derive(Resource)]
struct SpikeModelHandle(Handle<WorldAsset>);

pub struct SpikePlugin {
    pub options: LaunchOptions,
}

impl Plugin for SpikePlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(ProjectRoot(self.options.project_root.clone()))
            .init_resource::<SpikeStatus>()
            .init_resource::<SpikeRequests>()
            .add_systems(Startup, (spawn_scene, load_script))
            .add_systems(
                Update,
                (handle_requests, drive_model_from_script, refresh_status).chain(),
            );
        if let Some(smoke) = &self.options.smoke {
            app.insert_resource(smoke.clone())
                .add_systems(Last, run_smoke);
        }
    }
}

fn spawn_scene(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
    asset_server: Res<AssetServer>,
) {
    commands.spawn((
        Name::new("Camera"),
        Camera3d::default(),
        Transform::from_xyz(4.5, 3.5, 7.5).looking_at(Vec3::new(-0.5, 1.0, 0.0), Vec3::Y),
    ));
    commands.spawn((
        Name::new("Sun"),
        DirectionalLight {
            shadow_maps_enabled: true,
            ..default()
        },
        Transform::from_xyz(4.0, 8.0, 3.0).looking_at(Vec3::ZERO, Vec3::Y),
    ));

    // Rapier cuboids take half extents: this collider is 20 x 0.2 x 20 m, top face at y = 0.
    commands.spawn((
        Name::new("Ground"),
        Mesh3d(meshes.add(Cuboid::new(20.0, 0.2, 20.0))),
        MeshMaterial3d(materials.add(Color::srgb(0.35, 0.55, 0.35))),
        Transform::from_xyz(0.0, -0.1, 0.0),
        Collider::cuboid(10.0, 0.1, 10.0),
    ));
    commands.spawn((
        Name::new("Cube"),
        SpikeBody,
        Mesh3d(meshes.add(Cuboid::new(1.0, 1.0, 1.0))),
        MeshMaterial3d(materials.add(Color::srgb(0.9, 0.45, 0.2))),
        Transform::from_translation(BODY_START),
        RigidBody::Dynamic,
        Collider::cuboid(0.5, 0.5, 0.5),
        Velocity::zero(),
    ));

    let model = asset_server.load(GltfAssetLabel::Scene(0).from_asset(MODEL_PATH));
    commands.insert_resource(SpikeModelHandle(model.clone()));
    commands.spawn((
        Name::new("Gem (GLB)"),
        SpikeModel,
        WorldAssetRoot(model),
        Transform::from_xyz(-2.5, 1.2, 0.0),
    ));
}

fn load_script(
    host: Option<NonSend<ScriptHost>>,
    root: Res<ProjectRoot>,
    mut status: ResMut<SpikeStatus>,
) {
    let Some(host) = host else {
        status.script_error = Some("scripting is disabled".into());
        return;
    };
    let path = root.0.join(SCRIPT_PATH);
    let result = std::fs::read_to_string(&path)
        .map_err(|error| format!("cannot read {}: {error}", path.display()))
        .and_then(|source| host.vm.eval(&source).map_err(|error| error.to_string()));
    if let Err(message) = result {
        error!("{message}");
        status.script_error = Some(message);
    }
    status.script_logs.extend(host.vm.take_logs());
}

fn handle_requests(
    host: Option<NonSend<ScriptHost>>,
    mut requests: ResMut<SpikeRequests>,
    mut status: ResMut<SpikeStatus>,
    mut body: Query<(&mut Transform, &mut Velocity), With<SpikeBody>>,
) {
    if std::mem::take(&mut requests.reset_body) {
        for (mut transform, mut velocity) in &mut body {
            *transform = Transform::from_translation(BODY_START);
            *velocity = Velocity::zero();
        }
    }

    if std::mem::take(&mut requests.run_runaway_script) {
        let Some(host) = host else {
            status.runaway = Some(("scripting is disabled".into(), 0.0));
            return;
        };
        let started = Instant::now();
        let outcome = host.vm.eval(RUNAWAY_SOURCE);
        let elapsed_ms = started.elapsed().as_secs_f32() * 1000.0;
        status.runaway_was_interrupted = matches!(outcome, Err(ScriptError::Timeout { .. }));
        let text = match outcome {
            Ok(value) => format!("returned {value}"),
            Err(error) => error.to_string(),
        };
        info!("runaway script: {text} ({elapsed_ms:.1} ms)");
        status.runaway = Some((text, elapsed_ms));
    }
}

fn drive_model_from_script(
    host: Option<NonSend<ScriptHost>>,
    time: Res<Time>,
    mut status: ResMut<SpikeStatus>,
    mut models: Query<&mut Transform, With<SpikeModel>>,
) {
    let Some(host) = host else { return };
    if status.script_error.is_some() {
        return; // a failing script stays disabled until the scene restarts
    }
    match host.vm.call_number("spin", f64::from(time.elapsed_secs())) {
        Ok(angle) => {
            status.script_value = Some(angle);
            for mut transform in &mut models {
                transform.rotation = Quat::from_rotation_y(angle as f32);
            }
        }
        Err(error) => {
            error!("spike script disabled: {error}");
            status.script_error = Some(error.to_string());
        }
    }
    status.script_logs.extend(host.vm.take_logs());
}

fn refresh_status(
    mut status: ResMut<SpikeStatus>,
    body: Query<&Transform, With<SpikeBody>>,
    model: Res<SpikeModelHandle>,
    asset_server: Res<AssetServer>,
) {
    if let Ok(transform) = body.single() {
        status.body_height = transform.translation.y;
    }
    status.model_loaded = asset_server.is_loaded_with_dependencies(&model.0);
}

/// Smoke run: trigger the runaway script early, save a frame near the end,
/// then check the scene and exit with a failing code if a check fails.
fn run_smoke(
    mut commands: Commands,
    smoke: Res<SmokeOptions>,
    status: Res<SpikeStatus>,
    stats: Res<SimulationStats>,
    mut requests: ResMut<SpikeRequests>,
    mut frame: Local<u32>,
    mut exit: MessageWriter<AppExit>,
) {
    *frame += 1;
    if *frame == 10 {
        requests.run_runaway_script = true;
    }
    if *frame == smoke.frames - 20
        && let Some(path) = &smoke.screenshot
    {
        commands
            .spawn(Screenshot::primary_window())
            .observe(save_to_disk(path.clone()));
    }
    if *frame < smoke.frames {
        return;
    }

    let checks = [
        (
            "cube fell and rests on the ground",
            (status.body_height - 0.5).abs() < 0.05,
        ),
        ("GLB model loaded", status.model_loaded),
        (
            "script drives the model",
            status.script_value.is_some() && status.script_error.is_none(),
        ),
        ("runaway script interrupted", status.runaway_was_interrupted),
        ("fixed simulation ran", stats.fixed_ticks > 0),
    ];
    println!(
        "SMOKE frames={} fixed_ticks={} overruns={} body_y={:.3} script_value={:?} runaway={:?} logs={:?}",
        *frame,
        stats.fixed_ticks,
        stats.overruns,
        status.body_height,
        status.script_value,
        status.runaway,
        status.script_logs
    );
    let mut failed = false;
    for (name, passed) in checks {
        println!("SMOKE {} {name}", if passed { "PASS" } else { "FAIL" });
        failed |= !passed;
    }
    exit.write(if failed {
        AppExit::error()
    } else {
        AppExit::Success
    });
}

//! Editor shell. For now: the project's main scene, a read-only scene tree
//! and diagnostics. Editing arrives with the next M1 steps.

use bevy::diagnostic::{DiagnosticsStore, FrameTimeDiagnosticsPlugin};
use bevy::prelude::*;
use bevy_egui::{EguiContexts, EguiPlugin, EguiPrimaryContextPass, egui};
use engine_runtime::{LaunchOptions, ObjectId, RuntimePlugin, SceneState, SimulationStats};

fn main() -> AppExit {
    let options = LaunchOptions::from_env_or_exit();
    App::new()
        .add_plugins(options.default_plugins("D2O Engine"))
        .add_plugins((
            FrameTimeDiagnosticsPlugin::default(),
            EguiPlugin::default(),
            RuntimePlugin { options },
        ))
        .add_systems(EguiPrimaryContextPass, scene_panel)
        .run()
}

fn scene_panel(
    mut contexts: EguiContexts,
    diagnostics: Res<DiagnosticsStore>,
    stats: Res<SimulationStats>,
    state: Option<Res<SceneState>>,
    roots: Query<Entity, (With<ObjectId>, Without<ChildOf>)>,
    objects: Query<(&Name, &Visibility, Option<&Children>), With<ObjectId>>,
) -> Result {
    let fps = diagnostics
        .get(&FrameTimeDiagnosticsPlugin::FPS)
        .and_then(|fps| fps.smoothed());

    egui::Window::new("Scene")
        .default_pos([16.0, 16.0])
        .default_width(240.0)
        .show(contexts.ctx_mut()?, |ui| {
            match state.as_deref() {
                Some(SceneState::Loaded { name, objects }) => {
                    ui.strong(format!("{name} ({objects} objects)"));
                }
                Some(SceneState::Failed(message)) => {
                    ui.colored_label(egui::Color32::LIGHT_RED, "Scene failed to load");
                    ui.label(message);
                }
                None => {
                    ui.label("Loading…");
                }
            }
            ui.separator();
            for root in &roots {
                tree_row(ui, root, 0, &objects);
            }
            ui.separator();
            ui.small(format!(
                "{} FPS · {} ticks · {} overruns",
                fps.map_or("…".to_owned(), |fps| format!("{fps:.0}")),
                stats.fixed_ticks,
                stats.overruns
            ));
        });
    Ok(())
}

fn tree_row(
    ui: &mut egui::Ui,
    entity: Entity,
    depth: usize,
    objects: &Query<(&Name, &Visibility, Option<&Children>), With<ObjectId>>,
) {
    let Ok((name, visibility, children)) = objects.get(entity) else {
        return; // not a scene object, e.g. a node spawned from a model file
    };
    ui.horizontal(|ui| {
        ui.add_space(depth as f32 * 14.0);
        if *visibility == Visibility::Hidden {
            ui.weak(format!("{name} (inactive)"));
        } else {
            ui.label(name.as_str());
        }
    });
    for child in children.into_iter().flatten() {
        tree_row(ui, *child, depth + 1, objects);
    }
}

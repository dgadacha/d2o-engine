//! Editor shell. M0: the spike scene plus one egui panel.

use bevy::diagnostic::{DiagnosticsStore, FrameTimeDiagnosticsPlugin};
use bevy::prelude::*;
use bevy_egui::{EguiContexts, EguiPlugin, EguiPrimaryContextPass, egui};
use engine_runtime::spike::{SpikePlugin, SpikeRequests, SpikeStatus};
use engine_runtime::{LaunchOptions, ScriptingPlugin, SimulationPlugin, SimulationStats};

fn main() -> AppExit {
    let options = LaunchOptions::from_env_or_exit();
    App::new()
        .add_plugins(options.default_plugins("D2O Engine"))
        .add_plugins((
            FrameTimeDiagnosticsPlugin::default(),
            EguiPlugin::default(),
            SimulationPlugin,
            ScriptingPlugin::default(),
            SpikePlugin { options },
        ))
        .add_systems(EguiPrimaryContextPass, spike_panel)
        .run()
}

fn spike_panel(
    mut contexts: EguiContexts,
    diagnostics: Res<DiagnosticsStore>,
    stats: Res<SimulationStats>,
    status: Res<SpikeStatus>,
    mut requests: ResMut<SpikeRequests>,
) -> Result {
    let fps = diagnostics
        .get(&FrameTimeDiagnosticsPlugin::FPS)
        .and_then(|fps| fps.smoothed());

    egui::Window::new("M0 spike")
        .default_pos([16.0, 16.0])
        .resizable(false)
        .show(contexts.ctx_mut()?, |ui| {
            egui::Grid::new("spike-status")
                .num_columns(2)
                .show(ui, |ui| {
                    ui.label("FPS");
                    ui.label(fps.map_or("…".to_owned(), |fps| format!("{fps:.0}")));
                    ui.end_row();

                    ui.label("Fixed ticks");
                    ui.label(format!(
                        "{} ({} overruns)",
                        stats.fixed_ticks, stats.overruns
                    ));
                    ui.end_row();

                    ui.label("Cube height");
                    ui.label(format!("{:.2} m", status.body_height));
                    ui.end_row();

                    ui.label("GLB model");
                    ui.label(if status.model_loaded {
                        "loaded"
                    } else {
                        "loading…"
                    });
                    ui.end_row();

                    ui.label("Script");
                    match (&status.script_error, status.script_value) {
                        (Some(error), _) => ui.colored_label(egui::Color32::LIGHT_RED, error),
                        (None, Some(angle)) => ui.label(format!("spin() = {angle:.2} rad")),
                        (None, None) => ui.label("not started"),
                    };
                    ui.end_row();

                    ui.label("Runaway script");
                    match &status.runaway {
                        Some((outcome, ms)) => ui.label(format!("{outcome} ({ms:.1} ms)")),
                        None => ui.label("not run"),
                    };
                    ui.end_row();
                });

            ui.separator();
            ui.horizontal(|ui| {
                if ui.button("Drop cube again").clicked() {
                    requests.reset_body = true;
                }
                if ui.button("Run infinite-loop script").clicked() {
                    requests.run_runaway_script = true;
                }
            });
        });
    Ok(())
}

//! Standalone runtime: runs a project without any editor code.

use bevy::prelude::*;
use engine_runtime::spike::SpikePlugin;
use engine_runtime::{LaunchOptions, ScriptingPlugin, SimulationPlugin};

fn main() -> AppExit {
    let options = LaunchOptions::from_env_or_exit();
    App::new()
        .add_plugins(options.default_plugins("D2O Player"))
        .add_plugins((
            SimulationPlugin,
            ScriptingPlugin::default(),
            SpikePlugin { options },
        ))
        .run()
}

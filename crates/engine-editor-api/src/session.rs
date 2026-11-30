//! One editor session: a Bevy app ticked by the host instead of by winit.

use std::collections::VecDeque;
use std::ffi::c_void;
use std::path::{Path, PathBuf};
use std::ptr::NonNull;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};

use bevy::app::PluginsState;
use bevy::light::DirectionalLightShadowMap;
use bevy::log::LogPlugin;
use bevy::prelude::*;
use bevy::render::view::screenshot::{Screenshot, save_to_disk};
use bevy::window::{
    ExitCondition, PresentMode, PrimaryWindow, RawHandleWrapper, WindowCreated, WindowResized,
    WindowResolution, WindowScaleFactorChanged, WindowWrapper,
};
use engine_runtime::{
    ObjectId, ObjectIndex, SceneDocument, ScenePlugin, SceneState, SimulationPlugin,
    SimulationStats,
};

use crate::camera::{OrbitCamera, drive_orbit_camera};
use crate::viewport::{HostView, ViewportInput, ViewportInputQueue, ViewportSize};

/// Logging is process-wide: only the first session of a process installs it.
static LOGGING_INSTALLED: AtomicBool = AtomicBool::new(false);

/// Side of each shadow cascade in the editing viewport, in texels. Bevy's
/// default of 2048 costs about 50 MiB more for the four cascades (measured in
/// docs/STATUS.md); the player keeps the default.
const EDITOR_SHADOW_MAP_SIZE: usize = 1024;

/// Number of recent ticks kept for the timing percentiles.
const TIMING_WINDOW: usize = 240;

/// Numbers the host can show or check. Times are for `tick` as a whole,
/// measured on the calling thread.
#[derive(Debug, Clone, Copy, Default, PartialEq)]
pub struct SessionStats {
    pub ticks: u64,
    pub fixed_ticks: u64,
    pub objects: u32,
    pub tick_ms_p50: f32,
    pub tick_ms_p95: f32,
    pub tick_ms_max: f32,
    pub viewport_attached: bool,
    pub viewport_width_px: u32,
    pub viewport_height_px: u32,
    /// Changes whenever the scene document does. See [`EditorSession::scene_snapshot_json`].
    pub scene_revision: u64,
}

pub struct EditorSession {
    app: App,
    project_root: PathBuf,
    window: Option<Entity>,
    // Keeps the wrapper alive as long as the renderer may hold the handle.
    host_view: Option<WindowWrapper<HostView>>,
    ticks: u64,
    timings: VecDeque<Duration>,
}

impl EditorSession {
    /// Opens a project and loads its main scene. No window is created: call
    /// [`Self::attach_viewport`] to start drawing.
    pub fn new(project_root: &Path) -> Result<Self, String> {
        let project_root = std::path::absolute(project_root)
            .map_err(|error| format!("cannot open project {}: {error}", project_root.display()))?;
        if !project_root.is_dir() {
            return Err(format!(
                "project folder {} does not exist",
                project_root.display()
            ));
        }

        let mut plugins = DefaultPlugins
            .set(WindowPlugin {
                primary_window: None,
                exit_condition: ExitCondition::DontExit,
                close_when_requested: false,
                ..default()
            })
            .set(AssetPlugin {
                file_path: project_root.join("assets").to_string_lossy().into_owned(),
                ..default()
            });
        // Bevy's render thread stays enabled: the host's tick only runs the
        // simulation and hands the frame over (measured in docs/STATUS.md).
        if LOGGING_INSTALLED.swap(true, Ordering::SeqCst) {
            plugins = plugins.disable::<LogPlugin>();
        }

        let mut app = App::new();
        app.add_plugins(plugins)
            .add_plugins((
                SimulationPlugin,
                ScenePlugin {
                    project_root: project_root.clone(),
                },
            ))
            .init_resource::<ViewportInputQueue>()
            .insert_resource(DirectionalLightShadowMap {
                size: EDITOR_SHADOW_MAP_SIZE,
            })
            .add_systems(Startup, spawn_editor_camera)
            .add_systems(PostStartup, silence_scene_cameras)
            .add_systems(Update, drive_orbit_camera);

        // Same steps as Bevy's default runner, without ever handing it control.
        while app.plugins_state() == PluginsState::Adding {
            bevy::tasks::tick_global_task_pools_on_main_thread();
        }
        app.finish();
        app.cleanup();

        let mut session = Self {
            app,
            project_root,
            window: None,
            host_view: None,
            ticks: 0,
            timings: VecDeque::with_capacity(TIMING_WINDOW),
        };
        session.tick(); // runs startup: the scene is loaded when `new` returns

        match session.app.world().get_resource::<SceneState>() {
            Some(SceneState::Loaded { .. }) => Ok(session),
            Some(SceneState::Failed(message)) => Err(message.clone()),
            None => Err("the scene did not load".into()),
        }
    }

    pub fn project_root(&self) -> &Path {
        &self.project_root
    }

    /// Starts drawing into a host `NSView`.
    ///
    /// # Safety
    /// `ns_view` must point to a live `NSView` that stays valid until
    /// [`Self::detach_viewport`] returns, and this must be called on the main thread.
    pub unsafe fn attach_viewport(
        &mut self,
        ns_view: NonNull<c_void>,
        size: ViewportSize,
    ) -> Result<(), String> {
        let size = size.validate()?;
        if self.window.is_some() {
            return Err("a viewport is already attached".into());
        }
        let host_view = WindowWrapper::new(HostView::new(ns_view));
        let handle = RawHandleWrapper::new(&host_view)
            .map_err(|error| format!("cannot use the host view: {error}"))?;

        let window = self
            .app
            .world_mut()
            .spawn((
                Window {
                    title: "D2O Studio viewport".into(),
                    resolution: resolution(size),
                    // The host calls `tick` from its display link, so frames are
                    // already paced. Without this the render thread waits for the
                    // display and `tick` waits for the render thread.
                    present_mode: PresentMode::AutoNoVsync,
                    ..default()
                },
                PrimaryWindow,
                handle,
            ))
            .id();
        self.window = Some(window);
        self.host_view = Some(host_view);
        // winit normally announces windows. Without it, cameras created before
        // the window would never learn their render target.
        let world = self.app.world_mut();
        world.write_message(WindowCreated { window });
        world.write_message(WindowResized {
            window,
            width: size.width_px as f32 / size.scale,
            height: size.height_px as f32 / size.scale,
        });
        Ok(())
    }

    /// Tells the engine the drawable changed size or moved to a screen with
    /// another backing scale. Takes effect on the next tick.
    pub fn resize_viewport(&mut self, size: ViewportSize) -> Result<(), String> {
        let size = size.validate()?;
        let entity = self.window.ok_or("no viewport attached")?;
        let world = self.app.world_mut();
        let mut window = world
            .get_mut::<Window>(entity)
            .ok_or("the viewport window is gone")?;
        let next = resolution(size);
        if window.resolution == next {
            return Ok(());
        }
        let scale_changed = window.resolution.scale_factor() != next.scale_factor();
        window.resolution = next;
        world.write_message(WindowResized {
            window: entity,
            width: size.width_px as f32 / size.scale,
            height: size.height_px as f32 / size.scale,
        });
        if scale_changed {
            world.write_message(WindowScaleFactorChanged {
                window: entity,
                scale_factor: f64::from(size.scale),
            });
        }
        Ok(())
    }

    /// Stops drawing and releases the surface. When this returns the engine
    /// no longer references the host view.
    pub fn detach_viewport(&mut self) {
        let Some(window) = self.window.take() else {
            return;
        };
        self.app.world_mut().despawn(window);
        // Extraction sees the removal on the next update and the render world
        // drops the surface; a second update lets deferred cleanup run.
        self.tick();
        self.tick();
        self.host_view = None;
    }

    pub fn is_viewport_attached(&self) -> bool {
        self.window.is_some()
    }

    pub fn push_input(&mut self, input: ViewportInput) {
        self.app
            .world_mut()
            .resource_mut::<ViewportInputQueue>()
            .0
            .push(input);
    }

    /// Advances the app by one frame: simulation, then handing the frame to
    /// Bevy's render thread if a viewport is attached.
    pub fn tick(&mut self) {
        let started = Instant::now();
        self.app.update();
        if self.timings.len() == TIMING_WINDOW {
            self.timings.pop_front();
        }
        self.timings.push_back(started.elapsed());
        self.ticks += 1;
    }

    /// Asks for a picture of the viewport, written as PNG after a later tick.
    pub fn request_screenshot(&mut self, path: &Path) -> Result<(), String> {
        if self.window.is_none() {
            return Err("no viewport attached".into());
        }
        let path: PathBuf = path.into();
        self.app
            .world_mut()
            .spawn(Screenshot::primary_window())
            .observe(save_to_disk(path));
        Ok(())
    }

    /// The whole scene document as JSON, for the host to show:
    /// `{"revision": 0, "project": {...}, "scene": {...}}`, where `project`
    /// and `scene` have the same shape as the files on disk.
    ///
    /// The host reads it once, then again only when `scene_revision` in
    /// [`SessionStats`] changes. It is never needed once per frame.
    pub fn scene_snapshot_json(&self) -> Result<String, String> {
        let document = self
            .app
            .world()
            .get_resource::<SceneDocument>()
            .ok_or("no scene is loaded")?;
        serde_json::to_string(&serde_json::json!({
            "revision": document.revision,
            "project": document.project,
            "scene": document.scene,
        }))
        .map_err(|error| format!("cannot encode the scene: {error}"))
    }

    pub fn orbit_camera(&mut self) -> Option<OrbitCamera> {
        let world = self.app.world_mut();
        world.query::<&OrbitCamera>().iter(world).next().copied()
    }

    pub fn stats(&self) -> SessionStats {
        let world = self.app.world();
        let mut sorted: Vec<f32> = self
            .timings
            .iter()
            .map(|duration| duration.as_secs_f32() * 1000.0)
            .collect();
        sorted.sort_by(f32::total_cmp);
        let percentile = |fraction: f32| {
            sorted
                .get(((sorted.len() as f32 - 1.0) * fraction).round() as usize)
                .copied()
                .unwrap_or(0.0)
        };
        let (width, height) = self
            .window
            .and_then(|window| world.get::<Window>(window))
            .map_or((0, 0), |window| {
                (
                    window.resolution.physical_width(),
                    window.resolution.physical_height(),
                )
            });
        SessionStats {
            ticks: self.ticks,
            fixed_ticks: world
                .get_resource::<SimulationStats>()
                .map_or(0, |stats| stats.fixed_ticks),
            objects: world
                .get_resource::<ObjectIndex>()
                .map_or(0, |index| index.len() as u32),
            tick_ms_p50: percentile(0.5),
            tick_ms_p95: percentile(0.95),
            tick_ms_max: sorted.last().copied().unwrap_or(0.0),
            viewport_attached: self.window.is_some(),
            viewport_width_px: width,
            viewport_height_px: height,
            scene_revision: world
                .get_resource::<SceneDocument>()
                .map_or(0, |document| document.revision),
        }
    }
}

fn resolution(size: ViewportSize) -> WindowResolution {
    let mut resolution = WindowResolution::default();
    resolution.set_scale_factor(size.scale);
    resolution.set_physical_resolution(size.width_px, size.height_px);
    resolution
}

fn spawn_editor_camera(mut commands: Commands) {
    let orbit = OrbitCamera::looking_at(Vec3::new(0.0, 1.0, 0.0), Vec3::new(4.5, 3.5, 7.5));
    commands.spawn((
        Name::new("Editor Camera"),
        Camera3d::default(),
        orbit.transform(),
        orbit,
    ));
}

/// In the editor the viewport is drawn by the editor camera, not by the
/// cameras that belong to the scene.
fn silence_scene_cameras(mut cameras: Query<&mut Camera, With<ObjectId>>) {
    for mut camera in &mut cameras {
        camera.is_active = false;
    }
}

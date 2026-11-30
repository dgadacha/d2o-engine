/*
 * D2O Engine — C interface for D2O Studio.
 *
 * Rules that hold for every function:
 *  - Call everything from the main thread. Other threads get D2O_WRONG_THREAD.
 *  - Functions returning int32_t return a D2OStatus. On failure,
 *    d2o_last_error_message() describes it.
 *  - Strings are NUL-terminated UTF-8. Strings passed in are copied; the
 *    caller keeps ownership. Strings handed out through an out pointer
 *    belong to the caller, who frees them with d2o_string_free.
 *  - A Rust panic never crosses this boundary: it is reported as
 *    D2O_PANICKED and the session then only accepts d2o_session_destroy.
 *
 * Keep in sync with crates/engine-ffi/src/lib.rs; a Rust test checks it.
 */
#ifndef D2O_ENGINE_H
#define D2O_ENGINE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Bumped on any incompatible change of this file. */
#define D2O_ABI_VERSION 2u

typedef enum D2OStatus {
    D2O_OK = 0,
    D2O_NULL_ARGUMENT = 1,
    D2O_INVALID_UTF8 = 2,
    D2O_INVALID_ARGUMENT = 3,
    D2O_ENGINE_ERROR = 4,
    D2O_PANICKED = 5,
    D2O_WRONG_THREAD = 6,
    D2O_SESSION_DEAD = 7
} D2OStatus;

typedef enum D2OPointerButton {
    D2O_POINTER_PRIMARY = 0,
    D2O_POINTER_SECONDARY = 1,
    D2O_POINTER_MIDDLE = 2
} D2OPointerButton;

/* Opaque. Created by d2o_session_create, freed by d2o_session_destroy. */
typedef struct D2OSession D2OSession;

/* Times cover d2o_session_tick as a whole, over the last 240 ticks. */
typedef struct D2OStats {
    uint64_t ticks;
    uint64_t fixed_ticks;
    uint32_t objects;
    float tick_ms_p50;
    float tick_ms_p95;
    float tick_ms_max;
    uint32_t viewport_attached; /* 0 or 1 */
    uint32_t viewport_width_px;
    uint32_t viewport_height_px;
    uint32_t reserved;       /* padding, always 0 */
    uint64_t scene_revision; /* changes when the scene document does */
} D2OStats;

/* Editor camera: orbit around `pivot`, angles in radians, distance in meters. */
typedef struct D2OCameraState {
    float pivot_x;
    float pivot_y;
    float pivot_z;
    float yaw;
    float pitch;
    float distance;
} D2OCameraState;

uint32_t d2o_abi_version(void);

/* Message of the last failure on this thread. Never NULL. Valid until the
 * next d2o_* call on this thread; copy it if you keep it. */
const char *d2o_last_error_message(void);

/* Opens the project folder and loads its main scene. On success *out_session
 * receives a session the caller must destroy. */
int32_t d2o_session_create(const char *project_root, D2OSession **out_session);

/* Detaches the viewport if needed and frees the session. NULL is ignored. */
void d2o_session_destroy(D2OSession *session);

/* Starts drawing into an NSView. The engine does not retain the view: keep it
 * alive until d2o_viewport_detach or d2o_session_destroy has returned. Sizes
 * are in physical pixels; scale is the backing scale factor. */
int32_t d2o_viewport_attach(D2OSession *session, void *ns_view,
                            uint32_t width_px, uint32_t height_px, float scale);
int32_t d2o_viewport_resize(D2OSession *session,
                            uint32_t width_px, uint32_t height_px, float scale);
/* When this returns the engine no longer references the view. */
int32_t d2o_viewport_detach(D2OSession *session);

/* Advances one frame: simulation, then rendering if a viewport is attached. */
int32_t d2o_session_tick(D2OSession *session);

/* Pointer position in view points, origin at the top left. */
int32_t d2o_input_pointer_moved(D2OSession *session, float x, float y);
int32_t d2o_input_pointer_button(D2OSession *session, uint32_t button, uint32_t pressed);
/* Positive dy zooms in. */
int32_t d2o_input_scroll(D2OSession *session, float dx, float dy);

int32_t d2o_session_stats(D2OSession *session, D2OStats *out_stats);
int32_t d2o_camera_state(D2OSession *session, D2OCameraState *out_state);

/* The scene document as JSON: {"revision": n, "project": {...}, "scene": {...}},
 * with the same shapes as project.json and the scene file. Read it once, then
 * again only when D2OStats.scene_revision changes. Free with d2o_string_free. */
int32_t d2o_scene_snapshot_json(D2OSession *session, char **out_json);
void d2o_string_free(char *text);

/* Writes a PNG of the viewport after one of the next ticks. */
int32_t d2o_viewport_screenshot(D2OSession *session, const char *png_path);

#ifdef __cplusplus
}
#endif

#endif /* D2O_ENGINE_H */

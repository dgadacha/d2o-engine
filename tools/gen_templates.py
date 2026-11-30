#!/usr/bin/env python3
"""Writes the scenes of the gameplay templates.

The scenes are plain data made of the engine's generic components. This
script only saves typing coordinates by hand; ids are derived from names, so
running it again gives the same files.

    python3 tools/gen_templates.py
    D2O_REWRITE_SCENES=1 cargo test -p engine-core shipped   # canonical form
"""
import json
import math
import pathlib
import subprocess
import uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent / "templates"
NAMESPACE = uuid.UUID("6f1c2f0e-6d2a-4b8e-9d41-d20000000001")

FLOOR = [0.4, 0.43, 0.48, 1]
WALL = [0.84, 0.85, 0.86, 1]
ACCENT = [1, 0.4, 0.2, 1]
PLAYER = [0.2, 0.45, 0.9, 1]
SUN = {"position": [4, 8, 3], "rotation": [-0.43359, 0.391152, 0.216795, 0.782304]}


def default_of(component):
    """Default data of a built-in component, asked from the engine so that
    no value of a preset is written twice."""
    catalog = subprocess.run(
        ["cargo", "run", "--quiet", "-p", "engine-core", "--example", "catalog"],
        cwd=ROOT.parent, check=True, capture_output=True, text=True,
    ).stdout
    return next(c["default"] for c in json.loads(catalog)["components"] if c["name"] == component)


def oid(template, name):
    return str(uuid.uuid5(NAMESPACE, f"{template}/{name}"))


def obj(template, name, position, components, parent=None, rotation=None, scale=None):
    transform = {"position": position}
    if rotation:
        transform["rotation"] = rotation
    if scale:
        transform["scale"] = scale
    return {
        "id": oid(template, name),
        "name": name,
        "parent": oid(template, parent) if parent else None,
        "active": True,
        "components": {"Transform": transform, **components},
    }


def box(template, name, position, size, color, rotation=None):
    """A solid box: drawn at `size` and colliding at the same size."""
    return obj(
        template, name, position,
        {
            "MeshRenderer": {"mesh": {"primitive": "cube"}, "color": color},
            "Collider": {"shape": {"box": {"size": [1, 1, 1]}}},
        },
        rotation=rotation, scale=size,
    )


def about_z(degrees):
    half = math.radians(degrees) / 2
    return [0, 0, round(math.sin(half), 7), round(math.cos(half), 7)]


def ramp(template, name, start, end, width, color, z):
    """A 0.2 m thick ramp whose top goes from `start` to `end` (x, y) at depth z."""
    (x0, y0), (x1, y1) = start, end
    length = math.hypot(x1 - x0, y1 - y0)
    angle = math.atan2(y1 - y0, x1 - x0)
    middle = ((x0 + x1) / 2, (y0 + y1) / 2)
    center = [round(middle[0] + math.sin(angle) * 0.1, 4), round(middle[1] - math.cos(angle) * 0.1, 4), z]
    return box(template, name, center, [round(length, 4), 0.2, width], color, rotation=about_z(math.degrees(angle)))


def kill_zone(template):
    """A wide slab far under the level: whoever falls comes back."""
    return obj(
        template, "Kill Zone", [0, -12, 0],
        {"Collider": {"shape": {"box": {"size": [200, 4, 200]}}}, "KillZone": {"mode": "respawn"}},
    )


def write(template, objects):
    scene = {"schemaVersion": 1, "id": "scene-main", "name": "Main", "objects": objects}
    folder = ROOT / template / "project"
    (folder / "scenes").mkdir(parents=True, exist_ok=True)
    (folder / "scenes" / "Main.scene.json").write_text(json.dumps(scene, indent=2) + "\n")


def first_person():
    t = "first-person"
    objects = [
        obj(t, "Sun", SUN["position"], {"DirectionalLight": {"color": [1, 1, 1], "illuminance": 10000, "shadows": True}}, rotation=SUN["rotation"]),
        box(t, "Floor", [0, -0.1, 0], [24, 0.2, 24], FLOOR),
        box(t, "Wall North", [0, 1.5, -12.2], [24.8, 3, 0.4], WALL),
        box(t, "Wall South", [0, 1.5, 12.2], [24.8, 3, 0.4], WALL),
        box(t, "Wall West", [-12.2, 1.5, 0], [0.4, 3, 24], WALL),
        box(t, "Wall East", [12.2, 1.5, 0], [0.4, 3, 24], WALL),
        # A dividing wall with an open doorway, 2 m wide and 2.2 m high.
        box(t, "Divider West", [-6.5, 1.5, -2], [11, 3, 0.4], WALL),
        box(t, "Divider East", [6.5, 1.5, -2], [11, 3, 0.4], WALL),
        box(t, "Door Lintel", [0, 2.6, -2], [2, 0.8, 0.4], WALL),
        # Things to walk on, climb and jump over.
        ramp(t, "Ramp", (1.2, 0), (7, 1.5), 3, ACCENT, 4),
        box(t, "Platform", [9.5, 0.75, 4], [5, 1.5, 5], ACCENT),
        box(t, "Step", [-6, 0.1, 6], [3, 0.2, 3], ACCENT),
        box(t, "Low Wall", [-5, 0.3, 1.5], [4, 0.6, 0.5], ACCENT),
        box(t, "Crate", [-3, 0.5, -7], [1, 1, 1], ACCENT),
        box(t, "Crate Tall", [4, 1, -8], [1.5, 2, 1.5], ACCENT),
        # A passage 1.4 m high: too low to walk through, high enough crouched.
        box(t, "Tunnel Roof", [-10, 1.55, 7], [3.4, 0.3, 4], ACCENT),
        box(t, "Tunnel Wall West", [-11.6, 0.7, 7], [0.2, 1.4, 4], ACCENT),
        box(t, "Tunnel Wall East", [-8.4, 0.7, 7], [0.2, 1.4, 4], ACCENT),
        kill_zone(t),
        # The whole character is one component, with the engine's defaults:
        # the Modern preset. Only the camera is ours.
        obj(t, "Player", [0, 0.95, 10.5], {"FirstPersonController": {**default_of("FirstPersonController"), "camera": oid(t, "Camera")}}),
        # What the player looks like from outside: its shadow, and in the editor.
        obj(t, "Body", [0, 0, 0], {"MeshRenderer": {"mesh": {"primitive": "capsule"}, "color": PLAYER}}, parent="Player", scale=[1.2, 1.8, 1.2]),
        # The controller sets the field of view while the game runs; this one
        # is what the editor shows, kept the same.
        obj(t, "Camera", [0, 1.7, 10.5], {"Camera": {"fovY": round(math.radians(65), 6), "near": 0.1, "far": 500}}),
    ]
    write(t, objects)


if __name__ == "__main__":
    first_person()
    print("templates written")

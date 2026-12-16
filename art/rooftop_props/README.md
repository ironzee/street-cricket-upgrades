# Baku rooftop prop pilot

`water_tank_teal.glb`, `water_tank_rust.glb`, and `pitch_mural.glb` are static meshes made for Rooftop XI with Baku 0.7.2. The GLBs have no external textures, animations, scripts or physics. The positions and scales are in `scripts/main.gd`.

To regenerate from the repository root with `ba` on PATH:

```sh
ba --session rxi-prop-rebuild session.reset
ba --session rxi-prop-rebuild script.run --path "$PWD/tools/art/rooftop_props.baku.js" > /tmp/rxi-props.json
for spec in 'TankTeal water_tank_teal' 'TankRust water_tank_rust' 'Mural pitch_mural'; do
  read -r prefix file <<< "$spec"
  objects=$(jq -c --arg prefix "$prefix" '[.result[] | select(startswith($prefix))]' /tmp/rxi-props.json)
  ba --session rxi-prop-rebuild asset.export --path "$PWD/art/rooftop_props/$file.glb" --objects "$objects" --export_animations=false --budget '{"total_bytes":75000,"triangles":1800}'
done
ba --session rxi-prop-rebuild session.shutdown
```

This is an offline authoring step. Godot's export does not run Baku. Inspect the imported meshes in Godot and compare the same match camera before and after an edit.

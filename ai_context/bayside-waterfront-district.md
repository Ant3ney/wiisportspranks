# Bayside Waterfront District

Read this when editing the waterfront, downtown, residential neighborhoods, or sports and festival grounds.

The reusable Godot environment contains the sixteen blocks, the waterfront promenade, six marina piers, the ferry terminal and docked ferry, the civic center, and the Friendship Cup campus. Open the scene in the Godot editor for set design. The root is a plain `Node3D`, and feature nodes keep the IDs from the drawing. [Waterfront scene](../gameplay/waterfront/bayside_waterfront.tscn) · [District overview SVG](../source_assets/design_references/Bayside_Waterfront_District_Overview.svg)

## Scale and assets

- Map plan `(X, Y, Z)` to Godot `(X, Z, -Y)` in meters. The plaza and public building floors sit at 2.55 m, streets at 2.40 m, and the sea at 0.00 m. Use the master plan for the coordinates, parcel boundaries, and interior dimensions. [Architectural master plan](../source_assets/design_references/Bayside_Waterfront_District_Architecture.md)
- The editable Blender library contains the landmark shells, key interiors, boats, palms, furniture, and sculpted terrain. The Godot bake places those meshes and writes the road and lot surfaces, markings, collision, and the surrounding context. [Blender library](../source_assets/waterfront/bayside_waterfront_models.blend) · [Model export source](../source_assets/waterfront/create_models.py) · [District bake](../source_assets/waterfront/build_district.gd)
- The bake keeps the 352 full-size house plots, 80 downtown buildings, 1,356 parking spaces, and 252 marina berths. The normal-day scene places 163 boats. The stadium and community athletics ground each use the 400 m track formula from the master plan. [Land layout](../source_assets/waterfront/district_land.gd) · [Harbor layout](../source_assets/waterfront/district_harbor.gd) · [Sports layout](../source_assets/waterfront/district_sports.gd)

## Rebuild and verify

Run the coordinate extractor after changing a block or feature table. When editing the Blender library, use the export-only mode to keep the authored changes. Run the baker with a Godot display backend so it can save the instanced transforms. On Linux, Xvfb can supply that display for a background build.

```sh
python source_assets/waterfront/read_plan.py
blender --background source_assets/waterfront/bayside_waterfront_models.blend \
  --python source_assets/waterfront/create_models.py -- --export-only
godot --headless --editor --import
xvfb-run godot --display-driver x11 --disable-render-loop --script source_assets/waterfront/build_district.gd
```

The smoke scene measures the packed building bounds, parking layouts, pools, tracks and piers. Its collision checks include the café, town hall, gym, a house, stadium concourse, and ferry access. A display backend also checks the saved instance transforms. [Waterfront smoke scene](../tests/waterfront_smoke.tscn)

For the existing supermarket set and plaza, see the suburban site plan. [Supermarket site plan](level-01-site-plan.md)

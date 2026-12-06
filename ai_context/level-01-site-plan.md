# Wii Sports Pranks Level 01: Architectural Site Plan

**Location:** Bayside Supermarket and suburban shopping center\
**Purpose:** A dimensionally consistent, top-down master plan for procedural or manual 3D scene generation.\
**Revision:** 1.0 (proposed geometry, in meters)\
**Authority:** The numeric coordinates and dimensions in this document govern the scene. The concept art governs appearance, not measurement.

## The supermarket in Godot

Both supermarket takes instance the same [market set](../gameplay/bayside/market_set.tscn). **First Day on the Job** uses this site as the first campaign scenario. The player starts facing the lot. Dex introduces the prank, walks through the automatic entrance and three aisles, and returns through the exit for the outro with James. The player chooses which action to film along that route. [Scenario catalogue](../data/campaign.tres) · [Scene and route marks](../gameplay/bayside/level_01.tscn) · [Video views](game-flow.md#bayside-video-views)

- The site maps plan coordinates `(X, Y, Z)` to Godot `(X, Z, -Y)`. The parcel builder places the two parking banks, ramps, and storefront plaza. The district builder places the surrounding roads and lots and samples the eight hills over the 6 km terrain. [Parcel](../gameplay/bayside/parcel.gd) · [District](../gameplay/bayside/district.gd)
- The editable Blender library supplies the supermarket arch, shopfronts, carts, cars, landscaping, grocery fixtures, and neighborhood buildings. Export it to Godot with the adjacent export script. The script preserves the model origins and packs most of the model colors into one mesh surface per model. [Blender library](../source_assets/level_01/bayside_models.blend) · [Export script](../source_assets/level_01/export_models.py) · [Game models](../assets/bayside/level_01_models.glb)
- Supermarket shelves and produce bins use batched intact displays. An impact releases a small group of nearby cartons, bottles, or fruit from their original positions. Those items use rigid bodies that can tumble, collide, and settle. Regenerate the loose pieces and empty fixtures from the same Blender file with the stock export script. [Stock exporter](../source_assets/level_01/export_shelf_stock.py) · [Stock models](../assets/bayside/shelf_stock.glb) · [Shelf physics](../gameplay/bayside/shelf_stock.gd)
- Level 1 runs through cereal, beverages, and produce. [Level 2](im-on-your-side-bro.md) uses cereal, pantry, and produce, then takes Dex past checkout on the way out. Keep the aisle crossovers and door approaches clear when editing fixtures. [Gameplay and framing](first-day-on-the-job.md) · [Level 1 smoke test](../tests/level_01_smoke.gd)

## 1. Design intent and scope

Build a plausible American-style suburban strip mall with a large supermarket on its east end, a long row of smaller shops extending west, a large parking lot in front, public streets, and a surrounding residential/commercial district. The world should look like a cheerful Wii Sports environment, but its underlying dimensions must be ordinary real-world dimensions. Do not shrink the parking lot, inflate people or carts, or stretch buildings to match a dramatic concept-art perspective.

Dex performs his introduction on the supermarket's front pedestrian plaza. The opening camera angle can show the supermarket on the right, the other storefronts receding into the distance, and the parking lot on the left. The player subsequently enters the store. The scope of this plan is the exterior, building shells, entrance interface, and horizon context; the supermarket's detailed internal fixtures and gameplay route require a separate interior plan.

The art style guide establishes simple geometry, readable landmarks, pale paving, clustered tree canopies, bright daylight and compact Mii-like avatars. Preserve these characteristics without changing the physical scale.

This is a fictional site design, not a measured reconstruction of a real property or a permit-ready civil-engineering plan. Exact dimensions below are authored choices informed by real-world dimensional references in §12. The concept art does not specify a scale, so it cannot independently establish exact measurements.

## 2. Coordinate system and scale

- Use meters as the sole canonical unit. `X` increases east, `Y` increases north, `Z` increases upward.
- Origin `(0,0,0)` = southwest corner of the shopping center parcel at reference pavement elevation.
- North is up in every plan. The supermarket faces south toward the parking lot.
- All rectangles are given as `[xmin,xmax] × [ymin,ymax]`; their width is `xmax - xmin` and depth is `ymax - ymin`. Shared edges are intentional; interiors must not overlap unless explicitly designated as an overlay or child feature.
- For rectangular meshes, center = `((xmin+xmax)/2, (ymin+ymax)/2)` and mesh dimensions = `(xmax-xmin, ymax-ymin, height)`.
- Ground plane = `Z=0` in the core and near neighborhood, except for the explicitly described curb and building levels. Metric dimensions remain unchanged if the target engine uses different axes.
- Unreal Engine: `(X,Y,Z)cm = (100X,100Y,100Z)`. For an engine with Y-up, map plan Y to its horizontal north axis and Z to its vertical axis; do not apply a second scale conversion.
- Use a 0.1 m construction grid for large objects and a 0.05 m or finer grid for doors, curb transitions, and props. Do not snap 5.5 m stall lengths to whole meters.
- All lengths in this document are exact design values unless marked approximate. Do not round coordinates during generation.

### Overall extents

| Layer | X extent | Y extent | Dimensions | Area |
|---|---|---|---|---:|
| Detailed shopping center parcel | 0 to 240 | 0 to 200 | 240 × 200 m | 48,000 m² |
| Parcel and surrounding arterial roads | -24 to 264 | -24 to 224 | 288 × 248 m | 71,424 m² |
| Near neighborhood | -180 to 420 | -200 to 400 | 600 × 600 m | 360,000 m² |
| Mid-distance urban context | -480 to 720 | -500 to 700 | 1,200 × 1,200 m | 1,440,000 m² |
| Full terrain and skyline envelope | -2,880 to 3,120 | -2,900 to 3,100 | 6,000 × 6,000 m | 36,000,000 m² |

All five extents are centered on `(120,100)`. Nested extents are inclusive envelopes, not additive areas. The detailed shopping center is about 11.86 acres; the full terrain is 36 km², most of which is low-detail scenery, not playable space.

## 3. Top-down overview

The following orientation diagram is schematic; text character proportions are not a measurement scale. Refer to the exact coordinate tables for construction. The companion [site plan drawing](Wii_Sports_Pranks_Level_01_Site_Plan.svg) is an orthographic drawing generated from the same dimensions, with a 20 m scale bar.

```text
                                 NORTH (+Y)
                                      ↑
  y=200  +----------------------------------------------------------+
         |  Rear boundary buffer / service access                   |
  y=196  +----------------------------------------------------------+
         |          REAR SERVICE ROAD AND LOADING AREA              |
  y=176  +------------------------------------+---------------------+
         |         Shop rear service court    |                     |
  y=148  |+----------------------------------+|    SUPERMARKET      |
         || CAFÉ / 7 OTHER RETAIL UNITS       ||       72 × 56       |
  y=120  |+----------------------------------++---------------------+|
         |       PEDESTRIAN PLAZA      INTRO *     DOORS / CARTS     |
  y=112  |==========================================================|
         |               8 m FRONT ACCESS DRIVE                    |
  y=104  |----------------------------------------------------------|
  y=101  | Protected walkway / marked crossings / accessible route |
         |    WEST PARKING BANK    |  |    EAST PARKING BANK        |
         |    R8 [accessible]     |  |    R8 [accessible]          |
         |    ← 8 m aisle →       |  |    ← 8 m aisle →            |
         |    R7                  |  |    R7                       |
         |    ------ median ------|  |------ median ------          |
         |    R6 / aisle / R5     |  |    R6 / aisle / R5           |
         |    ------ median ------|  |------ median ------          |
         |    R4 / aisle / R3     |  |    R4 / aisle / R3           |
         |    ------ median ------|  |------ median ------          |
         |    R2 / aisle / R1     |  |    R2 / aisle / R1           |
   y=16  |-------------------------+--+-----------------------------|
         |                8 m SOUTH COLLECTOR                       |
    y=8  |---------- planted buffer / driveway opening ------------|
    y=0  +----------------------------------------------------------+
                    SOUTH PUBLIC ARTERIAL (24 m ROW)
         x=0                  x=120                           x=240

  West and east side drives run alongside the parking banks.
  The 8 m central drive runs north-south between the banks.
  The supermarket and store row share a south-facing facade line.
```

## 4. Exact parcel subdivision

### 4.1 North-south bands (full parcel width)

These bands partition the complete 240 × 200 m parcel, before subordinate features are added. Areas are gross band areas, including side strips and through-roads. Do not add child features to these gross areas a second time.

| Band | Y min | Y max | Depth (m) | Gross area (m²) |
|---|---:|---:|---:|---:|
| South boundary landscape / entry | 0 | 8 | 8 | 1,920 |
| South collector drive | 8 | 16 | 8 | 1,920 |
| Parking module M1 | 16 | 35 | 19 | 4,560 |
| Median strip | 35 | 38 | 3 | 720 |
| Parking module M2 | 38 | 57 | 19 | 4,560 |
| Median strip | 57 | 60 | 3 | 720 |
| Parking module M3 | 60 | 79 | 19 | 4,560 |
| Median strip | 79 | 82 | 3 | 720 |
| Parking module M4 | 82 | 101 | 19 | 4,560 |
| Protected front parking walkway | 101 | 104 | 3 | 720 |
| Front access drive | 104 | 112 | 8 | 1,920 |
| Storefront pedestrian plaza | 112 | 120 | 8 | 1,920 |
| Building and side/service court band | 120 | 176 | 56 | 13,440 |
| Rear service band | 176 | 196 | 20 | 4,800 |
| North boundary landscape / service opening | 196 | 200 | 4 | 960 |
| **Total** | **0** | **200** | **200** | **48,000** |

Depth check: `8 + 8 + 4×19 + 3×3 + 3 + 8 + 8 + 56 + 20 + 4 = 200 m`.

### 4.2 West-east parking field subdivision (Y=16 to 101)

| Strip | X min | X max | Width (m) |
|---|---:|---:|---:|
| West perimeter landscape | 0 | 5 | 5 |
| West side drive | 5 | 13 | 8 |
| West connector / verge | 13 | 20 | 7 |
| West parking bank | 20 | 116 | 96 |
| Central drive | 116 | 124 | 8 |
| East parking bank | 124 | 220 | 96 |
| East connector / verge | 220 | 227 | 7 |
| East side drive | 227 | 235 | 8 |
| East perimeter landscape | 235 | 240 | 5 |
| **Total** | **0** | **240** | **240** |

Width check: `5 + 8 + 7 + 96 + 8 + 96 + 7 + 8 + 5 = 240 m`.

The 7 m connector strips are paved at each east-west drive aisle; outside those intersections, they are planted verges and pedestrian margins. This creates a connected driving network rather than rows of parking isolated by landscape. The central and side drives remain uninterrupted across the median bands.

### 4.3 Continuous on-site roads

Road surfaces are unions of these rectangles; intersections are a single surface, not stacked meshes.

| Road | X range | Y range | Width / function |
|---|---|---|---|
| South collector | 5 to 235 | 8 to 16 | 8 m, two-way |
| Front access drive | 5 to 235 | 104 to 112 | 8 m, two-way |
| West side drive | 5 to 13 | 8 to 196 | 8 m, two-way |
| East side drive | 227 to 235 | 8 to 200 | 8 m, two-way / service connection |
| Central parking drive | 116 to 124 | 0 to 104 | 8 m, two-way; crosses the front walkway as a marked vehicle/pedestrian junction |
| Central connection to front drive | 116 to 124 | 104 to 112 | Already included in front access drive |
| Parking aisles | 13 to 227 | See §5 | Four 8 m east-west aisles, connected to side drives |
| Rear service through drive | 5 to 235 | 184 to 192 | 8 m, two-way |
| West shop rear court | 13 to 148 | 148 to 176 | Paved loading/turning court, open to west side drive |
| West court rear connector | 13 to 148 | 176 to 184 | Paved link to rear service through drive |
| West perimeter driveway | 0 to 5 | 8 to 16 | Connects collector to west arterial |
| East perimeter driveway | 235 to 240 | 8 to 16 | Connects collector to east arterial |
| South main driveway | 116 to 124 | 0 to 8 | Already included in central drive |

At the four 8 m public access driveways, interrupt the perimeter planting and sidewalk curbs to provide continuous paved connections. The exact off-parcel driveway aprons are X=116 to 124, Y=-5 to 0 (south); X=-5 to 0, Y=8 to 16 (west); X=240 to 245, Y=8 to 16 (east); and X=227 to 235, Y=200 to 205 (north). These connect to the 14 m public arterial carriageways and are overlays within the road ROW, not additional parcel area. The east service road extends through the north boundary into the public road. Use rounded corner islands with nominal 4 to 6 m radii where passenger vehicles turn, keeping the stated road widths clear. Loading area geometry is intended for rigid delivery trucks; do not assume it is engineered for articulated tractor-trailer backing.

## 5. Parking geometry

### 5.1 Dimensions

| Component | Exact dimension |
|---|---:|
| Standard stall (90°) | 3.00 m wide × 5.50 m deep |
| Two-way drive aisle | 8.00 m wide |
| Double-loaded parking module | 5.50 + 8.00 + 5.50 = 19.00 m |
| Median between parking modules | 3.00 m deep |
| Paint stripe | 0.10 m wide, centered on stall boundaries |
| Standard parked sedan | 1.80 × 4.60 m body footprint |
| SUV | 1.95 × 4.90 m body footprint |
| Curb rise | 0.12 m |
| Typical end island | 3.00 × 5.50 m |
| Middle island | 6.00 × 5.50 m |

A 3.0 × 5.5 m stall accommodates the stated sedan with 0.6 m side clearance per side and 0.45 m fore/aft clearance per end when centered. A 1.95 × 4.9 m SUV leaves 0.525 m per side and 0.3 m per end. Do not scale vehicles to fill the entire stall. Dimensions are rounded metric design choices, not exact imperial conversions.

### 5.2 Exact row and aisle coordinates

Each row appears in both west and east parking banks. Cars face away from the shared drive aisle toward the head of their stall.

| Module | South row (Y) | Aisle (Y) | North row (Y) | Following median (Y) |
|---|---|---|---|---|
| M1 | R1: 16 to 21.5 | 21.5 to 29.5 | R2: 29.5 to 35 | 35 to 38 |
| M2 | R3: 38 to 43.5 | 43.5 to 51.5 | R4: 51.5 to 57 | 57 to 60 |
| M3 | R5: 60 to 65.5 | 65.5 to 73.5 | R6: 73.5 to 79 | 79 to 82 |
| M4 | R7: 82 to 87.5 | 87.5 to 95.5 | R8: 95.5 to 101 | Front walkway 101 to 104 |

R1, R3, R5, R7 vehicles face south; R2, R4, R6, R8 vehicles face north. Build all four aisles across X=13 to 227, including the connector strips and central drive. Side drives intersect at X=5 to 13 and X=227 to 235.

### 5.3 Parking bank template

For bank start `b=20` (west) or `b=124` (east):

| Element | Local X | Width |
|---|---|---:|
| West end island | 0 to 3 | 3 m |
| Stall run A | 3 to 45 | 42 m |
| Middle island / cart collection | 45 to 51 | 6 m |
| Stall run B | 51 to 93 | 42 m |
| East end island | 93 to 96 | 3 m |

`3 + 14×3 + 6 + 14×3 + 3 = 96 m`.

For each of the eight row bands, create fourteen standard stalls in each run using the following deterministic coordinates. The accessible substitutions in §5.4 override the affected standard stalls in R8.

```text
for b in [20, 124]:
  for row in R1..R8:
    for run_offset in [3, 51]:
      for i in 0..13:
        xmin = b + run_offset + 3*i
        xmax = xmin + 3
        ymin, ymax = row bounds in §5.2
        stall_center = (xmin+1.5, (ymin+ymax)/2)
```

### 5.4 Accessible parking substitutions

Use five 12 m-wide replacement blocks in the northernmost row R8 (Y=95.5 to 101). Each replaces four ordinary stalls with two accessible spaces, one shared hatched aisle, and one residual no-parking buffer. This deliberately provides generous accessible-space dimensions for the fictional scene.

For each block starting at `a`, allocate the following X ranges; all have depth 5.5 m:

- Accessible stall A: `[a,a+3.5]`
- Shared hatched access aisle: `[a+3.5,a+6.0]`
- Accessible stall B: `[a+6.0,a+9.5]`
- No-parking residual buffer: `[a+9.5,a+12]`

`3.5 + 2.5 + 3.5 + 2.5 = 12 m`. No parking in the hatched aisle or buffer. All ten spaces are wide enough for the modeled van footprint; designate at least two as van-accessible and provide open vertical clearance. This is a visual design allowance, not a certification of accessibility compliance.

| Block | Bank | X range | Shared aisle X range | Crossing center X |
|---|---|---|---|---:|
| A1 | West | 35 to 47 | 38.5 to 41.0 | 39.75 |
| A2 | West | 83 to 95 | 86.5 to 89.0 | 87.75 |
| A3 | East | 139 to 151 | 142.5 to 145.0 | 143.75 |
| A4 | East | 175 to 187 | 178.5 to 181.0 | 179.75 |
| A5 | East | 199 to 211 | 202.5 to 205.0 | 203.75 |

All five blocks align to existing 3 m stall boundaries. Every shared aisle connects north into a 3 m-wide marked crossing centered on its X coordinate through Y=101 to 112. At the front plaza, connect to the continuous accessible pedestrian strip at Y=112 to 115. Use flush pavement at crossing openings through the parking walkway. Raise adjacent sidewalk surfaces 0.12 m; use 1.5 m-long transitions to the raised plaza (8% slope), with level landings, outside the clear route where needed. Preserve a continuous 1.5 m clear pedestrian path and connect to the nearest store doors. Avoid bollards and wheel stops in access aisles. Detailed grades, drainage and real-world code review are outside scope.

### 5.5 Parking count and area check

| Quantity | Calculation | Result |
|---|---|---:|
| Unmodified stalls | 2 banks × 8 rows × 28 stalls | 448 |
| Standard stalls removed | 5 blocks × 4 stalls | 20 |
| Standard stalls remaining | 448 − 20 | 428 |
| Accessible stalls | 5 blocks × 2 stalls | 10 |
| **Total vehicle spaces** | **428 + 10** | **438** |
| Gross parking-field area | 240 × 85 | 20,400 m² |
| Parking-bank area, including aisles/medians/islands | 2 × 96 × 85 | 16,320 m² |
| Gross standard stall area | 428 × 3 × 5.5 | 7,062 m² |
| Gross accessible stall area | 10 × 3.5 × 5.5 | 192.5 m² |
| Shared access aisles | 5 × 2.5 × 5.5 | 68.75 m² |
| Residual buffers | 5 × 2.5 × 5.5 | 68.75 m² |
| Original all-stall footprint | 448 × 3 × 5.5 | 7,392 m² |

Check: `7,062 + 192.5 + 68.75 + 68.75 = 7,392 m²`. The substitution consumes exactly the same area as the removed stalls.

For the default daytime scene, place 278 vehicles in ordinary stalls and four in accessible stalls, including a suitably designated van. Total parked vehicles = 282 (64.38% occupancy). This leaves 156 unoccupied spaces; moving traffic is additional. A fixed seed should select occupied stalls from the generated IDs. Leave several of the closest spaces empty for visual variety and clear pedestrian routes.

### 5.6 Cart corrals, landscaping, and fixtures

Place one cart corral per bank per module, eight total. Each fits entirely inside the 6 m middle island of that module's south row:

```text
for b in [20,124]:
  for module_start_y in [16,38,60,82]:
    corral X = [b+46.5, b+49.5]
    corral Y = [module_start_y+0.5, module_start_y+5.5]
```

Each is 3 × 5 m, opens north toward its adjacent drive aisle, and replaces that portion of the planted island. Maintain asphalt pedestrian access at the open end; no tree, raised curb or pole across the mouth. Use perimeter rails with 1.0 m height and 0.08 m tube diameter. Place trees only in remaining islands and medians. Use 6 to 8 m tall clustered-canopy trees, with a 4 to 6 m canopy diameter and trunk center at least 0.6 m inside curbs. Canopies may overhang unoccupied margins; keep vehicle clearance where required.

Lamp pole centers: X in `[21.5, 114.5, 125.5, 218.5]`, Y in `[36.5, 58.5, 80.5]` (12 poles), plus four storefront lights in the facade zone as needed. Typical parking pole height 8 m, base 0.55 × 0.55 m. The poles stand in median strips, not parking spaces or traffic lanes.

## 6. Buildings and storefronts

All footprint dimensions are exterior wall-to-wall. Build shared tenant party walls only once. No gaps between the eight adjoining small shops and the anchor supermarket. The smaller shops have a shallower rear wall, while all front facades align at Y=120.

| ID | Tenant / building | X range | Y range | Width × depth | Footprint |
|---|---|---|---|---|---:|
| S01 | Café | 20 to 36 | 120 to 148 | 16 × 28 m | 448 m² |
| S02 | Bakery | 36 to 52 | 120 to 148 | 16 × 28 m | 448 m² |
| S03 | Pharmacy | 52 to 68 | 120 to 148 | 16 × 28 m | 448 m² |
| S04 | Clothing shop | 68 to 84 | 120 to 148 | 16 × 28 m | 448 m² |
| S05 | Pet supplies | 84 to 100 | 120 to 148 | 16 × 28 m | 448 m² |
| S06 | Sporting goods | 100 to 116 | 120 to 148 | 16 × 28 m | 448 m² |
| S07 | Household goods | 116 to 132 | 120 to 148 | 16 × 28 m | 448 m² |
| S08 | Small restaurant | 132 to 148 | 120 to 148 | 16 × 28 m | 448 m² |
| S09 | Bayside Supermarket | 148 to 220 | 120 to 176 | 72 × 56 m | 4,032 m² |
| **Total** | | **20 to 220** | | **200 m frontage** | **7,616 m²** |

Checks: `8×16 + 72 = 200 m`; `8×448 + 4,032 = 7,616 m²`. The supermarket occupies approximately 43,400 ft², comparable to a full-size conventional US supermarket. The overall parking supply is approximately 5.34 spaces per 1,000 ft² of gross building footprint, a plausible generous suburban ratio rather than a legal requirement.

### 6.1 Vertical dimensions

| Element | Z / height |
|---|---|
| Reference road and parking ground | Z = 0.00 m |
| Raised plaza and finished floor | Z = 0.12 m |
| Small shops roof top | Z = 5.62 m (5.50 m above floor) |
| Small shops parapet top | Z = 6.42 m |
| Supermarket general roof top | Z = 7.62 m (7.50 m above floor) |
| Supermarket main parapet | Z = 8.42 m |
| Supermarket entrance arch crest | Z = 10.62 m |
| Main entrance canopy underside | Z = 3.72 m |
| Main entrance canopy top | Z = 4.22 m |
| Main entrance clear door height | 2.50 m above finished floor |
| Main glazing / display-window top | 3.50 m above finished floor |
| Typical small shop canopy underside | Z = 3.32 m |
| Exterior wall design thickness | 0.25 m |
| Interior partition design thickness | 0.15 m |

Use 1.5 to 2.0 m canopy projection over the sidewalk, not over the driving lanes. The supermarket sign uses a simple shopping cart symbol and/or fictional name. Its storefront glazing and entrance arch should identify it at a distance. Do not scale the whole supermarket taller to make the sign prominent.

### 6.2 Supermarket entrance / interior handoff

| Feature | Bounds / location | Size / notes |
|---|---|---|
| Main entry facade feature | X=158 to 192 at Y=120 | 34 m wide, raised arch central to this span |
| Vestibule | X=164 to 176, Y=120 to 125 | 12 × 5 m gross internal planning zone |
| Entrance automatic door | X=165.8 to 168.2 at Y=120 | 2.4 m clear opening |
| Exit automatic door | X=171.8 to 174.2 at Y=120 | 2.4 m clear opening |
| Matching inner doors | Same X openings at Y=125 | Same clear width |
| Canopy | X=158 to 192, Y=118 to 120 | 34 × 2 m projection |
| Reserved main customer floor | X=148.25 to 219.75, Y=125 to 162 | 71.5 × 37 m planning zone, before internal partitions |
| Reserved rear stockroom zone | X=148.25 to 219.75, Y=162 to 175.75 | 71.5 × 13.75 m planning zone |
| Rear delivery door | X=193 to 197 at Y=176 | 4 m service opening |

The space south of the customer floor and outside the vestibule is reserved for front-of-house, checkout, and entry circulation; the final interior plan must respect the exterior shell, door locations, wall thickness and finished floor elevation. Customer aisles can use approximately 2.4 to 3.0 m clear widths and main cross-aisles 3.5 to 4.5 m for filming, subject to the later interior plan. These are clear widths between fixtures, not shelf centerline distances.

### 6.3 Loading area

Reserve the full rear apron from Y=176 to 196. For X=148 to 220, allocate its 20 m depth as follows:

| Sub-band | Y range | Depth |
|---|---|---:|
| Building service apron | 176 to 180 | 4 m |
| Parallel rigid-truck loading band | 180 to 183.5 | 3.5 m |
| Painted separation | 183.5 to 184 | 0.5 m |
| Through service drive | 184 to 192 | 8 m |
| North service verge / clear margin | 192 to 196 | 4 m |
| **Total** | | **20 m** |

Example loading berth: X=186 to 204, Y=180 to 183.5 (18 × 3.5 m). Use a rigid delivery truck up to 10 m long and 2.55 m wide, parked parallel to the rear wall. Goods transfer via the adjacent apron. The separate rear court behind small shops is 128 × 28 m within X=20 to 148 and Y=148 to 176, with connections to the west drive and rear service road.

## 7. Front plaza and opening scene

The continuous storefront plaza covers X=20 to 220, Y=112 to 120: `200 × 8 = 1,600 m²`. It is part of the 1,920 m² full-width band in §4.1. Outside the active storefront span, connect the plaza to perimeter routes without blocking side drives.

Allocate the plaza as follows:

- Y=112 to 115: 3 m continuous pedestrian circulation strip, no permanent obstructions. At marked crossings and accessible connections maintain the specified transitions.
- Y=115 to 120: 5 m storefront zone for entrance approaches, cart staging, small planters, and the introduction. Preserve clear routes in front of each door.
- Main door approach: X=164 to 176, Y=112 to 120; no permanent props in this corridor.
- Intro bay: X=176 to 188, Y=115 to 119.5; 12 × 4.5 m, unobstructed floor with no permanent fixtures. It is beside rather than directly in front of the main automatic doors.
- Cart staging bay west of doors: X=154 to 162, Y=117 to 119.5; 8 × 2.5 m.
- Cart staging bay east of intro: X=198 to 206, Y=117 to 119.5; 8 × 2.5 m.
- Keep columns and bollards out of the door approach, intro bay and marked crossings. Small planter examples: X=150 to 153, Y=117 to 119.5 and X=209 to 212, Y=117 to 119.5. Keep other props in the storefront zone only.

### 7.1 Gameplay start points

Coordinates are ground-contact points; add local floor Z and eye/rig height to camera positions. These are designed game positions, not extracted from the perspective art.

| Marker | X | Y | Ground Z | Orientation / purpose |
|---|---:|---:|---:|---|
| Player spawn | 182 | 115.5 | 0.12 | Initially looks south toward the lot, then turns to Dex |
| Dex intro mark | 177 | 117.5 | 0.12 | Faces player; off the main door approach |
| Bystander 1 | 175 | 118.5 | 0.12 | Near entry, briefly turns toward Dex; keep route mobile |
| Bystander 2 | 185 | 118.5 | 0.12 | Observes the intro from the side |
| Bystander 3 | 190 | 116.5 | 0.12 | Continues past storefront |
| Entry waypoint 1 | 169 | 117 | 0.12 | Dex moves toward the main entry corridor |
| Entry waypoint 2 | 167 | 120 | 0.12 | Through entrance door |
| Entry waypoint 3 | 167 | 125 | 0.12 | Through inner vestibule door |
| James outro mark | 190 | 117.5 | 0.12 | Outside store after the prank |

Initial intro shot horizontal separation: `sqrt((182−177)²+(115.5−117.5)²) = sqrt(29) ≈ 5.385 m`. Camera looks toward vector `(-5,+2)`, or about 291.80° compass bearing (0° north, 90° east). This oblique west-northwest view places the north-facing side of the image toward the storefronts and the south-facing side toward the parking lot. Target a 75 to 85° horizontal field of view; keep the player free to step closer for a medium shot. Starting view deliberately looks away from Dex for the aiming tutorial.

NPC routes must remain dynamic. The listed bystander marks are temporary poses rather than obstacles. The clear pedestrian strip is a real movement route; do not fill it with prop geometry to frame a cinematic shot.

## 8. Public roads and surrounding urban context

### 8.1 Arterial road ring

The public right-of-way (ROW) is 24 m wide on all four sides. Use these non-overlapping rectangles, with corner intersections assigned to the east-west corridors:

| Road | X range | Y range |
|---|---|---|
| South arterial | -24 to 264 | -24 to 0 |
| North arterial | -24 to 264 | 200 to 224 |
| West arterial | -24 to 0 | 0 to 200 |
| East arterial | 240 to 264 | 0 to 200 |

Area check: `2×288×24 + 2×200×24 = 23,424 m² = 71,424 − 48,000`.

Typical cross-section, measured from one outer ROW edge to the other:

```text
3 m sidewalk + 2 m landscaped verge + 3.5 m lane + 3.5 m lane
+ 3.5 m lane + 3.5 m lane + 2 m landscaped verge + 3 m sidewalk = 24 m
```

Four travel lanes = 14 m, with two lanes in each direction and a painted centerline. Lane centerlines are at offsets 6.75, 10.25, 13.75, and 17.25 m from the ROW's minimum transverse coordinate. Paint stripes lie within the road surface. At intersections and driveways replace conflicting landscaping with pavement, marked pedestrian crossings and curb ramps. Use simple traffic signals or signs at arterial corners. The 24 m ROW is a fictional design allocation, not a claim that all suburbs use this section.

### 8.2 Near neighborhood (600 × 600 m)

The following surrounding bands partition the area outside the parcel and its road ring. They provide actual geometry on all four sides so the opening camera view is not the only believable angle.

| Band | X range | Y range | Gross area |
|---|---|---|---:|
| North neighborhood | -180 to 420 | 224 to 400 | 105,600 m² |
| South neighborhood | -180 to 420 | -200 to -24 | 105,600 m² |
| West neighborhood | -180 to -24 | -24 to 224 | 38,688 m² |
| East neighborhood | 264 to 420 | -24 to 224 | 38,688 m² |
| **Total surrounding near land** | | | **288,576 m²** |

Check: `288,576 + 71,424 = 360,000 m²`.

#### North and south neighborhood street layout

Apply this X partition to both north and south bands:

| X range | Width | Type |
|---|---:|---|
| -180 to -24 | 156 m | Developable block |
| -24 to 0 | 24 m | Arterial continuation |
| 0 to 112 | 112 m | Developable block |
| 112 to 128 | 16 m | Local street |
| 128 to 240 | 112 m | Developable block |
| 240 to 264 | 24 m | Arterial continuation |
| 264 to 420 | 156 m | Developable block |
| **Total** | **600 m** | |

North Y partition: `[224,296]` 72 m block, `[296,312]` 16 m local cross street, `[312,400]` 88 m block. South Y partition: `[-200,-128]` 72 m block, `[-128,-112]` 16 m local cross street, `[-112,-24]` 88 m block. Cross streets span the full X band; treat road intersections as the union of surfaces. The 16 m local street at X=112 to 128 joins the arterial at Y=0 or Y=200 opposite the shopping center; it does not pass through the building. At the south junction it aligns with the 8 m mall driveway.

#### West and east neighborhood street layout

Both side bands use the same Y partition:

| Y range | Depth | Type |
|---|---:|---|
| -24 to 0 | 24 m | South arterial continuation |
| 0 to 92 | 92 m | Developable block |
| 92 to 108 | 16 m | Local cross street |
| 108 to 200 | 92 m | Developable block |
| 200 to 224 | 24 m | North arterial continuation |
| **Total** | **248 m** | |

In the west side band, reserve X=-108 to -92 for a 16 m local north-south street. In the east side band, reserve X=332 to 348 for the matching local street. These intersect the central cross streets and meet the north and south arterials at T-junctions. They do not continue through the developable blocks on the other side of those arterials. The 16 m local road cross-section is `2 m sidewalk + 2.5 m verge + 3.5 m lane + 3.5 m lane + 2.5 m verge + 2 m sidewalk = 16 m`. No separate on-street parking strip is counted.

#### Suggested land uses (deterministic)

- North: mostly detached residential homes, with small apartment blocks on the lots immediately beyond the supermarket's rear service area. This is the visible hillside suburb behind the shopping center.
- South: a low commercial frontage strip facing the mall, then homes farther south.
- West: low retail, cafés and small offices with a neighborhood park in one block.
- East: residential homes and low-rise apartments, with one corner convenience shop.
- Reserve the northwest block X=-180 to -24, Y=312 to 400 as a neighborhood park (156 × 88 m). No residential generation in this rectangle.

Use the following placement rules to fill the developable rectangles without random overlaps. Subtract all road polygons first; each resulting rectangle is a block. For a block with width W and depth D, choose its street-facing long side (if no street frontage, retain as green space). The following is an exact modular layout, with lengths measured in the block's own local axes:

```text
Residential module:
  edge margin = 4 m on each side
  lot width = 14 m, lot depth = 28 m
  lots_per_row = floor((frontage_length - 8) / 14)
  occupied_frontage = 14 * lots_per_row
  first_lot_start = 4 + (frontage_length - 8 - occupied_frontage)/2
  each house footprint = 9 m wide × 12 m deep
  house is centered laterally on its lot, 5 m from front lot edge
  rear yard = 28 - 5 - 12 = 11 m
  generate one row facing each opposite street only if D >= 64 m
  with two rows: rear green buffer = D - 8 - 56 = D - 64
  with one row: remaining interior = D - 8 - 28 = D - 36
  if D < 36 m, use pocket green or one small nonresidential building instead
```

House footprint may vary within 8 to 10 m width and 10 to 13 m depth, provided it stays in the allocated lot. Typical one-story house eave 3.0 m, ridge 5.5 m; two-story eave 6.0 m, ridge 8.0 m. Garages are 3.2 × 6 m (one bay) or 6 × 6 m (two bays); integrate them into or alongside the house only if contained within the parcel setbacks. Driveways 3 to 5.5 m wide. Do not generate a garage over an adjoining house.

For a commercial block: 20 m frontage × 35 m depth per lot, building envelope 14 × 18 m, 5 m front setback, 12 m rear open area, 3 m lateral clearances. Use `floor((frontage−8)/20)` lots and center the remainder as above. A 10 × 18 m parking/loading court may occupy the 12 m rear zone only with its 10 m dimension along the depth. If block depth is less than 43 m, omit this module and use landscaping or a smaller building. Commercial buildings 4 to 7 m tall, apartments 9 to 12 m tall. Keep all geometry within its assigned block.

The block rules generate realistic building footprints at the correct scale but are not a detailed subdivision or utility plan. Avoid empty streets and giant blank grass fields near the mall; seed vegetation, sidewalks, fences and houses within these footprints.

### 8.3 Mid-distance context (1,200 × 1,200 m)

Extend the urban environment from the edge of the 600 m square to X=-480 to 720, Y=-500 to 700. The ring outside the near neighborhood is `1,440,000 − 360,000 = 1,080,000 m²`. Use simplified house blocks, tree belts, small low-rise commercial buildings and open recreational grounds. Match the road and parcel dimensions from the near neighborhood; reduce detail rather than compressing the real-world distances.

Reserve a 24 m collector ring at the outer boundary, with north/south edges owning intersections:

| Segment | X range | Y range |
|---|---|---|
| South | -480 to 720 | -500 to -476 |
| North | -480 to 720 | 676 to 700 |
| West | -480 to -456 | -476 to 676 |
| East | 696 to 720 | -476 to 676 |

Extend these roads across the intervening terrain, connecting to the collector ring:

- North: X=-24 to 0, 112 to 128, 240 to 264; Y=400 to 676.
- South: same X corridors; Y=-476 to -200.
- West: Y=-24 to 0, 92 to 108, 200 to 224; X=-456 to -180.
- East: same Y corridors; X=420 to 696.

Match the width and cross-section of each extension to the road it continues. For the remaining mid-distance land, subtract these road areas, then fill each large remaining block with the housing module, commercial module, or low-detail parkland. Add 16 m secondary local streets when an uninterrupted developed block exceeds 160 m in depth, using a subdivision pitch of 120 m where it fits. Any leftover width/depth becomes landscaping rather than a stretched final lot. Stop local streets at a connected road or a visible turning court; never abruptly terminate in a house.

## 9. Distant terrain and horizon

The scene needs an actual surrounding world even if the player cannot reach it. Keep the 1,200 m urban core on a nearly level terrain plane. The 6 km terrain envelope then extends a further 2,400 m on every side. Use broad low hills, tree clusters, scattered housing silhouettes and distant turbines. Do not place scenery on an arbitrary ring of giant vertical billboards immediately behind the parking lot.

### 9.1 Deterministic terrain function

Use the following elliptical hills as a reproducible base heightfield. All centers, radii and heights are in meters. Hills are outside the mid-distance urban core; their support regions do not intersect its interior. Overlapping hills combine using `max`, not addition, to keep heights bounded.

| Hill | Center (X,Y) | Radius X | Radius Y | Peak Z |
|---|---|---:|---:|---:|
| North ridge | (-100, 1250) | 700 | 500 | 110 |
| Northeast ridge | (1050, 1250) | 550 | 500 | 140 |
| East hills | (1350, 200) | 550 | 650 | 95 |
| Southeast hills | (1250, -1150) | 600 | 550 | 85 |
| South hills | (350, -1450) | 700 | 600 | 105 |
| Southwest hills | (-1150, -1250) | 650 | 550 | 120 |
| West hills | (-1350, 150) | 600 | 700 | 100 |
| Northwest hills | (-1150, 1200) | 600 | 550 | 130 |

For hill `i`, compute:

```text
q_i = ((X-cx_i)/rx_i)^2 + ((Y-cy_i)/ry_i)^2
h_i = H_i * max(0, 1-q_i)^2
Z_terrain = max(0, h_1, h_2, ... h_8)
```

The function is zero at and outside every ellipse's boundary, and reaches the specified height at its center. For overlapping hills the outer shape can have a ridge seam; if smoothing is needed, preserve the urban flat area and all listed peak heights. If placing hill homes, select gently sloped patches (target grade ≤10%); flatten individual pads only within their lot and smoothly blend surrounding grade. Distant roads should follow contours, not run straight over a steep crest.

### 9.2 Horizon placement and scale

- From the intro point, nearby stores and houses are the first skyline layer, at true heights of approximately 5 to 12 m. Behind them, cluster trees and place simplified rooftops at 400 to 1,000 m distances on flat/gently sloped ground.
- Place hillside residential clusters at real parcel scale, with 14 m or wider lots; use proxy houses rather than enlarged meshes. Do not populate steep slopes, road surfaces, or hilltops randomly.
- Optional wind turbines, reflecting the concept art: centers `(-100,1250)` and `(1050,1250)`; hub height 65 m above local terrain, blade length 28 m, total maximum tip height 93 m above local terrain. Base Z equals terrain height; use simplified access pads if visible. Turbines are scenery, not gameplay objectives.
- Suggested far-tree dimensions: 6 to 10 m tall, 4 to 7 m canopy width. Distant roof/vegetation silhouettes should follow the same scale. Use blue-green color and atmospheric haze to communicate depth.
- Terrain ends at the 6 km envelope. Use a continuous sky dome and gradual distance haze from approximately 1.5 km, becoming visually opaque by roughly 2.8 km. From any point on the shopping-center parcel, the nearest terrain edge is at least 2,880 m (2.88 km) away. For cameras allowed beyond the parcel, fog distance must be adjusted or terrain streamed beyond the fixed envelope so an edge cannot appear.
- The 6 km footprint is not a literal astronomical horizon. Distant atmosphere, sky, and optional ultra-low-detail ridge silhouettes beyond it complete the view. Never use a visible wall or abrupt plane edge as a boundary.

## 10. Asset scale and placement rules

| Asset | Target dimensions |
|---|---|
| Adult Mii-like avatar | 1.65 to 1.80 m tall, ~2.5 head heights per art guide |
| Dex Daring | 1.75 m tall; about 0.70 m head-height scale within this stylized proportion |
| Typical avatar collision diameter | 0.65 m; visual arms may extend beyond collision hull |
| Camera lens / eye level | 1.50 to 1.60 m above player's feet |
| Shopping cart | 1.05 m long × 0.60 m wide × 1.05 m handle height |
| Shopping cart wheels | 0.125 m diameter |
| Grocery bag | 0.32 × 0.18 × 0.38 m |
| Sedan | 4.60 × 1.80 × 1.45 m (length × width × height) |
| SUV | 4.90 × 1.95 × 1.75 m |
| Rigid truck | 10.0 × 2.55 × 3.8 m |
| Pedestrian bollard | 0.15 m diameter × 0.90 m tall |
| Bench | 1.80 × 0.55 m, 0.45 m seat height |
| Typical storefront door | 0.95 to 1.2 m clear width, 2.1 to 2.4 m height |
| Outdoor litter bin | 0.50 × 0.50 × 0.95 m |
| Parking pole | 8.0 m tall |
| Road marking line | 0.10 to 0.15 m wide |
| Sidewalk curb | 0.12 m tall; lower at access transitions |

Model physical object dimensions faithfully even with rounded edges, simplified materials and oversized heads. The large head is intentional art direction, not permission to enlarge the world. Place a scale-reference person, sedan, cart and door together before dressing the full scene.

## 11. Generation priorities and validation

### 11.1 Geometry build order

1. Create the meter-based world origin, parcel rectangle, road ring and terrain envelope. Verify units with a 1 m calibration cube.
2. Generate all site bands, banks, stall strips, median breaks, drive aisles, and public streets from coordinate tables. Boolean-union intersecting road surfaces or assign non-overlapping polygons; do not stack coplanar pavement.
3. Generate the building footprints and vertical dimensions, shop frontage, loading areas, plaza and doors. Verify all shell boundaries and the indoor/outdoor transition.
4. Generate parking stall markings, accessible replacements, curb openings, cart corrals, lamps, trees and cars. Place props only inside permitted polygons; verify real dimensions.
5. Generate the near-neighborhood street grid and buildings, then the mid-distance extensions and simplified urban blocks. Build terrain and skyline using §9.
6. Apply art direction, lighting and decorative props. Verify geometry before artistic polish. Use instancing and level-of-detail meshes for cars, trees, homes and distant shops.
7. Add player spawn, Dex, bystanders, and NPC navigation. The first level's active gameplay region can be limited to the plaza and store; the rest of the exterior must remain visible and dimensionally consistent. Use diegetic boundaries, distance streaming and appropriate collision rather than scale compression.

### 11.2 Geometry acceptance checklist

- [ ] Parcel is exactly 240 × 200 m; building frontage is 200 m and anchor footprint 72 × 56 m.
- [ ] All Y bands sum to 200 m and all X strips sum to 240 m.
- [ ] Each parking module is 19 m deep; each row has 5.5 m depth; each aisle 8 m clear width.
- [ ] Exactly 428 ordinary and 10 accessible stalls exist, after replacements. No duplicate stalls or stall paint through access aisles.
- [ ] Each aisle connects to all required drives; landscape is cut back at intersections. No pole, corral, planter, or vehicle occupies a clear through-route.
- [ ] The front pedestrian plaza is 8 m deep; the active 3 m corridor remains free of permanent obstacles.
- [ ] The supermarket entry opening and vestibule connect to the interior without a gap, blocked doorway, or mismatched floor elevation.
- [ ] All vehicle and avatar dimensions are within the specified bounds. Shopping carts pass through the store doors.
- [ ] Every generated building footprint is contained within its allocated lot. Roads and buildings have no unintended overlap.
- [ ] The street network connects to the surrounding district; test passenger-car turns and rigid-truck circulation in the engine. The numeric plan does not constitute swept-path verification.
- [ ] Check the opening camera view and a full 360° turn from the spawn, front plaza and center parking lot. No terrain edge, empty void, visibly enlarged scenery or unintended mesh seam.
- [ ] Test navigation across the intended player region, including NPCs and carts. Confirm no terrain holes or unusable intersections.

### 11.3 Arithmetic audit (exact design units)

```text
Parcel                     240 * 200 = 48,000
Parking field depth        4 * 19 + 3 * 3 = 85
Parking banks width        2 * 96 + 8 = 200
Full parking band width    5+8+7+96+8+96+7+8+5 = 240
Parking bank width         3 + 42 + 6 + 42 + 3 = 96
Gross stalls               2 * 8 * 28 = 448
Final stalls               448 - 5 * 4 + 5 * 2 = 438
Final stall footprints     7062 + 192.5 + 68.75 + 68.75 = 7392
Shop row width             8 * 16 + 72 = 200
Building area              8 * 16 * 28 + 72 * 56 = 7,616
Remaining parcel area      48,000 - 7,616 = 40,384
Building + service band    7,616 + 5,824 = 13,440
Outer arterial area        2 * 288 * 24 + 2 * 200 * 24 = 23,424
Near neighborhood area     71,424 + 288,576 = 360,000
Mid context ring           1,440,000 - 360,000 = 1,080,000
Terrain outer ring         36,000,000 - 1,440,000 = 34,560,000
```

All areas above are horizontal plan areas. The site band partition, building footprint and nested world envelopes are distinct accounting systems; never sum them together as though they were independent parcels. Exact arithmetic is validated for the master plan and parking counts. An independent scripted check also verified all 448 original stall footprints, the 20 removed stalls, the 438 final spaces, their non-overlap, all five accessible blocks, the building footprint total, the area partitions, and the hill-support exclusion from the flat urban core. Terrain placement, engine collision, lighting, and vehicle swept paths must be tested during actual scene construction.

## 12. Reference basis and design decisions

### Project references

- `Wii_Sports_Pranks_Art_Style_Guide.md` / uploaded revision `(1)`: stylized character proportions, simple public-space geometry, palette and materials.
- Level 1 supermarket scenario from the conversation: filming tutorial outside, entry into store, three shopping-cart encounters, exit and outro. This supersedes the original park location for this level.
- [Bayside supermarket concept art](../source_assets/design_references/bayside-supermarket-concept.png) shows the facade, strip of shops, parking field, hills, foliage, and introductory composition.

### External dimensional references

These are realism benchmarks, not jurisdictional obligations for the fictional country of Bluewater. All final design dimensions are explicitly authored in this document.

- City of Carson, California, [automobile parking lot design, §9162.51](https://ecode360.com/48529897): suggested nonresidential 90° layout uses 9 × 18 ft stalls and a 26 ft aisle (approximately 2.74 × 5.49 m and 7.92 m). The selected 3.0 × 5.5 m and 8.0 m dimensions are deliberately rounded upward for convenient modeling.
- FMI, [Food Industry Facts](https://www.fmi.org/our-research/food-industry-facts): reported average US supermarket size in 2025 was 42,272 ft², close to the 43,400 ft² anchor proposed here.
- U.S. Access Board, [ADA parking spaces, §502](https://www.access-board.gov/ada/chapter/ch05/) and [parking guide](https://www.access-board.gov/ada/guides/chapter-5-parking/): typical accessible parking design uses marked wider spaces and adjacent access aisles; the layout intentionally reserves 3.5 m spaces and 2.5 m shared aisles. Actual slope, distribution, signs, clearance, accessibility and building-code compliance require professional review if adapted to real construction.
- NACTO, [Lane Width](https://nacto.org/publication/urban-street-design-guide/street-design-elements/lane-width/): urban travel lanes commonly use roughly 10 to 11 ft widths. The proposed 3.5 m arterial lanes and 3.5 m local lanes are generous suburban design choices, not a recommendation for real streets.

### Decisions made for this version

The 240 × 200 m site, eight neighboring shops, 438 spaces, exact road orientation, locations of the entrance and filming bay, 600 m neighborhood, 1.2 km urban context, and 6 km terrain envelope were not specified in the concept art or by the user. They are proposed dimensions selected for a large, coherent, recognizable suburban shopping center. They can be revised, but revisions must update dependent coordinates and arithmetic together. The dimensional plan takes precedence over the illustration's perspective exaggeration.

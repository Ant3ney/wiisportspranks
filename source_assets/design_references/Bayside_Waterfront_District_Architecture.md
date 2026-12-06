# Bayside Waterfront District — Architectural Master Plan

**Wii Sports Pranks | Environment specification 1.0 | Units: meters**

This is the source of truth for constructing the second reusable environment. The companion `Bayside_Waterfront_District_Overview.svg` is generated from the same coordinates. It is a north-up, orthographic drawing, not perspective concept art. Main-map geometry is to scale; label sizes and line weights are illustrative. The numbered parcel/feature IDs match this document.

## 1. Intent and non-negotiable scale

Build a prosperous, sunny coastal district with a real commercial downtown, waterfront promenade, full marina, ferry terminal, civic square, detached residential neighborhoods, public recreation facilities and a large festival stadium. Preserve the bright Wii Sports-style architecture and approximately 2.5-head-tall Mii-like characters. Scale simplification means reducing mesh detail, **never shrinking a building, room, lot, road, playing surface or street to a miniature**.

The campaign already establishes Bayside, Bluewater, Sunshore, Pebble Island, the Friendship Cup, Bev's café, the marina, the ferry, the civic center and the sports shelter. The new geography below is a proposed consolidated version of those locations, not a claim that the original story contained these coordinates. Reuse the district for ordinary pranks, pursuits, the armed incident, evacuation, and the finale. The existing supermarket remains a separate suburban map; connect it narratively by road rather than duplicating it here.

### Mandatory scale check before art production

- Import a 1 × 1 × 1 m calibration cube, a 1.75 m Dex model and a 4.6 × 1.8 m sedan. Verify actual engine world bounds; never scale the entire level or player to compensate for a unit error.
- The standard detached house must be a 14 × 16 m exterior footprint, not a 6 × 6 m prop. Its actual ground-floor usable envelope is 13.5 × 15.5 m. A two-story variant adds a 14 × 12 m upper floor.
- Bev's café occupies 36 × 34 m. The ferry terminal is 150 × 60 m. The indoor recreation center is 96 × 68 m. The stadium is 260 × 200 m. These are hard dimensions.
- Use real-sized court markings, furniture, boats, cars, doors and stairs. Check the interior shell and finished clear dimensions before placing furniture. Do not use oversized walls, furniture or characters to make a space seem full.
- At 4 m/s, crossing the 1,600 m waterfront would take 400 seconds (6 min 40 sec), ignoring obstacles. The district is not intended to be traversed in its entirety in every scenario; stream/select scenario regions, not a smaller substitute map.

## 2. Coordinate system and world extents

`X` east, `Y` north, `Z` up. Origin `(0,0,0)` is the southwest land corner at mean sea level. A rectangle is `[Xmin,Xmax] × [Ymin,Ymax]`. Width and depth are differences of bounds; shared boundaries have zero area. All coordinates are world meters. Default finished road surface Z=2.40; curb/sidewalk Z=2.55; building finished floor Z=2.55 unless specified. Water plane Z=0.00. Ocean bottom is a separate mesh, not playable pavement. Do not mistake a water planning rectangle for an island.

Engine conversion: Unreal centimeters = world meters ×100; Unity-style meters = `(X,Z,Y)` with the appropriate handedness transform. Maintain one conversion at import. Use 0.1 m grid for planning and 0.01 m for detailed interiors/sports markings. Keep all decimals, particularly court lines and track curves.

| Layer | X range | Y range | Size | Area |
| --- | --- | --- | --- | --- |
| Detailed land | 0–1,600 | 0–1,200 | 1,600 × 1,200 m | 1,920,000 m² |
| Detailed harbor/water | 0–1,600 | −600–0 | 1,600 × 600 m | 960,000 m² |
| Detailed land + water | 0–1,600 | −600–1,200 | 1,600 × 1,800 m | 2,880,000 m² |
| Near context | −1,200–2,800 | −1,200–2,800 | 4 × 4 km | 16 km² |
| Full terrain/ocean envelope | −5,200–6,800 | −6,000–6,000 | 12 × 12 km | 144 km² |

The land area is 4× the earlier 800 × 600 m concept and 40× the 240 × 200 m strip-mall parcel. Detailed land and water are 6× that earlier 800 × 600 m rectangle. Context envelopes include the core; never add them together. Use distance-based detail and streamed cells (suggested 200 × 200 m), but keep the map coordinate system fixed.

## 3. Master land subdivision

All blocks are bounded by public roads except along the waterfront, where they meet the pedestrian promenade. Row labels south to north: F = waterfront frontage, D = downtown, M = middle district, N = north district. Column numbers 1–4 west to east. Horizontal roads own intersections; vertical roads occupy only the four non-road Y bands. Interior roads are children of their blocks, not additional land area.

| X band | X range | Width (m) |
| --- | --- | --- |
| West edge street | 0–20 | 20 |
| Block 1 | 20–390 | 370 |
| Harbor Avenue | 390–418 | 28 |
| Block 2 | 418–790 | 372 |
| Central Avenue | 790–818 | 28 |
| Block 3 | 818–1,180 | 362 |
| Sports Avenue | 1,180–1,208 | 28 |
| Block 4 | 1,208–1,580 | 372 |
| East edge street | 1,580–1,600 | 20 |

| Y band | Y range | Depth (m) |
| --- | --- | --- |
| Promenade | 0–24 | 24 |
| F | 24–210 | 186 |
| Waterfront Boulevard | 210–238 | 28 |
| D | 238–490 | 252 |
| Main Street | 490–518 | 28 |
| M | 518–810 | 292 |
| Neighborhood / festival boulevard | 810–834 | 24 |
| N | 834–1,180 | 346 |
| North boundary street | 1,180–1,200 | 20 |

X check: `20+370+28+372+28+362+28+372+20 = 1600`. Y check: `24+186+28+252+28+292+24+346+20 = 1200`.

| Block | Land use | X range | Y range | Size (m) | Gross area (m²) |
| --- | --- | --- | --- | --- | --- |
| F1 | Boardwalk shops & hotels | 20–390 | 24–210 | 370 × 186 | 68,820 |
| F2 | Harbor square & market | 418–790 | 24–210 | 372 × 186 | 69,192 |
| F3 | Waterfront park & boat services | 818–1,180 | 24–210 | 362 × 186 | 67,332 |
| F4 | Ferry terminal | 1,208–1,580 | 24–210 | 372 × 186 | 69,192 |
| D1 | West commercial quarter | 20–390 | 238–490 | 370 × 252 | 93,240 |
| D2 | Civic center | 418–790 | 238–490 | 372 × 252 | 93,744 |
| D3 | East commercial quarter | 818–1,180 | 238–490 | 362 × 252 | 91,224 |
| D4 | Service & logistics district | 1,208–1,580 | 238–490 | 372 × 252 | 93,744 |
| M1 | Southwest housing | 20–390 | 518–810 | 370 × 292 | 108,040 |
| M2 | South-central housing | 418–790 | 518–810 | 372 × 292 | 108,624 |
| M3 | Public recreation center | 818–1,180 | 518–810 | 362 × 292 | 105,704 |
| M4 | Festival practice fields | 1,208–1,580 | 518–810 | 372 × 292 | 108,624 |
| N1 | Northwest housing | 20–390 | 834–1,180 | 370 × 346 | 128,020 |
| N2 | North-central housing | 418–790 | 834–1,180 | 372 × 346 | 128,712 |
| N3 | Athletics & training grounds | 818–1,180 | 834–1,180 | 362 × 346 | 125,252 |
| N4 | Friendship Cup stadium | 1,208–1,580 | 834–1,180 | 372 × 346 | 128,712 |

**Area audit:** blocks = 1,588,176 m²; primary roads = 293,424 m²; promenade = 38,400 m². Their sum = 1,920,000 m². The four sports campus blocks M3/M4/N3/N4 total **468,292 m² (46.83 hectares)**, excluding public roads between them. No double-counted intersections.

### Road cross-sections and access

All cross-sections are symmetric unless stated; build sidewalks and trees in their allocated strips, not in traffic lanes. Coordinate rectangles represent rights of way, not asphalt alone.

| ROW | Cross-section (m), edge to edge | Check |
| --- | --- | --- |
| 28 m arterial | 4 sidewalk + 2 verge + 2.5 parking/loading + 3.25 lane + 4.5 median/turn zone + 3.25 lane + 2.5 parking/loading + 2 verge + 4 sidewalk | 28 |
| 24 m boulevard | 3 sidewalk + 2 verge + 2.5 parking + 3.5 lane + 2 median + 3.5 lane + 2.5 parking + 2 verge + 3 sidewalk | 24 |
| 20 m local/edge | 2.5 sidewalk + 1.5 verge + 2.5 parking + 3.5 lane + 3.5 lane + 2.5 parking + 1.5 verge + 2.5 sidewalk | 20 |
| 8 m internal access | 4 + 4 two-way lanes, adjacent pedestrian route separate | 8 |

At intersections terminate parking and planted medians; use a connected road mesh, painted crossings, curb ramps, and turn geometry. Typical curb return radius 6 m on local streets, 9 m at major junctions, subject to engine collision/swept-path testing. Main roadway centerlines sit at the midpoint of each ROW. Arterials are urban boulevards, not freeways. No driveway crosses the promenade; at Y=24, north–south roads terminate at the frontage pedestrian zone. All block access openings shown below connect to the respective adjacent road. Continue sidewalks through driveways, and reserve accessible crossings. The 8 m service lanes in downtown are low-speed access, not primary roads.

### General surface ownership

Unassigned land inside each block is usable landscaping, pedestrian paths, frontage or service space according to adjacent use. Connect a 4 m clear pedestrian perimeter along each block edge where geometry permits; when a road/access interrupts it, mark a crossing. Use a 3 m path between buildings and nearby sidewalks. The housing lots and road child polygons partition only part of residential blocks; leftover land remains green or public paths, never more tiny buildings. Explicit feature rectangles are authoritative. Do not add a second building on top of them.

## 4. Waterfront and downtown feature coordinates

The following feature coordinates use the same master datum. Heights are above local finished ground, not absolute Z. The four named residential blocks are specified parametrically in §6; the sports campus in §7. Footprints are gross exterior dimensions. Terraces, plazas, and access drives are open to sky. All gaps not explicitly assigned are circulation and planting.

### F1 — Boardwalk shops & hotels

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| B01 Bev’s café | 40–76 | 40–74 | 36 × 34 | 8 | 36 × 34 m; detailed interior; 2 floors; entrance south |
| B02 Boardwalk retail / restaurant | 90–124 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B03 Boardwalk retail / restaurant | 138–172 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B04 Boardwalk retail / restaurant | 186–220 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B05 Boardwalk retail / restaurant | 234–268 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B06 Boardwalk retail / restaurant | 282–316 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B07 Boardwalk retail / restaurant | 330–364 | 40–80 | 34 × 40 | 9 | Two stories; entrance south |
| B08 Café outdoor terrace | 40–76 | 26–39 | 36 × 13 | — | Furniture clustered; 4 m clear path |
| B09 Waterfront hotel | 255–365 | 110–194 | 110 × 84 | 16 | Four floors; 110 × 84 m; ground-floor public areas |
| B10 Shop loading court | 40–240 | 86–104 | 200 × 18 | — | yard |
| B11 Boardwalk visitor parking | 40–240 | 112–190 | 200 × 78 | — | parking |
| B12 West parking access | 20–40 | 144–152 | 20 × 8 | — | access |
| B13 Hotel forecourt | 255–365 | 86–110 | 110 × 24 | — | plaza |
| B14 Loading access | 20–40 | 90–98 | 20 × 8 | — | access |
| B15 Hotel forecourt access | 365–390 | 94–102 | 25 × 8 | — | access |

### F2 — Harbor square & market

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| P01 Harbor square / fountain plaza | 438–618 | 40–152 | 180 × 112 | — | 180 × 112 m; fountain center (528,96), radius 12 m |
| P02 Waterfront market hall | 640–770 | 46–116 | 130 × 70 | 12 | 130 × 70 m; public food hall and vendors |
| P03 Visitor center | 640–710 | 136–192 | 70 × 56 | 9 | 70 × 56 m; 2 floors |
| P04 Market garden | 722–770 | 136–192 | 48 × 56 | — | green |
| P05 Harbor square north lawn | 438–618 | 164–198 | 180 × 34 | — | green |

### F3 — Waterfront park & boat services

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| W01 Waterfront park | 838–1,038 | 38–196 | 200 × 158 | — | 200 × 158 m; play lawn, palms and 4 m paths |
| W02 Boat service building | 1,058–1,160 | 48–108 | 102 × 60 | 9 | 102 × 60 m |
| W03 Boat service yard | 1,058–1,160 | 120–190 | 102 × 70 | — | yard |
| W04 Boat yard access | 1,160–1,180 | 150–158 | 20 × 8 | — | access |

### F4 — Ferry terminal

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| T01 Passenger ferry terminal | 1,260–1,410 | 45–105 | 150 × 60 | 12 | 150 × 60 m; passenger hall and ticketing |
| T02 Terminal arrivals plaza | 1,260–1,410 | 24–45 | 150 × 21 | — | plaza |
| T03 Terminal parking | 1,228–1,450 | 120–200 | 222 × 80 | — | parking |
| T04 Terminal parking access | 1,208–1,228 | 154–162 | 20 × 8 | — | access |
| T05 Bus forecourt / circulation | 1,460–1,560 | 40–200 | 100 × 160 | — | 100 × 160 m; 8 m loop road, six bus bays |
| T06 Bus access | 1,560–1,580 | 154–162 | 20 × 8 | — | access |
| T07 Terminal east pedestrian court | 1,410–1,450 | 45–105 | 40 × 60 | — | plaza |

### D2 — Civic center

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| C01 Bayside town hall | 455–535 | 390–456 | 80 × 66 | 15 | 80 × 66 m; three floors; main entrance south |
| C02 Civic square | 438–618 | 260–372 | 180 × 112 | — | 180 × 112 m; ceremony and public events |
| C03 Public library | 650–770 | 388–466 | 120 × 78 | 14 | 120 × 78 m; three floors |
| C04 Press / event annex | 645–765 | 260–332 | 120 × 72 | 12 | 120 × 72 m; two floors |
| C05 Civic visitor parking | 640–770 | 338–380 | 130 × 42 | — | parking |
| C06 Civic parking access | 770–790 | 349–357 | 20 × 8 | — | access |
| C07 Town hall approach | 455–535 | 372–390 | 80 × 18 | — | plaza |
| C08 Library public garden | 550–632 | 390–466 | 82 × 76 | — | green |

### D4 — Service & logistics district

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| L01 Service / logistics warehouse | 1,228–1,358 | 260–330 | 130 × 70 | 11 | Clear internal height 8 m |
| L02 Service / logistics warehouse | 1,420–1,560 | 260–330 | 140 × 70 | 11 | Clear internal height 8 m |
| L03 Service / logistics warehouse | 1,228–1,358 | 390–460 | 130 × 70 | 11 | Clear internal height 8 m |
| L04 Service / logistics warehouse | 1,420–1,560 | 390–460 | 140 × 70 | 11 | Clear internal height 8 m |
| L05 Service cross street | 1,208–1,580 | 348–372 | 372 × 24 | — | access |
| L06 Service north connector | 1,372–1,400 | 372–490 | 28 × 118 | — | access |
| L07 Service south connector | 1,372–1,400 | 238–348 | 28 × 110 | — | access |
| L08 South loading apron | 1,228–1,358 | 330–348 | 130 × 18 | — | yard |
| L09 North loading apron | 1,228–1,358 | 372–390 | 130 × 18 | — | yard |
| L10 South loading apron | 1,420–1,560 | 330–348 | 140 × 18 | — | yard |
| L11 North loading apron | 1,420–1,560 | 372–390 | 140 × 18 | — | yard |

### D1 and D3 — commercial quarters (80 substantial buildings total)

Each block has 40 standalone mixed-use buildings arranged along public streets and an internal retail street; a 4 m gap separates consecutive building shells. Each has a 26 × 36 m footprint (936 m²), 2–3 floors and a front entrance oriented toward the appropriate street. They are not tiny decorative stalls. Reserve a 6 m pedestrian frontage where available, use rear alleys for servicing, and provide an open 4 m path from every front door to a public sidewalk.

Generate the following exact pattern for each block with bounds `(x0,x1,238,490)`:

```text
mid = (x0+x1)/2
N-S local road = [mid-10,mid+10] × [238,490]
for half in [(x0,mid-10),(mid+10,x1)]:
  l,r = half
  E-W local road = [l,r] × [355,375]
  start = l+(r-l-146)/2
  for row in [(252,288,S),(313,349,N),(381,417,S),(440,476,N)]:
    for i in 0..4:
      footprint = [start+30*i,start+30*i+26] × [row.ymin,row.ymax]
  rear service lanes = [l,r] × [296,304] and [424,432]
```

Five buildings use `5×26 + 4×4 = 146 m` per row; four rows × two halves × five buildings = 40 per block. Every row faces a public road or the internal 20 m street. Allocate cafés, restaurants, clothing, pharmacy, convenience shop, bank, office lobbies and apartment entrances. Keep every fixed building rectangle; vary façades, roof forms and tenancy without reducing its footprint. Choose a few buildings with active ground floors as detailed interiors. Other buildings may have convincing window interiors and locked doors; avoid an empty, walk-through façade.

## 5. Architectural interiors (mandatory playable scale)

This is a planning-level room/zone schedule, not a structural or life-safety drawing. Model exterior walls 0.30 m thick for commercial buildings (0.40 m for sports halls, 0.25 m houses); all coordinates below refer to **clear floor zones**, so walls/partitions go in the specified gaps, not inside them. Local `(u,v)` starts at the building's southwest exterior corner and follows world X/Y. Build the outer shell exactly, with real interior floors and ceilings, door openings and navigation. Keep at least 2 m main interior paths in small shops, 3–5 m in halls. Use doors at least 1.0 m clear for single public doors, 2.4–3.6 m for major public pairs; sports/terminal hall entrances 4–6 m where specified. All interior rectangles are non-overlapping child zones. Remaining clear interior is circulation, support, storage and wall allowance; no invented exterior scale changes.

### B01 — Bev's café (36 × 34 m)

Ground floor gross 1,224 m² (13,175 ft²), clear envelope `[0.3,35.7] × [0.3,33.7]` = 35.4 × 33.4 m. This is a substantial café/restaurant with kitchen and event/shelter capacity, not a tiny kiosk. Two floors; ground clear height 3.8 m, upper clear height 3.1 m; the upper floor may be staff/storage or public seating. Main entrance centered at local u=18 on south wall, 3 m clear. Doors to terrace connect at finished grade.

| Zone | Local u | Local v | Clear dimensions |
| --- | --- | --- | --- |
| Public dining | 0.3–24.3 | 0.3–21.3 | 24 × 21 m |
| Order counter / queuing | 24.5–35.7 | 0.3–21.3 | 11.2 × 21 m |
| Kitchen / prep | 0.3–20.3 | 21.5–33.7 | 20 × 12.2 m |
| Storage / staff | 20.5–27.5 | 21.5–33.7 | 7 × 12.2 m |
| Restrooms / stairs | 27.7–35.7 | 21.5–33.7 | 8 × 12.2 m |

Use 0.2 m partitions at gaps. Provide openings between kitchen/counter, dining/counter and lobby/restroom; avoid solid partitions across the public dining-to-counter interface. Tables 0.8 × 0.8 m or 1.2 × 0.8 m; keep 1.5 m secondary circulation and a 3 m route from entrance to order area. Terrace is 36 × 13 m outdoors and independent of the internal area.

### Typical D1/D3 large shop (26 × 36 m)

Clear envelope `[0.3,25.7] × [0.3,35.7]` = 25.4 × 35.4 m. For a south-facing store use sales area `[0.3,25.7] × [0.3,25.3]` (25.4 × 25 m); 0.2 m partition; rear stockroom `[0.3,17.3] × [25.5,35.7]`; staff/WC/stairs `[17.5,25.7] × [25.5,35.7]`. Mirror v about 18 m for north-facing stores. Place 3 m entrance in center of frontage, 1.5 m rear staff entrance and 3 m stock door as needed. Ground clear ceiling 3.8 m, upper 3.0 m; intermediate slab 0.3 m. Shelves typically 0.6–1.0 m deep, 1.5–1.8 m tall, with 2.4–3 m customer aisles. Do not make rows wider than the available clear room.

### C01 — town hall (80 × 66 m)

Gross 5,280 m² per floor. Clear envelope 79.4 × 65.4 m. Ground clear height 4.5 m, upper floors 3.4 m; total 3 floors. Main 4.8 m paired entry at u=40, south wall, opening to the civic square approach.

| Zone | u | v | Clear size |
| --- | --- | --- | --- |
| Lobby / exhibition | 20–60 | 0.3–18 | 40 × 17.7 |
| West public service | 0.3–19.8 | 0.3–31 | 19.5 × 30.7 |
| East public service | 60.2–79.7 | 0.3–31 | 19.5 × 30.7 |
| Council chamber | 20–60 | 18.2–48 | 40 × 29.8 |
| West staff / stairs | 0.3–19.8 | 31.2–65.7 | 19.5 × 34.5 |
| East staff / stairs | 60.2–79.7 | 31.2–65.7 | 19.5 × 34.5 |
| Rear conference support | 20–60 | 48.2–65.7 | 40 × 17.5 |

Maintain a 4 m circulation route through the lobby and connect each wing through 2.4 m openings. The council chamber is large enough for chairs, a 3 m audience aisle and a broad dais. Office subdivisions are optional; use at least 3 × 4 m private rooms and a 2 m corridor, not compressed cells. C04 press annex is a second large venue: 120 × 72 m; reserve a 60 × 40 m clear press floor, 5 m perimeter routes, backstage and restrooms in the remaining interior.

### T01 — ferry terminal (150 × 60 m)

Gross 9,000 m². Clear envelope `[0.3,149.7] × [0.3,59.7]`; main hall clear height 8 m; roof top 12 m. The ferry faces the shore-side south doors; landside entrance north. Terminal north and south main entrances centered at u=126 (world X=1386), 6 m clear. Keep a continuous 6 m circulation strip through every stage of the terminal. Main hall can have glazing, visible overhead beams and signs but no solid wall across the principal route.

| Zone | u | v | Clear size |
| --- | --- | --- | --- |
| Ticketing / information | 0.3–38 | 30.2–59.7 | 37.7 × 29.5 |
| Landside lobby / circulation | 38.2–149.7 | 30.2–59.7 | 111.5 × 29.5 |
| Retail / café waiting | 0.3–38 | 0.3–30 | 37.7 × 29.7 |
| Waiting lounge | 38.2–109.8 | 0.3–30 | 71.6 × 29.7 |
| Boarding hall | 110–149.7 | 0.3–30 | 39.7 × 29.7 |

The marked pedestrian connection runs from the terminal south doors through T02 to the promenade and ferry pier; no stairs or furniture across the path. North-side approach from parking must include marked crossing over the parking collector and walkway to the terminal's north doors. Other terminal access is via the east forecourt. Interior glass walls and support rooms must preserve the 6 m route.

### Other substantial buildings

- B02–B07 waterfront stores: 34 × 40 m shells; clear 33.4 × 39.4 m. Public sales/dining zone `[0.3,33.7] × [0.3,28.3]`; 0.2 m partition; rear support strip `[0.3,33.7] × [28.5,39.7]` (11.2 m deep). Public doors centered on south facade, 3 m clear. Reuse actual 2.4–3 m aisles and the café furniture scale.
- Waterfront market hall P02: clear 129.4 × 69.4 m; create a 10 m central spine with 6 × 8 m stall modules on each side, 4 m secondary aisles, and at least a 15 m food court band. Subdivide only within the shell, preserve the public perimeter circulation.
- Hotel B09: four floors, 110 × 84 m shell; playable lobby 50 × 24 m, restaurant 35 × 24 m; use 2.4 m hotel corridors and 5 × 8 m typical guest-room modules when interiors are needed. Keep a visible lobby from the street. Do not require all guest rooms to be playable.
- Library C03: clear 119.4 × 77.4 m; reserve 60 × 40 m main reading hall, 3 m primary aisles, meeting rooms and staircase core outside it.
- Boat service W02 and warehouses L01–L04: large open service interiors; use 4–6 m clear loading doors, 8 m high clear spaces where specified, no automatic generation of miniature shed models.
- All multistory buildings: main stairs 1.8–2.4 m clear, nominal riser 0.17 m, tread 0.28 m; e.g. 20 risers ×0.17 =3.4 m floor-to-floor with two 10-riser flights, adjust landing and number of risers to actual story height. Build real floors and check headroom. Include ramps/lifts where appropriate. Detailed MEP, structure and egress capacity are outside this game plan.

## 6. Residential districts — full-size houses and lots

Four separate residential blocks total 352 detached houses. The house design deliberately exceeds a typical small starter home: 224 m² gross footprint, with optional 168 m² upper floor. A two-story model is 392 m² gross (4,219 ft²), including garage/structure, not a claim about net living area. Lot area 800 m² (8,611 ft²). The large lots and houses are deliberate, not inflated character scale. Lots front local streets, not the principal arterials.

Generate exact coordinates for each block M1, M2, N1, N2 from §3:

```text
x0,x1,y0,y1 = block bounds
H = y1-y0
mid = (x0+x1)/2
N-S collector = [mid-10,mid+10] × [y0,y1]
for half in [(x0,mid-10),(mid+10,x1)]:
  l,r = half
  for offset in [8,108,208] + ([308] if H==346 else []):
    local road = [l,r] × [y0+offset,y0+offset+20]
  n = floor((r-l-12)/20)  # 8 for each half
  start = l+(r-l-20*n)/2
  bands = [(28,S),(68,N),(128,S),(168,N),(228,S)]
  if H==346: append (268,N)
  for j,(offset,face) in bands (1-indexed):
    for i in 0..n-1:
      x=start+20*i; y=y0+offset
      lot = [x,x+20] × [y,y+40]
      hy = y+7 if face==S else y+17
      house = [x+3,x+17] × [hy,hy+16]
      upper_floor = 14×12 m if (i+j)%5 < 3, else none
```

North-facing house layout is the south-facing template reflected in its local lot. Front yard =7 m, house depth=16 m, back yard=17 m; `7+16+17=40`. Side yards =3 m each; `3+14+3=20`. Front 6 m-wide driveway spans the 7 m front setback and connects to the 7 m carriageway zone within the 20 m local ROW (use driveway curb cuts, never replace all verges). Houses are 5.8 m roof ridge one story or 9 m roof ridge two stories, with eaves approximately 3.2 m or 6.4 m. The upper floor fits within the lower footprint with a 4 m front setback (mirror for north). Garage is inside the main shell, never a second overlapping external building.

| Block | Lots/row | Rows | Houses | Gross lot area |
| --- | --- | --- | --- | --- |
| M1 | 16 | 5 | 80 | 64,000 |
| M2 | 16 | 5 | 80 | 64,000 |
| N1 | 16 | 6 | 96 | 76,800 |
| N2 | 16 | 6 | 96 | 76,800 |

### House floor plan, south-facing example

Gross ground 224 m². With 0.25 m exterior walls, clear rectangle `[0.25,13.75] × [0.25,15.75]` is 209.25 m² before interior partitions. Use a 6 m clear garage width and two-car driveway.

| Room / zone | u | v | Size (m) |
| --- | --- | --- | --- |
| Two-car garage | 0.25–6.25 | 0.25–6.75 | 6 × 6.5 |
| Entry / office / stair zone | 6.4–13.75 | 0.25–6.75 | 7.35 × 6.5 |
| Living / dining | 0.25–8.25 | 6.9–15.75 | 8 × 8.85 |
| Kitchen / utility / bedroom zone | 8.4–13.75 | 6.9–15.75 | 5.35 × 8.85 |

The three interior partition bands are 0.15 m wide; use actual openings connecting rooms. For single-story units subdivide the entry and utility zones into bathroom/bedrooms with a 1.2–1.5 m hall; for two-story units place the bedrooms upstairs. Floor-to-floor 3.2 m, clear ceiling 2.85 m. Garage door 5.0 m clear; interior doors 0.9 m clear, main door 1.1 m. Use a 1.1 m wide stair with 19 risers of 3.2/19 ≈0.1684 m and 0.28 m treads; landing and headroom must be checked in engine. Do not attempt to populate all 352 interiors; fully model a representative set for playable routes, generate believable façades for the rest.

## 7. Sports and festival campus

The sports complex is a real district-scale campus, not a single little gym. Its four blocks cover 46.83 ha of contiguous surrounding land-use blocks separated by public streets. Sport dimensions below refer to actual playing lines, with generous space outside them. Preserve the extra room for NPCs and first-person filming.

### M3 — Public recreation center

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| R01 Indoor recreation center | 842–938 | 542–610 | 96 × 68 | 14 | 96 × 68 m; two full basketball court envelopes, lobby, support |
| R02 Aquatics center | 960–1,070 | 542–622 | 110 × 80 | 13 | 110 × 80 m; 50 × 25 m main pool |
| R03 Recreation parking | 1,082–1,162 | 542–622 | 80 × 80 | — | parking |
| R04 Recreation parking access | 1,162–1,180 | 576–584 | 18 × 8 | — | access |
| R05 Eight tennis courts | 842–922 | 640–716 | 80 × 76 | — | tennis |
| R06 Four outdoor basketball courts | 944–1,016 | 650–694 | 72 × 44 | — | basketball |
| R07 Festival / picnic lawn | 1,030–1,160 | 640–778 | 130 × 138 | — | green |
| R08 Recreation approach plaza | 842–1,070 | 624–636 | 228 × 12 | — | plaza |
| R09 Clubhouse / changing rooms | 842–922 | 740–782 | 80 × 42 | 8 | 80 × 42 m; public support |
| R10 Skate / multipurpose park | 944–1,016 | 720–782 | 72 × 62 | — | plaza |

### M4 — Festival practice fields

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| E01 Festival practice pitch | 1,230–1,350 | 550–632 | 120 × 82 | — | field |
| E02 Festival practice pitch | 1,380–1,500 | 550–632 | 120 × 82 | — | field |
| E03 Event parking | 1,230–1,470 | 676–780 | 240 × 104 | — | parking |
| E04 Event parking access | 1,208–1,230 | 724–732 | 22 × 8 | — | access |
| E05 Festival operations building | 1,490–1,560 | 665–785 | 70 × 120 | 10 | 70 × 120 m; event storage and media support |
| E06 Festival assembly plaza | 1,230–1,480 | 642–666 | 250 × 24 | — | plaza |
| E07 Training / medical pavilion | 1,520–1,560 | 550–632 | 40 × 82 | 7 | 40 × 82 m |
| E08 Festival operations access | 1,560–1,580 | 740–748 | 20 × 8 | — | access |

### N3 — Athletics & training grounds

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| A01 Community athletics track grounds | 846–1,152 | 868–1,050 | 306 × 182 | — | track |
| A02 Training pitch west | 842–962 | 1,070–1,152 | 120 × 82 | — | field |
| A03 Training pitch east | 1,032–1,152 | 1,070–1,152 | 120 × 82 | — | field |
| A04 Athletics changing rooms | 966–1,028 | 1,070–1,152 | 62 × 82 | 8 | 62 × 82 m |

### N4 — Friendship Cup stadium

| ID / feature | X range | Y range | Size (m) | Height (m) | Notes |
| --- | --- | --- | --- | --- | --- |
| S01 Friendship Cup stadium | 1,264–1,524 | 890–1,090 | 260 × 200 | 34 | 260 × 200 m, track, football pitch, spectator bowl and concourse |
| S02 Stadium entry plaza | 1,240–1,550 | 850–884 | 310 × 34 | — | plaza |
| S03 Stadium north service court | 1,240–1,550 | 1,100–1,160 | 310 × 60 | — | yard |
| S04 Service court east access | 1,550–1,580 | 1,120–1,128 | 30 × 8 | — | access |

### R01 indoor recreation center — exact internal planning zones

96 × 68 m shell; gross 6,528 m². 0.4 m outer walls, clear envelope `[0.4,95.6] × [0.4,67.6]`. Roof top 14 m, sports hall clear height 10 m. Main entrance 4.8 m clear at u=36 south. Lobby front strip v=0.4–14.4; 0.2 m partition; sports floor u=0.4–72.4, v=14.6–67.6 (72 × 53 m). Support wing u=72.6–95.6, v=14.6–67.6 (23 × 53 m); contains locker rooms, restrooms, equipment store, offices and circulation. Reserve 4 m main internal routes, 2.4 m openings to wings. The lobby connects to courts through multiple wide doors.

Two indoor basketball court envelopes: `[2,38] × [18,40]` and `[2,38] × [43,65]`; each 36 × 22 m with a centered 28 × 15 m playing surface, leaving 4 m end and 3.5 m side clearance. The remaining 34.4 m-wide part of the sports hall east of u=38 is warmup, temporary event space and shelter space. Add bleachers only outside court envelopes and not across exit openings. Use the same 28 × 15 m markings in outdoor court envelopes R06, arranged 2 × 2 (36 m along X, 22 m along Y).

### R02 aquatics center

110 × 80 m gross shell. Clear envelope `[0.4,109.6] × [0.4,79.6]`. Main pool water `[12,62] × [16,41]` = 50 × 25 m. Ten 2.5 m lane bands across pool width. Reserve main pool deck `[6,68] × [10,47]` (6 m clear minimum on all sides), water nested inside deck boundary, not overlapping another facility. Teaching pool `[75,95] × [16,28]` = 20 × 12 m, dedicated deck `[70,100] × [10,34]`. Locker/support rooms north of v=50 (29.6 m clear depth), lobby on remaining south/front and east strips. Provide a 4 m route connecting lobby, pool deck and lockers. Suggested main pool water depth 2 m, teaching pool 1.1 m; pool rim at floor Z=2.55, water surface Z=2.40, bottom Z=0.40 or 1.30 respectively. No diving platform unless separately designed. This is a gameplay pool, not a certified competition venue.

### R05 tennis and R06 outdoor basketball

R05 is 80 × 76 m, divided into 4 columns of 20 m × 2 rows of 38 m. Each court has a 23.77 m length along Y and 10.97 m doubles width along X; singles width 8.23 m. Center lines within the envelope: runback `(38−23.77)/2 = 7.115 m` each end; side space `(20−10.97)/2 = 4.515 m` each side. Net crosses the center at 0.914 m height, posts 1.07 m. Mark service lines 6.40 m from net. Gates open into the clear perimeter; do not obstruct the court with light poles. R06 is 72 × 44 m and has four 36 × 22 m envelopes with 28 × 15 m markings centered. Public recreation center has two additional indoor courts. Every field E01/E02/A02/A03 is a 120 × 82 m envelope with centered 105 × 68 m markings along X; each has 7.5 m end and 7 m side margins.

### A01 and S01 — 400 m athletics tracks

Both tracks use the same exact geometry. Center A01 `(999,959)`, S01 `(1394,990)`, long axis X. Two semicircles with inner construction radius 36.5 m, 8 lanes ×1.22 m, outer radius 46.26 m. Measurement line of lane 1 is 0.30 m outside inner curb. Set straight length mathematically rather than rounding the curve radius:

```text
L = (400 - 2*pi*36.8)/2 = 84.3893903479... m
straight endpoints = (cx±L/2,cy)
inner boundary = capsule(segment endpoints, radius=36.5)
outer boundary = capsule(segment endpoints, radius=46.26)
track surface = outer minus inner
lane boundaries = radius 36.5 + i*1.22 for i=0..8
lane 1 measurement lap = 2*L + 2*pi*36.8 = 400 m
```

Use the formula rather than the printed decimal. Outer envelope `L+2×46.26` ≈176.909 m along X ×92.52 m along Y. Football field centered inside both tracks, 105 × 68 m. Corner distance from the closest bend center is `sqrt((52.5−L/2)^2+34^2)` ≈35.53 m, below 36.5 m: field fits. Track markings are 0.05 m thick; use full athletics markings only where gameplay requires them. Community track north bleacher footprint `[900,1098] × [1020,1040]` fits within A01 and clears the track; height 8 m.

### S01 stadium bowl and circulation

260 × 200 m outside footprint =52,000 m². Center (1394,990). Open bowl rectangle `[1298,1490] × [934,1046]` =192 × 112 m, centered on field. This is the inner opening at field level; outer shell stays rectangular/rounded at corners within the 260 × 200 m footprint. Track envelope fits in bowl opening with ≈7.55 m clearance east/west and 9.74 m north/south. Reserve 10 m outer concourse band inside shell, with spectator seating band between the outer concourse and bowl: 24 m deep at east/west ends, 34 m north/south. No seat geometry enters track or field. Seat rows on 0.85 m pitch; aisles and vomitories reserved before seating, not counted as seats. Main south gates near X=1320,1394,1468 along Y=890; each 6 m clear, connected to S02. North service access to S03. Ground level public concourse clear 5 m, upper concourse 4 m clear, roof crest up to 34 m. Build continuous concourses and ramps/stairs between levels; model the broadcast booth and media room as full-sized spaces (at least 12 × 8 m), not a single prop camera. No unverified spectator capacity claim. Detailed seating, structural span and real-world evacuation certification are outside scope.

## 8. Parking — deterministic exact count

All five parking areas are plotted and counted. Each is a generous lot with 3 × 5.5 m perpendicular bays, 8 m two-way aisles, 3 m medians and side collectors. Parking outside these designated facilities (street parking and private drives) is separate and not counted. Default 65% occupied, rounded down per lot, leaving walking routes open.

For each lot rectangle `[x0,x1] × [y0,y1]`, `W=x1−x0; D=y1−y0`:

```text
n = floor((W-22)/3)             # stalls per row
m = floor((D-13)/22)            # double-loaded modules
residual = D-(16+19*m+3*(m-1))
sx = x0+11+(W-22-3*n)/2
sy = y0+8+residual/2
side collectors: [x0,x0+8], [x1-8,x1], both full Y depth
south collector: [x0+8,x1-8] × [sy-8,sy]
north collector: [x0+8,x1-8] × [sy+22*(m-1)+19,sy+22*(m-1)+27]
for j in 0..m-1:
  y = sy+22*j
  rows = [y,y+5.5], [y+13.5,y+19]
  aisle = [x0+8,x1-8] × [y+5.5,y+13.5]
  stalls: [sx+3*i,sx+3*i+3] × row, i=0..n-1
```

In the final north row, replace multiple non-overlapping four-stall groups with accessible spaces. For each lot, use the group count `g` below and start stall index `a=floor((n−4)*j/(g−1))` for j=0..g−1 (zero-based). Remove indices a..a+3 in that row. Base X=`sx+3*a`. Each group replaces 12 m with two 3.5 m-wide spaces, a shared 2.5 m hatched aisle, and a 2.5 m buffer: local offsets `[0,3.5]`, `[3.5,6]`, `[6,9.5]`, `[9.5,12]` respectively. Cross the north collector on a marked 2.5 m route at X=base+3.5 to base+6, ending at the north edge of the lot. Add a 2 m clear perimeter path outside that edge and link to destination doors, with flush curb openings. Each lot has at least one van-capable space; this layout is not a claim of legal accessibility compliance, and additional accessible spaces may be required if used in a real venue. Preserve the dimensions and update counts together if changing the allocation.

| Lot | Size (m) | n | m | Residual depth | First stall X | First row Y | g / group starts | Standard | Accessible | Total |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| B11 | 200 × 78 | 59 | 2 | 21 | 51.5 | 130.5 | 4: 0, 18, 36, 55 | 220 | 8 | 228 |
| T03 | 222 × 80 | 66 | 3 | 1 | 1,240 | 128.5 | 4: 0, 20, 41, 62 | 380 | 8 | 388 |
| C05 | 130 × 42 | 36 | 1 | 7 | 651 | 349.5 | 2: 0, 32 | 64 | 4 | 68 |
| R03 | 80 × 80 | 19 | 3 | 1 | 1,093.5 | 550.5 | 3: 0, 7, 15 | 102 | 6 | 108 |
| E03 | 240 × 104 | 72 | 4 | 3 | 1,242 | 685.5 | 6: 0, 13, 27, 40, 54, 68 | 552 | 12 | 564 |

**Total:** 1,318 standard + 38 accessible = **1,356 marked spaces**. Each four-stall replacement sacrifices two spaces relative to the unmodified count. Total original capacity is 1,394; the 19 replacement groups reduce it by 38. Paint 0.10 m stripes. Sedan 4.6 × 1.8 m; SUV 4.9 × 1.95 m. Do not scale cars to fill the bays. Landscape medians and remaining end margins; put trees and poles outside the stalls, aisle and pedestrian crossing. Lot access rectangles B12/T04/C06/R04/E04 meet side collectors. In T05 use an 8 m perimeter loop inside the 100 × 160 m rectangle: outer road edges X=1460–1560, Y=40–200; inner island X=1468–1552, Y=48–192. Six 3.5 × 15 m parallel lay-bys on the island's east side: X=1548.5–1552 and Y=55+20*i to 70+20*i, i=0..5. Remove those bay rectangles from the island so buses can access the adjacent east loop lane. Route a 12 × 2.55 m bus at low speed, widening corner radii within the yard where needed. Internal bus loop details require swept-path verification, not a collision-free engineering claim.

## 9. Shoreline, boardwalk, marina and ferry

### Continuous waterfront promenade

Full promenade `[0,1600] × [0,24]` =38,400 m². Cross-section from water northward: `2 m edge/rail zone (Y=0–2) + 6 m pedestrian walk (2–8) + 4 m two-way bike path (8–12) + 6 m landscaped/amenity strip (12–18) + 6 m storefront pedestrian access (18–24) = 24 m`. Where piers meet shore, provide gates/ramps and marked crossings through the bike lane; no uninterrupted railing across gangway mouths. Main pedestrian clearances stay open; café terraces in F1 are separate from the promenade. Waterfront wall from water level to deck Z=2.55, rails 1.1 m high where required, simplified stone cladding. Pedestrian surfaces Z=2.55; road Z=2.40.

### Harbor plan

The following water rectangles are planning envelopes or physical structures as labeled. The marina planning basin and ferry maneuvering basin remain water; their nested docks/boats are intentional overlays.

| ID | Feature | X range | Y range | Size (m) |
| --- | --- | --- | --- | --- |
| MB | Marina planning basin | 40–770 | -350–0 | 730 × 350 |
| FB | Ferry maneuvering basin | 1,208–1,580 | -230–0 | 372 × 230 |
| BW1 | Outer breakwater | 40–630 | -350–-338 | 590 × 12 |
| BW2 | East breakwater | 758–770 | -350–-110 | 12 × 240 |
| FP | Ferry boarding pier | 1,380–1,392 | -160–0 | 12 × 160 |
| FBR | Ferry berth clear envelope | 1,392–1,432 | -155–-25 | 40 × 130 |
| FV | Passenger ferry hull | 1,401–1,419 | -135–-45 | 18 × 90 |

Marina is 730 × 350 m (255,500 m² water envelope). The two breakwaters are intentionally separated; the 128 m gap between X=630 and 758 at the southern edge is an open entrance. The eastern edge also opens north of Y=−110; the outer harbor remains connected to the sea. This is a fictional recreational harbor layout; do not interpret it as a hydrodynamic or navigational design.

Six floating main piers centered at X = 100,200,300,400,500,600. Each main deck `[cx−2,cx+2] × [−220,−20]` is 4 × 200 m, Z=0.65. Gangway `[cx−2,cx+2] × [−20,0]` rises from Z=0.65 to Z=2.55 along 20 m horizontal run, grade 9.5%; for accessible navigation provide an in-game assisted/alternative route as needed. Each pier has 22 paired finger docks at Y=`−35−8*j`, j=0..21; width 1.5 m along Y, extends 14 m from the main deck on each side (X ranges `[cx−16,cx−2]` and `[cx+2,cx+16]`). Between every neighboring pair of fingers place one 10 × 3.5 m boat per side, centered Y=`−39−8*j`, j=0..20, X range `[cx−14,cx−4]` or `[cx+4,cx+14]`. Clear slip width along Y=6.5 m; centered beam 3.5 m leaves 1.5 m each side. 6 piers × 2 sides × 21 slots = **252 recreational berths**. The SVG shows all maximum-capacity boat footprints; choose ~65% occupied for the ordinary-day scene. No hull intersects dock geometry. Keep ocean navigation conceptual; this plan does not certify vessel maneuvering or tides.

Ferry pier FP has a 12 m-wide deck at Z=2.55. Ferry FV is an illustrative 90 × 18 m vessel within its 130 × 40 m berth clear envelope, long axis Y, with deck around Z=2.55 when docked. Use a 4 m clear boarding bridge across the 9 m gap from pier east face X=1392 to vessel west face X=1401, at Y near −90 (e.g. Y=−92–−88); use articulated connection as necessary. Ferry vessel height ~18 m above water, with full-size 3–4 m cabin levels. Interior ferry passenger passages ≥2.4 m and main deck routes ≥4 m. Boarding opening connects to the terminal via the promenade; ferry movement in a scenario is separate from fixed geography.

## 10. Extended urban context and distant horizon

The world should remain convincing if the player looks in any direction. Use a **12 × 12 km** terrain/ocean envelope; the fully detailed map covers only the core. Do not shrink distant houses or roads to force more scenery into a frame; use low-poly LODs, fog and impostors at actual world positions.

### 4 × 4 km near-context build rules

Near context X=[−1200,2800], Y=[−1200,2800]. Land everywhere at Y≥0; water at Y<0. Detailed land is excluded from background generation. Outer near land consists of three non-overlapping rectangles: west `[−1200,0] × [0,1200]`, east `[1600,2800] × [0,1200]`, north `[−1200,2800] × [1200,2800]`. Areas `1,440,000 + 1,440,000 + 6,400,000 = 9,280,000 m²`. With core 1,920,000 this totals 11,200,000 m² of near-context land; near water 4,800,000 m². Do not duplicate the detailed map within the near-context mesh.

Extend each core east-west road band `[210,238]`, `[490,518]`, `[810,834]`, `[1180,1200]` across both west/east strips. Extend the 24 m promenade along the entire near shoreline. Extend the five vertical core ROW bands north through Y=2800. In the west and east strips reserve 20 m local N-S road bands centered every 200 m from the side-strip outer edge (centers X=−1100,−900,−700,−500,−300,−100 and 1700,1900,2100,2300,2500,2700); continue these through the north band. Add E-W roads in north band at Y=1390–1410,1590–1610,1790–1810,1990–2010,2190–2210,2390–2410,2590–2610 and 2780–2800. Where intersecting, union surfaces; subtract all roads and promenade before subdividing developable blocks. No road polygons overlap building shells. Within blocks wider than 220 m, subdivide with 20 m local streets at ~120 m pitch; end at existing roads, not through buildings. For suburban portions reuse the 20 × 40 m lots and 14 × 16 m house model; use 26 × 36 m commercial modules near waterfront and main roads. Smaller residual land is green, not undersized lots. Use 4 m paths and real street trees. For distant hillside blocks, adjust terrain pads locally to actual slope without changing footprints; avoid steep building sites. Exact near roads are mandatory; individual background lots are rule-based, not individually surveyed.

### Elevation and far context

Keep detailed land at grade Z=2.40 m. Background base elevation north of Y=1200: `Zbase=2.4+6*smoothstep(clamp((Y−1200)/600,0,1))`; smoothstep(t)=3t²−2t³. Extend this gently into hills. At the coastline outside the detailed map retain land Z=2.4 and sea Z=0. Avoid cliff seams at the edges.

Add low-detail elliptical hill fields (center X,Y, radii Rx,Ry, peak **additional** height H):

| Center X | Center Y | Rx | Ry | H (m) |
| --- | --- | --- | --- | --- |
| -2800 | 2300 | 1300 | 1100 | 135 |
| -1100 | 3900 | 1300 | 1000 | 165 |
| 900 | 3900 | 1500 | 1100 | 175 |
| 3000 | 3100 | 1400 | 1100 | 150 |
| 4900 | 2200 | 1500 | 1200 | 115 |

`q=((X−cx)/Rx)^2+((Y−cy)/Ry)^2; h=H*max(0,1−q)^2`. Add `max(h_i)` to Zbase only on land. All hill support ellipses stay outside the detailed land. Do not create sharp discontinuities where slopes meet flat lots; roads in hills should be gently graded and follow terrain. Building height stays measured from local pads. Populate visible slopes with sparse full-size houses, trees (6–10 m tall), and low-detail silhouettes. No stretched vertical backdrop walls.

### Ocean context and Pebble Island

Sea plane covers the southern half of world envelope. For silhouette/continuity only, place Pebble Island centered `(800,−2200)`, elliptical base radii 400 m X and 250 m Y. Define its shoreline by `((X−800)/400)^2+((Y+2200)/250)^2=1`. Raise island ground gradually from Z=0 at shore to a low plateau around Z=4; reserve eventual detailed pavilion and ferry site for a separate map. A distant Sunshore coast can appear as a low-detail land strip at Y=−4800 to −6000, with low hills and sparse buildings; do not model it as a flat wall or confuse it with the near playable mainland. Pebble Island is 1.35 km south of the detailed harbor boundary at its nearest point; a separate ferry scene may connect the locations. A horizon sky dome, ocean shader, and atmospheric fade (begin ~2.5 km, opaque by 4.6 km unless terrain is streamed farther) conceal finite world edges. At the core, the nearest world edge is at least 4.8 km away; if the player can travel beyond the core, stream farther terrain or move fog range accordingly. No visible void at any gameplay camera angle.

## 11. Asset dimensions, environment states and scenario use

All scene objects must use metric dimensions at import; sample props against the avatar calibration model.

| Asset | Actual design dimensions |
| --- | --- |
| Dex / adult avatar | 1.75 m typical height; approximately 0.7 m head-height proportion |
| Cameraman lens | 1.50–1.60 m above standing feet |
| Sedan / SUV | 4.6 × 1.8 × 1.45 m / 4.9 × 1.95 × 1.75 m |
| City bus | 12 × 2.55 × 3.3 m |
| Delivery truck | 10 × 2.55 × 3.8 m |
| Bench | 1.8 × 0.55 m footprint, seat 0.45 m high |
| Bicycle | 1.8 × 0.65 × 1.1 m |
| Outdoor dining table | 0.8 × 0.8 × 0.75 m; chair footprint ~0.5 × 0.5 m |
| Beach umbrella | 2.2 m diameter, 2.4 m tall |
| Tree / palm | 6–10 m / 8–15 m tall; trunk 0.25–0.5 m diameter |
| Streetlight / bollard | 7–9 m / 0.9 m tall |
| Public handrail | 1.1 m tall; railing stays outside clear route |
| Standard door | 1.0 m clear width × 2.1 m clear height; larger doors per building schedule |
| Typical floor slab | 0.25–0.35 m thick |

### Scenario-state layers

The story sources introduce the boardwalk, civic district, sporting festival, ferry incident, war and shelter. Build a base normal-day map and apply additive state layers without moving its permanent buildings, roads or landmarks.

| State | Visual changes | Potential story use |
| --- | --- | --- |
| Normal day | Open stores, colorful signs, boats, pedestrians, active cafés and facilities | Early public pranks and community interactions |
| Public disturbance | Crowd reactions, temporary closures, security presence, movable props | Escalating chases and confrontations |
| Armed incident | Harbor emergency activity, ferry and waterfront state changes; non-graphic effects | Story scenario 10, first gunfire/survival challenge |
| War / evacuation | Closed shops, disabled vehicles, displaced signage, debris, emergency shelter activity | Scenarios 11–14, preserve familiar skyline |
| Aftermath | Repaired routes, reopened shops, returning residents | Epilogue |

The player remains an unarmed cameraman. Keep clear routes and readable silhouettes in every state. Use non-graphic, stylized game effects and brief view obstruction; reward maintaining footage and reaching safety, not harm. Do not turn the scene into a tactical military simulation. Maintain the source art guide's warm daylight, matte materials, clean geometry, Bluewater blue/wave and Sunshore orange/sun, Dex coral shirt. The ocean and sports facilities should still read as a cheerful sports world even as the situation changes.

## 12. Validation and implementation handoff

Implement in passes: (1) meter calibration and land/sea, (2) roads and block polygons, (3) building shells and sport markings, (4) required interiors and navigation, (5) marina, vehicles and vegetation, (6) neighborhood/context LOD, (7) visual state layers and playtests. Use the map's IDs to name scene objects. Do not assume a correct-looking SVG proves that game assets have been imported at the right scale.

### Arithmetic and geometry audit (performed by script)

| Check | Result |
| --- | --- |
| Core land partition | 1,588,176 + 293,424 + 38,400 = 1,920,000 m²; polygon union equals whole parcel |
| Block/feature containment | Every fixed primary feature lies inside its designated block; all primary feature interiors are pairwise non-overlapping within each block |
| Residential | 352 lots × 800 = 281,600 m²; 352 footprints × 224 = 78,848 m²; all houses contained in lots |
| Downtown modular shells | 80 × 936 = 74,880 m² gross footprint |
| Sports campus | 468,292 m² across four blocks; 8 tennis, 6 basketball (4 outdoor+2 indoor), 4 practice/training pitches, 2 tracks and 2 track infields |
| Track geometry | 2L+2π×36.8 = 400 m; outer bounds ≈176.909 × 92.52 m; both centered pitches verified contained |
| Parking | 1,318 ordinary + 38 accessible = 1,356; every stall and collector/aisle contained; zero positive-area overlap between stall and drive polygons |
| Marina | 252 maximum berths; all modeled boats/docks contained in basin, no positive-area intersections |
| Near context land/water | 11.2 + 4.8 = 16 km² |
| Full context | 12,000 × 12,000 = 144,000,000 m² |


### Additional clear-interior audit

The following printed zone schedules were independently checked for correct width/depth arithmetic, containment within exterior walls, and zero positive-area overlaps. Residual space is wall/partition allowance, not additional room area.

| Interior | Clear envelope area (m²) | Sum of clear zones (m²) | Residual (m²) |
| --- | ---: | ---: | ---: |
| B01 | 1,182.36 | 1,166.20 | 16.16 |
| C01 | 5,192.76 | 5,142.80 | 49.96 |
| T01 | 8,874.36 | 8,826.70 | 47.66 |
| House floor plan, south-facing example | 209.25 | 204.92 | 4.33 |

All three public street cross-sections sum exactly to their allocated rights-of-way (28, 24 and 20 m). These checks cover geometry, not room function or furnished circulation.

### Acceptance tests for the generation agent

- [ ] Verify world bounding box of each named structure, every sports surface, and representative residential lot against the numeric spec. Measure mesh bounds in-engine in meters. Do not accept a building at 50% scale just because it looks proportionate in isolation.
- [ ] Walk inside café, terminal, town hall, gym and a full house. Verify wall thickness, room clearances, doorway connections and NPC movement. Inspect at camera eye level 1.50–1.60 m, not solely aerial view.
- [ ] Confirm both 400 m tracks, 50 m pool, 105 × 68 m pitches and regulation tennis markings at actual scale. Inspect the stadium concourse and gates, not just exterior shell.
- [ ] Confirm all primary and local streets are connected, with usable sidewalks, curb transitions and pedestrian crossings; test parking and bus turns in-engine. Parking counts match the table; accessible routes remain clear. Actual slope, structure, drainage, capacity and local legal compliance are not certified by this document.
- [ ] Confirm a continuous waterfront promenade, pier gangway joins, ferry boarding bridge, marina water and distinct sea/land heights.
- [ ] Stand in each public square, at Bev's café, on the pier, inside the gym and on a residential street; turn 360° and check that distant scenery fills the horizon at real scale.
- [ ] Verify all scenario-state changes preserve landmarks and do not create navigation dead ends. Performance-test crowds, instancing, LOD, and scene streaming before enabling the whole district as playable.

### Reference basis and limitations

Project sources: `Wii_Sports_Pranks_Story_Mode_Revised_v3.md` (campaign, locations, recurring characters); `Wii_Sports_Pranks_Art_Style_Guide.md` (visual identity and environmental escalation); `Wii_Sports_Pranks_Game_Concept.md` (camera-first gameplay). The earlier waterfront concept and supermarket plan established the requested relationship between dimensions and environment-generation instructions. This map expands that concept; all specific geography, parcel boundaries and dimensions not stated in those sources are proposed authoring choices.

Dimensional benchmarks: [IFAB Law 1 — field of play](https://www.theifab.com/laws/latest/the-field-of-play/) (international football field 100–110 ×64–75 m); [World Athletics — 400 m standard track description](https://worldathletics.org/news/news/18-days-countdown-to-world-athletics-under-20-championships-2021) (36.5 m inner radius, 84.39 m straights, 1.22 m lanes, 105 ×68 m infield); [ITF Tennis Glossary — Tennis Court Layout](https://www.itftennis.com/en/about-us/organisation/tennis-glossary/) (23.77 ×10.97 m doubles court); [US Census Characteristics of New Housing](https://www.census.gov/construction/chars/interactive/index.html) (2025 median completed single-family floor area 2,142 ft², median lot 8,855 ft²). The house lots are close to that lot-size benchmark and the proposed houses intentionally generous; gross footprint/floor area including garage is not equivalent to Census living-floor statistics. Other dimensions are plausible game-design targets, not surveyed or certified standards. The earlier strip-mall plan used 3 ×5.5 m stalls and 8 m aisles; those same generous modules are retained here.

The script checked master plan arithmetic, feature containment, intersections, parking, sports fit and marina geometry. Interior room layouts are planning zones, not complete furnished architectural drawings. Actual stair/door clearances, structural and engineering design, engine navigation, boat and vehicle swept paths and performance require implementation tests. This is a game-world schematic, not a construction permit document.

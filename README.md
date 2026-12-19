# BTU Heatwalk

**A first-person field exercise on the BTU Cottbus campus**  
Pilot08 · Completed research prototype · 19 December 2026 · Godot 4.8

**[Try the interactive RGB and thermal preview](https://konlavachmengsuwan.github.io/btu-heatwalk/)**

Standing between a paved crossing and a lawn, **which one would you expect to look brighter in a thermal image?** Choose before you look. Then walk to both locations, switch views and see whether the colours support your prediction.

| Visible light · RGB | Thermal overview · visual only |
| --- | --- |
| ![First-person view down the paved path between the campus buildings](docs/screenshots/walk-rgb.png) | ![The same path in false colour with the same markers, horizon and field of view](docs/screenshots/walk-thermal.png) |

*Figure 1. Press **T** and watch the ground change. The camera, lens and two markers stay in place. The buildings and trees provide context without receiving ground colours.*

Choose one of four scenes and drag the divider to compare RGB and thermal screenshots from the same camera position. The preview runs in your browser without Godot.

**What is included.** This repository contains the Godot source, tests, figures and screenshot viewer. The playable campus requires a separate private Pilot08 data pack. The full walking experience is available in the original local build.

[Mission](#the-hidden-contrast) · [Coverage](#where-the-walk-ends) · [Methods](#from-flight-to-first-person) · [Controls](#controls) · [Run and test](#run-and-test)

## The hidden contrast

1. **Predict.** Before revealing the overview, press **1** for Crossing or **2** for Lawn.
2. **Walk.** Visit the markers in either order. The map can guide you, but you still walk the route.
3. **Observe.** Within 1.8 m of a marker, press **T** to enter thermal view if needed, then **E** to log its colour. Repeat at the second site.
4. **Compare.** Open the field notebook with **Tab**. It puts the RGB context, overview colours and your prediction together.

| At the first marker | Field notebook after both visits |
| --- | --- |
| ![Thermal view from inside the Crossing marker with the prompt to log the colour](docs/screenshots/log-crossing.png) | ![Notebook comparing the crossing and lawn with paired image samples and a prediction](docs/screenshots/field-notebook.png) |

*Figure 2. In this playthrough the crossing looked brighter. The notebook reads each marker's stored colour, so looking at the sky or changing the daylight effect cannot change the comparison.*

```mermaid
flowchart TD
    A["Predict before revealing the overview"] --> B["Walk to either site"]
    B --> C{"Near an unvisited marker with valid colour?"}
    C -->|No| B
    C -->|Yes| D["Use thermal view and press E"]
    D --> E{"Both colours saved?"}
    E -->|No| B
    E -->|Yes| F["Open the notebook and compare brightness"]
    F --> G["Find a gap or choose another pair"]
```

*Figure 3. The mission allows either visit order. The display comparison handles equal brightness, and a missing colour cannot win.*

After both visits, open the thermal map and select a grey gap inside the mission square for the bonus. Press **N** to choose two other supported locations at least 5 m apart. A new pair lets you test a different prediction on the same survey.

## Where the walk ends

The scene covers **221 × 221 m**. The ground connected to the start covers approximately **23,330 m²** of that 48,841 m² square. Buildings, obstructions, weak ground evidence and disconnected patches limit movement. The smaller thermal footprint places no further restriction on the walk.

| A route across campus | Choosing two sites inside the mission |
| --- | --- |
| ![Full map with a blue route to an open destination and an outline around the original mission](docs/screenshots/route.png) | ![Close-up selection map with the first site marked on supported ground](docs/screenshots/site-selector.png) |

*Figure 4. Right-click on the full map to plan a walk. Site selection uses a different, closer map because the comparison needs evidence at both endpoints.*

![Horizontal bar chart of connected walking area. At 40 m the area was 1,312.36 square metres, at 120 m it was 8,094.12 and at 221 m it was 23,329.68.](docs/figures/walk-area.svg)

*Figure 5. Each accepted navigation cell represents 0.04 m². Pilot08 keeps Pilot07’s 583,242 connected cells. These routes describe the game and should never guide travel on the real campus.*

### What grey means

| Full RGB map | Same map with thermal coverage |
| --- | --- |
| ![North-up RGB campus map showing ground beyond the mission square](docs/screenshots/campus-rgb.png) | ![Thermal map with a small coloured core in the original mission and a broad hatched area](docs/screenshots/campus-thermal.png) |
| ![A paved path beyond the thermal comparison area in RGB](docs/screenshots/edge-rgb.png) | ![The same path with grey stripes and a no thermal data message](docs/screenshots/edge-thermal.png) |

*Figure 6. Above, the same map scale in both modes. Below, the player stands outside the thermal footprint. Grey or hatching means **no usable observation here**. It says nothing about whether the ground was cool.*

```mermaid
pie showData
    title Display cells in the original 40 m comparison square
    "Supported colour" : 32147
    "Excluded or unsupported" : 7853
```

*Figure 7. The 200 × 200 comparison grid has usable colour in about 80.4% of its cells. This percentage applies only to the 40 m square. Several display cells can refer to the same source pixel.*

## From flight to first person

Three airborne products answer different questions. The RGB orthomosaic supplies visible ground detail. Classified laser returns supply terrain and evidence of objects above it. A reduced thermal overview supplies colours where registration and the comparison mask permit them.

```mermaid
flowchart LR
    L["Classified LiDAR"] --> H["Ground heights and obstacles"]
    L --> V["Building and vegetation samples"]
    H --> W["Connected walk and routes"]
    R["RGB orthomosaic"] --> A["Aligned ground texture"]
    A --> RGB["RGB scene"]
    V --> RGB
    T["Thermal overview"] --> M["Colour lookup and validity mask"]
    M --> IR["Thermal view with gaps"]
    W --> C["Walking camera"]
    C --> RGB
    C --> IR
    M --> N["Marker samples for notebook"]
```

*Figure 8. The two views use one camera. A separate lookup supplies the notebook so rendering effects never enter the comparison.*

### What the reconstruction shows

| Junction from above | Same virtual viewpoint in thermal mode |
| --- | --- |
| ![Virtual overhead view of the lawn and crossing, with the two sites marked](docs/screenshots/junction-rgb.png) | ![Overhead colour comparison with masked gaps on the same ground](docs/screenshots/junction-thermal.png) |

*Figure 9. The overhead views are virtual cameras in the game. A tree crown visible in RGB does not establish a thermal observation of the ground beneath it.*

| Curved building from above | Ground view across the lawn |
| --- | --- |
| ![Roofline of a curved campus building from a virtual elevated viewpoint](docs/screenshots/curved-roof.png) | ![Curved façade and paths viewed from under a tree](docs/screenshots/courtyard.png) |
| ![Zoomed view of a tree crown beside a wall](docs/screenshots/canopy.png) | ![Ground-level view of grass and the adjacent path](docs/screenshots/lawn.png) |

*Figure 10. Survey returns constrain shape and position. Reflections, leaf edges, grass blades, fine ground texture and virtual sunlight illustrate the scene. The light does not reconstruct the time of the flight.*

| Layer | How it was made | Where to be cautious |
| --- | --- | --- |
| Ground | The median height of eight nearby class 2 ground returns, followed by light smoothing | Fine obstacles and abrupt height changes may be missed. |
| Buildings | Seven textured elevations use 50,107 laser returns. Measured points also constrain roof and wall geometry. | Airborne surveys see roofs more easily than vertical walls. Sparse areas show holes or softened detail. |
| Vegetation | The renderer uses 889,106 context points, including 663,414 canopy candidates. Another 77,490 low-vegetation samples position grass detail. | Species, individual leaf shapes and apparent trunk identities are uncertain. |
| Movement | An edge-connected mask limits walking. A* finds routes through the same permitted ground. | An open game cell gives no assurance of physical access. |

### How well do the layers agree?

For the expanded area, local RGB ground patterns were compared with colour from ground-classified LiDAR. A correction was fitted on 23 windows. Another 18 were kept out of the fit and used for the check below.

![Before and after offsets for 18 held-out RGB windows. Median offset fell from 0.50 m to 0.19 m. Seventeen improved.](docs/figures/rgb-alignment.svg)

*Figure 11. Each vertical pair represents one held-out window. The final window became slightly worse. These offsets describe relative RGB ground alignment. They cannot establish thermal accuracy, absolute positioning or roof alignment.*

The original mission uses separate ground-feature checks. Across nine checkpoints, the horizontal root mean square discrepancy between RGB and the thermal overview was about **0.33 m**. This favours comparing broad patches of paving and grass. A crisp-looking boundary on the screen can still be misplaced.

### Why there are no temperatures

The available thermal product is a reduced overview. The processing step selected nearby source samples and mapped the local 2nd to 98th percentile range into display colours. The game checks the marker’s validity, reads its stored colour and compares display luminance with Godot’s `Color.get_luminance()`. Changing the palette could change the apparent contrast.

The original georeferenced thermal raster, calibration, units and capture time remain unverified. RGB timing is also uncertain, and simultaneous acquisition has not been established. Handheld thermal data were excluded. The exercise cannot establish surface or air temperatures, thermal comfort or a cause for the observed contrast.

## Controls

| Action | Keys or mouse |
| --- | --- |
| Move and look | **WASD**, **Shift** to move faster, mouse or arrow keys |
| Capture or release the pointer | Click or **Esc** |
| Predict, switch layer, record, read notebook | **1** or **2**, **T**, **E**, **Tab** |
| Open map, set a route, clear it | **P**, right-click open ground, **Backspace** |
| Zoom by 2.5× while walking | **F** |
| Visit four virtual aerial viewpoints | **B** to enter or return, **A/D** to cycle |
| Change RGB daylight, simplify graphics, reduce the overlay | **V**, **L**, **H** |
| Choose new sites after both logs, restart the original mission | **N**, **R** |

## Run and test

### Without the campus data

[Open the live preview](https://konlavachmengsuwan.github.io/btu-heatwalk/) in your browser. For offline use, download and extract this repository, then open [index.html](index.html) locally. To check the runtime code with Godot 4.8, run these commands from the repository root with the Godot console executable available as `godot`.

```sh
godot --headless --path inspect --script res://test_core.gd
godot --headless --path inspect --quit-after 6 -- --missing-test
```

The first check exercises the layer switch at two zoom levels, ties, reversed comparisons and missing colours. The second confirms the loader stops when data are absent. Both print a line beginning with `PASS` on success.

### With an authorised Pilot08 data pack

Place the matching `tile` directory beside `inspect` in a separate local working copy. Import [inspect/project.godot](inspect/project.godot) in Godot 4.8 stable and press **F5**. The project uses the Compatibility renderer. The loader checks the manifest and all 54 payloads by SHA-256. An absent or mismatched pack stops the walk with a **Tile unavailable** message.

```sh
godot --headless --path inspect --quit-after 12 -- --verify
godot --path inspect --quit-after 320 -- --render-check
```

The graphical check writes local captures to a private directory one level above the repository. Keep them separate from the selected screenshots in this project.

### Release checks

| Test on the Windows reference system | Result |
| --- | --- |
| Camera and lens | Position, orientation and zoom survived layer switches, map return and aerial return. |
| Mission and routing | Both visit orders, duplicate attempts, missing values, ties, custom pairs, reset and routes to all four edges passed. |
| Data integrity | All 40,000 comparison addresses matched the earlier trace. All 32,147 supported colours were preserved. |
| Render repeatability | All 38 test images matched the saved Pilot08 references byte for byte on the same system. Other hardware can render differently. |

The full survey processing workflow and private data pack are outside this repository. The public tests cover logic and safe failure. Reproducing the campus renders requires the matching pack.

## Source guide

- [Walking camera and observation logic](inspect/inspect.gd) · [HUD and notebook](inspect/hud.gd) · [Route planner](inspect/guide.gd)
- [Ground shader](inspect/tile.gdshader) · [Context points](inspect/context.gdshader) · [Surfaces](inspect/margin.gdshader)
- [Data-independent checks](inspect/test_core.gd) · [Full verification suite](inspect/verify.gd)

**Project scope.** Pilot08 completes the first-person field exercise. A detailed Blender reconstruction or a calibrated thermal study would require additional work and independent checks. Neither is required to complete the mission.

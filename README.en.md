# Mist Light for Godot

**Real-time lighting for Godot 4.8** · Ray-traced shadows from multiple lights, temporal denoising and diffuse bounces

[中文](README.md) · [Pick a task](TASKS.md) · [Send a PR](CONTRIBUTING.md) · [Run a test](docs/testing.md) · [Licensing](NOTICE.md)

[![An aerial view of the Scarlet Devil Mansion, with the garden path and bridge leading to the pavilion on Misty Lake.](docs/gallery/misty-lake-cover.webp)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/misty-lake.png)

**The Scarlet Devil Mansion and Misty Lake** · Follow the lantern-lit bridge from the pavilion, cross the rose garden and climb the steps beyond the fountain.

[▶ A Greeting on Misty Lake · V20](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/misty-lake-greeting-v20.mp4) · 14.4 s · 1080p60 · MP4 with sound (23.6 MB)

| The forecourt at dusk | The piano loggia | The library gallery |
| --- | --- | --- |
| [![The clock tower above the fountain and autumn garden at dusk.](docs/gallery/forecourt.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/forecourt.png) | [![Candlelight catches the score on a grand piano beyond two blue stained-glass windows.](docs/gallery/loggia.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/loggia.png) | [![View from the library gallery under the glass roof.](docs/gallery/library.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/library.png) |

[View all four 4K captures and settings](docs/gallery/README.md#in-game-captures) · The cover is cropped and color graded. Click any image for its original 4K PNG.

These frames come from *绯月宫邸*, an unofficial Touhou Project fan game using Mist Light. Original work by ZUN / Team Shanghai Alice. Environments based on [Gensokyo 3D by Chaotic Pendulum](https://github.com/Chaotic-Pendulum/Gensokyo-3D). This repository includes the lighting framework and the studio demo below. Game levels and models are separate. [Image credits](NOTICE.md#in-game-frames)

**License.** New work is available under [PolyForm Noncommercial 1.0.0](LICENSE). For commercial uses outside its terms, please obtain written permission in advance. Earlier MIT portions retain their license. See [NOTICE](NOTICE.md) for the file list and contact link.

## Try it

Compare Godot shadows, ray-traced shadows and two diffuse bounces in the same shot. Slide the orange sphere across its plinth, then animate the warm light and watch the inside of the white ring.

![The procedural studio with ray-traced shadows and two diffuse bounces](docs/ray.png)

Clone the project or extract its ZIP. Import [project.godot](project.godot) into **Godot 4.8** and press **F5**. The studio builds its geometry in GDScript. No external models or Python installation are required to run it.

Use Forward+ with Vulkan. The HUD reads `Vulkan RT` when the required ray-tracing pipeline is available and `Native shadows` on fallback.

| Key | What to look for |
| --- | --- |
| R | Compare native shadows with RT on supported hardware |
| G | Toggle indirect light in RT mode |
| B | Toggle the second bounce with indirect light enabled |
| E | Isolate the blue lamp's indirect contribution while its direct light stays on |
| Space | Start or pause the warm light |
| A / D | Slide the sphere and inspect contact shadows |
| Esc | Quit |

[Native](docs/native.png) · [Direct only](docs/direct.png) · [One bounce](docs/single.png) · [Two bounces](docs/ray.png)

## Use it in a project

1. Copy [addons/mist_light](addons/mist_light) into the same path and keep the [license files and notice](NOTICE.md). This runtime does not need an editor plugin.
2. Follow [the working scene](demo/studio.gd) or the [integration snippet](README.md#接入现有项目). Create one LightWorld per camera. Set up the camera, directional light and primary omni light. Register casting meshes with `track()` and receiving ShaderMaterials with `add_receiver()`. Use [the sample shader](addons/mist_light/surface.gdshader) as a starting point.
3. For indirect light, call `set_bounce_volume()` with world bounds and a static mask, then register diffuse surfaces via `set_reflector()`. The studio uses mask 2 for static geometry and 1 for direct-only moving casters. Two 12 × 7 × 9 probe grids cover the room and the area near the subject. Lighting changes can reuse static ray hits.
4. Call `centre_probes(world_position)` and `sync()` after updating lights and objects each frame. Call `untrack()` before removing a caster and `release()` on teardown. Recreate the instance after resizing the viewport.
5. Keep shader includes and add `*.rgen,*.comp,addons/mist_light/disk_sequence.bin` to the non-resource export filter. Exported builds still need validation.

The runtime supports one directional light and up to five local lights with direct ray shadows. Up to twelve additional omni lights can contribute to indirect light. The included scene uses a directional light, a warm local light and a blue fill.

## Help improve it

[Report a result](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml) on another GPU or [choose a task](TASKS.md). We welcome unchanged and slower results too. If you submit code, read the [contributor agreement](CONTRIBUTOR-AGREEMENT.md) first. You keep your copyright and grant the maintainer commercial sublicensing rights.

The studio and fallback have been tested on Windows with Godot 4.8 stable and an RTX 3060 Laptop GPU. Other platforms remain unverified. Probe lighting approximates diffuse transport. Thin occluders, fast movement and transitions between grids are useful places to look for artifacts.

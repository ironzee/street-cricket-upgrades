# Rooftop lighting review

This pass uses Godot 4.7.2 Compatibility. It preserves batting inputs, the pitch, scoring and collision. b130 starts in daylight; Time settings can switch to dusk. The batting camera moves to a clearer side angle and pushes in more during the run-up.

| Technique | Where to look |
| --- | --- |
| Procedural noise | Deterministically generated, seamless concrete surface variation. |
| Normal mapping | The packed concrete map adds shallow surface normals without changing the roof mesh. |
| Roughness map | Rough patches and worn areas respond differently to the low sun. |
| Ambient occlusion | A material channel darkens concrete cavities; High also enables screen-space AO near contacting geometry. |
| Soft directional shadows | Soft filtered sun shadows and a single instanced soft contact shadow batch for players and stumps. |
| Surface scattering | Warm diffuse wrap on exposed player skin, a Compatibility-friendly approximation of subsurface scattering. |
| Planar reflection | Flat building windows reflect the sky. No extra mirror viewport or water feature. |
| Water caustics | Removed with the runoff puddle at the owner’s request. |
| Fresnel rim light | View-angle falloff keeps edges of sleeves, cheeks and helmets distinct under backlighting. |
| Volumetric fog | A lighter depth-aware street-canyon volume is sampled on Medium and High in optional evening presets. The nearby pitch and sky plate stay clear. |
| Emissive bloom | Evening bulbs glow on Medium and High; direct emission remains on Low. |
| ACES filmic tone mapping | Filmic highlight roll-off across the 3D view. |

The procedural textures and shaders are original to this change; no external art or packages were added.

# Rooftop lighting review

This is a render-only pass for the existing Godot 4.7.2 Compatibility project. It preserves input, the game camera, the pitch, weather rules and collision. The preview keeps the current build stamp until it is released.

| Technique | Where to look |
| --- | --- |
| Procedural noise | Deterministically generated, seamless concrete surface variation. |
| Normal mapping | The packed concrete map adds shallow surface normals without changing the roof mesh. |
| Roughness map | Rough patches and worn areas respond differently to the low sun. |
| Ambient occlusion | A material channel darkens concrete cavities; High also enables screen-space AO near contacting geometry. |
| Soft directional shadows | Filtered sun shadows with softer evening penumbrae and blended split transitions. |
| Surface scattering | Warm diffuse wrap on exposed player skin, a Compatibility-friendly approximation of subsurface scattering. |
| Planar reflection | Flat building windows reflect the sky; a low-resolution mirrored camera reflects the real sky and city in runoff by the cedar tank. The extra camera runs only when that puddle is in frame on Medium or High. |
| Water caustics | Two animated wave fronts focus warm light on the visible shallow concrete bottom near the tank shed. |
| Fresnel rim light | View-angle falloff keeps edges of sleeves, cheeks and helmets distinct under backlighting. |
| Volumetric fog | A depth-aware, height-bounded street-canyon volume is sampled along each view ray on Medium and High. The nearby pitch and sky plate stay clear. |
| Emissive bloom | Evening bulbs glow on Medium and High; direct emission remains on Low. |
| ACES filmic tone mapping | Filmic highlight roll-off across the 3D view. |

The procedural textures and shaders are original to this change; no external art or packages were added.

# Effects

- Own rings are whole and blue-green, those of others red and broken: shape and color both tell them apart. They lie on the height map, are not hidden by fog, and are drawn after the storm.
- Dust takes the brightness of the day (`day_tint`); light (embers, beam, runes) does not.
- Sprites fade within 2.6 m of the eyes.
- `heat.gdshader` copies the picture without anything transparent, so it must be drawn first (`render_priority` -20). Otherwise it wipes out the beam behind it.
- Names of uniforms in `figure.gdshaderinc` must not be used as local names in `air.gdshaderinc`: `sand` broke the figure, hence `sanded`.
- Lower quality makes fewer sprites, never fewer warnings. Setting **Flashes: Reduced** calms the sun and the light; the existing calm setting stops the shaking.
- At most 128 idle sprites are kept. Stones are kept for the next cast, as many as were ever needed at once.

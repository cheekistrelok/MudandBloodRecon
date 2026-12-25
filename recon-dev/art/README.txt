Paint scripts for the men in Recon/assets/sprites (reconMen_*, reconCarry_*, reconVC*Stand, reconPistolShoot).
Need Python with numpy, scipy and Pillow, the Modular Soldiers mod and its art templates; the paths are at the top of
paint.py, bake.py and pack.py.
  UNIT=rf python3 bake.py     (no UNIT, rf, mf, nva, cl, sc, ra)   every body frame of a set
  UNIT=ra python3 one.py      the Ranger's kit and the fireman's carry
  python3 pack.py             sheets into Recon/assets/sprites, frame boxes into src/field/uniforms.lua
  python3 svd.py              the SVD's top sprite and its comparison sheet

Local Force is the user's own Modular Soldiers sheet (local_force_parts.png, crew template):
  python3 lfpack.py          its frames, boxes (MEN.LF) and intel photo. Run after pack.py, which still packs the six older looks.

Paint scripts for the men in Recon/assets/sprites (reconMen_*, reconCarry_*, reconVC*Stand, reconPistolShoot).
Need Python with numpy, scipy and Pillow, the Modular Soldiers mod and its art templates; the paths are at the top of
paint.py, bake.py and pack.py.
  UNIT=rf python3 bake.py     (no UNIT, rf, mf, nva, cl, sc, ra)   every body frame of a set
  UNIT=ra python3 one.py      the Ranger's kit and the fireman's carry
  python3 pack.py             sheets into Recon/assets/sprites, frame boxes into src/field/uniforms.lua
  python3 svd.py              the SVD's top sprite and its comparison sheet

The enemy units are the user's own Modular Soldiers sheets, *_parts.png: Local Force on the crew template, the sniper on
the infiltrator one, the rest on the axis one.
  WHO=lf python3 handpack.py     (or rf, mf, nva, co, cl, sn) its frames, boxes (MEN.LF ...) and intel photo
The Ranger is one too (lrrp_parts.png, the frie template):
  WHO=lrrp python3 ranger.py     his frames, boxes (MEN.RANGER), pistol pose and the carry (lrrpcarry.py)
pack.py, one.py, carry.py and the older painted looks are retired. Do not run pack.py: it would write them back over these.

Rescue missions
  Run LOVE on the rescue directory to bake the eight reconPOW_* frames.
  The survivor uses rescue/parts_POW.png. The carrier uses lrrp_parts.png.
  The bake writes only the rescue frames to Recon/assets/sprites.

Dac Cong
  From recon-dev/art, run python sapper/poses.py then love sapper.
  The baker uses crewposes.json and the Local Force frame boxes in the compiled mod.

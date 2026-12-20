--@export (none)
-- ---------------------------------------------------------------------------
-- Globals used by the qm.toml patches
-- ---------------------------------------------------------------------------

-- Vanilla code limits things to y 0..720 (and a few off-map margins such as
-- 900 / 1010). During a Recon session the same margin is kept relative to
-- the bottom of the taller map: 710 -> mapH - 10, 720 -> mapH, and so on.
function QM_ReconYMax(v)
  if session then return v + (R.mapH - VANILLA_H) end
  return v
end


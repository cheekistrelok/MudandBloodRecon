--@export RECON_WEAPONS, reconWeaponByTag, reconVariants, attachOption, registerVariant, reconBuild, installWeapons, weaponStats, weaponArt
-- ---------------------------------------------------------------------------
-- Recon weapons
--
-- New weapons the mod adds. Each is built by the game's own weaponCreator
-- from the vanilla weapon it is `like` (stats for now), then given its own
-- tag; QuarterMaster's weapon behaviour (QM.Weapons) is copied the same way.
-- Art: assets/sprites/side_<tag>.png and top_<tag>.png (vanilla 100x100
-- layout), loaded by QuarterMaster as the globals the game looks up; the
-- side view is sized like the vanilla rifles (dropped weapon, portrait).
-- The mod's own screens use reconArt_<tag>.png, with its own crop.
-- `crop`: where the reconArt sprite's pixels are in its 100x100 canvas.
-- ---------------------------------------------------------------------------
RECON_WEAPONS = {
  {
    tag = 'm16', name = 'M16', like = 'stg44', crop = { 28, 43, 131, 48 },
    rackScale = 3, completeSide = true,
    rests = { { 37, 20 }, { 112, 24 } },    -- where it lies on the armory hooks (sprite pixels: x, underside)
    -- magazine options: each has its own complete sprites (side_/top_<tag>)
    mags = { { rounds = 20, tag = 'm16' }, { rounds = 30, tag = 'm16_30' } },
    defaultMag = 20,
    sound = 'reconM16Shot',               -- assets/reconM16Shot.wav (old Recon flash game)
    -- Only the top view needs layers. Each side view has its own sprite.
    attach = {
      { key = 'muzzle', label = 'Muzzle', options = {
        { id = 'none', name = 'None' },
        { id = 'supp', name = 'Suppressor', layer = 'reconPart_m16_supp', cropX = 3,
          sound = 'reconM16sShot' },
      } },
      { key = 'under', label = 'Underbarrel', options = {
        { id = 'none', name = 'None' },
        { id = 'm203', name = 'M203', layer = 'reconPart_m16_m203',
          sound = 'reconM16m203Shot', bulk = 3 },
      } },
    },
    text = 'M16, 5.56mm select-fire rifle. Light, fast and accurate, if it is kept clean.',
    title = 'Rifle, 5.56mm, M16A1',
    brief = 'Gas-operated, select-fire rifle designed by Eugene Stoner at ArmaLite as the AR-15 '
      .. 'and manufactured by Colt\'s Patent Firearms. Adopted as the M16 in 1964 and issued '
      .. 'to Army and Marine units in Vietnam from 1965-66; standardised as the M16A1 in 1967 '
      .. 'with a forward assist and a chromed chamber. Light, short and quick to handle in '
      .. 'jungle, but the early rifles earned a reputation for jamming until cleaning kits '
      .. 'and better ammunition reached the field.',
  },
}
reconWeaponByTag = {}
-- every game tag the mod adds -> { base = weapon, rounds = n, opts = {attachment options} }
-- Magazine tags are registered at start; attachment builds (e.g. m16_30_supp_m203)
-- are made the first time a soldier carries one (reconBuild).
reconVariants = {}
-- Captured equipment is unlocked by card.
-- AK-47: Type 56 side art and Flash Recon sound (AK47shot);
-- top_ak47 drawn for the mod in the vanilla top-sprite style.
RECON_WEAPONS.enemy = {
  {
    tag = 'ak47', name = 'AK-47', like = 'stg44', sound = 'reconAK47Shot',
    mags = { { rounds = 30, tag = 'ak47', jamPercent = 0.8 } }, defaultMag = 30,
    artPrefix = 'side_', rackScale = 4,
    crop = { 2, 32, 96, 32 }, rests = { { 31, 15 }, { 84, 17 } },
    brief = 'Gas-operated 7.62x39mm assault rifle designed by Mikhail Kalashnikov and adopted by the '
      .. 'Soviet Army in 1949. Copies from the Soviet Union, China (Type 56) and the Eastern Bloc armed '
      .. 'the NVA and the Viet Cong. Heavier and less accurate at range than the M16, but famously '
      .. 'reliable: it fires wet, muddy and uncleaned. Captured rifles were prized by recon teams, whose '
      .. 'muzzle report then sounded like the enemy\'s.',
    text = 'AK-47, 7.62mm assault rifle. Rugged, simple and reliable, it keeps firing when wet and dirty.',
    title = 'Rifle, 7.62mm, AK-47',
  },
}
-- The rest of the armory, in wall order after the M16. unlock: the career
-- rank that puts it on the wall (1: from the start). vanilla: the game's own
-- weapon, used as it is (its tag, stats, sprites and sound). The flash
-- weapons (side sprite from the old Recon flash game, scaled to the M16's
-- size; top sprite drawn from it; shot sound from the flash game) take the
-- stats of the closest vanilla weapon (`like`) with their own magazine.
RECON_WEAPONS.extra = {
  {tag='m1Carbine',name='M1 Carbine',vanilla=true,unlock=1,artPrefix='side_',
   rackScale=5,crop={24,44,70,18},rests={{21,7},{53,13}},
   title='Carbine, cal .30, M1',
   text='M1 Carbine, .30 caliber semi-automatic carbine. Light and handy, but weak at range.',
   brief='Light semi-automatic carbine developed by Winchester in 1941 for rear-echelon troops, '
     ..'officers and crews who needed more than a pistol. Over six million were made in the Second '
     ..'World War, more than any other American service arm. In Vietnam it armed advisers, '
     ..'Special Forces camps, the ARVN and the CIDG irregulars, and its small size and light '
     ..'weight suited the Vietnamese soldiers who carried it. The .30 Carbine round lacks the '
     ..'reach and stopping power of a rifle cartridge.'},
  {tag='m2CarbineA1',name='M2A1 Carbine',vanilla=true,unlock=3,artPrefix='side_',
   rackScale=5,crop={24,44,70,18},rests={{21,7},{52,13}},
   title='Carbine, cal .30, M2A1',
   text='M2A1 Carbine, .30 caliber automatic carbine with a 30-round magazine.',
   brief='In 1944 the US Army adopted the M2, a selective-fire version of the Winchester M1 Carbine. '
     ..'A small lever on the left side of the receiver gave the rifleman automatic fire, and a '
     ..'curved 30-round magazine doubled the capacity of the original carbine. The M2 saw extensive'
     ..' service in Korea. In Vietnam it was a familiar sight in the hands of South Vietnamese '
     ..'troops and their American advisers, particularly in the years before the M16 arrived.'},
  {tag='m1',name='M1 Garand',vanilla=true,unlock=1,artPrefix='side_',rackScale=5,
   crop={10,36,79,25},rests={{30,13},{62,19}},
   attach={{key='optic',label='Optic',options={
     {id='none',name='Iron sights'},
     {id='scope',name='Scope',weaponTag='scopedGarand',requires='scopes',
      sideRegion={x=37,y=36,w=29,h=6,dx=37,dy=36}},
   }}},
   title='Rifle, cal .30, M1 Garand',
   text='M1 Garand, .30-06 semi-automatic rifle. Eight rounds in an en bloc clip.',
   brief='Designed by John Garand at Springfield Armory and adopted by the US Army in 1936. The M1 '
     ..'was the standard American infantry rifle through the Second World War and Korea. Its '
     ..'eight-round clip flies out with a distinctive ping after the last shot. In Vietnam the ARVN'
     ..' carried large numbers of surplus Garands until the issue of M16s gathered pace in 1968. The'
     ..'change saved a rifleman several pounds before he even counted his ammunition.'},
  {tag='bar',name='BAR',vanilla=true,unlock=2,rackScale=3,
   crop={1,4,117,31},rests={{52,16},{96,21}},
   title='Rifle, automatic, cal .30, M1918A2',
   text='Browning Automatic Rifle, .30-06 automatic rifle. Heavy, but it hits hard at any range.',
   brief='John Browning\'s automatic rifle, rushed to France in 1918 and the backbone of the '
     ..'American rifle squad through the Second World War and Korea. The M1918A2 fires the full-power '
     ..'.30-06 round from 20-round magazines, at a slow or fast rate selected on the receiver. At '
     ..'nearly twenty pounds it is a load, but stocks were handed to the ARVN, the CIDG and early '
     ..'advisers, and its long-range punch still counted in the hills.'},
  {tag='shotgun',name='Steven 77E',vanilla=true,unlock=3,artPrefix='side_',rackScale=4,
   crop={0,40,91,23},rests={{32,11},{76,17}},
   title='Shotgun, 12 gauge, Steven 77E',
   text='Steven 77E, 12-gauge pump shotgun. Effective at close quarters, short ranged.',
   brief='In 1963 the US government turned to Stevens Arms to supplement its supply of Ithaca '
     ..'Model 37 shotguns. The 77E was a military version of the commercial Model 77, with a '
     ..'short barrel and a rubber pad on the butt. Most had a shortened stock to suit the '
     ..'South Vietnamese troops who were to carry them. In Vietnam the 77E also saw service '
     ..'with American military police and infantry patrols. Point men valued the heavy charge '
     ..'of buckshot at the short ranges common on a jungle trail.'},
  {
    tag = 'tommy', name = 'Thompson', vanilla = true, unlock = 1, artPrefix = 'side_',
    rackScale = 5, crop = { 26, 40, 69, 21 }, rests = { { 15, 8 }, { 56, 17 } },
    like = 'tommy',
    attach = { { key = 'stock', label = 'Stock', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', completeSide = true, topStart = 51,
        crop = { 1, 2, 50, 21 }, recoil = 2, bulk = -2 },
    } } },
    title = 'Submachine gun, cal .45, Thompson M1A1',
    text = 'Thompson M1A1, .45 caliber submachine gun. Heavy, but it hits hard and fires fast.',
    brief = 'The "Tommy gun", designed by John T. Thompson and made by Auto-Ordnance. The simplified '
      .. 'M1 and M1A1 of 1942 equipped American troops through the Second World War, and stocks of '
      .. 'them were still being handed out in Vietnam to advisers, Special Forces, the ARVN and local '
      .. 'militias. Heavy for its size and short ranged, but its .45 ACP rounds stop a man at jungle '
      .. 'distances and the weapon keeps working when dirty.',
  },
  {
    tag = 'm3', name = 'Grease gun', vanilla = true, unlock = 1, artPrefix = 'side_',
    like = 'm3', rackScale = 4,
    crop = { 25, 38, 72, 27 }, rests = { { 10, 5 }, { 56, 7 } },
    attach = { { key = 'muzzle', label = 'Muzzle', options = {
      { id = 'none', name = 'None' },
      { id = 'supp', name = 'Suppressor', sound = 'reconM16sShot',
        -- Use only the vanilla Sten Mk VI suppressor, aligned to the M3 muzzle.
        cropX = 2, completeSide = true, layer = 'stenMKVI',
        region = { x = 44, y = 75, w = 4, h = 10, dx = 43, dy = 65 } },
    } } },
    title = 'Submachine gun, cal .45, M3A1',
    text = 'M3A1 "grease gun", .45 caliber submachine gun. Cheap, light and slow firing.',
    brief = 'Stamped-steel .45 submachine gun built by General Motors\' Guide Lamp division as a '
      .. 'cheap replacement for the Thompson, adopted in 1942 and nicknamed for its likeness to a '
      .. 'mechanic\'s grease gun. The M3A1 stayed in service with tank crews and support units well '
      .. 'into Vietnam, where recon men liked its light weight and slow, controllable rate of fire.',
  },
  {
    tag = 'm14', name = 'M14', like = 'g43', unlock = 2, sound = 'reconM14Shot',
    mags = { { rounds = 20, tag = 'm14' } }, defaultMag = 20,
    rackScale = 4, crop = { 1, 5, 109, 31 }, rests = { { 39, 14 }, { 92, 23 } },
    attach = { { key = 'optic', label = 'Optic', options = {
      { id = 'none', name = 'Iron sights' },
      { id = 'scope', name = 'Scope', requires = 'scopes', rangeDelta = 100,
        completeSide = true, layer = 'reconPart_m14_scope' },
    } } },
    title = 'Rifle, 7.62mm, M14',
    text = 'M14, 7.62mm battle rifle. Long range and hard hitting, but heavy, with a strong kick.',
    brief = 'Springfield Armory\'s successor to the M1 Garand, adopted in 1957 and chambered for the '
      .. '7.62mm NATO round with a 20-round box magazine. The first US troops in Vietnam carried it '
      .. 'until the M16 replaced it from 1966-67. Accurate and powerful at long range, it was too '
      .. 'heavy and too long for jungle work, and nearly uncontrollable on full auto, so most were '
      .. 'locked to semi-automatic fire.',
  },
  {
    tag = 'm14e2', name = 'M14E2', like = 'g43', unlock = 4, sound = 'reconM14Shot',
    autoRPM = 750, defaultMag = 20,
    mags = { { rounds = 20, tag = 'm14e2' }, { rounds = 40, tag = 'm14e2_40' } },
    attach = { { key = 'barrel', label = 'Barrel', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', topRows = 76, cropLeft = 19, bulk = -2 },
    } } },
    rackScale = 4, crop = { 1, 9, 110, 28 }, rests = { { 28, 11 }, { 94, 16 } },
    title = 'Rifle, automatic, 7.62mm, M14E2',
    text = 'M14E2, 7.62mm automatic rifle. Hard hitting, with a heavy kick on full auto.',
    brief = 'Developed in the early 1960s to take over the squad automatic rifle role formerly filled by'
      .. ' the BAR. Springfield Armory fitted the M14 with a straight-line stock, pistol grip, '
      .. 'folding foregrip and bipod. Men of the US 1st Infantry Division carried the M14E2 in '
      .. 'Vietnam in 1966. The new stock helped keep the muzzle down, but the rifle still kicked hard'
      .. ' and a burst could empty the 20-round magazine in less than two seconds.',
  },
  {
    tag = 'stoner63', name = 'Stoner 63', autoRPM = 600, range = 350, like = 'fg42', unlock = 3, sound = 'reconStoner63Shot',
    mags = { { rounds = 30, tag = 'stoner63' } }, defaultMag = 30,
    rackScale = 3, crop = { 1, 15, 117, 32 }, rests = { { 41, 13 }, { 95, 16 } },
    title = 'Rifle, 5.56mm, Stoner 63',
    text = 'Stoner 63, 5.56mm automatic rifle. Accurate and reliable; a favorite of special forces.',
    brief = 'A modular 5.56mm weapon system designed by Eugene Stoner after he left ArmaLite and '
      .. 'built by Cadillac Gage: one receiver could be set up as a carbine, a rifle or a machine gun. '
      .. 'The Navy SEALs and some Marine and Army recon units took it to Vietnam. More demanding to '
      .. 'maintain than the M16, but accurate and steady in automatic fire.',
  },
  {
    tag = 'stonerLMG', name = 'Stoner LMG', autoRPM = 600, range = 350, like = 'fg42', unlock = 3,
    sound = 'reconStoner63Shot', bulk = 12, feed = 'belt',
    mags = { { rounds = 150, tag = 'stonerLMG' } }, defaultMag = 150,
    rackScale = 3, crop = { 5, 14, 113, 31 }, rests = { { 37, 14 }, { 91, 17 } },
    title = 'Machine gun, light, 5.56mm, Stoner 63A',
    text = 'Stoner LMG, 5.56mm. Belt-fed automatic fire with a heavier load.',
    brief = 'Eugene Stoner designed the 63 series at Cadillac Gage in the early 1960s. Turning the rifle'
      .. ' receiver upside down put the gas system below the barrel and left room on top for a belt '
      .. 'feed. In Vietnam the Navy SEALs took a particular liking to the 63A light machine gun. A '
      .. 'drum slung under the gun held a 150-round belt of 5.56mm ammunition, giving a small patrol '
      .. 'considerable firepower in a very light package.',
  },
  {
    tag = 'xm177', name = 'XM177', range = 325, like = 'm2CarbineA1', unlock = 4, sound = 'reconXM177Shot',   -- full auto, the M2A1's stats
    mags = { { rounds = 20, tag = 'xm177' }, { rounds = 30, tag = 'xm177_30' } }, defaultMag = 20,
    rackScale = 3, crop = { 5, 44, 118, 47 }, rests = { { 35, 20 }, { 100, 25 } },
    title = 'Submachine gun, 5.56mm, XM177E2 (Colt Commando)',
    text = 'XM177E2 "Colt Commando", 5.56mm carbine. Short and handy; loud, with less range.',
    brief = 'Colt\'s shortened M16 with a telescoping stock and a long moderator on its 11.5-inch '
      .. 'barrel, issued from 1967 to Special Forces, MACV-SOG and LRRP teams who needed a compact '
      .. 'weapon for helicopter work and close jungle fighting. The short barrel costs range and '
      .. 'velocity and makes a fierce muzzle flash and report.',
  },
  {
    tag = 'm60', name = 'M60', like = 'm1919', unlock = 5, sound = 'reconM60Shot',
    mags = { { rounds = 200, tag = 'm60' } }, defaultMag = 200,
    feed = 'belt', rackScale = 3, crop = { 3, 1, 120, 52 }, rests = { { 32, 25 }, { 98, 25 } },
    attach = { { key = 'barrel', label = 'Barrel', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', topRows = 81, cropLeft = 10, cropRight = 103,
        capacity = 400, noSpares = true, recoil = 1, bulk = -1 },
    } } },
    title = 'Machine gun, 7.62mm, M60',
    text = 'M60, 7.62mm belt-fed machine gun. A lot of firepower; heavy and slow to handle.',
    brief = 'The US Army\'s general purpose machine gun from 1957, borrowing from the German FG 42 '
      .. 'and MG 42 and fed from a belt of 7.62mm NATO. Nicknamed "the Pig" by the grunts who carried '
      .. 'it, it gave a squad its base of fire in Vietnam. Recon teams sometimes carried one to break '
      .. 'contact. The cut-down version carries one 400-round belt and no spares. It kicks harder and is less accurate.',
  },
  {
    tag = 'swedishK', name = 'Swedish K', like = 'sten', unlock = 5,
    autoRPM = 600, range = 200, bulk = 6, recoilDelta = -3,
    defaultMag = 36, mags = { { tag = 'swedishK', rounds = 36, jamPercent = 0.3 } },
    artPrefix = 'side_', rackScale = 5, crop = { 6, 5, 66, 23 }, rests = { { 9, 6 }, { 52, 9 } },
    attach = { { key = 'muzzle', label = 'Muzzle', options = {
      { id = 'none', name = 'None' },
      { id = 'supp', name = 'Suppressor', requires = 'suppressor', sound = 'reconM16sShot',
        completeArt = true, cropLeft = 0, cropRight = 83 },
    } } },
    title = 'Submachine gun, 9mm, Carl Gustaf m/45',
    text = 'Swedish K, 9mm submachine gun. Reliable, with a light kick and a 36-round magazine.',
    brief = 'Adopted by the Swedish Army in 1945, the Carl Gustaf m/45 took its American nickname '
      .. 'from the Swedish word kulsprutepistol. In Vietnam the Swedish K was a favorite of Navy '
      .. 'SEALs and men working for the CIA. Its straight 36-round magazine fed reliably in mud '
      .. 'and sand. The slow, even beat of the gun and its light recoil made it easy to keep a '
      .. 'short burst on target. Suppressed versions saw service on clandestine patrols.',
  },
  {
    tag = 'browningAuto5', name = 'Browning Auto 5', like = 'shotgun', action = 'semi', unlock = 5,
    defaultMag = 5, mags = { { tag = 'browningAuto5', rounds = 5 } },
    artPrefix = 'side_', rackScale = 4, crop = { 0, 0, 91, 23 }, rests = { { 32, 10 }, { 76, 17 } },
    title = 'Shotgun, 12 gauge, Browning Auto 5',
    text = 'Browning Auto 5, 12-gauge semi-automatic shotgun. Quick follow-up shots at close range.',
    brief = 'John Browning designed the Auto 5 at the turn of the century. First made in Belgium '
      .. 'by Fabrique Nationale, the gun was known to generations of duck hunters by the hump '
      .. 'at the rear of its receiver. The British SAS carried it on jungle patrols in Malaya. '
      .. 'In Vietnam the Auto 5 was a rare sight. Some American troops reportedly wrote home '
      .. 'for one. Its long-recoil action let a point man fire a second shot without working a pump.',
  },
}
-- Original Flash inventory IDs. Keep the Steam game behaviour templates.
RECON_WEAPONS.flash={[100]='ak47'}
do
  local captures={
    {91,'vcPps43','PPS-43','tommy',35,44},
    {92,'vcMat49s','MAT-49S','m3',32,49},
    {93,'vcSvd','SVD','g43',10,62},
    {94,'vcMusket','Musket','g43',1,64},
    {95,'vcBaikal','SxS shotgun','g43',2,59},
    {96,'vcMosin','Mosin-Nagant','g43',5,62},
    {97,'vcRpd','RPD','m1919',100,58},
    {98,'vcMat49','MAT-49','m3',32,40},
    {99,'vcSks','SKS','g43',10,55},
  }
  -- The two supports are measured from the top left of the 68 x 32 crop.
  -- rack supports (from the top left of the 68 x 32 crop), then the armory texts
  local display={
    [91]={14,7,56,10,artPrefix='side_',rackScale=4,crop={0,3,72,28},title='Submachine gun, 7.62mm, PPS-43',
      text='PPS-43, 7.62mm submachine gun. Compact and fast firing, short ranged.',
      brief='Designed by Alexei Sudayev and built inside besieged Leningrad from 1942, the PPS-43 '
        ..'is stamped steel with a folding stock: cheap, light and quick to make. It fires the '
        ..'7.62x25mm Tokarev pistol round from a curved 35-round magazine. China copied it as the '
        ..'Type 54, and Soviet and Chinese guns reached Main Force and local units alike.'},
    [92]={27,8,68,8,variantOnly=true,artPrefix='side_',rackScale=4,crop={12,39,81,30},title='Submachine gun, 9mm, MAT-49 (suppressed)',
      text='MAT-49, suppressed submachine gun. Quiet, compact, short ranged.',
      brief='A MAT-49 with a long suppressor in place of its barrel shroud, as carried by the '
        ..'counter-recon teams that hunted American patrols on the infiltration routes. Captured '
        ..'French guns were reworked in Viet Minh and Viet Cong workshops, and a quiet weapon gave '
        ..'its owner the first shot in an ambush. The suppressor cuts its report at the cost of '
        ..'range and extra weight.'},
    [93]={32,15,85,24,artPrefix='side_',rackScale=4,crop={0,0,104,27},title='Rifle, 7.62mm, sniper, SVD',
      text='SVD Dragunov, 7.62mm sniper rifle. Scoped, semi-automatic, ten rounds.',
      brief='Yevgeny Dragunov\'s semi-automatic sniper rifle, adopted by the Soviet Army in 1963 '
        ..'with the PSO-1 telescopic sight. It fires the full-power 7.62x54R round from a 10-round '
        ..'magazine. Few if any reached Vietnam during the war, where enemy snipers mostly used '
        ..'scoped Mosin-Nagants, but in Recon it marks the enemy\'s best marksmen.'},
    [94]={32,10,78,14,artPrefix='side_',rackScale=4,crop={0,0,103,23},title='Musket, muzzle-loading',
      text='Muzzle-loading musket. One shot, then a long reload.',
      brief='Old muzzle-loading long guns, some from the French colonial years and some made by '
        ..'village smiths, hung in Vietnamese homes for hunting and for driving off thieves. Early '
        ..'in the war local guerrillas fought with whatever they had, and a musket loaded with '
        ..'scrap and black powder still kills at close range. One shot, then a long reload.'},
    [95]={32,7,78,17,artPrefix='side_',rackScale=4,crop={0,0,91,23},
      title='SxS shotgun, break action',
      text='SxS shotgun. Two shots before the barrels must be broken open to reload.',
      brief='The two barrels of this sporting gun sit side by side and hinge down together to '
        ..'expose the chambers. In the early years of the war in Vietnam, local guerrillas often '
        ..'carried whatever hunting arms they could find. A load of buckshot was dangerous at '
        ..'the width of a village lane, but the gun had little reach across an open paddy.'},
    [96]={24,9,73,18,artPrefix='side_',rackScale=4,crop={8,37,90,23},
      attach={{key='optic',label='Optic',options={
        {id='none',name='Iron sights'},
        {id='pu',name='PU scope',weaponTag='vcMosinPU',requires='scopes'},
      }}},
      title='Rifle, 7.62mm, Mosin-Nagant',
      text='Mosin-Nagant, 7.62mm bolt-action rifle. Slow, but powerful and accurate.',
      brief='The Russian Empire\'s service rifle of 1891, made by the millions through two world '
        ..'wars as the M1891/30 rifle and the M44 carbine. China built the carbine as the Type 53, '
        ..'and both reached the NVA and the Viet Cong in large numbers. A five-round bolt action, '
        ..'slow to fire but powerful and accurate; with a PU scope it was the enemy\'s standard '
        ..'sniper rifle in Vietnam.'},
    [97]={28,10,78,17,artPrefix='side_',rackScale=4,crop={2,34,96,36},
      attach={{key='barrel',label='Barrel',options={
        {id='none',name='Standard'},
        {id='cut',name='Cut-down',topRows=69,cropLeft=24,rangeDelta=-50,bulk=-6},
      }}},
      title='Machine gun, light, 7.62mm, RPD',
      text='RPD, 7.62mm belt-fed light machine gun.',
      brief='Vasily Degtyaryov\'s light machine gun, adopted by the Soviet Army around 1953 and '
        ..'chambered for the same 7.62x39mm round as the AK and SKS. It feeds from a 100-round '
        ..'belt carried in a drum under the gun and fires from a folding bipod. China built it '
        ..'as the Type 56 light machine gun, and it was the base of fire of the NVA infantry '
        ..'squad. Recon teams cut down captured RPDs for their point and tail men.'},
    [98]={14,7,55,8,artPrefix='side_',rackScale=4,crop={25,39,68,30},
      attach={{key='muzzle',label='Muzzle',options={
        {id='none',name='Standard'},
        {id='supp',name='Suppressor',weaponTag='vcMat49s',requires='suppressor'},
      }}},
      title='Submachine gun, 9mm, MAT-49',
      text='MAT-49, 9mm submachine gun. Compact and reliable, short ranged.',
      brief='The French Army\'s submachine gun from 1949, made by the Manufacture d\'Armes de Tulle. '
        ..'Its 32-round magazine folds forward under the barrel for carrying, and a grip safety '
        ..'keeps it from firing if dropped. Thousands were captured from the French in Indochina, '
        ..'and Viet Minh workshops rebarrelled many of them for the Soviet 7.62x25mm round.'},
    [99]={33,10,72,17,artPrefix='side_',rackScale=4,crop={12,40,86,21},title='Carbine, 7.62mm, SKS',
      text='SKS, 7.62mm semi-automatic carbine. Ten rounds, accurate and reliable.',
      brief='Sergei Simonov\'s semi-automatic carbine, adopted by the Soviet Army after the Second '
        ..'World War and the first to fire the 7.62x39mm round. It loads from stripper clips into '
        ..'a fixed 10-round magazine and carries a folding bayonet. China made it as the Type 56 '
        ..'carbine, and until AKs were plentiful it was the most common rifle of the Viet Cong and '
        ..'the NVA.'},
  }
  for _,row in ipairs(captures) do
    local id,tag,label,template,n,width=unpack(row)
    RECON_WEAPONS.flash[id]=tag
    local info=display[id]
    table.insert(RECON_WEAPONS.enemy,{
      tag=tag,name=label,like=template,autoRPM=(tag=='vcMat49' or tag=='vcMat49s') and 600 or nil,defaultMag=n,mags={{tag=tag,rounds=n}},
      title=info.title,text=info.text,brief=info.brief,
      sound=id==92 and 'reconM16sShot' or nil,
      variantOnly=info.variantOnly,attach=info.attach,artPrefix=info.artPrefix,rackScale=info.rackScale,
      crop=info.crop or {16,34,68,32},rests={{info[1],info[2]},{info[3],info[4]}}
    })
  end
  -- Additional captures use their full-size side art in the folder and on
  -- the rack. Coordinates are measured from the cropped sprite's top left.
  local ak = RECON_WEAPONS.enemy[1]
  local additions={
    {tag='madsen',name='Madsen M/50',like='sten',autoRPM=550,range=200,bulk=5,recoilDelta=-2,
      defaultMag=32,mags={{tag='madsen',rounds=32,jamPercent=0.6}},
      crop={8,6,64,22},rests={{8,4},{51,6}},grip={42,10},
      title='Submachine gun, 9mm, Madsen M/50',
      text='Madsen M/50, 9mm submachine gun. Compact, with a steady rate of fire and little kick.',
      brief='The Danish firm Dansk Industri Syndikat introduced its first postwar submachine gun '
        ..'in 1946. The M/50 had a receiver made of two pressed steel halves that opened like a book. '
        ..'With the wire stock folded against the side it made a handy traveling companion. '
        ..'A rare sight in Vietnam, one turned up at the Da Nang air terminal slung over the '
        ..'shoulder of a man in civilian clothes. He declined to say where he got it.'},
    {tag='mac10',name='MAC-10',like='m3',autoRPM=1100,range=150,bulk=5,recoilDelta=-2,
      defaultMag=30,mags={{tag='mac10',rounds=30,jamPercent=0.8}},
      crop={16,14,32,26},rests={{5,9},{26,10}},grip={33,20},
      attach={{key='muzzle',label='Muzzle',options={
        {id='none',name='None'},
        {id='supp',name='Suppressor',requires='suppressor',sound='reconM16sShot',
          completeArt=true,cropLeft=5,cropRight=63},
      }}},
      title='Submachine gun, cal .45, Ingram M10',
      text='MAC-10, .45 caliber submachine gun. Compact and very fast firing.',
      brief='Gordon Ingram designed the Model 10 in the 1960s. The magazine went up through '
        ..'the pistol grip and the bolt rode over the barrel, making the gun little longer '
        ..'than a service pistol with its stock collapsed. In Vietnam, Mitch WerBell used '
        ..'early Ingrams to demonstrate his SIONICS suppressors. The .45 model took a modified '
        ..'30-round magazine from the M3 grease gun and could empty it in under two seconds.'},
    {tag='vcVz58',name='VZ 58',like=ak.like,sound=ak.sound,defaultMag=ak.defaultMag,
      mags={{tag='vcVz58',rounds=ak.defaultMag,jamPercent=0.4}},
      recoilDelta=-3,bulkDelta=-1,crop={0,0,100,34},rests={{32,11},{82,19}},grip={56,9},
      title='Rifle, 7.62mm, VZ 58',
      text='VZ 58, 7.62mm assault rifle. Lighter than the AK-47 with less recoil.',
      brief='Adopted by Czechoslovakia in 1958, the VZ 58 was the work of Czech designer '
        ..'Jiri Cermak. A few came home from Vietnam as war trophies. The curved magazine '
        ..'and the shape of the front sight make it easy to mistake for a Kalashnikov. '
        ..'Both rifles fire the same 7.62x39mm cartridge, but the Czech rifle has a different '
        ..'action and its light alloy magazine will not fit the AK.'},
    {tag='vcPpsh41',name='PPSh-41',like='ppsh41',range=175,defaultMag=35,
      mags={{tag='vcPpsh41',rounds=35,jamPercent=0.8,magSprite='mp40Mag'},
            {tag='vcPpsh41_71',rounds=71,bulkDelta=2,jamPercent=1.8,feed='drum'}},
      crop={1,3,70,27},rests={{11,9},{54,16}},grip={45,46},
      title='Submachine gun, 7.62mm, PPSh-41',
      text='PPSh-41, 7.62mm submachine gun. Fast firing, with a short effective range.',
      brief='Designed by Georgy Shpagin for the Red Army, the PPSh-41 used stamped steel parts '
        ..'that Soviet factories could turn out by the million during the Second World War. '
        ..'In Vietnam the North Vietnamese carried both Soviet guns and the Chinese Type 50 copy. '
        ..'The curved box holds 35 rounds. The familiar 71-round drum gives the gunner twice as '
        ..'much ammunition at hand, but adds weight and is more prone to feed trouble.'},
    {tag='vcRp46',name='RP-46',like='m1919',defaultMag=250,feed='belt',
      crop={2,32,93,24},rests={{28,16},{78,16}},topCentre={44,59},grip={50,43},
      title='Machine gun, 7.62mm, RP-46',
      text='RP-46 belt-fed machine gun. Heavy, with a long burst and a large ammunition supply.',
      brief='Adopted by the Soviet Army in 1946 as a company machine gun. A heavier barrel and a '
        ..'removable belt feed allowed the wartime DPM to sustain longer bursts. With the feed unit '
        ..'removed it could still take the old 47-round pans. In Vietnam the NVA and Viet Cong used '
        ..'the RP-46 alongside the lighter RPD. The two guns took different ammunition. The RP-46 '
        ..'fired the full-length 7.62mm rifle cartridge from a 250-round belt.'},
    {tag='vcDp',name='DP-27',like='bren',defaultMag=47,feed='pan',magSprite='ammoPan',
      crop={2,38,97,17},rests={{30,12},{83,13}},topCentre={44,59},grip={50,43},
      title='Light machine gun, 7.62mm, DP-27',
      text='DP-27 light machine gun. Pan-fed and lighter than the RP-46.',
      brief='Vasily Degtyaryov designed this light machine gun for the Red Army in the 1920s. It served '
        ..'as the standard Soviet squad automatic weapon through the Second World War. In Vietnam the Viet'
        ..' Cong still carried the old Degtyaryov alongside newer belt-fed guns. Its broad, flat pan'
        ..' makes it easy to recognize from above. Each pan holds 47 rounds of the same'
        ..' rimmed 7.62mm cartridge as the Mosin-Nagant rifle.'},
    {tag='vcMosinPU',variantOnly=true,name='Mosin PU',like='scopedK98',defaultMag=5,
      crop={3,33,95,27},rests={{27,12},{77,20}},topCentre={44,60},grip={50,43},
      title='Sniper rifle, 7.62mm, Mosin-Nagant PU',
      text='Mosin-Nagant with a PU scope. Long range, bolt action.',
      brief='The short PU telescope sits above the receiver of this Mosin-Nagant. A turned-down '
        ..'bolt handle clears the sight as the rifleman works the action. The scope gives a '
        ..'marksman a better view down a trail or across a clearing. The magazine holds five '
        ..'rounds and the bolt must be worked after every shot.'},
  }
  for _,w in ipairs(additions) do
    w.artPrefix,w.rackScale='side_',4
    w.mags=w.mags or {{tag=w.tag,rounds=w.defaultMag}}
    RECON_WEAPONS.enemy[#RECON_WEAPONS.enemy+1]=w
  end
end
for _, list in ipairs({ RECON_WEAPONS, RECON_WEAPONS.enemy, RECON_WEAPONS.extra }) do
  for _, w in ipairs(list) do
    reconWeaponByTag[w.tag] = w
    if not w.vanilla then
      for _, m in ipairs(w.mags or { { tag = w.tag } }) do
        reconVariants[m.tag] = { base = w, rounds = m.rounds, magTag = m.tag, magazine = m, opts = {} }
      end
    end
  end
end

-- Pistols: the sidearm every soldier carries (art and sounds from the old
-- Recon flash game). unlock: the career rank that puts it in the armory (on
-- the pistol rack along the top of the wall) and in the squad folder's
-- pistol folder. Built from the M1 Carbine, then given their own stats; no
-- bulk, and a soldier never runs out of pistol rounds.
squad.PISTOLS = {
  { tag = 'colt1903', unlock = 1, name = 'Colt M1903', sound = 'reconHiPowerShot', crop = { 37, 40, 27, 20 },
    stats = { ammo = 8, range = 160, damage = 35, recoil = 3, jam = 2 },
    title = 'Pistol, cal .32, Colt M1903 Pocket Hammerless',
    text = 'Colt M1903, .32 caliber pocket pistol. Small and light; weak rounds.',
    brief = 'A slim .32 ACP pocket pistol designed by John Browning and made by Colt until 1945. The '
      .. 'Army issued it to general officers, and old ones were still carried in Vietnam as a light '
      .. 'last-ditch weapon.' },
  { tag = 'm10revolver', unlock = 1, name = 'S&W Model 10', sound = 'reconColt1911Shot', crop = { 33, 40, 34, 23 },
    stats = { ammo = 6, range = 170, damage = 50, recoil = 6, jam = 0 },
    title = 'Revolver, cal .38, Smith & Wesson Model 10',
    text = 'Smith & Wesson Model 10, .38 Special revolver. Six rounds; it never jams.',
    brief = 'The Military & Police revolver, made by Smith & Wesson since 1899. The Air Force and Navy '
      .. 'issued .38s to aircrew, and Army helicopter crews and tunnel rats carried them in Vietnam. '
      .. 'Slow to reload, but it never jams.' },
  { tag = 'coltCommander', unlock = 3, name = 'Colt Commander', sound = 'reconColtCommanderShot', crop = { 34, 40, 32, 26 },
    stats = { ammo = 7, range = 160, damage = 60, recoil = 8, jam = 2 },
    title = 'Pistol, cal .45, Colt Commander',
    text = 'Colt Commander, .45 caliber pistol. A shorter, lighter 1911; a little less range.',
    brief = 'Colt\'s shortened 1911 with an aluminium frame and a 4.25-inch barrel, introduced in 1950 '
      .. 'as a lighter pistol for officers. Privately bought Commanders found their way into the '
      .. 'holsters of advisers and Special Forces men in Vietnam.' },
  { tag = 'hiPower', unlock = 3, name = 'Browning Hi-Power', sound = 'reconHiPowerShot', crop = { 34, 40, 32, 21 },
    stats = { ammo = 13, range = 180, damage = 45, recoil = 5, jam = 2 },
    title = 'Pistol, 9mm, Browning Hi-Power',
    text = 'Browning Hi-Power, 9mm pistol. Thirteen rounds in the magazine; light recoil.',
    brief = 'The last design of John Browning, finished by Dieudonne Saive at FN Herstal in 1935. Its '
      .. 'double-stack 13-round magazine made it popular with special operations units, and MACV-SOG '
      .. 'teams carried them, often with a suppressor, across the border.' },
  { tag = 'colt1911', unlock = 4, name = 'M1911A1', sound = 'reconColt1911Shot', crop = { 33, 40, 35, 22 },
    stats = { ammo = 7, range = 180, damage = 60, recoil = 7, jam = 2 },
    title = 'Pistol, cal .45, M1911A1',
    text = 'M1911A1, .45 caliber pistol. Standard issue sidearm; heavy rounds that stop a man.',
    brief = 'John Browning\'s .45 automatic, adopted by the US Army in 1911 and improved as the M1911A1 '
      .. 'in 1924. The standard American sidearm through two world wars, Korea and Vietnam, carried '
      .. 'by officers, machine gunners, radiomen and tunnel rats. Seven rounds of .45 ACP.' },
}
squad.PISTOL, squad.PISTOL_DEFAULT = {}, 'colt1903'
-- the career rank of the player's profile (also during a mission)
function squad.careerRank()
  local p = (session and session.profile) or currentPlayer()
  return p and type(p.reconCareer) == 'table' and num(p.reconCareer.rank, 1) or 1
end
function squad.pistolsUnlocked(rank)
  rank = rank or squad.careerRank()
  local list = {}
  for _, w in ipairs(squad.PISTOLS) do if num(w.unlock, 1) <= rank then list[#list + 1] = w end end
  return list
end
function squad.pistolsAt(rank)
  local list = {}
  for _, w in ipairs(squad.PISTOLS) do if num(w.unlock, 1) == rank then list[#list + 1] = w end end
  return list
end
for _, w in ipairs(squad.PISTOLS) do
  w.like, w.pistol = 'm1Carbine', true
  w.mags, w.defaultMag = { { rounds = w.stats.ammo, tag = w.tag } }, w.stats.ammo
  squad.PISTOL[w.tag] = w
  reconVariants[w.tag] = { base = w, rounds = w.stats.ammo, magTag = w.tag, opts = {} }
end

-- the game tag for a weapon with a given magazine
-- the armory for this profile: the M16, the weapons its career rank has
-- unlocked, and the captured equipment awarded by cards
RECON_WEAPONS.base = RECON_WEAPONS[1]
function squad.weaponsAt(rank)
  local list = {}
  for _, w in ipairs(RECON_WEAPONS.extra) do if num(w.unlock, 1) == rank then list[#list + 1] = w end end
  return list
end
-- Preserve captured variants previously awarded as standalone weapons.
function squad.migrateVariantUnlocks(p)
  local u=p and p.reconUnlocks
  if type(u)~='table' then return end
  if u.vcMat49s then
    u.vcMat49,u.suppressor,u.vcMat49s=true,true,nil
  end
  if u.vcMosinPU then
    u.vcMosin,u.scopes,u.vcMosinPU=true,true,nil
  end
end
function squad.syncWeapons(p)
  squad.migrateVariantUnlocks(p)
  local rank = p and type(p.reconCareer) == 'table' and num(p.reconCareer.rank, 1) or 1
  local want = { RECON_WEAPONS.base }
  for _, w in ipairs(RECON_WEAPONS.extra) do
    if num(w.unlock, 1) <= rank then want[#want + 1] = w end
  end
  if p and type(p.reconUnlocks)=='table' then
    for _,w in ipairs(RECON_WEAPONS.enemy) do
      if not w.variantOnly and p.reconUnlocks[w.tag] then want[#want+1]=w end
    end
  end
  local same = #want == #RECON_WEAPONS
  for i = 1, #want do if RECON_WEAPONS[i] ~= want[i] then same = false end end
  if same then return end
  for i = #RECON_WEAPONS, 1, -1 do RECON_WEAPONS[i] = nil end
  for i, w in ipairs(want) do RECON_WEAPONS[i] = w end
end

local function variantTag(w, rounds)
  for _, m in ipairs(w.mags or {}) do if m.rounds == rounds then return m.tag end end
  return w.tag
end

function attachOption(w, key, id)
  for _, slot in ipairs(w.attach or {}) do
    if slot.key == key then
      for _, o in ipairs(slot.options) do if o.id == id then return o end end
    end
  end
  return nil
end

function registerVariant(tag, v)
  local txt = v.base.text
  if v.rounds then txt = txt .. ' ' .. v.rounds .. '-round '..(v.magazine and v.magazine.feed or v.base.feed or 'magazine')..'.' end
  for _, o in ipairs(v.opts) do txt = txt .. ' ' .. o.name .. '.' end
  rawset(_G, 'weaponText_' .. tag, txt)
  local QW = _G.QM and _G.QM.Weapons
  if QW and QW.set then pcall(QW.set, tag, { like = v.base.like }) end
end

-- draws a magazine sprite and attachment layers into one new image
local function layered(base, layers, topRows, topStart)
  local w, h = base:getDimensions()
  local c = love.graphics.newCanvas(w, h)
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.origin()
  love.graphics.setBlendMode('alpha')
  love.graphics.setColor(1, 1, 1, 1)
  if topRows or topStart then
    -- Trim a barrel or stock without moving the grip on the canvas.
    local y = topStart or 0
    love.graphics.setScissor(0,y,w,(topRows or h)-y)
  end
  love.graphics.draw(base, 0, 0)
  for _, l in ipairs(layers) do
    local r = l.region
    if r then
      local quad = love.graphics.newQuad(r.x, r.y, r.w, r.h, l.image:getDimensions())
      love.graphics.draw(l.image, quad, r.dx, r.dy)
    else
      love.graphics.draw(l.image, 0, 0)
    end
  end
  love.graphics.pop()
  local img = love.graphics.newImage(c:newImageData())
  pcall(function() img:setFilter(base:getFilter()) end)
  return img
end

local function buildArt(tag, v)
  -- Complete side sprites are already loaded under the attachment tag.
  local first = v.opts[1]
  if first and first.completeArt then return end
  local topRows = first and first.topRows
  local prefixes = (v.base.completeSide or topRows or (first and first.completeSide)) and {'top_'} or {'side_', 'top_', 'reconArt_'}
  for _, prefix in ipairs(prefixes) do
    local base = rawget(_G, prefix .. v.magTag)
    if type(base) == 'userdata' then
      local layers = {}
      for _, o in ipairs(v.opts) do
        local l = o.layer and rawget(_G, prefix .. o.layer)
        if type(l) == 'userdata' then layers[#layers + 1] = { image = l, region = o.region } end
      end
      local ok, img = pcall(layered, base, layers, topRows, first and first.topStart)
      rawset(_G, prefix .. tag, ok and img or base)
      if not ok then log('could not draw ' .. prefix .. tag .. ': ' .. tostring(img)) end
    end
  end
end

-- the game tag for a soldier's weapon setup {rounds, muzzle, under, ...};
-- attachment builds get their stats and sprites made here, once
function squad.optionLock(w,key,o)
  local need=o.requires
  if key=='rounds' and o.rounds and o.rounds>(w.defaultMag or o.rounds) then need='extendedMags'
  elseif key=='under' and o.id~='none' then need='m203'
  elseif o.id=='supp' or o.id=='suppressor' then need='suppressor' end
  if not need then return end
  local p=(session and session.profile) or currentPlayer()
  if need=='scopes' or need=='suppressor' then squad.migrateVariantUnlocks(p) end
  if not (p and p.reconUnlocks and p.reconUnlocks[need]) then return need end
end

function squad.isSuppressed(tag)
  return tag=='vcMat49s' or (type(tag)=='string' and tag:find('_supp',1,true)~=nil)
end

function squad.checkSetup(w,cfg)
  if w.tag=='vcBaikal' and cfg.rounds==1 then cfg.rounds=w.defaultMag end
  -- Preserve the extended magazine selection on older profiles.
  if w.tag=='m14e2' and cfg.rounds==30 then cfg.rounds=40 end
  if squad.optionLock(w,'rounds',cfg) then cfg.rounds=w.defaultMag end
  for _,slot in ipairs(w.attach or {}) do
    local o=attachOption(w,slot.key,cfg[slot.key])
    if not o or squad.optionLock(w,slot.key,o) then cfg[slot.key]='none' end
  end
end

local function buildSetup(w, cfg)
  local magTag = variantTag(w, cfg.rounds)
  local tag, opts, rounds = magTag, {}, cfg.rounds
  for _, slot in ipairs(w.attach or {}) do
    local o = attachOption(w, slot.key, cfg[slot.key])
    if o and o.id ~= 'none' then
      if o.weaponTag then
        -- Keep the native weapon and top view. Mount its optic on the replacement stock once.
        if o.sideRegion then
          local key = 'side_' .. o.weaponTag
          local base, source = rawget(_G,'side_' .. w.tag), rawget(_G,key)
          if base and source and source ~= o.cachedSide then
            local ok, img = pcall(layered, base, {{image=source,region=o.sideRegion}})
            if ok then
              o.cachedSide = img
              rawset(_G,key,img)
            else
              log('Could not mount scope on '..key..': '..tostring(img))
            end
          end
        end
        return o.weaponTag
      end
      tag = tag .. '_' .. o.id
      opts[#opts + 1] = o
      rounds = o.capacity or rounds
    end
  end
  if w.vanilla and tag == w.tag then return tag end
  if not reconVariants[tag] then
    local source = reconVariants[magTag]
    local v = { base = w, rounds = rounds, magTag = magTag, opts = opts,
      magazine = source and source.magazine }
    reconVariants[tag] = v
    registerVariant(tag, v)
    buildArt(tag, v)
  end
  return tag
end

function reconBuild(w,cfg)
  squad.checkSetup(w,cfg)
  return buildSetup(w,cfg)
end

-- Agency issue ignores armory unlocks and uses a single mission-seeded roll.
function squad.agentWeapon(roll)
  local tag=roll<=65 and 'swedishK' or roll<=85 and 'madsen' or 'mac10'
  if (roll>40 and roll<=65) or (roll>85 and roll<=95) then
    local w=reconWeaponByTag[tag]
    return buildSetup(w,{rounds=w.defaultMag,muzzle='supp'})
  end
  return tag
end

-- Enemy gear is independent of the player's rank and attachment cards.
-- Roll each slot uniformly, including its standard option. Explicit
-- specialist tags (Mosin PU and MAT-49S) are already complete weapons.
function squad.enemyWeapon(tag)
  if tag=='vcRpd' then return tag end
  local w=reconWeaponByTag[tag]
  if not w or (not w.attach and #(w.mags or {})<2) then return tag end
  local cfg={rounds=w.defaultMag}
  if w.mags and #w.mags>1 then cfg.rounds=w.mags[love.math.random(1,#w.mags)].rounds end
  for _,slot in ipairs(w.attach or {}) do
    cfg[slot.key]=slot.options[love.math.random(1,#slot.options)].id
  end
  return buildSetup(w,cfg)
end

function installWeapons()
  for tag, v in pairs(reconVariants) do registerVariant(tag, v) end
  local native = rawget(_G, 'weaponCreator')
  if type(native) == 'function' then
    _G.weaponCreator = function(weapon, tag, ...)
      local v = reconVariants[tag]
      if v and type(weapon) == 'table' then
        local ret = native(weapon, v.base.like, ...)     -- the vanilla weapon's stats
        weapon.tag = tag
        if v.base.action then weapon.action = v.base.action end
        if v.base.autoRPM then weapon.action, weapon.rofTime = 'auto', 60 / v.base.autoRPM end
        if v.base.bulk then weapon.bulk = v.base.bulk end
        if v.base.recoilDelta then weapon.recoil = weapon.recoil + v.base.recoilDelta end
        if v.base.bulkDelta then weapon.bulk = weapon.bulk + v.base.bulkDelta end
        if v.base.range then weapon.range = v.base.range end
        local mag = v.magazine
        if mag and mag.bulkDelta then weapon.bulk = weapon.bulk + mag.bulkDelta end
        -- Vanilla tests randNbr(1000) < jam, with rolls starting at 1.
        if mag and mag.jamPercent then weapon.jam = 10 * mag.jamPercent + 1 end
        weapon.magSprite = (mag and mag.magSprite) or v.base.magSprite or weapon.magSprite
        if v.rounds then weapon.ammo, weapon.maxAmmo = v.rounds, v.rounds end
        local snd = v.base.sound
        for i = #v.opts, 1, -1 do                        -- muzzle first, then underbarrel
          local o = v.opts[i]
          if o.sound then snd = o.sound end
          if o.range and weapon.range then weapon.range = math.floor(weapon.range * o.range + 0.5) end
          if o.rangeDelta and weapon.range then weapon.range = weapon.range + o.rangeDelta end
          if o.recoil then weapon.recoil = weapon.recoil + o.recoil end
          if o.bulk and weapon.bulk then weapon.bulk = weapon.bulk + o.bulk end
        end
        if squad.isSuppressed(tag) then
          weapon.range = weapon.range - 25
          weapon.bulk = weapon.bulk + 1
        end
        if snd and rawget(_G, snd) ~= nil then weapon.sound = snd end
        if v.base.pistol then
          for k, val in pairs(v.base.stats) do weapon[k] = val end
          weapon.maxAmmo, weapon.bulk, weapon.action, weapon.rgCapable = weapon.ammo, 0, 'semi', 0
        end
        return ret
      end
      return native(weapon, tag, ...)
    end
  else
    log('weaponCreator not found: Recon weapons are not available.')
  end
end

-- a weapon's stats as the game builds them
function weaponStats(tag)
  if type(weaponCreator) ~= 'function' then return nil end
  local t = {}
  local ok = pcall(weaponCreator, t, tag)
  -- Count integer rolls in [1,1000] strictly below the native threshold.
  if ok and type(t.jam)=='number' then
    t.jamPercent=clamp(math.ceil(t.jam)-1,0,1000)/10
  end
  return ok and t or nil
end

-- the side sprite as image + quad of its pixels (nil if the art did not load);
-- tag: a magazine variant's or build's tag, default the weapon's own
function weaponArt(w, tag)
  tag = tag or w.tag
  local variant = reconWeaponByTag[tag]
  if variant and variant.variantOnly then w = variant end
  local img = rawget(_G, (w.artPrefix or 'reconArt_') .. tag)
  if type(img) ~= 'userdata' then return nil end
  w.quads = w.quads or {}
  local q = w.quads[tag]
  if not q or q.img ~= img then
    pcall(function() img:setFilter('nearest', 'nearest') end)
    local v = reconVariants[tag]
    local crop = (v and v.opts[1] and v.opts[1].crop) or w.crop
    local x0, x1 = crop[1], crop[1] + crop[3]
    for _, o in ipairs(v and v.opts or {}) do
      if o.cropX then x0 = math.min(x0, o.cropX) end
      if o.cropLeft then x0 = o.cropLeft end
      if o.cropRight then x1 = o.cropRight end
    end
    local iw, ih = img:getDimensions()
    q = { img = img, quad = love.graphics.newQuad(x0, crop[2], x1 - x0, crop[4], iw, ih), w = x1 - x0, h = crop[4] }
    w.quads[tag] = q
  end
  return img, q.quad, q.w, q.h
end


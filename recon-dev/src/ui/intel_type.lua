--@export (none)
-- Seven-column type slugs, one hex byte per scanline. The two extra
-- rows below the baseline carry the descenders and the impression gap.
local slugs = {
  A='1c08081414223e2263', B='7e2121213e2121217e', C='1d234140404041221c',
  D='7c222121212121227c', E='7f212428382824217f', F='7f2124283828202070',
  G='1d234140404741231d', H='772222223e22222277', I='3e080808080808083e',
  J='1f0404040404444438', K='772224283028242277', L='70202020202021217f',
  M='634155554949414163', N='734151494945454371', O='1c224141414141221c',
  P='7e2121213e20202070', Q='1c224141414149261c0201', R='7e2121213e24242271',
  S='1d2340403e0101625c', T='7f494908080808081c', U='77222222222222221c',
  V='634141222214140808', W='634141494955552222', X='634122140814224163',
  Y='63412214080808081c', Z='7f410204081020417f',
  a='0000003c023e42463b', b='6020202e312121316e', c='0000001d234040211e',
  d='0602023a464242463b', e='0000001c227f40211e', f='0e11103e101010103c',
  g='0000001b264242261a023c', h='6020202c3222222277', i='00080018080808083e',
  j='0004001c04040404042418', k='602020262428302473', l='18080808080808083e',
  m='000000764949494949', n='0000006c3222222277', o='0000001c224141221c',
  p='0000006e312121312e2070', q='0000003b464242463a0207', r='0000006e3120202070',
  s='0000001e20201c023c', t='0010103e101010120c', u='00000066222222261b',
  v='000000634122221408', w='000000634149555522', x='000000632214142263',
  y='0000006341222214081030', z='0000003e220408123e',
  ['0']='1c2222262a3222221c', ['1']='08182808080808083e', ['2']='1c222202040810223e',
  ['3']='1c2202040c0222221c', ['4']='040c142424447e040e', ['5']='3e20203c020222221c',
  ['6']='0c1020203c2222221c', ['7']='3e2202040408081010', ['8']='1c2222221c2222221c',
  ['9']='1c2222221e02020418', [' ']='00', ['.']='000000000000001818',
  [',']='0000000000000018180810', ['-']='00000000003e', ['+']='00000808083e080808',
  ['/']='010102040810204040', ["'"]='080810', ['?']='1c2222040808000808',
  [':']='000018180000001818', ['_']='0000000000000000007f', ['%']='314a34081016293100', ['!']='080808080808000808',
}
-- A second alphabet for grease-pencil captions. Narrow strokes, slant and
-- a slightly uneven baseline keep the handwriting distinct from the file.
local pen = {
  R='1e11121c140a0909', C='0718101010100906', S='0f1010080601011e',
  a='0000000d1315150b', c='000000070810110e', d='0101010f1111130d',
  e='0000000e131c110e', h='0808101619151111', i='0004000004080806',
  l='0605090a0c080805', m='0000001a15151515', n='0000001619191111',
  o='0000000e1111120c', p='00000016191916181010', u='000000091111130d',
  v='0000001111121408', y='0000000911110f01021c', [' ']='00',
}
local function fileFace(g, data, width, height)
  local chars = {}
  for ch in pairs(data) do chars[#chars+1] = ch end
  table.sort(chars)
  local pixels=love.image.newImageData(#chars*(width+1)+1,height)
  for i=0,#chars do pixels:setPixel(i*(width+1),0,1,0,1,1) end
  for i,ch in ipairs(chars) do
    local rows=data[ch]
    for y=1,#rows,2 do
      local bits=tonumber(rows:sub(y,y+1),16)
      for x=0,width-1 do
        if math.floor(bits/2^(width-1-x))%2==1 then
          pixels:setPixel((i-1)*(width+1)+1+x,(y-1)/2+1,1,1,1,1)
        end
      end
    end
  end
  local face=g.newImageFont(pixels,table.concat(chars),1)
  face:setFilter('nearest','nearest')
  return face
end

function squad.fileType(g)
  if not squad.fileFont then squad.fileFont=fileFace(g,slugs,7,13) end
  return squad.fileFont
end

function squad.photoScript(g,caption)
  if not squad.penFont then squad.penFont=fileFace(g,pen,5,12) end
  g.setFont(squad.penFont)
  local x=-#caption*6
  for i=1,#caption do
    local ch=caption:sub(i,i)
    g.print(ch,x,52+math.floor(math.sin(i*1.9)*1.2),math.sin(i*8)*.065,2,2,0,0,-.23,0)
    x=x+((ch=='i' or ch=='l') and 9 or 12)
  end
end

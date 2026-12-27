-- ДОГМА 13.0 • стандартные шахматы • Lua 5.4 / Luau
-- Встроенный анализ, книга SF19, локальное уточнение в режиме «Ультра».
-- Lua без внешнего движка: lua Dogma-13.0.lua --lua 600 "startpos moves e2e4"
-- Задать цель и время: lua Dogma-13.0.lua --depth 8 1200 "startpos"
-- Пояснения: lua Dogma-13.0.lua --explain 400 "FEN"
-- Автовыбор SF19 или Lua: lua Dogma-13.0.lua --auto 1000 "startpos"
-- POSIX + Stockfish в PATH: lua Dogma-13.0.lua --ultra 1500 "startpos"
-- POSIX: --deep "FEN" (цель 41 полуход, ограничение 10 с), --bridge "папка".
-- HTTP: python bridge.py --engine "/path/to/stockfish" (только 127.0.0.1).
-- В UI кнопка версии переключает авто / Lua / файлы (если поддерживаются).
-- Партии и позиции не отправляются в сеть. Справочник изображений Roblox
-- запрашивает только публичные названия по ID нераспознанных изображений.
local A,F=math.abs,math.floor
local N={21,19,12,8,-21,-19,-12,-8}
local D={11,9,-11,-9,10,-10,1,-1}
local V={100,325,340,510,950,0}
local S={}
for r=2,9 do for f=1,8 do S[#S+1]=10*r+f end end
local function start()
 local b={s=1,e=0,wk=25,bk=95}
 for _,i in ipairs(S) do b[i]=0 end
 for i,p in ipairs({4,2,3,5,6,3,2,4}) do
  b[20+i],b[30+i],b[80+i],b[90+i]=p,1,-1,-p
 end
 return b
end
local function sq(i) return string.char(96+i%10)..(F(i/10)-1) end
local function uci(m)
 return sq(m[1])..sq(m[2])..(m[3] and (" pnbrq"):sub(m[3]+1,m[3]+1) or "")
end
-- Precompute ray geometry once; a blocked ray stops at its first occupied square.
local rays,leaps,near={},{},{}
for _,i in ipairs(S) do
 local rr,nn,kk={},{},{}
 for _,d in ipairs(D) do
  local j=i+d
  local row={}
  while j>=21 and j<=98 and j%10>=1 and j%10<=8 do row[#row+1]=j;j=j+d end
  rr[#rr+1]=row
  if row[1] then kk[#kk+1]=row[1] end
 end
 for _,d in ipairs(N) do
  local j=i+d
  if j>=21 and j<=98 and j%10>=1 and j%10<=8 then nn[#nn+1]=j end
 end
 rays[i]=rr;leaps[i]=nn;near[i]=kk
end
local function hit(b,i,s)
 if b[i-10*s+1]==s or b[i-10*s-1]==s then return true end
 local knight=s*2
 if b[i+21]==knight or b[i-21]==knight or b[i+19]==knight or b[i-19]==knight
 or b[i+12]==knight or b[i-12]==knight or b[i+8]==knight or b[i-8]==knight then return true end
 local king,queen,slider=6*s,5*s,3*s
 local j,p
 j=i+11;p=b[j]
 if p==king then return true end
 while p==0 do j=j+11;p=b[j] end
 if p==queen or p==slider then return true end
 j=i+9;p=b[j]
 if p==king then return true end
 while p==0 do j=j+9;p=b[j] end
 if p==queen or p==slider then return true end
 j=i-11;p=b[j]
 if p==king then return true end
 while p==0 do j=j-11;p=b[j] end
 if p==queen or p==slider then return true end
 j=i-9;p=b[j]
 if p==king then return true end
 while p==0 do j=j-9;p=b[j] end
 if p==queen or p==slider then return true end
 slider=4*s
 j=i+10;p=b[j]
 if p==king then return true end
 while p==0 do j=j+10;p=b[j] end
 if p==queen or p==slider then return true end
 j=i-10;p=b[j]
 if p==king then return true end
 while p==0 do j=j-10;p=b[j] end
 if p==queen or p==slider then return true end
 j=i+1;p=b[j]
 if p==king then return true end
 while p==0 do j=j+1;p=b[j] end
 if p==queen or p==slider then return true end
 j=i-1;p=b[j]
 if p==king then return true end
 while p==0 do j=j-1;p=b[j] end
 if p==queen or p==slider then return true end
 return false
end
local function king(b)
 if b.s==1 and b.wk then return b.wk end
 if b.s==-1 and b.bk then return b.bk end
 for _,i in ipairs(S) do if b[i]==6*b.s then return i end end
end
local NN={}
local Coach={}
local function play(b,m)
 local c=table.clone and table.clone(b) or {}
 if not table.clone then for k,v in pairs(b) do c[k]=v end end
 c.units=nil;c.index=nil;c.nn=nil;c.acc1=nil;c.acc2=nil;c.hash=nil;c.base=nil;c.phase=nil;c.rooks=nil;c.queens=nil
 c.ply=(b.ply or 0)+1
 local i,j,s=m[1],m[2],b.s
 c.s,c.e,c[i],c[j]=-s,0,0,m[3] and m[3]*s or b[i]
 if i==25 or i==95 or i==21 or i==28 or i==91 or i==98 then c[-i]=true end
 if j==21 or j==28 or j==91 or j==98 then c[-j]=true end
 c.prevPiece=A(b[i]);c.prevTo=j;c.prevTake=b[j]~=0 or (b[i]==s and j==b.e)
 c.half=(c.prevTake or b[i]==s) and 0 or (b.half or 0)+1
 if b[i]==6 then c.wk=j elseif b[i]==-6 then c.bk=j end
 if b[i]==s then
  if j==b.e then c[j-10*s]=0 end
  if A(i-j)==20 then c.e=i+10*s end
 elseif b[i]==6*s and A(i-j)==2 then
  c[j>i and i+3 or i-4]=0
  c[(i+j)/2]=4*s
 end
 return c
end
-- Only modify the local board during the non-yielding king-safety test.
local center={}
for _,i in ipairs(S) do center[i]=7-A(i%10-4.5)-A(F(i/10)-5.5) end
local aligned,step,knightTo={},{},{}
for _,h in ipairs(S) do
 local line,dir,jump={},{},{}
 for _,q in ipairs(leaps[h]) do jump[q]=true end
 for k,row in ipairs(rays[h]) do
  for _,q in ipairs(row) do dir[q]=D[k] end
 end
 step[h],knightTo[h]=dir,jump
 for _,i in ipairs(S) do
  local f,r=A(i%10-h%10),A(F(i/10)-F(h/10))
  line[i]=f==r or f==0 or r==0
 end
 aligned[h]=line
end
-- On an unchecked board only a king move, en passant or removal of a pin
-- can leave the moving side in check. Test a possible pin once per piece.
local function pinned(b,h,i,s)
 local d=step[h][i]
 if not d then return false end
 local j=h+d
 while b[j]==0 do j=j+d end
 if j~=i then return false end
 j=j+d
 while b[j]==0 do j=j+d end
 return b[j]==-5*s or b[j]==-((A(d)==1 or A(d)==10) and 4 or 3)*s
end
local function fork(b,s,p,j)
 if p==1 then
  local a=j+10*s
  return (b[a-1] or 0)*s<=-2 and (b[a+1] or 0)*s<=-2
 end
 if p~=2 then return false end
 local count,check=0,false
 for _,k in ipairs(leaps[j]) do
  local victim=-b[k]*s
  if victim==6 then check=true
  elseif victim>=4 then count=count+1
  elseif victim>=2 then count=count+.5 end
 end
 return count>=2 or check and count>0
end
-- Restrict non-king replies to the capture or interposition squares
-- of a real checker. The ordinary legality test still runs, including EP.
local function evasion(b,h,s)
 local targets={}
 for _,j in ipairs(leaps[h]) do
  if b[j]==-2*s then targets[j]=true;return targets end
 end
 for j=h+10*s-1,h+10*s+1,2 do
  if b[j]==-s then targets[j]=true;return targets end
 end
 for k=1,8 do
  local d=D[k];local j=h+d
  while b[j]==0 do j=j+d end
  if b[j]==-5*s or b[j]==-s*(k<=4 and 3 or 4) then
   for q=h+d,j,d do targets[q]=true end
   return targets
  end
 end
end
-- Use a single tactical pass for captures, promotions and quiet checks.
-- Only a friendly slider behind the departing piece can give a discovered check.
local function revealed(b,h,i,s)
 local d=step[h][i]
 if not d then return false end
 local q=h+d
 while b[q]==0 do q=q+d end
 if q~=i then return false end
 q=q+d
 while b[q]==0 do q=q+d end
 return b[q]==5*s or b[q]==((A(d)==1 or A(d)==10) and 4 or 3)*s
end
local function moves(b,tactical,one,inCheck,knownMove,checksOnly,forks,pool,pushes,quietChecks,origin)
 local l,s,h={},b.s,king(b)
 if inCheck==nil then inCheck=hit(b,h,-s) end
 if knownMove then l.any=true end
 local safe,discovered,unknown
 local targets=inCheck and evasion(b,h,s)
 local enemy=(checksOnly or quietChecks) and (s==1 and b.bk or b.wk)
 local used,epSquare=0,b.e
 local pc,own,discoverDir
 local pawnOffset=10*s
 local function quietCheck(i,j)
  if discovered and step[enemy][j]~=discoverDir then return true end
  if pc==6 then
   if A(j-i)~=2 then return false end
   -- Castling may give check with the rook.
   local rook,mid=j>i and i+3 or i-4,(i+j)/2
   b[i],b[rook],b[mid],b[j]=0,0,s*4,s*6
   local ok=hit(b,enemy,s)
   b[i],b[rook],b[mid],b[j]=s*6,s*4,0,0
   return ok
  end
  return Coach.direct(b,i,j,pc,enemy)
 end
 local function add(i,j,p,double)
  if one and l.any then return end
  local x,y=own,b[j]
  local ep=pc==1 and j==epSquare
  local capture=y~=0 or ep
  if targets and i~=h and not ep and not targets[j] then return end
  local checking
  if tactical and not capture and not p and not double then
   if quietChecks and enemy then checking=quietCheck(i,j) end
   if l.any and not checking then return end
  end
  if checksOnly and enemy and not discovered and not p and not ep then
   if pc==1 then
    if A(j+10*s-enemy)~=1 then return end
   elseif pc==2 then
    if not knightTo[enemy][j] then return end
   elseif pc==6 then
    if A(i-j)~=2 then return end
   else
    local d=step[enemy][j]
    if not d then return end
    local straight=A(d)==1 or A(d)==10
    if pc==3 and straight or pc==4 and not straight then return end
   end
  end
  if unknown then
   safe=i~=h and (not aligned[h][i] or not pinned(b,h,i,s))
   unknown=false
  end
  local ok
  if safe and not ep then ok=true
  elseif x==s*6 and A(i-j)==2 then
   local rook,mid=j>i and i+3 or i-4,(i+j)/2
   b[i],b[rook],b[mid],b[j]=0,0,s*4,x
   ok=not hit(b,j,-s)
   b[i],b[rook],b[mid],b[j]=x,s*4,0,0
  else
   b[i],b[j]=0,x
   if ep then b[j-10*s]=0 end
   ok=not hit(b,i==h and j or h,-s)
   b[i],b[j]=x,y
   if ep then b[j-10*s]=-s end
  end
  if not ok then return end
  l.any=true
  if one or tactical and not capture and not p and not double and not checking then return end
  local weight=capture and 10000+10*(V[A(y)] or 100)-V[pc] or checking and 2500 or 0
  if double then weight=weight+7000 end
  if p then weight=weight+12000+V[p] end
  if pc==6 and A(j-i)==2 then weight=weight+75 end
  if pc<5 then weight=weight+(center[j]-center[i])*(pc==2 and 9 or 5) end
  if pc>1 and (b[j+pawnOffset-1]==-s or b[j+pawnOffset+1]==-s) then
   weight=weight-(capture and 5*V[pc] or 110)
  end
  if pc==3 and (i<30 or i>90) then weight=weight+16 end
  if pc==1 then
   if i%10==4 or i%10==5 then weight=weight+9 end
   if not p and ((s==1 and j>80) or (s==-1 and j<40)) then weight=weight+1900 end
  end
  used=used+1
  local index=used
  local u=pool and pool[index]
  if u then u[1],u[2],u[3],u.w,u.y=i,j,p,weight,nil
  else u={i,j,p,w=weight};if pool then pool[index]=u end end
  l[index]=u
 end
 local squares=origin and {origin} or b.units and b.units[s] or S
 for ix=1,#squares do
  local i=squares[ix]
  if one and l.any then break end
  local p=b[i]*s
  if p>0 then
   pc,own=p,b[i]
   unknown=not inCheck;safe=false
   if enemy then
    discoverDir=step[enemy][i]
    discovered=discoverDir and revealed(b,enemy,i,s)
   end
  end
  if p==1 then
   local a=i+10*s
   local promote=a<30 or a>90
   local urgent=tactical and (forks or pushes) and (s==1 and a>=81 or s==-1 and a<=38)
   if b[a]==0 and (not tactical or not l.any or promote or urgent or forks or quietChecks) then
    if promote then for t=5,2,-1 do add(i,a,t) end else add(i,a,nil,urgent or forks and fork(b,s,1,a)) end
    if F(i/10)==(s==1 and 3 or 8) and b[a+10*s]==0 then add(i,a+10*s,nil,forks and fork(b,s,1,a+10*s)) end
   end
   for j=a-1,a+1,2 do if b[j] and (b[j]*s<0 or j==b.e) then
    if promote then for t=5,2,-1 do add(i,j,t) end else add(i,j) end
   end end
  elseif p>1 then
   if p==2 or p==6 then
    local jumps=p==2 and leaps[i] or near[i]
    for k=1,#jumps do
     local j=jumps[k]
     if b[j]*s<0 then add(i,j)
     elseif b[j]==0 then
      local double=forks and p==2 and fork(b,s,2,j)
      if not tactical or not l.any or double or quietChecks and (discovered or p==2 and knightTo[enemy][j]) then add(i,j,nil,double) end
     end
     if one and l.any then return l end
    end
   else
    local rr=rays[i]
    for k=p==4 and 5 or 1,p==3 and 4 or 8 do
     local row=rr[k]
     for n=1,#row do
      local j=row[n]
      if b[j]~=0 then
       if b[j]*s<0 then add(i,j) end
       break
      end
      if not tactical or not l.any or quietChecks and (discovered or step[enemy][j]) then add(i,j) end
      if one and l.any then return l end
     end
    end
   end
   if p==6 and (not tactical or not l.any or quietChecks) and i==(s==1 and 25 or 95) and not b[-i] and not hit(b,i,-s) then
    for t=-1,1,2 do
     local r=t==1 and i+3 or i-4
     if b[r]==4*s and not b[-r] and b[i+t]==0 and b[i+2*t]==0
      and (t==1 or b[i-3]==0) and not hit(b,i+t,-s) then add(i,i+2*t) end
    end
   end
  end
 end
 return l
end
-- Mirrored tables. King safety is blended into endgame activity as exchanges occur.
local pst,files,advance={},{},{}
for p=-6,6 do
 if p~=0 then
  local t,s={},p>0 and 1 or -1
  pst[p]=t
  for _,i in ipairs(S) do
   local r,f=s==1 and F(i/10)-1 or 10-F(i/10),i%10
   local z=center[i]
   local v=V[A(p)]
   if A(p)==1 then
    files[s*i]=s*f;advance[s*i]=r
    v=v+z*3+r*2+((f==4 or f==5) and r>=4 and 16 or 0)
     -((f==4 or f==5) and r==2 and 14 or 0)
   elseif A(p)==2 then v=v+z*10-((f==1 or f==8) and 10 or 0) -- rim
   elseif A(p)==3 then v=v+z*5-(r==1 and 9 or 0)
   elseif A(p)==4 then v=v+(r==7 and 22 or 0)
   elseif A(p)==5 then v=v+z end
   t[i]=s*v
  end
 end
end
-- Exact 48-square pawn masks. Each integer fits in a Luau double.
local bits={}
for i=31,88 do if i%10>0 and i%10<9 then bits[i]=2^((F(i/10)-3)*8+i%10-1) end end
local function material(b,x,i,d)
 if x==0 or A(x)==6 then return end
 b.base=b.base+d*pst[x][i]
 if x==1 then b.white=b.white+d*bits[i]
 elseif x==-1 then b.black=b.black+d*bits[i]
 else
  b.phase=b.phase+d*V[A(x)]
  if A(x)==5 then b.queens[i]=d==1 and x/5 or nil end
  if x==3 then b.wb=b.wb+d elseif x==-3 then b.bb=b.bb+d
  elseif A(x)==4 then
   if d==1 then b.rooks[i]=x/4 else b.rooks[i]=nil end
  end
 end
end
local hashMod=4503599627370496
local pieceHash,stateHash={},{}
do
 local seed=19349663
 local function random26() seed=(seed*48271)%2147483647;return seed%67108864 end
 local function random52() return random26()*67108864+random26() end
 for p=-6,6 do
  pieceHash[p]={}
  for _,i in ipairs(S) do pieceHash[p][i]=p==0 and 0 or random52() end
 end
 for i=1,3200 do stateHash[i]=random52() end
end
local function boardHash(b)
 local h=0
 for _,i in ipairs(S) do h=(h+pieceHash[b[i]][i])%hashMod end
 return h
end
-- Quantized, colour-antisymmetric residual network. Each square contributes
-- to six hidden sums, paired clipped ReLU at both perspectives. Three signed
-- lanes per exact integer, scaled by 1024. The maximum absolute weight
-- times the maximum number of pieces is below the 32768 lane offset.
local net1,net2={},{}
do
 local data={
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  -260,33,-143,-37,-127,-79,
  -240,-49,-73,-212,-24,-20,
  -170,-74,9,-27,79,-479,
  -182,-80,-347,52,-151,-216,
  -86,103,-212,-13,-167,-12,
  -170,-122,104,50,-119,-72,
  -125,22,107,3,-627,-133,
  -163,-60,-224,-195,57,-185,
  -222,-100,-148,-30,-77,-70,
  -282,-45,-126,-135,-134,-7,
  -84,92,-61,-155,-431,-126,
  -326,-127,-36,-79,-111,-209,
  -183,-99,59,-216,-192,-235,
  -237,-56,-10,36,20,-61,
  -153,-147,53,-164,-116,115,
  -261,119,-169,-107,-142,-26,
  -240,-79,34,-224,94,-188,
  -242,52,-70,-9,-97,-194,
  -72,-288,-107,-109,83,-97,
  -245,-171,-140,-77,-317,-149,
  -224,-177,-85,-110,-153,-271,
  -57,-316,-135,214,55,-149,
  -39,-70,-29,-113,-116,-161,
  -138,-98,-91,-71,115,-80,
  -139,-235,7,-16,103,-61,
  8,-216,-33,-20,48,-202,
  -120,-326,21,122,-62,21,
  -106,-560,61,29,-42,-341,
  -181,-264,238,-52,-71,-149,
  79,-305,48,-140,136,-85,
  212,-336,235,-210,-181,-2,
  -18,-366,-53,27,68,8,
  -52,-148,9,-207,66,172,
  -231,-260,-247,-295,74,-157,
  -101,-301,-76,-238,-90,39,
  -394,-318,-152,-55,-225,-113,
  -48,-580,10,-331,-63,-151,
  -61,-187,-188,-83,-88,9,
  -97,-264,-102,43,-263,-186,
  -24,-395,131,-78,-56,125,
  3,-150,-198,-122,-287,-133,
  -244,-77,-48,-216,42,-218,
  -182,-334,-43,-233,-103,83,
  -264,-374,-70,-195,-463,-135,
  -372,-212,-188,-306,-138,-181,
  -163,-256,-34,-52,-128,-1,
  -603,-521,-152,-173,-358,-273,
  -111,-82,-40,-74,-22,17,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  0,0,0,0,0,0,
  -5,-187,6,17,-163,-53,
  110,-165,-293,-372,-248,99,
  -44,-213,-127,51,-136,187,
  -119,75,109,-124,-46,151,
  -46,-178,-9,-16,-182,52,
  47,-3,-46,-63,-56,56,
  113,-184,-149,-329,-270,212,
  102,-14,58,30,-54,8,
  -36,-212,-88,82,-19,216,
  -133,-31,15,-78,172,34,
  37,-80,-79,-189,-20,168,
  30,-46,-98,-195,-205,-108,
  40,-228,-54,-368,68,-51,
  -26,14,100,-200,73,130,
  5,-109,-47,-133,-92,72,
  301,-173,-5,175,-214,44,
  150,34,43,-261,-287,-152,
  202,-203,-12,-410,79,182,
  99,49,126,-287,-110,-28,
  2,-138,-192,40,28,78,
  62,-98,-185,138,19,70,
  157,-150,-142,-123,-258,210,
  257,-214,23,-127,-230,78,
  218,-70,-119,-56,-275,141,
  113,-35,19,-58,-24,-38,
  -137,-43,-34,-228,35,-53,
  9,-78,-58,-249,159,-108,
  -55,-174,15,-141,155,-38,
  88,40,-33,-258,75,15,
  180,-18,81,46,-253,-83,
  -59,88,-40,-33,60,-32,
  -7,-150,52,-12,39,-44,
  -38,-171,2,82,69,-107,
  128,-70,-86,-99,47,-4,
  -35,66,85,-135,-186,-20,
  223,-64,-20,-98,2,-25,
  5,-199,281,44,-295,109,
  230,-120,246,139,-183,-22,
  23,-189,122,130,22,-64,
  263,-20,201,-101,-204,-79,
  88,-127,-34,-10,-96,65,
  196,78,149,2,70,13,
  -405,47,10,156,162,-42,
  183,-187,243,3,50,234,
  -293,-7,-36,-79,110,39,
  65,49,70,-76,105,-54,
  159,-3,37,88,-47,42,
  -49,-61,-96,40,106,-21,
  -89,-114,-38,-96,-74,36,
  -256,-158,-144,-186,-240,-100,
  347,-34,0,-203,-5,53,
  -289,48,-131,-86,94,-34,
  -162,-151,-241,-101,-1,-88,
  -183,33,-39,80,12,-48,
  -27,-217,-64,91,42,-81,
  60,111,73,29,59,-4,
  -407,165,-203,-100,-86,-199,
  -157,-266,-126,-135,20,-63,
  -114,9,-18,-44,-70,-57,
  -287,-138,-176,-103,-75,-88,
  -123,-57,-45,-104,11,-1,
  -204,-249,-80,-103,-236,-44,
  -21,-154,42,-46,-167,-33,
  -295,-58,-297,-142,-262,-149,
  17,214,-93,-14,31,-128,
  -109,-308,58,-33,43,17,
  317,-186,54,-420,-102,187,
  203,-138,-199,38,191,73,
  -144,-231,-34,39,-113,116,
  227,76,226,-198,-76,-228,
  115,0,7,18,23,18,
  525,154,163,265,-73,275,
  288,-211,321,-39,-135,41,
  432,6,147,-217,80,24,
  195,-72,45,206,-218,185,
  146,-99,128,-188,-172,226,
  193,121,35,-256,-72,114,
  303,-302,94,-294,-145,163,
  399,-156,151,-39,-355,184,
  199,31,215,-37,286,262,
  228,-156,-38,-35,145,52,
  298,-149,220,-100,-405,82,
  30,5,130,98,93,218,
  205,20,92,-74,-51,69,
  214,9,240,-93,-123,-19,
  203,188,-13,59,-58,-39,
  214,-73,177,-37,74,101,
  225,-326,154,32,156,293,
  218,-235,59,-22,-99,132,
  134,-7,-83,109,27,89,
  60,29,284,-292,-128,155,
  137,-39,-2,-53,-74,-6,
  81,-118,23,-62,3,109,
  200,-197,7,24,85,33,
  -68,74,-42,-33,-30,16,
  107,-157,260,-22,147,192,
  -14,-192,81,15,-125,201,
  73,75,233,-199,6,47,
  270,-281,-52,-84,6,134,
  23,10,156,148,-144,316,
  1,-20,145,178,209,65,
  57,20,116,4,-148,-99,
  378,-100,-41,-297,49,22,
  122,-265,-20,208,-110,-142,
  -156,177,15,-69,45,-107,
  318,-210,184,36,75,-80,
  -311,77,-30,110,94,-46,
  34,-57,60,53,-39,-50,
  53,-96,46,-34,55,47,
  -359,-12,-142,200,53,-178,
  65,30,170,91,120,94,
  245,-314,276,97,-66,90,
  -79,-27,-51,-33,-2,82,
  -20,-131,177,-101,1,104,
  137,11,155,-105,287,-56,
  37,64,-158,163,-91,-152,
  -358,-193,-96,-152,18,64,
  80,103,125,-81,-86,-33,
  57,-180,59,31,-22,46,
  -131,-49,26,0,-101,93,
  35,97,-62,92,67,110,
  -286,-172,-53,-139,-4,12,
  -240,-206,-10,115,55,-29,
  -253,-197,-64,-174,-42,-105,
  -257,-142,3,-35,-17,17,
  -233,-35,-94,29,-180,-135,
  -212,48,-70,-163,-109,-44,
  -262,-80,-165,-80,-208,-76,
  -210,126,-217,-284,124,-43,
  -287,119,-124,35,164,-176,
  -235,197,-64,-116,8,-147,
  -63,-29,-56,-32,15,-43,
  -177,-48,-34,114,-73,154,
  -166,-17,-40,-51,-57,-143,
  -344,47,-263,18,338,-198,
  -42,-169,-112,-15,-195,92,
  -277,97,-219,-201,-101,-117,
  -159,-27,-110,-34,1,-239,
  -223,38,-149,-15,278,-221,
  -334,-39,16,194,127,-187,
  -157,161,-93,78,79,168,
  -127,72,-175,-187,156,-36,
  37,-19,5,50,-180,82,
  -285,-156,55,-114,-68,-116,
  -70,-44,-95,-48,-144,-100,
  135,-19,15,-211,-252,59,
  -141,-7,-160,49,106,-147,
  -284,156,-156,133,61,-124,
  -164,-113,-85,-14,-40,225,
  -308,-152,-72,-18,-175,-100,
  12,118,152,66,29,88,
  -91,-208,-18,51,-219,139,
  66,-46,-73,93,130,-8,
  -113,103,-18,-53,-157,-115,
  -52,-18,10,146,161,-39,
  -239,77,23,55,67,139,
  -345,-50,55,8,16,-14,
  -110,-37,53,-74,-173,87,
  -126,-184,84,-154,-86,163,
  -133,-24,152,-32,14,103,
  -54,67,-34,82,26,-21,
  -248,100,-16,33,39,-120,
  -70,24,92,-125,-120,50,
  -287,49,-74,-24,38,48,
  -158,90,-48,43,-27,-102,
  -49,35,-86,-52,129,109,
  -73,37,-133,-296,-93,-73,
  37,-94,-22,94,-146,166,
  -33,60,-32,-13,-335,79,
  193,42,-3,150,-101,-13,
  -111,-8,-21,-9,-84,-113,
  180,-163,207,154,-26,10,
  -124,39,111,-128,-1,46,
  -9,-36,-17,-4,-45,-93,
  272,290,102,-31,170,150,
  44,29,-111,29,-76,-20,
  -177,-101,19,71,65,-114,
  -55,-117,-113,128,225,-337,
  -78,-86,82,76,-135,-41,
  -163,67,118,62,-102,-128,
  -61,-109,-44,-78,-153,-115,
  -154,-120,103,-52,-72,29,
  -213,-2,53,180,-53,-113,
  -21,-70,48,187,-60,-21,
  -47,214,-136,157,-3,-106,
  -23,25,191,96,69,-4,
  16,49,41,257,39,-120,
  18,250,-155,-152,-166,-85,
  173,-92,132,261,1,68,
  77,91,23,138,19,-20,
  121,184,-12,73,46,-30,
  24,174,-71,199,-89,-82,
  -274,-180,-87,-218,-149,58,
  -295,-281,-158,169,-63,-8,
  -230,-302,65,-24,-183,-150,
  -39,-122,-163,49,-122,-91,
  -130,-73,-135,51,11,32,
  -119,125,-31,-271,70,-21,
  -152,-156,-139,-73,-122,-11,
  -53,-130,22,-78,-25,48,
  -95,87,-65,60,-109,-45,
  -123,-63,36,-80,-55,-102,
  75,48,-75,74,16,-169,
  -75,-109,-34,6,-78,98,
  -137,226,76,53,-174,-105,
  14,80,44,-160,66,-17,
  -134,-54,-83,4,150,-70,
  158,-88,-36,27,41,-54,
  -343,-28,-75,-138,364,18,
  -43,-58,-156,115,-63,-44,
  1,-126,-139,-97,-293,-198,
  -187,215,-230,106,150,-112,
  -161,-220,-17,-37,-57,72,
  -177,123,-155,132,-86,-89,
  -15,-225,59,219,45,144,
  -44,-56,-22,-2,65,-118,
  -179,80,-95,78,-74,-88,
  -322,37,-45,-67,104,87,
  -97,-98,-174,118,-270,-64,
  -262,222,-180,-175,130,5,
  -263,-47,-64,-187,-53,14,
  -283,61,30,20,-50,-98,
  39,-109,-81,88,-101,59,
  -237,102,-91,167,139,7,
  -136,41,-87,35,38,-59,
  -196,-199,-235,111,135,92,
  -213,-34,36,-134,97,-76,
  -62,-16,-98,-60,146,-91,
  30,183,-39,52,-33,-95,
  48,-184,194,-55,180,92,
  -141,-19,-203,-111,-44,22,
  -215,200,-99,44,16,-170,
  -131,-184,-48,-137,-42,-62,
  14,204,146,-91,-63,-20,
  122,3,-75,-136,-290,-41,
  -16,56,72,9,-170,6,
  -10,-156,16,-34,-96,-51,
  101,171,69,206,62,-44,
  42,245,17,86,73,-10,
  -131,-62,-264,26,8,-56,
  45,326,7,-61,-26,-79,
  10,147,-45,-260,111,83,
  117,195,-130,148,-174,-19,
  121,-28,4,-25,-74,-1,
  -107,-133,-45,-219,-71,-129,
  41,-106,99,-45,59,-53,
  41,22,-27,181,-119,26,
  30,49,-115,63,-18,-69,
  -401,-166,-168,-102,-53,-18,
  -272,43,-167,46,-59,-74,
  180,84,-20,1,19,-44,
  1,-66,24,-76,45,18,
  -139,-145,16,-57,-122,32,
  -113,-82,-4,-51,-85,-14,
  -218,-115,-11,-18,-131,-7,
  -132,-61,-172,-50,79,-105,
  34,172,18,323,24,173,
  227,-315,243,133,-7,399,
  210,-106,298,152,-43,140,
  -296,35,50,-20,52,-13,
  259,-148,169,-300,-247,18,
  -50,154,-95,-243,-20,-10,
  192,119,265,44,-384,212,
  290,-378,-223,317,298,49,
  -168,-112,89,-7,71,-39,
  68,93,-88,-82,-19,-40,
  -53,32,132,95,8,3,
  -179,-32,-316,82,290,-179,
  -46,-20,-149,34,26,-287,
  -214,266,-177,83,-177,-38,
  24,-87,-195,117,360,96,
  -95,114,-82,30,152,178,
  130,132,17,22,-92,-55,
  -31,71,113,-189,96,-23,
  -95,61,-106,-119,-235,-86,
  -269,-116,-102,227,13,-11,
  145,-101,-91,-358,-22,55,
  -62,-55,18,-66,168,-118,
  -275,-40,6,12,184,-20,
  122,50,158,-189,-84,64,
  118,94,12,69,124,4,
  104,-51,-35,66,-117,-24,
  11,28,35,38,269,-41,
  5,112,9,-91,-105,26,
  -22,23,-66,87,-15,-30,
  41,-44,-62,-186,-46,-119,
  -9,-5,-4,-9,-75,-122,
  -118,-120,-64,-101,-22,-109,
  43,29,-74,35,38,10,
  12,-136,41,-58,-96,-7,
  88,36,120,195,-15,23,
  -29,32,43,-129,56,44,
  -66,-51,-72,-108,-92,26,
  26,91,5,52,70,-35,
  8,67,-31,-17,-37,-27,
  -123,-29,6,22,-28,2,
  -18,-141,8,-151,-9,-33,
  -108,-52,2,-47,-65,0,
  1,29,20,30,-22,1,
  76,84,22,48,21,0,
  -23,50,-17,-14,-217,10,
  15,-72,42,-1,40,-3,
  47,192,0,113,105,5,
  11,3,0,11,-8,-48,
  -33,-32,0,-38,0,0,
  7,101,2,13,13,0,
  5,-11,0,-46,-88,-27,
  -27,17,33,-2,1,35,
  0,61,0,32,0,0,
  -8,12,47,0,49,0,
  50,39,0,-16,1,2,
  56,70,0,39,61,0,
  -1,1,0,-1,0,0,
  -142,-238,0,-9,-43,0,
  -37,-78,0,-49,0,-41,
  0,12,0,13,0,0,
  0,89,0,-10,0,0,
  0,-21,0,-5,0,0,
  -1,-82,0,0,-1,0,
  0,0,0,0,0,0,
 }
 for p=-6,6 do
  net1[p]={};net2[p]={}
  for _,i in ipairs(S) do
   local r=F(i/10)-2
   local j=((A(p)-1)*64+(p>0 and r or 7-r)*8+i%10-1)*6
   local s=p>0 and 1 or -1
   net1[p][i]=p==0 and 0 or s*(data[j+1]+65536*data[j+2]+4294967296*data[j+3])
   net2[p][i]=p==0 and 0 or s*(data[j+4]+65536*data[j+5]+4294967296*data[j+6])
  end
 end
end
local function unit(x,b)
 local a,c=x+b,b-x
 return (a<0 and 0 or a>1 and 1 or a)-(c<0 and 0 or c>1 and 1 or c)
end
-- Output weights fitted on Stockfish 19 self-play. Hidden features unchanged.
local function residual(b)
 local q=math.min(1,b.phase/6300)
 local x,y=b.acc1+140739635871744,b.acc2+140739635871744
 local z=0
 -- Low-material endings were outside the calibration sample.
 if b.phase<1750 then
 z=z+80.115913*unit((x%65536-32768)/1024,-0.2750481+q*(0.7368256))
 z=z+127.160736*unit((F(x/65536)%65536-32768)/1024,0.3194700+q*(-1.0739839))
 z=z+83.643295*unit((F(x/4294967296)-32768)/1024,-0.6748459+q*(0.5407244))
 z=z+111.269234*unit((y%65536-32768)/1024,-0.2690572+q*(-0.4289946))
 z=z+132.851166*unit((F(y/65536)%65536-32768)/1024,-0.3267511+q*(-0.7002041))
 z=z+87.276291*unit((F(y/4294967296)-32768)/1024,-0.6859649+q*(0.3718528))
  return math.max(-160,math.min(160,z))
 end
 z=z+46.115913*unit((x%65536-32768)/1024,-0.2750481+q*(0.7368256))
 z=z+54.160736*unit((F(x/65536)%65536-32768)/1024,0.3194700+q*(-1.0739839))
 z=z+61.643295*unit((F(x/4294967296)-32768)/1024,-0.6748459+q*(0.5407244))
 z=z+129.269234*unit((y%65536-32768)/1024,-0.2690572+q*(-0.4289946))
 z=z+54.851166*unit((F(y/65536)%65536-32768)/1024,-0.3267511+q*(-0.7002041))
 z=z+20.276291*unit((F(y/4294967296)-32768)/1024,-0.6859649+q*(0.3718528))
 return math.max(-160,math.min(160,z))
end

-- Optional offline NNUE residual. Bytes encode signed weights with offset 128.
-- Shared input matrix, 16 king zones x 12 piece types x 64 squares, 96 units.
-- No weight file is loaded by the UI. A trial requires a fresh module/context.
do
 local H,rows=96,12288
 local function square64(i,s)
  local r=F(i/10)-2
  return (s==1 and r or 7-r)*8+i%10-1
 end
 local function zone(i,s)
  local q=square64(i,s)
  return F(q/16)*4+F((q%8)/2)
 end
 local vectors={}
 local function add(a,p,i,d)
  if p==0 then return end
  local index=(a.zone*12+A(p)-1+(p*a.s<0 and 6 or 0))*64+square64(i,a.s)
  local slot=index%2048
  local v=vectors[slot]
  if not v or v.id~=index then
   v=v or {};v.id=index;vectors[slot]=v
   local offset=4+index*H
   for j=1,H do v[j]=a.model:byte(offset+j)-128 end
  end
  for j=1,H do a[j]=a[j]+d*v[j] end
 end
 local function reset(b,a,z)
  a.zone=z
  for j=1,H do a[j]=a.model:byte(4+rows*H+j)-128 end
  for _,i in ipairs(S) do add(a,b[i],i,1) end
 end
 function NN.refresh(b)
  b.nn={}
  for s=-1,1,2 do
   local a={s=s,model=NN.model}
   b.nn[s]=a;reset(b,a,zone(s==1 and b.wk or b.bk,s))
  end
 end
 function NN.update(b,m,d)
  local from,to,x=m[1],m[2],m.x
  local color=x>0 and 1 or -1
  for s=-1,1,2 do
   local a=b.nn[s];local z=zone(s==1 and b.wk or b.bk,s)
   if a.zone~=z then reset(b,a,z)
   else
    add(a,x,from,-d);add(a,m.y,to,-d);add(a,m[3] and color*m[3] or x,to,d)
    if A(x)==1 and to==m.ep then add(a,-color,to-10*color,-d)
    elseif A(x)==6 and A(to-from)==2 then
     add(a,4*color,to>from and from+3 or from-4,-d)
     add(a,4*color,(from+to)/2,d)
    end
   end
  end
 end
 function NN.score(b)
  local head=b.phase>=5000 and 0 or b.phase>=1900 and 1 or 2
  local w,z=b.nn[b.s],b.nn[-b.s]
  local off=4+(rows+1+2*head)*H
  local y=0
  for j=1,H do
   y=y+math.min(127,math.max(0,w[j]))*(w.model:byte(off+j)-128)+math.min(127,math.max(0,z[j]))*(w.model:byte(off+H+j)-128)
  end
  return b.s*math.max(-120,math.min(120,y/64))
 end
 function NN.trial(raw)
  assert(not game and not NN.model,"fresh offline module required")
  assert(type(raw)=="string" and #raw==4+(rows+7)*H and raw:sub(1,4)=="D12C","bad NNUE format")
  NN.model=raw
 end
end
local function prepare(src)
 local b={units={[1]={},[-1]={}},index={},acc1=0,acc2=0,base=0,white=0,black=0,wb=0,bb=0,phase=0,rooks={},queens={}}
 for k,v in pairs(src) do
  if type(k)=="number" or k=="s" or k=="e" or k=="ply" or k=="half" or k=="limited" or k=="assumed" or k=="prevTo" or k=="prevTake" or k=="prevPiece" then b[k]=v end
 end
 for _,i in ipairs(S) do
  local p=b[i]
  if p~=0 then
   b.acc1=b.acc1+net1[p][i];b.acc2=b.acc2+net2[p][i]
   local u=b.units[p>0 and 1 or -1];u[#u+1]=i;b.index[i]=#u
  end
  if p==6 then b.wk=i elseif p==-6 then b.bk=i elseif p~=0 then material(b,p,i,1) end
 end
 b.hash=boardHash(b)
 if NN.model then NN.refresh(b) end
 return b
end
local function pawnData(b,ctx)
 local hash=(b.white%2039+37*(b.black%2029))%2048
 local data=ctx and ctx.pawns[hash]
 if data and data.w==b.white and data.b==b.black then
  ctx.pawnHits=ctx.pawnHits+1
  return data
 end
 local count,front,list={},{},{}
 for i=31,88 do
  local x=b[i]
  if x==1 or x==-1 then
   local f=files[x*i]
   count[f]=(count[f] or 0)+1
   if x==1 then front[f]=front[f] or i else front[f]=i end
   list[#list+1]=i
  end
 end
 local structure,pass,passed=0,0,{}
 local weak={}
 for _,i in ipairs(list) do
  local x=b[i]
  local f,r=files[x*i],advance[x*i]
  local l,right=f-x,f+x
  local v=-(count[f]-1)*16
  local supported=b[i-10*x-1]==x or b[i-10*x+1]==x
  if not count[l] and not count[right] then v=v-14
  elseif supported then v=v+10
  elseif b[i-1]==x or b[i+1]==x then v=v+4 end
  if not supported then
   local stop=i+10*x
   local behind=(b[stop+10*x-1]==-x or b[stop+10*x+1]==-x)
   if behind then v=v-9 end
   if behind or not count[l] and not count[right] then
    local wing=i%10<=4 and x or 2*x
    if not weak[wing] and weak[i%10<=4 and 2*x or x] then v=v-12 end
    weak[wing]=true
   end
  end
  local a,c,d=front[-l],front[-f],front[-right]
  if not (a and (a-i)*x>=9 or c and (c-i)*x>=9 or d and (d-i)*x>=9) then
   passed[#passed+1]=i
   local extra=(r-1)^2
   pass=pass+extra*x
   if supported then v=v+r*2 end
   if r>=6 then v=v+(r-5)*12 end
  end
  structure=structure+x*v
 end
 data={w=b.white,b=b.black,count=count,structure=structure,pass=pass,passed=passed}
 if ctx then ctx.pawns[hash]=data end
 return data
end
local function royal(b,i,s,eg)
 local f=i%10
 if eg==1 then return center[i]*10 end
 local v=-center[i]*8
 if eg<.8 then
  for _,q in ipairs(near[i]) do
   if b[q]==-s or b[q]==-2*s then v=v-18 end
  end
 end
 local rank=s==1 and F(i/10)-1 or 10-F(i/10)
 if rank>=3 then
  local cover=0
  for _,j in ipairs(near[i]) do if b[j]==s then cover=cover+1 end end
  v=v-14*(rank-2)-math.max(0,3-cover)*14
 end
 if (s==1 and i<30 or s==-1 and i>90) and (f<=3 or f>=7) then
  v=v+24
  for j=i+10*s-1,i+10*s+1 do
   if b[j]==s then v=v+9
   elseif b[j] and b[j+10*s]~=s then v=v-24
   elseif b[j] then v=v-3 end
   if b[j+10*s]==-s then v=v-14 end
   if b[j]==-s then v=v-22 end
   if b[j+10*s]==-s*2 then v=v-20 end
   if b[j]==-s*4 or b[j]==-s*5 then v=v-38 end
  end
 end
 return v+(center[i]*10-v)*eg
end
local distance={}
for _,i in ipairs(S) do
 local d={}
 for _,j in ipairs(S) do d[j]=math.max(A(i%10-j%10),A(F(i/10)-F(j/10))) end
 distance[i]=d
end
local function race(b,pawns)
 local delta=0
 for _,i in ipairs(pawns.passed) do
  local s=b[i]
  local us,them=b.wk,b.bk
  if s<0 then us,them=them,us end
  local endSq=(s==1 and 90 or 20)+i%10
  local left=distance[i][endSq]
  local push=i+s*10
  local adv=7-left
  local bonus=(distance[them][push]-distance[us][push])*adv*2
  if b[push]~=0 then bonus=bonus-adv*6
  else
   local free=true
   for j=push,endSq,10*s do if b[j]~=0 then free=false;break end end
   if free then
    local tempos=math.min(5,left)+(s==b.s and 0 or 1)
    if b.phase==0 and distance[them][endSq]>tempos then bonus=bonus+280+adv*21
    elseif left<=3 then bonus=bonus+adv*6 end
   end
  end
  for j=i-10*s,(s==1 and 21 or 98),-10*s do
   if b[j]~=0 then
    if A(b[j])==4 then bonus=bonus+(b[j]==4*s and 22 or -25) end
    break
   end
  end
  delta=delta+s*bonus
 end
 return delta
end
local function cover(b,k,s)
 local v=0
 for j=k+10*s-1,k+10*s+1 do
  if b[j] then
   if j==k+10*s and b[j]~=s then v=v-26 end
   if b[j]==s then v=v+11
   elseif b[j+10*s]~=s then v=v-20 end
  end
 end
 return v
end
-- King and pawn versus king. Retrograde distances (plies to safe conversion),
-- normalized to a white pawn on files a-d. The two strings are plain data.
local kpkRows,kpkIndex=(table.concat({
 "00999999000000990009999990009999000099999900099909000999999000990990009999990009099900099999900009999000999999000999990000000000000CCC990000CC9900000C9900000009;;;;;;;;00=====;000AA??;000AAAA;000000A;",
 "99999999000A??99000AAA990000?;990000AA990000099900000A990?;;;;;;000??==;000????;00000??;09999999000;;;99000?==99000???9900000?990000=;990000??990;;;;;;;00;;;;;;000;;;;;000===;;0000==;;000=;;99000===99",
 "0000==990000;;9900;9999900000=99000=99990000?999000=;;;;000;;9990000;99900;;999900000;99000=;999000;99990000;;;;00::::::0000000:000:::::0000::::00000:::00:000::00::000:00:::00000::::00000DDDD:0000DDD:",
 "00000DD:000000::<>>>>>>>0000BB@@0000BBBB0000000B::::::::000BB@@:000BBBB:0000@@<:0000BBB:00000BB:00@<<<<<00@>>>>>0000@@>>0000@@@@000000@@00<<<<<:000@@>>:000@@@@:000000@:0000>><:0000@@@:00000@@:00<<<<<<",
 "0000<<<<0000>>><00000>><000>><<:000>>>>:00000>>:0000<<<:0000>>>:00<<::::000<::::0000>:::000000>:00000@::000000B:0000><<<000<<<::0000<<::00<<<:::00000<<:0000><::000000<:00000@<:0000<:::00000<::00000<<<",
 "000<<:::00000><:000OMKG9MMMMMKG90000MKG9900009999090009900000KG990990009000000G9OOOOOOG99099900000000QQ990999900000000S9000CCCC900MKIEC9MKMKIEC9KKKKIEC90000CCC9M00KIEC900000CC9M000IEC9M0MOIEC9000000C9",
 "00000EC9000OQEC9MMMMMEC90000QSC90000OOC9OOOOOOC900000SU9000000U9;;;;;99900;;;999000AAAA900IAAAA90KIGCAA9IGIGCAA9IIIGCAA9GGGGCAA9000=====000AAA??000AAAAAI0IGCAAAIGIGCAAAIIIGCAAAGGGGCAAA0000A??9I000AAA9",
 "IK0GCAA900000?;9I0000AA9I0M0CAA9IKIKCAA9IKKKCAA9000000A9000O0AA9000KMAA9MMMMMAA9IIIIIAA90000Q0C90000MOC9OOOOKKC900000S0900000OQ900000MM9000000Q9000000O990999999000??==900?????900G????9IGEA???9ECEA???9",
 "EEEA???9;0?;;;;;000???==000?????EGEA????ECEA????EEEA????0000;;;99000?==9G000???9EGIA???9I0000=;9G0000??9EKIK???9GGEG???9EGGG???9000000?9000KMA?9MMMGIA?9IIIIIA?90000MO?90000IK?9OOOOKK?900000KM9000000M9",
 "000====900=====900??===900E?===9EC?====9?=?====9=0=;;;;;000====;AC?====;?=?====;9000;;;9?000=;;9E000===9ACE====9I0000999G0000;;9EK000==9AGEG?==9CC?A?==9000000=9MMMGI==9IIIAC==90000=9990000IK=9OOOOCE=9",
 "00000EG9000;;;;900G;;;;900==;;;900;=;;;9;===;;;9;=;;;;;;G0009999=000;;99A000;;99?=?=;;99G0000999E0000999AG000;99AC?A;;99MMM000;9IIIAC;;9OOOOCE;900I?999900?=9999;0;;;;;;I0009999?0009999A0000999AC000999",
 "III00099000000;9OOOO000900K==99900A=;99900000;;;K000;999A0009999K0000;9900000=;9000PPNLH0000PNLH:000::::00000NLH000000LH000:000:0000000H000::000000:::0000DDDDDD000NLJFDLLLLLJFD:000DDDD0000LJFD00000DDD",
 "00000JFD000000DD000000FDNNNNNNFD0000000D00000PPD000000RR0000000T<<<<<<::00BBBBBB00JJBBBB00LJHDBBL0LJHDBBJJJJHDBB<<>>>>>>000BBBB@000BBBBB000JHDBB0J0JHDBB:000BB@@J000BBBBL000HDBBL0L0HDBB00000@@<00000BBB",
 "00000DBB000N0DBBLLLLLDBB000000BB0000P0BB0000NNBBNNNNNNBB00000R0D000000T00000000V000@@@>>000@@@@@00HH@@@@00HHB@@@HJHHB@@@JJHFB@@@FFFFB@@@000@<<<<000@>>>>000@@@@>000FB@@@HFHFB@@@HHHFB@@@000<<<<<H000@@@@",
 "H000B@@@HJHJB@@@HJJJB@@@00000@@@000JL@@@LLLLL@@@HHHHH@@@000000B@0000LNB@0000NNB@NNNNJJB@0000000@00000NP@00000PP@00000LL@000000PR000000NN0000000R0000000P000>>>>>000@@>>>00FF@>>>00DF@>>>DFFF@>>>FFD@>>>>",
 "000><<<<000>><<<DBD@>>>>DDD@>>>>0000>><<F000>>>>D000>>>>FFDF>>>>DFFF>>>>00000>>>00000@>>LLLFH@>>HHHHH@>>000000>>0000HJ>>NNNNJJ>>00000>::0000000>00000JL>00000LL>000000LN0000000N00HH><<<00>>><<<>>>>><<<",
 "><><<<<<H000<<<:@000><<:BB>@><<:HHH@B<<:000000<<NNNNBD<<0000000<00000DF<000000@<000000FH00JJ@:::00@@>:::J000::::@000::::00LL>>::L000<<::000000><0000MKIGKKKKKKIGM000MKIGM0000KIG9900009999090009M00000IG",
 "990990000000000GMMMMMMMG99099900000000OO0000GEEC000KIGECMK0KIGECIIIIIGEC0000EECCI00KIGECIKIKIGECC0000CCCIK00IGECG00000CCIK000GECIK0KMGECG000000CI00000ECI000MOECIKKKKKEC0000000C00000OQC00000MMCMMMMMMMC",
 "000000QS0000AAAA000EECCA0K0GECCAIGIGECCAIIIGECCACCCCCCCA000ECCAAE0IGECAAEGEGECAAEGGGECAACCCCCCAA;000====A000AAA?A000CAAAEG0GECAAA0000A??AE000AAAEGI0ECAAA00000?;EE0000AAEG0K0CAAEGIGICAAEGIIICAAG0000009",
 "G000000AG000M0AAE000IKAAEKKKKKAAEEEEEEAA00000O0C00000KMCMMMMMGGC000000Q0000000MO000000II990999990000????000EAA??000CCA??IGICCA??CCCCCA??CCCCA???0000??==000CAA??AGECAA??AAAAAA??AAAAA???;C0C;;;;?000???=",
 "?000A???ACECA????0000;;;??000?==?C000???ACEGA????0000099AE0000=;CC0000??CCIGI???CCCCC???ACCCC???G000000?E000IKA?EKKKEEA?AEEEEEA?00000KM?00000GG?MMMMMGG?9000?===000E?===000C??==00IC??==CCC???==??????==",
 "9000====000??===000A?====AA?============;?0?;;;;;000;;;;=000=;;;=000=====000?====???=====0009999==000;;;??000=;;?A000====?AA====?E000099?C0000;;?CI000==??CCC?==????=?==G000;999E000000=EKKKEE==AEEEA?==",
 "00000GG=MMMMMCA=000000EC;000?=;;0000?=;;000C?=;;00C??=;;?????;;;9000;;;;000C;;;;000==;;;=====;;;;=0=;;;;;000=;;;;0009999;C000999==000;;9=;000;;9===;=;;9?000;999?0000999?C000099??C000;9=???=;;9G000;;99",
 "G0000099E0000009EKKK000;AEEEA?;;MMMMMCA;000000?;00000=;;000E?=;;000??=;;00???;;;000E?999000?=999;;0;;;;;?E000999=?000999??000099=??00099AEEE00090000000;MMMMM000000000;;000GGA;;000AA;;;000G==99000A=;99",
 "=G000;99=A000999GG0000;9AA000099000000=;G000000;A00000090000000=0000NNLJ00000NLJN000NNLJ::000:::N00000LJ000000LJ:00000:::000000:N000000J0000000J:000:000:000::000000HHFF0000LJHFJJJJJJHF000FFFFDDD000DDD",
 "L0000JHFH00000DDL00000HFH000000D0000000FLLLLLLLF0000FFDD0000HFDDL000HFDDJJJJHFDD000FFDDB000JHFDB0J0JHFDBHHHHHFDB<<<>>>>>B000BBBBB000DDBBH000HFDBH0H0HFDBBB000BB@FF000BBBHJ000FDBHJ0J0FDBB00000@@F00000BB",
 "H00000DBH000L0DBHJJJJJDBH000000:00000N0B00000LLBLLLLLLLB000000P0:000@@@@0000FBB@0000FDB@H000DDB@JJJJDDB@DDDDDDB@:000@@@>000DDBB@000FDBB@HFHFDBB@HHHFDBB@BBBBBBB@D000D<<<D000D>>>D000D@@@@000BB@@D000DB@@",
 "DFDFDB@@DFFFDB@@BBBBBB@@@000<<<<@0000@@>DD000@@@DF000B@@DFHFHB@@DFHHHB@@F00000>>F00000@@D000HJ@@DJJJJJ@@DDDDDD@@H000::::00000JLBLLLLLFFB000000HH:000@@>>:000F@>>0000F@@>0000D@@>DJJJD@@>DDDD@@@>:000>>>>",
 "000BB@>>BBBBB@>>BBBB@>>>@000@<<<@000@><<>000>>>>>000@@>>@000@@>>@@@@@@>>@@@@@>>>>000::::>000<<<<@0000>><BB000>>>BBBBB>>>@BBBB>>>F000::::F00000<<D00000@>DJJJDD@>@DDDDD@>H000<<::00000FF>LLLLLFF><000@@><",
 "00000@><0000D@><@DDD@@><:000<<<<00000><<000DD><<000>>><<>>>>>><<>000><<<>000>><<<000<<<<<<<<<<<<<000::::DD000<<<>>000><<>>>><><<@000<<::D00000<<@DDD@><<LLLLLB@<000000DB0000F@><0000@@><000FF@::000@@>::",
 "FF000:::@@000:::F00000::@00000::0000HHB<000HH>>:HH000<<:H00000<<0090999900000MKIKKKKKKKIK0000MKIKM000MKIKM0000KI9990000999909000KM00000I99909900K0000000KMMMMMMM00000EEC00000IGEOM000IGEKKKKKIGE00000ECC",
 "G000KIGEGMK0KIGEGIIIIIGEGI00KIGEGIKIKIGECC0000CCGIK00IGECE00000CGIK000GEGIK0KMGEEE000000GI00000EGI000MOEGIKKKKKEG0000000G00000OQG00000MMGMMMMMMM0M000ECCKI000ECCKKKKKECCCEEEEECC00000AAA0000CCAAC0K0GECA",
 "CIGIGECACIIIGECAA0000AAACE0IGECACEGEGECACEGGGECA==000===AA000AAACEG0GECAAA0000A?AAC000AACEGI0ECAAA00000?ACC0000ACEG0K0CACEGIGICACEGIIICACE000000CE000M0ACE000IKACEKKKKKACEEEEECAG00000O0G00000KMGMMMMMGE",
 "9990999900000EA?00000EAAKI000EAACEKKKEAACEEECAAA00000???0000CAA?0000AAA??IGICAA??ACACAA??ACCCA??;0000??=?000?????AGECA???A?A?A???AAAAA??;;C0C;;;??000????ACECA????0000;;???000?=??A000???ACEGA????000009",
 "AAC0000=AAA0000?AACIGI??AACACA??AE000000AE000IKAAEKKKECAAACEEECAG00000GE9;000EA?CEKKKEA??ACCCAA?99000?==0000C?==0000A??=000IC??=?ACA???=?=?????=99000====000??====?A?===;;?0?;;;;;000;;;;=000=;;==?=?===",
 "==000999===000;;=??000=;=??000===?C00009??A0000;??CI000=???ACA?=?????=?=AE000;99AEKKKEC=AACCCA?=G00000=9GMMMMMCA;;000EA?00KKKEA?9;000?=;90000?=;0000A?=;0000C?=;000A??=;;=???=;;99000;;;9000A;;;;000==;;",
 ";000;=;;;=;===;;;;=0=;;;;;000999;;A00099;==000;;;=;000;;;===;=;;=?000;99=?000099=?A00009=??A000;AE000;;9AE000009AEKKK000AACCCA?;G00000=;000000A?00CCCAA?;00000=;=00000=;0000??=;900000999000C?999000?=99",
 ";;;0;;;;;00000;;9?C000999=?00099=00000;9=00000=9=??00009;=??0009A000000;AACCC000GMMMMM000000000?00000AA?0000EEA;0000AA;;;000E==99000A=;9==E000;9;=A00099AEE0000;;AA00009AA00000000000NNL000000NLNN000NNL",
 "N00000NL:::000::NN00000LN000000L::00000:::000000NN000000N0000000::000:0000000FFF000000JHLLLLLLJH00000FFD00000LJHJJJJJJJHD000DDDDJ0000LJHDDD000DDJL0000JHFF00000DJL00000HFF000000J0000000JLLLLLLLN00000FD",
 "L00000FDLLLLLLFD00000DDB00000HFD0L000HFDJJJJJHFDF000JHFDF0J0JHFDFHHHHHFD>>><>>>>BB000BBBFH000HFDFH0H0HFDBBB000BBBDD000BBFHJ000FDFHJ0J0FDBB00000@DD00000BFH00000DFH000L0DFHJJJJJDF0000000F00000N0F00000LL",
 "FLLLLLLL::000FFB000000FBJ00000FBL00000FBFLLLLLFB::000@@@JH000DBBJJJJJDBBBDDDDDBB<<000@@@@0000@@@B000FDB@BHFHFDB@BHHHFDB@<D000D<<>D000D>>@D000D@@@@000@@@BD000DB@BDFDFDB@BDFFFDB@@@000<<<@@0000@@@BB000@@",
 "BDF000B@BDFHFHB@BDFHHHB@BD00000>BD00000@BD000HJ@BDJJJJJ@BDDDDDB@F00000JLFLLLLLFD0000000L<<000FFB<00000FBF00000FB::000@@>::000D@>00000D@@BDJJJD@@BDDDB@@@::000>>><<000>>>>0000@@>>000@@@>>000B@@>>@B@B@@>",
 ">@BBB@>><@000@<<>@000@><>>000>>>>@000@>>>@>@>@>>>@@@@@>>>>000:::>>000<<<@@0000>>@@@000>>@@B000>>@@B@B@>>@D000:::@D00000<@D00000>@D00000@@DJJJDB@@@BDDDB@FF000<<:F00000<:F00000FDBLLLLLFB<<000@@>000000@>",
 "00000D@>>@BBB@@>::000<<<:00000<<<00000><<000BB><>000>>><><>>>>><<>000><<>>000>><>00000><<<000<<<<<000:::<00000::>00000<<>BB000<<>>>000><>>>>><><@@000<<:@000000:@@BBB@><FF000<<<FLLLLLB@00000@@>:000DD@:",
 ":000@@>:@DD000::>@@000::@D00000:@@00000:00000FFB<000FF>>>FF000<<FF00000<00=99999::::000::::::000::::::00::<<<<<:000>::::000MMKG900CCCCC9000KIEC9;000CCC90000IEC9;0000CC900AAAAA900IGCAA9;000A??90000AAA9",
 "I00GCAA9;0000?;900000AA9I000CAA9I0IKCAA90000KKC900???==9000????90GEA???9E0EA????;000;;;90000?==9EG0A???9;0000999E0I0???9000K0A?9000GIA?90000M0?90000KK?900000O0990=====9;0=;;;;;;0999999;0099999E0000==9",
 "000GI==90000CE=9===;;;;;0000CE;9000?9999000?;;;;0000A9990000A;;;0000A;990000NNLH000LLJFD000DDDDD<000DDDD<000BB@@:000BBBB0000HDBB:@@@@@>>00@@@@@@H0HHB@@@00HFB@@@>>><<<<<><>>>>>>0F0FB@@@<<:<<<<<H0H0B@@@",
 "000J0@@@0000L0B@0000JJB@00000N0@000FH@>>0000JJ>>000H><<<>>>><<<<0000BD<<0000@:::0000@<<<00000B::00000B<<00000B<:0000KKIG00000KIGK000KKIGK00000IG000000IG000EEEEC0000IGECC000ECCCI000IGECCC000CCCI0000GEC",
 "0000ECCA000GECCAIG0GECCAE00GECAAAA000A??EG00ECAAAA0000?;E00000AAEG000CAAEG0GICAAC0000009E000000A00000GGC000A????0000AA??0G0CCA??A0ECAA??;;A;;;;;A000A??=AC0CA?????000;;;?0000?==ACE0A????A000099A00000=;",
 "CC0G0???E000000?E000I0A?E000EEA?00000K0?000000M0900A?===0000?===990=====0000====;;=;;;;;==099999=0000;;;?A009999?C0000==C0000999E000EE==00000CA=;===;;;;?000=999C0000;99E0000099E000000;00000CA;0000E=;;",
 "?000?999?000?;;;E0000=99E00000;900000A;;00000A;900000LLJ0000FFFF0000JJHF00000JHF000FFFFFD000FFDDJ000JJHFJ00000HF000000HFD00000DD000DDDDB0000HFDBH0000FDB:000B@@@0000BBB@0000DDB@::@@@@@>0F0FDBB@<BBB<<<<",
 "<B<B>>>>B000BB@@D0D0DB@@@@@:<<<<@@000@@>DF0F0B@@B000::::B00000>>D00000@@D000H0@@00000J0B000000L00000B@>>D000D@@><>>><<<<@000@>>>B0000:::D00000>>D000DD@>0000D><<D0000<<<D00000::00000B@<00000F><00000@<<",
 "000000B<00000KKI000000KIKK000KKIK00000KIKK00000IK000000I0000CCCCG0000IGEC000CCCCGI000IGECCC000CCGI0000GECCC0000CE000000000000CCC00000CAAC000GECACIG0GECAA000AAAACE00GECAAAA000A?AA0000AACEG00ECAAC00000A",
 "CEG000CACEG0GICACC000000CE00000A00000CA?0I000EAACE000EAA0000A????0G0CAA?;000???=?0000????A0ECA??;;;A;;;;?A000A???AC0CA?????000;;??0000?=?ACE0A????A00009AA00000=AAC0G0??AC000000AE000I0AAE000ECAG00000K0",
 "90000CA?CE000EA?9900A?==00000?==0000C??=9990====;0000===;;;=;;;;===09999==0000;;=?A00999=?000009??C0000=AC000099AE000EC=G00000CA;0000CA?9=000?=;;;===;;;=?000=99AC0000;9AC000009=0000C=;9?000?99;?000?;;",
 "=C0000=9AE00000;000000E?A00000A;A00000A9000000LLL00000LLL0000000000000FF00000JJHJJ000JJHJ00000JHJJ00000HJ000000HDD00000DF0000HFDFH0000FDD0000000:00000DB::000B@@0H000DBB<<:@@@@@@000@@@@B0F0FDB@<<BBB<<<",
 ">>B<B>>>B@000@B@BD0D0DB@@@@@:<<<@@@000@@BDF0F0B@@B000:::BB00000>BD000H0@F00000J0:0000B@>00000B@@BD000D@@<<>>><<<@B0000::@B00000<@D000DB@D000000:B00000FB>00000@><0000B><<>>>>><<>B0000<<@00000>:D000000<",
 "F00000B@000000D>@00000@:@00000@<D000000>00777777777777770000077700077777700077777700077777700077777700077777700077777700000??777000?=7770000=777000000770000000700000700000;9777000=;777000077770000;777",
 "000997770000977707777777000977770097777700888888000000880008888880008888880008888880008888880008888880008888880000000008888888880000@@88000@@>880000>>8800000888000<<:88000>><88000088880000<<88000:::88",
 "00000<880000::88000::8880000:88800000:88000:888800000K77000IIA770000IA7700000A77799977770099777700????77000G??77000???779000?=770000??7790000=7700000?7700===;77000===7700E===77ECE===779000;9770000=;77",
 "E00===779000077700000;77E000==77E0EG==7700000=77000GI=770000IK7700;;;;77000;;;7700=;;;770C;;;;77;=;;;;779;999999A0;;;;99;=;;;;999000777700009977=000;977AC0;;;77=0000977A0E0;;77?=?=;;77000G0;77000A?;77",
 "0000I0770000CA7700000E7770999977000999770099997700;99977;999997790;99999;999999990777777?0007777;0009777;=;9977790077777=0000777?0000777?=?=9777000A?97700=77777=0007777?=00077700000977000;777700?97777",
 "000000L80000JJB800000JB8000000B8:::::88800:::88800@@@@@8000HH@@80000H@@8000@@@@8:000@@>800000@@800000>>8000000@800>>>><800>>>>>8000F>>>8:000<<:88000>><80000>>>800000<<8000000>88<<<<<<800<<<<<800>><<<8",
 "00D><<<8D0D><<<800D<<<<8<<<:::::<:<:::::000<<<<:0B0<<<<:::8888888000:::8>000<<:8D000<<<8D0D0<<<800000::8000F0<<8000000<80000H0<800000J08000::::800<<:::800:<:::8:<<<:::8:<::::::<000::88@000::88><><::88",
 "000@>:88000000:80000B@:800000DB8000000F8000>888800>>8888>00088880000<88800@@:888@0008888000000G70000EEC700000EC7E000EEC7E00000C7000000C7000????70000CA?7?000???7C000CA?7??000?=7C0000A?7??0000=7A0000007",
 "C00000?7000====70000?==7000A?==7CA0A?==7000===;70000===7=00A?==7=A?A?==7==000;97=0000=;7=A00?==7==000077?00000;7?A000==7?A0AC==7=A000==7?0000007?00000=7?000CE=700000EG7000=;;;70000;;;7000==;;70A0==;;7",
 "=====;;7000;;;;7;0?=;;;7;;;;;;;799=99999;000;999;;0=;;;9;;;;;;;9;;000777;0000997;=000;97;;?0;;;7;=000077;0000077==000097=;0A0;;7===;=;;7?000C0;7=000=?;700000E0700000?A7000000A7700=;9970000;997000=;997",
 "000=9997===99997770999970000999700099997000;9997;;;9999799;999999;0;999999077777990007779;000977999;9977;=0077779;00007799=;=977=000=?979000;99700=99997000=77777=000777;000077799=00077?0000977?0000077",
 "=000000700000097000009970000?997000?9997;000;777000?97779?0007779?00007799000077?000009700000DB@D000DDB@D00000B@@00000>>0000>>>>000>>>><>>000<<:B0000@>>>0000088@00000<<8000><<<B000>><<88<<<<<<000@><<<",
 "0@0@><<<:>>>:::::>:>::::<000<<::<000><<<<0>0><<<<<<88888>@000<<<>@0@0<<<<@000<<<>00000::>000B0<<00000D0<000000F0>000>:::8000::::<<<<<::::<<<::::<000<::::0008888:0000888<<000::8<:000::8<<<:<::8>0000888",
 ">00000:8<000<>:800000>@:000000@B0000>888000>>888>>000888<0000088000@@:88@@000888@00000880000000E00000CCA000000CACC000CCAC00000CACC00000AC000000AC0000000?0000A???A0000?????0000=A000000000000??=CA000??=",
 "=A?0??==;000===;=0000=====00?======000;9==0000=;==?00======00007=?00000;=??0?A====?000===?000000??000000??00000=??000AC=A00000CE00000?=;0A000?=;?=000=;;0000=;;;;0?0;=;;7000;;;;90000;;;;;0=;;;;999=9999",
 "9;000;99;;;00077;;000099;;=000;9;;;=0;;;;;=00007;;000007;==00009;=;0?0;;=?000A0;;=000=?;A00000C0A00000?A70000?=;7700=;999=;=99997770999970000999700099999000;999999;999999;0;999999077779990007799;00097",
 "9999;9979;=007779;0000079;=0000799;00007999=;=97=?000077;=000=?979000;9970000;997000=77777=00077999=0007=?000097=?000007;=00000090000?99700000777;000;777000?9777000997779?0007779900077900000979?000097",
 "99?0000799900007=000000900000BB@B00000B@B000000@@@00000>B0000000<000>>>>>0000@>>>>>000<<>>>000>>>@0000>>>>000008@@00000<@0000000800000@>B00000@>88000><<0@000>><888<<<<<<000>><<<0>0>><<::>>>:::::>:>:::",
 "<<000<<:<<0<0<<<<<<<8888<<<000::<>>000<<<>>0>0<<<<>000<<<>000888<>000008>>00000:>>00000<>>000@0<@00000B080000><:><000<::88000:::80000::::000<<:::000:<:::<:<<<::::<<<::::<000<::::000888::000088:<<000::",
 ":<:000:::<<<:<::<>000088<>00000::<000<>:@0000008@00000>@:00000<:8000008880000>888000>>888>0000888>>00088<00000:8<0000008:<000008<00000<88000@@:8<00000<::@@00088:@00000800555555555555550000555500055555",
 "50005555550005555550005555550005555550005555550000095555000005550000005500000005000050000000550000075555055555550075555500666666666666660000066600066666600066666600066666600066666600066666600066666600",
 "0000006600000006000006000000:666000::6660000666600088666000866660000866675755555000??5550000?55500;;;555000=;555000;9555700095550000;555700005550000=55500000500009995550009955500;99555;9;9955570005555",
 "00007555;0099555;00;;555??;9;55500777555000775557977755579777777=000555579795555;00005557?;955555055555570777777;0005555700555557?000555=000055568886666008866660000@@6600000@6600<<<<66000>><660000><66",
 "000<<:668000::6600000<6600000>6600::::66000<::6680006666600088660000::660000<<66688888660088886600:88866:8:88866:::88888:8:8888888666666>0006666:000:666>>:8:666000<:666<0006666000008660000??5500000?55",
 "?000??55?0000055000;;;550000=;55;000;955=000=;55;;000955=0000;55;;000055;0000005=0000055=0000=550009995500009955=00;9955;;;;9955900;99559;9;995599000555900007559;00995599000055900000559;00;;559;9;9;55",
 "90000=559000=;55000977550000775500077755;;;7775599977755779777777700055577979555790000557000005577000055779;9555900000055009775500;777555505555577077777500005557900555577900055700077555700055570007555",
 ";0000755;000005500000@@6000000@60000<<<60000>><600000><6000<<<<6<000<<:6>000>><6<<000::6>00000<6000000<6<0000066000000>60000:::60000<::6000::::6::000666::000886<0000::6:0000066<00000<6<0000<<66000:886",
 "0000:88600008886<00088866688888600088886000:8886::::88868:::88888:8:888888866666880006668:000:668:8:8:66:0006666800000668000<:6660000666:000066600000886800006660000008600000??5000000?5??000??5?00000?5",
 "??000005?000000500000;;500000=;5=0000=;50000;;;5;0000=;59000;;;59;000;95;=000=;5;;;00095;=0000;5;;;00005;;000000;=000005;=0000=5=0000000=000000500000;95=0000995;=0009950000999500000995;;00;995;9;9;995",
 "50009995700009959900;99599;9;995999000559900007599;00995999000059900000599;00;;599;9;9;59;000000990000=599000=;5;00000?500009775000007750000777559;97775500077755000077559797775777977777770005577797955",
 "7790000577000005777000057779;9559900000050000;95550097750009777555505555777077775500005577900555777900059;000055;000000070000;95570007755000755555700055770007559;0000759;000005@00000@@>000000<<<000006",
 "<0000000>0000000>000000><0000<::6000:::::0000<:::::00066:::00088:<0000::::000006:<00000<:<0000<<<000000>:000000>600000<:66000:88:<0008886668888860008888:000:888:8:8:88888:::88888:8:8888888666688800066",
 "88:000:688:8:8:68:0006668:0000068800000688000<:6:00000><60000:88660000668:000066<0000006:000000060000066600008666800006668800066800000868000000600333333333333330003333330003333330003333330003333330003",
 "33333000333333000000333300000333000000330003000300033000000333000333333300444444444444440000444400044444400044444400044444400044444400044444400044444400000004440000004400000004000040000000440035333333",
 "00093333000;3333000=3333007733330007333370773333500033337079333350000333000000030000300000003300005533330005333305553333050333337073333370000333303333335003333364644444006444440000:4440000<4440000>444",
 "00000400008884440008844460004444000::444000:<444000<<4440066644460666444606044440008444400009333;000933390009333900003339000;3339000=33300077333;0007333;90773339000733399077333700073337707733377000333",
 "7000933377079333770000337000;33370000003000003000005533300005333;90553337055533355000333555033335500003350000033550733333000033330055333330333335500333300000:4400000<4400000>4400008844<000884400088844",
 ":0008844800088448800044480000:448000::44800000448000:<448000<<4400006644:000664400066644080666446600044466060444600000446000844440006644400004446000044430000033300009333;0009333=0009333900093339000033",
 "39000;3339000=33000007333;0007333900073300007733397077333000773337000733377077333770003337000933377079333770000337000;3337000000300000000000553300000533337055333000553330000533330555333550003335000033",
 "35550333355000033500000335507333330000333000073333005533333033333550033337000033000000:4>00000:4<00000:4:00000:4:0000004:00000<4:00000>400000084<000008400000884<:000884<<00088440008884:0000884::000884",
 "8800088488800044880000:488000::48800000488000:<488000<<480000000800000<4:00000840000066448000664400066644060666466600044666060446600000466000844800000:4400000844400066440000664440000446600004480000004",
 "00111111111111110001111110001111110001111110001111110001111110001111110000001111000001110010001100110001001110000011110000222222222222220002222220002222220002222220002222220002222220002222220000002222",
 "00000222000000220002000200022000000222003111111105011111003111113000111130000111000000110001000100011000000111000500011124222222000000020000200000002200004422220004222204042222606222224000222204022222",
 "10501111000311111300011113000011100000011000100010001100005011111000011110500011100000110000020000004222000442220040422226062222440002224000022240402222400000222000422211050111000031111000311111300011",
 "113000011100000011000100000501111100001111050001110000012000002220000002200000000000042222000422200044222000042222040422226062222440002224000022240402222400000224000222",
})),(table.concat({
 "#####$#$#$#$#$#$#%#%#$#$#$#$#$#$#&#'#$#$#$#$#$#$#(#)#$#$#$#$#$#$#*#+#$#$#$#$#$#$#,#-#$#$#$#$#$#$#.#/#$#$#$#$#$#$#0#1#$#$#$#$#$#$#2#2#2#2#2#2#2#2#%#%#3#$#$#$#$#$#&#'#4#$#$#$#$#$#(#)#5#$#$#$#$#$#*#+#$#$",
 "#$#$#$#$#,#-#6#$#$#$#$#$#.#/#2#$#$#$#$#$#0#1#2#$#$#$#$#$#7#8#9#:#;#;#;#;#<#%#=#>#$#$#$#$#<#'#?#@#$#$#$#$#<#)#A#B#$#$#$#$#<#+#$#$#$#$#$#$#<#-#6#6#$#$#$#$#<#/#2#2#$#$#$#$#<#1#2#2#$#$#$#$#7#C#8#D#E#F#F#F",
 "#<#G#H#I#J#K#K#K#<#G#'#L#M#K#K#K#<#G#A#A#K#K#K#K#<#G#$#$#$#K#K#K#<#G#6#6#6#$#$#$#<#G#2#2#2#$#$#$#<#G#2#2#2#$#$#$#7#N#O#P#Q#Q#R#R#<#G###H#S#T#U#U#<#G###'#V#U#U#U#<#G#W#A#A#X#U#U#<#G#Y#$#$#$#X#X#<#G#Z#6",
 "#6#6#$#$#<#G#B#2#2#2#$#$#<#G#$#2#2#2#$#$#7#N#O#P$#$##P#P#<#G#####%$$$$$$#<#G#W#%#'#'$%$$#<#G$&#'#A#A$'#V#<#G$(#A#$#$#$$'#<#G#?#$#6#6#6#$#<#G#B#$#2#2#2#$#<#G#$#$#2#2#2#$#7#N#P#P$#$##P#P#<#G#%#%#%#%#%#%",
 "#<#G$)$)#Y#'#'#'#<#G$%$%$%#A#A#A#<#G$'$'$'#$#$#$#<#G#$#$#$#6#6#6#<#G#$#$#$#2#2#2#<#G#$#$#$#2#2#2#7#N$*$*$*$*#P#P#<#G#'#'#'#'$)#%#<#G$%$%$%$%$%#'#<#G#L#?#?#?$'#A#<#G#X#X#X#X#$#$#<#G#$#$#$#$#6#6#<#G#$#$",
 "#$#$#2#2#<#G#$#$#$#$#2#2$+$,$,$,$,$,$,$,$-$,$,$,$,$,$,$,$.$,$,$,$,$,$,$,$/$,$,$,$,$,$,$,$0$,$,$,$,$,$,$,$1$,$,$,$,$,$,$,$2#2$,$,$,$,$,$,$3#2$,$,$,$,$,$,#2#2#2#2#2#2#2#2$-$4$,$,$,$,$,$,$.$5$,$,$,$,$,$,",
 "$/$6$,$,$,$,$,$,$0$7$,$,$,$,$,$,$1$,$,$,$,$,$,$,$2#2#2$,$,$,$,$,$3#2#2$,$,$,$,$,$8$9$:$;$;$;$;$;$<$=$>$,$,$,$,$,$+$?$@$,$,$,$,$,$+$/$A$,$,$,$,$,$+$7$7$,$,$,$,$,$+$,$,$,$,$,$,$,$+#2#2#2$,$,$,$,$+#2#2#2",
 "$,$,$,$,$B$C$D$E$F$F$F$F$+$G$H$I$J$J$J$J$+$+$K$L$J$J$J$J$+$+$/$M$J$J$J$J$+$.$7$7$J$J$J$J$+$/$,$,$,$,$,$,$+$7#2#2#2$,$,$,$+$,#2#2#2$,$,$,$N$N$O$P$P$Q$Q$Q$+$+$G$R$S$T$T$T$+$+$+$U$V$T$T$T$+$W$X$/$T$T$T$T",
 "$+$Y$Y$7$7$Z$Z$Z$+%#%#$,$,$,$,$,$+%$%$#2#2#2$,$,$+$,$,#2#2#2$,$,$N$N$O%%%%%%%%$O$+$+$-$-%&%&%'%'$+$W$.$.$.%'%'%'$+%($/$/$/%)%)%)$+%*$7$7$7$7%+%+$+%,$,$,$,$,$,$,$+%$$,$,#2#2#2$,$+$,$,$,#2#2#2$,$N$O$O%%",
 "%%%%%%$O$+$.$.$.$.$.$-$-$+%-%-$Y$Y$Y$.$.$+%.%.%.%.%.$/$/$+%+%+%+%+%+$7$7$+$,$,$,$,$,$,$,$+$,$,$,$,#2#2#2$+$,$,$,$,#2#2#2$N%/%/%/%/%/%/$O$+$/$/$/$/$/$/%0$+%.%.%.%.%.%.%'$+%1%,%,%,%,%,%)$+$Z$Z$Z$Z$Z$Z$7",
 "$+$,$,$,$,$,$,$,$+$,$,$,$,$,#2#2$+$,$,$,$,$,#2#2####%2%2%2%2%2%3#%#%%2%2%2%2%2%3#&#&%4%4%4%4%4%3#(%5%4%4%4%4%4%3#*%6%7%7%7%7%7%3#,%8%9%9%9%9%9%:#.%;#6#6#6#6#6%<#0%=#6#6#6#6#6%>####%?%@%A%@%B%B#2#2#2#2",
 "#2#2#2#2#&#&%C%D%A%D%B%B#(%5%E%F%G%F%B%B#*%6%H%I%J%I%K%K#,%8#6%H%L%H%M%N#.%;#2#6%O#6%<%<#0%=#2#6%P#6%>%>%Q%R%S%T%U%V%W%X#7%Y%Z&#&$&%&&&'#<#&&(&)&*%V%W%X#<%5&+&,&-&.&/%X#<%6#$&0&1&2&3&4#<%8#6#6&5&6%M&7",
 "#<%;#2#2&8&9%<&:#<%=#2#2%P&;%>&<#<&=&>&?&@&A&B&C#7&D%Y&E&F&G&H&I#<&=&J&K&L&M&B&C#<&=#A&N&O&P&Q&R#<&=#$#$&S&T&U&V#<&=#6#6#6&W&X&Y#<&=#2#2#2&9&Z&:#<&=#2#2#2&;'#&<#<&='$'%'&'''(')#7'*#P$#'+'+','-#<&=#%'.",
 "'/'0'1')#<&=#%'2'3'4'5'6#<&=$)#$#$'7'8'9#<&=':#6#6#6';'<#<&=#K#2#2#2&Z'=#<&=&0#2#2#2'#%9#<&='>'>'?'@'A'B#7'*$#$#$##P#P'C#<&=#%#%'D'E'F'G#<&=$)#''H'I'J'K#<&=$$#A#$#$'L'M#<&=#L#$#6#6#6'N#<&=&+#6#2#2#2'=",
 "#<&=&0#6#2#2#2%9#<&=#'#'#''O'P###7'Q$*$*$*#P#P#P#<&=#'#'#''R'S'S#<&=$%$%':'2'T'U#<&=$'$'$'#$#$'V#<&='W'W'W#6#6'X#<&=#6#6#6#2#2#2#<&=#6#6#6#2#2#2#<&=#A#A#A#A'Y'Z#7'Q(#(#(#(#$##P#<&=#A#A#A#A($(%#<&=$'$'",
 "$'$'(&'T#<&=('&+&+&+'W#$#<&='7'7'7'7#6#6#<&=#6#6#6#6#2#2#<&=#6#6#6#6#2#2$+((()()()()()()$-((()()()()()()(*(+(+(+(+(+(+(+$/(+(+(+(+(+(+(+$7(,(,(,(,(,(,(,(-(.(.(.(.(.(.(.(/#2#2#2#2#2#2#2(0#2#2#2#2#2#2#2",
 "$+(1(2(2(2(2(2(3#2#2#2#2#2#2#2#2(*(4(5(5(5(5(5(3$/(6(7(7(7(7(7(3$7(8(9(9(9(9(9(:(-$,(;(;(;(;(;(<(/#2#2#2#2#2#2(=(0#2#2#2#2#2#2(>(?(@(A(B(C(B(D(D(E(F(G(H(I(H(D(D$<(J(K(L(M(L(D(D$-(N(O(P(Q(P(R(R$-$7(S(S",
 "(T(S(U(V$-$,$,(;(W(;(<(<$-#2#2#2(X#2(=(=$-#2#2#2(Y(Y(>(>$-(Z)#)$)%)&)')()))*)+)#),)-).)($-)/$D)0)1)2)3)($-$-$Q)4)4)5)6)7$-$-$7$F)8)9):);$-$/$,$,)<)=)>)?$-$7#2#2#2)@(=)A$-$,#2#2#2)B)B)C$-)D)D)E)F)G)H)I",
 ")J)J)K)D)D)*)L)M$-$-)/)N)O)P)Q)R$-$-$-%/)S)T)U)V$-%0%-$7)W)W)X)Y$-)Z)Z$,$,*#*$*%$-$J$J#2#2#2*&)A$-$;$;#2#2#2*'*'$-)/$O$O%%*(*)**)J)K%%%%%%)K)/*+$-$-$.$.$U*,*-*.$-%0$/$/$/%)%)*/$-%&$7$7$7*0*0*1$-%1$,$,",
 "$,$,*2*3$-*4#2#2#2#2#2*5$-$;#2#2#2#2#2(.$-$/$/$/$/$/*6*7)/%/%/%/%/%/)/)/$-$/$/$/$/$/*8*9$-%.%.)Z)Z)Z$/$/$-%+%+%+%+%+$7$7$-*2*2*2*2*2$,$,$-#2#2#2#2#2#2#2$-#2#2#2#2#2#2#2$-$7$7$7$7$7$7*:)/*0*0*0*0*0*0)K",
 "$-$7$7$7$7$7$7*;$-%+%+%+%+%+%+%)$-*<*4*4*4*4*4*0$-*#*#*#*#*#*#$,$-#2#2#2#2#2#2#2$-#2#2#2#2#2#2#2###%*=*=*=*=*=*>#%#%*=*=*=*=*=*>#&#&*?*?*?*?*?*>#(#(*@*@*@*@*@*>#**A*@*@*@*@*@*>#,*B*C*C*C*C*C*>#.*D*E*E",
 "*E*E*E*F#0*G#2#2#2#2#2*H###%*I*J*K*J*L*L#%#%*M*N*O*N*L*L#2#2#2#2#2#2#2#2#(#(*P*Q*O*Q*L*L#**A*R*S*T*S*L*L#,*B*U*V*W*V*X*X#.*D#2*Y*Z*Y+#+$#0*G#2#2+%#2*H*H#<#%+&+'+(+)+*++#<#%+&+,+-+.+/+0#7+1+2+3+4+.+/+0",
 "#<#(+5+6+7+.+/+0#<*A+8+9+:+;+<+0#<*B+=+>+?+@+A+B#<*D#2#2+C+D+#+E#<*G#2#2+F+G*H+H#<+I+J+K+L+M+N+O#<+I+P&F+Q+R+S+T#7+U+1+V+W+X+T+T#<+I+Y+Z,#,$+T+T#<+I,%,&,',(,),*#<+I+=+=,+,,,-,.#<+I#2#2#2,/,0,1#<+I#2#2",
 "#2+G+H+H#<+I,2,3,4,5,6,7#<+I,8%Y,9,:,;,<#7,=,>,?,@,A,B,<#<+I,C,D,E,F,G,<#<+I'S,H,I,J,K,L#<+I,M+=+=,N,O,P#<+I#X#2#2#2,Q,R#<+I&S#2#2#2+H,S#<+I,T,U,V,V,W,X#<+I,Y,Y,Z-#-#-$#7-%-&,?,?,>,>#7#<+I-'-'-(-)-*-+",
 "#<+I-,---.-.-/-0#<+I-1-2+=-3-4-5#<+I('#6#2#2#2-6#<+I-7#2#2#2#2,S#<+I-8-8-8-9-:-;#<+I#A#A#A-<-=#%#7->(#(#(#,>,>,>#<+I#A#A#A-?-@#(#<+I$'$'#X,H-A-B#<+I'W'W'W-3-3-C#<+I-D-D-D#2#2-E#<+I#2#2#2#2#2#2#<+I-F-F",
 "-F-F-G-H#<+I#$#$#$#$-I-J#7->-F-F-F-F,?,>#<+I#$#$#$#$-K-L#<+I'W'W'W'W-M-N#<+I-O-7-7-7-P-Q#<+I-R-R-R-R#2#2#<+I#2#2#2#2#2#2$.-S-T-T-T-T-T-T$--S-T-T-T-T-T-T(*-U-T-T-T-T-T-T-V-W-X-X-X-X-X-X-Y-W-X-X-X-X-X-X",
 "-Z.#.$.$.$.$.$.$.%#2#2#2#2#2#2#2.&#2#2#2#2#2#2#2$..'.(.(.(.(.(.)$-.*.(.(.(.(.(.)#2#2#2#2#2#2#2#2-V.+.,.,.,.,.,.)-Y.-...........)-Z./.0.0.0.0.0.1.%#2#2#2#2#2#2)A.&#2#2#2#2#2#2)C(*$:.2.3.4.3.5.5$<(G.6.7",
 ".8.7.9.9.:.;.<.=.>.=.9.9$<.?.@.A.B.A.9.9(*.C.D.E.F.E.G.G(*.H$;$;.I$;.J.K(*#2#2#2.L#2)A)A(*#2#2#2)B#2)C)C(*.M.N.O.O.P.Q.R(*.S$E.T.U.V.W.X.Y.Z/#/$/%/&/'/((*/)/*/+/,/-/./((**9///0/0/1/2/3(*/4$,)<$;/5.J/6",
 "(*$7#2#2#2*&)A/7(*$,#2#2#2*')C.$(*/8/9/:/:/;/</=(*/>/>$D/?/?/@/A/B/B/C/D/E/F/G/H(*/I/J/K/L/L/M/N(**9/O/P///Q/R/S(*/T%.$,*#*#/U/V(*$Z$Z#2#2#2/7/7(*)<)<#2#2#2.$.$(*/W/X/X/X/Y/Y/Z(*0#%/%/0$0%0&0'0(0)0$0$",
 "0$0)0*0+(*0,$/$/%/0-0.0/(*00$7$7$7010102(**,$,$,$,*2*203(**<#2#2#2#2#204(*)<#2#2#2#2#2.0(**<*<*<*<*<0506(*$7$7$7$7$707080**0*0*0*0*00*0*(*$7$7$7$7$7090:(*%+%+$Z$Z$Z0;0<(**2*2*2*2*2$,$,(*#2#2#2#2#2#2#2",
 "(*#2#2#2#2#2#2#2(**2*2*2*2*2*20=(*$,$,$,$,$,$,0>0**2*2*2*2*2*20)(*$,$,$,$,$,$,0?(**2*2*2*2*2*20@(**#)<)<)<)<)<*2(*#2#2#2#2#2#2#2(*#2#2#2#2#2#2#2##0A0B0B0B0B0B0C#%#'0D0D0D0D0D0C#&#&0D0D0D0D0D0C#(#(0E0E",
 "0E0E0E0C#*#*0F0F0F0F0F0C#,0G0F0F0F0F0F0C#.0H0I0I0I0I0I0C#00J0K0K0K0K0K0L##0A0M0N0O0N0P0P#%#'0Q0R0S0R0T0T#&#&*P0U0V0U0T0T#2#2#2#2#2#2#2#2#*#*0W0X0V0X0T0T#,0G0Y0Z1#0Z0T0T#.0H1$1%1&1%1'1'#00J1(1(1)1(1*1+",
 "#<0A0Q0Q1,1-1.1/#<#'1011121314++#<#&15+3161718++#7191:1:1;1718++#<#*1<1=1>1718++#<0G1?1@1A1B1C++#<0H1D1D1E1F1G1H#<0J1(1(1I1J1*1K#<1L1M1N1N1O1P1Q#<1L1R1S1T1U1V1W#<1L1X1Y+W1Z2#2$#72%192&2&2'2#2$#<1L2(2)",
 "2*2+2#2$#<1L2,2-2.2/201W#<1L212121222324#<1L1(1(1(1J251K#<1L261M1M1M2728#<1L292:2;2<2=2>#<1L2?+12@2@2A,<#72B2C2D19192E,<#<1L2F2G2H2I2A,<#<1L-@2J2K2L2M2N#<1L2O2121212P2Q#<1L2R1(1(1(252S#<1L2T1M1M1M2U28",
 "#<1L2V2W2X2Y2Z3##<1L3$3$3%3&3'3(#73)2D2D2D2C2C#7#<1L3*3*3+3,3-3.#<1L3/30312J323##<1L333421213536#<1L371(1(1(1(2S#<1L3838381M1M39#<1L3:3:3;2Y3<-:#<1L3=3=3=3>3?#&#73@3A3A3A2C2C2C#<1L3=3=3=3B3C#*#<1L3D3D",
 "3E2J3F3G#<1L3H3H3H21213I#<1L1(1(1(1(1(3J#<1L3K3K3K3K1M3L#<1L-D-D-D-D3M3N#<1L#6#6#6#63O3P#73@-D-D-D-D2D2C#<1L#6#6#6#63Q3R#<1L-D-D-D-D3S3T#<1L-R3K3K3K213U#<1L#2#2#2#21(1($/3V3W3W3W3W3W3W$/3V3W3W3W3W3W3W",
 "(*3V3W3W3W3W3W3W-V3X3Y3Y3Y3Y3Y3Y3Z4#4$4$4$4$4$4$4%4#4$4$4$4$4$4$4&4'4(4(4(4(4(4(4)#2#2#2#2#2#2#2$/4*4+4+4+4+4+4,$/4-4.4.4.4.4.4/(*4041414141414/#2#2#2#2#2#2#2#23Z4243434343434/4%4445454545454/4&464747",
 "474747484)#2#2#2#2#2#2*'-V4-(9(949(94:4;-V(O4<4=4>4=4?4?$<.;.<4@4A4@4B4B4C4D4D4E4F4E4B4B$<4G4H4I4J4I4B4B-V4K4L4M4N4M4O4O-V464P4P4Q4P4R4S-V#2#2#2)C#2*'*'-V4T4U4U4U4V4W4X-V4Y(P(P(P4Z5#5$-V5%5&/$5'5(5).X",
 "5*5+5,5-5.5/50.X-V515253545556.X-V0:575858595:5;-V094P4P4P5<4R5=-V$,#2#2#25>*'(.-V5?5@4U4U4U5A4X-V5B5C5D5D5D5E5F-V5G5H5I5J5K5L5M5N5N5O5P5P5Q5R5S-V5T5U5V5W5X5Y5M-V0:5Z6#6$6%6&6'-V6(6)4P4P4P6*5=-V*#*##2",
 "#2#2(.(.-V5?4U4U4U4U4U6+-V6,6-6-6-6.6.6/-V60616162636465666768686867690+-V6:6;6;6<6=6>6?-V6@6A6A6A6#6#6B-V6C4P4P4P4P4P6D-V*##2#2#2#2#2(;-V$;$;$;$;$;4U4U-V*#*#*#*#*#6.6E-V$,$,$,$,$,6F6G69*2*2*2*2*26969",
 "-V$,$,$,$,$,6H6I-V*2*2*#*#*#6J6K-V#2#2#2#2#24P4P-V#2#2#2#2#2#2#2-V#2#2#2#2#2#24U-V#2#2#2#2#2#26L-V#2#2#2#2#2#26M69#2#2#2#2#2#267-V#2#2#2#2#2#26N-V#2#2#2#2#2#26O-V#2#2#2#2#2#24P-V#2#2#2#2#2#2#2#####$#$",
 "#$#$#$#$#%#%#$#$#$#$#$#$#&#&#$#$#$#$#$#$#(#(#$#$#$#$#$#$#*#*#$#$#$#$#$#$#,#,#$#$#$#$#$#$#.#.#$#$#$#$#$#$#0#0#$#$#$#$#$#$#####3#$#$#$#$#$#%#%#3#$#$#$#$#$#&#&#4#$#$#$#$#$#(#(#5#$#$#$#$#$#*#*#$#$#$#$#$#$",
 "#,#,#6#$#$#$#$#$#.#.#2#$#$#$#$#$#0#0#2#$#$#$#$#$#2#2#2#2#2#2#2#2#<#%#=#>#$#$#$#$#<#&#?#@#$#$#$#$#<#(#A#B#$#$#$#$#<#*#$#$#$#$#$#$#<#,#6#6#$#$#$#$#<#.#2#2#$#$#$#$#<#0#2#2#$#$#$#$#7#7#8#D#E#F#F#F#<#<#H#I",
 "#J#K#K#K#<#<#'#L#M#K#K#K#<#<#A#A#K#K#K#K#<#<#$#$#$#K#K#K#<#<#6#6#6#$#$#$#<#<#2#2#2#$#$#$#<#<#2#2#2#$#$#$#7#7#N#P#Q#Q#R#R#<#<#G#H#S#T#U#U#<#<###'#V#U#U#U#<#<#%#A#A#X#U#U#<#<#'#$#$#$#X#X#<#<#A#6#6#6#$#$",
 "#<#<#$#2#2#2#$#$#<#<#$#2#2#2#$#$#7#7#O#P$#$##P#P#<#<#####%$$$$$$#<#<6P#%#'#'$%$$#<#<$)#'#A#A$'#V#<#<$%#A#$#$#$$'#<#<$'#$#6#6#6#$#<#<#$#$#2#2#2#$#<#<#$#$#2#2#2#$#7#7#P#P$#$##P#P#<#<#%#%#%#%#%#%#<#<$)$)",
 "#Y#'#'#'#<#<$%$%$%#A#A#A#<#<$'$'$'#$#$#$#<#<#$#$#$#6#6#6#<#<#$#$#$#2#2#2#<#<#$#$#$#2#2#2#7#7$*$*$*$*#P#P#<#<#'#'#'#'$)#%#<#<$%$%$%$%$%#'#<#<#L#?#?#?$'#A#<#<#X#X#X#X#$#$#<#<#$#$#$#$#6#6#<#<#$#$#$#$#2#2",
 "#<#<#$#$#$#$#2#2$+$,$,$,$,$,$,$,$-$,$,$,$,$,$,$,(*$,$,$,$,$,$,$,-V$,$,$,$,$,$,$,3Z$,$,$,$,$,$,$,6Q$,$,$,$,$,$,$,6R#2$,$,$,$,$,$,6S#2$,$,$,$,$,$,$+$5$,$,$,$,$,$,$-$4$,$,$,$,$,$,(*$5$,$,$,$,$,$,-V$6$,$,",
 "$,$,$,$,3Z$7$,$,$,$,$,$,6Q$,$,$,$,$,$,$,6R#2#2$,$,$,$,$,6S#2#2$,$,$,$,$,#2#2#2#2#2#2#2#2$<$=$>$,$,$,$,$,$<$?$@$,$,$,$,$,$<$/$A$,$,$,$,$,$<$7$7$,$,$,$,$,$<$,$,$,$,$,$,$,$<#2#2#2$,$,$,$,$<#2#2#2$,$,$,$,",
 "0+$8$D$E$F$F$F$F$<6T$H$I$J$J$J$J$<$+$K$L$J$J$J$J$<$-$/$M$J$J$J$J$<$.$7$7$J$J$J$J$<$/$,$,$,$,$,$,$<$7#2#2#2$,$,$,$<$,#2#2#2$,$,$,0+$N$O$P$P$Q$Q$Q$<$+$G$R$S$T$T$T$<$-$-$U$V$T$T$T$<$.$.$/$T$T$T$T$<$/$/$7",
 "$7$Z$Z$Z$<$7$7$,$,$,$,$,$<$,$,#2#2#2$,$,$<$,$,#2#2#2$,$,0+)/$O%%%%%%%%$O$<$-$-$-%&%&%'%'$<6U$.$.$.%'%'%'$<%-$/$/$/%)%)%)$<%.$7$7$7$7%+%+$<%+$,$,$,$,$,$,$<$,$,$,#2#2#2$,$<$,$,$,#2#2#2$,0+$O$O%%%%%%%%$O",
 "$<$.$.$.$.$.$-$-$<%-%-$Y$Y$Y$.$.$<%.%.%.%.%.$/$/$<%+%+%+%+%+$7$7$<$,$,$,$,$,$,$,$<$,$,$,$,#2#2#2$<$,$,$,$,#2#2#20+%/%/%/%/%/%/$O$<$/$/$/$/$/$/%0$<%.%.%.%.%.%.%'$<%1%,%,%,%,%,%)$<$Z$Z$Z$Z$Z$Z$7$<$,$,$,",
 "$,$,$,$,$<$,$,$,$,$,#2#2$<$,$,$,$,$,#2#2####6V%4%4%4%4%4#%#%6V%4%4%4%4%4#&#&6V%4%4%4%4%4#(#(%7%7%7%7%7%7#*#*%7%7%7%7%7%7#,#,%9%9%9%9%9%9#.#.#6#6#6#6#6#6#0#0#6#6#6#6#6#6####6W6X6X6X6X6X#%#%%?6X6X6X6X6X",
 "#&#&6Y6Z6Z6Z6Z6Z#(#(7#6Z6Z6Z6Z6Z#*#*%H%I%I%I%I%I#,#,#6%H%H%H%H%H#.#.#2#6#6#6#6#6#0#0#2#6#6#6#6#6%Q%R7$%S7%%V7%%X#2#2#2#2#2#2#2#2#<#&7&7'7(%V7(%X#<#(7)7*7+7,7+%X#<#*#$&07*&27*&4#<#,#6#6%H&6%H7-#<#.#2#2",
 "#6&9#6&:#<#0#2#2#6&;#6&<#<#<7.7/&@70&B&C#7'C%Y&E&F71&H&I#<#<7273&L74&B&C#<#<75('&O76&Q&R#<#<#$#$&S7778&V#<#<#6#6#679&X7:#<#<#2#2#27;&Z&:#<#<#2#2#2&;'#&<#<#<7<'$'&'''(')#7'C7=$#'+'+','-#<#<7>&J'/'0'1')",
 "#<#<7?#A'37@'5'6#<#<#'#$#$'77A'9#<#<#A#6#6#6';7B#<#<#$#2#2#2&Z'=#<#<#6#2#2#2'#%9#<#<'>'>'?'@'A'B#77C$#$#$##P#P'C#<#<#%#%'D'E'F'G#<#<#Y#''H'I'J'K#<#<$%#A#$#$'W'M#<#<$'#$#6#6#67D#<#<'W#6#2#2#2'=#<#<#6#6",
 "#2#2#2%9#<#<#'#'7E'O'P###7#7$*$*7F#P#P#P#<#<#'#'7E'R'S'S#<#<$%$%':'2'T'U#<#<$'$'$'#$#$'V#<#<'W'W'W#6#6#6#<#<#6#6#6#2#2#2#<#<#6#6#6#2#2#2#<#<#A#A#A7G'Y'Z#7#7(#(#(#7H$##P#<#<#A#A#A7G($(%#<#<$'$'$'7I(&'T",
 "#<#<('&+&+&+'W#$#<#<'7'7'7'7#6#6#<#<#6#6#6#6#2#2#<#<#6#6#6#6#2#2$+7J(+(+(+(+(+(+$-7J(+(+(+(+(+(+(*7J(+(+(+(+(+(+-V(,(,(,(,(,(,(,3Z(,(,(,(,(,(,(,6Q(.(.(.(.(.(.(.6R#2#2#2#2#2#2#26S#2#2#2#2#2#2#2$+(17K(5",
 "(5(5(5(5$-7L7K(5(5(5(5(5(*7M(7(7(7(7(7(7-V(6(7(7(7(7(7(73Z(8(9(9(9(9(9(96Q$,(;(;(;(;(;(;6R#2#2#2#2#2#2#26S#2#2#2#2#2#2#2(?(@(@(H(H(H(H(H#2#2#2#2#2#2#2#2$<7N7O7P7P7P7P7P$<(N(O(P(P(P(P(P$<$7(S(S(S(S(S(S",
 "$<$,$,(;(;(;(;(;$<#2#2#2#2#2#2#2$<#2#2#2#2#2#2#2$<7Q7R)$)%7S7T)(7U7V)+)#),7W),)($<7X/8)0)17Y)1)($<$-$Q)4)47Z)4)7$<$.$7$F)88#)88$$<$/$,$,)<8%)<)?$<$7#2#2#2.L#2)A$<$,#2#2#2)B)B)C$<)D)D)E)F)G)H)I7U)J)K)D",
 ")D)*)L)M$<$-)/)N)O)P)Q)R$<$.$.%/)S)T8&)V$<$/$/$7)W)W)X8'$<$7$7$,$,*#*$*%$<$,$,#2#2#2*&)A$<#2#2#2#2#2*'*'$<$O$O$O8(*(*)**8)%%%%%%)K)K)/*+$<$.$.$.$U*,*-*.$<$Y$/$/$/%)%)*/$<%.$7$7$7*0*08*$<%+$,$,$,$,*2*3",
 "$<*2#2#2#2#2#2*5$<#2#2#2#2#2#2(.$<$/$/$/$/8+*6*70+%/%/%/%/8,)/)/$<$/$/$/$/8+*8*9$<%.%.)Z)Z)Z$/$/$<%+%+%+%+%+$7$7$<*2*2*2*2*2$,$,$<#2#2#2#2#2#2#2$<#2#2#2#2#2#2#2$<$7$7$7$7$78-*:0+*0*0*0*0*08.)K$<$7$7$7",
 "$7$78-*;$<%+%+%+%+%+8/%)$<*<*4*4*4*4*4*0$<*#*#*#*#*#*#$,$<#2#2#2#2#2#2#2$<#2#2#2#2#2#2#2####808181818181#%#%828181818181#&#&828181818181#(#(828181818181#*#*838484848484#,#,838484848484#.#.*E*E*E*E*E*E",
 "#0#0#2#2#2#2#2#2####858686868686#%#%858686868686#&#&878888888888#(#(898:8:8:8:8:#*#*0W8:8:8:8:8:#,#,*U*V*V*V*V*V#.#.#2*Y*Y*Y*Y*Y#0#0#2#2#2#2#2#2#<##&#8;8<8=8<++#<#%&#118>+.8>+0#2#2#2#2#2#2#2#2#<#(8?15",
 "8@+.8@+0#<#*8A8B8C8D8C+0#<#,8E8F8B+@8B+B#<#.#2#2*Y+D*Y8G#<#0#2#2#2+G#2+H#<#<8H8I+L8J+N+O#<#<&E+J+Q8K+S+T#78L+18M+W8N+T+T#<#<8O8P,#8Q+T+T#<#<8R8S,'8T,),*#<#<8E-38U8V8W,.#<#<#2#2#28X,0,0#<#<#2#2#28Y+H+H",
 "#<#<8Z9#,4,4,6,7#<#<9$9%,9,:,;,<#79&,=,?,@,A,B,<#<#<9'9(,E,F,G,<#<#<9),%,I9*,K,L#<#<9+-3-3,N9,,P#<#<#$#2#2#2,Q9-#<#<#6#2#2#2+H,S#<#<,T,U,V,V,W,X#<#<,Y,Y,Z-#-#-$#79.-&,?,?,>,>#7#<#<-'-'-(-)-*-+#<#<9/--",
 "-.-.-/-0#<#<9091-3-392-5#<#<'W#6#2#2#293#<#<-D#2#2#2#2,S#<#<-8-894-9-:-;#<#<#A#A95-<-=#%#7#7(#(#96,>,>,>#<#<#A#A95-?-@#(#<#<$'$'97,H-A-B#<#<'W'W98-3-3-C#<#<-D-D-D#2#2#2#<#<#2#2#2#2#2#2#<#<-F-F-F99-G-H",
 "#<#<#$#$#$#B-I-J#7#7-F-F-F99,?,>#<#<#$#$#$#B-K-L#<#<'W'W'W9:-M-N#<#<-O-7-7-7-P-Q#<#<-R-R-R-R#2#2#<#<#2#2#2#2#2#2$+9;-X-X-X-X-X-X$-9;-X-X-X-X-X-X(*9;-X-X-X-X-X-X-V9;-X-X-X-X-X-X3Z.$.$.$.$.$.$.$6Q.$.$.$",
 ".$.$.$.$6R#2#2#2#2#2#2#26S#2#2#2#2#2#2#2$+9<9=9>9>9>9>9>$-9?9=9>9>9>9>9>(*9@9A9>9>9>9>9>-V.+9B9C9C9C9C9C3Z9D9B9C9C9C9C9C6Q(;.0.0.0.0.0.06R#2#2#2#2#2#2#26S#2#2#2#2#2#2#2$<$:.2.3.3.3.3.3$<(G9E9F9F9F9F9F",
 "#2#2#2#2#2#2#2#2$<.?4D9G9G9G9G9G$<.C.D.E.E.E.E.E$<$,$;$;$;$;$;$;$<#2#2#2#2#2#2#2$<#2#2#2#2#2#2#2$<9H9I9J9J.P9J.R$<9K)#.T.U9L.U.X9M9N9O/$/%9P/%/($<9Q9R/+/,9S/,/($<9T9U9V9V9W9V/3$<$/$,)<$;9X$;6L$<$7#2#2",
 "#29Y#2/7$<$,#2#2#2*'#2.$$<9Z9Z/;/;/;:#/=$</>/>$D/?/?/@/A:$/B/C:%/E/F/G/H$</I/J/K/L/L/M/N$<:&:&01:'/Q:(/S$<$7$7$,*#*#/U/U$<$,$,#2#2#2/7/7$<#2#2#2#2#2.$.$$</X/X/X/Y/Y/Y/Z$<%/%/%/:)0%0&0'**0$0$0$0)0)0*0+",
 "$<$/$/$/:*0-0.0/$<)Z$7$7:+010102$<%+$,$,$,*2*2:,$<*2#2#2#2#2#204$<#2#2#2#2#2#2.0$<*<*<*<*<:-0506$<$7$7$7$7%#07080+*0*0*0*0:.0*0*$<$7$7$7$7%#090:$<%+%+$Z$Z$Z0;0<$<*2*2*2*2*2$,$,$<#2#2#2#2#2#2#2$<#2#2#2",
 "#2#2#2#2$<*2*2*2*2*2:/0=$<$,$,$,$,$,%$0>0+*2*2*2*2*2:/0)$<$,$,$,$,$,%$0?$<*2*2*2*2*2:/0@$<*#)<)<)<)<)<*2$<#2#2#2#2#2#2#2$<#2#2#2#2#2#2#2####:0:1:1:1:1:1#%#%:0:1:1:1:1:1#&#&:2:3:3:3:3:3#(#(:2:3:3:3:3:3",
 "#*#*:2:3:3:3:3:3#,#,:4:5:5:5:5:5#.#.:4:5:5:5:5:5#0#00K0K0K0K0K0K####0M0N0N0N0N0N#%#%:6:7:7:7:7:7#&#&:8:7:7:7:7:7#(#(89:9:9:9:9:9#*#*:::;:;:;:;:;#,#,:<:;:;:;:;:;#.#.1$1%1%1%1%1%#0#0:=1(1(1(1(1(#<##:>:>",
 "0Q1-0Q1/#<#%+&:?:@:A:@++#<#&:B15:C17:C++#2#2#2#2#2#2#2#2#<#*:D:E:F17:F++#<#,2.:G:H:I:H++#<#.:J:J:K1F:K1H#<#0:=1(1(1J1(25#<#<:L:?1N:M:N1Q#<#<:O3L1T:P1V1W#<#<:Q:R+W:S2#2$#7:T19:U2&:V2#2$#<#<:W:X2*:Y2#2$",
 "#<#<:Z;#2.;$201W#<#<;%;%21;&;'24#<#<:=1(1(;(2525#<#<;):L1M1M;*28#<#<;+;,2;;-2=2>#<#<;.;/2@2@2A,<#7;02B2D19192E,<#<#<;1;22H2I2A,<#<#<;3;42K;52M2N#<#<;6;%2121;72Q#<#<-31(1(1(25;8#<#<;9:L1M1M1M28#<#<;:2W",
 "2X2Y2Z3##<#<3$3$3%3&3'3(#7;;2D2D2D2C2C#7#<#<3*3*3+3,3-3.#<#<;<30312J323##<#<;=;>21212136#<#<921(1(1(1(;8#<#<38381M1M1M39#<#<3:3:;?2Y3<-:#<#<3=3=;@3>3?#&#7#73A3A;A2C2C2C#<#<3=3=;@3B3C#*#<#<3D3D;B2J3F3G",
 "#<#<3H3H;C21213I#<#<:=1(1(1(1(1(#<#<3K3K3K;D1M3L#<#<-D-D-D;E3M3N#<#<#6#6#6;F3O3P#7#7-D-D-D;E2D2C#<#<#6#6#6;F3Q3R#<#<-D-D-D;E3S3T#<#<-R3K3K8U213U#<#<#2#2#21(1(1($+;G5>5>5>5>5>5>$-;G5>5>5>5>5>5>(*;H5>5>",
 "5>5>5>5>-V;H5>5>5>5>5>5>3Z;H5>5>5>5>5>5>6Q;I#2#2#2#2#2#26R;I#2#2#2#2#2#26S#2#2#2#2#2#2#2$+;J4+4+4+4+4+4+$-(6;K4+4+4+4+4+(*40;K4+4+4+4+4+-V.+;L;M;M;M;M;M3Z42;N;O;O;O;O;O6Q;P;N;O;O;O;O;O6R4P474747474747",
 "6S#2#2#2#2#2#2#2$<(8(8(9(9(9(9(9$<(O4<4=4=4=4=4=$<.;.;;Q;Q;Q;Q;Q#2#2#2#2#2#2#2#2$<4G4G;R;R;R;R;R$<4K4L4M4M4M4M4M$<;S;S4P4P4P4P4P$<#2#2#2#2#2#2#2$<;T044U4U4V4U5A$<;U(O(O(P;V(P5$$<;W;X/$5';Y5'.X;Z<#.?<$",
 "5.<%5..X$<<&<'5354<(54.X$<<)<*4K58<+585;$<:+;S4P4P<,4P6*$<$,#2#2#25>#2(.$<04044U4U4U5A5A$<<-<-<.5D5D</5F$<5G5H5I5J5K5L5M<05N5O5Q5P5Q5R5S$<5T5U5V5W5X5Y5M$<<1<1<26$6%<36'$<<4<44P4P4P6*6*$<#2#2#2#2#2(.(.",
 "$<04044U4U4U4U<5$<<66-6-6.6.6.6/$<616161<7636465<86868686767690+$<6;6;6;<96=6>6?$<<:6A6A6J6#6#6B$<<;;S4P4P4P4P<<$<#2#2#2#2#2#2(;$<$;$;$;$;4U4U4U$<*#*#*#*#<=6.6E$<$,$,$,$,<>6F6G0+*2*2*2*2<?6969$<$,$,$,",
 "$,<>6H6I$<*2*2*#*#<@6J6K$<#2#2#2#24P4P4P$<#2#2#2#2#2#2#2$<#2#2#2#2#2.04U$<#2#2#2#2#2$;6L$<#2#2#2#2#2$;6M0+#2#2#2#2#2$;67$<#2#2#2#2#2$;6N$<#2#2#2#2#2$;6O$<#2#2#2#2#2#24P$<#2#2#2#2#2#2#2<A<A<B<C<C<C<C<C",
 "<D<D<B<C<C<C<C<C<E<E<B<C<C<C<C<C<F<F<B<C<C<C<C<C<G<G<B<C<C<C<C<C<H<H<B<C<C<C<C<C<I<I<B<C<C<C<C<C<J<J<B<C<C<C<C<C<A<A<A<C<C<C<C<C<D<D<D<C<C<C<C<C<E<E<E<C<C<C<C<C<F<F<F<C<C<C<C<C<G<G<G<C<C<C<C<C<H<H<H<C",
 "<C<C<C<C<I<I<I<C<C<C<C<C<J<J<J<C<C<C<C<C<B<A<A<K<C<C<C<C<B<D<D<L<C<C<C<C<B<E<E<M<C<C<C<C<B<F<F<C<C<C<C<C<B<G<G<N<C<C<C<C<B<H<H<O<C<C<C<C<B<I<I#2<C<C<C<C<B<J<J<P<C<C<C<C#2#2#2#2#2#2#2#2<B<B<D<Q<R<C<C<C",
 "<B<B<E<S<T<C<C<C<B<B<F<C<C<C<C<C<B<B<G<N<N<C<C<C<B<B<H<O<O<C<C<C<B<B<I#2#2<C<C<C<B<B<J<P<P<C<C<C#<#<#<###%$$$%$%<B<B<B<D<U<Q<T<T<B<B<B<S<S<V<T<T<B<B<B<C<C<C<T<T<B<B<B<N<N<N<C<C<B<B<B<O<O<O<C<C<B<B<B#2",
 "#2#2<C<C<B<B<B<P<P<P<C<C#<#<#<#G#%#%#%#%<B<B<B<W<D<D<X<X<B<B<B<A<S<S<S<X<B<B<B<D<C<C<C<V<B<B<B<S<N<N<N<C<B<B<B<C<O<O<O<C<B<B<B<C#2#2#2<C<B<B<B<C<P<P<P<C#<#<#<###%#%#%#%<B<B<B<A<A<D<D<D<B<B<B<Y<D<S<S<S",
 "<B<B<B<X<S<C<C<C<B<B<B<V<C<N<N<N<B<B<B<C<C<O<O<O<B<B<B<C<C#2#2#2<B<B<B<C<C<P<P<P#<#<#<#%#%#%#%#%<B<B<B<D<D<D<D<D<B<B<B<X<X<X<S<S<B<B<B<V<V<V<C<C<B<B<B<C<C<C<N<N<B<B<B<C<C<C<O<O<B<B<B<C<C<C#2#2<B<B<B<C",
 "<C<C<P<P<Z<Z=#=#=#=#=#=#=$=$=#=#=#=#=#=#=%=%=#=#=#=#=#=#=&=&=#=#=#=#=#=#='='=#=#=#=#=#=#=(=(=#=#=#=#=#=#=)=)=#=#=#=#=#=#=*=*=#=#=#=#=#=#<Z<Z=#=#=#=#=#=#=$=$=#=#=#=#=#=#=%=%=#=#=#=#=#=#=&=&=#=#=#=#=#=#",
 "='='=#=#=#=#=#=#=(=(=+=#=#=#=#=#=)=)#2=#=#=#=#=#=*=*#2=#=#=#=#=#=,<Z=-=#=#=#=#=#=,=$=.=#=#=#=#=#=,=%=/=#=#=#=#=#=,=&=0=#=#=#=#=#=,='=#=#=#=#=#=#=,=(=+=+=#=#=#=#=,=)#2#2=#=#=#=#=,=*#2#2=#=#=#=##2#2#2#2",
 "#2#2#2#2=,=,=1=2=#=#=#=#=,=,=3=4=#=#=#=#=,=,=0=0=#=#=#=#=,=,=#=#=#=#=#=#=,=,=+=+=+=#=#=#=,=,#2#2#2=#=#=#=,=,#2#2#2=#=#=#$<$<$<$.%'%.%.%.=,=,=,=5=1=6=6=6=,=,<Z=3=7=6=6=6=,=,=$=0=0=6=6=6=,=,=3=#=#=#=#=#",
 "=,=,=0=+=+=+=#=#=,=,=##2#2#2=#=#=,=,=##2#2#2=#=#$<$<$+$.$.$.$.$.=,=,<Z<Z=$=8=9=9=,=,=$=$=3=3=9=9=,=,=3=3=0=0=:=:=,=,=0=0=#=#=#=#=,=,=#=#=+=+=+=#=,=,=#=##2#2#2=#=,=,=#=##2#2#2=#$<$<$-$.$.$.$.$.=,=,=$=$",
 "=$=$=$=$=,=,=;=3=3=3=3=3=,=,=9=0=0=0=0=0=,=,=:=#=#=#=#=#=,=,=#=#=#=+=+=+=,=,=#=#=##2#2#2=,=,=#=#=##2#2#2$<$<$.$.$.$.$.$.=,=,=3=3=3=3=3=$=,=,=9=9=9=9=9=3=,=,=:=:=:=:=:=0=,=,=#=#=#=#=#=#=,=,=#=#=#=#=+=+",
 "=,=,=#=#=#=##2#2=,=,=#=#=#=##2#2<A<A<B=<=<=<=<=<<D<D<B=<=<=<=<=<<E<E<B=<=<=<=<=<<F<F<B=<=<=<=<=<<G<G<B<N<N<N<N<N<H<H<B<N<N<N<N<N<I<I<B<N<N<N<N<N<J<J<B<N<N<N<N<N<A<A<A===>=>=>=><D<D<D===>=>=>=><E<E<E==",
 "=>=>=>=><F<F<F=?=?=?=?=?<G<G<G=?=?=?=?=?<H<H<H<N<N<N<N<N<I<I<I<N<N<N<N<N<J<J<J<N<N<N<N<N=@=A=A=B=C=C=C=C<B<D<D=D=C=C=C=C<B<E<E=E=F=F=F=F<B<F<F=G=F=F=F=F<B<G<G<N=H=H=H=H<B<H<H<O<N<N<N<N<B<I<I#2<N<N<N<N",
 "<B<J<J#2<N<N<N<N<B<B<A=I=J=K=L=K#2#2#2#2#2#2#2#2<B<B<E=M=N=O=L=O<B<B<F=P=Q=R=S=R<B<B<G<N<N=T=U=T<B<B<H<O<O<N=V<N<B<B<I#2#2<N=<<N<B<B<J#2#2<N<N<N<B<B<B=W=X=Y=Z>##<#<>$#%$)#H>%>&<B<B<B>'>(>)>*>#<B<B<B=P",
 "<C>+>,>-<B<B<B<N<N<N>.>/<B<B<B<O<O<O>0>1<B<B<B#2#2#2=<>2<B<B<B#2#2#2<N<N<B<B<B>3>4>5>6>7#<#<>$>8#%#%#%>9<B<B<B>:<S>;><>=<B<B<B>><C>?>@>A<B<B<B<S<N<N<N>B<B<B<B<C<O<O<O>1<B<B<B<N#2#2#2>2<B<B<B<N#2#2#2<N",
 "<B<B<B<D<D>C<A<A#<#<#<#%#%#%#%#%<B<B<B<D<D>D>D<E<B<B<B<X<S>?>@>E<B<B<B<V<C<N<N<N<B<B<B>F<N<O<O<O<B<B<B<N<N#2#2#2<B<B<B<N<N#2#2#2<B<B<B<S<S>G>H=A#<#<#<#'#'$)#%#%<B<B<B<S<S>G>;>;<B<B<B<V<V<V>@>@<B<B<B>F",
 ">F>F<N<N<B<B<B<N<N<N<O<O<B<B<B<N<N<N#2#2<B<B<B<N<N<N#2#2<Z<Z>I>I>I>I>I>I=$=$>I>I>I>I>I>I=%=%>I>I>I>I>I>I=&=&>I>I>I>I>I>I='='=+=+=+=+=+=+=(=(=+=+=+=+=+=+=)=)=+=+=+=+=+=+=*=*=+=+=+=+=+=+<Z<Z>J>K>K>K>K>K",
 "=$=$>J>K>K>K>K>K=%=%>J>K>K>K>K>K=&=&>L>L>L>L>L>L='='>L>L>L>L>L>L=(=(=+=+=+=+=+=+=)=)#2=+=+=+=+=+=*=*#2=+=+=+=+=+>M>N>O>P>Q>Q>Q>Q=,=$>R>P>Q>Q>Q>Q=,=%>S>T>T>T>T>T=,=&>U>T>T>T>T>T=,='=#>V>V>V>V>V=,=(=+=+",
 "=+=+=+=+=,=)#2#2=+=+=+=+=,=*#2#2=+=+=+=+=,=,>W>X>Y>Y>Y>Y#2#2#2#2#2#2#2#2=,=,>Z?#?$?$?$?$=,=,=0?%>U>U>U>U=,=,=#=#?&?&?&?&=,=,=+=+=+=+=+=+=,=,#2#2#2=+=+=+=,=,#2#2#2=+=+=+=,=,?'?(?)?*?+?,$<?-?.%0?/?/?0?/",
 "=,=,?1?2?3?4?5?4=,=,=$=0?6?%?7?%=,=,=3=#=#?8?9?8=,=,=0=+=+=+?:=+=,=,=##2#2#2>I>I=,=,=+#2#2#2=+=+=,=,?;?;?;?<?=?>$<?-$X$X$X$-$-??=,=,=$=$=3?@?A?B=,=,=3=3=0=0=:?C=,=,=0=0=#=#?D?E=,=,=#=#=+=+=+?F=,=,=+=+",
 "#2#2#2?G=,=,=+=+#2#2#2=+=,=,=3=3=3?H?I<Z$<$<$.$.$.$-$-$-=,=,=3=3=3=3?J?J=,=,=9=0=0=0=0=0=,=,=:=#=#=#=#=#=,=,?D=+=+=+=+=+=,=,=+=+=+#2#2#2=,=,=+=+=+#2#2#2=,=,=0=0=0=0?K?L$<$<$/$/$/$/%-$-=,=,=0=0=0=0?K?M",
 "=,=,=:=:=:=:=:=0=,=,?D?D?D?D?D=#=,=,=+=+=+=+=+=+=,=,=+=+=+=+#2#2=,=,=+=+=+=+#2#2<A<A<B?N?N?N?N?N<D<D<B?N?N?N?N?N<E<E<B?N?N?N?N?N<F<F<B?N?N?N?N?N<G<G<B?N?N?N?N?N<H<H<B<O<O<O<O<O<I<I<B<O<O<O<O<O<J<J<B<O",
 "<O<O<O<O<A<A<A?O?P?P?P?P<D<D<D?Q?P?P?P?P<E<E<E?Q?P?P?P?P<F<F<F?Q?P?P?P?P<G<G<G?R?S?S?S?S<H<H<H?R?S?S?S?S<I<I<I<O<O<O<O<O<J<J<J<O<O<O<O<O<B<A<A?T?U?U?U?U<B<D<D?T?U?U?U?U<B<E<E?V?W?W?W?W<B<F<F?X?Y?Y?Y?Y",
 "<B<G<G?Z?Y?Y?Y?Y<B<H<H@#@$@$@$@$<B<I<I#2<O<O<O<O<B<J<J#2<O<O<O<O<B<B<A@%@&@'@(@'<B<B<D@)@*@+@,@+#2#2#2#2#2#2#2#2<B<B<F@-@.@/@,@/<B<B<G@0@1@2@3@4<B<B<H@5@5@6@7@6<B<B<I#2#2<O@8<O<B<B<J#2#2<O?N<O<B<B<B@9",
 "@:@;@<@=<B<B<B@>@:@9@?@@#<#<@A#&@B72@C@D<B<B<B@E@F@G@H@@<B<B<B@I@J@K@L@M<B<B<B@5@5@5@N@O<B<B<B#2#2#2@P@Q<B<B<B#2#2#2?N@R<B<B<B@S@T@U@V@W<B<B<B@X@Y@ZA#A$#<#<A%A&#&#&#&#<<B<B<BA'=PA(A)A*<B<B<BA+@J@IA,A-",
 "<B<B<B>@@5@5@5A.<B<B<B<N#2#2#2@Q<B<B<B<O#2#2#2@R<B<B<BA/@T@U@VA0<B<B<B<E<EA1<D<D#<#<#<#&#&#&#&#&<B<B<B<E<EA2<F<F<B<B<B><A3@IA,A4<B<B<BA5A6@5@5A7<B<B<BA8<O#2#2#2<B<B<B<O<O#2#2#2<B<B<BA9A9A:A;@Z<B<B<B<C",
 "<CA<A=<U#<#<#<#A#A@B#&#&<B<B<B<C<CA<A>A(<B<B<B>F>FA5A?A@<B<B<BA8A8AA@5A7<B<B<B<O<O<O#2#2<B<B<B<O<O<O#2#2<Z<Z(.(.(.(.(.(.=$=$(.(.(.(.(.(.=%=%(.(.(.(.(.(.=&=&(.(.(.(.(.(.='='(.(.(.(.(.(.=(=(#2#2#2#2#2#2",
 "=)=)#2#2#2#2#2#2=*=*#2#2#2#2#2#2<Z<Z4-(9(9(9(9(9=$=$4-(9(9(9(9(9=%=%4-(9(9(9(9(9=&=&4-(9(9(9(9(9='='(;(;(;(;(;(;=(=((;(;(;(;(;(;=)=)#2#2#2#2#2#2=*=*#2#2#2#2#2#2=,<Z$E9JABABABAB=,=$)#9JABABABAB=,=%;XAC",
 "ABABABAB=,=&9RAD)8)8)8)8=,='AEAD)8)8)8)8=,=(=+)<)<)<)<)<=,=)#2#2#2#2#2#2=,=*#2#2#2#2#2#2=,=,AF$D9Z9Z9Z9Z=,=,AG)D9Z9Z9Z9Z#2#2#2#2#2#2#2#2=,=,AH67AIAIAIAI=,=,AJAK9U9U9U9U=,=,=+=+*#*#*#*#=,=,#2#2#2#2#2#2",
 "=,=,#2#2#2#2#2#2=,=,AL%%)N)NAM)N=,=,AN)/)KAOAPAO$<AQARAS0*ATAUAT=,=,AV6:AHAWAXAY=,=,?JAJAZ6<B#6<=,=,=0=+=+*2B$*2=,=,=##2#2#2B%#2=,=,=+#2#2#2(.(.=,=,%*%*%*%*%*B&=,=,B'B'$.%0%0B($<B)B*B*B*(*(*$<=,=,B+B+",
 "B,B-B.B/=,=,B0B0AJAJB1B2=,=,=#=#=+=+$,B3=,=,=+=+#2#2#2B4=,=,#2#2#2#2#2$;=,=,%.%.%.%*%*$Y=,=,=0=0=0B5B6=$$<$<$/$/$/(*(*(*=,=,=0=0=0B0B7=&=,=,=:=#=#AJAJB8=,=,?D=+=+=+=+=+=,=,$,#2#2#2#2#2=,=,#2#2#2#2#2#2",
 "=,=,$7$7$7$7%#8+=,=,=#=#=#=#=6B9$<$<$7$7$7$7%.(*=,=,=#=#=#=#=6B:=,=,?D?D?D?D?DB;=,=,$,$,$,$,$,=+=,=,#2#2#2#2#2#2=,=,#2#2#2#2#2#2<A<A<BB<B<B<B<B<<D<D<BB<B<B<B<B<<E<E<BB<B<B<B<B<<F<F<BB<B<B<B<B<<G<G<BB<",
 "B<B<B<B<<H<H<BB<B<B<B<B<<I<I<B#2#2#2#2#2<J<J<B#2#2#2#2#2<A<A<AB=B>B>B>B><D<D<DB=B>B>B>B><E<E<EB?B@B@B@B@<F<F<FB?B@B@B@B@<G<G<GB?B@B@B@B@<H<H<HBABBBBBBBB<I<I<IBABBBBBBBB<J<J<JBCBCBCBCBC<B<A<A3L3L3L3L3L",
 "<B<D<D+JBDBDBDBD<B<E<E1YBDBDBDBD<B<F<F2&:U:U:U:U<B<G<G2)BEBEBEBE<B<H<HBFBEBEBEBE<B<I<I3U1?1?1?1?<B<J<JBGBGBGBGBG<B<B<A;,BHBHBIBH<B<B<D9%;,2@BJ,A<B<B<EBKBLBM2EBM#2#2#2#2#2#2#2#2<B<B<GBNBOBP2EBP<B<B<HBQ",
 "BR2IBSBT<B<B<IBUBVBWBXBW<B<B<JBGBGBGBYBG<B<B<BBZBZBZC#C$<B<B<BC%(##RC&3(<B<B<BC'C(-&C)#7#<#<C*#(C+2C3@#7<B<B<BC,C-C.C/#7<B<B<BC0C1C2C33.<B<B<BBUBUBUC4C5<B<B<BBGBGBGC6C7<B<B<BC8BZBZBZC$<B<B<BC9$'#L$%C:",
 "<B<B<BC;C<C=C>A%#<#<C?C@#(#(#(#<<B<B<BCAA@CBCCCD<B<B<BCECFCGCHCI<B<B<BCJBUBUBUCK<B<B<B@#BGBGBGC7<B<B<B2WBZBZBZ-8<B<B<BCLCM#L$%#Y<B<B<B<F<FCN<E<E#<#<#<#(#(#(#(#(<B<B<B<F<FCO<G<G<B<B<BA)A,CGCHCP<B<B<BCQ",
 "CRBUBUCS<B<B<B-QBGBGBGBG<B<B<B-O-OBZBZ-8<B<B<B3=3=CT#Z#'<B<B<BCUCUCVCWCX#<#<#<3=3=C+#(#(<B<B<BCUCUCVCYCZ<B<B<BD#D#D$D%D&<B<B<BD'D';4BUCS<B<B<BBGBGBGBGBG<Z<Z#2#2#2#2#2#2=$=$#2#2#2#2#2#2=%=%#2#2#2#2#2#2",
 "=&=&#2#2#2#2#2#2='='#2#2#2#2#2#2=(=(#2#2#2#2#2#2=)=)#2#2#2#2#2#2=*=*#2#2#2#2#2#2<Z<Z(8(;(;(;(;(;=$=$(8(;(;(;(;(;=%=%9D(;(;(;(;(;=&=&9D(;(;(;(;(;='='9D(;(;(;(;(;=(=(;S#2#2#2#2#2=)=);S#2#2#2#2#2=*=*#2#2",
 "#2#2#2#2=,<Z(S(S(S(S(S(S=,=$)4D()8)8)8)8=,=%;XD()8)8)8)8=,=&5-.?D)D)D)D)=,='<'4KD*D*D*D*=,=(D+4KD*D*D*D*=,=)D,D,D,D,D,D,=,=*#2#2#2#2#2#2=,=,6-$F$F$F$F$F=,=,)S6E6E6E6E6E=,=,D-/DD.D.D.D.#2#2#2#2#2#2#2#2",
 "=,=,D/D0D1D1D1D1=,=,D2D3D+D+D+D+=,=,D4D4D4D4D4D4=,=,#2#2#2#2#2#2=,=,D56-6-6-D66-=,=,D70$$Q$QD8$Q=,=,D90#D:D:D;AT$<D<D=D>6969D?69=,=,D@DADBDBDCDD=,=,DEDFDGDHDIDH=,=,B;D4D4D4DJD4=,=,=+#2#2#2(;#2=,=,6-6-",
 "6-6-6-<6=,=,DKDK%1%1%1DL=,=,DMDMDNDODPDQ$<DRDSDSDS-V-V$<=,=,DTDTDUDVDWDX=,=,DYDYDFDFDZE#=,=,E$E$D4D4D4E%=,=,#2#2#2#2#2)<=,=,6-6-6-6-6-6-=,=,E&%+%+%1%1%.=,=,E'E'E'E(E)=%$<$<-Y-Y-Y-V-V-V=,=,E'E'E'E*E+='",
 "=,=,E,E-E-DFDFE.=,=,6AD4D4D4D4D4=,=,#2#2#2#2#2#2=,=,*#*#*#*#6-6-=,=,$,$,$,$,$J%#=,=,=+=+=+=+E/E0$<$<$,$,$,$,E1-V=,=,=+=+=+=+E/E2=,=,$,$,$,$,6AE3=,=,#2#2#2#2D4D4=,=,#2#2#2#2#2#2E4E4E5E5E6E6E6E6E7E7E5E5",
 "E6E6E6E6E8E8E5E5E6E6E6E6E9E9E5E5E6E6E6E6E:E:E5E5E6E6E6E6E;E;E5E5E6E6E6E6E<E<E5E5E6E6E6E6E=E=E5E5E6E6E6E6E4E4E4E5E6E6E6E6E7E7E7E5E6E6E6E6E8E8E8E5E6E6E6E6E9E9E9E5E6E6E6E6E:E:E:E5E6E6E6E6E;E;E;E5E6E6E6E6",
 "E<E<E<E5E6E6E6E6E=E=E=E5E6E6E6E6E5E4E4E4E6E6E6E6E5E7E7E7E6E6E6E6E5E8E8E8E6E6E6E6E5E9E9E9E6E6E6E6E5E:E:E:E6E6E6E6E5E;E;E;E6E6E6E6E5E<E<E<E6E6E6E6E5E=E=E=E6E6E6E6E5E5E4E4E>E6E6E6E5E5E7E7E>E6E6E6E5E5E8E8",
 "E6E6E6E6E5E5E9E9E?E6E6E6E5E5E:E:E@E6E6E6E5E5E;E;EAE6E6E6E5E5E<E<EBE6E6E6E5E5E=E=ECE6E6E6#2#2#2#2#2#2#2#2E5E5E5E7E7EDE6E6E5E5E5E8E6E6E6E6E5E5E5E9E?E?E6E6E5E5E5E:E@E@E6E6E5E5E5E;EAEAE6E6E5E5E5E<EBEBE6E6",
 "E5E5E5E=ECECE6E6<B<B<B<B<A<D<D<DE5E5E5E5E7E7E7E7E5E5E5E5E6E6E6E7E5E5E5E5E?E?E?E6E5E5E5E5E@E@E@E6E5E5E5E5EAEAEAE6E5E5E5E5EBEBEBE6E5E5E5E5ECECECE6<B<B<B<B<W<D<D<DE5E5E5E5EEE7E7E7E5E5E5E5E4E6E6E6E5E5E5E5",
 "E7E?E?E?E5E5E5E5E6E@E@E@E5E5E5E5E6EAEAEAE5E5E5E5E6EBEBEBE5E5E5E5E6ECECEC<B<B<B<B<A<D<D<DE5E5E5E5E4E4E7E7E5E5E5E5EFE7E6E6E5E5E5E5EDE6E?E?E5E5E5E5E6E6E@E@E5E5E5E5E6E6EAEAE5E5E5E5E6E6EBEBE5E5E5E5E6E6ECEC",
 "EGEGEHEIEIEIEIEIEJEJEHEIEIEIEIEIEKEKEHEIEIEIEIEIELELEHEIEIEIEIEIEMEMEHEIEIEIEIEIENENEHEIEIEIEIEIEOEOEHEIEIEIEIEIEPEPEHEIEIEIEIEIEGEGEGEIEIEIEIEIEJEJEJEIEIEIEIEIEKEKEKEIEIEIEIEIELELELEIEIEIEIEIEMEMEMEI",
 "EIEIEIEIENENENEIEIEIEIEIEOEOEOEIEIEIEIEIEPEPEPEIEIEIEIEIEHEGEGEIEIEIEIEIEHEJEJEIEIEIEIEIEHEKEKEIEIEIEIEIEHELELEIEIEIEIEIEHEMEMEQEIEIEIEIEHENENEREIEIEIEIEHEOEO#2EIEIEIEIEHEPEPESEIEIEIEIEHEHEGETEIEIEIEI",
 "EHEHEJEUEIEIEIEIEHEHEKEVEIEIEIEIEHEHELEIEIEIEIEIEHEHEMEQEQEIEIEIEHEHENEREREIEIEIEHEHEO#2#2EIEIEIEHEHEPESESEIEIEI#2#2#2#2#2#2#2#2EHEHEHEJEWEIEIEIEHEHEHEVEVEIEIEIEHEHEHEIEIEIEIEIEHEHEHEQEQEQEIEIEHEHEHER",
 "EREREIEIEHEHEH#2#2#2EIEIEHEHEHESESESEIEI=,=,=,=,=3=3=3=3EHEHEHEHEJEJEVEVEHEHEHEGEVEVEVEVEHEHEHEJEIEIEIEIEHEHEHEVEQEQEQEIEHEHEHEIEREREREIEHEHEHEI#2#2#2EIEHEHEHEIESESESEI=,=,=,<Z=3=3=3=3EHEHEHEGEGEJEJEJ",
 "EHEHEHEJEJEVEVEVEHEHEHEVEVEIEIEIEHEHEHEIEIEQEQEQEHEHEHEIEIEREREREHEHEHEIEI#2#2#2EHEHEHEIEIESESES=,=,=,=$=3=3=3=3EHEHEHEJEJEJEJEJEHEHEHEXEVEVEVEVEHEHEHEYEIEIEIEIEHEHEHEIEIEIEQEQEHEHEHEIEIEIEREREHEHEHEI",
 "EIEI#2#2EHEHEHEIEIEIESESE4E4E5E5E?E?E?E?E7E7E5E5E?E?E?E?E8E8E5E5E?E?E?E?E9E9E5E5E?E?E?E?E:E:E5E5E?E?E?E?E;E;E5E5E?E?E?E?E<E<E5E5E?E?E?E?E=E=E5E5E?E?E?E?E4E4E4E5E?E?E?E?E7E7E7E5E?E?E?E?E8E8E8E5E?E?E?E?",
 "E9E9E9E5E?E?E?E?E:E:E:E5E?E?E?E?E;E;E;E5E?E?E?E?E<E<E<E5E?E?E?E?E=E=E=E5E?E?E?E?EZEFE4E4F#F$F$F$E5E7E7E7F#F$F$F$E5E8E8E8F#F$F$F$E5E9E9E9E?E?E?E?E5E:E:E:E?E?E?E?E5E;E;E;E?E?E?E?E5E<E<E<E?E?E?E?E5E=E=E=",
 "E?E?E?E?E5E5E4E4F%F&F&F&E5E5E7E7F'F&F&F&E5E5E8E8F(F)F)F)E5E5E9E9F*F)F)F)E5E5E:E:E@E?F+F+E5E5E;E;EAE?E?E?E5E5E<E<#2E?E?E?E5E5E=E=F,E?E?E?E5E5E5E4F-F.F/F0#2#2#2#2#2#2#2#2E5E5E5E8F1F2F3F0E5E5E5E9F*E?F4F5",
 "E5E5E5E:E@E@F+F&E5E5E5E;EAEAE?F$E5E5E5E<#2#2E?E?E5E5E5E=F,F,E?E?E5E5E5E5F6F7F6F8<B<B<BF9<D<D<DF9E5E5E5E5F1E6F:F;E5E5E5E5F*E?F<F=E5E5E5E5E@E@E@F&E5E5E5E5EAEAEAF$E5E5E5E5#2#2#2E?E5E5E5E5F,F,F,E?E5E5E5E5",
 "F>E7E4E4<B<B<B<BF?<D<D<DE5E5E5E5F>E6E8F@E5E5E5E5FAE?F<FBE5E5E5E5E6E@E@E@E5E5E5E5E?EAEAEAE5E5E5E5E?#2#2#2E5E5E5E5E?F,F,F,E5E5E5E5E7E7EFE4<B<B<B<B<D<D<D<DE5E5E5E5E7E7F:F1E5E5E5E5EDE6FCF*E5E5E5E5F2E?E@E@",
 "E5E5E5E5E?E?EAEAE5E5E5E5E?E?#2#2E5E5E5E5E?E?F,F,EGEGEHEQEQEQEQEQEJEJEHEQEQEQEQEQEKEKEHEQEQEQEQEQELELEHEQEQEQEQEQEMEMEHEQEQEQEQEQENENEHEQEQEQEQEQEOEOEHEQEQEQEQEQEPEPEHEQEQEQEQEQEGEGEGEQEQEQEQEQEJEJEJEQ",
 "EQEQEQEQEKEKEKEQEQEQEQEQELELELEQEQEQEQEQEMEMEMEQEQEQEQEQENENENEQEQEQEQEQEOEOEOEQEQEQEQEQEPEPEPEQEQEQEQEQFDFEFEFFFGFGFGFGEHEJEJFFFGFGFGFGEHEKEKFFFGFGFGFGEHELELEQEQEQEQEQEHEMEMEQEQEQEQEQEHENENEREQEQEQEQ",
 "EHEOEO#2EQEQEQEQEHEPEP#2EQEQEQEQEHEHEGFHFIFJFJFJEHEHEJFKFIFJFJFJEHEHEKFLFMFMFMFMEHEHELEIFMFMFMFMEHEHEMEQEQEQEQFNEHEHENEREREQEQEQEHEHEO#2#2EQEQEQEHEHEP#2#2EQEQEQEHEHEHFOFOFPFPFP#2#2#2#2#2#2#2#2EHEHEHFQ",
 "FRFSFSFSEHEHEHEIEIFMFTFTEHEHEHEQEQEQFNFNEHEHEHEREREREQEQEHEHEH#2#2#2EQEQEHEHEH#2#2#2EQEQEHEHEHFUFVFVFWFX=,=,FYFZ=$=$=$FZEHEHEHG#EKG$G%G&EHEHEHEJEIEIEIG'EHEHEHEVEQEQEQFJEHEHEHEIERERERFGEHEHEHEQ#2#2#2EQ",
 "EHEHEHEQ#2#2#2EQEHEHEHEJEJEJEGEG=,=,=,=$=$=$=$=$EHEHEHEJEJEVG(EKEHEHEHEVEVEIEIEIEHEHEHEIEIEQEQEQEHEHEHEQEQEREREREHEHEHEQEQ#2#2#2EHEHEHEQEQ#2#2#2EHEHEHEVEVEVEXFE=,=,=,=3=3=3=$=$EHEHEHEVEVEVEVG$EHEHEHEY",
 "EIEIEIEIEHEHEHG)EQEQEQEQEHEHEHEQEQEQEREREHEHEHEQEQEQ#2#2EHEHEHEQEQEQ#2#2E4E4E5E5E@E@E@E@E7E7E5E5E@E@E@E@E8E8E5E5E@E@E@E@E9E9E5E5E@E@E@E@E:E:E5E5E@E@E@E@E;E;E5E5E@E@E@E@E<E<E5E5E@E@E@E@E=E=E5E5E@E@E@E@",
 "E4E4E4E5E@E@E@E@E7E7E7E5E@E@E@E@E8E8E8E5E@E@E@E@E9E9E9E5E@E@E@E@E:E:E:E5E@E@E@E@E;E;E;E5E@E@E@E@E<E<E<E5E@E@E@E@E=E=E=E5E@E@E@E@E5E4E4E4G*G+G+G+E5E7E7E7G,G+G+G+E5E8E8E8G,G+G+G+E5E9E9E9G,G+G+G+E5E:E:E:",
 "G-E@E@E@E5E;E;E;G-E@E@E@E5E<E<E<E@E@E@E@E5E=E=E=E@E@E@E@E5E5E4E4G.G/G/G/E5E5E7E7G.G/G/G/E5E5E8E8G0G1G1G1E5E5E9E9G2G3G3G3E5E5E:E:G4G3G3G3E5E5E;E;G5G6G7G7E5E5E<E<#2E@E@E@E5E5E=E=#2E@E@E@E5E5E5E4G8G9G:G;",
 "E5E5E5E7G8G9G<G=#2#2#2#2#2#2#2#2E5E5E5E9G>G?G@G=E5E5E5E:GAGBGCGDE5E5E5E;G5G5GEGFE5E5E5E<#2#2E@G+E5E5E5E=#2#2E@E@E5E5E5E5GGGHGIGJE5E5E5E5GIGHGIGK<B<B<BGL<E<E<EGLE5E5E5E5GMF*GMGNE5E5E5E5GOGPGQGRE5E5E5E5",
 "G5G5GSGFE5E5E5E5#2#2#2G+E5E5E5E5#2#2#2E@E5E5E5E5GTGHGIGUE5E5E5E5GVE6E7E7<B<B<B<BGW<E<E<EE5E5E5E5GVGXE9E9E5E5E5E5GYGPGQGZE5E5E5E5F<G5GSGSE5E5E5E5E@#2#2#2E5E5E5E5E@#2#2#2E5E5E5E5H#GHGIGIE5E5E5E5E8E8EDE7",
 "<B<B<B<B<E<E<E<EE5E5E5E5E8E8H$E9E5E5E5E5H%F*GQGQE5E5E5E5H&H'GSGSE5E5E5E5E@E@#2#2E5E5E5E5E@E@#2#2EGEGEHEREREREREREJEJEHEREREREREREKEKEHERERERERERELELEHEREREREREREMEMEHERERERERERENENEHEREREREREREOEOEHER",
 "EREREREREPEPEHEREREREREREGEGEGEREREREREREJEJEJEREREREREREKEKEKERERERERERELELELEREREREREREMEMEMERERERERERENENENEREREREREREOEOEOEREREREREREPEPEPEREREREREREHEGEGH(H)H)H)H)EHEJEJH(H)H)H)H)EHEKEKH(H)H)H)H)",
 "EHELELH(H)H)H)H)EHEMEMEREREREREREHENENEREREREREREHEOEO#2EREREREREHEPEP#2EREREREREHEHEGH*H+H,H,H,EHEHEJH-H+H,H,H,EHEHEKH.H/H,H,H,EHEHELH0H1H2H2H2EHEHEMH3H1H2H2H2EHEHENERERERERH4EHEHEO#2#2EREREREHEHEP#2",
 "#2EREREREHEHEHH5H5H6H6H6EHEHEHH7H7H6H6H6#2#2#2#2#2#2#2#2EHEHEHH8H9H:H:H:EHEHEHH;H;H<H=H=EHEHEHERERERH4H4EHEHEH#2#2#2EREREHEHEH#2#2#2EREREHEHEHH>H?H?H@HAEHEHEHHBHCHCHDHE=,=,HFHG=%=%=%HGEHEHEHHHHIHIHJHK",
 "EHEHEHHLH;H;HMHNEHEHEHEIERERERH,EHEHEHEQ#2#2#2H)EHEHEHER#2#2#2EREHEHEHH?H?H?H@H@EHEHEHEKEKEVEJEJ=,=,=,=%=%=%=%=%EHEHEHEKEKHOELELEHEHEHHPHPH;HMHMEHEHEHEQEQEREREREHEHEHERER#2#2#2EHEHEHERER#2#2#2EHEHEHHQ",
 "HQHQH@H@EHEHEHEIEIEIEYEW=,=,=,=0=0=0=%=%EHEHEHEIEIEIHRHIEHEHEHG)EQEQHMHMEHEHEHHSEREREREREHEHEHERERER#2#2EHEHEHERERER#2#2E4E4E5E5EAEAEAEAE7E7E5E5EAEAEAEAE8E8E5E5EAEAEAEAE9E9E5E5EAEAEAEAE:E:E5E5EAEAEAEA",
 "E;E;E5E5EAEAEAEAE<E<E5E5EAEAEAEAE=E=E5E5EAEAEAEAE4E4E4E5EAEAEAEAE7E7E7E5EAEAEAEAE8E8E8E5EAEAEAEAE9E9E9E5EAEAEAEAE:E:E:E5EAEAEAEAE;E;E;E5EAEAEAEAE<E<E<E5EAEAEAEAE=E=E=E5EAEAEAEAE5E4E4E4HTHUHUHUE5E7E7E7",
 "HTHUHUHUE5E8E8E8HVHWHWHWE5E9E9E9HVHWHWHWE5E:E:E:HVHWHWHWE5E;E;E;HXHYHYHYE5E<E<E<HXHYHYHYE5E=E=E=HYHYHYHYE5E5E4E4HZI#I$I$E5E5E7E7I%I&I&I&E5E5E8E8I'I&I&I&E5E5E9E9I(I)I)I)E5E5E:E:I*I+I+I+E5E5E;E;I,I+I+I+",
 "E5E5E<E<I-I.I/I/E5E5E=E=I0I1I1G5E5E5E5E4I2I2I3I4E5E5E5E7I5I6I7I8E5E5E5E8I9I:I;I<#2#2#2#2#2#2#2#2E5E5E5E:I=I>I?I<E5E5E5E;I@IAIBICE5E5E5E<IDIDIEIFE5E5E5E=I0I0I1IGE5E5E5E5I2I2I6I4E5E5E5E5IHIIIJIKE5E5E5E5",
 "ILIMILIN<B<B<BIO<F<F<FIOE5E5E5E5IPGQIPIQE5E5E5E5IRISITIUE5E5E5E5IDIDIVIFE5E5E5E5I0I0I0IGE5E5E5E5IWI2I6I6E5E5E5E5IXIIIJIYE5E5E5E5IZGXE8E8<B<B<B<BJ#<F<F<FE5E5E5E5IZJ$E:E:E5E5E5E5J%ISITJ&E5E5E5E5J'IDIVIV",
 "E5E5E5E5I1I0I0J(E5E5E5E5J)I2I6I6E5E5E5E5J*IMIJIJE5E5E5E5E9E9J+E8<B<B<B<B<F<F<F<FE5E5E5E5E9E9J,E:E5E5E5E5J-GQITITE5E5E5E5J.J/IVIVE5E5E5E5I1I1I0J(EGEGEH#2#2#2#2#2EJEJEH#2#2#2#2#2EKEKEH#2#2#2#2#2ELELEH#2",
 "#2#2#2#2EMEMEH#2#2#2#2#2ENENEH#2#2#2#2#2EOEOEH#2#2#2#2#2EPEPEH#2#2#2#2#2EGEGEG#2#2#2#2#2EJEJEJ#2#2#2#2#2EKEKEK#2#2#2#2#2ELELEL#2#2#2#2#2EMEMEM#2#2#2#2#2ENENEN#2#2#2#2#2EOEOEO#2#2#2#2#2EPEPEP#2#2#2#2#2",
 "EHEGEG$F)<)<)<)<EHEJEJ$F)<)<)<)<EHEKEKJ0)<)<)<)<EHELELJ0)<)<)<)<EHEMEMJ0)<)<)<)<EHENEND4#2#2#2#2EHEOEOD4#2#2#2#2EHEPEP#2#2#2#2#2EHEHEG*0*<*<*<*<EHEHEJ%/$Q*<*<*<EHEHEK0#$Q*<*<*<EHEHELD>67686868EHEHEMDA",
 "DHJ1J1J1EHEHENJ2DHJ1J1J1EHEHEOJ3J4J4J4J5EHEHEP#2#2#2#2#2EHEHEH%+%+%+%+$7EHEHEH$/$/%.J6J6EHEHEHJ7B'J8J8J8#2#2#2#2#2#2#2#2EHEHEHJ9J:J;J;J;EHEHEHJ<J<J=J>J>EHEHEHJ3J3J3J?J@EHEHEH#2#2#2#2#2EHEHEHJA%+%+%+AZ",
 "EHEHEHJB=:=:=0JCEHEHEHJDJEJEJFJG=,=,JHJI=&=&=&JIEHEHEHJJJKJKJLJMEHEHEHJNJOJOJPJQEHEHEHH3J3J3J3JREHEHEHER#2#2#2)<EHEHEH%+%+%+%+$7EHEHEHJSJS=:=0=0EHEHEHELELHOEKEK=,=,=,=&=&=&=&=&EHEHEHELELJTEMEMEHEHEHJU",
 "JUJOJPJPEHEHEHJVJVJ3J3JWEHEHEH#2#2#2#2#2EHEHEH%+%+%+%+$7EHEHEHE'=#=#=0=0EHEHEHJXJXJXJYFR=,=,=,E'E'E'=&=&EHEHEHJXJXJXJZK#EHEHEHK$K%K%JPJPEHEHEHE-J3J3J3JWEHEHEH#2#2#2#2#2K&K&K'K'K'K(K(K(K(K(K'K'K'K(K(K(",
 "K)K)K'K'K'K(K(K(K*K*K'K'K'K(K(K(K+K+K'K'K'K(K(K(K,K,K'K'K'K(K(K(K-K-K'K'K'K(K(K(K.K.K'K'K'K(K(K(K&K&K&K'K'K(K(K(K(K(K(K'K'K(K(K(K)K)K)K'K'K(K(K(K*K*K*K'K'K(K(K(K+K+K+K'K'K(K(K(K,K,K,K'K'K(K(K(K-K-K-K'",
 "K'K(K(K(K.K.K.K'K'K(K(K(K'K&K&K&K'K(K(K(K'K(K(K(K'K(K(K(K'K)K)K)K'K(K(K(K'K*K*K*K'K(K(K(K'K+K+K+K'K(K(K(K'K,K,K,K'K(K(K(K'K-K-K-K'K(K(K(K'K.K.K.K'K(K(K(K'K'K&K&K&K(K(K(K'K'K(K(K(K(K(K(K'K'K)K)K)K(K(K(",
 "K'K'K*K*K*K(K(K(K'K'K+K+K+K(K(K(K'K'K,K,K,K(K(K(K'K'K-K-K-K(K(K(K'K'K.K.K.K(K(K(K'K'K'K&K&K(K(K(K'K'K'K(K(K(K(K(K'K'K'K)K)K/K(K(K'K'K'K*K*K0K(K(K'K'K'K+K+K1K(K(K'K'K'K,K,K2K(K(K'K'K'K-K-K3K(K(K'K'K'K.",
 "K.K4K(K(#2#2#2#2#2#2#2#2K'K'K'K'K(K(K(K&K'K'K'K'K)K/K/K&K'K'K'K'K*K0K0K(K'K'K'K'K+K1K1K(K'K'K'K'K,K2K2K(K'K'K'K'K-K3K3K(K'K'K'K'K.K4K4K(E5E5E5E5E5E4E7E7K'K'K'K'K'K(K(K(K'K'K'K'K'K/K/K/K'K'K'K'K'K0K0K0",
 "K'K'K'K'K'K1K1K1K'K'K'K'K'K2K2K2K'K'K'K'K'K3K3K3K'K'K'K'K'K4K4K4E5E5E5E5E5E4E7E7K'K'K'K'K'K5K(K(K'K'K'K'K'K&K/K/K'K'K'K'K'K(K0K0K'K'K'K'K'K(K1K1K'K'K'K'K'K(K2K2K'K'K'K'K'K(K3K3K'K'K'K'K'K(K4K4K6K6K7K7",
 "K8K8K8K8K9K9K7K7K8K8K8K8K:K:K7K7K8K8K8K8K;K;K7K7K8K8K8K8K<K<K7K7K8K8K8K8K=K=K7K7K8K8K8K8K>K>K7K7K8K8K8K8K?K?K7K7K8K8K8K8K6K6K6K7K8K8K8K8K9K9K9K7K8K8K8K8K:K:K:K7K8K8K8K8K;K;K;K7K8K8K8K8K<K<K<K7K8K8K8K8",
 "K=K=K=K7K8K8K8K8K>K>K>K7K8K8K8K8K?K?K?K7K8K8K8K8K7K6K6K6K8K8K8K8K7K9K9K9K8K8K8K8K7K:K:K:K8K8K8K8K7K;K;K;K8K8K8K8K7K<K<K<K8K8K8K8K7K=K=K=K8K8K8K8K7K>K>K>K8K8K8K8K7K?K?K?K8K8K8K8K7K7K6K6K8K8K8K8K7K7K9K9",
 "K8K8K8K8K7K7K:K:K8K8K8K8K7K7K;K;K@K8K8K8K7K7K<K<KAK8K8K8K7K7K=K=KBK8K8K8K7K7K>K>KCK8K8K8K7K7K?K?KDK8K8K8K7K7K7K6K8K8K8K8K7K7K7K9K9K8K8K8K7K7K7K:K8K8K8K8K7K7K7K;K@K@K8K8K7K7K7K<KAKAK8K8K7K7K7K=KBKBK8K8",
 "K7K7K7K>KCKCK8K8K7K7K7K?KDKDK8K8#2#2#2#2#2#2#2#2K7K7K7K7K9K9K9K9K7K7K7K7K8K8K8K9K7K7K7K7K@K@K@K8K7K7K7K7KAKAKAK8K7K7K7K7KBKBKBK8K7K7K7K7KCKCKCK8K7K7K7K7KDKDKDK8EHEHEHEHEHEVEVEVK7K7K7K7K7K9K9K9K7K7K7K7",
 "K6K8K8K8K7K7K7K7K9K@K@K@K7K7K7K7K8KAKAKAK7K7K7K7K8KBKBKBK7K7K7K7K8KCKCKCK7K7K7K7K8KDKDKDEHEHEHEHEJEVEVEVK7K7K7K7K6K6K9K9K7K7K7K7K9K9K8K8K7K7K7K7K8K8K@K@K7K7K7K7K8K8KAKAK7K7K7K7K8K8KBKBK7K7K7K7K8K8KCKC",
 "K7K7K7K7K8K8KDKDK&K&K'K'K'K/K/K/K(K(K'K'K'K/K/K/K)K)K'K'K'K/K/K/K*K*K'K'K'K/K/K/K+K+K'K'K'K/K/K/K,K,K'K'K'K/K/K/K-K-K'K'K'K/K/K/K.K.K'K'K'K/K/K/K&K&K&K'K'K/K/K/K(K(K(K'K'K/K/K/K)K)K)K'K'K/K/K/K*K*K*K'",
 "K'K/K/K/K+K+K+K'K'K/K/K/K,K,K,K'K'K/K/K/K-K-K-K'K'K/K/K/K.K.K.K'K'K/K/K/KEK&K&K&K'K/K/K/K'K(K(K(K'K/K/K/K'K)K)K)K'K/K/K/K'K*K*K*K'K/K/K/K'K+K+K+K'K/K/K/K'K,K,K,K'K/K/K/K'K-K-K-K'K/K/K/K'K.K.K.K'K/K/K/",
 "K'K'K&K&K&KFKFKFK'K'K(K(K(KFKFKFK'K'K)K)K)KFKFKFK'K'K*K*K*K/KGKGK'K'K+K+K+K/KGKHK'K'K,K,K,K/K/K/K'K'K-K-K-K/K/K/K'K'K.K.K.K/K/K/K'K'K'K&K&KIKJKKK'K'K'K(K(KJKJKKK'K'K'K)K)KLKFKMK'K'K'K*K*KNKGKMK'K'K'K+",
 "K+K1KGKFK'K'K'K,K,KOK/K/K'K'K'K-K-KPK/K/K'K'K'K.K.KQK/K/K'K'K'K'K&KRKSKT#2#2#2#2#2#2#2#2K'K'K'K'K)KLK/KUK'K'K'K'K*KNK0KVK'K'K'K'K+K1K1KFK'K'K'K'K,KOKOK/K'K'K'K'K-KPKPK/K'K'K'K'K.KQKQK/K'K'K'K'K'K&K(K&",
 "E5E5E5E5E5E7E7E7K'K'K'K'K'K)K/K)K'K'K'K'K'KNK0KWK'K'K'K'K'K1K1K1K'K'K'K'K'KOKOKOK'K'K'K'K'KPKPKPK'K'K'K'K'KQKQKQK'K'K'K'K'KXK(K&E5E5E5E5E5F>E7E7K'K'K'K'K'KXK/K)K'K'K'K'K'KYK0K0K'K'K'K'K'K/K1K1K'K'K'K'",
 "K'K/KOKOK'K'K'K'K'K/KPKPK'K'K'K'K'K/KQKQK6K6K7K7K@K@K@K@K9K9K7K7K@K@K@K@K:K:K7K7K@K@K@K@K;K;K7K7K@K@K@K@K<K<K7K7K@K@K@K@K=K=K7K7K@K@K@K@K>K>K7K7K@K@K@K@K?K?K7K7K@K@K@K@K6K6K6K7K@K@K@K@K9K9K9K7K@K@K@K@",
 "K:K:K:K7K@K@K@K@K;K;K;K7K@K@K@K@K<K<K<K7K@K@K@K@K=K=K=K7K@K@K@K@K>K>K>K7K@K@K@K@K?K?K?K7K@K@K@K@KZL#K6K6K@K@K@K@K7K9K9K9K@K@K@K@K7K:K:K:K@K@K@K@K7K;K;K;K@K@K@K@K7K<K<K<K@K@K@K@K7K=K=K=K@K@K@K@K7K>K>K>",
 "K@K@K@K@K7K?K?K?K@K@K@K@K7K7K6K6L$L$L$L$K7K7K9K9L$L$L$L$K7K7K:K:L$L$L$L$K7K7K;K;K@K@K@L%K7K7K<K<KAK@K@L&K7K7K=K=KBK@K@K@K7K7K>K>#2K@K@K@K7K7K?K?L'K@K@K@K7K7K7K6L(L)L)L)K7K7K7K9L)L)L)L)K7K7K7K:L*L$L+L+",
 "K7K7K7K;K@K@L,L-K7K7K7K<KAKAL%L%K7K7K7K=KBKBK@K@K7K7K7K>#2#2K@K@K7K7K7K?L'L'K@K@K7K7K7K7L.L.L.L/#2#2#2#2#2#2#2#2K7K7K7K7L*K:K8L0K7K7K7K7K@K@K@L1K7K7K7K7KAKAKAL$K7K7K7K7KBKBKBK@K7K7K7K7#2#2#2K@K7K7K7K7",
 "L'L'L'K@K7K7K7K7K7K6K6K6EHEHEHEHEHEJEJEJK7K7K7K7K7K:K:K8K7K7K7K7K9K@K@K@K7K7K7K7K8KAKAKAK7K7K7K7K@KBKBKBK7K7K7K7K@#2#2#2K7K7K7K7K@L'L'L'K7K7K7K7K9K9K9K6EHEHEHEHEJEJEJEJK7K7K7K7K9K9K8K8K7K7K7K7K8K8K@K@",
 "K7K7K7K7K@K@KAKAK7K7K7K7K@K@KBKBK7K7K7K7K@K@#2#2K7K7K7K7K@K@L'L'K&K&K'K'K'K0K0K0K(K(K'K'K'K0K0K0K)K)K'K'K'K0K0K0K*K*K'K'K'K0K0K0K+K+K'K'K'K0K0K0K,K,K'K'K'K0K0K0K-K-K'K'K'K0K0K0K.K.K'K'K'K0K0K0K&K&K&K'",
 "K'K0K0K0K(K(K(K'K'K0K0K0K)K)K)K'K'K0K0K0K*K*K*K'K'K0K0K0K+K+K+K'K'K0K0K0K,K,K,K'K'K0K0K0K-K-K-K'K'K0K0K0K.K.K.K'K'K0K0K0K'K&K&K&K'K0K0K0K'K(K(K(K'K0K0K0K'K)K)K)K'K0K0K0K'K*K*K*K'K0K0K0K'K+K+K+K'K0K0K0",
 "K'K,K,K,K'K0K0K0K'K-K-K-K'K0K0K0K'K.K.K.K'K0K0K0K'K'K&K&K&L2L3L3K'K'K(K(K(L4L4L4K'K'K)K)K)L4L4L4K'K'K*K*K*L4L4L4K'K'K+K+K+L5L6L6K'K'K,K,K,L5L6L7K'K'K-K-K-K0K0K0K'K'K.K.K.K0K0K0K'K'K'K&K&L8L9L:K'K'K'K(",
 "K(L8L;L<K'K'K'K)K)L=L=L>K'K'K'K*K*L?L@LAK'K'K'K+K+LBLCLAK'K'K'K,K,LDLCL@K'K'K'K-K-#2K0K0K'K'K'K.K.LEK0K0K'K'K'K'K&LFLGLHK'K'K'K'K(LFLGLI#2#2#2#2#2#2#2#2K'K'K'K'K*LJKNLKK'K'K'K'K+LLLMLNK'K'K'K'K,LDLDL@",
 "K'K'K'K'K-#2#2K0K'K'K'K'K.LELEK0K'K'K'K'K'LFLGLFK'K'K'K'K'K(K/K(E5E5E5E5E5E8E8E8K'K'K'K'K'K*LOK*K'K'K'K'K'LLLMLLK'K'K'K'K'LDLDLDK'K'K'K'K'#2#2#2K'K'K'K'K'LELELEK'K'K'K'K'LPLGLFK'K'K'K'K'LQK/K(E5E5E5E5",
 "E5GVE8E8K'K'K'K'K'LQLOK*K'K'K'K'K'LRLMLLK'K'K'K'K'KWLDLDK'K'K'K'K'K0#2#2K'K'K'K'K'K0LELEK6K6K7K7KAKAKAKAK9K9K7K7KAKAKAKAK:K:K7K7KAKAKAKAK;K;K7K7KAKAKAKAK<K<K7K7KAKAKAKAK=K=K7K7KAKAKAKAK>K>K7K7KAKAKAKA",
 "K?K?K7K7KAKAKAKAK6K6K6K7KAKAKAKAK9K9K9K7KAKAKAKAK:K:K:K7KAKAKAKAK;K;K;K7KAKAKAKAK<K<K<K7KAKAKAKAK=K=K=K7KAKAKAKAK>K>K>K7KAKAKAKAK?K?K?K7KAKAKAKAK7K6K6K6KAKAKAKAK7K9K9K9KAKAKAKAK7K:K:K:KAKAKAKAK7K;K;K;",
 "KAKAKAKAK7K<K<K<KAKAKAKAK7K=K=K=KAKAKAKAK7K>K>K>KAKAKAKAK7K?K?K?KAKAKAKAK7K7K6K6LSLSLSLSK7K7K9K9LSLSLSLSK7K7K:K:LSLSLSLSK7K7K;K;LSLSLSLSK7K7K<K<KAKAKALTK7K7K=K=KBKAKALUK7K7K>K>#2KAKAKAK7K7K?K?#2KAKAKA",
 "K7K7K7K6LVLVLWLWK7K7K7K9LXLVLYLYK7K7K7K:LZLZLZLZK7K7K7K;M#M$M%M%K7K7K7K<M&M&M'M(K7K7K7K=KBKBLTLTK7K7K7K>#2#2KAKAK7K7K7K?#2#2KAKAK7K7K7K7M)M)M)M*K7K7K7K7M+M+M+M,#2#2#2#2#2#2#2#2K7K7K7K7M-M-M-M.K7K7K7K7",
 "M/M/M/M0K7K7K7K7KBKBKBLSK7K7K7K7#2#2#2KAK7K7K7K7#2#2#2KAK7K7K7K7M1M)M)M)K7K7K7K7K7K9K9K9EHEHEHEHEHEKEKEKK7K7K7K7K7K;K;K;K7K7K7K7L*M/M/M/K7K7K7K7K@KBKBKBK7K7K7K7KA#2#2#2K7K7K7K7KA#2#2#2K7K7K7K7M)M)M)M)",
 "K7K7K7K7K:K:K8K9EHEHEHEHEKEKEKEKK7K7K7K7K:K:M2K;K7K7K7K7M3M3M/M/K7K7K7K7KAKAKBKBK7K7K7K7KAKA#2#2K7K7K7K7KAKA#2#2K&K&K'K'K'M4M4M4K(K(K'K'K'M4M4M4K)K)K'K'K'M4M4M4K*K*K'K'K'M4M4M4K+K+K'K'K'M4M4M4K,K,K'K'",
 "K'M4M4M4K-K-K'K'K'M4M4M4K.K.K'K'K'M4M4M4K&K&K&K'K'M4M4M4K(K(K(K'K'M4M4M4K)K)K)K'K'M4M4M4K*K*K*K'K'M4M4M4K+K+K+K'K'M4M4M4K,K,K,K'K'M4M4M4K-K-K-K'K'M4M4M4K.K.K.K'K'M4M4M4K'K&K&K&K'M4M4M4K'K(K(K(K'M4M4M4",
 "K'K)K)K)K'M4M4M4K'K*K*K*K'M4M4M4K'K+K+K+K'M4M4M4K'K,K,K,K'M4M4M4K'K-K-K-K'M4M4M4K'K.K.K.K'M4M4M4K'K'K&K&K&M5M6M7K'K'K(K(K(M5M6M6K'K'K)K)K)M8M8M8K'K'K*K*K*M8M8M8K'K'K+K+K+M8M8M8K'K'K,K,K,M9M:M:K'K'K-K-",
 "K-M9M:M;K'K'K.K.K.M4M4M4K'K'K'K&K&M<M=M>K'K'K'K(K(M?M=M@K'K'K'K)K)MAM>M@K'K'K'K*K*MBMBMCK'K'K'K+K+MDMEMFK'K'K'K,K,MGMHMFK'K'K'K-K-MIMHMEK'K'K'K.K.MJM4M4K'K'K'K'K&M<M<M>K'K'K'K'K(MKMLMMK'K'K'K'K)MNMOMP",
 "#2#2#2#2#2#2#2#2K'K'K'K'K+MQMRMSK'K'K'K'K,MTMUMVK'K'K'K'K-MIMIMEK'K'K'K'K.MJMJM4K'K'K'K'K'M<M<M<K'K'K'K'K'MKMLMKK'K'K'K'K'K)LOK)E5E5E5E5E5E9E9E9K'K'K'K'K'K+MWK+K'K'K'K'K'MTMUMTK'K'K'K'K'MIMIMIK'K'K'K'",
 "K'MJMJMJK'K'K'K'K'MXM<M<K'K'K'K'K'MYMLMKK'K'K'K'K'MZLOK)E5E5E5E5E5IZE9E9K'K'K'K'K'MZMWK+K'K'K'K'K'N#MUMTK'K'K'K'K'N$MIMIK'K'K'K'K'M4MJMJK6K6K7K7KBKBKBKBK9K9K7K7KBKBKBKBK:K:K7K7KBKBKBKBK;K;K7K7KBKBKBKB",
 "K<K<K7K7KBKBKBKBK=K=K7K7KBKBKBKBK>K>K7K7KBKBKBKBK?K?K7K7KBKBKBKBK6K6K6K7KBKBKBKBK9K9K9K7KBKBKBKBK:K:K:K7KBKBKBKBK;K;K;K7KBKBKBKBK<K<K<K7KBKBKBKBK=K=K=K7KBKBKBKBK>K>K>K7KBKBKBKBK?K?K?K7KBKBKBKBK7K6K6K6",
 "KBKBKBKBK7K9K9K9KBKBKBKBK7K:K:K:KBKBKBKBK7K;K;K;KBKBKBKBK7K<K<K<KBKBKBKBK7K=K=K=KBKBKBKBK7K>K>K>KBKBKBKBK7K?K?K?KBKBKBKBK7K7K6K6N%N%N%N&K7K7K9K9N%N%N%N'K7K7K:K:N(N(N(N(K7K7K;K;N(N(N(N(K7K7K<K<N(N(N(N(",
 "K7K7K=K=N)N)N)N*K7K7K>K>JWN)N)N+K7K7K?K?#2KBKBKBK7K7K7K6N,N,N-N-K7K7K7K9N.N.N/N0K7K7K7K:N1N2N3N3K7K7K7K;N4N4N4N4K7K7K7K<N5N6N7N7K7K7K7K=N8N8N9N:K7K7K7K>N;N;N<N<K7K7K7K?#2#2KBKBK7K7K7K7N,N,N,N=K7K7K7K7",
 "N>N>N>N?K7K7K7K7N@N@N@NA#2#2#2#2#2#2#2#2K7K7K7K7NBNBNBNCK7K7K7K7NDNDNDNEK7K7K7K7N;N;N;NFK7K7K7K7#2#2#2KBK7K7K7K7NGN,N,N,K7K7K7K7NHN>N>N>K7K7K7K7K7K:K:K:EHEHEHEHEHELELELK7K7K7K7K7K<K<K<K7K7K7K7M-NDNDND",
 "K7K7K7K7M&N;N;N;K7K7K7K7KB#2#2#2K7K7K7K7N,N,N,N,K7K7K7K7NININ>N>K7K7K7K7K;K;M2K:EHEHEHEHELELELELK7K7K7K7K;K;NJK<K7K7K7K7NKNKNDNDK7K7K7K7NLNLN;N;K7K7K7K7KBKB#2#2NMNMNNNNNNNNNMNMNONONNNNNNNNNMNMNPNPNNNN",
 "NNNNNMNMNQNQNNNNNNNNNMNMNRNRNNNNNNNNNMNMNSNSNNNNNNNNNMNMNTNTNNNNNNNNNMNMNUNUNNNNNNNNNMNMNMNMNMNNNNNNNMNMNONONONNNNNNNMNMNPNPNPNNNNNNNMNMNQNQNQNNNNNNNMNMNRNRNRNNNNNNNMNMNSNSNSNNNNNNNMNMNTNTNTNNNNNNNMNM",
 "NUNUNUNNNNNNNMNMNNNMNMNMNNNNNMNMNNNONONONNNNNMNMNNNPNPNPNNNNNMNMNNNQNQNQNNNNNMNMNNNRNRNRNNNNNMNMNNNSNSNSNNNNNMNMNNNTNTNTNNNNNMNMNNNUNUNUNNNNNMNMNNNNNMNMNMNNNMNMNNNNNONONONNNMNMNNNNNPNPNPNNNMNMNNNNNQNQ",
 "NQNNNMNMNNNNNRNRNRNNNMNMNNNNNSNSNSNNNMNMNNNNNTNTNTNNNMNMNNNNNUNUNUNNNMNMNNNNNNNMNMNMNMNMNNNNNNNONONONMNMNNNNNNNPNPNPNMNMNNNNNNNQNQNQNMNMNNNNNNNRNRNRNMNMNNNNNNNSNSNSNMNMNNNNNNNTNTNTNMNMNNNNNNNUNUNUNMNM",
 "NNNNNNNNNMNMNMNMNNNNNNNNNONONONMNNNNNNNNNPNPNVNMNNNNNNNNNQNQNWNMNNNNNNNNNRNRNXNMNNNNNNNNNSNSNYNMNNNNNNNNNTNTNZNMNNNNNNNNNUNUO#NM#2#2#2#2#2#2#2#2NNNNNNNNNNNONONONNNNNNNNNNNPNVNVNNNNNNNNNNNQNWNWNNNNNNNN",
 "NNNRNXNXNNNNNNNNNNNSNYNYNNNNNNNNNNNTNZNZNNNNNNNNNNNUO#O#K'K'K'K'K'K'K(K(NNNNNNNNNNNNNONONNNNNNNNNNNNNVNVNNNNNNNNNNNNNWNWNNNNNNNNNNNNNXNXNNNNNNNNNNNNNYNYNNNNNNNNNNNNNZNZNNNNNNNNNNNNO#O#O$O$O%O%O%O&O&O&",
 "O&O&O%O%O%O&O&O&O'O'O%O%O%O&O&O&O(O(O%O%O%O&O&O&O)O)O%O%O%O&O&O&O*O*O%O%O%O&O&O&O+O+O%O%O%O&O&O&O,O,O%O%O%O&O&O&O$O$O$O%O%O&O&O&O&O&O&O%O%O&O&O&O'O'O'O%O%O&O&O&O(O(O(O%O%O&O&O&O)O)O)O%O%O&O&O&O*O*O*O%",
 "O%O&O&O&O+O+O+O%O%O&O&O&O,O,O,O%O%O&O&O&O%O$O$O$O%O&O&O&O%O&O&O&O%O&O&O&O%O'O'O'O%O&O&O&O%O(O(O(O%O&O&O&O%O)O)O)O%O&O&O&O%O*O*O*O%O&O&O&O%O+O+O+O%O&O&O&O%O,O,O,O%O&O&O&O%O%O$O$O$O&O&O&O%O%O&O&O&O&O&O&",
 "O%O%O'O'O'O&O&O&O%O%O(O(O(O&O&O&O%O%O)O)O)O&O&O&O%O%O*O*O*O&O&O&O%O%O+O+O+O&O&O&O%O%O,O,O,O&O&O&O%O%O%O$O$O&O&O&O%O%O%O&O&O&O&O&O%O%O%O'O'O-O&O&O%O%O%O(O(O.O&O&O%O%O%O)O)O/O&O&O%O%O%O*O*O0O&O&O%O%O%O+",
 "O+O1O&O&O%O%O%O,O,O2O&O&O%O%O%O%O$O$O$O$O%O%O%O%O&O&O&O$O%O%O%O%O'O-O-O$O%O%O%O%O(O.O.O&O%O%O%O%O)O/O/O&O%O%O%O%O*O0O0O&O%O%O%O%O+O1O1O&O%O%O%O%O,O2O2O&#2#2#2#2#2#2#2#2O%O%O%O%O%O&O&O&O%O%O%O%O%O-O-O-",
 "O%O%O%O%O%O.O.O.O%O%O%O%O%O/O/O/O%O%O%O%O%O0O0O0O%O%O%O%O%O1O1O1O%O%O%O%O%O2O2O2K7K7K7K7K7K:K8K8O%O%O%O%O%O%O&O&O%O%O%O%O%O$O-O-O%O%O%O%O%O&O.O.O%O%O%O%O%O&O/O/O%O%O%O%O%O&O0O0O%O%O%O%O%O&O1O1O%O%O%O%",
 "O%O&O2O2NMNMNNNNNNNNNONONONONNNNNNNNNONONPNPNNNNNNNNNONONQNQNNNNNNNNNONONRNRNNNNNNNNNONONSNSNNNNNNNNNONONTNTNNNNNNNNNONONUNUNNNNNNNNNONONMNMNMNNNNNNNONONONONONNNNNNNONONPNPNPNNNNNNNONONQNQNQNNNNNNNONO",
 "NRNRNRNNNNNNNONONSNSNSNNNNNNNONONTNTNTNNNNNNNONONUNUNUNNNNNNNONOO3NMNMNMNNNNNONONNNONONONNNNNONONNNPNPNPNNNNNONONNNQNQNQNNNNNONONNNRNRNRNNNNNONONNNSNSNSNNNNNONONNNTNTNTNNNNNONONNNUNUNUNNNNNONONNNNNMNM",
 "NMNNNONONNNNNONONONNNONONNNNNPNPNPNNNONONNNNNQNQNQNNNONONNNNNRNRNRNNNONONNNNNSNSNSNNNONONNNNNTNTNTNNNONONNNNNUNUNUNNNONONNNNNNNMNMNMNOO4NNNNNNNONONONOO4NNNNNNNPNPNPNOO4NNNNNNNQNQNQNOO4NNNNNNNRNRNRNONO",
 "NNNNNNNSNSNSNONONNNNNNNTNTNTNONONNNNNNNUNUNUNONONNNNNNNNNMNMO5NONNNNNNNNNONONOO4NNNNNNNNNPNPO6NONNNNNNNNNQNQO7O4NNNNNNNNNRNRO8NONNNNNNNNNSNSO9NONNNNNNNNNTNTO:NONNNNNNNNNUNUO;NONNNNNNNNNNNMNMNO#2#2#2#2",
 "#2#2#2#2NNNNNNNNNNNPNPNVNNNNNNNNNNNQO7O<NNNNNNNNNNNRO8O8NNNNNNNNNNNSO9O9NNNNNNNNNNNTO:O:NNNNNNNNNNNUO;O;NNNNNNNNNNNNNMNOK'K'K'K'K'K'K(K(NNNNNNNNNNNNNPNVNNNNNNNNNNNNO7NWNNNNNNNNNNNNO8O8NNNNNNNNNNNNO9O9",
 "NNNNNNNNNNNNO:O:NNNNNNNNNNNNO;O;O$O$O%O%O%O-O-O-O&O&O%O%O%O-O-O-O'O'O%O%O%O-O-O-O(O(O%O%O%O-O-O-O)O)O%O%O%O-O-O-O*O*O%O%O%O-O-O-O+O+O%O%O%O-O-O-O,O,O%O%O%O-O-O-O$O$O$O%O%O-O-O-O&O&O&O%O%O-O-O-O'O'O'O%",
 "O%O-O-O-O(O(O(O%O%O-O-O-O)O)O)O%O%O-O-O-O*O*O*O%O%O-O-O-O+O+O+O%O%O-O-O-O,O,O,O%O%O-O-O-O=O$O$O$O%O-O-O-O%O&O&O&O%O-O-O-O%O'O'O'O%O-O-O-O%O(O(O(O%O-O-O-O%O)O)O)O%O-O-O-O%O*O*O*O%O-O-O-O%O+O+O+O%O-O-O-",
 "O%O,O,O,O%O-O-O-O%O%O$O$O$O-O-O-O%O%O&O&O&O-O-O-O%O%O'O'O'O-O-O-O%O%O(O(O(O-O-O-O%O%O)O)O)O-O-O-O%O%O*O*O*O-O-O-O%O%O+O+O+O-O-O-O%O%O,O,O,O-O-O-O%O%O%O$O$O-O-O-O%O%O%O&O&O-O-O-O%O%O%O'O'O-O-O-O%O%O%O(",
 "O(O.O-O-O%O%O%O)O)O/O-O-O%O%O%O*O*O>O-O-O%O%O%O+O+O?O-O-O%O%O%O,O,O@O-O-O%O%O%O%O$OAOBOCO%O%O%O%O&O&O&ODO%O%O%O%O'OEO-OFO%O%O%O%O(O.O.O&O%O%O%O%O)O/O/O-O%O%O%O%O*O>O>O-O%O%O%O%O+O?O?O-O%O%O%O%O,O@O@O-",
 "O%O%O%O%O%O$O$O$#2#2#2#2#2#2#2#2O%O%O%O%O%O'O'O'O%O%O%O%O%O.O.O.O%O%O%O%O%O/O/O/O%O%O%O%O%O>O>O>O%O%O%O%O%O?O?O?O%O%O%O%O%O@O@O@O%O%O%O%O%O%O$O$K7K7K7K7K7K7K9K9O%O%O%O%O%O%O'O'O%O%O%O%O%O&O.O.O%O%O%O%",
 "O%O-O/O/O%O%O%O%O%O-O>O>O%O%O%O%O%O-O?O?O%O%O%O%O%O-O@O@NMNMNNNNNNNNNPNPNONONNNNNNNNNPNPNPNPNNNNNNNNNPNPNQNQNNNNNNNNNPNPNRNRNNNNNNNNNPNPNSNSNNNNNNNNNPNPNTNTNNNNNNNNNPNPNUNUNNNNNNNNNPNPNMNMNMNNNNNNNPNP",
 "NONONONNNNNNNPNPNPNPNPNNNNNNNPNPNQNQNQNNNNNNNPNPNRNRNRNNNNNNNPNPNSNSNSNNNNNNNPNPNTNTNTNNNNNNNPNPNUNUNUNNNNNNNPNPNNNMNMNMNNNNNPNPNNNONONONNNNNPNPNNNPNPNPNNNNNPNPNNNQNQNQNNNNNPNPNNNRNRNRNNNNNPNPNNNSNSNS",
 "NNNNNPNPNNNTNTNTNNNNNPNPNNNUNUNUNNNNNPNPNNNNNMNMNMNNNPNPNNNNNONONONNNPNPNNNNNPNPNPNNNPNPNNNNNQNQNQNNNPNPNNNNNRNRNRNNNPNPNNNNNSNSNSNNNPNPNNNNNTNTNTNNNPNPNNNNNUNUNUNNNPNPNNNNNNNMNMNMNPOGNNNNNNNONONONPOG",
 "NNNNNNNPNPNPNPOGNNNNNNNQNQNQNPOGNNNNNNNRNRNRNPOGNNNNNNNSNSNSNPNPNNNNNNNTNTNTNPNPNNNNNNNUNUNUNPNPNNNNNNNNNMNMOHOGNNNNNNNNNONOOHNPNNNNNNNNNPNPNPOGNNNNNNNNNQNQOINPNNNNNNNNNRNROJOGNNNNNNNNNSNSOKNPNNNNNNNN",
 "NTNTOLNPNNNNNNNNNUNUOMNPNNNNNNNNNNNMOHONNNNNNNNNNNNONONV#2#2#2#2#2#2#2#2NNNNNNNNNNNQNQOONNNNNNNNNNNROJOPNNNNNNNNNNNSOKOKNNNNNNNNNNNTOLOLNNNNNNNNNNNUOMOMNNNNNNNNNNNNOHNVNNNNNNNNNNNNNONVK'K'K'K'K'K'K)K)",
 "NNNNNNNNNNNNNQOONNNNNNNNNNNNOJOQNNNNNNNNNNNNOKOKNNNNNNNNNNNNOLOLNNNNNNNNNNNNOMOMO$O$O%O%O%O.O.O.O&O&O%O%O%O.O.O.O'O'O%O%O%O.O.O.O(O(O%O%O%O.O.O.O)O)O%O%O%O.O.O.O*O*O%O%O%O.O.O.O+O+O%O%O%O.O.O.O,O,O%O%",
 "O%O.O.O.O$O$O$O%O%O.O.O.O&O&O&O%O%O.O.O.O'O'O'O%O%O.O.O.O(O(O(O%O%O.O.O.O)O)O)O%O%O.O.O.O*O*O*O%O%O.O.O.O+O+O+O%O%O.O.O.O,O,O,O%O%O.O.O.O%O$O$O$O%O.O.O.O%O&O&O&O%O.O.O.O%O'O'O'O%O.O.O.O%O(O(O(O%O.O.O.",
 "O%O)O)O)O%O.O.O.O%O*O*O*O%O.O.O.O%O+O+O+O%O.O.O.O%O,O,O,O%O.O.O.O%O%O$O$O$O.O.O.O%O%O&O&O&O.O.O.O%O%O'O'O'O.O.O.O%O%O(O(O(O.O.O.O%O%O)O)O)O.O.O.O%O%O*O*O*O.O.O.O%O%O+O+O+O.O.O.O%O%O,O,O,O.O.O.O%O%O%O$",
 "O$O.O.O.O%O%O%O&O&O.O.O.O%O%O%O'O'O.O.O.O%O%O%O(O(O.O.O.O%O%O%O)O)O/O.O.O%O%O%O*O*O>O.O.O%O%O%O+O+#2O.O.O%O%O%O,O,ORO.O.O%O%O%O%O$OSOSOSO%O%O%O%O&OTOSOUO%O%O%O%O'O'O'OVO%O%O%O%O(OWOXOYO%O%O%O%O)OZOZOE",
 "O%O%O%O%O*O>O>O.O%O%O%O%O+#2#2O.O%O%O%O%O,ORORO.O%O%O%O%O%OSOSOSO%O%O%O%O%O&O&O&#2#2#2#2#2#2#2#2O%O%O%O%O%O(O(O(O%O%O%O%O%OZOZOZO%O%O%O%O%O>O>O>O%O%O%O%O%#2#2#2O%O%O%O%O%ORORORO%O%O%O%O%P#OSOSO%O%O%O%",
 "O%O%O&O&K7K7K7K7K7K7K:K:O%O%O%O%O%O%O(O(O%O%O%O%O%OEOZOZO%O%O%O%O%O.O>O>O%O%O%O%O%O.#2#2O%O%O%O%O%O.ORORNMNMNNNNNNNNNQNQNONONNNNNNNNNQNQNPNPNNNNNNNNNQNQNQNQNNNNNNNNNQNQNRNRNNNNNNNNNQNQNSNSNNNNNNNNNQNQ",
 "NTNTNNNNNNNNNQNQNUNUNNNNNNNNNQNQNMNMNMNNNNNNNQNQNONONONNNNNNNQNQNPNPNPNNNNNNNQNQNQNQNQNNNNNNNQNQNRNRNRNNNNNNNQNQNSNSNSNNNNNNNQNQNTNTNTNNNNNNNQNQNUNUNUNNNNNNNQNQNNNMNMNMNNNNNQNQNNNONONONNNNNQNQNNNPNPNP",
 "NNNNNQNQNNNQNQNQNNNNNQNQNNNRNRNRNNNNNQNQNNNSNSNSNNNNNQNQNNNTNTNTNNNNNQNQNNNUNUNUNNNNNQNQNNNNNMNMNMNNNQNQNNNNNONONONNNQNQNNNNNPNPNPNNNQNQNNNNNQNQNQNNNQNQNNNNNRNRNRNNNQNQNNNNNSNSNSNNNQNQNNNNNTNTNTNNNQNQ",
 "NNNNNUNUNUNNNQNQNNNNNNNMNMNMNQNQNNNNNNNONONONQP$NNNNNNNPNPNPNQP$NNNNNNNQNQNQNQP$NNNNNNNRNRNRNQP$NNNNNNNSNSNSNQP$NNNNNNNTNTNTNQNQNNNNNNNUNUNUNQNQNNNNNNNNNMNMNWNQNNNNNNNNNONOP%P$NNNNNNNNNPNPP&NQNNNNNNNN",
 "NQNQNQP$NNNNNNNNNRNRP'NQNNNNNNNNNSNSP(P$NNNNNNNNNTNTP)NQNNNNNNNNNUNUP*NQNNNNNNNNNNNMNWNWNNNNNNNNNNNOP%P+NNNNNNNNNNNPNPOO#2#2#2#2#2#2#2#2NNNNNNNNNNNRNRP,NNNNNNNNNNNSP(P-NNNNNNNNNNNTP)P)NNNNNNNNNNNUP*P*",
 "NNNNNNNNNNNNNWNWNNNNNNNNNNNNP%NWNNNNNNNNNNNNNPOOK'K'K'K'K'K'K*K*NNNNNNNNNNNNNRP,NNNNNNNNNNNNP(P.NNNNNNNNNNNNP)P)NNNNNNNNNNNNP*P*O$O$O%O%O%P/P/P/O&O&O%O%O%P/P/P/O'O'O%O%O%P/P/P/O(O(O%O%O%P/P/P/O)O)O%O%",
 "O%P/P/P/O*O*O%O%O%P/P/P/O+O+O%O%O%P/P/P/O,O,O%O%O%P/P/P/O$O$O$O%O%P/P/P/O&O&O&O%O%P/P/P/O'O'O'O%O%P/P/P/O(O(O(O%O%P/P/P/O)O)O)O%O%P/P/P/O*O*O*O%O%P/P/P/O+O+O+O%O%P/P/P/O,O,O,O%O%P/P/P/O%O$O$O$O%P/P/P/",
 "O%O&O&O&O%P/P/P/O%O'O'O'O%P/P/P/O%O(O(O(O%P/P/P/O%O)O)O)O%P/P/P/O%O*O*O*O%P/P/P/O%O+O+O+O%P/P/P/O%O,O,O,O%P/P/P/O%O%O$O$O$P/P/P/O%O%O&O&O&P/P/P/O%O%O'O'O'P/P/P/O%O%O(O(O(P/P/P/O%O%O)O)O)P/P/P/O%O%O*O*",
 "O*P/P/P/O%O%O+O+O+P/P/P/O%O%O,O,O,P/P/P/O%O%O%O$O$O/P/P/O%O%O%O&O&O/P/P/O%O%O%O'O'P/P/P/O%O%O%O(O(P/P/P/O%O%O%O)O)P/P/P/O%O%O%O*O*P0P/P/O%O%O%O+O+P1P/P/O%O%O%O,O,P1P/P/O%O%O%O%O$O/O/P/O%O%O%O%O&P2P2P3",
 "O%O%O%O%O'P4P5P6O%O%O%O%O(O(O(P7O%O%O%O%O)P8P9P:O%O%O%O%O*P;P;P<O%O%O%O%O+P1P1P/O%O%O%O%O,P1P1P/O%O%O%O%O%O/O/O/O%O%O%O%O%P2P2P2O%O%O%O%O%O'O'O'#2#2#2#2#2#2#2#2O%O%O%O%O%O)O)O)O%O%O%O%O%P;P;P;O%O%O%O%",
 "O%P1P1P1O%O%O%O%O%P1P1P1O%O%O%O%O%P/O/O/O%O%O%O%O%P3P2P2O%O%O%O%O%O%O'O'K7K7K7K7K7K7K;K;O%O%O%O%O%O%O)O)O%O%O%O%O%P<P;P;O%O%O%O%O%P/P1P1O%O%O%O%O%P/P1P1",
}))
local function kpk(b)
 if b.phase~=0 then return end
 local pawn
 for i=31,88 do
  if b[i]==1 or b[i]==-1 then
   if pawn then return end
   pawn=i
  end
 end
 if not pawn then return 0 end
 local s=b[pawn]
 local reflect=pawn%10>=5
 local function cell(i)
  local r=F(i/10)-2
  local f=i%10-1
  return (s==1 and r or 7-r)*8+(reflect and 7-f or f)
 end
 local p=cell(pawn)
 local x=cell(s==1 and b.wk or b.bk)
 local y=cell(s==1 and b.bk or b.wk)
 local index=(((F(p/8)-1)*4+p%8)*2+(s==b.s and 0 or 1))*512+x*8+F(y/8)
 local i,j=string.byte(kpkIndex,index*2+1,index*2+2)
 local d=string.byte(kpkRows,((i-35)*56+j-35)*8+y%8+1)-48
 if d==0 then return 0 end
 return (826-d)*s*b.s
end

-- Symmetry-normalised retrograde tables generated by tables.cpp.
-- 0 encodes a draw, 1 checkmate, larger codes are distance + 1 in plies.
local majorProbe
do
 local data=table.concat({
  "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000O0O0G0G0G0E0000NOFODOFKDKDI@?0OLONOHOJOHOHM>A0MLONONONOLOFM@?0MJONONONOJOHM>A0KJONONOLOJOFK@?0KHOLOLOLOJMFK>A0IHMHMHMFMHMDK000000000M0G0G0E000000L0FOFMDKDI@GFC0ONOLOJOHOHMBGBG0ONONONOLOFM@EDC0ONONONOJOHMBEBE0ONONOLOJOFK@CBC0OLONOLOJMFKBCBC0MLOHOHOHMDK00000000000K0G0E0000J000J0FODKDI@IDKJK0ONOJOHOHMBIHKFK0ONONOLOFM@IDIHI0ONONOJOHMBGFIFI0ONOLOJOFK@GDGFG0ONOLOJMFKBEDGDG0OLOHOHMDK00000O0000000M0I0000HON000L0HMFM@IDMLOLO0OJMLMHMBIHMLMLM0MLMLMFM@IDMJMLM0MJMJMHMBGFKJMJM0MLKJMFK@GDKHKJK0MJMJMFKBEDIHKHK0MLKHMDK00000I0M0000000K0000HMHOL000J0FK@IDMLOLONO0OJKHKBIHMLONONO0OHKFK@IDMJONONO0OHIHIBGFKJONONO0OHIFI@GDKHOLONO0OHIFIBEDIHMHOLO0OHIDI00000G0I0M0000000000FMFMHOL000F0@IDMLOLOLONO0ODGBIHMLONONONO0OFE@IDMJONONONO0ODGBGFKJONONOLO0ODE@GDKHOLOLONO0OBEBEDIFMHMHOLO0ODC00000G0G0G0K00000000FMFMFKFMJ000@IDMLOJOJOJOLO0MBIHMLONONONOLO0M@IDMJONONONOJO0MBGFKJONONOLOJO0K@GDKHOLOLOLOJM0KBEDIFMHMFMHMJM0K",
  "0000@?>A@?>A@?>A00000O0M0M0K0K0I0ONOLOLOJOJOHOHM0OFONONONONOLOHM0GDOHONONONOLOHM0GFKJONONOLOLOFM0GDKHOLOJOJOJMHM0EDIHMFMHMFKFKDK0000@?>A@?>A@?>A00000Q0Q0O0K0K0I@?0QPQNQHQJQHOHM>A0QNQPQPQNQLOHM@?0OHQPQPQNQLOHM>A0KJQNQNQNQLOFM@?0KHOLOLOLOLOHM>A0IHMHMHMFMHMFM000000>0>?>?>?>?000000000Q0M0K0I@ED000P0LQJQHOHMBEBE0QPQPQNQLOHM@EDC0QPQPQNQLOHMBEBE0QNQNQNQLOFM@CBC0OLONOLOLOHMBCBC0MLOHOHOHMFM0000@000@0>A>?>?00000000000Q0K0I@KJML000P0JQHOHMBKFMFM0QNQNQLOHM@GDIHG0ONONOLOHMBGFIFI0ONONOLOFM@GDGFG0ONOLOLOHMBEDGDG0OLOHOHMFM0000@CB000@0@A>A00000Q0000000O0M@ONOLQP000N0LOJMBOFONQNQ0QLOLOHM@GDOHOLO0OLMLMHMBGFKJMJM0MLMLMFM@GDKHKJK0MLMLMHMBEDIHKHK0MLMHMFM0000@A@A@000@0@A00000M0Q0000000K@MLOLQLQP000J0JKBMFONQPQPQ0QJKHK@GDOHQPQPQ0QJKHKBGFKJQNQNQ0QJKFK@GDKHOLONO0OHKHKBEDIHMHOLO0OHIFI0000@A@A@A@000@000000M0M0Q000000@MLOLOLQLQP000F0BMFONQNQPQNQ0QFG@GDOHQPQPQNQ0ODGBGFKJQNQNQNQ0OFE@GDKHOLOLONO0ODGBEDIFMHMHOLO0ODE0000@A@A@A@A@00000000M0M0K0O0000@KJOLOJQJQJQN000BKFONQNQPQNQLO0O@GDOHQPQPQNQLO0MBGFKJQNQNQNQLO0M@GDKHOLOLOLOLO0MBEDIFMHMFMHMJM0M",
  "0000@GBG@EBE@CBC0000FCBGDCBEBCBC00000O0O0O0O0O0M00L0NONONONOLOLO0MFOLONONONONOHO0GFMJONONOLOLOHO0GDKHOLOJOJOJMHM0EDIHMFMHMFKFKDK0000@EBE@EBE@CBC0000D0BEDCBEBCBC0000000Q0Q0Q0O0M>000P0PQPQNQLOLO>?0QLQPQPQNQNOHO>?0MJQNQNQNQLOHO>?0KHOLOLOLOLOHM>?0IHMHMHMFMHMFM00000EDE@E@E@C@C000000B0DEBEBCBC0E0000000Q0Q0Q0MDEB000P0PQPQLQLO@EDE0QPQPQPQNQHO@EBE0QPQPQPQLQHO@CBC0QLQNQLQLQHM@CBC0MLOHOHOHMFM0000FE0GBEBE@C@C0000D000D0BEBC@C0I0K0000000Q0O0OFIHKJ000P0NQNOLO@IFKHK0QNQNQNOHO@GFIFI0ONONOLOHO@GDGFG0ONOLOLOHM@EDGDG0OLOHOHMFM0000DGDG0GDGBGBE0000DGF000F0DGBE0M0O0O0000000O0OFMLONON000N0NOLO@MFOLONO0ONONOHO@GFMJOJO0OLOLOHO@GDKHKJK0MLMLMHM@EDIHKHK0MLMHMFM0000BGBGFG0GDEBE0000DGFGD000D0DE0M0Q0Q0Q0000000MFMLQPQPQP000L0JM@MFQLQPQPQ0QJMHM@GFMJQPQPQ0QJKHK@GDKHQLQNQ0QJKHK@EDIHMHOLO0OHKFK0000BEBEBGDG0GBE0000DEDEDGF000D00M0Q0Q0Q0Q000000FMLQPQPQPQP000F0@MFQLQPQPQPQ0QFG@GFMJQPQPQPQ0QFG@GDKHQLQLQNQ0QDG@EDIFMHMHOLO0ODE0000BEBEBEBEDE0E0000DEDEDEDED0000M0Q0Q0Q0Q0Q0000FMLQPQNQPQNQP000@MFQLQPQPQPQNQ0Q@GFMJQNQNQNQLQ0O@GDKHOLOLOLOLO0M@EDIFMHMFMHMLM0M",
  "0000@IBI@IBG@GBE0000DKHKDIFIDGDG00J0JKFKHIFIFGDG00000O0O0O0O0O0O00J0NONONONONOLO0KFOJONONOLOLOHO0GDKHOLOJOJOJMHM0EDIHMFMHMFKFKDK0000@KBK@GBG@GBE0000JMFMDIFIDGDG@000L0FMHGFIFGDG0000000Q0O0O0O0O@000P0NQNONONOLO>A0QJQNQNONOLOHO>?0KHOLOLOLOLOHM>?0IHMHMHMFMHMFM00000IFI@I@G@G@E00000KHKFKFIDGDGFED000J0HKFIFGDG0G0000000Q0O0O0OBED000P0NQNONOLOBEBE0QNQNQNOLOHO@CBC0ONONOLOLOHM@C@C0OLOHOHOHMFM0000FK0KFGBG@G@E0000JM0MFIFIDGDGFKJML000H0FIFGDG0K0M0000000Q0M0MFGFIH000P0LQLMLMBGFIFI0QLQLQLMHM@GDGFG0MLMLMLMHM@EDGDG0MLMHMHMHM0000DIHI0IDIBIBI0000HMHM0KHKHKDIFKJMLKJ000J0HKDI0K0O0O0000000O0MFKJONON000N0LOJMBKFOJONO0OLOLOHM@GDKHOJO0OJMJMHM@EDIHKHK0KJKHKHK0000BIBKHK0KFIBI0000HKHKJK0KHIFIFKJKJKJKH000H0HI0K0O0Q0Q0000000KFKJONQPQP000J0JKBKFOJQPQPQ0QJKHK@GDKHQLQNQ0QJKHK@EDIHMHOLO0OHKHK0000BGBIBIHI0IDG0000FKFKHKHK0KFGFKJKJKHKHKJ000F00K0O0O0O0Q000000FKJONONONQP000F0BKFOJONONQNQ0QFG@GDKHOLOLONO0OFG@EDIFMHMHOLO0ODG0000BGBGBGBIFI0I0000FKFIFIFIHI0IFKJIHKFIHIHIH0000K0O0O0O0O0O0000FKJONONONONON000BKFOJONONONOLO0O@GDKHOLOLOLOLO0M@EDIFMHMFMHMLM0M",
  "0000@IBI@IBG@GBE0000DMHMDMFKDKDI0OHOLOLMJMJMHKHK00N0LOLMLMJMJKHK00000O0M0M0M0M0M00L0JMLMJMLKJMLK0MHMLMLMJMJMJMHM0IFMHMFMHMFKFKDK0000@OBO@GBG@GBE0000NOFODOFKDKDI@C0QLQNQHOJMHKHKB000P0NQLOJMJKHK0000000Q0O0M0M0M@000N0LOLMLMLMLM@A0OLOLOLMLMLMHM>A0MJMHMHMFMHMFM00000MFM@M@G@G@E00000OLOFOFMDKDIDGDG0ONOLOJOHKHKDGF000N0NOJOJKHK0G0000000O0O0M0MDGF000N0NOLOLMLMBGDG0ONONOLOLMHMBEBE0OLOHOHOHMFM0000FK0KFKBK@G@E0000JM0OJOFODKDIDIHMLK0ONOJOHOHKHIHMJ000N0NOJOHK0I0K0000000O0O0KDIHKJ000N0LOJMJKBIHKHK0OLOLOJMHKBIDIDI0MJMHMHMHK0000DOHO0OHIBIBI0000HONO0OHMHMFMDOHOLONO0OLOLOHMHONONON000N0LOHM0O0O0O0000000O0OHIHMLON000L0NOHOBIHMLOLO0ONOLOHOBIFMHMHM0OHOHOHM0000BIBMHM0MFKBK0000HMHOLO0OJKFKDOHOLOLONO0OJMHMHONONONON000L0JM0O0O0O0O0000000MHMLONONON000J0JKBMHOLOLONO0OJKHKBIFMHMHOLO0OJKHK0000BGBIBMHM0MDG0000FMFMHMLM0MFGDOHOLOLOLOLO0OFGHONONONONON000F00O0O0O0O0O000000HMLMLMLONOL000F0BMHMLMLOLONO0OFGBIFMFMHMHOLO0ODG0000BGBGBGBKFK0K0000FMFMFKFMJM0MDOHOLOJOJOJMLM0MHONMLONMLOLML0000O0O0O0O0O0O0000HMLKJMLMLMLON000BMHMJMLMLMLOLO0OBIFKFMHMFMHMLM0M",
  "0000@IBI@IBG@GBE0000DMHMDMFKDKDI0IHMLOLOJOJOHOHM0MHOLONONONOLOHO00L0NONONONONOLO00000O0O0O0O0O0O00J0JKHKHIHIHIHI0KFKHKFKHIFIFIDI0000@MBM@GBG@GBE0000LOFODOFKDKDI@A0MLQNQHQJQHOHM@A0QLQPQPQNQLOHO@000P0PQPQNQNOLO0000000Q0Q0Q0O0O@000J0JKJKJKHKHI@A0KJKHKHKFKHKFI00000MFM@M@G@G@E00000QLQFQFMDKDIBGDG0QPQLQJQHQHMBGFG0QPQPQPQLQHOFGD000P0PQPQNQLO0G0000000Q0Q0Q0ODED000L0JMJKJKHKBEDE0MJMHMHKHKFK0000FK0KFKBK@G@E0000JK0OJOFODKDIBIHKJK0QNQJQHQHMBKHKJK0QPQPQLQHOHKJKH000P0PQNQLO0K0K0000000Q0Q0OFIHIH000J0JKJKHKBIFIHI0KJKHKHKHK0000DOHO0OHMBMBI0000HONO0OLOHOFMBIHMLONO0ONOLOHMBMHOLONO0ONOLOHOHMLONON000N0NOLO0M0O0O0000000O0OFKJKJML000J0JKJKBKFKHMJM0MJKHKHK0000BIBMHM0MFKBK0000HMHQLQ0QJKFKBIHMLQLQPQ0QJKHKBMHQLQPQPQ0QJKHKHMLQPQPQP000J0JK0M0Q0Q0Q0000000KFKJKJKJKJ000J0JKBKFKHKHKJK0KJKHK0000BGBIBMHM0MDE0000FMFMHQLQ0QDGBIHMLQLQLQPQ0QFGBMHQLQPQPQPQ0QFGHMLQPQPQPQP000F00M0Q0Q0Q0Q000000FIHKJKJKJKJ000F0BIFKFKHKHKJK0KDG0000BGBGBGBKFK0K0000FMFMFKFMJM0MBIHMLOJQJQJQLO0MBMHQLQNQPQNQLQ0QHMLQPQPQPQPQP0000M0Q0Q0Q0Q0Q0000FIHIHIHKJKJKJ000BIFIFIHKFKHKJK0K",
  "0000@IBI@IBG@GBE0000DMHMDMFKDKDI0GFMLOLOJOJOHOFM0IFMLONONONOLOHM0MHOLONONONOLOHO00L0NONONOLONOLO00000O0O0O0O0O0O00F0DGFEDGDEBEDC0000@MBM@GBG@GBE0000LOFODOFKDKDI@A0MLONQHQJQHOFM@A0MLQNQPQNQLOHM@A0QLQPQPQNQLOHO@000P0NQNQNQNOLO0000000Q0O0O0O0O@000F0FGDGFEDGDE00000MFM@M@G@G@E00000QLQFQFMDKDIBEDE0QPQLQJQHQFMBEDE0QPQPQPQLQHMBGDG0QPQPQPQLQHODGF000P0PQPQNQLO0G0000000Q0Q0Q0OBED000F0FGFGDGDE0000FK0KFKBK@G@E0000JK0OJOFODKDIBGFKJK0ONOJOHOFMBIFKHK0ONONOLOHMBIHKHK0QNQNQLOHOHIHKJ000P0NQNOLO0I0K0000000Q0O0ODGFGF000F0FGFGDG0000DOHO0OHMBMBI0000HONO0OLMHMFMBGFMLONO0OLMLMFMBIFMLONO0OLOLOHMBMHMLONO0ONOLOHOHMLMLON000L0NOLO0M0M0O0000000O0ODGFGFGF000F0FGDG0000BIBMHM0MFIBI0000HMHQLQ0QHKFKBGFMLQLQPQ0QJKFKBIFMLQPQPQ0QJKHKBMHQLQPQPQ0QJKHKHMLQPQPQP000J0JK0M0Q0Q0Q0000000KDEDGFGFGF000F0DG0000BGBIBMHM0MDE0000FMFMHOLO0ODGBGFMLQLQLQNQ0QFEBIFMLQPQPQPQ0QDGBMHOLQPQPQPQ0QFGHMLONQPQPQP000F00M0O0Q0Q0Q000000DEDGFEDGFGF000D00000BGBGBGBKFK0K0000FMFMFKFMJM0MBGFMLOJQJQJQLO0MBIFMLQNQPQNQLQ0MBMHOLQPQPQPQLQ0QHMLONQNQNQPQP0000M0O0O0O0Q0Q0000DCBEDEDGFEDGF000",
  "0000@IBI@IBG@GBE0000DMHMDMFKDKDI0GFMLOLOJOJOHOFM0GFMJONONONOLOHM0GFKJONONONOLOFM0KFMJONONOLOLOHM00J0LOLOJOJOJMJM00000M0M0M0K0K0K0000@KBK@GBG@GBE0000JOFODOFKDKDI@A0MLONQHQJQHOFM@A0MJQNQPQNQLOHM@A0KJQPQPQNQLOFM@A0OJQNQNQNQLOHM@000N0LOLOLOLOJM0000000O0M0M0M0M00000MFM@M@G@G@E00000QLQFQFMDKDIBEDE0QPQLQJQHOFMBEDE0QNQPQNQLOHMBEDE0QPQPQNQLOFMBEDE0QNQPQNQLOHMDED000P0NQLQLOLM0E0000000Q0O0M0M0000FK0KFKBK@G@E0000JI0OJOFODKDIBGFKHK0ONOJOHOFMBGFIFI0ONONOLOHMBGFIHI0ONONOLOFMBIFIHI0ONONOLOHMFIHIH000N0LOLOLM0I0I0000000O0M0M0000DOHO0OHMBMBI0000HONM0OLKHMFKBGFMLOLO0OJMJMFMBGFMJONM0OLMLMHMBGFKJOLO0OLMLMFMBKFMJMLM0OLOLOHMFKJMLML000N0LOLM0K0M0M0000000O0M0000BIBMHM0MFIBI0000HMHQLQ0QHIFIBGFMLOLQPQ0QHIFIBGFMJQNQPQ0QHKHKBGFKJQPQPQ0QJKFKBKFMJQNQPQ0QJKHKFKJMLOLQP000J0JK0K0M0M0Q0000000K0000BGBIBMHM0MDC0000FMFMHOLO0OBEBGFMLOLQLQNQ0ODEBGFMJQNQPQNQ0ODGBGFKJQPQPQNQ0QFEBKFMJQNQPQPQ0QDGFKJMLOLQLQP000F00K0M0M0M0Q0000000000BGBGBGBKFK0K0000FMFMFKFKJK0KBGFMLOJQJQJQJO0MBGFMJQNQPQNQLO0MBGFKJQPQPQNQLO0MBKFKJQNQNQNQLO0OFKJKJOLOLOLON0000K0K0M0M0M0O0000",
  "00000M0M0K0K0K0I0000LMJMJMJMHMHM0000LMLMLMLMLMHM>EBMLMLMLMLMLMFM@EDMHMLMLMLMJMHM>EBIFMLMLMLMJMFK@CBGFMJMLMLMJMFK>CBGDKHMJMJMJMDK00000I0I0I0G0G0E0000DMHMDKFKDKDI0000LMJMJMJMHMHM>=0MLOLOLOLOLMFM<?0MHONONOLOJMHM>=0IFOLOLOLOJMFK<?0GFMJMJMJMJMFK>=0GDKFKDKFKDKDK000000000K0G0G0E000000J0FOFKDKDI00000ONOJOJOHMHM>CBA0OLONOLOLMFM@C@C0ONONOLOJMHM>A@A0OLOLOLOJMFK@A@A0MJMLMLMJMFK>A@A0KHMFMFMDMDK00000000000M0G0E0000J000L0FMDMDI0000JK0MLMLMHMHM>EBKFK0MLMLMLMFM@EDGBG0MLMLMJMHM>EBEDE0MLMLMJMFK@CBEBE0MLMLMJMFK>CBCBC0MJMFMFMDK00000M0000000M0I0000HML000L0HMFK0000LMJM0MJMJMHK>EBMLMLM0MJKJKFK@EDMHMJM0MJKJKHK>EBIFKHK0KJKJKFK@CBGFIFI0KJKJKFK>CBGDGFG0KJKFKDK00000I0M0000000K0000HMHOL000J0FK0000LMLONO0OJKHK>EBMLOLONO0OHKFK@EDMHONONO0OHIHI>EBIFOLOLO0OHIFI@CBGFMJMLM0MHIFI>CBGDKFMLM0MHIDI00000G0I0M0000000000FKFMHML000F00000JMJOLOLO0MDG>EBMLOLONOLO0MFE@EDMHONONOLO0MDG>EBIFOLOLOLO0MDE@CBGFMJMLMLM0MBE>CBGDKDMFMLM0MDC00000G0G0G0K00000000FMFMFMFMJ0000000HMLMJMJMLM0M>EBMLMLMLMLMLM0M@EDMHMLMLMLMJM0M>EBIFMLMLMLMJM0K@CBGFMHMJMLMJM0K>CBGDIDKFMDMJM0K",
  "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000>?>?>?>?>?>?00000O0O0K0K0K0I0000NOJOJOJMHMHM>=0OLONOLOLOLMHM<?0MHONONOLOLMHM>=0IFONOLOLOLMFM<?0GFOJOJOJMJMHM>=0GDKFKDKFKDKDK000000>0>?>?>?>?000000000O0K0K0I000000N0JOJOHOHM>CBA0ONONONOLOHM@C@C0ONONONOLOHM>A@A0ONONOLOLOFM@A@A0OJOLOLOJMHM>A@A0KHMFMFMDMDK0000@000@0>A>?>?00000000000O0M0I0000J000N0LOHMHM>EBKFK0OLOLOLMHM@EDGBG0MLMLMLMHM>EBEDE0MLMLMJMFM@CBEBE0MLMLMJMHK>CBCBC0MJMFMFMDK0000@A@000@0@A>A00000O0000000M0M0000LON000L0LMJM>EBMLOLO0OLMLMHM@EDMHMLM0MJMJMHM>EBIFMHM0MJKJKFK@CBGFIFI0KJKJKHK>CBGDGFG0KJKFKDK0000@A@A@000@0@A00000M0Q0000000K0000LOLQP000J0JK>EBMLONQNQ0QJKHK@EDMHONONO0OJKHK>EBIFONONO0OJKFK@CBGFOJOLO0OHKHK>CBGDKFMLM0MHIDI0000@A@A@A@000@000000K0M0O0000000000JOJOLON000F0>EBMLONONONO0OFG@EDMHONONONO0ODG>EBIFOLONOLO0OFE@CBGFMJOLOLO0MDG>CBGDKDMFMLM0MDE0000@A@A@A@A@00000000M0M0M0O00000000HOLOJOJON000>EBMLONONONOLO0O@EDMHOLONOLOLO0M>EBIFMLOLOLOLM0M@CBGFMHMJMLMLM0M>CBGDIDKFMDMJM0M",
  "0000FEDGDEBEBCBC0000DGBGDEBEBCBC00000O0O0O0M0M0M0MLONONOLOLOLMLM0MDOLONONOLOLMHM0EBMFOLOLOLOLMHM0CBGFMHMJMHMJMHM0CBGDIFKDKDKBKDK0000@G@G@E@E@C@C0000FCBGDCBEBCBC00000Q0Q0Q0O0O0M>=0QPQPQLQNOLOLM<?0QLQPQNQNOLOHM>=0MFQNQLQLOLOHM<?0GFOJOJOJMJMHM>=0GDKFKDKFKDKDK00000EDE@E@E@C@C000000B0DEBEBCBC000000000O0O0O0M>CB000N0NONOLOLM@C@C0ONONONOLOHM>A@A0ONONOLOLOHM@A@A0OJOLOLOJMHM>A@A0KHMFMFMDMDK00004E0EBEBE@C@C0000D000D0BEBC@C00000000000O0M0M>IHKJ000N0LOLMLM@IDKBK0OLOLOLMHM>EBEDE0MLMLMJMHM@CBEBE0MLMLMJMHK>CBCBC0MJMFMFMDK0000BGDG0GDGBGBE0000DGF000F0DGBE00000O0000000M0M>MLONON000L0LMLM@MDOLONO0OLMLMHM>EBMFOHO0OLMLMHM@CBGFIFI0MJMJMHM>CBGDGFG0KJKFKDK0000BGBGFG0GDEBE0000DGFGD000D0DE00000Q0Q0000000M>MLQPQPQP000L0JM@MDQLQPQPQ0QJMHM>EBMFQNQNQ0QJKHK@CBGFOJONO0OJKHK>CBGDKFOLO0OHKDK0000BEBEBGDG0GBE0000DEDEDGF000D000000O0O0Q000000>MLONONONQP000F0@MDOLONONQNQ0QFG>EBMFOLONONO0OFG@CBGFMJOLONO0ODG>CBGDKDMFOLO0ODE0000BEBEBEBEDE0E0000DEDEDEDED00000000O0O0O0O0000>MLONONONONON000@MDOLOLONONONO0O>EBMFMLOLOLOLO0O@CBGFMHMJMLMLM0M>CBGDIDKFMDMLM0M",
  "0000FIFIFIFGDGDE0000HIHIFIFIDGDG0000HIFIHIFIFGDG00000O0O0O0O0M0M00J0NONONOLOLMLM0KBOJOLOLOLOLMHM0CBKFMHMJMHMJMHM0C@GDIFKDKDKBKDK0000@I@I@I@G@G@E0000DIHIDIFIDGDG0000H0FIHIFIFGDG0000000O0O0O0M0M<000N0NONOLOLMLM<=0OJONOLOLOLMHM<=0KFOLOJOJMJMHM<=0GDMFMDMFKDKDK00000IFI@I@G@G@E00000IHIFIFIDGDG000000F0HIFIFGDG0A0000000O0O0O0M@A>000N0NONOLOLM>A@A0ONONOLOLOHM>A>A0OLOLOLOJMHM>A@?0MHMFMFMDMDK00004K0KFGBG@G@E0000JI0KFKFKDGDG0000H000J0FKFGDG0E0I0000000O0K0KBEDIH000N0JOJKJK>EBIDI0OJOJOJKHK>CBEBE0KJKJKJKHK>C@CBC0KJKFKFKDK0000@I@I0IDIBIBI0000HKHK0KHKHKDI0000HKJ000J0HKDI0K0M0O0000000M0MBKJMLON000L0LMJM>KBMJOLO0OLMLMHM>CBKFMFM0MJMJMHM>C@GDGFG0KJKFKDK0000BIBKHK0KFIBI0000HKHKJK0KHIFI0000HKJKJ000H0HI0K0O0Q0Q0000000KBKJONQPQP000J0JK>KBOJQNQPQ0QJKHK>CBKFOLQLQ0QJKHK>C@GDMFMLM0MHKDK0000BGBIBIHI0IDG0000FIFIHKHK0KFG0000HIHIHKJ000F00K0O0O0O0Q000000BKJONONONQP000F0>KBOJOLONQLQ0QFG>CBKFMLOLOLO0MFG>C@GDMDMFMLM0MDG0000BGBGBGBIFI0I0000FKFKFIFIHI0I0000JGFKHIHIH0000K0O0O0O0O0O0000BKJONONONOLOL000>KBOJOLOLOLOLM0M>CBKFMHMJMLMLM0M>C@GDIDKFMDMLM0M",
  "0000FIFIFIFGDGDE0000HKHKFKFKDKDI0000JMJMJMJMHKHK00L0LMJMLKJMJKHK00000M0M0M0M0K0K00H0JKJKJKJKJKJK0IDKHKHKJKHKJKHK0EBIDIFKDKDKBKDK0000@I@I@I@G@G@E0000DMHMDKFKDKDI0000LOJOJMJMHKHK>000N0JOLKJMJKHK0000000O0M0M0K0K>000L0JMJKJKJKJK<?0MHMJMJKJKJKHK>=0IDKFKDKFKDKDK00000KFK@K@G@G@E00000MJMFMFKDKDI00000OLOJOJMHKHKBCB000N0LOJMJKHK0C0000000O0M0K0K@CB000L0JMJKJKJK@C@C0MJMJMJKJKHK>A@A0KJKFKFKDKDK00004I0KFKBK@G@E0000HK0KJKFKDKDI0000JK0MJMJMHKHKDIHKJ000L0JMJKHK0I0K0000000M0K0KBCBGF000L0HMHIHI@CBGBG0MHMHMHIHI>CBCBC0IHIFIFIDI0000@M@M0MHIBIBI0000HMLM0MHMHMFM0000LOLO0OLMLMHMDMLONON000L0LMHM0M0O0O0000000M0MDGFKJML000L0JMFK@GDKHMJM0MJMJMFK>EBIDKFK0KFKFKDK0000BIBMHM0MFKBK0000HMHOLO0OJKFK0000LOLONO0OJMHMDMLONONOL000L0JM0M0O0O0O0000000MDIHKJMLML000J0JK@IDKHMLMLM0MJKHK>EBIDMFMJM0MHKDK0000BGBIBMHM0MDG0000FKFMHMLM0MFG0000JOJOLOLO0OFGDMLONMLOLON000F00M0O0O0O0O000000DIHKJKJKJML000F0@IDKHKJKJMJM0MFG>EBIDKDKFKJK0KDG0000BGBGBGBKFK0K0000FMFMFMFMJM0M0000HMLMJMJMLM0MDMLMLMJMLMLML0000M0M0M0M0M0M0000DIHKJKJKJKJKJ000@IDKHKHKJKJKJK0K>EBIDIDKFKDKJK0K",
  "0000FIFIFIFGDGDE0000HKHKFKFKDKDI0000JOJOJOJMHMHM0KFOLONOLOLOLMHM00J0NONONOLOLMLM00000O0O0O0O0M0M00H0FIHGFIHGFIHG0IDIDIFIDIDIBIDI0000@I@I@I@G@G@E0000DKHKDKFKDKDI0000JQJQJQJMHMHM>A0QLQPQLQLOLMHM@000P0PQNQLOLMLM0000000Q0Q0O0M0M>000J0HKHIHIFIHG>?0KHKFKDIFIDIDI00000KFK@K@G@G@E00000OJOFOFKDKDI00000QNQJQJQHMHMBEBE0QPQPQLQLMHM@ED000P0PQLQLMLM0E0000000Q0Q0M0M@CB000H0JKHKHIHI@C@C0KJKFKFKDIDI00004I0MFMBM@G@E0000HK0MLMFMDMDI0000JI0OLOLOHOHMBGFKHK0ONONOLOHMDGDIH000N0NOLOLM0E0I0000000O0O0M@EDGF000J0HKFIFG@EDGDG0KHKFKFIDG0000@M@M0MHKBKBI0000HOLO0OJMHMFM0000JONM0OLMLMHMBKFOLOLO0OLMLMHMFKJONON000L0LMLM0K0O0O0000000M0MDGFIHIH000H0JKDK@GDIFIHI0KJKFKDK0000BIBMHM0MFKBK0000HMHOLO0OJKFK0000JQLQNQ0QJKHKBKFQLQPQPQ0QJKHKFKJQPQPQP000J0JK0K0Q0Q0Q0000000KDGFKJIHKJ000J0HK@GDKFKFKJK0KHKDK0000BGBIBMHM0MDE0000FKFMHOLO0ODG0000JOJOLONO0OFGBKFOLONONQNQ0QFGFKJONONONQP000F00K0O0O0O0Q000000DIHGFIHKJKH000F0@IDIFIDKFKJK0KDG0000BGBGBGBKFK0K0000FMFMFMFMJM0M0000HOLOJOJOLO0MBKFOLONONONOLO0OFKJONONONONON0000K0O0O0O0O0O0000DIHGFIHGFIHKJ000@IBIDIDIFIDKHK0K",
  "0000FIFIFIFGDGDE0000HKHKFKFKDKDI0000JOJOJOJMHMFM0EDMLONOLOLOLMHM0IDMJOLONOLOLMHM00H0LMLOLOLOLMLM00000M0M0M0M0M0M00B0DCBEBC@CBA@C0000@I@I@I@G@G@E0000DKHKDKFKDKDI0000JOJOJOJMHMFM>?0MLONOLOLOLMHM>?0OJONONOLOLMHM>000N0NOLOLOLMLM0000000O0O0M0M0M>000D0BEDCBEBC@C00000KFK@K@G@G@E00000OJOFOFKDKDI00000ONOJOJOHMFM@CBC0ONONOLOLMHM@CBC0QNQNQLOLMHMBCB000P0NQLOLMLM0C0000000Q0O0M0MBA@000D0DEBEBC@C00004I0MFMBM@G@E0000HK0MLMFMDMDI0000JI0MLMLMHMFM@EDKHK0MLMLMLMHM@GDIFI0OLOLOLMHMDGFGF000N0LOJMJM0G0G0000000O0M0KBCBED000D0DEBE@C0000@M@M0MHKBKBI0000HOLO0OJKHKFK0000JONM0OJMJMFM@EDMLOLO0OLMLMHM@IDMJONM0OLMLMHMDIHMLOL000L0LMLM0I0M0M0000000M0M@CBEDED000D0BEDC0000BIBMHM0MFIBI0000HMHOLO0OHKFK0000JOLONO0OJKFK@EDMLONONO0OJKHK@IDOJONQNQ0QJKHKDIHONONQP000J0JK0I0O0O0Q0000000K@CBCBEDED000B0DC0000BGBIBMHM0MDE0000FKFMHOLO0ODG0000JOJOLONO0OFE@EDMLONONONO0ODG@IDMJONONQNQ0QFGDIHMLOLONQP000F00I0M0M0O0Q000000@CBCBEDCBED000D00000BGBGBGBKFK0K0000FMFMFMFMJM0M0000HOLOJOJOLO0M@EDMLONONONOLO0M@IDMJOLONONOLO0ODIHMLMLOLOLON0000I0M0M0M0M0O0000@CBA@CBCBEDCB000",
  "0000FIFIFIFGDGDE0000HKHKFKFKDKDI0000JOJOJOJMHMFM0EDKJONOLOLOLMHM0EDKHOLONOLOLMFM0IDKHMLOLOLOLMHM00H0JMHMJMHMJMHM00000K0K0K0K0K0K0000@I@I@I@G@G@E0000DKHKDKFKDKDI0000JOJOJOJMHMFM>?0KJONOLOLOLMHM>?0KHOLONOLOLMFM>?0MHONOLOLOLMHM>000L0LOJOJMJMHM0000000M0M0K0K0K00000KFK@K@G@G@E00000OJOFOFKDKDI00000ONOJOJOHMFM@CBC0ONONOLOLMHM@CBC0ONONOLOLMFM@CBC0ONONOLOLMHMBCB000N0LOLOJMJM0C0000000O0M0M0K00004I0MFMBM@G@E0000HI0MLMFMDMDI0000HI0MLMLMHMFM@EDIFI0MLMLMLMHM@EDGDG0MLMLMLMFM@EDGDG0MLMLMJMHMDEDGF000L0LMJMHK0E0G0000000M0M0K0000@M@M0MHKBKBI0000HMLM0MJKHKFK0000JMLM0MJKJKFK@EDKJMLM0MJKJKHK@EDKHMLM0MJMJMFM@IDIHMJM0MLMLMHMDIHIHKJ000L0LMJM0I0I0K0000000M0M0000BIBMHM0MFIBI0000HMHOLO0OHIFI0000JOLONO0OHIFI@EDKJONONO0OHKHK@EDKHONONO0OJKFK@IDKHONONO0OJKHKDIHKJOLON000J0JK0I0K0M0O0000000K0000BGBIBMHM0MDC0000FKFMHMLM0MBE0000JOJOLOLO0MDE@EDKJONONOLO0MDG@EDKHONONOLO0MFE@IDKHOLONOLO0ODGDIHKJMLOLON000F00I0K0M0M0O0000000000BGBGBGBKFK0K0000FMFMFMFKJK0K0000HOLOJOJOJM0M@EDKJONONOLOLM0M@EDKHOLONOLOLM0M@IDKHMLOLOLOLM0MDIHKJMHMJMLML0000I0K0K0K0M0M0000",
  "0000000E0E0E0C0C000000DIDIBIBGBG000000FMHMFMFKDI0EDIFMLMLMJMHKFI0EDIHMLMJMJMHMDI0EBIFMJMJMLKHMDI0CBGFKHKHMHMHMBI0CBGDIFIDIDIBIDI0000000K0K0G0G0G000000JMFMFKFKDK000000LMJMJMJMDK<EDIFMLMLMLMHMFK<EDIHMLMJMJMHMDI<EBIFMJMLMLMHMDI<CBGFKJMJMJMHMBI<CBGDKHKJKJKHKDI0000000E0E0E0C0C000000BMDMBIBGBG000000LMHMFMFKDIBCBC0MLMLMJMHKFI@C@C0MLMLMJMHMDI@A@A0MJMLMLMHMDI@A@A0KJMJMJMHMBI@A@A0KHKFKFKDKDI00000000000G0C0C00000000F0BMBG@G0000000MLMFMFMDIDEDGFE0MLMLMHMFIBEDGBG0MLMJMHMDIBEBEDE0MLMLMHMDIBCBEBE0MJMJMHMBIBCBCBC0KJKFKFKDI0000000000000I0E000000H000H0DKBI000000JK0KJIHKDIDEDIFKJK0KHKHKFIBEDIHKFK0KJIHKDIBEBIFIHI0KHKHKDIBCBGFIFI0KJIHKBIBCBGDGFG0KHKFKDI0000000K0000000I000000FMJ000H0DI000000JMLM0MFIDIDEDIFMLMLM0MFGFGBEDIHMLMLM0MFGDGBEBIFMJMLM0MFGDGBCBGFKJMJM0MFGBGBCBGDKFKJK0KDGDG0000000E0I000000000000DIDKH000B0000000HMHMJM0MDCDEDIFMLMLMLM0MBEBEDIHMLMLMJM0MBCBEBIFMJMLMLM0M@CBCBGFKJMJMJM0MBABCBGDKDKFKJK0K@C0000000E0E0I0000000000DIDIDKH000000000FMHMHMJM0KDEDIFMLMLMLMHM0KBEDIHMLMJMJMHM0IBEBIFMJMLMLMHM0IBCBGFKHMJMJMHM0IBCBGDIDKFKDKHK0I",
  "000000<E<E<E<C<C000000DIDIBIBGBG000000FMHMFMFKDK0KJMLMLMLMJMJMHK0KFMJMLMJMLMJMJK0GFKJMLMJMLMJMJK0GFKJMHMHMHMHMHK0GDKDKFKDIDIBIDI00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000<=<=<=<=<=0000000O0O0I0G0G000000NOHOFMFKDKBCBC0ONOLOJMJMFK@C@C0OLOLOLMJMDK@A@A0MJMLMLMJMFK@A@A0KJMJMJMHMDK@A@A0KHKFKFKDKDI00000000<0<=<=<=00000000000M0G0G00000000L0FMFMDKDEDGFE0MLMLMJMFKBEDGBG0MLMLMJMDKBEBEDE0MLMLMJMFKBCBEBE0MJMJMHMDKBCBCBC0KJKFKFKDI000000>000>0<?>=0000000000000K0I000000L000J0HKDKDEDIFMJM0MHKJKFKBEDIHKFK0KJKJKDKBEBIFIHI0KHKJKFKBCBGFIFI0KJKHKDKBCBGDGFG0KHKFKDI000000>?>000>0>?0000000O0000000I000000JON000H0HIDEDIFONOLO0OHIFIBEDIHOLOLO0MHIDIBEBIFMJMLM0MFIFIBCBGFKJMJM0MFGDGBCBGDKFKJK0KDGDG000000>?>?>000>00000000I0M000000000000HOHOL000D0DEDIFONMLOLM0MBEBEDIHOLOLOLM0MDCBEBIFMJMLMLM0MBEBCBGFKJMJMJM0MBCBCBGDKDKFKJK0K@C000000>?>?>?>0000000000I0I0M0000000000FOHOHML000DEDIFONMLOLMJM0MBEDIHOLOJOLMJM0KBEBIFMJMLMLMJM0KBCBGFKHMJMJMHM0KBCBGDIDKFKDKHK0I",
  "000000BC@C@A@A@A000000BC@C@A@A@A0000000M0M0M0K0K0EBMLMLMLMJMJMHK0EDMHMLMLMLMJMFK0EBIFMJMJMLMJMFK0CBGFKHKHMHMHMDK0CBGDIFIDIDIBIDI000000BC@C@A@A@A000000BC@C@A@A@A0000000O0O0M0K0K<=0ONONOLOJMJMHK<=0OHOLOLOLMJMFK<=0IFMJMLMLMJMFK<=0GFKJMJMJMHMDK<=0GDKFKDKFKDKDI000000>C>C>A>A>A000000BA@C@A@A@A0000000O0O0O0K0K>CBA0ONONOJOJMHK>C@C0ONONOLOJMFK>A@A0OJOLOLOJMFK>A@A0KJMJMJMJMDK>A@A0KHKFKFKDKDK0000000A@A>A>A>A00000000>0@A>A@?00000000000M0M0K>EBGF000L0LMJMHK>EDGBG0MLMLMJMFK>EBEDE0MLMLMJMFK>CBEBE0MJMJMJMDK>CBCBC0KJKFKFKDK0000004C0C@C@C>A000000B000B0@C@A0000000000000M0K>EBMLML000L0JMHK>EDMHMFM0MJMJMFK>EBIFIHI0KHKJKFK>CBGFIFI0KJKJKDK>CBGDGFG0KHKFKDK000000@E@E0E@C@C000000BED000B0@C0000000O0000000I>EBONONON000H0HI>EDOHONONO0OHIFI>EBIFOJOLO0OHIFI>CBGFKJMJM0MFIDI>CBGDKFKJK0KDGDG000000@C@CBC0CBA000000BCBCB000@00000000O0O000000>EBONONONON000D0>EDOHOLONONO0ODE>EBIFMJOLOLO0OBE>CBGFKJMJMLM0MBC>CBGDKDKFMJM0M@C000000@C@C@CBC0C000000BCBCBCB0000000000O0O0O0000>EBMLONMLOLON000>EDMHOLOLOLOJO0O>EBIFMJMLMLMJM0K>CBGFKHMJMJMJM0K>CBGDIDKFKDKHK0K",
  "000000DEBEBEBCBC000000DGDGBEBEBC000000FEBGDEBEBC00000M0M0M0M0M0K00F0LMLMLMLMJMJK0GBMFMLMJMLMJMFK0CBGFMHMHMHMHMFK0C@GDIFIDIDIBIDI000000DEBEBEBCBC000000DGDGBEBEBC000000FEBGDEBEBC0000000M0M0M0M0K<000L0LMLMLMJMJK<=0MFMLMLMLMJMFK<=0GFMJMJMJMHMFK<=0GDKFKDKFKDKDI000000>E>E>E>C>C000000BGDGBEBEBC000000F0BGDEBEBC0A0000000M0M0M0K@A>000L0LMLMJMJK>A@A0MLMLMLMJMFK>A>A0MJMJMJMJMFK>A@?0KHKFKFKDKDK0000000EBE>E>C>C0000000EDEBEBE@C00000000B0DEBEBC0E0E0000000K0K0KBEDEB000J0JKJKJK>EBEDE0KJKJKJKFK>CBEBE0KJKJKJKFK>C@CBC0KJKFKFKDK0000004G0GBC@C>C000000FG0GBGBGBC000000F000F0BGBC0G0I0M0000000K0IBGFIHML000J0HKHI>GBIFMHM0MHKHKFI>CBGFIFI0IHIHIFI>C@GDGFG0IHIFIDI000000@GBG0E@E@E000000FIDI0IDGDG000000FIH000F0DG0G0M0M0O0000000IBGFMLMLON000H0HI>GBMFMLOLO0OHIFI>CBGFMJMJM0MFIFI>C@GDKFKJK0KFGDG000000@E@GDG0GBC000000DGDGFG0GBE000000FGFGF000D00G0M0M0M0M000000BGFMLMLMLML000D0>GBMFMLMLMLM0MDE>CBGFMJMJMJM0MBE>C@GDKDKFKJK0K@C000000@E@E@EDE0E000000DGDGDGDG0G000000FEDGDGF0000G0M0M0M0M0M0000BGFMLMLMLMLML000>GBMFMLMLMLMJM0M>CBGFMHMJMJMJM0K>C@GDIDKFKDKHK0K",
  "000000DEBEBEBCBC000000DIDIBIBGBG000000FKHKFIFIDG00H0JKJKFKHIFIFG00000K0K0K0K0K0K00H0JIHKJIHKJIHK0IDKHKHKHKHKHKFK0EBIDIFIDIDIBIDI000000DEBEBEBCBC000000DIDIBIBGBG000000FMHKFIFIDG>000L0JMFKHIFIFG0000000M0K0K0K0K>000J0HKJKHKJKHK<?0KHKJKJKJKHKFK>=0IDKFKDKFKDKDI000000>E>E>E>C>C000000BMDMBIBGBG000000LMHMFIFIDG4CB000L0FMHIFIFG0C0000000M0K0K0K@CB000L0JMHKJKHK@C@C0MJMJMJKJKFK>A@A0KHKFKFKDKDK0000000GBG>G>C>C0000000IFIBIBG@G0000000MHMFMFIDG4GFGF000L0HMFIFG0G0G0000000M0I0IBCBGF000J0HKHIHI@CBGBG0KHKHKHIFI>CBCBC0IHIFIFIDI0000004I0IDG@G>E000000HM0MFGDGBG000000LM0MFKFKDG4IHMLML000J0FKFG0I0M0M0000000M0GDGFGFKJ000L0FMFG@GDGFKFK0MFMFMFG>EBGDGFG0GFGFGDG000000@IBI0IDG@G000000FKHK0IFIDI000000JMHM0MHIFI4IHMLMLML000H0HI0I0M0M0M0000000IDIHKJMLMJ000H0HI@IDKHMJMLM0MHIFI>EBIDKFMHM0MDIDI000000@E@IDI0I@C000000DIDKHK0KBE000000HMHMJK0KDE4IHMLMLMJMJ000D00I0M0M0M0M000000DIHKJKHKJML000D0@IDKHKJKJMJM0MBE>EBIDKDKFKHK0KDC000000@E@E@IDI0I000000DIDIDIHI0I000000FMHKHKHK0K4IHMLKJMHKHKJ0000I0M0M0M0K0K0000DIHKJIHKJKHKJ000@IDKHKHKJKJKJK0K>EBIDIDKFKDKHK0K",
  "000000DEBEBEBCBC000000DIDIBIBGBG000000FMHMFMFKDK0KFMJMLMLMJMJMFK00J0LMLMLMLMJMJK00000M0M0M0M0M0K00H0FIFGFGFGFGDG0IDIDIFGDGDGBGDG000000DEBEBEBCBC000000DIDIBIBGBG000000FOHOFMFKDK>?0OJONOLOJMJMFK>000N0LOLOLMJMJK0000000O0M0M0M0K>000H0HIHIFIFGDG>?0IHIFIDIFIDGDG000000>E>E>E>C>C000000BODOBIBGBG000000NOHOFOFKDK@EBE0ONONOJOJMFK@ED000N0NOLOJMJK0E0000000O0O0M0K@CB000H0HIHIFIDG@C@C0IHIFIFIDIDG0000000GBG>G>C>C0000000MFMBMBG@G0000000MLMFMFMDK@GFIFI0OLOLOJMFKBGDIH000N0LOJMJK0E0I0000000O0M0K@EDGF000H0HIFIFG@EDGDG0IHIFIFIDG0000004I0IDI@I>E000000HM0MHKDKBI000000LM0MJMHMDK@IFKJMLM0MLMJMFMBIHKHML000J0LMHM0I0I0M0000000M0MDGFIHIH000H0HIDI@GDIFIHI0IHIFIDI000000@KBK0KDG@G000000FOJO0OFIDI000000JONO0OHIFI@KFOJONONO0OHIFIBKJONONON000H0HI0K0O0O0O0000000IDGFIHIHIH000H0HI@GDIFIFIHI0IHIDI000000@E@IDI0I@C000000DIDMHM0MBC000000HOHOLO0OBE@KFMJONONONO0ODEBKJMLOLONON000D00K0M0M0O0O000000DGFGFIHIHIH000B0@GDGFIDIFIHI0IDC000000@E@E@IDI0I000000DIDIDKHK0K000000FOHOHMJM0K@KFMJONMLOLOJO0OBKJMLOLOLOLON0000K0M0M0M0M0O0000DGFGFGFGFIHIH000@GBGDGDGFIDIHI0I",
  "000000DEBEBEBCBC000000DIDIBIBGBG000000FMHMFMFKDK0EDIHMLMLMJMJMDK0IDKHMLMLMLMJMFK00H0JMLMJMLMJMJK00000M0M0M0M0M0K00B0DCBEBC@CBA@C000000DEBEBEBCBC000000DIDIBIBGBG000000FOHOFMFKDK>?0IHONMLOJMJMDK>?0MHOLOLOLMJMFK>000L0LMLMLMJMJK0000000M0M0M0M0K>000D0BEDCBEBC@C000000>E>E>E>C>C000000BODOBIBGBG000000NOHOFMFKDK@CBC0ONOLOJOJMDK@CBC0ONONOLOJMFMBCB000N0NOLOLMJM0C0000000O0O0M0MBA@000D0DEBEBC@C0000000GBG>G>C>C0000000MFMBMBG@G0000000MLMFMFMDK@EDGFG0MLMLMJMDK@GDGFG0MLMLMJMFKDGFGF000L0LMJMJK0G0G0000000M0M0KBCBED000D0DEBE@C0000004I0IDI@I>E000000HM0MHKDKBI000000LM0MJKHKDK@EDIHMLM0MHKJKDK@IDKHMJM0MJMJMFKDIHKJKJ000L0JMHK0I0K0K0000000M0K@CBEDED000D0BEDC000000@KBK0KDG@G000000FMJM0MFGDG000000JOLO0MFIFI@EDIHONOLO0OHIDI@IDMHONONO0OHIFIDIHMLONON000H0HI0I0M0O0O0000000I@CBCBEDED000B0DC000000@E@IDI0I@C000000DIDMHM0MBC000000HOHOLM0MBE@EDIHONOLOLO0ODC@IDMHOLONONO0OBEDIHMLMLONON000D00I0M0M0O0O000000@CBCBEDCBED000D0000000@E@E@IDI0I000000DIDIDKHK0K000000FOHOHMJM0K@EDIHONMLOLMJM0K@IDKHOLOLOLOJO0ODIHKJMLMLMLON0000I0K0M0M0M0O0000@CBA@CBCBEDCB000",
  "000000DEBEBEBCBC000000DIDIBIBGBG000000FMHMFMFKDI0EDIFMLMLMJMHMDK0EDIHMLMJMLMJMFK0IDKHMLMJMLMJMDK00H0JMHMHMHMHMHK00000K0K0I0I0I0I000000DEBEBEBCBC000000DIDIBIBGBG000000FOHOFMFKDI>?0IFONMLOJMHMDK>?0IHOLOJOLMJMFK>?0MHMLMLMLMJMDK>000L0JMJMJMHMHK0000000M0K0K0K0I000000>E>E>E>C>C000000BMDMBIBGBG000000LOHOFMFKDI@CBC0ONMLOJMHMDK@CBC0OLOLOLMJMFK@CBC0OLOLOLMJMDKBCB000N0JOJMJMHK0C0000000O0K0K0K0000000GBG>G>C>C0000000MFMBMBG@G0000000MLMFMFMDI@EDGFE0MLMLMHMDK@EDGDG0MLMLMJMFK@EDGDG0MLMLMJMDKDEDGF000L0JMJMHK0E0G0000000M0K0K0000004I0IDI@I>E000000HM0MHKDKBI000000LK0MJIHKDI@EDIFMJM0MHKHKDK@EDIHKHK0KJKJKFK@IDIHKHK0KHKJKDKDIHIHKJ000J0JKHK0I0I0K0000000K0K000000@KBK0KDG@G000000FMJM0MFGBG000000JOLO0MFGDG@EDIFONMLO0MFGDG@EDIHOLOLO0MFIFI@IDKHMLOLO0OHIDIDIHKJMJON000H0HI0I0K0K0O0000000I000000@E@IDI0I@C000000DIDKHK0KBA000000HOHOJM0M@C@EDIFONMLOLM0MBC@EDIHOLOLOLM0MBE@IDKHMLMLOLO0ODCDIHKJMJMJON000B00I0K0K0K0O000000000000@E@E@IDI0I000000DIDIDIHI0I000000FOHOHMHM0I@EDIFONMLOLMHM0K@EDIHOLOJOLMJM0K@IDIHMLMLMLMJM0MDIHIHMHMJMJML0000I0I0I0K0K0M0000",
  "00000M0M0K0K0K0I0000LMJMJMJMHMHM0000JMLMLMLMLMHM0000JMLMLMLMLMFM<C@KFMLMLMLMJMHM>CBGDMLMLMLMJMFK<C@EBMJMLMLMJMFK>A@CBKFMHMHMHMDK0000000G0G0G0G0E0000F0FMFMFKDKDI0000HMLMHMJMHMHM0000JMLMLMLMLMFM<;0KFMLMLMLMJMHM:=0GDMLMLMLMJMFK<;0EBMJMHMHMHMFK:=0CBKDKDKBIBI@I010000000K0G0G0E000000J0FMFKDKDI00000MLMJMJMHMHM00000MLMLMLMLMFM<A@?0MLMLMLMJMHM>A<A0MLMLMLMJMFK<?>?0MJMJMHMHMFK<?<?0KFKDKDKBI@I010I0000000K0I0E0000H000J0HMDKDI0000HI0MLMJMHMHM0000DI0MLMLMLMFM<A@EBE0MLMLMJMHM>A@C>C0MLMLMHMFK<A@A@A0MLMJMFMFI>A>A>A0MHMDMBK@G010I0M0000000M0I0000HML000L0HMFK0000JMJM0MJMJMHK0000JKHK0KJKJKFK<C@KFKJK0KJKJKHK>CBGDKHK0KJKJKFK<C@EBIDI0KJKJKFK>A@CBEBE0KJKBKDK010I0I0M0000000K0000HMHML000J0FK0000JMLMLM0MJKHK0000JMLMLM0MHKFK<C@KFMLMLM0MHIHI>CBGDMLMLM0MHIFI<C@EBMJMLM0MHIFI>A@CBKDMJM0MHIDI010G0I0I0M0000000000FKHMHML000F00000JMJMLMLM0MDG0000JMLMLMLM0MFE<C@KFMLMLMLM0MDG>CBGDMLMLMLM0MDE<C@EBMHMJMLM0MBE>A@CBIDKBMJM0MDC010G0I0I0I0K00000000FKHKFKFMJ0000000JMJMJMJMLM0M0000JMLMLMLMLM0M<C@KFMLMLMLMJM0M>CBGDMLMLMLMJM0K<C@EBMHMHMHMJM0K>A@CBIDIBIDKHK0K",
  "0?>?>A@?>A@?>A@?00000O0O0M0M0M0M0000NMLOLOLOLMLM0000JOLONOLOLMHM<C@KHMLONOLOLMHM>CBIDMLOLOLOLMFM<C@EBMJMLMLMLMHM>A@CBKFMHMHMHMFM600?>A@?>A@?>A@?00000M0M0M0K0K0I0000HMLOHOJOHMHM0000JOLONOLOLMHM<;0KHONONOLOLMHM:=0IDOLOLOLOLMFM<;0EBMJMHMHMHMHM:=0CBKDKDKBIBI@I254000>0>?>?>?>?000000000O0K0K0I000000N0JOJMHMHM00000OLOLOLMLMHM<A@?0MLMLMLMLMHM>A<A0MLMLMLMLMFM<?>?0MJMJMHMHMHM<?<?0KFKDKDKBI@I276=<000@0>A>?>?00000000000O0K0I0000H000N0JOHMHM0000FI0OLOLOLMHM<A@GBG0MLMLMLMHM>A@C>C0MLMLMHMFM<A@A@A0MLMJMFMFI>A>A>A0MHMDMBK@G2;:CBA@000@0@A>A00000M0000000M0M0000LML000L0LMJM0000JMLM0MLMLMHM<C@KHMJM0MJMJMHM>CBIDKHK0KJKJKFK<C@EBIDI0KJKJKHK>A@CBEBE0KJKBKDK2?>CBA@C@000@0@A00000M0O0000000K0000LOLON000J0JK0000JONONO0OJKHK<C@KHONONO0OJKHK>CBIDOLOLO0OJKFK<C@EBMJMLM0MHKHK>A@CBKDMJM0MHIDI2?>CBA@C@A@000@000000K0M0O0000000000JOJOLON000F00000JONONONO0OFG<C@KHONONONO0ODG>CBIDOLOLOLO0OFE<C@EBMHMJMLM0MDG>A@CBIDKBMJM0MDE2?>A@A@A@A@A@00000000K0K0K0O00000000JMJMJOJON0000000JMLMLONOLO0O<C@KHMLMLOLOLO0M>CBIDMLMLMLMLM0M<C@EBMHMHMHMJM0M>A@CBIDIBIDKHK0K",
  "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000600EBE@EBE@EBC@C0000DEDEDEBEBCBC00000O0O0O0O0M0M0000NOLONOLOLMLM<;0OJONONOLOLMHM:=0KDOLOLOLOLMHM<;0EBMJMHMHMHMHM:=0CBKDKDKBIBI@I25430EDE@E@E@C@C000000B0DEBEBCBC000000000M0M0M0M000000L0LMLMLMLM<A@?0MLMLMLMLMHM>A<A0MLMLMLMLMHM<?>?0MJMJMHMHMHM<?<?0KFKDKDKBI@I254G4G0GBGBG@C@C0000F000F0BGBC@C00000000000O0M0M0000H000N0LOLMLM<A@IBI0OLOLOLMHM>A@C>C0MLMLMHMHM<A@A@A0MLMJMFMFI>A>A>A0MHMDMBK@G254GBGDG0GDGBGBE0000FGF000F0DGBE00000M0000000M0M0000LML000L0LMLM<C@MJMJM0MLMLMHM>CBKDKHK0MLMLMHM<C@EBIDI0MJMJMHM>A@CBEBE0KJKBKDK254GBGDGFG0GDEBE0000FGFGF000D0DE00000O0O0000000K0000NONON000J0JK<C@OJONONO0OJKHK>CBKDOLONO0OJKHK<C@EBMJONO0OJKHK>A@CBKDOJO0OHKDK254GBGDGBGDG0GBE0000FEDGDGF000D000000O0O0O0000000000NONONON000F0<C@OJONONONO0OFG>CBKDOLONONO0OFG<C@EBMHOJONO0ODG>A@CBIDKBOJO0ODE254GBGBGBEBEDE0E0000FEDGDEDED00000000M0O0O0O00000000LMLONONON000<C@MJMLONONOLO0O>CBKDMLOLOLOLO0M<C@EBMHMHMHMJM0M>A@CBIDIBIDKHK0K",
  "654K<KFKFIFIDGDG0000JIHKHIFIFGDG0000HKFKHIFIFGDG00000O0O0O0O0K0K0IHONONONOJOJKJK0I@OHOLOLOJOJKHK0A@IBMHMHMHMHKHK0A@CBIBIBI@IBI@I600G<G@GBG@GBG@E0000FKFKFIFIDGDG0000JGFKHGFIFGDG00000O0O0O0O0M0M<;0ONONONOLOLMLM:=0OHOLOLOLOLMHM<;0IBMJMHMHMHMHM:=0CBKDKDKBIBI@I25430IFI@I@G@G@E00000IHIFIFIDGDG000000F0HIFIFGDG000000000M0M0K0K<?>000L0LMJMJKHK>?<?0MLMLMJMJKHK<?>?0MLMJMHMHKHK<?<?0MFMDMDKBI@I254;4;0GFGBG@G@E0000:I0IFIFIDGDG0000H000H0FIFGDG00000000000O0K0K<EDGF000N0JOJKHK>E@G>G0OJOJOHKHK<A@A@A0KJKJKFKFI>A>A>A0KHKDKBK@G254I<I@I0IDIBIBI0000HKHK0KHKHKDI0000HKJ000J0HKDI00000M0000000M0M<IHMLML000L0LMHM>I@MHMLM0MLMLMHM<A@IBMDM0MHMHMHM>A@CBEBE0IHIBIDI254I<IDKHK0KFIBI0000HKHKJK0KHIFI0000HKJKH000H0HI00000O0O0000000K<IHONONON000J0JK>I@OHONONO0OJKHK<A@IBOJOLO0OJKHK>A@CBKDMJM0MHKDK254G<IDIBIHI0IDG0000FIHIHKHK0KFG0000HIHIHKJ000F000000O0O0O000000<IHONMLONON000F0>I@OHOLONOLO0OFG<A@IBMHOJOLO0MFG>A@CBIDKBMJM0MDG254G<IBIBIBIFI0I0000FIHIFIFIHI0I0000HIFIHIHIH00000000O0O0M0M0000<IHONMLOLMLML000>I@OHOLOLMLMLM0M<A@IBMHMHMHMJM0M>A@CBIDIBIDKHK0K",
  "654I<KFKFKFKDKDI0000HMJMJMJKHKHI0000JMLMJMJMHKHK0000LMJMLMJMJKHK00000M0M0M0M0K0K00F0JKJKJKJKHKHI0G@KFKHKHKHKHKHI0A@GBIBIBI@IBI@I600G<G@GBG@GBG@E0000FMFMFMFKDKDI0000HMLMHMJMHKHK0000L0JMLMJMJKHK0000000M0M0M0K0K:000J0JKJKJKHKHI<;0KFKJKHKHKHKHI:=0GBKDKDKBIBI@I25430KFK@K@G@G@E00000MJMFMFKDKDI00000MLMJMJMHKHK000000J0LMJMJKHK0?0000000M0M0K0K>?<000J0JKJKHKHI<?>?0KJKJKHKHKHI<?<?0KHKDKDKBI@I254;4;0KHKBK@I@E0000:G0KJKHKDKDI0000FI0OJOJOHKHK0000H000N0JOJKHK0A0I0000000O0K0K>A@ED000L0FMFGDG<A@E@E0MFMFMFGDG>A>A>A0GFGDGBG@G254E<E@E0IHIBIBI0000DKDK0MHMHMFM0000JMJM0MLMLMHM0000LML000L0LMHM0G0M0M0000000M0M>GFKJML000L0HMFI<G@KFMJM0MHMHMFI>A@GBKBK0KFIBIDI254I<IDMHM0MFKBK0000HMHOLO0OJKFK0000JOLONO0OJKHK0000LONON000J0JK0G0M0O0O0000000K>GFKJMLML000H0HI<G@KFMJMLM0MHIHI>A@GBKDMHM0MFIDI254G<IDIBMHM0MDG0000FKHMHMLM0MFG0000JMJMLOLO0OFG0000LMLMLON000F00G0M0M0M0O000000>GFKJKJKJML000F0<G@KFKHKJMHM0MFG>A@GBIDKBKHK0IDG254G<IBIBIBKFK0K0000FKHKFKFMJM0M0000JMJMJMJMLM0M0000LKJMLMLML0000G0M0M0M0M0M0000>GFKJKJKJKHKH000<G@KFKHKHKHKHI0I>A@GBIDIBIDIHI0I",
  "654I<KFKFKFKDKDI0000HMJMJMJKHKHI0000JOLOJOJOHMHM0000HONONOLOLMHM00J0NONONOLOLMLM00000O0O0O0O0M0M00D0FGFGFGFGFGFG0EBGDGBGBG@GBG@G600G<G@GBG@GBG@E0000FMFMFMFKDKDI0000HOLOHOJOHMHM0000HONONOLOLMHM<000N0NONOLOLMLM0000000O0O0O0M0M<000H0FIFGFGFGFG:=0IDIDIDGBGBG@G25430KFK@K@G@G@E00000MJMFMFKDKDI00000OLOJOJOHMHM00000ONONOLOLMHM@A@000N0NOLOLMLM0A0000000O0O0M0M<A@000H0FIFGFGFG<A<A0IFIDIDGBG@G254;4;0KHKBK@I@E0000:G0MJMHMDKDI0000FI0MLMJMHMHM0000HG0OLOLOLMHMBEDIF000N0LOLMLM0E0G0000000O0M0M>?>CB000H0DIDEDE>?>C>C0IDIDIBE@E254E<E@E0KHKBKBI0000DKDK0MJMHMFM0000JMJM0MLMLMHM0000HMLM0MLMLMHMBKJMLML000L0LMLM0K0M0M0000000M0M@CBGFIH000H0FIBG>CBGDIFI0IFIBIBG254I<IDMHM0MFKBK0000HMHOLO0OJKFK0000JOLONO0OJKHK0000HONONO0OJKHKBKJONONON000J0JK0K0O0O0O0000000K@EDGFIHIH000F0FG>EBGBIDIHI0IFGDG254G<IDIBMHM0MDE0000FKHMHOLO0ODG0000JOJOLONO0OFG0000HONONONO0OFGBKJONONONON000F00K0O0O0O0O000000@EDGFGFGFIH000F0>EBGBGDGBIFI0IDG254G<IBIBIBKFK0K0000FKHKFKFMJM0M0000JOJOJOJOLO0M0000HONONONOLO0OBKJONOLONONON0000K0O0O0O0O0O0000@EDGFGFGFGFGF000>EBGBGDGBGDGFG0G",
  "654I<KFKFKFKDKDI0000HMJMJMJKHKHI0000JMLOJOJOHMFM0000HMLONOLOLMHM0IBMJMLONOLOLMHM00H0LMLOLOLOLMJM00000M0M0M0M0M0M00B0@C@A>A@?>A@?600G<G@GBG@GBG@E0000FMFMFMFKDKDI0000HMLOHOJOHMFM0000HOLONOLOLMHM<?0OJONONOLOLMHM>000N0LOLOLOLMJM0000000O0M0M0M0M>000B0BC@C@A>A@?25430KFK@K@G@G@E00000MJMFMFKDKDI00000MLMJMJMHMFM00000MLMLMLMLMHM@A@A0OLOLOLMLMHM>A@000N0LOLMLMJM0A0000000O0M0M0M>A@000B0BC@C>A@?254;4;0KHKBK@I@E0000:G0MJMHMDKDI0000FI0MLMJMHMFM0000HG0MLMLMLMHM@CBIFI0OLOLOLMHM@C@GD000N0LOHMHM0A0E0000000O0M0I<A@CB000B0@C>A@?254E<E@E0KHKBKBI0000DKDK0KJKHKFK0000JMJM0MJKJKFK0000HMLK0MJMJMHM@GBMJMJM0MLMLMHMBGFMLML000L0LMJM0G0M0M0000000M0M<?>CBCB000@0BA@C254I<IDMHM0MFIBI0000HMHOLO0OHKFK0000JMLONO0OJKFK0000HOLONO0OJKHK@IBOJONONO0OJKHKBIHONONON000J0JK0I0O0O0O0000000K<?>CBA@CB000B0@C254G<IDIBMHM0MDE0000FKHMHMLM0MDG0000JMJOLOLO0OFE0000HOLONONO0ODG@IBMJONONONO0OFGBIHMLOLONON000F00I0M0M0O0O000000<A@CBA@CBA@000@0254G<IBIBIBKFK0K0000FKHKFKFMJM0M0000JMJMJMJMLM0M0000HMLMLOLOLO0M@IBMJMLMLONOLO0OBIHMLMLMLOLON0000I0M0M0M0M0O0000<A@A@A@CBA@CB000",
  "654I<KFKFKFKDKDI0000HMJMJMJKHKFI0000HMLMJMJMHMFK0000HMLMLMLMJMHM0CBIHMLMLMLMLMFM0EBIFMLMLMLMLMHM00D0HMHMHMHMHMHM00000I0I0I0I0I0I600G<G@GBG@GBG@E0000FMFMFMFKDKDI0000HMLMHMJMHMFK0000HMLMLMLMJMHM<?0IHMLMLMLMLMFM>=0MFMLMLMLMLMHM<000L0JMHMHMHMHM0000000M0K0I0I0I25430KFK@K@G@G@E00000MJMFMFKDKDI00000MLMJMJMHMFK00000MLMLMLMJMHM@A@A0MLMLMLMLMFM>A@A0MLMLMLMLMHM@A@000L0JMHMHMHM0A0000000M0K0I0I254;4;0KHKBK@I@E0000:G0MJMHMDKDI0000FG0MLMJMHMFK0000FG0MLMLMJMHM@CBGDG0MLMLMLMFM>CBEBE0MLMLMHMHM@CBCB000L0JMFMFI0C0C0000000M0K0G254E<E@E0KHKBKBI0000DKDK0KJKHKFK0000HKJK0KJKJKFK0000HKJK0KJKJKHK@CBIHKJK0KJKJKFK>EBIFKJK0MJMJMHKBEDIHKJ000L0JMHK0E0I0K0000000M0K254I<IDMHM0MFIBI0000HMHMLM0MHIFI0000HMLMLM0MHIFI0000HMLMLM0MHIHI@CBIHMLOLO0OHKFK>EBKFMLONO0OJKHKBEDKJMJON000J0HK0E0K0K0O0000000K254G<IDIBMHM0MDC0000FKHMHMLM0MBE0000HMJMLMLM0MDE0000HMLMLMLM0MDG@CBIHMLMLMLM0MFE>EBIFMLMLOLO0ODGBEDIHMHMJON000F00E0I0I0K0O000000254G<IBIBIBKFK0K0000FKHKFKFKJK0K0000HMJMJMJMJM0K0000HMLMLMLMJM0M@CBIHMLMLMLMLM0M>EBIFMLMLMLMLM0MBEDIHMHMHMHMJ0000E0I0I0I0I0K0000",
  "00000I0I0I0G0G0G000000HIFIFIFGDG000000HKHKFKFKDI000000JKJKJKHKFI0A@EBKJKJKJKHKDI0A@EDKHKJKJKHKDI0A@EBIFKFKHKFKBI0A@CBGBGBI@IBI@G0000000K0K0G0G0G000000JKFKFKFKDK000000JMJMJKJKDK000000LKJMJKHKFK:A@EBMJMJMJKHKDI:A@EDKHKJKJKHKDI:A@EBIFKJKJKHKBI:A@CBGFKHKHKHKDI010000000E0E0C0C000000B0DIBIBGBG000000FMHMFKFKDI000000LKJMJKHKFI>?>?0MJMJMJKHKDI>?<?0KHKJKJKHKDI>?>?0IFKJKHKHKBI<?<?0GFKDKBKBI@I01010000000G0C0C00000000F0BKBG@G0000000KJKFKFKDI0000000KJKJKHKFI@A@CBA0KJKJKHKDI>A@C>C0KJKHKHKDI>A@A@A0KHKHKFIBI>A>A>A0IHIDIBI@G01010I0000000I0E000000H000H0DIBI000000LI0MHIHIDI000000HM0MHIHIFI@A@EBIFI0IHIHIDI>A@EDGBG0IHIHIDI>A@EBEDE0IHIHIBI>A@CBEBE0IFIBIDI01010G0K0000000I000000FKJ000H0DI000000JMJM0KFIDI000000LKJM0KFGFG@A@EBMJMJM0KFGDG>A@EDKHKJK0KFGDG>A@EBIFKJK0KFGBG>A@CBGDKDK0KDGDG01010E0E0I000000000000DIDKH000B0000000HMHMJK0KDC000000LKJMJK0KBE@A@EBMJMJMJK0KBC>A@EDKHKJKJK0K@C>A@EBIFKJKJK0KBA>A@CBGDKBKHK0K@C01010E0E0E0I0000000000DIDIDKH000000000FKHKHKJK0K000000JKJKJKHK0K@A@EBKJKJKJKHK0I>A@EDKHKJKJKHK0I>A@EBIFKFKHKHK0I>A@C@GBGBIDIHI0I",
  "054?>=<?>=<?>=<?0000000I0I0I0G0G000000HKHKFKFKDK000000JMJMJKJKFK0A@EBMLKJMJKJKDK0A@EDMHMJMJKJKFK0A@EBIFKFKHKFKDK0A@CBGBGBI@IBI@G400?>=<?>=<?>=<?0000000M0M0K0K0K000000LMJMJKJKHK000000LMJMJKJKFK:A@EBMLMJMJKJKDK:A@EDMHMJMJKJKFK:A@EBIFKJKJKHKDK:A@CBGFKHKHKHKDI25430=<?>=<?>=<?0000000I0I0I0G0G000000FMHMFMFKDK000000LMLMJMJKFK>?>?0MLMJMJMJKDK>?<?0MHMJMJKJKFK>?>?0IFKJKHKHKDK<?<?0GFKDKBKBI@I23254000<0<=<=<=00000000000K0G0G00000000J0FKFKDK0000000KJKJKJKFK@A@CBA0KJKJKJKDK>A@C>C0KJKHKHKFK>A@A@A0KHKHKFIDI>A>A>A0IHIDIBI@G23298A@000>0<?>=0000000000000K0I000000J000J0HKDI000000JK0KHKHKFI@A@EBKFK0KHIHIDI>A@EDGBG0IHIHIFI>A@EBEDE0IHIHIDI>A@CBEBE0IFIBIDI232=<A@?>000>0>?0000000M0000000I000000JML000H0HI000000LMJM0MHIFI@A@EBMLMJM0KHIDI>A@EDMHMJM0KFIFI>A@EBIFKJK0KFGDG>A@CBGDKDK0KDGDG232?>A@?>A>000>00000000I0M000000000000HMHML000D0000000LMLMLM0MBE@A@EBMLMJMJM0MDC>A@EDMHMJMJK0KBE>A@EBIFKJKJK0KBC>A@CBGDKBKHK0K@C232?>?>?>?>?>0000000000I0I0M0000000000FKHKHML000000000JMJMJMJM0M@A@EBMLKJMJKJK0K>A@EDMHMJMJKJK0K>A@EBIFKFKHKHK0K>A@C@GBGBIDIHI0I",
  "054?>E@E>E@A>A@A000000DI@I@I@G@G000000HKHKFKFKDK000000JMJMJKJKHK0GFMLMLMJMJKJKJK0GBMDMJMJMJKJKJK0CBEDKHKFKHKFKHK0CBEDIBIBI@IBI@I0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000025430C@C>C@A>A@A000000BA@C@A@A@A0000000M0M0M0K0K000000LMLMJMJKHK>?>?0MLMLMJMJKFK>?<?0MHMJMJMJKFK>?>?0IFKJKHKHKDK<?<?0GFKDKBKBI@I2325430A@A>A>A>A00000000>0@A>A@?00000000000K0K0K00000000J0JKJKHK@A@CBA0KJKJKJKFK>A@C>C0KJKHKHKFK>A@A@A0KHKHKFIDI>A>A>A0IHIDIBI@G23254C4C0C@C@C>A000000B000B0@C@A0000000000000K0K000000L000J0JKHK@A@EBMFM0MJKJKFK>A@EDGBG0KHKHKFK>A@EBEDE0IHIHIDI>A@CBEBE0IFIBIDI23254C@E@E0E@C@C000000BED000B0@C0000000O0000000I000000LON000H0HI@A@EBMLOLO0OHIFI>A@EDMHMLM0MHIFI>A@EBIFMJM0MFIDI>A@CBGDKDK0KDGDG23254C@CBCBC0CBA000000BCBCB000@00000000M0M000000000000LMLML000D0@A@EBMLMLMLM0MDE>A@EDMHMJMLM0MBE>A@EBIFKJMJM0MBC>A@CBGDKBKHK0K@C23254C@C@C@CBC0C000000BCBCBCB0000000000K0M0M0000000000JMJMLML000@A@EBMLKJMLMJM0M>A@EDMHMJMJMJM0K>A@EBIFKFKHKJK0K>A@C@GBGBIDKHK0K",
  "05454G@G>G@E>E@C000000FGDGDEBEBC000000FGBGDEBEBC0000000M0M0K0K0K0C>MLMLMJMJKJKHK0CBMDMJMJMJKHKFK0C>EBKFKFKHKFKFI0A@CBGBGBI@IBI@G45454G@GBGBEBEBC000000FGDGDEBEBC000000FGBGDEBEBC0000000M0M0K0K0K:;0MLMLMJMJKJKHK:;0MDMJMJMJKHKFK:;0EBKFKHKHKFKFI:;0CBGBIDIBIBI@G25430C@E>E@E>C@C000000BGDGBEBEBC000000FEBGDEBEBC0000000M0M0M0K0K<A@=0MLMLMJMJKHK<A<A0MJMJMJMJKFK<?>=0KFKJKHKHKFK<?<?0GFKDKBKBI@I2325430EBE>E>C>C0000000EDEBEBE@C00000000B0DEBEBC00000000000I0I0I<A>CB000H0HIHIHI<A@C>C0IHIHIHIFI<A>A@A0IHIHIFIFI<?>A>A0IHIDIBI@G23254?4?0CBC@C>C000000>G0GBGBGBC000000F000F0BGBC0000000000000K0I<C>IHKJ000J0HKHI<CBIDKBK0KHKHKFI<C>EBEDE0IHIHIDI<A@CBEBE0IFIBIDI23254G@GBG0E@E@E000000FIDI0IDGDG000000FIH000F0DG0000000O0000000I<C>MLMLON000H0HI<CBMDMJOJO0OHIFI<C>EBKFKJK0KFIFI<A@CBGDKDK0KDGDG23254E@EBGDG0GBC000000DGDGFG0GBE000000FGFGF000D00000000M0M000000<C>MLMLMJMJ000D0<CBMDMJMJMJK0KDE<C>EBKFKJKJK0KBE<A@CBGDKBKHK0K@C23254E@E@E@EDE0E000000DGDGDGDG0G000000FEDGDGF0000000000M0M0K0000<C>MLMLMJMJKJ000<CBMDMJMJMJKJK0K<C>EBKFKFKHKJK0K<A@C@GBGBIDKHK0K",
  "05454I@I>I@G>G@G000000HIFIFIFGDG000000HKHKFIFIDG000000JIFKHIFIFG00000K0K0K0I0I0I00B0HIHIHIHIHIFI0C@IBIHIFIHIFIFI0A@CBIBIBI@IBI@G45454I@IBIBGBGBG000000HIFIFIFGDG000000HKHKFIFIDG000000JIFKHIFIFG0000000K0K0I0I0I:000H0HIHIHIHIFI<;0IBIHIHIHIFIFI:=0CBIBIDIBIBI@G25430C@E>E@E>C@C000000BIDIBIBGBG000000FKHKFIFIDG000000J0FKHIFIFG0?0000000K0I0I0I>?<000H0HIHIHIFI<?>?0IHIHIHIHIFI<?<?0IFIDIBIBI@I2325430GBG>G>C>C0000000IFIBIBG@G0000000IHIFIFIDG00000000F0HIFIFG0A0A0000000I0I0G>A@A@000F0FGFGDG<A@A@A0GFGFGFGDG>A>A>A0GFGDGBG@G23254?4?0GDG@G>E000000>K0KFGDGBG000000JK0KFKFKDG000000J000J0FKFG0C0E0K0000000K0G>CBEDIH000H0DIDE<C@EBIDI0IDIDIDE>A@CBEBE0EDEBEDE23254G@IBI0IDG@G000000FKHK0IFIDI000000JMHM0MHIFI000000JML000H0HI0C0I0K0M0000000I>CBIHIHKJ000H0FI<C@IBIHKHK0KFIFI>A@CBIDIDI0IBGBG23254E@EBIDI0I@C000000DIDKHK0KBE000000HKHKJK0KDE000000JKJKJ000D00C0I0K0K0K000000>CBIHIHIHIH000D0<C@IBIHIHIHI0IBE>A@CBIDIBIFI0IBC23254E@E@E@IDI0I000000DIDIDIHI0I000000FKHKHKHK0K000000JIHKHKJ0000C0I0K0K0K0K0000>CBIHIHIHIHIH000<C@IBIHIFIHIFI0I>A@C@IBIBIDIFI0G",
  "05454I@I>I@G>G@G000000HIFIFIFGDG000000HKHKFKFKDK000000JMJMJKJKFK00D0LMLMJMJKJKJK00000M0M0M0K0K0K00D0FEDGFEDGFEDG0E@GDGBGBG@GBG@G45454I@IBIBGBGBG000000HIFIFIFGDG000000HKHKFKFKDK000000JOJMJKJKFK<000N0LOJMJKJKJK0000000O0M0K0K0K<000F0FGFGDGFEDG:=0GDGBGDGBGBG@G25430C@E>E@E>C@C000000BIDIBIBGBG000000FMHMFKFKDK000000LOJOJKJKFK4?>000N0JOJKJKJK0?0000000O0K0K0K<?>000H0FIFGFGDG<?<?0IFIDIBGBG@G2325430GBG>G>C>C0000000KFKBKBG@G0000000KJKFKFKDK0000000MJMJMJKFK4CBCB000L0JMJKHK0C0C0000000M0K0K>?>CB000F0DGDEDE>?>C>C0GDGDGBE@E23254?4?0IDI@I>E000000>K0KHIDIBI000000JM0MHKHKDK000000LK0MJKJKFK4EDIHMJ000J0JKHK0E0I0K0000000K0K@CBEDGF000H0BIBC>C@EDGDG0IBIBIBC23254G@KBK0KDG@G000000FMJM0MFIDI000000JMLM0MHIFI000000LOLO0OHIFI4EDMLONON000H0HI0E0M0O0O0000000I@CBEDIHIF000F0DG>C@EBIDIHI0IDGDG23254E@EBIDI0I@C000000DIDMHM0MBC000000HMHMLM0MBE000000LMLMLM0MDE4EDMLMLMLML000D00E0M0M0M0M000000@CBGFEDGFIH000B0>C@GBGDGBIFI0IDC23254E@E@E@IDI0I000000DIDIDKHK0K000000FKHMHMJM0K000000JMJMLMJM0M4EDMLMLMJMLML0000E0M0M0M0M0M0000@CBGFEDGFEDGF000>C@G@GBGBGDGFG0G",
  "05454I@I>I@G>G@G000000HIFIFIFGDG000000HKHKFKFKDK000000JMJMJKJKDK0GBKFMLKJMJKJKFK00F0JMJMJMJKJKJK00000K0K0K0K0K0K00B0@C@A>A@?>A<?45454I@IBIBGBGBG000000HIFIFIFGDG000000HKHKFKFKDK000000JMJMJKJKDK<=0MFMLMJMJKJKFK<000L0JMJMJKJKJK0000000M0K0K0K0K<000@0BA@C@A>A<?25430C@E>E@E>C@C000000BIDIBIBGBG000000FMHMFKFKDK000000LMJMJKJKDK>A>A0MLMJMJKJKFK>A@000L0JMJKJKJK0A0000000M0K0K0K>A@000B0@C@A>A<?2325430GBG>G>C>C0000000KFKBKBG@G0000000KJKFKFKDK0000000KJKJKJKDK>CBEBE0KJKJKJKFK@C@ED000J0HKHKHK0A0E0000000K0I0I<A@A@000B0@C>A<?23254?4?0IDI@I>E000000>K0KHIDIBI000000JM0MHIHIDI000000LK0MHKHKDK>GBGFMJM0MJKJKFKBGFGDKH000J0JKFK0G0G0I0000000K0K<?>A@CB000@0BA>C23254G@KBK0KDG@G000000FKJK0KFGDG000000JMJM0MFIFI000000LMLM0MHIDI>GBKFMLMLM0MHIFIBGFKJMLML000H0HI0G0K0M0M0000000I<?>A@A@CB000B0@C23254E@EBIDI0I@C000000DIDKHK0KBC000000HMHMJM0MBE000000LMLMLM0MDC>GBKFMLMLMLM0MBEBGFKJMJMJML000D00G0K0K0K0M000000<?>A@A@CBA@000@023254E@E@E@IDI0I000000DIDIDKHK0K000000FKHKHKJK0K000000JMJMJMJM0K>GBKFMLKJMLMJM0MBGFKJMJMJMJML0000G0K0K0K0K0M0000<?>A@?>A@A@CB000",
  "05454I@I>I@G>G@G000000HIFIFIFGBG000000HKHKFKFKDI000000JMJMJKHKDK0CBEDMLKJMJKJKFK0EBGDMJMJMJKJKDK00D0FKHKFKHKFKHK00000I0I0I0I0I0I45454I@IBIBGBGBG000000HIFIFIFGBG000000HKHKFKFKDI000000JMJMJKHKDK<=0EDMLKJMJKJKFK<=0IDMJMJMJKJKDK<000H0HKHKHKFKHK0000000I0I0I0I0I25430C@E>E@E>C@C000000BIDIBIBGBG000000FMHMFKFKDI000000LMJMJKHKDK>A>A0MLMJMJKJKFK>A@A0MJMJMJKJKDK@A>000J0JKHKHKHK0A0000000K0K0I0I2325430GBG>G>C>C0000000KFKBKBG@G0000000KJKFKFKDI0000000KJKJKHKDK>CBCBC0KJKJKJKFK>CBCBC0KJKHKHKDK@CBCB000H0HKFIFI0C0C0000000I0I0G23254?4?0IDI@I>E000000>K0KHIDIBI000000JK0KHIHIDI000000JK0KHIHIDI>CBEDKHK0KHIHIFI>EBGDIFI0KHKHKDIBEDGFGF000J0HKDI0E0G0G0000000K0I23254G@KBK0KDG@G000000FKJK0KFGBG000000JMJM0KFGDG000000LMJM0KFGDG>CBEDMLMJM0KFIFI>EBIDMJMJM0MHIDIBEDIHKJML000H0HI0E0I0K0M0000000I23254E@EBIDI0I@C000000DIDKHK0KBA000000HMHMJK0K@C000000LMJMJK0KBC>CBEDMLMJMJK0KBE>EBGDMJMJMJK0KDCBEDGFKHKJKJ000B00E0G0I0K0K00000023254E@E@E@IDI0I000000DIDIDIHI0I000000FKHKHKHK0I000000JMJMJKHK0K>CBEDMLKJMJKJK0K>EBGDMJMJMJKJK0KBEDGFKHKFKHKJ0000E0G0I0I0I0K0000",
  "0000010E0E0E0C0C00000000DEBEBEBC01000000DIDIBIBG0E000000FKHKFIBG0EDEDIFKJIHKFIBG0EBEDIHKHKHKFI@G0CBEBIFIFIFIFIBG0CBCBGBGBG@GBG@G0000000E0E0E0C0C40000000DEBEBEBC2=000000DIDIBIBG<;000000FKHKFIBG:=0EDIFKJIHKFIBG<;0EDIHKHKHKFI@G:=0EBIFIHIFIFIBG<;0CBGBIDIBIBG@G050000000G0G0C0C43000000FKBKBEBE2=000000JKDKDIDG<A000000JKHKFIBG>A@EDIFKJKHKFIBG<A<EDIHKHKHKFI@G>?>EBIFIHIHIFIBG<?<CBGDIDIDIDI@G05050000000A0A0A43000000@0@G@G@C25000000BKFKBIBG4C000000JKHKFIBG>CBCBC0KJKHKFIBG<C@C>C0KHKHKFI@G>A@A@A0IHIHIFIBG<A>A>A0IDIDIBI@G0505010000000C0A4300000000B0@G@C250000000IFIBIBG4E0000000IHGFIBG>EDEDGFE0IFIFIBG<EBEDGBG0IHGFI@G>CBEBEDE0IFIFIBG<CBCBEBE0GFGBG@G0505010E0000000E43000000D000D0BE25000000HK0KDEDE4E000000JK0KDEBE>EDEDIFKJK0KDEBE<EBEDIHKHK0KDE@E>CBEBIFKJI0KBEBE<CBCBGDKDK0KDC@E0505010C0G00000043000000BGF000B025000000FKFK0I@C4E000000JKHK0I@A>EDEDIFKJKHK0I>A<EBEDIHKHKHK0I@?>CBEBIFIHIHI0I>A<CBCBGDIBIDI0I<?0505010C0C0E000043000000BEBGD00025000000DIDIFI0G4E000000HKHKFI0G>EDEDIFKJIHKFI0G<EBEDIHKHKHKFI0G>CBEBIFIFIHIFI0G<CBC@GBGBIDIDI0G",
  "00402=<;:=<;:=<;000000000E0E0E0C00000000DIDIBIBG0E000000FKHKFIBI0EDEDIFKJIHKHIDI0EBEDIHKHKHKFIBI0CBEBIFIFIFIFIBG0CBCBGBGBG@GBG@G60076=<;:=<;:=<;070000000E0E0E0C6=000000DIDIBIBG<;000000FKHKFIBI:=0EDIFKJIHKHIDI<;0EDIHKHKHKFIBI:=0EBIFIHIFIFIBG<;0CBGBIDIBIBG@G65470=<;:=<;:=<;070000000K0K0E0E4=000000JKDKDIDI<A000000JKHKHIBI>A@EDIFKJKHKHIDI<A<EDIHKHKHKFIBI>?>EBIFIHIHIFIBG<?<CBGDIDIDIDI@G4767670;:=<;:=<;070000000G0G0G0C45000000BKFKBIBG4C000000JKHKFIBI>CBCBC0KJKHKHIDI<C@C>C0KHKHKFIBI>A@A@A0IHIHIFIBG<A>A>A0IDIDIBI@G4765274000:0<;:=0700000000000G0C4500000000F0BIBG4E0000000IHGFIBG>EDEDGFE0IFIFIDG<EBEDGBG0IHGFIBG>CBEBEDE0IFIFIBG<CBCBEBE0GFGBG@G47652;:?>000<0:=070000000000000G45000000H000F0DG4E000000JK0KFGBG>EDEDIFKJK0KDGDG<EBEDIHKHK0KDEBE>CBEBIFKJI0KBEBE<CBCBGDKDK0KDC@E47652=<?>=<000<0070000000K00000045000000FKJ000@04E000000JKHK0KBA>EDEDIFKJKHK0I@C<EBEDIHKHKHK0I@A>CBEBIFIHIHI0I>A<CBCBGDIBIDI0I<?47652=<=<=<=<000070000000E0I000045000000DIDIH0004E000000HKHKHI0I>EDEDIFKJIHKHI0I<EBEDIHKHKHKFI0I>CBEBIFIFIHIFI0G<CBC@GBGBIDIDI0G",
  "05432=<A>A<A>?<?00000000@E<E>E<C00000000DIDIBIBG00000000FKHKFIDI0GFKJKJKJKHKHIDI0GBKDKHKHKHKHIDI0CBEDIFIFIFIFIDI0CBEDGBGBG@GBG@G65074=<A>A<A>?<?47000000@E<E>E<C0=000000DIDIBIBG<;000000FKHKFIDI:=0KJKJKJKHKHIDI<;0KDKHKHKHKHIDI:=0EDIHIHIFIFIDI<;0EDIBIDIBIBG@G000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000004765470?>?<?>?<?47000000>?<?>?<?650000000K0K0I0G4C000000JKHKFIDI@CBCBC0KJKHKHIDI>C@C>C0KHKHKHIBI>A@A@A0IHIHIFIBI>A>A>A0IDIDIBI@G476527430?>?<?<?4700000000<0>?<?6500000000000I0G4E00000000H0FIDGBEDEDGFE0IFIFIDG>EBEDGBG0IHGFIBG>CBEBEDE0IFIFIBG>CBCBEBE0GFGBG@G4765274A4A0A<A<A47000000@000@0<A650000000000000G4E000000L000F0FGBEDEDIFMJM0MFGDG>EBEDIHKHK0KDGBG>CBEBIFKJI0KBEBE>CBCBGDKDK0KDC@E4765274A>A>A0A>A47000000@A@000@0650000000M0000004E000000JML000B0BEDEDIFKJMJM0M@C>EBEDIHKJKHK0K@A>CBEBIFKHKJK0K>A>CBCBGDIBKDK0K<?4765274A>A>A@A0A47000000@A@A@000650000000I0K00004E000000HKHKJ000BEDEDIFKJKJKHK0K>EBEDIHKHKHKHK0I>CBEBIFIFIHIFI0I>CBC@GBGBIDIDI0G",
  "0543254C>C<C>A<A05000000BC@C@A>A00000000BC>C@A>A000000000K0K0I0I00@0BKJKJKHKHIDI0A@GFKHKHKHKHIDI0A@GBIFIFIFIFIBI0A@CBGBGBG@GBG@G4707454C>C<C>A<A67000000BC@C@A>A67000000BC>C@A>A0;0000000K0K0I0I:=0GBKJKJKHKHIDI<;0GFKHKHKHKHIDI:=0GBIFIHIFIFIBI<;0CBGBIDIBIBG@G4747654C@C>C>A>A65000000BC@C@A>A47000000BC>C@A>A0?0000000K0K0I0I>?>?0KJKJKHKHIDI<?<?0KHKHKHKHIDI>?>?0IFIHIHIFIBI<?<?0GDIDIBIBI@G4545450A>A<A>A<A45000000@E@E@A>A45000000DA>E@A>A0A0000000I0I0I0I>A@EDA0IHIHIHIHI<A@E>E0IHIHIHIDI>A@A@A0IHIHIFIBI<A>A>A0IHIDIBI@G454525430A>A<A>A450000000A@A@A>A4500000000@0@A>A0A00000000000G0G>A@EBGF000F0FGDG<A@EDGBG0GFGFGDG>A@EBEDE0GFGFGBG<A@CBEBE0GDGBG@G4545254A4A0A>?>?45000000@C0C>C>C45000000B000B0>C0A0000000000000G>A@EBKJKJ000F0DG<A@EDKHKHK0KDGDG>A@EBIFIHI0IDEBE<A@CBGDIDI0IDE@E4545254C>C@C0A<A45000000BE@E0E@A45000000BED000@00A0000000K000000>A@EBKJKJKJ000B0<A@EDKHKHKHK0K@C>A@EBIFIHIHI0I>A<A@CBGDIBIDI0I<?4545254C>C>C@C0C45000000BCBCBC0C45000000BCBCB0000A0000000K0K0000>A@EBKJKJKHKH000<A@EDKHKHKHKHI0I>A@EBIFIFIHIFI0I<A@C@GBGBIDIDI0G",
  "0543254E>E<E>C<C05000000DEBEBEBC01000000DGDGBEBE00000000FEBGDEBE00000I0I0I0I0I0G00B0FIHGFIHGFIFG0C@GBIFIFIFIFIBG0A@CBGBGBG@GBG@G4707454E>E<E>C<C65000000DEBEBEBC27000000DGDGBEBE40000000FEBGDEBE0000000I0I0I0I0G:000F0HGFIHGFIFG<;0GBIFIFIFIFIBG:=0CBGBGDGBGBG@G4747654EBE>E>C>C65000000DEBEBEBC27000000DGDGBEBE43000000FEBGDEBE0?0000000I0I0I0G>?<000H0FIHGFIFG<?>?0IFIFIFIFIBG<?<?0GDGDGBGBG@G4545450A>A<A>A<A45000000@E@E@E@C25000000BGDGBEBE43000000F0BGDEBE0A0A0000000G0G0G>A@A@000F0FGFGDG<A@A@A0GFGFGFGBG>A>A>A0GDGDGBG@G454525430C>C<C>A450000000EBE@E@C250000000EDEBEBE4300000000D0DEBE0C0E0E0000000E0E>CBEDED000D0DEDE<C@EBEDE0EDEDEBE>A@CBEBE0EDEBEDE4545254A4A0C@C>C45000000@G0GBEBE25000000FG0GDGDG43000000F000F0DG0C0G0I0K0000000G>CBGFIHKJ000F0BG<C@GBIFKFK0KBGBG>A@CBGDGDG0GBCBC4545254C>GBG0G<?45000000BGFG0G>A25000000FIDI0I@C43000000FIH000B00C0G0I0I0I000000>CBGFIHGFIH000@0<C@GBIFIFIFI0IBA>A@CBGDGBGFG0G<C4545254C>C>EBE0E45000000BEBGDG0G25000000DGDGFG0G43000000FGFGF0000C0G0I0I0I0I0000>CBGFIHGFIHGF000<C@GBIFIFIFIFI0G>A@C@GBGBGDGDG0G",
  "0543254E>E<E>C<C05000000DEBEBEBC01000000DIDIBIBG0E000000FKHKFKDK00D0HKJKJKHKJIDK00000K0K0K0K0K0K00D0DEDEDEDEBEDC0EBEDEBEBE@EBE@E4707454E>E<E>C<C65000000DEBEBEBC2;000000DIDIBIBG:?000000FKHKFKDK>000H0JKJKHKJIDK0000000K0K0K0K0K<000F0FGDGDEBEDC:=0GDGBGDGBEBE@E4747654EBE>E>C>C65000000DEBEBEBC27000000DIDIBIBG4A000000FMHKFKDK4A@000L0JMHKJIDK0A0000000M0K0K0K<A@000F0FGDGBEDC<A<A0GFGDGBGBE@E4545450A>A<A>A<A45000000@E@E@E@C25000000BKDKBIBG4A000000JKHKFIDI4A@CB000J0HKHIDI0A0C0000000K0I0I>?>CB000F0DGDEDE>?>C>C0GDGDGBE@E454525430C>C<C>A450000000GBG@G@C250000000IFIBIBG4A0000000KHKFKDG4A@GFGF000J0FKDG0C0G0G0000000K0G@CBEDGF000F0BGBC>CBEDGDG0GBGBGBC4545254A4A0C@C>C45000000@I0IBEBE25000000HM0MDGBG4A000000LM0MFGDG4A@IHMLML000F0FG0C0I0M0M0000000G@CBEDGFGF000F0@G>CBEBGDGFG0G@G@G4545254C>GBG0G<?45000000BIFI0I>A25000000FKHK0K@A4A000000JMJM0M@C4A@IHKJKJML000B00C0I0K0K0M000000@CBEDEDGFGF000B0>CBEBEDGBGFG0G@C4545254C>C>EBE0E45000000BEBIDI0I25000000DIDIHI0I4A000000HKHKHK0K4A@IHKJKJKJKJ0000C0I0K0K0K0K0000@CBEDEDEDEDGF000>CBE@EBEBEDGDG0G",
  "0543254E>E<E>C<C05000000DEBEBEBC01000000DIDIBIBG0C000000FKHKFIDI0GBGFKJKJKHKHIBI00F0FKHKHKHKHIDI00000I0I0I0I0I0I00B0@C@A>A@?>A<?4707454E>E<E>C<C65000000DEBEBEBC2=000000DIDIBIBG<?000000FKHKFIDI>=0KFKJKJKHKHIBI<000J0HKHKHKHIDI0000000K0I0I0I0I<000@0BA@C@A>A<?4747654EBE>E>C>C65000000DEBEBEBC27000000DIDIBIBG4A000000FKHKFKDI>A@A0MJMJMJKHKBK>A@000L0JMHKJKDK0A0000000M0K0K0K>A@000B0@C@A>A<?4545450A>A<A>A<A45000000@E@E@E@C25000000BKDKBIBG4C000000JKHKFIDI>CBEBE0KJKHKHIBI@C@ED000J0HKHIDI0A0E0000000K0I0I<A@A@000B0@C>A<?454525430C>C<C>A450000000GBG@G@C250000000IFIBIBG4C0000000IHGFIDG>GBGFIFI0IFIFIBGBGFGDIH000H0FIFG0G0G0I0000000I0G<?>A@CB000@0BA<C4545254A4A0C@C>C45000000@I0IBEBE25000000HK0KDEBE4C000000JK0KDGDG>GBIFKJMJM0MFGBGBGFIHKJML000F0FG0G0I0K0M0000000G<?>A@A@CB000B0@C4545254C>GBG0G<?45000000BGFG0G>A25000000FKFK0I@A4C000000JKHK0K@C>GBGFKJKJMJM0MBABGFGFKHKJML000@00G0G0I0K0M000000<?>A@A@CBA@000@04545254C>C>EBE0E45000000BEBGDG0G25000000DIDIFI0I4C000000HKHKHK0I>GBGFKJKJKJKHK0KBGFGFKHKHKHKJ0000G0G0I0I0I0K0000<?>A@?>A@A@CB000",
  "0543254E>E<E>C<C05000000DEBEBEBC01000000DIDIBI@G0C000000FKHKFIBG0CBEDIHKJIHKFIBI0EBGDIHKHKHKHIDI00D0FIFIFIFIFIDI00000G0G0G0G0G0G4707454E>E<E>C<C65000000DEBEBEBC2=000000DIDIBI@G<=000000FKHKFIBG<=0EDIHKJIHKFIBI<=0IDIHKHKHKHIDI<000H0HIHIFIFIDI0000000I0I0I0G0G4747654EBE>E>C>C65000000DEBEBEBC27000000DIDIBI@G4A000000FKHKFIBG>A@A0IHKJKHKFIBI>A@A0KHKJKHKHIDI@A@000J0HKHKFIDI0A0000000K0I0I0G4545450A>A<A>A<A45000000@E@E@E@C25000000BKDKBI@G4C000000JKHKFIBG>CBCBC0KJKHKFIBI>CBCBC0KHKHKHIDI@CBCB000H0HIFIDI0C0C0000000I0I0G454525430C>C<C>A450000000GBG@G@C250000000IFIBI@G4C0000000IHGFIBG>CBEDGFG0IFIFIBG>EBGDGFG0IHGFIDGBEDGFGF000F0FIDG0E0G0G0000000G0G4545254A4A0C@C>C45000000@I0IBEBE25000000HK0KDE@E4C000000JK0KDEBE>CBEDIHKJK0KDEBE>EBIDIHKJK0KDGDGBEDIHIHKJ000F0DG0E0I0I0K0000000G4545254C>GBG0G<?45000000BGFG0G>A25000000FKFK0I@?4C000000JKHK0I>A>CBEDIHKJKHK0I@A>EBGDIHKJKHK0K@CBEDGFIHKHKJ000B00E0G0I0I0K0000004545254C>C>EBE0E45000000BEBGDG0G25000000DIDIFI0G4C000000HKHKFI0G>CBEDIHKJIHKFI0I>EBGDIHKHKHKHK0KBEDGFIFIFIHKJ0000E0G0G0G0I0K0000",
  "00000I0I0I0I0I0I00D0HMHMHMHMHMFM0000HMLMLMLMLMHM0000DMLMLMLMLMFM0000HMJMLMLMJMHM:=<IDMLMLMLMJMFK:=<E@MJMLMLMJMFK:=<A>KFMHMHMHMDK0000000I0I0I0I0I8000H0HKHKHKHKFI0000HMJMJMJMHMHM0000DMLMLMLMLMFM0000HMJMLMLMJMHM:90IDMLMLMLMJMFK8;0E@MHMHMHMHMFK:90A>IDIBI@IBI@I0;0000000K0G0G0E8;:000J0FMFKDKDI00000MLMJMJMHMHM00000MLMLMLMLMFM00000MJMLMLMJMHM:=<;0MLMJMJMHMFK:=8=0MJMHMFKHKFI:;:;0KFKBK@IBI@I0=0A0000000M0I0E8=<C@000L0HMDMDI0000BG0MLMLMHMHM0000FC0MLMLMLMFM0000BG0MLMLMJMHM:=<C>C0MLMLMHMFK:=<?:?0MLMJMDMDI:=<=<=0MHMDMBK@E0C0I0K0000000M0I<CBIHKJ000L0HMFK0000HKJK0MJMJMHK0000DKHK0KJKJKFK0000HKJI0KJKJKHK:=<IDKHK0KJKJKFK:=<E@IDI0KJKHKFK:=<A>E@E0KHKBKDI0E0I0I0M0000000K<EDIHMHML000J0FK0000HMLMLM0MJKHK0000DMLMLM0MHKFK0000HMJMLM0MHIHI:=<IDMLMLM0MHIFI:=<E@MJMLM0MHIFI:=<A>KDMJM0MFIDI0E0G0I0I0M000000<EDIFMHMHML000F00000HMLMLMLM0MDG0000DMLMLMLM0MFE0000HMJMLMLM0MDG:=<IDMLMLMLM0MDE:=<E@MHMHMLM0MBE:=<A>IDIBMHM0MDC0E0G0I0I0I0K0000<EDIFMHMFMFMJ0000000HMLMJMJMLM0M0000DMLMLMLMLM0M0000HMJMLMLMJM0M:=<IDMLMJMJMJM0K:=<E@MHMHMHKJK0K:=<A>IBIBIDKFK0K",
  "00>0>A@?>A@?>A@?00000M0M0M0M0M0M0000LMLOLOLOLMLM0000HMLONOLOLMHM0000FMLONOLOLMHM:=<GDMLOLOLOLMFM:=<E@MJMLMLMLMHM:=<A>KFMHMHMHMFM6000>0@?>A@?>A@?0000000K0K0K0K0I0000J0JMJMJMHMHM0000HMLOLOLOLMHM0000FMLONMLOLMHM:90GDMLOLOLOLMFM8;0E@MHMHMHMHMFM:90A>IDIBI@IBI@I654000@0>A@?>A@?070000000O0K0K0I000000N0JOJMHMHM00000OLOLOLMLMHM00000MLMLMLMLMHM:=<;0MLMJMJMHMFM:=8=0MJMHMFKHKFI:;:;0KFKBK@IBI@I476=<000B0>C>?>?070G0000000O0M0I0000F000N0LOHMHM0000DG0OLOLOLMHM0000BE0MLMLMLMHM:=<C>C0MLMLMHMFM:=<?:?0MLMJMDMDI:=<=<=0MHMDMBK@E4;:CBA@000@0@A>A0;0M0M0000000M0M0000LML000L0LMJM0000HMJM0MLMLMHM0000FKJK0MJMJMHM:=<GDKHK0KJKJKFK:=<E@IDI0KJKHKFK:=<A>E@E0KHKBKDI4?>CBA@CB000@0@A0?0M0M0O0000000K0000LOLON000J0JK0000HONONO0OJKHK0000FOLONO0OJKHK:=<GDMLOLO0OJKFK:=<E@MJMLM0MHKFK:=<A>KDMJM0MFIDI4?>CBA@CBA@000@00?0K0M0M0O0000000000JOLOLON000F00000HONONONO0OFG0000FOLONONO0ODG:=<GDMLOLOLO0OFE:=<E@MHMHMLM0MDG:=<A>IDIBMHM0MDE4?>A@A@A@A@A@0000?0K0M0M0M0O00000000JMLMJOJON0000000HMLMLONOLO0O0000FMLMLOLOLO0M:=<GDMLMJMJMLM0M:=<E@MHMHMHMJM0M:=<A>IBIBIDKFK0K",
  "0C<GBG@GBG@GBG@E0CBGFGFGFGFGDGDE00000M0O0O0O0M0M0000LOLONOLOLMLM0000FONONOLOLMHM:=<GDOLOLOLOLMHM:=<E@MJMLMLMLMHM:=<A>KFMHMHMHMFM:90GBG@GBG@GBG@E8;0GFGFGFGFGDGDE00000M0M0M0M0M0M0000LOLOLOLOLMLM0000FONONOLOLMHM:90GDOLOLOLOLMHM8;0E@MHMHMHMHMFM:90A>IDIBI@IBI@I6;4;0EDEBE@EBC@C8;:000B0DEBEBCBC000000000M0M0M0M000000L0LMLMLMLM00000MLMLMLMLMHM:=<;0MLMJMJMHMHM:=8=0MJMHMFKHKFI:;:;0KFKBK@IBI@I4=6A4A0GBGBG@C@C8=<A@000F0BGBC@C00000000000O0M0M0000D000N0LOLMLM0000BE0OLOLOLMHM:=<C>C0MLMLMHMHM:=<?:?0MLMJMDMDI:=<=<=0MHMDMBK@E4C6GBIDI0IDGBGBE<CBGFIH000F0DGBE00000M0000000M0M0000LKJ000L0LMLM0000FMJM0MLMLMHM:=<GDKHK0MLMLMHM:=<E@IDI0MJMHMFM:=<A>E@E0KHKBKDI4C6GBGDGFG0GDEBE<CBGFGFGF000D0DE00000O0O0000000K0000LONON000J0JK0000FONONO0OJKHK:=<GDOLONO0OJKHK:=<E@MJOLO0OJKFK:=<A>KDMJM0MFKDK4C6GBGDGBGDG0GBE<CBGFEDGDGF000D000000O0O0O0000000000LONONON000F00000FONONONO0OFG:=<GDOLOLONO0OFG:=<E@MHMHOLO0ODG:=<A>IDIBMHM0MDE4C6GBGBGBEBEDE0E<CBGFEDGDEDED00000000M0O0O0O00000000LMLONONON0000000FMLONONOLO0O:=<GDMLOJOJOLO0M:=<E@MHMHMHMJM0M:=<A>IBIBIDKFK0K",
  "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000690I<I@IBI@IBG@G870IHIHIHIFIFGDG0000HIHIHIFIFGDG00000M0M0M0M0K0K0000LMLMLMJMJKHK:90MHMLMLMJMJKHK8;0I@MHMHMHMHKFK:90A>IDIBI@IBI@I69490IFIBI@GBG@E89890IHIFIFIDGDG000000F0HIFIFGDG000000000M0M0K0K000000J0LMJMJKHK:=<;0MLMJMJMHKHK:=8=0MJMHMFKHKFI:;:;0KFKBK@IBI@I4;6;4;0GFGDG@G@E8;:G:G0KFKFKDGDG0000F000J0FKFGDG00000000000O0K0K0000F000N0JOJKHK:=<G>G0OJOJOHKHK:=<?:?0KJKJKDKDI:=<=<=0KHKDKBK@E4;6I<I@I0IDIBIBI8;:KHKHK0KHKHKDI0000JKJ000J0HKDI00000M0000000M0M0000LKJ000L0LMHM:=<MHMJM0MLMLMHM:=<I@KDK0MHMHMFM:=<A>E@E0IHIBIDI4;6I<IDKHK0KFIBI8;:KHKHKJK0KHIFI0000JKJKJ000H0HI00000O0O0000000K0000LONON000J0JK:=<MHOLONO0OJKHK:=<I@MJOLO0OJKFK:=<A>KDMJM0MFKDK4;6G<IDIBIHI0IDG8;:KFKHKHKHK0KFG0000JIHKHKJ000F000000M0M0O0000000000LMLMLON000F0:=<MHMLMLOLO0OFG:=<I@MHMHMLM0MFG:=<A>IDIBMHM0MDG4;6G<IBIBIBIFI0I8;:KFKHKFIFIHI0I0000JIFKHIHIH00000000M0M0M0M00000000LMJMLMLML000:=<MHMLMJMJMLM0M:=<I@MHMHMHMJM0M:=<A>IBIBIDKFK0K",
  "6;6A<KFKHKHKHKFI8;:G@MJMJMJMHKHK0000FMLMLMJMJKHK0000LMJMLMJMJKHK00000M0M0M0M0K0K0GFKJKJKJKJKHKHI0G>KFKHKHKFKFKDI0?<G>I@IBI@IBG@G690A<I@IBI@IBI@I870G@KHKHKHKHKFI0000FMJMJMJMHKHK0000LKJMLKJMJKHK00000M0M0M0M0K0K:90KJKJKJKJKHKHI8;0KFKHKHKHKHKFI:90G>IDIBI@IBI@I69490KFKBK@GBG@E89890MJMFMFKDKDI00000MLMJMJMHKHK000000J0LMJMJKHK000000000M0M0K0K:=<000H0HIFIFGDG:=8=0IHIHIFIFGDG:;:;0IHIBI@IBG@G4;6;4;0KHKDK@I@E8;:?:?0KJKHKDKDI0000>E0MJMJMHKHK0000D000L0JMJKHK00000000000M0K0K:A@ED000J0FKFGDG:A<E:E0KFKFKDGDG:=<=<=0GFGDGBG@E4;6A<E@E0IHIBIBI8;:G@KDK0MHMHMFM0000FMJM0MLMLMHM0000LKJ000L0LMHM00000M0000000M0M:GFKJML000J0HKDI:G<KFMJM0MHKHKDI:=<G>K@K0KDIBIDI4;6A<IDMHM0MFKBK8;:G@MHOLO0OJKFK0000FOLONO0OJKHK0000LONOL000J0JK00000O0O0000000K:GFKJKJKJ000H0HI:G<KFKJKJK0KHIFI:=<G>KDKHK0KFIDI4;6A<IDIBMHM0MDG8;:G@MHMHMLM0MFG0000FMLMLOLO0OFG0000LMLMLON000F000000M0M0O000000:GFKJIHKJKJ000F0:G<KFKHKHKHK0KFG:=<G>IDIBIHI0IDG4;6A<IBIBIBKFK0K8;:G@MHMFMFMJM0M0000FMLMJMJMLM0M0000LMJMLMLML00000000M0M0M0M0000:GFKJIHKHIHIH000:G<KFKHKHIHIHI0I:=<G>IBIBIDIFI0I",
  "6;6A<KFKHKHKHKFI8;:G@MJMJMJMHMHM0000FOLOLOLOLMHM0000HONONOLOLMHM0000LOLONOLOLMLM00000M0O0O0O0M0M00B0FGFGFGFGDGDE0C<GBG@GBG@GBG@E690A<I@IBI@IBI@I870G@KHKHKHKHKFI0000FOJOJOJMHMHM0000HONOLOLOLMHM0000L0LONOLOLMLM0000000O0O0O0M0M8000F0FGFGFGDGDE:90GBGDGBG@GBG@E69490KFKBK@GBG@E89890MJMFMFKDKDI00000MLMJMJMHMHM00000MLMLMLMLMHM000000L0LMLMLMLM0;0000000M0M0M0M:;:000F0DGFEDGDE:;:;0GFGBG@GBG@E4;6;4;0MHMDM@I@E8;:?:?0MLMHMDMDI0000>E0MLMLMHMHM0000DG0OLOLOLMHM0000F000N0LOLMLM0=0G0000000O0M0M<=<A@000H0BIBCBC:=<A<A0IBIBIBC@C4;6A<E@E0KHKBKBI8;:G@IDI0MJMHMFM0000FKHK0MLMLMHM0000HMJM0MLMLMHM0000LKJ000L0LMLM0C0M0M0000000M0M<CBGFIH000F0DGBE:C<GBIFI0IDGBGBE4;6A<IDMHM0MFKBK8;:G@MHOLO0OJKFK0000FOLONO0OJKHK0000HONONO0OJKHK0000LONON000J0JK0C0M0O0O0000000K<CBGFGFIH000D0DE:C<GBGDIFI0IDEDE4;6A<IDIBMHM0MDE8;:G@MHMHOLO0ODG0000FOLOLONO0OFG0000HONONONO0OFG0000LONONON000F00C0M0O0O0O000000<CBGFGFGFGF000D0:C<GBGDGBGDG0GDE4;6A<IBIBIBKFK0K8;:G@MHMFMFMJM0M0000FMLOJOJOLO0M0000HMLONONOLO0O0000LMLONONON0000C0M0M0O0O0O0000<CBGFGFGFGDGD000:C<GBGBGBGDGDE0E",
  "6;6A<KFKHKHKHKFI8;:G@MJMJMJMHMHM0000FMLOLOLOLMFM0000HMLONOLOLMHM0000FMLONOLOLMHM00H0LMLOLOLOLMJM00000M0M0M0M0M0M00@0>A@?>A@?>A@?690A<I@IBI@IBI@I870G@KHKHKHKHKFI0000FMJMJMJMHMFM0000HMLOLOLOLMHM0000FMLONMLOLMHM:000L0LOLOLOLMJM0000000M0M0M0M0M:000B0@C>A@?>A@?69490KFKBK@GBG@E89890MJMFMFKDKDI00000MLMJMJMHMFM00000MLMLMLMLMHM00000OLOLOLMLMHM<=<000N0JOJMHMHM0=0000000O0K0K0I6=<000@0>A@?>A@?4;6;4;0MHMDM@I@E8;:?:?0MLMHMDMDI0000>E0MLMLMHMFM0000DG0MLMLMLMHM0000FE0OLOLOLMHM>A@GD000N0LOHMHM0A0E0000000O0M0I8;:?>000B0@C>A@?4;6A<E@E0KHKBKBI8;:G@IDI0KJKHKFK0000FKHK0KJKJKFK0000HKJK0MJMJMHM0000FMJM0MLMLMHM>GFMLML000L0LMJM0G0M0M0000000M0M8;:CBA@000@0BA>C4;6A<IDMHM0MFIBI8;:G@MHMLM0MHKFK0000FMLOLO0OJKFK0000HOLONO0OJKHK0000FONONO0OJKHK>IHMLOLON000J0JK0I0M0M0O0000000K8?>CBA@CB000B0@C4;6A<IDIBMHM0MDE8;:G@MHMHMLM0MDG0000FMLOLOLO0OFE0000HOLONONO0ODG0000FONONONO0OFG>IHKJOLOLON000F00I0K0M0M0O0000008A@CBA@CBA@000@04;6A<IBIBIBKFK0K8;:G@MHMFMFMJM0M0000FMLMJMJMLM0M0000HMLMLOLOLO0M0000FMLMLONOLO0O>IHKJMLMJOJON0000I0K0M0M0M0O00008A@A@A@A@A@CB000",
  "6;6A<KFKHKHKHKDI8;:G@MJMJMJMHMFK0000FMLMLMLMJMFK0000FMJMLMLMJMHM0000FMLMLMLMLMFM0E@IFMLMLMLMLMHM00D0HMHMHMHMHMFM00000I0I0I0I0I0I690A<I@IBI@IBI@I870G@KHKHKHKHKFI0000FKJMJMJMHMFK0000FMJMLMLMJMHM0000FMLMLMLMLMFM:=0MFMLMLMLMLMHM<000L0HMHMHMHMFM0000000M0I0I0I0I69490KFKBK@GBG@E89890MJMFMFKDKDI00000MLMJMJMHMFK00000MJMLMLMJMHM00000MLMLMLMLMFM<?<?0MLMJMJMHMHM:?>000J0HMFKHKFI0?0000000K0I0I0I4;6;4;0MHMDM@I@E8;:?:?0MLMHMDMDI0000>E0MLMLMHMFK0000DE0MLMLMJMHM0000DE0MLMLMLMFM>A@EBE0MLMLMHMHM<A<C@000L0JMDMDI0=0A0000000M0K0E4;6A<E@E0KHKBKBI8;:G@IDI0KJKHKFK0000FKHK0KJKJKFK0000FKJI0KJKJKHK0000FKHK0KJKJKFK>C@IFKJK0MJMJMHK<CBIHKJ000L0HMFK0C0I0K0000000M0I4;6A<IDMHM0MFIBI8;:G@MHMLM0MHIFI0000FMLMLM0MHIFI0000FMJMLM0MHIHI0000FMLMLM0MHKFK>E@IFMLMLM0MJKHK>EDIHMJML000J0FK0E0I0K0M0000000K4;6A<IDIBMHM0MDC8;:G@MHMHMLM0MBE0000FMLMLMLM0MDE0000FMJMLMLM0MDG0000FMLMLMLM0MFE>E@IFMLMLMLM0MDG>EDIHMHMHML000F00E0I0I0I0M0000004;6A<IBIBIBKFK0K8;:G@MHMFMFKJK0K0000FMLMJMJMJM0K0000FMJMLMLMJM0M0000FMLMLMLMLM0M>E@IFMLMJMJMLM0M>EDIHMHMHMHMJ0000E0I0I0I0I0K0000",
  "00000G0G0G0G0G0E00<0FKFKFKFKDKDK000000JKJKJKJKDK000000HMJMJKHKFK000000LKJMJKHKDI0=<A>MHMJMJKHKDI0=<A@IDKFKFKFKBI0=<A>E@G>G@G>G@G0000000G0G0G0G0E8000F0FKFKFKDKDK000000JKJKJKJKDK000000HMJMJKHKFK000000LKJMJKHKDI8=<A>MHMJMJKHKDI8=<A@IDKJKJKFKBI8=<A>EBKFKFKDKDG090000000G0G0G0E498000F0DIFIDGDG000000HKHKFKFKDI000000HMJMJKHKFI000000LKJMJKHKDI:=<;0MHMJMJKHKDI:=8=0IDKFKFKFKBI:;:;0EBGBG@G>G@G0;0;0000000G0C0C4;:;:000F0BKBGBG0000000KJKFKFKDI0000000KJKJKHKFI0000000KJKJKHKDI<=<?>=0KJKFKFKDI:=<?:?0KFKDKDGBG:=<=<=0GDG@G>E@E0;0A0E0000000I0E4;:A@GD000H0DIBI000000FK0KHIHIDI000000JG0KHIHIFI000000FK0KHIHIDI<=<A>GBG0IHIHIDI:=<A@C>C0IHIFIBI:=<A>A@A0IDIBI@G0=0E0G0K0000000I4=<EDKFKJ000H0DI000000JKJK0KFIDI000000HMJM0KFGFG000000LKJM0KFGDG<=<A>MHMJM0KFGDG:=<A@IDKJK0KFGBG:=<A>E@KBK0KDG@G0=0G0G0G0I0000004=<GFIFKFKH000B0000000HKJKJK0KDC000000HMJMJK0KBE000000LKJMJK0KBC<=<A>MHMJMJK0K@C:=<A@IDKFKHK0KBA:=<A>E@GBIFI0I@C0=0G0G0G0G0I00004=<GFIFIFIDKH000000000HKHKHKJK0K000000HMJMJKHK0K000000LKJMJKHK0I<=<A>MHMJMHKHK0I:=<A@IDKFKFKHI0I:=<A>E@GBG@IFI0I",
  "00:0>=<?>=<?>=<?00000K0K0K0K0K0K000000JMJMJKJKHK000000LKJMJKJKFK000000JMJMJKJKDK0=<A>KHKJKJKHKFK0=<A@IDKFKFKFKDI0=<A>E@G>G@G>G@G6000>0<?>=<?>=<?0000000K0K0K0K0K000000JMJMJKJKHK000000LKJMJKJKFK000000JMJMJKJKDK8=<A>KHKJKJKJKFK8=<A@IDKJKJKFKDK8=<A>EBKFKFKDKDG654000<0>=<?>=<?070000000I0I0G0G000000H0HKFKFKDK000000JKJKJKJKFK000000JKJKJKJKDK:=<;0KHKJKJKHKFK:=8=0IDKFKFKFKDI:;:;0EBGBG@G>G@G47698000>0<?>=<?07090000000K0G0G00000000J0FKFKDK0000000KJKJKJKFK0000000KJKJKJKDK<=<?>=0KJKFKFKDK:=<?:?0KFKDKDGDG:=<=<=0GDG@G>E@E47698A@000@0<A>=07090K0000000K0I000000J000J0HKDI000000HK0KHKHKFI000000FI0IHIHIDI<=<A>GBG0IHIHIFI:=<A@C>C0IHIFIBI:=<A>A@A0IDIBI@G476=<A@?>000>0>?070=0K0M0000000I000000JML000H0HI000000LMJM0MHIFI000000JMJM0KHIDI<=<A>KHKJK0KFIFI:=<A@IDKJK0KFGDG:=<A>E@KBK0KDG@G476?>A@?>A@000>0070?0I0K0M000000000000HMJML000D0000000LMLMLM0MBE000000JMJMJM0MDC<=<A>KHKJKJK0KBE:=<A@IDKFKHK0KBC:=<A>E@GBIFI0I@C476?>?>?>?>?>000070?0I0I0I0M0000000000HKHKHML000000000JKJKJMJM0M000000JKJKJKJK0K<=<A>KHKJKHKJK0K:=<A@IDKFKFKHK0K:=<A>E@GBG@IFI0I",
  "0;4E<E@E>E@E>C@C0;:EDEDEDEBEBCBC0000000M0M0K0K0K000000LKJMJKJKHK000000JMJMJKJKFK0=<A>KHKJKJKHKFK0=<A@IDKFKFKFKDI0=<A>E@G>G@G>G@G690E<E@E>E@E>C@C870EDEDEDEBEBCBC0000000M0M0K0K0K000000LKJMJKJKJK000000JMJMJKJKFK8=<A>KHKJKJKJKFK8=<A@IDKJKJKFKDK8=<A>EBKFKFKDKDG69490CBE>E@E>C@C89890CBEDCBEBCBC0000000K0K0K0K0K000000JKJKJKJKHK000000JKJKJKJKFK:=<;0KHKJKJKHKFK:=8=0IDKFKFKFKDI:;:;0EBGBG@G>G@G4;6;4;0A@A@A>A@A8;:;:000@0@A@A@A00000000000K0K0K00000000J0JKJKHK0000000KJKJKJKFK<=<?>=0KJKFKFKDK:=<?:?0KFKDKDGDG:=<=<=0GDG@G>E@E4;6A8E4E0E@C@C>A8;:A@ED000B0@C@A0000000000000K0K000000H000J0JKHK000000FI0KJKJKFK<=<A>GBG0KHKHKFK:=<A@C>C0IHIFIBI:=<A>A@A0IDIBI@G4;6E8E@EBE0EBC@C8;:EDEDED000B0BC0000000M0000000I000000LML000H0HI000000JMLM0MHIFI<=<A>KHMLM0MHIFI:=<A@IDMJM0MFIDI:=<A>E@KBK0KDG@G4;6E8E@EBEBC0CBC8;:EDEDEBEB000B00000000M0M000000000000LMLML000D0000000JMLMLM0MDE<=<A>KHMJMLM0MBE:=<A@IDKFMHM0MBC:=<A>E@GBIFI0I@C4;6E8E@E@E@CBC0C8;:EDEDEBEBCB0000000000K0M0M0000000000JKJMLML000000000JKJMLMJM0M<=<A>KHKJMHMJM0K:=<A@IDKFKFKHK0K:=<A>E@GBG@IFI0I",
  "0=4G6G@G>G@E>E@C0=<GFIFIDIDEBEBC000000HMDMDIBIBI000000LMHMHIHIFI000000LMHMHIFIFI0CBKJMJMHMHIFIFG0C<K@KFKFKFIFIFG0=<A@G@G>G@G>G@G0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000069490G@G>G@E>E@C69870GFGDGDEBEBC000000FGDGDEBEBC0000000K0K0I0I0G000000JKHKHIFIFG:=<;0KJKHKHIFIFG:=8=0KDKFKFIFIFG:;:;0EBGBG@G>G@G496;4;0EBE@E>C@C698;:90EDEBEBEBC00000000B0DEBEBC00000000000I0I0G00000000F0HIFIFG<=<?>=0IHIFIFIDG:=<?:?0IFIDIDGDG:=<=<=0GDG@G>E@E496;6?4?0CBCBC>C698;:I>I0IBGBGBC000000H000F0BGBC0000000000000K0G000000J000J0FKFG<=<A>KBK0KFKFKFG:=<A@C>C0GFGFGBG:=<A>A@A0GDGBG@G496;6G@GBG0E@E@E698;:IFIDI0IDGDG000000HIH000F0DG0000000M0000000I000000LML000H0HI<=<A>MJMHM0MHIFI:=<A@KDKHK0IFIFI:=<A>E@IBI0IDG@G496;6G@GBGDG0GBC698;:IFIFIFG0GBE000000HGFIF000D00000000M0M000000000000LKJMJ000D0<=<A>MJMJMJK0KDE:=<A@KDKFKHK0KBE:=<A>E@GBIFI0I@C496;6G@G@G@EDE0E698;:GFGDGDGDG0G000000FGDGDGF0000000000K0K0K0000000000JKHKHKJ000<=<A>KJKHKHKHK0K:=<A@KDKFKFIHI0I:=<A>E@GBG@IFI0I",
  "094;6E@G>G@G>G@E098;:KDKFKFIDIDG000000JKHKHIFIFG000000JKFKHIFIFG0000000K0K0I0I0G0?<IHIHIHIFIFGDG0?>I@IFIFIFIBGBG0?<A>G@G>G@G>G@C696;6E@GFGFGDGDG698;:KDKFKFIFIDG000000JKHKHIFIFG000000JKFKHIFIFG0000000K0K0I0I0G:90IHIHIHIFIFGDG8;0I@IFIFIFIBGBG:90A>GBG@G@G>G@C69490E@E>G@G>G@E69870IDIDIFIDGDG000000HKHKFIFIDG000000JIFKHIFIFG0000000K0K0I0I0G:=<;0IHIHIFIFGDG:=8=0IFIFIFIFGDG:;:;0GBGBG@G>G@G496;4;0GBG@G>C@C698;:90IFIBIBGBG0000000IHIFIFIDG00000000F0HIFIFG00000000000I0I0G:=<?>000D0DEBEBC:=<?:?0EDEDEBEBC:=<=<=0EDE@E>E@C496;6?4?0GDGBG>E698;:C>C0GFGDGBG000000BI0KFKFKDG000000H000J0FKFG0000000000000K0G:=<EDIH000F0DGDE:=<E@I>I0IDGDGBE:=<A>A@A0EDEBE@E496;6E@IBI0IDG@G698;:KDKHK0IFIDI000000JMHM0MHIFI000000JML000H0HI0000000M0000000I:=<IHIHKJ000F0DG:=<I@IFKFK0KDGDG:=<A>G@GBG0G@E@E496;6E@GBIDI0I@C698;:IDKFKHK0KBE000000HKJKJK0KDE000000JKJKJ000D00000000K0K000000:=<IHIHIFIF000D0:=<I@IFIFIFG0GBE:=<A>G@GBGFG0GBC496;6E@G@G@IDI0I698;:IDIFIDIHI0I000000HKHKHKHK0K000000JIHKHKJ0000000000K0K0K0000:=<IHIHIFIFGF000:=<I@IFIFIFGDG0G:=<A>G@GBG@GDG0E",
  "094;6E@G>G@G>G@E098;:KDKFKFKDKDK000000JMJMJKJKFK000000LMJMJKJKFK000000LMJMJKJKHK00000M0M0M0K0K0K00>0DEDEDEDEDEBE0?<E>E@E>E@E>E@E696;6E@GFGFGDGDG698;:KDKFKFKFKDK000000JMJMJKJKFK000000LMJMJKJKFK000000LMJMJKJKHK0000000M0M0K0K0K8000D0DEDEDEDEBE:90E>EBE@E@E>E@E69490E@E>G@G>G@E69870IDIDIFIDGDG000000HKHKFKFKDK000000JMJMJKJKFK000000L0JMJKJKHK0;0000000M0K0K0K:;:000D0DEDEDEBE:;:;0EDEBE@E>E@E496;4;0GBG@G>C@C698;:90KFKBKBGBG0000000KJKFKFKDK0000000KJKJKJKFK00000000J0JKJKHK0=0=0000000K0K0K<=<=<000B0BCBCBC:=<=<=0CBC@C>C@C496;6?4?0IDIBI>E698;:C>C0IHIDIBI000000BI0KHKHKDK000000HK0KJKJKFK000000J000J0JKHK0?0A0K0000000K0K<?>A@ED000D0@E@A:?<A>E@E0E@E@E@A496;6E@KBK0KDG@G698;:KDMJM0MFIDI000000JMLM0MHIFI000000LMLM0MHIFI000000LML000H0HI0?0E0M0M0000000I<?>EDEDGF000D0BE:?<E>E@GDG0GBE@E496;6E@GBIDI0I@C698;:IDKFMHM0MBC000000HMJMLM0MBE000000LMLMLM0MDE000000LMLML000D00?0E0M0M0M000000<?>EDEDEDED000B0:?<E>E@EBEDE0EBC496;6E@G@G@IDI0I698;:IDIFIDKHK0K000000HKHMHMJM0K000000JMJMLMJM0M000000LKJMLML0000?0E0M0M0M0M0000<?>EDEDEDEDED000:?<E>E@EBE@EBE0E",
  "094;6E@G>G@G>G@E098;:KDKFKFKDKDK000000JMJMJKJKFK000000LKJMJKJKDK000000JMJMJKJKFK00@0JKJKJKJKHKHK00000K0K0K0K0K0I00>0>?<?>=<?>=<?696;6E@GFGFGDGDG698;:KDKFKFKFKDK000000JMJMJKJKFK000000LKJMJKJKDK000000JMJMJKJKFK:000J0JKJKJKHKHK0000000K0K0K0K0I:000@0>A>?<?>=<?69490E@E>G@G>G@E69870IDIDIFIDGDG000000HKHKFKFKDK000000JKJKJKJKDK000000JKJKJKJKFK4=<000J0JKJKHKHK0=0000000K0K0K0I6=<000@0>A<?>=<?496;4;0GBG@G>C@C698;:90KFKBKBGBG0000000KJKFKFKDK0000000KJKJKJKDK0000000KJKJKJKFK4?>?>000J0FKFKDK0?0?0000000K0G0G8;:?>000>0<?>=<?496;6?4?0IDIBI>E698;:C>C0IHIDIBI000000BI0IHIHIDI000000HK0KHIHIDI000000JI0KHKHKFI4A@EDKH000J0HKFI0A0E0I0000000K0I8;:=<A@000@0>A>?496;6E@KBK0KDG@G698;:KDKJK0KFGDG000000JMJM0KFIFI000000LKJM0KHIDI000000JMJM0MHIFI4A@KJMLML000H0HI0A0K0M0M0000000I8;:=<A@?>000>0@?496;6E@GBIDI0I@C698;:IDKFKHK0KBC000000HMJMJK0KBE000000LMJMJM0MDC000000JMLMLM0MBE4A@KJKJMJML000D00A0K0K0K0M0000008;:?>A@?>A@000@0496;6E@G@G@IDI0I698;:IDIFIDKHK0K000000HKHKHKJK0K000000JKJKJKJK0K000000JKJKJMJM0M4A@KJKJKJKHML0000A0K0K0K0K0M00008;:?>?>?>A@?>000",
  "094;6E@G>G@G>G@E098;:KDKFKFKDKBI000000JKJKJKHKDI000000JKJKJKHKDI000000JKJKJKHKFI0C@GBKJKJKJKHKDI00B0FKFKFKFKFKFI00000G0G0G0G0G0G696;6E@GFGFGDGDG698;:KDKFKFKFKBI000000JKJKJKHKDI000000JKJKJKHKDI000000JKJKJKHKFI:=0IBKJKJKJKHKDI<000H0FKFKFKFKFI0000000I0G0G0G0G69490E@E>G@G>G@E69870IDIDIFIDGBG000000HKHKFKFKDI000000JKJKJKHKDI000000JKJKJKHKFI<?<?0KJKJKJKHKDI:?>000J0FKFKFKFI0?0000000K0G0G0G496;4;0GBG@G>C@C698;:90KFKBKBGBG0000000KJKFKFKDI0000000KJKJKHKDI0000000KJKJKHKFI<?>A>A0KJKFKFKDI<?<A@000F0DKDGDG0=0A0000000G0E0E496;6?4?0IDIBI>E698;:C>C0IHIDIBI000000BI0IHIHIDI000000HI0IHIHIDI000000HI0IHIHIFI<A@CBIFI0IHIHIDI<A>C@GD000H0FIBI0?0A0E0000000I0G496;6E@KBK0KDG@G698;:KDKJK0KFGBG000000JKJK0KFGDG000000JKJK0KFGDG000000JKJK0KFGFG<A@EBKJMJM0MFIDI<A>EDKHML000H0FI0?0E0I0M0000000I496;6E@GBIDI0I@C698;:IDKFKHK0KBA000000HKJKJK0K@C000000JKJKJK0KBC000000JKJKJK0KBE<A@GBKJKJKJK0KDC<A@GFKFKFKH000B00A0G0G0G0I000000496;6E@G@G@IDI0I698;:IDIFIDIHI0I000000HKHKHKHK0I000000JKJKJKHK0I000000JKJKJKHK0K<A@GBKJKJKHKJK0K<A@GFKFKFKFKH0000A0G0G0G0G0I0000",
  "00000E0E0E0E0C0C00>0>EDIDIBIBEBE0?000000HIDIDIDG01000000HIHIFIBG0A000000HIHIFIBG0A@A@CBIHIFIFI@G0A<A@CBIFIDIFGBG0=<A>C@G>G@G>G<G0000000E0E0E0C0C8000@0DIDIBIBEBE89000000HIDIDIDG2;000000HIHIFIBG:9000000HIHIFIBG8;0A@CBIHIFIFI@G:90A@CBIFIDIFGBG8;0A>CBG@G@G>G<G0;0000000E0E0C0C4;:000D0DIBIBEBE4;000000HIDIDIDG2;000000HIHIFIBG:=000000HIHIFIBG:=<A@CBIHIFIFI@G:=8A@CBIFIFIFGBG:;:A>CBGDGDGDG@G0;0=0000000C0C0C4;:=<000B0BEBEBC4;000000DIDIBIBG25000000FIHIFIBG4?000000HIHIFIBG<?>?>?0IFIFIFI@G:?<?:?0GFGDGDGBG:=<=<=0GDG@G>E<E0;0=0?0000000E0A4;:=<?>000D0@G@E4;0000000GFGDGDG250000000GFGFGBG4A0000000GFGFGBG<A@A@CBA0GFGDG@G:A<A@C>C0GDGBGBE:=<A>A@A0EBEBE>C0;0=0C0G0000000E4;:=<CBIF000D0BE4;000000HI0IDEDE25000000HI0IDEBE4A000000HI0IDEBE<A@A@CBIHI0IDE@E:A<A@CBI@I0IBEBE:=<A>C@CBC0C@C@C0;0?0E0E0G0000004;:?>EDGDGF000B04;000000FIFI0I@C25000000HIHI0I@A4A000000HIHI0I>A<A@A@CBIHIFI0I@?:A<A@CBIFIFI0G>A:=<A>C@GBGBG0G<?0;0?0E0E0E0E00004;:?>EDGDGDGD0004;000000FIFIFI0G25000000HIHIFI0G4A000000HIHIFI0G<A@A@CBIHIFIFI0G:A<A@CBIFIDIFG0G:=<A>C>G@G@GDG0G",
  "00:0:=<;:=<;:=<;00000=0I0I0I0E0E00000000HIDIDIDG01000000HIHIFIBI0A000000HIHIHIDI0A@A@CBIHIFIFIBI0A<A@CBIFIDIFGBG0=<A>C@G>G@G>G<G6000<0<=:=<;:=<;0000000I0I0I0E0E40000000HIDIDIDG2;000000HIHIFIBI:9000000HIHIHIDI8;0A@CBIHIFIFIBI:90A@CBIFIDIFGBG8;0A>CBG@G@G>G<G654000<0:=<;:=<;070000000K0K0E0E43000000JIDKDIDI2;000000HKHKHIBI:=000000HIHIHIDI:=<A@CBIHIFIFIBI:=8A@CBIFIFIFGBG:;:A>CBGDGDGDG@G47698000:0<;:=<;07090000000E0E0C43000000D0DIBIBG25000000FIHIFIBG4?000000HIHIFIDG<?>?>?0IFIFIFIBG:?<?:?0GFGDGDGBG:=<=<=0GDG@G>E<E47698;:000<0<=<=07090;0000000G0E4300000000F0DGDG250000000GFGFGBG4A0000000GFGFGDG<A@A@CBA0GFGDGBG:A<A@C>C0GDGBGBE:=<A>A@A0EBEBE>C47698;:?>000>0:?07090;0I0000000G43000000H000F0DG25000000HI0IFGBG4A000000HI0IDGDG<A@A@CBIHI0IDEBE:A<A@CBI@I0IBEBE:=<A>C@CBC0C@C@C47698=<?>=<000<007090=0G0K00000043000000FKJ000@025000000HKHK0KBA4A000000HIHI0I@C<A@A@CBIHIFI0I@A:A<A@CBIFIFI0G>A:=<A>C@GBGBG0G<?47698=<=<=<?>00007090=0G0G0I000043000000FIFIH00025000000HIHIHI0I4A000000HIHIHI0I<A@A@CBIHIFIFI0I:A<A@CBIFIDIFG0G:=<A>C>G@G@GDG0G",
  "0;4=<C<C>C<C>C<A00:0<CBCBCBC@C@A000000000I0I0I0G00000000HIHIFIDI0A000000HIHIHIDI0A@A@CBIHIHIHIBI0A<A@CBIFIDIFIBI0=<A>C@G>G@G>G<G690=4C<C>C<C>C<A870=<CBCBCBC@C@A090000000I0I0I0G6;000000HIHIFIDI:9000000HIHIHIDI8;0A@CBIHIHIHIBI:90A@CBIFIDIFIBI8;0A>CBG@G@G>G<G6;4;0C<C>C<C>C<A8;:90CBCBCBC@C@A0;0000000K0K0I0I4;000000JKHKHKDI:=000000JKJKHKDI:=<A@CBKHKHKHKBI:=8A@CBIFIFIFIBI:;:A>CBGDGDGDG@G4;6=4=0A@A<A>A<A8;:=<;0A@A@A@A@A0;0000000I0I0I0G45000000FIHIFIDG4?000000HIHIFIDG<?>?>?0IFIFIFIBG:?<?:?0GFGDGDGBG:=<=<=0GDG@G>E<E4;6=8?4?0?>?>?<?8;:=<?>000>0>?<?0;00000000000I0G4500000000H0FIDG4A0000000IFIFIDG<A@A@CBA0GFGDGBG:A<A@C>C0GDGBGBE:=<A>A@A0EBEBE>C4;6=8C:C4C0C<A<A8;:=<CBCB000@0<A0;0000000000000G45000000J000F0FG4A000000JK0KFGDG<A@A@CBKHK0KDGBG:A<A@CBI@I0IBEBE:=<A>C@CBC0C@C@C4;6=8C:C>C@C0C>A8;:=<CBCBCB000@00;0000000K00000045000000JKJ000B04A000000JKJK0K@C<A@A@CBKHKHK0K@A:A<A@CBIFIFI0I>A:=<A>C@GBGBG0G<?4;6=8C:C>C@C@A0A8;:=<CBCBC@C@0000;0000000I0K000045000000HIHKJ0004A000000HIHKHK0K<A@A@CBIHIHIHI0I:A<A@CBIFIDIFI0I:=<A>C>G@G@GDG0G",
  "0?4?6E6E>E<C>A<A0?>?>EDEBE@E@A>A00000000DI@I@I>G00000000HIHIFIDG00000000HIFIFIBG0CBEDIHIHIDIFGBG0C<E@IBIFIDIFGBG0=<A@C@G>G@G>G<G690A4E6E>E<C>A<A890A@EDEBE@E@A>A89000000DI@I@I>G0;000000HIHIFIDG:9000000HIFIFIBG8;0EDIHIHIDIFGBG:90E@IBIFIDIFGBG8;0A@CBG@G@G>G<G000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000004;6;4;0C@C<C>A<A6;:;:;0CBC@C@A>A4;000000BC@C@A>A650000000G0G0G0G4?000000FGFGFGBG<?>?>?0GFGDGFGBG:?<?:?0GFGDGDGBG:=<=<=0GDG@G>E<E4;6=6?4?0C@C>C>A6;:=<?>=0CBC@C>C4;00000000@0BC>C6500000000000G0G4A00000000D0FGBG<A@A@CBA0GFGDGBG:A<A@C>C0GDGBGBE:=<A>A@A0EBEBE>C4;6=6?6A4A0A>?>?6;:=<?>E@E0E>C>C4;000000D000B0>C650000000000000G4A000000H000F0DG<A@A@CBIHI0IDGDG:A<A@CBI@I0IBEBE:=<A>C@CBC0C@C@C4;6=6?6E>E@E0C<A6;:=<?>EDEBE0E@A4;000000DED000@0650000000I0000004A000000HIH000B0<A@A@CBIHIFI0I@C:A<A@CBIFIFI0G>A:=<A>C@GBGBG0G<?4;6=6?6E>E@E@C0C6;:=<?>EDEBEBC0C4;000000DEBEB000650000000I0I00004A000000HIHIH000<A@A@CBIHIHIHI0I:A<A@CBIFIDIFI0I:=<A>C>G@G@GDG0G",
  "0=4=6?6E>E<E>C<C0=<=<?>GDGBGBEBE0=000000FGDGDEBE00000000FGBGDEBE000000000G0G0G0E00>0@GFGFGFGDGDE0?>CBGDGBGDGBG>E0?<C>E@E>E@E>E<C670=4?6E>E<E>C<C690=<?>GDGBGBEBE87000000FGDGDEBE69000000FGBGDEBE0;0000000G0G0G0E:;0A@GFGFGFGDGDE:;0A@GDGBGDGBG>E:;0A>EBE@E@E>E<C694=6?6GBGBGBC>C698=<?>GFGBGBEBE89000000FGDGDEBE49000000FGBGDEBE0=0000000G0G0G0E<=<=0GFGFGFGDGDE:=8=0GDGBGDGBG>E:;:;0EBE@E@E>E<C4;6;4;0CBC<C>C<C6;:;:;0EBEBEBEBC4;000000DIDIBEBE45000000HEBIDEBE0?0000000I0I0E0E<?>A@?0EDEDEBEBC:?<A:A0EDEDEBEBC:=<=<=0EDE@E>E<C4;6=6?4?0C@C>C>A6;:=<?>=0EBE@E@E4;0000000EDEDEBE4500000000D0DEBE0?00000000000E0E<?>A@CB000B0BC>C:?<A@C>C0CBCBC>C:=<A>A@A0CBCBC>C4;6=6?6A4A0C@C@C6;:=<?>G@G0GBEBE4;000000FG0GDGDG45000000F000F0DG0?0000000000000G<?>A@GFGF000D0@E:?<A@GBG@G0G@E@E:=<A>C@CBC0C@A@A4;6=6?6E>GBG0G<?6;:=<?>GDGFG0G>A4;000000FIDI0I@C45000000FIH000B00?0000000I000000<?>A@GFGFGF000@0:?<A@GBGDGDG0G@A:=<A>C@EBEBE0E<A4;6=6?6E>E@EBE0E6;:=<?>GDGDGDG0G4;000000FGFGFG0G45000000FGFGF0000?0000000G0G0000<?>A@GFGFGDGD000:?<A@GBGDGDGDE0E:=<A>C>E@E@EBE0E",
  "0=4=6?6E>E<E>C<C0=<=<?>IDIBIBEBE0=000000HIDIDIBG01000000HIHIFIDI00000000HIHIHIDI00000E0I0I0I0I0I00>0@EDCBEDCBE@C0?<A>E@E>E@E>E<C670=4?6E>E<E>C<C690=<?>IDIBIBEBE87000000HIDIDIBG29000000HIHIFIDI40000000HIHIHIDI0000000I0I0I0I0I8000D0DEBEDCBE@C:90E>EBE@E@E>E<C694=6?6GBGBGBC>C698=<?>IFIBIBEBE89000000HIDIDIBG29000000HIHIFIDI43000000HIHIHIDI0;0000000I0I0I0I:;:000D0DEDEBE@C:;:;0EDE@E@E>E<C4;6;4;0CBC<C>C<C6;:;:;0EBEBEBEBC4;000000DIDIBIBG25000000FIHIFIDG43000000H0HIFIDG0=0=0000000I0I0G<=<=<000B0BCBC@C:=<=<=0CBC@C>C<C4;6=6?4?0C@C>C>A6;:=<?>=0GBG@G@E4;0000000GFGDGBG250000000IFIFIDG4300000000H0FIDG0?0A0C0000000I0G<?>A@CB000@0@A@A:?<A>C@C0C@A@A>A4;6=6?6A4A0C@C@C6;:=<?>I@I0IBEBE4;000000HK0KDGBG25000000JK0KFGDG43000000J000F0FG0?0A0C0K0000000G<?>A@CBGF000B0>C:?<A>C@GBG0G>C>C4;6=6?6E>GBG0G<?6;:=<?>GDIFI0I>A4;000000FKHK0K@A25000000JKJK0K@C43000000JKJ000B00?0A0E0K0K000000<?>A@EDCBED000B0:?<A>E@EBEBE0E@C4;6=6?6E>E@EBE0E6;:=<?>GDGDIDI0I4;000000FIFIHI0I25000000HIHKHK0K43000000HIHKJ0000?0A0E0I0I0K0000<?>A@EDCBEDCB000:?<A>E>E@E@EBE0C",
  "0=4=6?6E>E<E>C<C0=<=<?>IDIBIBEBE0=000000HIDIDIBG01000000HIHIFIDI0C000000HIHIHIBI00B0DIHIHIHIHIDI00000I0I0I0I0I0I00>0>?<?>=<?:=<;670=4?6E>E<E>C<C690=<?>IDIBIBEBE87000000HIDIDIBG2;000000HIHIFIDI:=000000HIHIHIBI<000D0HIHIHIHIDI0000000I0I0I0I0I:000@0>A>?<?:=<;694=6?6GBGBGBC>C698=<?>IFIBIBEBE89000000HIDIDIBG29000000HIHIFIDI4?000000HIHIHIBI4?>000H0HIHIHIDI0?0000000I0I0I0I6=<000>0>?<?:=<;4;6;4;0CBC<C>C<C6;:;:;0EBEBEBEBC4;000000DIDIBIBG25000000FIHIFIDG4?000000HIHIFIBG4?>A@000F0FIFIDG0?0A0000000G0G0G8;:?>000>0<?:=<;4;6=6?4?0C@C>C>A6;:=<?>=0GBG@G@E4;0000000GFGDGBG250000000GFGFGDG4A0000000IFIFIBG4A@EDCB000H0DIDG0A0E0E0000000I0E8;:=<?>000@0<A<=4;6=6?6A4A0C@C@C6;:=<?>I@I0IBEBE4;000000HI0IDEBE25000000HK0KDGDG4A000000JK0KFGBG4A@EDIHKJ000F0FG0A0E0I0K0000000G8;:=<?>?>000>0:?4;6=6?6E>GBG0G<?6;:=<?>GDGFG0G>A4;000000FIFI0I@A25000000HKHK0I@C4A000000JKHK0KBA4A@EDIHKHKJ000@00A0E0I0I0K0000008;:=<?>?>A@000<04;6=6?6E>E@EBE0E6;:=<?>GDGDGDG0G4;000000FIFIFI0I25000000HIHIHI0I4A000000HIHKHK0K4A@EDIHIHIHKJ0000A0E0I0I0I0K00008;:=<?>=<?>?>000",
  "0=4=6?6E>E<E>C<C0=<=<?>IDIBIBEBE0=000000HIDIDI@G01000000HIHIFIBG0A000000HIHIFIBG0C@EBGFIHIFIFIDG00B0DGDIFIDIFGBG00000E0G0G0G0G0G670=4?6E>E<E>C<C690=<?>IDIBIBEBE87000000HIDIDI@G2;000000HIHIFIBG:;000000HIHIFIBG:;0EBGFIHIFIFIDG:000D0DIFIDIFGBG0000000G0G0G0G0G694=6?6GBGBGBC>C698=<?>IFIBIBEBE89000000HIDIDI@G29000000HIHIFIBG4?000000HIHIFIBG<?>?0IFIHIFIFIDG:?>000H0FIFIFGBG0?0000000I0G0G0G4;6;4;0CBC<C>C<C6;:;:;0EBEBEBEBC4;000000DIDIBI@G25000000FIHIFIBG4?000000HIHIFIBG<?>A@A0IFIFIFIDG<?<A@000F0DGDGBG0=0A0000000G0E0E4;6=6?4?0C@C>C>A6;:=<?>=0GBG@G@E4;0000000GFGDG@G250000000GFGFGBG4A0000000GFGFGBG<A@CBEBE0GFGDGDG<A>C@ED000D0BGBE0?0A0E0000000E0C4;6=6?6A4A0C@C@C6;:=<?>I@I0IBEBE4;000000HI0IDE@E25000000HI0IDEBE4A000000HI0IDEBE<A@CBGFIHI0IDGDG<A>CBGBIH000F0BG0?0C0C0I0000000G4;6=6?6E>GBG0G<?6;:=<?>GDGFG0G>A4;000000FIFI0I@?25000000HIHI0I>A4A000000HIHI0I@A<A@CBGFIHIFI0I@C<A@CBGDIFIH000B00A0C0E0G0I0000004;6=6?6E>E@EBE0E6;:=<?>GDGDGDG0G4;000000FIFIFI0G25000000HIHIFI0G4A000000HIHIFI0G<A@CBGFIHIFIFI0G<A@CBGDIFIDIF0000A0C0E0G0G0G0000",
  "00000C0C0C0C0C0?00B0@C>CBEBE>E>A0C@C000000DE@E@C0C>C000000DGBG@C0CBE000000FGBG>C0CBEDEDGFGFGBG@C0C>E@EBGBGBGBG>C0?>A@C@C>C@C>C<C0000000C0C0C0C0?:000@0>CBEBE>E>A:=0A000000DE@E@C<;0=000000DGBG@C:=0E000000FGBG>C8;0EDGFGFGFGBG@C:90E@GBGBGBGBG>C8;0A@CBC@C@C>C<C0?0000000C0C0C0?4A>000B0BEBE>E>A<A@?000000DE@E@C<C>C000000DGBG@C:CBA000000FGBG>C:C@C0GFGFGFGBG@C:A>A0G@GBGBGBG>C:?>?0CBC@C@C>C<C0?0A0000000C0C0?4A>A@000B0BE>E>A6A@A000000DE@E@C6C>C000000DGBG@C6CBA000000FGBG>C<C@C@GFGFGDGBG@C:A<A<GBGBGBGBE>C<=<=<CBCBCBCBC<C0?0A0C0000000A0A4A>A@CB000@0@C>C6A@A000000BEBE>E6A>A000000DGDG@E6C@E000000FEBG>E<CBEDCBE0GDG@G@C:C>E@E>E0EDEBE>C<?>A@A@A0EBE>E<C0?0A0A0A0000000A4A>A@A>A@000@0>A6A@A0000000C@C@C6A>A0000000CBC@C6C@E0000000IBC>C<CBEDGFIHG0I@C@C:C>E@GBI@I0IBA>C<?>A@C@CBC0C@C<C0?0A0A0C0E0000004A>A@A>CBED000>06A@A000000DE0E>?6A>A000000DG0G<?6C@E000000FG0G>=<CBEDEDGFGFG0G<?:C>E@EBGBG@G0G:=<?>A@C@CBCBC0C8;0?0A0A0C0E0E00004A>A@A>CBEDED0006A@A000000DEDE0E6A>A000000DGDG0E6C@E000000FGDG0E<CBEDEDGFGFGBG0E:C>E@EBGBGBGBG0C<?>A@C>C@C@CBC0C",
  "00:0:=<;:=8;:98;00000A0=0E0E0E0A00@0000000DG@G@C0C>C000000FGBGBC0CBE000000FGBG@C0CBEDEDGFGFGBG@C0C>E@EBGBGBGBG>C0?>A@C@C>C@C>C<C8000<0<=:=8;:98;0000000=0E0E0E0A<000000000DG@G@C<=0=000000FGBGBC:=0E000000FGBG@C8;0EDGFGFGFGBG@C:90E@GBGBGBGBG>C8;0A@CBC@C@C>C<C698000<0:=8;:98;0A0000000E0E0E0A4A@0000000DG@G@C<C>C000000FGBGBC:CBA000000FGBG@C:C@C0GFGFGFGBG@C:A>A0G@GBGBGBG>C:?>?0CBC@C@C>C<C89898000:08;:98;0A0A0000000G0G0A4A@?000000FG@G@C6C>C000000FGBGBC6CBA000000FGBG@C<C@C@GFGFGDGBG@C:A<A<GBGBGBGBE>C<=<=<CBCBCBCBC<C87698;:000:0:;:;0A0A0A0000000C0A4A@?000000B0@E>E6A>A000000DGDGBE6C@E000000FEBG@E<CBEDCBE0GDG@G@C:C>E@E>E0EDEBE>C<?>A@A@A0EBE>E<C87698;:=<00080:90A0A0A0=0000000E4A@?00000000D0@E6A>A0000000EBEBE6C@E0000000IBC@C<CBEDGFIHG0I@C@C:C>E@GBI@I0IBA>C<?>A@C@CBC0C@C<C87698;:=<=<000:00A0A0A0=0G0000004A@?000000F000@06A>A000000FG0G>A6C@E000000FG0G>?<CBEDEDGFGFG0G<?:C>E@EBGBG@G0G:=<?>A@C@CBCBC0C8;87698;:=<;:=:0000A0A0A0=0E0G00004A@?000000DGF0006A>A000000FGDG0G6C@E000000FGDG0E<CBEDEDGFGFGBG0E:C>E@EBGBGBGBG0C<?>A@C>C@C@CBC0C",
  "0?4A<A<C:C:C:A:?00>0@?>CBA@C>A>?00000000000G0G0C00B0000000FG@GBC0CBE000000FGBG@C0CBEDEDGFGFGBG@C0C>E@EBGBGBGBG>C0?>A@C@C>C@C>C<C690A4A<C:C:C:A:?8000@0>CBA@C>A>?00000000000G0G0C<000000000FG@GBC:=0E000000FGBG@C8;0EDGFGFGFGBG@C:90E@GBGBGBGBG>C8;0A@CBC@C@C>C<C:=<=0C4C:C:C:A:?<=:=0CBCBC@C>A>?0C0C0000000G0G0C4CBC000000FG@GBC:CBC000000FIBI@C:C@C0GFGFIHGBI@C:A>A0G@GBIBIBI>C:?>?0CBC@C@C>C<C8?6?8?0A:A:A:A:?8?>=<?0A@A@A>A>?0A0A0000000I0I0C4C@C000000HG@IBC6CBA000000FIBI@C<C@C@GFGFGDGBG@C:A<A<GBGBGBGBE>C<=<=<CBCBCBCBC<C8?6A8C4C0C>?<?<?8?>A@CBA0C>?>?<?0A0A0000000E0E0C4A@A000000DG@GBC6C@E000000FEBG@C<CBEDCBE0GDG@G@C:C>E@E>E0EDEBE>C<?>A@A@A0EBE>E<C8?6A8A:A4A0A<=:=8?>A@?>A@000:0<=0A0A00000000000E4A@A00000000D0BE6C@E0000000IBE@E<CBEDGFIHG0I@C@C:C>E@GBI@I0IBA>C<?>A@C@CBC0C@C<C8?6A8A:C<C4C0A6?8?>A@?>CBA@000>00A0A0000000000004A@A000000H000>06C@E000000FI0I>?<CBEDEDGFIHG0I<?:C>E@EBGBI@I0I:=<?>A@C@CBCBC0C8;8?6A8A:C<C<C<A0A8?>A@?>CBA@C@0000A0A0000000I00004A@A000000HIH0006C@E000000FIBI0I<CBEDEDGFGFGBG0C:C>E@EBGBGBGBG0C<?>A@C>C@C@CBC0C",
  "0?4A6A6C6C<C:A<=0A>A@A>CBA@C<A<=00@0000000@G<G<C0000000000FGBGBC00B0000000FGBGBC0CBEDEDGFGDGBGBC0C>E@EBGBGBGBEBC0?>A@C@C>C@C>C<C890A4A6C6C<C:A<=890A@?>CBA@C<A<=8000000000@G<G<C0000000000FGBGBC:000000000FGBGBC8;0GFGFGFGDGBGBC:90G@GBGBGBGBEBC8;0A@CBC@C@C>C<C8?8?0A4C6C<C:A<=6?>=0A@CBA@C<A<=8?<?000000@G<G<C0A0A000000FGBGBC:A@A000000FGBGBC:A@A0IHGFIDGBGBC:A>A0I@IBIBGBEBC:?>?0CBC@C@C>C<C000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000006=6A6A4A0A<A<A<=6=<A@?>A0A@A<A<=6C<C000000@A<A<=6CBA0000000E0E0C6C@E000000DEBEBC<CBEDCBE0EDE@E@C<C>E@E>E0EBEBE>C<?>A@A@A0CBC>C<C6=6A6A6A4A0A<?:?6=<A@?>A@?0A>?>?6C<C00000000<0>?6CBA00000000000C6C@E00000000B0BC<CBEDGFGFG0GBC@C<C>E@GBG@G0GBC>C<?>A@C@CBC0C@C<C6=6A6A6A6A4A0A8;6=<A@?>A@C@C0C:?6C<C000000B000>06CBA0000000000006C@E000000F000>0<CBEDEDGFGFG0G<?<C>E@EBGBG@G0G:=<?>A@C@CBCBC0C8;6=6A6A6A6C<C<C0?6=<A@?>A@CBC>C0C6C<C000000BCB0006CBA0000000G00006C@E000000FGF000<CBEDEDGFGFGDG0G<C>E@EBGBGBGBG0E<?>A@C>C@C@CBC0C",
  "0?4A6A6A6C<C:C<?0A>A@A>A@EBE>E>A0C@C000000DC@E@A00B0000000BE>E@A00000000000G0E0E00@0BEDGFEDGDEBE0A@CBEDGBG@GBE>E0A>C>E@E>E@C>C<C870A4A6A6C<C:C<?690A@?>A@EBE>E>A8;0A000000DC@E@A:000000000BE>E@A00000000000G0E0E:000B0DGFEDGDEBE:;0C@EDGBG@GBE>E:;0A>EBE@E@C>C<C8?8?0A4A6C<C:C<?6A>A0A@A@EBE>E>A8C@C000000DC@E@A4CBA000000BE>E@A0C0C0000000G0E0E>?>?0EDGFEDGDEBE<?>?0E@GBG@GBE>E<?<?0CBC@C@C>C<C6=6=6C6C6C<C<C<?6A<A<CBA@EBE>E>A6A@?000000DC@E@A4A>A000000BE>E@A0A0A0000000E0E0C<A@A@A0EDEDEBEBC<A<A<A0EBE@EBE>C<=<=<=0CBC@C>C<C6?6A6A4A0A<A<A<?6A>A@A>A0C@C>C>A6A@A000000BG@G>A4A>A000000FC>G@A0A0C0000000G0G0C<A@CBGFC0GBCBC>C<A>C@G>G0GBCBC>C<?>A>A@A0C>C>C<C6?6A6A6A4A0A<?:?6A>A@A>A@?0A>A>A6A@A0000000C@C@C4A>A00000000B0@C0A0C00000000000C<A@CBEDGF000@0@A<A>C@EBG@G0G>A@A<?>A>C@CBC0C@A<A6?6A6A6A6A4A0A8;6A>A@A>A@E@E0E:=6A@A000000DE0E<?4A>A000000D000>00A0C000000000000<A@CBEDGFED000@0<A>C@EBGDG@G0E:A<?>A>C@EBEBE0C:;6?6A6A6A6C<C<C0?6A>A@A>A@EBE>E0A6A@A000000DG@G0G4A>A000000DGF0000A0C0000000G0000<A@CBEDGFEDGD000<A>C@EBGDGBGBE0E<?>A>C>E@E@EBC0C",
  "0?4A6A6A6C<C:C<?0A>A@A>A@EBE>E>A0A@A000000DG@G@C0A>A000000FIBI@C00@0000000HG@IBC00000C0C0I0I0I0C00@0@CBCBC@CBA@C0A>A@C@C>C@C>C<C870A4A6A6C<C:C<?690A@?>A@EBE>E>A8;0A000000DG@G@C:=0=000000FIBI@C<000000000HG@IBC0000000E0I0I0I0C8000D0BEBC@CBA@C:90E@EBE@C@C>C<C8?8?0A4A6C<C:C<?6A>A0A@A@EBE>E>A8A@?000000DG@G@C:A>A000000FIBI@C4A@0000000HG@IBC0A0000000I0I0I0C<=:000D0BE@CBA@C:=<=0EBE@E@C>C<C6=6=6C6C6C<C<C<?6A<A<CBA@EBE>E>A6A@?000000DG@G@C6A>A000000FGBG@C4A@?000000FG@GBC0A0A0000000G0G0C<?>?<000B0BCBC@C:?>?>?0CBC@C>C<C6?6A6A4A0A<A<A<?6A>A@A>A0C@C>C>A6A@A000000BE@E>C6A>A000000DGBG@C4A@?000000F0@GBC0A0A0C0000000G0C<?>A@CB000@0>A@A:?>A@C@C0C@A@A<A6?6A6A6A4A0A<?:?6A>A@A>A@?0A>A>A6A@A0000000C@C@C6A>A0000000EBE@E4A@?00000000D0BE0A0A0C0E0000000E<?>A@CBED000>0>?:?>A@C@EBE0E>?>?6?6A6A6A6A4A0A8;6A>A@A>A@E@E0E:=6A@A000000DG0G<?6A>A000000FI0I>?4A@?000000H000>00A0A0C0C0I000000<?>A@CBCBED000>0:?>A@C@CBEBE0E:?6?6A6A6A6C<C<C0?6A>A@A>A@EBE>E0C6A@A000000DGBG0C6A>A000000FIBI0I4A@?000000HIH0000A0A0C0C0I0I0000<?>A@CBCBC@CB000:?>A@C>C@C@C@C0C",
  "0?4A6A6A6C<C:C<?0A>A@A>A@EBE>E>A0A@A000000DE@E@C0C>C000000DGBG@C0EBE000000FGBGBC00D0DEDGFGFG@GBC00000E0G0G0G0G0C00>0>?<?>=<?:=8;870A4A6A6C<C:C<?690A@?>A@EBE>E>A8;0A000000DE@E@C:=0=000000DGBG@C<=0G000000FGBGBC<000F0FGFGFG@GBC0000000G0G0G0G0C:000@0>A>?<?:=8;8?8?0A4A6C<C:C<?6A>A0A@A@EBE>E>A8A@?000000DE@E@C:C>C000000DGBG@C<CBA000000FIBIBC4C@000H0FIHG@IBC0A0000000I0I0I0C6?>000>0>?<?:=8;6=6=6C6C6C<C<C<?6A<A<CBA@EBE>E>A6A@?000000DE@E@C6A>A000000DGBG@C6A@C000000FGBGBC4A@CB000F0FG@GBC0A0C0000000G0G0C8;:?>000>0<?:=8;6?6A6A4A0A<A<A<?6A>A@A>A0C@C>C>A6A@A000000BE@E>C6A>A000000DGBG@E6A@E000000FEDGBE4A@EDED000D0@GBE0A0E0E0000000E0C8;:=<?>000@0:A:;6?6A6A6A4A0A<?:?6A>A@A>A@?0A>A>A6A@A0000000C@C@C6A>A0000000CBC@C6A@E0000000IBEBE4A@EDGFIH000D0BE0A0E0G0I0000000E8;:=<?>?>000>0:?6?6A6A6A6A4A0A8;6A>A@A>A@E@E0E:=6A@A000000DE0E<?6A>A000000DG0G>?6A@E000000FI0I>A4A@EDEDGFIH000@00A0E0E0G0I0000008;:=<?>?>A@000<06?6A6A6A6C<C<C0A6A>A@A>A@EBE@E0C6A@A000000DEBE0E6A>A000000DGDG0E6A@E000000FIDI0I4A@EDEDGFGFIH0000A0E0E0G0G0I00008;:=<?>=<?>?>000",
  "0?4A6A6A6C<C:C<?0A>A@A>A@EBE>E>A0A@A000000DE@E@C0C>C000000DGBG>C0EBE000000FGBG@C0EDEDEDGFGFGBG@C00D0DEDGDGBGBGBC00000E0E0E0E0C0C870A4A6A6C<C:C<?690A@?>A@EBE>E>A8;0A000000DE@E@C:=0=000000DGBG>C<;0E000000FGBG@C:=0GDGFGFGFGBG@C:000F0DGDGBGBGBC0000000G0E0E0C0C8?8?0A4A6C<C:C<?6A>A0A@A@EBE>E>A8A@?000000DE@E@C:C>C000000DGBG>C<CBA000000FGBG@C<C@C0IHIFIFGBG@C<A@000H0BIBGBGBC0A0000000I0C0C0C6=6=6C6C6C<C<C<?6A<A<CBA@EBE>E>A6A@?000000DE@E@C6A>A000000DGBG>C6C@C000000FGBG@C<CBCBC0GFGFGBG@C<C>CB000F0DGBGBC0?0C0000000G0E0C6?6A6A4A0A<A<A<?6A>A@A>A0C@C>C>A6A@A000000BE@E>C6A>A000000DGBG>E6C@E000000FEDG@E<CBEDGDG0GDGBG@E<C>E@GF000D0BEBC0?0A0G0000000E0C6?6A6A6A4A0A<?:?6A>A@A>A@?0A>A>A6A@A0000000C@C@C6A>A0000000CBC>C6C@E0000000IBC@C<CBEDGFIHI0I@C@C<C>EBGBIH000B0@C0?0C0C0I0000000C6?6A6A6A6A4A0A8;6A>A@A>A@E@E0E:=6A@A000000DE0E<?6A>A000000DG0G>=6C@E000000FG0G<?<CBEDEDGFIFI0I>?<C@EBEDGDIH000>00A0C0E0E0I0000006?6A6A6A6C<C<C0A6A>A@A>A@EBE@E0C6A@A000000DEBE0E6A>A000000DGDG0E6C@E000000FGDG0E<CBEDEDGFGFGDG0G<C@EBEDGDGDGF0000A0C0E0E0E0G0000",
  "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000;0?0A0A0A0A00000=:?>A@A@A>A890?<?0?>C@C@C>C890A>C>C0CBCBC>C8;0A@CBCBC0CBC>C:?0A@CBCBCBC0C>C>?0A@CBC@CBC@C0A>?0A>C>C>C>C>C>A000000000?0A0A0A00000000<A>A@A>A0=:=0A<A0A@C@C>C:=<=0C@C>C0CBC>C<?<?0CBCBCBC0C>C>A>A0CBCBCBCBC0C>A@A0CBCBCBCBC>C>A@A0CBC>C>C>C>C00000000000?0?0?0000000000>A>A>A8;0=<=0A<C0C@C>A0=:=<=0C@CBC0C>C<?<?<?0CBCBCBC0C<?>A>A0CBCBCBC>C>?>A@?0CBCBCBC>C>?>A>A0CBC>C>C>C00000;0000000A0A0000:=000000>A@?:;:=0?<?0C@C0C>C:?0?<?>?0CBCBC0C0?>A>A>A0CBCBC>C>A>A@A@A0CBCBC>C>A@A@A@A0CBC@C>C>A>A>A@A0C@C>C>A00000=0=0000000A0000<=<?000000@A:?<?<?0A>A0A@A0A:?>A0A>C@C0C@A>A<A0A@A@CBA0C@A>A0A@A@A@C@C0C@A>A>A@A@A@CBA0C@A>A>A>A>A>C@C0C@A>A00000?0?0?0000000000:?>?<A0000008?:?<?>?0C@C0C<=8A>A>C0C>CBC0C<=<A@A0CBCBCBC0C<=@A0A@CBCBCBC0C<=0A@A@CBC@CBC0C<=>A>A>C>C>C>C0C<=00000;0?0?0?00000000:?:?>?>A00008;:?<A>A>C0C@C0C:A:A>A@C0CBCBC0C8A@A@C0CBCBCBC0C@A@A0CBCBCBCBC0C@A0A@CBCBCBCBC0C0A>A>C>C>C>C>C0C",
  "000089898;:?>?>?00000?0A0A0A0A0A0;0=<?>C@C@C@C>C0?:?0?>CBCBCBC>C0A>A>C0CBCBC@C>C0A@A@CBC0CBCBC>C0A@A@CBCBC0C@C>C0A>A>C>C>C>C0A>A000009898;:?>=<?00000=0A0A0A0A0A090=0=<A@A@A@A>A890A<A0A@E@E@E>C8;0A@A@E0EDEBE>C:?0A@A@EDE0EBE>C>=0A@A@EBEBE0C>C<?0A>A>C>C>C>C0?000000008;:=<=<=000000000A0A0A0A:=000000>C@C@C>C0=<=0C>C0CBCBC>C<?<?0CBCBC0CBC>C>A>A0CBCBCBC0C>C>A@?0CBC@CBC@C0A>A>A0C>C>C>C>C>A0000000000:=<=<=00000000000A0A0A8;:=000000@C@C>C:=0=<=0C>C0CBC>C0?<?<?0CBCBC0C>C<?>A>A0CBCBCBC0C>?>A@?0CBCBCBC>C>?>A>A0CBC>C>C>C000080000000<=<=00000=0000000A0A:=:=<?000000@C@A:=<?0?>?0CBC0C>C<?0A>A>A0CBCBC0C0A>A@A@A0CBCBC>C>A@A@A@A0CBC@C>C>A>A>A@A0C@C>C>A00006987000000>000000=0=0000000?8?:?<?<A000000>A8A>A>A0C@C0C@A0A<A@A0A@CBA0C@A>A@A0A@A@C@C0C@A>A0A@A@A@CBA0C@A>A>A>A>A>C>C0C>A>A000087698700000000000?0?0?0000008;:?<A>A<C000000:A:A>A@C0CBC0C<=8A@A@C0CBCBC0C<=@A@A0CBCBCBC0C<=>A0A@CBC@CBC0C<=0?>A>C>C>C>C0C<=000089898989000000000=0?0A0A0000:=<=<A<A>A@C0000:=<A<C@C@C0CBC0C:A<C@CBC0CBCBC0C:A@CBC0CBCBCBC0C>A@C0CBCBCBCBC0C>A0A>C>C>C>C>C0C",
  "00000=:=<?>A>A>A0000:=<=<?>A@A@A00000A0C0C0C0C0C0000<A@CBCBCBCBC0?<A0A>CBCBCBC>C0A>A@C0CBCBCBC>C0A@A@CBC0CBCBC>C0A>A>C>C>C0C>C>C0000:=0=<?>A>A>A000000<=<?>A@?>A0000000C0C0C0C0C000000>CBCBCBC>C8;0A>C0CBCBC@C>C:=0A@CBC0CBCBC>C<=0A@CBCBC0C@C>C<=0A>C>C>C>C0A>A00000;:=0?>A>A>A00000000<?>A@?>A0;0000000A0A0A0A:=000000@C@C@C>C0?<?0A@C0CBCBC>C>A>A0A@CBC0CBC>C>A@?0A@CBCBC0C>C>A>A0A>C>C>C>C0?0000800=<?0A>A>A0000000000>A@?>A0;0;0000000C0C0C:=:=000000BCBC>C<?0?<?0CBC0CBC>C0?>?>?0CBCBC0C>C>?>?>?0C@CBC@C0A>?>?>?0A>C>C>C>A00000;8;0?>?0?>?0000:9000000>?>?0=0=0=0000000C0C8?<?<?000000BC>C<?>A0A>A0CBC0C>C>A0A@A@A0CBCBC0C0A@A@A@A0CBC@C>C>A>A>A>A0C>C>C>A00008;0;8;0?>?0?0000:;:;000000>?0;0?0?0?0000000?:A:A>A>C000000>A8A@A@A0CBA0C@A0A>A@A0A@C@C0C@A>A>A0A@A@CBA0C@A>A0?>A>A>C>C0C>A>A00008;8=0=:=0?>00000:;:=<;0000000=0=0A0A0A000000:=<A<C@C>C000000:A<A@CBC0CBC0C<=:A@A@C0CBCBC0C<=>A@A0CBC@CBC0C<=>A0A>C>C>C>C0C<=00008=:=8?0?<?0=0000:=<=<?>=00000?0?0?0A0C0C0000<?>?>C>C@CBC0000<?>A<CBCBC0CBC0C<?>A@CBC0CBCBC0C>?>A@C0CBCBC@C0C>?>A0A>C>C>C>C0A",
  "00008;0=<?<?>?>?00000=:=<?>A>A>A0000<=<=<?>A@?>A00000A0C0C0C0C0C0000<C@CBCBCBCBC0?>A0CBCBCBCBC>C0?>A@C0CBCBCBC>C0?>A>A>C0C>C>C>C00008;:=0?<?>?>?0000:=0=<?>A>A>A000000<=<?>A@?>A0000000C0C0C0C0C000000>CBCBCBCBC:=0A@C0CBCBCBC>C<=0A@CBC0CBCBC>C<=0A>C>C>C0C>C>C00000;:=<?0?>?>?00000;:=0?>?>?>?80000000<?>?>?>?0=0000000C0C0C0A<?000000BCBC@C>C0A>A0CBC0CBCBC>C>A@?0CBCBC0C@C>C>A>A0C>C>C>C0A>A0000870=<=<?0?>?0000690=<?0?>?>?8769000000>?>?>?0=0=0000000C0C0C<=<?000000BCBC>C<?0?>?0CBC0CBC>C0?>?>?0CBCBC0C>C>?>?>?0C>C>C>C0?000089890?<?>?0?00000;690?>?0?>?8;:98;000000>?>?0?0?0?0000000C0C8?>?>A000000BA>C>?>A0A@A0C@C0C>C>?0A@A@A0CBA@C0A0?>A>A>A0C>C>C>A00000;8;:;0?>?>?0000:;0;:;0?>?0?8;:;:;8;000000>?0=0A0A0A0000000?:A<A@A@A000000>A:A@A@A0A@A0A@A0A>A@A0A@A@A0A@A>A>A0A>A>A>A0A>A>A00008;0;8=<;0=<=0000:=:=0=:=0=<=8;:=<;:=<;0000000?0?0C0C0C000000<?>A<CBCBC000000<?>A@CBC0CBC0C<=>?>A@C0C@CBC0C<=>?>A0A>A>C>C0C<=00008;8=0=:?<?0?0000:=:=<=0?>=0?8;:=<=<=<=<?00000?0?0?0C0C0C0000>?>A>A>CBCBC0000>?>A@A@CBC0CBC0C>?>A@A@C0CBCBC0C>?>A>A0A>C>C>C0C",
  "0000:;:?0?>A>A>A0000:=0?>A>A@A>A0;:=0?<?>A@A@A>A0000<?>?>A@A@A@A00000C0C0C0C0C0C0000@CBCBCBCBC@C0A>A0CBCBCBC@C>C0A@?>C0C>C>C>C>A0000:=:=<?0A>A>A0000:=<?0A>A@A>A800=<?0?>A@A@A>A000000>?>A@A@A@A0000000C0C0C0C0C000000BCBCBCBC@C<=0A@C0CBCBC@C>C<=0A@A>C0C>C>C>A00000=8?<?>A0A>A00000=<?>A0A@A>A0;:90=<?0A@A@A>A8;000000>A@A@A>A0?0000000C0C0C0C>?000000BCBCBC>C0?>?0CBC0CBC@C>C>?>?0C>C>C0C>C>A00008;0?8?>?>?0?0000:90?>?>A0A>A890;8;0?>A0A@A>A8969000000@A@A>A0?0?0000000C0C0C<?>?000000@CBA>C>?0?>?0CBA0C@C>C0?>?>?0C>C>C0A>A00008;8;0?:A>A>A0000:;:;0A>A@A0A8;:;0;:;0A@A0A>A8;:;:;000000>A>?0?0A0A0000000A0A:A>A@A000000@A>A>A@A0A>A0A@A0A>A>A0A>A>?0A>A>A0?0000:;8=<;0?>?>?00000=:=:=0?>?>?:;:=<=0=<=0?>?0?8;:=<=<=000000>?0?0A0A0A0000000?<?>A@A@A000000>?>?>A@A0A@A0A>?0?>?>A0A>A>A0A>?>?00000;:=8?<?0?<=0000:=0=<?>=0?<=:;:=<=<?0?<?0?<=8;:=<=<?>=0000000A0A0A0A0A000000@?>A@A@A@A000000>A>A@A@A0A@A0A<=>?>A>A0A>A@A0A<=0000:=0=:?:?>?0?0000:=<=0?>A>A0A:;:=<?<?<?0A@?0A8;:=<?>?>?>A00000A0A0A0A0A0A0000@A@A@A@A@A@A0000>A@A@A@A@A0A@A0A>A>A>A>A0A>A@A0A",
  "0000:?:?<A0A>A>A0000<?>A0A@A@A>A0=<=<?0A@A@A@A>A0=<?0A>C@C@C@C>C0000>A@CBA@CBA@C00000A0C0C0C0C0C0000@A@A@A@A@A@A0A@A0A>A>A>A>A>A00008?8A<A@A0A>A0000:?>A@A0A@A>A690=<?>A0A@A@A>A870=<A0C@C@C@C>C000000@CBA@CBA>C0000000C0C0C0C0C000000@A@A@A@A>A>00?>A0A>A>A>A>A00000;:A8A>A>A0?00000?:A@A@A0A>A8;:;0?>A@A0A@A>A0;:;0?>C0C@C@C>C8;000000BA@CBA>C0?0000000C0C0C0C>?000000@A@A@A>A0?>?0?>A0A>A>A>A00008;0=:A:A>A>A0000:;0A<A@A@A0A0;:;:;0A@A@A0A>A8;0;8;0A@A0A@A>A:;:;000000@A@A>A0?0?0000000A0A0A>?>?000000@A@A>A>?0?>?0?>A0A>A>A0000:;8;0?<?>?>?0000:=:=0A>A>A>A:;0=<=<=0A@A@A0A8=:=0=<=0A@A0A>A<;:=<=000000@A>A0?0?0?0000000A0A>?>?>?000000>?>?>?>?0?>?0?>?0?>?00008=8=<=0?>?>?0000:=<?<?0?>?>?8=:=0=<?>?0?>?>?8=<?<?0?>?0?>?0?<=<?>?>?000000>?0?0?0?0?0000000?>?>?>?>?000000>?>?>?>?0?>?0?>?0?00008;:=8?<?0?<=00000=:=<A>A0A<=:=:=<?0?<A@A0A<=8=<?<A>A0A@A0A<=<=<?>A@A@A0000000A0A0A0A0A000000@?>A@?>A@?000000>A>A>A>A0A>A0?>000000;:=:?:?>?0?0000:=0=<A>A>A0A:=<=<?<?0A@A@A0A8=<?<A>C>C0C@A0A<=<?>A@CBA@C00000A0A0A0C0C0C0000@A@A@A@A@A@A0000>A>A>A>A>A0A@A0A",
  "00008?8A<A@A0A>A0000:?>A@A0A@A>A0?:?<?>C0C@C@C>C0?>?>?0CBCBCBC>C0?<A0C>CBCBC@C>C0000@CBCBCBCBC>C00000C0C0C0C0C0C0000<=<=<=<=<=<=00008;:A8A@A>A0?0000:?:A@A@A0A>A870?<A>A@C0C@C>C690?>A@C0CBCBC>C870?<C0CBCBC@C>C000000BCBCBCBC>C0000000C0C0C0C0C000000<=<=<=<=<=00000=:=:A:A>A>A00000=<A<A@A@A0A8;:;0A<C@C@C0C>C8=:=0A@CBC0CBC>C0=<;0A>C0CBC@C>C:=000000BCBCBC>C0?0000000C0C0C0C>0000000<=<=<=<=00008;0?<?<?>?>?0000:=0?>A>A>A>A8;:=<;0C<C@C@C0A0;:=:=0CBCBC0C>A8=0=<;0CBC0C@C>C<;:=000000BCBC>C0=0=0000000C0C0C<=<=000000<=<=<=0000:;8;0A@?>A>?0000:=:=0A>A>A>A0;:=<=<=0A@A@A>A:=0=<?<?0A@A@A0A8?<?0?>=0A@A0A>A<?>=<?000000@A@A0?0?0?0000000A0A<=<=<=000000<=<=0000:=8=<=0A@?>A0000:=<?<?0A>A>A8;0=<?<A>A0A@?>A:=:=0?>A@A0A>A>A8?<A<A0A@A0A@?0A<?>A@A@A000000>A0?0A0A0A0000000?<=<=<=<=000000>000008=:=8?<?0?<=0000:=<=<A>A0A<=8=:=0=<?<A@A0A<=:=<=<?0?>C@C0C<=8?<A<A>C0CBC0C<=<?>A@A@CBC0000000?0A0A0C0C000000<=<=<=<=<=0000000000:;:?:?:?>?0?00000=:?>A>A>A0A8?:?<?0?>C@C@C0C:?>?>?>C0CBCBC0C8?<A<C>CBC0C@C0C<?>A@CBCBCBC00000?0A0C0C0C0C0000<=<=<=<=<=<=0000",
  "00008;:A8A@A@A0A0000:?:A@A@A0A>A0;:?<A>A@C0C@C>C0?:?>A@C0CBCBC>C0?>?>C0CBCBCBC>C0?>A0CBCBCBCBC>C0000@CBCBCBCBC>C00000C0C0C0C0C0C0000:=:=:A:A>A>A0000<=<A<C@C@C0A890=<A<C@CBC0C>C890?<A@CBC0CBC>C890A>A@C0CBCBC>C890A@C0CBCBCBC>C000000BCBCBCBC>C0000000C0C0C0C0C00000?<?<?<?>?>?00000?>?>A>A>A>A8=:=0?>C<C@C@C0A:=<=0A>CBCBC0C>C8?<?0C@CBC0CBC>C0?>=0CBC0CBCBC>C<?000000BCBC@C>C0=0000000C0C0C0A00008;0?>?>?>?>?0000:=0?>A>A>A>A8;:=<=0?>A@A@A>A8=:=<=0C>C@C@C0A0=<=<=0CBCBC0C>C:?0?<?0CBC0CBC>C<?>=000000BCBC>C0?0?0000000C0C0C0000:;8;0A@A>A>A0000:=:=0A@A@A>A:=:=<?<?0A@A@A>A0=<=<?>?0A@A@A>A:?0?<?>?0A@A@A0A:?>A0A>A0A@A0A>A>?>A@?000000@A@A0?0A0A0000000A0A0000:=8=<=0A@A>A0000<=<?<?0A@A>A0;:=<?<A>A0A@A>A:=0=<?>C@C0C@A>A:?<A0A>CBA0C@A>A:?>A@A0C@C0C@A0A>?>A@A@A000000@A0?0A0A0A0000000A00008?:?8?<?0?<=0000:?>?<A>A0A<=:;0=<?>?<C@C0C<=:?:?0?>C>CBC0C<=:?>A>C0CBCBC0C<=:?>A@CBC0CBC0C<=>?>A@CBC@C0000000?0A0C0C0C00000000008=:?:?:?>?0?0000:=<?>A>A>A0A8=:=0=<A>A@A@A0A:?<?<A0A@C@C@C0C:?>A>A@C0CBCBC0C:?>A@A@CBC0CBC0C>?>A@A@CBCBC00000?0A0A0C0C0C0000",
  "00000;0?0A0A0A0A00006=:A>A@A@A>A00000=<A@A@A@A>A:?<?<A0A@C@C@C>A:?>?>A@C0CBC@C>A<?>?>A@CBC0C@C>A>?>?>A>C@C@C0A>A<?<?<?<A<A@A@A0A00000;0?0A0A0A0A00000;:?>A@A@A>A00008?0?<C@C@C>C890?<A>C0CBCBC>C890?>A@CBC0CBC>C8=0?>A@CBCBC0C>C<=0?>A>C@C@C@C0A<=0?<?<A<A<A>A>A000000000?0A0A0A00000000:A>A@A>A00000A<A0A@C@C>C:=:=0A@A>A0CBA>C:?<?0A@A@A@C0C>C<?>?0A@A@A@A@A0A>?>?0A@A@A@A@A>A<?>?0A@A>A>A>A>A00000000000?0?0?0000000000>A>A>A00008;0A<A0A@A>A0;:=:=0A@A@A0A>A:=:=<=0A@A@A@A0A<=<=<=0A@A@A@A>A<=<?<?0A@A@A@A>A<=<?>=0A@A>A>A>A00000;0000000A0A0000:=000000>A@?00000?<?0A@A0A>A:?0?<?>?0A@A@A0A0?>?<?>?0A@A@A>A<?>?>?>?0A@A@A>A<?>?>?>?0A@A@A>A<?<?<?>?0A@A>A>A00000=0=0000000A0000:=<=000000@A0000:?0A<A0A@A0A:=<?0A>A@A0A@A>A:?0?>A@A@A0A@A>A0?>?>A@A@A0A@A>A<?>?>A>A@A0A@A>A<?<?<?<A>A0A@A>A00000=0=0=00000000006?<?<A0000000000<?>?0C@C0C<=:?<?>A0A>CBC0C<=:?>?0A@A@CBC0C<=>?0?>A@A@CBC0C<=0?>?>A>A@C@C0C<=<?<?<?<A<A>A0A<=00000;0?0?0?00000000:?:?>?>A000000008A>A>C0C@C0C8?:?>A@A0CBCBC0C8?>?>A0A@C@C@C0C>?>?0A@A@A@A@A0A>?0?>A@A@A@A@A0A0?<?<A<A<A<A>A0A",
  "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000009898;:=<=<=00000=0A0A0A0A0A00000=<A@A@A@A>A890?<A0A@C@C@C>A890?>A@C0CBC@C>A8;0?>A@CBC0C@C>A:=0?>A>C@C@C0A>A<;0?<?<A<A>A>A0?000000008;:=<=<=000000000A0A0A0A00000000<C@C@C>A0=:=0A>C0CBC@C>C:?<?0A@CBC0CBC>C<?>?0A@CBCBC0C>C>?>?0A>C@C@C@C0A<?<?0?<A<A<A>A>A0000000000:=<=<=00000000000A0A0A0000000000@A@A>A8;0=:=0A>A0A@A>A0=:=<=0A@A@A0A>A<=<=<=0A@A@A@A0A<=<?<?0A@A@A@A>A<=<?>=0A@A>A>A>A000040000000<=<=0000090000000A0A00008?000000@A@A:=<=0?>?0A@A0A>A:?0?<?>?0A@A@A0A0?>?>?>?0A@A@A>A<?>?>?>?0A@A@A>A<?<?<?>?0A@A>A>A00006547000000>000000=0=0000000?0000:=<A000000>A:?<?<A0A@A0A@?0A:?>?0A@A@A0A>A>A<?0?>A@A@A0A@?>A0?>?>A>A@A0A>A>A<?<?<?<A>A0A>?>?000067676700000000000?0?0?00000000008A>A<C0000008?:?>A@A0CBC0C<=8?>?>A0A@CBC0C<=<?>?0A@A@CBC0C<=>?0?>A>A@C@C0C<=0?<?<?<A<A>A0A<=000069898989000000000=0?0A0A00000000:A<A>A@A00008;:?:A@A@A0A@A0A:?:?>A@A0A@A@A0A8?>?>A0A@A@A@A0A>?>?0A@A@A@A@A0A<?0?<A<A<A<A>A0A",
  "00000=8=:?<A>A>A0000:=<=<?>A@A@A00000?0C0C0C0C0C0;0;:?>CBCBCBC@C0?:?0?>CBCBC@C>C0?>?>A0CBCBC@C>A0?>?>A@C0CBC@C>A0?<?<A>A>C0C>C>A00008=0=:?<A>A>A00000=<=<?>A@?>A00000?0C0C0C0C0C090=0?>CBCBCBC>C890?<A0CBCBC@C>C8;0?>A@C0CBC@C>A:=0?>A@A@C0C@C>A<;0?<A<A>A>A0A>A0000098=0?<A>A>A00000000<?>A@?>A000000000A0A0A0A:=000000@C@C@C>A0?<?0A@C0CBC@C>A<?>=0A@CBC0C@C>A<?<?0A>C@C@C0A>A<=<=0?<A<A>A>A0?0000800;:?0A>A>A0000000000>A@?>A00000000000C0C0C8;:=000000BCBC>C:=0=<=0CBC0C@C>C0=<=<=0CBCBC0C>A<=<=<=0C@C@C@C0A<=<=<=0A<A<A>A>A000009870=<?0?>?000069000000>?>?00000=0000000A0A:?<?<?000000@A>A:?>?0?>?0A@A0A>A<?0?>?>?0A@A@A0A0?>?>?>?0A@A@A>A<?<?<?>?0A>A>A>A00006;0;890?>?0?0000:98;000000>?00000?0?0000000?8?:?<?>A000000>?8?>?>A0A@A0A>?0?<?>?0A@A@A0A>?>?>?0?>A>A@A0A>?>?0?<?<?<A>A0A>?>?00006;8;0;:;0?>00000:;:;:;00000000000A0A0A0000008;:?:A@A>A000000:?:?>A@A0A@A0A<=8?>?>A0A@A@A0A<=>?>?0?>A@A@A0A<=<?0?<?<A<A>A0A<=00008=8=8?0?<?0=0000:=<=<?>=000000000?0A0A0A0000:=<=<A>A@A@A0000:=<?<A@A@A0A@A0A<=<?>A@A0A@A@A0A<=<?>A0A@A@A@A0A<=<?0?<A<A<A>A0A",
  "00008;0=<?<?>?>?00000=:=:?>A>A>A00008=<=<?>A@?>A00000A0C0C0C0C0C0000<A@CBCBCBC@C0=<?0A>C@C@C@C>C0=<?>?0A@A@A@A>A0=<?>?>A0A>A>A>A00008;:;0?<?>?>?00006=0=:?>A>A>A000000<=<?>A@?>A0000000C0C0C0C0C000000>CBCBCBC@C8;0?>A0C@C@C@C>C:;0?>A@A0A@A@A>A:;0?<A>A>A0A>A>A00000;:=<?0?>?>?00000;:=0?>?>?>?00000000<?>?>?>?0;0000000C0C0C0A:?000000BCBC@C>A0?>=0A@C0C@C@C>A<?<?0A@A@A0A@A>A<=<=0A<A>A>A0A>A0000470=<=<?0?>?0000650=:?0?>?>?0000000000>?>?>?0;0;0000000A0A0A:=:=000000@A@A>A<=0=<=0A@A0A@A>A0=<=<=0A@A@A0A>A<=<=<=0A<A>A>A0?000089890?<?>?0?000009690?>?0?>?000087000000>?>?0?0?0?0000000A0A8?>?<?000000@A>A<?>?0?>?0A@A0A>A<?0?>?>?0A@A@A0A0=<?<?<?0A<A>A>A0000098;8;0?>?>?0000690;:90?>?0?0000898;000000>?0;0?0?0?0000000?:?:?>?>?000000>?8?>?>?0?>?0?>?0?<?>?0?>?>?0?>?>?<?0?<?<?>?0?>?>?00008;0;8=<;0=<=00006;:=0=:=0=<=00008;:=<;0000000=0=0A0A0A000000<=<?<A@A@A000000<=<?>A@A0A@A0A<=<=<?>A0A>A>A0A<=<=<?0?<?<?>?0?<=00006;8;0;:?<?0?00006=:=:=0?>=0?00008=<=<=<?00000?0?0?0A0A0A0000<?>?>A>A@A@A0000<?>?<A@A@A0A@A0A<?>?>A>A0A@A@A0A<?<?<?0?<A<A>A0A",
  "00008=<?0?>A>A>A0000:=0?>A>A@A>A00000?<?<A@A@A>A0000<?>?>A@A@A@A00000A0A0A0A0A0A0000<A@A@A@A@A@A0?>?0A@A@A@A@A>A0?>?>A0A>A>A>A>A00008;:=<?0A>A>A0000:;:=0A>A@A>A00008?0?<A@A@A>A000000>?>A@A@A@A0000000A0A0A0A0A000000>A@A@A@A@A:;0?>?0A@A@A@A>A:;0?>?>A0A>A>A>A00000;8?<?>A0A>A00000=:?>A0A@A>A00000=<?0A@A@A>A80000000>A@A@A>A0=0000000A0A0A0A<=000000@A@A@A>A0=<=0A@A0A@A@A>A<=<=0A>A>A0A>A>A0000470?8?>?>?0?0000690?>?>A0A>A0000870?<A0A@A>A8769000000@A@A>A0=0=0000000A0A0A<=<=000000@A@A>A<=0=<=0A@A0A@A>A0=<=<=0A>A>A0A>A00008;8;0?:A>A>A00006;:90A>A@A0A00000;8;0A@A0A>A8;:;:;000000>A>?0?0?0?0000000?0?8?>?>?000000>?>?<?>?0?>?0?>?0?>?<?0?<?<?0?>?>?0?00006;8;:;0?>?>?00000;:=:=0?>?>?00008=0=<;0?>?0?8;:=<;:=000000>?0=0?0?0?0000000?<=<?>?>?000000>?<=<?>?0?>?0?>?0?<=<?0?<?<?0?>?>?00000;8;8?<?0?<=0000:=0=:?>=0?<=00008=<?0?<?0?<=8;:=<=<?>=0000000?0?0?0?0?000000<?>?<?>?>?000000<?>?>?>?0?>?0?<=<?<?<?0?<?>?0?<=00008;0;:?:?>?0?0000:=:=0?>A>A0A00008?<?<?0A@?0A8;:=<?>?>?>A00000?0?0?0?0?0?0000>?>?>?>?>?>?0000<?>?>?>?>?0?>?0?<?<?<?<?0?<?>?0?",
  "00008?<?<A0A>A>A0000:?>A0A@A@A>A0000:?0A@A@A@A>A0;:=0A>C@C@C@C>C0000<A@CBA@CBA@C00000A0C0C0C0C0C0000>?>A@A@A@A@A0?>?0?>A>A>A>A>A00006?8?<?>A0A>A00006?>?>A0A@A>A0000:?<A0A@A@A>A800;:A0C@C@C@C>C000000@CBA@CBA>C0000000C0C0C0C0C000000>A@?>A@?>A<00?>?0A>A>A>A>A00000;8?8A>A>A0?00000=:A>A@A0A>A00000?<A@A0A@A>A0;:90?>C0C@C@A>A8;000000BA@C@A>A0=0000000C0C0A0A<=000000@?>A@?>A0=<=0?>A0A>A>A>A0000470;:A:A>A>A0000690A:A@A@A0A0000890A@A@A0A>A8909890A@A0A@A>A8969000000@A@A>A0=0=0000000A0A0A<=<=000000>A@?>A<=0=<=0?>?0A>A>A00008;8;0?<?>?>?0000:=:=0A>A>A>A00008=<;0A@A@A0A8;:=0=:=0A@A0A>A8;:=<;000000@A>A0=0=0=0000000A0A<=<=<=000000>?>?<=<=0=<=0?>?0?>?00006;8;:;0?>?>?00006=:=:=0?>?>?00000=<?<?0?>?>?:;:=:?0?>?0?>?0?8;:=<?>?000000>?0=0=0?0?0000000?<=<=<=<=000000>?<=<=<=0=<=0?>?0?00008;8=8?<?0?<=00000;:=<A>A0A<=00008?0?<A@A0A<=:;:=:A>A0A@A0A<=8;:=<A@A@A0000000?0?0A0A0A000000<?>=<?>=<?000000<?<?<?<?0?<=0?>000000;8;:?:?>?0?0000:=0=:A>A>A0A0000:?<?0A@A@A0A:;:=:A>A>A0A@A0A8;:=<A@A@A@A00000?0?0A0A0A0A0000>?>?>?>?>?>?0000<?<?<?<?<?0?>?0?",
  "00006?8?>A@A0A>A00006?>?>A0A@A>A0000<?>C0C@C@C>A0=<=<?0CBCBC@C>A0=<?0A>CBCBC@C>A0000>A@CBCBC@C>A00000A0C0C0C0C0A0000<=<=<=<=<=<=00008;8?8A>A>A0?0000:?:A>A@A0A>A00008?>A@C0C@C>C690=<?>C0CBCBC>C870=<A0CBCBC@C>C000000@CBCBC@C>A0000000C0C0C0C0A000000<=<=<=<=<=00000;:;:A:A>A>A00000=:A:A@A@A0A00000?<C@C@C0C>C8;:;0?>CBC0CBC>C0;:;0?>C0CBC@C>C8;000000@C@C@C>A0=0000000A0A0A0A<0000000<=<=<=<=0000470?<?<?>?>?0000690?>A>A>A>A00008;0C<C@C@C0A0;:;:;0CBCBC0C>A8;0;8;0CBC0C@C>C:;:;000000@CBA>C0;0;0000000C0C0C:;:;000000<=<=<=00008;8;0A@?>A>?0000:=:=0A>A>A>A00008=<=0A@A@A>A:;0;:=<=0A@A@A0A8=:=0=<=0A@A0A>A<;:=<=000000@A@A0=0=0=0000000A0A:;:;:;000000<=<=00006=8=:=0A@?>A0000:=<=:=0A>A>A00008?<A<A0A@?>A8=:=0?>A@A0A>A>A8=<?<?0A@A0A@?0A<=<?>?>A000000>A0=0?0?0?0000000?:;:;:;:;000000>000008;8=8?<?0?<=00006=:=<A>A0A<=00000=<?<A@A0A<=:=<=<?0?>A@A0A<=8=<?<A>A0A@A0A<=<=<?>A@A@A0000000=0?0A0A0A000000:;:;:;:;:;00000000008;:?:?:?>?0?00000;:?>A>A>A0A00008?0?<A@A@A0A:=<=<?>A0A@A@A0A8=<?<A>A@A0A@A0A<=<?>A@A@A@A00000=0?0A0A0A0A0000:;:;:;:;:;:;0000",
  "00008;8?8A@A@A0A0000:?:A>A@A0A>A00008?>A@C0C@C>C0=:?<?>C0CBCBC>C0?<?>?0CBCBC@C>C0?>?0A>CBCBC@C>A0000>A@C@CBC@C>A00000A0A0C0C0C0A00008;:;:A:A>A>A0000:=:A:A@A@A0A0000:?<C@C@C0C>C870?:A>CBC0CBC>C690?>A@C0CBC@C>C870?<A0A@C@C@C>A000000@A@A@A@A>A0000000A0A0A0A0A00000?<?<?<?>?>?00000?>?>A>A>A>A00000?<C<C@C@C0A8=:=0A>CBCBC0C>C8=<=0A@CBC0CBC>C0=<=0A>C0C@CBC>C<=000000@A@C@C>C0=0000000A0A0A0A0000470?<?>?>?>?0000690?>A>A>A>A00008;0?>A@A@A>A8;:;:;0A>A@A@A0A0;:=:=0A@A@A0A>A8=0=<;0A@A0A@A>A<;:=000000@A@A>A0=0=0000000A0A0A00008;8;0A@A>A>A0000:=:=0A@A@A>A00008?<?0A@A@A>A0;:=<?>=0A@A@A>A:=0=<?<?0A@A@A0A8=<=0?>=0A@A0A>A<=<=<?000000@A@A0=0=0=0000000A0A00006=8=:=0A@A>A0000:=<=:=0A@A>A0000:?<A<A0A@A>A8;0;:?>A@A0A@A>A:?:?0?>A@A0A@A>A8?>?<?0A@A0A@A0A<?>?>?>A000000@A0?0?0?0?0000000A00008=8=8?<?0?<=0000:=<=<A>A0A<=00008?<?<C@C0C<=8?:?0?>A>CBC0C<=:?>?<?0A@CBC0C<=8?>?<?>A0CBC0C<=<?>?>?>A@C0000000?0?0?0A0A00000000008;:?:?:?>?0?00006=:?>A>A>A0A00000=<A>A@A@A0A8?<?<A0A@A@A@A0A:?>?>A@A0A@A@A0A8?>?<A>A@A0A@A0A<?>?>?>A@A@A00000?0?0?0A0A0A0000",
  "0000000?0?0?0?0?000000<?>?>A>A>A000000>A>A>A@A<A0?<?>A@A@A@A@A<A0?>?>A@A@A@A@A<A0?>A>A@A@A@A@A<A0?>A@A@A@A@A@A<A0?>A<A<A<A<A<A<A0000000;0?0?0?0?0000006=:?>?>?<?0000000=<A>A>A<A6?<?<A<A0A@A@A<A8?>?>A@A@A0A@A<A:?>?>A@A@A@A0A<A:?>?>A>A@A@A>A0?:?<?<?<A<A<A>A<?0000000;0?0?0?0?0000000;:?>?>?<?0000008?0?<A>A<A8=:=0A<A>A0A@A<A8?<?0A@A@A@A0A<A:?>?0A@A@A@A@A0A<?>?0A@A@A@A@A<A>?>?0A@A<A<A<A<A00000000000=0=0=0000000000:?<?<?0000000A<A0A>?<?0;6=8=0A@A>A0A<A:=:=<=0A@A@A@A0A<=:=<=0A@A@A@A<A<=<?<?0A@A@A@A<A<=<?>=0A@A<A<A<A0000000000000?0?000000000000>=<?000000:=0A<A0A<?8;0=:?<?0A@A>A0A0?:?<?>?0A@A@A<A<?>?<?>?0A@A@A<A<?>?>?>?0A@A>A<A<?<?<?>?0A>A<A<?0000000;0000000?000000:=000000>?0000000?<?0?>?0?8=<?0?<?>?0?>?<?<?0?>?>A>A0A>?<?0?>?>?>A@?0A>?<?<?>?>?>A>A0A>?<?<?<?<?<?>?0?>?<?0000000=0=000000000000:=<=000000000000:?0A<A0A:;8?:?>A0A>A@A0A:;<?>?0A@A@A@A0A:;>?0?>A@A@A@A0A:;0?>?>A>A@A@A0A:;<?<?<?<A<A<A0A:;0000000=0?0?00000000006?<?>?0000000000<?>?0A>A0A6?6?>?>A0A>A@A0A8?>?>A0A@A@A@A0A>?>?0A@A@A@A@A0A<?0?>A@A@A@A@A0A0=<?<A<A<A<A<A0A",
  "0000006?8?:?:?:?000000<?>?>?>?<?000000<A>A>A>A<?0;6=0=<A@A@A>A<A0?:?<A0A@A@A@A<A0?>?>A@A0A@A@A<A0?>?>A@A@A0A>A>A0?<?<A<A<A<A0?<?0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000009898;:;:;0000000=0?0?0?0?0000000=<A>A>A<A0=:=0A<A0A@A@A<A8?<?0A@A@A0A@A<A:?>?0A@A@A@A0A<A<?>?0A>A@A@A>A0?<?<?0?<A<A<A<A<?00000000008;:;:;00000000000?0?0?0000000000<A>A<A8;0=8=0A>A0A@A<A0=:=<=0A@A@A0A<A<=:=<=0A@A@A@A0A<=<?<?0A@A@A@A<A<=<?>=0A@A<A<A<A000000000000:;:;0000000000000?0?000000000000>?>?8=:=0?<?0A>A0A<A<?0?<?>?0A@A@A0A0?>?<?>?0A@A@A<A<?>?>?>?0A@A>A<A<?<?<?>?0A>A<A<?00000040000000<0000000090000000=0000008?000000<?8?:?<?0?>?0?>?0?<?>?0?>A>A0A>?<?<?0?>?>A@?0A>?<?0?>?>?>A>A0A>?<?<?<?<?<?<?0?<?<?00000065470000000000000=0=000000000000:?<A0000006?6?>?<A0A@A0A:;8?>?>A0A@A@A0A:;>?>?0A@A@A@A0A:;<?0?>A>A@A@A0A:;0=<?<?<A<A<A0A:;00000067676700000000000?0?0?00000000008A>A<A00008;:?8A>A@A0A>A0A8?:?>A@A0A@A@A0A8?>?>A0A@A@A@A0A<?>?0?>A@A@A@A0A<?0?<?<A<A<A<A0A",
  "0000008=8?:?<?>?000000:=<?>?>?>?0000000A0A0A0A0A0;0;8?<A@A@A@A@A0?:?0?>A@A@A@A<A0?>?<A0A@A@A@A<A0?>?>A@A0A@A@A<A0?<?<A<A<A0A<A<A0000000=8?:?<?<?000000:=<?>?>?<?0000000A0A0A0A0?090=0=<A@A@A>A<A890?<A0A@A@A@A<A8;0?>A@A0A@A@A<A:;0?>A@A@A0A>A<A:;0?<A<A<A<A0?<?0000008=0?:?<?<=0000000=<?>=<?<=0000000?0?0?0?0?8=0=0?0?>A>A>A<A0?<?0?>A0A@A@A<A:?>=0?>A@A0A@A<A<?<?0?>A@A@A0A<A<=<=0?<A<A<A<A0=000000098?0?<?<=0000000000>=<?<=00000000000A0A0A8;6=000000@A@A<A:;0=<=0A@A0A@A<A0=:=<=0A@A@A0A<A<=<=<=0A@A@A>A0?<=<=<=0A<A<A<A<?000000800;:=0=<=000000000000<=<=0000000000000?0?8;:;:?000000>A<?:=:=0?>?0A@A0A<A<?0?<?>?0A@A@A0A0?>?>?>?0A@A>A<A<?<?<?<?0A<A<A<?00000009870=<=0=00000069000000<=0000000=0000000=6?6?<?<?000000<?8?>?>?0A>A0A>?0?<?>?0?>A@?0A>?<?<?0?>?>A>A0A>?<?0=<?<?<?<?0?<?<?0000006;0;890=<0000000:98;0000000000000?0?0000008;:?8A<A>A0000008?:?>A@A0A@A0A:;8?>?>A0A@A@A0A:;<?>?0?>A@A@A0A:;<?0?<?<A<A<A0A:;0000006;8;0=<;0=000000:;:;:=00000000000A0A0A00008;:=:A<A@A>A0000:=:?<A@A@A0A@A0A<=:?>A@A0A@A@A0A<=<?>A0A@A@A>A0A<=<?0?<A<A<A<A0?",
  "0000000;:=<=<=<=0000006=:=:=<?<?0000008=<=<=<?>=00000A0A0A0A0A0A0000<A@A@A@A@A@A0=:?0A>A@A@A@A<A0=<?>?0A@A@A@A<A0=<?<?<A0A<A<A<A0000008;0=<=<=<=0000000=:=:=<?<?0000008=<=<=<?>=0000000A0A0A0A0A000000>A@A@A@A@A8;0?<A0A@A@A@A<A:;0?>A@A0A@A@A<A:;0?<A<A<A0A<A<A0000008;:;0=<=<=0000006=0=:=<=<=00000000<=<=<=<=090000000A0A0A0A8?000000@A@A@A<A0?>=0A@A0A@A@A<A<?<?0A@A@A0A>A<A<=<=0A<A<A<A0?<?0000000;:=<=0=<=0000000;:=0=<=<=0000000000<=<=<=0;0;0000000A0A0A:=:=000000@A@A<A<=0=<=0A@A0A@A<A0=<=<=0A@A@A0A<A<=<=<=0A<A<A<A0=000000470=<=<=0=000000650=:=0=<=000000000000<=<=0;0=0=0000000?0?8?:?<?000000>A<?<?>?0?>?0A@?0A<?<?0?>?>?0A>A>A0?0=<?<?<?0?<?<?<?00000089890=<=<=00000009690=<=0=00000087000000<=0;0?0?0?0000000=8?:?>?>?000000<?8?>?>?0?>?0?>?0?<?>?0?>?>?0?>?<?<?0?<?<?<?0?<?<?000000098;8;0;:;000000690;:90;:;000000898;0000000=0=0A0A0A000000<=:?<A@A@A000000<=:?>A@A0A@A0A:;<=<?>A0A>A>A0A:;<=<?0?<?<?<?0?:;0000008;0;8=<;0=0000006;:=0=:=0=0000008;:=<;00000?0?0?0A0A0A0000<?>?>?>A@A@A0000<?>?<?>A@A0A@A0A<?>?>?>A0A>A@A0A<?<?<?0?<?<A<A0A",
  "0000008;0?<?<?<?0000000=:?>?>?<?000000:?<?<?>?<?0000:=<?>?>?>?>?00000A0A0A0A0A0A0000<A@A@A@A@A>A0?>=0A>A@A@A>A<A0?<?<?0A<A<A<A<?0000008=<?0?<?<?000000:=0?>?>?<?0000000?<?<?>?<?000000<?>?>?>?>?0000000A0A0A0A0A000000>A@A@A@A>A:;0?>?0A@A@A>A<A:;0?>?<A0A<A<A<?0000008;:=<?0?<?000000:;:=0?>?<?000000:?0?<?>?<?80000000>?>?>?<?0;0000000A0A0A0A:=000000@A@A@A<A0=<=0?>A0A@A>A<A<=<=0?<?<A0A<A<?0000000;8?<?<?0=0000000=:?>?0?<?0000000=<?0?>?<?4765000000>?>?<?0=0=0000000A0A0?<=:=000000@?>A<?<=0=<=0?>A0A>A<?0=<=<=0?<?<?0?<?000000470?8?<?<?000000690?>?>?0?000000890?<?0?<?476989000000>=<?0?0?0?0000000?0?8?>?<?000000>?<?<?>?0?>=0?>?0?<?<?0?<?<?0?<?<?0=0000008;8;0=<=<=0000006;:90=<=<=0000000;8;0=<=0=476;:;:;000000<=0=0?0?0?0000000=<=:?>?>?000000<=<=<?>?0?>?0?<=0=<=<?0?<?<?0?<=<=0000006;8;:;0;:;0000000;:=:=0=:;0000008=0=<;0=:;476;:=<;:=0000000?0?0?0?0?000000<?>?<?>?>?000000<?>?>?>?0?>?0?:;<?<?<?0?<?>?0?:;0000000;8;8=<=0=000000:=0=:=<=0=000000:=<?0?<?0=476;:=<=<?>=00000?0?0?0?0?0?0000<?>?>?>?>?>?0000<?>?>?>?>?0?>?0?<?<?<?<?0?<?>?0?",
  "0000008=<?0?<?<?000000<?0?>?>?<?0000000?>?>?>?<?0;:=0?<?>A>A>A<?0000<?>?>A@?>A>?00000?0?0A0A0A0?0000>?>?>?>?>?>?0?>?0?<?<?<?<?<?0000008?<?<?0?<?000000:?>?0?>?<?000000<?0?>?>?<?40098?0?>A>A>A<?000000>?>A@?>A<?0000000?0A0A0A0?000000>?>?>?>?<?<00=<?0?<?<?<?<?0000006?8?<?<?0=0000006?>?>?0?<?000000<?>?0?>?<?09690=<?0A>A>A<?87000000>A@?>A<?0=0000000A0A0A0?<=000000>?>?>?<?0=<=0=<?0?<?<?<?0000000;8?8?<?<?0000000?:?>?>?0?0000000?>?>?0?<?8909870?>?0?>?<?8969000000>?>?<?0=0=0000000?0?0?<=<=000000>?>?<?<=0=<=0=<?0?<?<?000000470=<=<=<=0000006;0?:?<?<?000000:;0?>?>?0?8;6;0;:;0?>?0?<?8;:98;000000>?<?0=0=0=0000000?0?<=<=<=000000<=<=<=<=0=<=0=<=0=<=0000008;8;0=<=<=000000:=:=0=<=<=0000008=<=0=<=<=8;:=8=0=<=0=<=0=8;:=<=<=000000<=0=0=0=0=0000000=<=<=<=<=000000<=<=<=<=0=<=0=<=0=0000006;8;:;0;:;0000006=:=:=0=:;0000000=<?<?0?:;8;:=8?<?0?>?0?:;8;:=<?>?>?0000000?0?0?0?0?000000<?>=<?>=<?000000<?<?<?<?0?<=0=<00000008;8?8?<?0?0000000;:?>?>?0?0000008?0?<?>?0?8;:=8?<?>A0A>A0?8;:=<?>?>A@?00000?0?0?0?0A0A0000<?>?>?>?>?>?0000<?<?<?<?<?0?>?0?",
  "0000008?<?>?0?<?000000:?>?0?>?<?000000>A0A>A>A<?0=:=:?0A@A@A>A<A0=<=0A>A@A@A@A<A0000<A@A@A@A@A<A00000A0A0A0A0A0A0000:;:;:;:;:;:;0000006?8?>?<?0=0000006?>?>?0?<?000000>?>A0A>A<?650=:?<A0A@A>A<A470=<A0A@A@A@A<A000000@A@A@A@A<A0000000A0A0A0A0A000000:;:;:;:;:;0000008;8?8?<?<?000000:?:?>?>?0?0000008A>A>A0?<?6;:90?<A@A0A>A<A0;8;0?>A0A@A@A<A89000000@A@A@A<A0=0000000A0A0A0A<0000000:;:;:;:;0000000=<=<=<=<=0000000=:?:?<?<?0000000A<A>A>A0?0969890A@A@A0A<?8;0;8;0A@A0A>A<?8;:9000000@A>A<?0;0;0000000A0A0?:;:;000000:;:;:;000000470?<?<?<?0000006;0?>?>?<?000000:=0?<?>?<?6;0;8=<;0?>?>?0?8;:=0=:=0?>?0?<?:;:=<;000000>?>?0;0=0=0000000?0?:;:;:;000000:;:;0000008;8;0?<?<?000000:=:=0?>=<?0000008?<?0?<?<?6;6=0=<?>?0?>=<?8;:=<?0?>?0?<?0?:;:=<?>?000000<=0;0=0?0?0000000=:;:;:;:;000000<00000006=8=:=0;:;000000:=<=:=0=:;000000:?<?<?0?:;6=:=:?0?>A>A0A:;8=<=<?>A0A@A0A:;:=:=<?>A@A0000000;0=0?0A0A000000:;:;:;:;:;0000000000008;8?8?<?0?0000006=:?>?>?0?0000000=<?<?>?0?6=:=:?<A0A>A>A0A8=<=<A>A@A0A@A0A:=:=<A@A@A@A00000;0=0A0A0A0A0000:;:;:;:;:;:;0000",
  "0000006?8?>?<?0=0000006?>?>?0?<?000000>?>A0A>A<A0=6?<?>A0A@A@A<A0?<?>?0A@A@A@A<A0?>?0A>A@A@A@A<A0000>A@A@A@A@A<A00000A0A0A0A0A0A0000008;8?8?<?<?000000:?:?>?>?0?0000008A>A>A0?<?670?8A>A@A0A>A<A670?>A@A0A@A@A<A670?<A0A@A@A@A<A000000>A@A@A@A<A0000000A0A0A0A0A0000008;:=<=<=<=000000:=:?:?<?<?000000:A<A>A>A0?6;:;0A<A@A@A0A<A8;:;0A@A@A0A@A<A0=:=0A>A0A@A@A<A<;000000@A@A>A<A0=0000000A0A0A0?0000000?<?<?<?<?0000000?>?>?>?<?0000000?>?<?>?<?8;6;8;0A>A>A>A0?0;:=:=0A@A@A0A<?8=0=<;0A@A0A>A<A<;:=000000@A@A<A0=0=0000000A0A0A000000470?<?<?<?0000006;0?>?>?<?000000:=0?>?>?<?0;:=:=<=0?>?>?<?8;0=<?<?0?>?>?0?8=:=0?>=0?>?0?<?<=<=<?000000>?>?0=0=0=0000000?0?0000008;8;0?<?<?000000:=:=0?>?<?0000008?<?0?>?<?8;0;8?<?>?0?>?<?8?:?0?>A>A0A>?<?8?>?<?0A@?0A>?0?<?>?>?>A000000>?0?0?0?0?0000000?0000006=8=:=0;:;000000:=<=:=0=:;000000:?<A<A0A:;8;6=0=<A>A@A0A:;8?:?<?0A@A@A0A:;8?>?<?>A0A@A0A:;<?>?>?>A@A0000000?0?0?0A0A0000000000008=8?8?<?0?000000:?<?>?>?0?000000:?>?<?>?0?8=:?:?0?>A>A>A0A8?<?>?>A0A@A@A0A8?>?<?>A@A0A@A0A<?>?>?>A@A@A00000?0?0?0A0A0A0000",
  "00000;0?0A0A0A0A00006=:A>A@A@A>A00000=<A@A@A@A>A0000:A0A@C@C@C>A:=<=<A@C0CBC@C>A<=<=<A@CBC0C@C>A:=<=<A<C@C@C0A>A:=:=:=:A:A@A@A0A0000000?0A0A0A0A000000:?>A@A@A>A00008?0?<C@C@C>A0000<?>A0CBC@C>C:90?<?>C@C0CBC>C8;0?>?>CBA@C0C>C:;0?<?>C>C@C@A0A:;0=:?<?:A<A>A>A010000000?0A0A0A00000000:A>A@A>A00000?<?0A@C@C>C00000?>A>A0CBA>C:=:=0?>A@A@C0C>C<=:=0?>A>A@A@A0A:=<=0?>?>A>A>A>A:=:=0?>?>?>?>?>?01010000000?0?0?0000000000>A>A>A00008;0A<A0A@A>A0000:=0A@A@A0A>A8;:=<;0A@A@A@A0A:;:=:=0A@A@A@A>A:;:=<;0A@A@A@A>A:;:=:=0A@A>A>A>A0109090000000A0A00008=000000>A@?00000?<?0A@A0A>A0000:?>?0A@A@A0A0?>?<?>?0A@A@A>A<?<?>?>?0A@A@A>A:=<?<?>?0A@A@A>A:=:=:?<?0A@A>A>A010;0;0;0000000A0000:;:=000000@A0000:?0A<A0A@A0A00000?>A@A0A@A>A:=0?<?>A@A0A@A>A0=<?>?>A>A0A@A>A:=<?<?<?>?0A@A>A:=:=:=:?<?0A@A>A01070=0=0=00000000006?<?<A0000000000<?>?0C@C0C<=0000>A0A>CBA0C<=:=<?0A@A@C@C0C<=:=0=<A>A>A@A0A<=0=<=<?>?>A>A0A<=:=:=:?:?:?>?0?<=010;0;0?0?0?00000000:?:?>?>A000000008A>A>A0A@A0A0000>A@A0A@A@A0A:=<?<A0A@A@A@A0A<=<=0?>A@A@A@A0A<=0=<?>A@A@A@A0A0=<=:?<A:A<A>A0A",
  "010547698;:=<=<=00000=0A0A0A0A0A00008?<C@C@C@C>A00000?>CBCBC@C>A:=<?<A0CBCBC@C>A<=<?>A@C0C@C@C>A:=<?<A@A@A0A@A>A:=:=:A:A@A@A0A>A010107698;:=<=<=00000=0A0A0A0A0A00000=<A@A@A@A>A0000:A0A@C@C@C>A:90=<A@C0CBC@C>A8;0=<A@CBC0C@C>A:90=<A<C@C@C0A>A8;0=:=:A:A>A>A0?200000008;:=<=<=000000000A0A0A0A00000000<C@C@C>A00000?>A0CBC@C>C:=:=0?>C@C0CBC>C<=:=0?>CBA@C0C>C:=<=0?>C>C@C@A0A:=:=0?<?:A<A>A>A2323000000:=<=<=00000000000A0A0A0000000000@A@A>A0000:=0A>A0A@A>A0;:=<;0A@A@A0A>A:;:=:=0A>A@A@A0A:;:=<;0?>A>A>A>A:;:=:=0?>?>?>?>?232543000000<=<=0000090000000A0A00008?000000@A@A00000?>?0A@A0A>A:=0?<?>?0A@A@A0A0=<?>?>?0A@A@A>A:=<?<?>?0A@A@A>A:=:=:?<?0A@A>A>A23254545000000>000000=0=0000000?0000:=<A000000>A0000<?0A@A0A@?0A:=<=0?>A@A0A>A>A:=0=<?>A>A0A@?>A0=<=<?<?>?0A>A>A:=:=:=:?<?0?>?>?232547676700000000000?0?0?00000000008?>?<A0000000000>?>A0A@A0A<=:=<?<?0A@A@A0A<=<=<=0?>A>A@A0A<=:=0=<?>?>A>A0A<=0;:=:?:?:?>?0?<=232547698989000000000=0?0A0A00000000:?<A>A@A00000000:?>A@A0A@A0A8=:?<?>A0A@A@A0A8=<?>?0?>A@A@A0A:=<?0?>?>A@A@A0A:=0=:?<?:A<A>A0A",
  "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000020098;0=:?<A>A>A00000;:=<?>A@?>A00000?0C0C0C0C0C00000?>CBA@CBA>C:90?<A0C@C@C@C>C8;0?>A@A0A@A@A>A:90?<A@A@A0A@A>A8;0=:A:A>A>A0A>A0320098=0?<A>A>A00000000<?>A@?>A000000000A0A0A0A00000000@A@A@A>A0=:=0A@A0A@A@A>A<=:=0A@A@A0A@A>A:=<=0A<A@A@A0A>A:=:=0=:A:A>A>A0?2005400;:?0A>A>A0000000000>A@?>A00000000000A0A0A0000000000@A@A>A8;0=<;0A@A0A@A>A0;:=:=0A@A@A0A>A:;:;:;0A>A@A@A0A:;:;:;0?:A<A>A>A254707670=<?0?>?000067000000>?>?00000;0000000A0A0000:?000000@A>A:=<=0?>?0A@A0A>A:=0=<?>?0A@A@A0A0=<=<?>?0A>A>A>A:=:=:?<?0?>?>?>?23294909890?>?0?00008989000000>?00000?0?0000000?0000<?>?000000>?:=<=<?0?>?0?>?0?<=:=0?>?>?0?>?>?:=0=<?<?>?0?>?>?0;:=:=:?<?0?>?>?25496;6;0;:;0?>000008;:;:;00000000000?0?0?0000000000:?>?>A0000008=:?<?>?0A@A0A<=8=<?>?0?>A@A0A<=:=<?0?>?>A>A0A<=:=0=:?:?:?>?0?<=25498;8=8?0?<?0=00008;:=<?>=000000000?0A0A0A00000000:?>A@A@A0000:=<?<?>A@A0A@A0A:=:?>?>A0A@A@A0A:;:?<?0?>A@A@A0A:;:=0=<?:A<A>A0A",
  "23298;0=<?<?>?>?00000=:=:?>A>A>A00008=<=<?>A@?>A00000?0A0A0A0A0A0;0=<?>A@A@A@A@A0;:=0?>A>A@A@A>A0;:=<?0?>A@A@A>A0;:=<=<?0A>A>A>A2009898;0?<?>?>?00006=0=:?>A>A>A00000=<=<?>A@?>A00000?0A0C0C0C0C090=0?>A@CBCBC@C8;0=<?0A>C@C@C>C:90=<?>?0A@A@A>A8;0=:?<?>A0A>A>A25430;8=<?0?>?>?00000;:=0?>?>?>?00000000<?>?>?>?000000000A0A0A0A:;000000@A@A@A>A0=:=0?>A0A@A@A>A:=<;0?>?>A0A@A>A:=:=0?:?>?>A0A>A0327470=<=<?0?>?0000650=:?0?>?>?0000000000>?>?>?00000000000A0A0A8;:;000000@A@A>A:;0;:;0?>A0A@A>A0;:;:;0?>A@A0A>A:;:;:;0?:A>A>A0?200549870?<?>?0?000009690?>?0?>?000087000000>?>?00000=0000000A0A:=<=<=000000@A>A<=<=0=<=0A@A0A>A:=0=<=<=0A@A@A0A0;:=:=<=0A<A>A>A2547076;8;0?>?>?0000690;:90?>?0?0000898;000000>?00000=0=0000000?8=:=<=<=000000>?8=<=<=0=<=0?>?0?:=<=0=<=<=0?>?>?:=0=:=:=<=0?>?>?23274;0;8=<;0=<=00006;:=0=:=0=<=00008;:=<;00000000000?0?0?000000:=<=<?>?>?000000:=:=<?>?0?>?0?<=:;:=<?0?>?>?0?<=:;:=0=:?:?>?0?<=25476;6;0;:?<?0?00006=:=:=0?>=0?00008=<=<=<?000000000?0A0A0A0000:=<=<?>A@?>A0000<=<=<?>A>A0A@?0A:=<=<?<?0?>A>A0A:=:=:=0=:?<?>?0?",
  "254;8=<?0?>A>A>A0000:=0?>A>A@A>A00000?<?<A@A@A>A0000:?>?>A@A@A@A00000?0?0A0A0A0A0000<?>?>A@A@A@A0=<=0?>?>A>A>A>A0=<=<?0?>?>?>?>?200;4;:=<?0A>A>A0000:;:=0A>A@A>A00008?0?<A@A@A>A000000>?>A@A@A@A0000000?0A0A0A0A000000>?>A@A@A@A890=<?0?>A>A>A>A890=<=<?0?>?>?>?25430;6?<?>A0A>A00000=:?>A0A@A>A00000=<?0A@A@A>A00000000>A@A@A>A090000000A0A0A0A8;000000>A@A@A>A0;:;0?>?0A>A>A>A:;:;0?<?>?0?>?>?2327470?8?>?>?0?0000690?>?>A0A>A0000870?<A0A@A>A0000000000@A@A>A0;0;0000000A0A0A:;:;000000>?>?>?:;0;:;0?>?0?>?>?0;:;:;0?>?>?0?>?03274;8;0?:A>A>A00006;:90A>A@A0A00000;8;0A@A0A>A0000:9000000>A>?0;0=0=0000000?0?8=:=<=000000>?>?:=<=0=:=0?>?0?>?:=0=:=:;0?>?>?0?20076;6;:;0?>?>?00000;:=:=0?>?>?00008;0=<;0?>?0?0000:;:=000000>?0;0=0=0=0000000?:;:=<=<=000000>?:;:=<=0=<=0?>?0?:;:=0=:=:=0?>?>?2549098;8?<?0?<=00008=0=:?>=0?<=00008=<?0?<?0?<=0000:=<?>=0000000=0=0=0?0?000000<=<=<=<=<=000000:=<=<=<=0=<=0=<=:=:=:=0=:=<=0=<=232;4;0;:?:?>?0?0000:=:=0?>A>A0A00008?<?<?0A@?0A0000:?>?>?>A00000=0?0?0?0?0?0000<=<?>?>?>?>?0000:=<?<?>?>?0?>?0?:=:=:?:?0?<?<?0?",
  "254;4?<?<A0A>A>A0000:?>A0A@A@A>A0000:?0A@A@A@A>A00000A>A@A@C@C>C0000<A@A@A@CBA@C00000A0A0A0C0C0C0000<=<?>A@A@A@A0=<=0=<?<A>A>A>A20076?6?<?>A0A>A00006?>?>A0A@A>A0000:?<A0A@A@A>A0000:A0A@A@C@C>C000000@A@A@CBA>C0000000A0A0C0C0C000000<?>?>A@?>A:00=<=0?<?>A>A>A25430;8?8A>A>A0?00000=:A>A@A0A>A00000?<A@A0A@A>A00000?>A0A@A@A>A80000000@A@A@A>A0;0000000A0A0A0A:;000000>?>A@?>A0;:;0=<?0?>A>A>A2327470;:A:A>A>A0000690A:A@A@A0A0000890A@A@A0A>A0000890A@A0A@A>A8769000000@A@A>A0;0;0000000A0A0A:;:;000000>A@?>A:;0;:;0=<?0A>A>A25494;8;0?<?>?>?00008=:=0A>A>A>A00008=<;0A@A@A0A00000=:=0A@A0A>A8;:=<;000000@A>A0;0=0=0000000A0A:;:;:;000000>?>?:;:;0;:;0?>?0?>?03276;6;:;0?>?>?00006=:=:=0?>?>?00000=<?<?0?>?>?0000:?0?>?0?>?0?8;:=<?>?000000>?0;0=0?0?0000000?:;:;:;:;000000>?:;:;:;0;:;0?>?0?20098;8=8?<?0?<=00000;:=<A>A0A<=00008?0?<A@?0A<=0000:?>A0A>A0A<=8;:=<?>A@?0000000;0=0?0A0A000000:;:=<=<=<=000000:;:=:=:=0=<=0?>02549098;:?:?>?0?00008=0=:A>A>A0A0000:?<?0A@A@A0A0000:?>A>A0A@A0A8;:=<?>A@A@A00000=0=0?0A0A0A0000:=<=<=<?>?>?0000:=:=:=:?:?0?>?0?",
  "25476?6?<A@A0A>A00006?>?>A0A@A>A0000<?>C0C@C@C>A0000:?0CBCBC@C>A0;:=0A>CBCBC@C>A0000<A@CBCBC@C>A00000A0C0C0C0C0A0000:;:;:=<=<=<=200;8;8?8A>A>A0?0000:?:A>A@A0A>A00008?>A@C0C@C>C0000:?>A0CBCBC>C800=<?0A@C@C@C>C000000>A@A@A@A>A0000000A0A0A0A0A000000:;:=<=<=<=25430;:;:A:A>A>A00000=:A:A@A@A0A00000?<C@C@C0C>C00000?>CBC0CBC>C0;:90?>C0CBC@C>C8;000000>C@C@C>A0;0000000A0A0A0A:0000000:=<=<=<=2327470?<?<?>?>?0000690?>A>A>A>A00008;0A<A@A@A0A0000:90A@A@A0A>A890;8;0A@A0A@A>A8969000000@A@A>A09090000000A0A0A8989000000<=<=<=25494;8;0A@?>A>?00008=:=0A>A>A>A00008=<=0A@A@A>A0000:=<=0A@A@A0A8;:=0=<=0A@A0A>A8;:=<=000000@A@A0;0=0=0000000A0A898989000000<=<=254;6;6;:;0?>?>?0000:=:=:=0A>A>A00008?<A<A0A@?>A00000?>A@A0A>A>A:;:?<?0A@A0A@?0A8;:?>?>A000000>A0;0?0?0?0000000?89898989000000>003298;8=8?<?0?<=00006=:=<A>A0A<=00000=<?<A@A0A<=0000:?0?>A@A0A<=:;:=<?>?0A@A0A<=8;:=<?>?>A0000000;0=0?0?0?000000898989898900000020098;8?:?:?>?0?00000;:?>A>A>A0A00008?0?<A@A@A0A0000:?>A0A@A@A0A:;:?<?>A@A0A@A0A8;:?>?>A@A@A00000;0?0?0A0A0A0000898;:98;:98;0000",
  "254;8;8?8A@A@A0A0000:?:A>A@A0A>A00008?>A@C0C@C>C0000<?>A0CBCBC>C0=<=<?0A@C@C@C>C0=<=0?>A@A@A@A>A0000<?>A@A@A@A>A00000?0A0A0A0A0A200;8;:;:A:A>A>A0000:=:A:A@A@A0A0000:?<C@C@C0C>C0000:?>CBC0CBC>C690=<?>C0CBC@C>C870=<?0?>C@C@C>A000000>?>A@A@A>A0000000?0A0A0A0A25430?<?<?<?>?>?00000?>?>A>A>A>A00000?<A<A@A@A0A00000?>A@A@C0C>C:;:;0?>A@A0CBA>C0;:;0?>A0A@C@C>C8;000000>A@A@A>A090000000A0A0A0A2327470?<?>?>?>?0000690?>A>A>A>A00008;0?>A@A@A>A0000:;0A>A@A@A0A0;:;:;0A@A@A0A>A8;0;8;0A>A0A@A>A:;:;000000>A>A>A0;0;0000000?0?0?25494;8;0A@A>A>A00008=:=0A@A@A>A00008?<?0A@A@A>A0000:?>=0A@A@A>A:;0=<?<?0A@A@A0A8;:=0?>=0A@A0A>A:;:=<?000000@A@A0;0=0=0000000A0A254;6;6;:;0A@A>A0000:=:=:=0A@A>A0000:?<A<A0A@A>A0000:?>A@A0A@A>A8;:=0?>A@A0A@A>A8=:=<?0A>A0A@A0A:=<=<=<?000000@A0=0=0=0=0000000A254;8=8=8?<?0?<=0000:=<=<A>A0A<=00008?<?<C@C0C<=00000?>A>CBA0C<=:=<=<?0A@C@C0C<=8=:=<?>A0A@A0A<=:=<=<?>?>A0000000=0=0?0?0?00000003298;:?:?:?>?0?00006=:?>A>A>A0A00000=<A>A@A@A0A0000:A0A@A@A@A0A:=<=<A@A0A@A@A0A8=<=<A>A@A0A@A0A:=<=<?<A@A@A00000=0=0=0A0A0A0000",
  "00000;0?0?0?0?0?000000:?>?>?>?<?0000008?>?>?>?<?0000000?>A>A>A<A0=<=<?>A0A@A@A<A0=<=<?>A@A0A>A<A0=<=<?<A>A>A0?<?0=:=:=:?:?<?<?0=0000000;0?0?0?0?0000006=:?>?>?<?0000000=<A>A>A<A000000:A0A@A@A<A6=<=<?>A@A0A>A<A8=<=<?>A@A@A0A<?8=<=<?>A<A>A>A0?8=:=:?:?:?:?>?<?010000000?0?0?0?00000000:?>?>?<?0000008?0?<?>?<?000000<?>A0A>A<?8;:;0?>?>A@?0A<?8=:=0?>?>A>A>A0?<=<=0?>?>?>?>?<?:=:=0?>?<?<?<?<?01010000000=0=0=0000000000:?<?<?0000000?<?0?>?<?0000000?>?>?0?<?8;6;8;0?>?>?>?0?:;:=:=0?>?>?>?<?:;:=<;0?>?>?>?<?:;:=:=0?>?<?<?<?0101010000000?0?000000000000>=<?0000008;0?<?0?<?000000:=0?>?>?0?0;:=<=<=0?>?>?<?:=:=<=<=0?>?>?<?:=<=<=<=0?>?>?<?:=:=:=<=0?>?<?<?010109090000000?0000008=000000>?0000000?<?0?>?0?000000:?>?0?>?<?8=0=<?>?>?0?>?<?0=<=<?>?>?0?>?<?:=<=<?<?>?0?>?<?:=:=:=:?<?0?>?<?01010;0;0;000000000000:;:=000000000000:?0A<A0A:;0000000?>A@A0A:;8=<=0?>?>A@A0A:;:=0=<?>?>A@A0A:;0=<=<?>?<A>A0A:;:=:=:?:?:?<?0?:;0101070=0?0?00000000006?<?>?0000000000<?>?0A>A0A000000>A0A>A@A0A8=:=<?0A@A@A>A0A<=<=0?>A>A>A>A0?<=0=<?>?>?>?>?0?0=:=:?:?:?:?<?0?",
  "01032547698;:;:;0000000?0?0A0A0A000000>A>A>A@A>A000000>A@A@A@A<A0=<?<?>A@A@A>A<A0=<?>?>A@A@A@A<A0=<?<?>A@A@A>A<A0=:=<?<A<A<A<A<?01010547698;:;:;0000000?0?0?0?0?0000008?>?>?>?<?0000000?>A>A>A<?6=<=<?>A0A@A>A<?8=<=<?>A@A0A>A<?8=<=<?<A>A>A0?<?8=:=:=:?:?>?>?0?20030107698;:;:;0000000=0?0?0?0?0000000=<A>A>A<A000000:A0A@A@A<A8;:;0?>A@A0A>A<A8=:=0?>A@A@A0A<?<=<=0?>A<A>A>A0?:=:=0?:?:?:?<?<?23230000008;:;:;00000000000?0?0?0000000000<?>?<?0000000?>?0?>?<?0;6;8;0?>?>?0?<?:;:=:=0?>?>?>?0?:;:=<;0?>?>?>?<?:;:=:=0?>?<?<?<?232323000000:;:;0000000000000?0?000000000000>?>?000000:=0?>?0?<?8;0=<=<=0?>?>?0?0=:=<=<=0?>?>?<?:=<=<=<=0?>?>?<?:=:=:=<=0?>?<?<?23232543000000<0000000090000000=0000008?000000<=0000000?>?0?<?0?8=<=0?>?>?0?>=<?:=0=<?>?>?0?<?<?0=<=<?<?>?0?>=<?:=:=:=:?<?0?<?<?23232545450000000000000=0=000000000000:=<A000000000000<?0A@A0A:;8=:=<?0?>A@A0A:;<=<=0?>?>A@A0A:;<=0=<?>?<A>A0A:;0=:=:?:?:?<?0?:;23232547676700000000000?0?0?00000000008?>?<?0000000000>?>?0?>?0?6=6=<?>?0?>?>?0?8=<=<?0?>?>?>?0?<=<=0?>?>?>?>?0?:=0=:?:?:?:?<?0?",
  "03200;8=:?<?<?<?000000:?<?>A>A>A000000<A>A>A@A>A000000<A@A@A@A@A0;6=0=<A@A@A@A@A0=:=<?0A@A@A@A>A0=<=<?>A0A>A>A>A0=:=:?<?<?0?<?<?000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000320098;0?:?<?<=0000000;:?>=<?<=0000000?0?0?0?0?0000000?>A>A>A<?0;:;0?>A0A@A>A<?8=:=0?>A@A0A>A<?:=<;0?<A>A>A0?<?:=:=0=:?:?<?<?0=200320098?0?<?<=0000000000>=<?<=00000000000A0A0?0000000000@A>A<?8;0;8;0A@A0A>A<?0;:;:;0A@A@A0A<?:;:;:;0A<A>A>A0?:;:;:;0=:?:?<?<?232305400;:=0=<=000000000000<=<=0000000000000?0?000000000000>?<?8;:=0=<=0?>?0?<?:=0=<=<=0?>?>?0?0=<=<=<=0?>?>?<?:=:=:=<=0?<?<?<?23254707670=<=0=00000067000000<=0000000;0000000=000000:?000000<=8=:=<?0?>?0?<=0=<=:=0?>?>?0?<=<=<=0=<?<?>?0?<=<=0=:=:=:?<?0?<=<=2323294909890=<000000089890000000000000?0?000000000000<?>?0000006=6=<?>?0?>?0?:;8=<=<?0?>?>?0?:;<=<=0?>?<?>?0?:;:=0=:?:?:?<?0?:;2325496;6;0=<;0=0000008;:;:=00000000000?0?0?0000000000:?>?>?00008;:=8?>?>?0?>?0?:;:=<?>?0?>?>?0?:;:=<?0?>?>?>?0?:;:=0=:?:?:?<?0?",
  "0545498;8=<=<=<=0000006=:=:=<?<?0000008=<=<=<?>=0000000A0A0A0A0A0;0;8?<A@A@A@A>A0;:=0?>A>A>A>A<A0;:=<?0?>?>?>?<?0;:=<=<?0?<?<?<?2323298;0=<=<=<=0000000=:=:=<?<?0000008=<=<=<?>=0000000A0A0A0A0A090=0=<A@A@A@A>A890=<?0A>A>A>A<A890=<?>?0?>?>?<?890=:?<?<?0?<?<?232309898;0=<=<=0000006=0=:=<=<=0000000=<=<=<=<=0000000A0A0A0A0A8;0;0?0A@A@A@A<A0=:=0?>A0A>A>A<A:=<;0?>?>?0?>?<?:=:=0?:?<?<?0?<?0325430;8=<=0=<=0000000;:=0=<=<=0000000000<=<=<=00000000000?0?0?8;6;000000>?>?<?:;0;:;0?>?0?>?<?0;:;:;0?>?>?0?<?:;:;:;0?:?<?<?0=200327470=<=<=0=000000650=:=0=<=000000000000<=<=0000000000000?0?8;:=<=000000>?<?:;:=0=<=0?>?0?<?:;0=<=<=0?>?>?0?0;:=:=:=0?:?<?<?23230549870=<=<=00000009690=<=0=00000087000000<=0000000=0000000=6=6=<=<=000000<=8=<=<=0=<=0=<=0=:=<=0=<=<=0=<=<=:=0=:=:=<=0=<=<=232547076;8;0;:;000000690;:90;:;000000898;0000000000000?0?0000008;:=8?>?>?000000:;:=<?<?0?<?0=:;:;:=<=0=<=<=0=:;:;:=0=:=:=<=0=:;2323274;0;8=<;0=0000006;:=0=:=0=0000008;:=<;00000000000?0?0?00008;:=:?<?>?>?0000:;:=<?>?>?0?<?0?:;:=<?<?0?>?>?0?:;:=:=0=:?:?<?0?",
  "0323298;0?<?<?<?0000000=:?>?>?<?0000008?<?<?>?<?000000:?>?>?>?>?00000?0?0?0?0?0?0000<?>?>?>?>?>?0;:=0?>?>?>?>?<?0;:=<?0?<?<?<?<?23254;8=<?0?<?<?000000:=0?>?>?<?0000000?<?<?>?<?000000:?>?>?>?>?0000000?0?0?0?0?000000>?>?>?>?>?890=<?0?>?>?>?<?890=<=<?0?<?<?<?23230;4;:=<?0?<?000000:;:=0?>?<?0000008?0?<?>?<?00000000>?>?>?<?090000000?0?0?0?8;000000>?>?>?<?0;:;0?>?0?>?>?<?:;:;0?<?<?0?<?<?2325430;6?<?<?0=0000000=:?>?0?<?0000000=<?0?>?<?0000000000>?>?<?0;0;0000000?0?0?:;:;000000>?>?<?:;0;:;0?>?0?>?<?0;:;:;0?<?<?0?<?032327470?8?<?<?000000690?>?>?0?000000870?<?0?<?000000000000>=<?0;0=0=0000000?0?8=:=<=000000<=<=:=<=0=:=0=<=0=<=:=0=:=:;0=<=<=0=2003274;8;0=<=<=0000006;:90=<=<=0000000;8;0=<=0=000000:9000000<=0;0=0=0=0000000=:;:=<=<=000000<=:;:=<=0=<=0=<=0=:;:=0=:=:=0=<=<=2323076;6;:;0;:;0000000;:=:=0=:;0000008;0=<;0=:;000000:;:=0000000=0=0=0=0=000000<;:=<=<=<=000000:=:=<=<=0=<=0=:;:;:=:=0=:=:=0=:;232549098;8=<=0=0000008=0=:=<=0=0000008=<?0?<?0=000000:=<?>=00000=0=0=0=0?0?0000<=<=<=<=<=<=0000:=<=<=<=<=0=<=0=:=:=:=:=0=:=<=0=",
  "03254;8;:?0?<?<?000000:?0?>?>?<?0000000?>?>?>?<?000000:?>A>A>A<?0000<?>?>A@?>A>?00000?0?0A0A0A0?0000<=<=<?>?>?>?0=<=0=<=<?<?<?<?23254;4?<?<?0?<?000000:?>?0?>?<?000000<?0?>?>?<?0000000?>A>A>A<?000000>?>A@?>A<?0000000?0A0A0A0?000000<=<?>=<?<=:00=<=0=<?<?<?<=2323076?6?<?<?0=0000006?>?>?0?<?000000<?>?0?>?<?000000:?0A>A>A<?80000000>A@?>A<?0;0000000A0A0A0?:;000000<?>=<?<=0;:;0=<=0?<?<?<=2325430;8?8?<?<?0000000?:?>?>?0?0000000?>?>?0?<?0000000?>?0?>?<?4765000000>?>?<?0;0;0000000?0?0?:;:;000000>=<?<=:;0;:;0=<?0?<?<=232327470=<=<=<=000000690?:?<?<?0000008;0?>?>?0?000000:90?>?0?<?47698;000000>?<?0;0;0;0000000?0?:;:;:;000000<=<=:;:;0;:;0=<=0=<=0325494;8;0=<=<=0000008=:=0=<=<=0000008=<=0=<=<=0000000=<=0=<=0=476;:=<=000000<=0;0;0=0=0000000=:;:;:;:;000000<=:;:;:;0;:;0=<=0=2003276;6;:;0;:;0000006=:=:=0=:;0000000=<?<?0?:;000000:?0?>?0?:;476=<=<?>?0000000;0=0=0?0?000000:;:=<;:=<;000000:;:=:=:=0=:=0=<02323098;8?8?<?0?0000000;:?>?>?0?0000008?0?<?>?0?000000:?>?0?>?0?476=<?>?>?>?00000=0=0?0?0?0?0000:=<=<=<=<=<=0000:=:=:=:=:=0=<=0=",
  "03254;4?:?<?0?<?000000:?>?0?>?<?000000<A0A>A>A<?0000000A@A@A>A<?0;:=0?<A@A@A>A<A0000<?>A@A@A@A<A00000?0A0A0A0A0A00008;:;:;:;:;:;2325476?6?<?<?0=0000006?>?>?0?<?000000<?>A0A>A<?000000<A0A@A>A<?40098?0A@A@A>A<?000000>A@A@A>A<?0000000A0A0A0A0?000000:;:;:;:;:;25430;8;8?8?<?<?000000:?:?>?>?0?0000008?>?>?0?<?000000<?>A0A>A<A09690=<?0A@A@A<A87000000>A>A>A<A0;0000000?0?0?0?:0000000:;:;:;:;2325430=<=<=<=<=0000000=:?:?<?<?0000000A<A>A>A0?0000000A@A@A0A<?8909870A>A0A>A<?8969000000@?>A<?09090000000A0A0?8989000000:;:;:;232327470?<?<?<?000000690?>?>?<?0000008;0?<?>?<?000000:;0?>?>?0?8;6;0;:;0?>?0?<?8;:98;000000>?>?0;0;0;0000000?0?898989000000:;:;2325494;8;0?<?<?0000008=:=0?>=<?0000008?<?0?<?<?000000:?>?0?>=<?8;:=8?0?>?0?<?0?8;:=<?>?000000<=0;0=0?0?0000000=89898989000000<003254;6;6;:;0;:;000000:=:=:=0=:;0000008?<?<?0?:;0000000?>?>?0?:;8;:=8?<?0?>?0?:;8;:=<?>?>?0000000;0=0?0?0?00000089898989890000002003298;8?8?<?0?0000006=:?>?>?0?0000000=<?<?>?0?000000:?0?>?>?0?8;:=8?<?>?0?>?0?8;:=<?>?>?>?00000;0=0?0?0?0?00008989898989890000",
  "0325476?6?<?<?0=0000006?>?>?0?<?000000<?>A0A>A<A000000>A0A@A@A<A0;:;:?0A@A@A>A<A0;:=0?>A@A@A>A<?0000<?>A@A>A>A<?00000?0A0A0A0?0?45454;8;8?8?<?<?000000:?:?>?>?0?0000008?>?>?0?<?000000>?>A0A>A<A650=:?<?0A@A@A<A470=<?0?>A>A>A<A000000>?>?>?>?<?0000000?0?0?0?0?25430;8;:=<=<=<=000000:=:?:?<?<?000000:A<A>A>A0?000000:A@A@A0A<?6;:;0?<A>A0A>A<?0;:;0?>?0A@?>A<?8;000000>A>A>A<?090000000?0?0?0?2325430?<?<?<?<?0000000?>?>?>?<?0000000?>?<?>?<?0000000?>?>?>?0?0969890?>?>?0?<?8;0;8;0?>?0?>?<?8;:9000000>?>?<?0;0;0000000?0?0?232327470?<?<?<?000000690?>?>?<?0000008;0?>?>?<?000000:=0?>?>?<?6;0;8=<;0?>?>?0?8;:=0=:=0?>?0?<?:;:=<;000000>?>?0;0=0=0000000?0?2325494;8;0?<?<?0000008=:=0?>?<?0000008?<?0?>?<?000000:?>?0?>?<?6;6=0=<?>?0?>?<?8;:=<=0?>?0?>?0?:;:=<=<?000000>?0;0=0=0=0000000?23254;6;6;:;0;:;000000:=:=:=0=:;000000:?<A<A0A:;000000:?>A@A0A:;6;:=:?0?>A@A0A:;8=:=<?>?0A@A0A:;<;:=<?>?<A0000000=0=0?0?0?00000003254;8=8?8?<?0?000000:?<?>?>?0?0000008?>?<?>?0?0000000?>?>?>?0?6=:=:?<?0?>?>?0?8=<=<?>?>?0?>?0?<=:=<?<?>?>?00000=0=0=0?0?0?0000",
  "0000010=0=0=0=0=00000000<=<=<=<=01000000<?<?<?:?0=000000>?>?>?:?0=<=<?>?>?>?>?:?0=<=<?>?>?>?>?:?0=<=<?>?>?>?>?:?0=<=:?:?:?:?:?:?0000000;0=0=0=0=00000000:=<=<=:=230000008=<=<=:=250000000?<?<?:?470=<?>?>?0?>?:?690=<?>?>?>?0?:?890=<?>?<?>?<?0=890=:?:?:?:?:?:=030000000;0=0=0=200000006=:=<=:=050000000=<?<?:?4;000000:?0?>?:?8;:?<?>?>?>?0?:?:=:?>?>?>?>?>?0?:=<?<?>?>?>?>?:?:=:=<?<?<?<?<?:?05050000000;0;0;4300000000:=:=:=250000008?0?<?:=09000000<?>?0?:?8;6;8;0?>?>?>?0?8;:=:=0?>?>?>?:?:;:=<;0?>?>?>?:?:;:=:=0?<?:?:?:?0505010000000;0;430000000000:=:;250000000?<?0?:?4;0000000?>?>?0?8;:=8=:=0?>?>?:?:=:=<=<=0?>?>?:?:=<=<=<=0?>?<?:?:=:=:=<=0?<?:?:=050501010000000=43000000000000<=250000008=0=<=0=29000000<?0?<=:=8=0=<=<?>=0?<=:=0=<=<=<?<?0?<=:=:=<=<=<?>=0?<=:=:=:=:=:?<?0?<=:=0505010909000000430000008=000000250000000?<?0?894;000000:?>?0?898;:=0?>?>A>A0A89:=0=<?>?>A@?0A890=<=<?>?<A>A0A89:=:=:?:?:?:?0?890505010;0;0;000043000000:;:=000025000000:?0?<?0?4;0000000?>?>?0?4=:=<?0?>?>?>?0?:=<=0?>?>?>?>?0?:=0=<?>?>?>?>?0?0;:=:?:?:?:?:?0?",
  "0000232547698989000000000=0=0=0=00000000<?<?<?:?0;000000>?>?>?:?0=:=8=0?>?>?<?:?0=<=<=<?0?>?>?:?0=<=<=<?>?0?<?:?0=:=:=:?:?:?0=:=0101032547698989010000000=0=0=0=03000000<?<?<?<?25000000>?>?>?:?470=<?>?>?>?>?:?690=<?>?>?>?>?:?890=<?>?>?>?>?:?890=<?:?:?:?:?:?2003010547698989030000000=0=0=0=200000008=<=<=:=0;0000000?<?<?:?8;:=<?>?>?0?>?:?:=:=<?>?>?>?0?:?:=<=<?>?<?>?<?0=:=:=:?:?:?:?<?:=2323030107698989050000000=0=0=0=450000000=<?<?:?49000000:?0?>?:?8;6;8;0?>?>?0?:?8;:=:=0?>?>?>?0?:;:=<;0?>?>?>?:?:;:=:=0?<?:?:?:?23232300000089890300000000000=0=230000000000<?:=290000000?>?0?:?8;0=8=:=0?>?>?0?0=:=<=<=0?>?>?:?:=<=<=<=0?>?<?:?:=:=:=<=0?<?:?:=23232323000000:0030000000000000;25000000000000:=4;000000<?0?<=0=8;:=0=<?>=0?<=:=:=0=<=<?<?0?<=:=0=<=<=<?>=0?<=:=:=:=:=:?:?0?:=:=23232325430000000300000009000000250000008?0000004;0000000?>?0?894=:=<?0?>?>?0?89:=<=0?>?>?>?0?89:=0=<?>?<?>?0?890;:=:?:?:?:?0?892323232545450000050000000=0=000045000000:=<?000047000000<?0?>?0?6=6=<?>?0?>?>?0?6=<=<?0?>?>?>?0?:=<=0?>?>?>?>?0?:=0=:?:?:?:?:?0?",
  "0320054;8;:=:=:=00000000:?:?<?:=00000000<?>?<?<?00000000>?>?>?<?0;6=0=:?>?>?>?<?0=:=<?0?>?>?>?<?0=<=<?>?0?>?>?<?0=:=:?:?:?0?:?:?2003200;8;:=:=:=03000000:=:=<=:=01000000<?<?<?:?05000000>?>?>?:?470=8=0?>?>?<?:?690=<=<?0?>?>?:?890=<=<?>?0?<?<?890=:=:?:?:?0=:=00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000450520098;0=:=:=450000000;:=<;:=250000000=0=0=0=290000000?<?<?:?8;0;8;0?>?0?>?:?0;:;:;0?>?>?0?:?:;:;:;0?<?>?<?0=:;:;:;0=:?:?:?:=45450520098;0;:;450000000000:;:;2500000000000?0?4;0000000000>?:?8;:=0=:=0?>?0?:?:=0=<=<=0?>?>?0?0=<=<=<=0?>?<?:?:=:=:=:=0?:?:?:=45452505400;:;0;45000000000000:;250000000000000;4;000000000000:=4=:=<=0?>=0?<=0=<=:=0=<?<?0?<=:=<=0=<=<?>=0?<=:=0=:=:=:?:?0?:=:=4545254707670;:04500000067000000450000000;00000047000000:?0000006=6=<?>?0?>?0?896=<=<?0?>?>?0?89<=<=0?>?<?>?0?89:=0=:?:?:?:?0?89454525294;0;8;09450000008;:90000450000000=0=00004;000000<?<?00008;:=8?>?>?0?>?0?8;:=<?<?0?<?>?0?:;:=<=0?>?>?<?0?:;:=0=:?:?:?:?0=",
  "054325098;8;:;:;050000006;:=:=:=000000008;:=<;:=000000000?0?0?0?00008?<?>?>?>?<?0;:=0?>?>?>?>?:?0;:=<?0?>?>?>?:?0;:=:=:?0?:?:?:?230545498;8;:;:;230000006;:=:=:=030000008;:=<;:=010000000?0?0?0?070=0=:?>?>?>?<?690=<?0?>?>?>?:?890=<?>?0?>?>?:?890=:?:?:?0?:?:?454525298;0;:;:;050000000;:;:;:;200000008;:;:;:;090000000?0?0?0=8;0;0=0?>?>?<?:?0=:=0=<?0?>?>?:?:=<;0=<?>?0?<?:?:=:=0=:?:?:?0=:=45452509898;0;:;450000006;0;:;:;250000000;:;:;:;090000000?0?0?0?896;0;0?0?>?>?:?8;0;:;0?>?0?>?:?0;:;:;0?>?>?0?:?:;:;:;0?:?:?:?0;450525430;8;:;0;450000000;:;0;:;250000000000:;:;0;00000000000?0?4;:;8=000000>=:?:;:=0=<=0?<?0?:?:;0=<=<=0?>=<?0=0;:=:=:=0?:?:?:=45450527470;:;:;45000000650;:;0;45000000000000:;070000000000000;6=6=<=<=000000:=6=<=<=0=<=0=<=0=:=<=0=<=<=0=<=:=:=0=:=:=:=0=:=:=4545250549870989450000000969098945000000870000000;0000000?0000008;:=8?>?>?0000008;:=<?<?0?<?0=89:;:=<=0=<=<=0=89:;:=0=:=:=:=0=8945452547076;8;0;45000000690;:90;45000000898;00000;0000000?0?00008;:=:=:?>?>?0000:;:=<=<?<?0?<?0=:;:=<=<=0?>=<?0=:;:=:=0=:?:?:?0=",
  "0543254;8;:=:=:=05000000:=:=<=:=010000008=<=<=:=00000000:=<=<=<=00000?0?0?0?0?0?0000<?>?>?>?>?<?0;:=0?>?>?>?<?:?0;:;:?0?:?:?:?:=230323298;0=:=:=230000000=:=<=:=230000008=<=<=:=00000000:=<=<=<=0000000?0?0?0?0?000000>?>?>?>?<?890=<?0?>?>?<?:?890=:=:?0?:?:?:=4545254;8;:=0=:=45000000:=0=<=:=050000000=<=<=:=20000000:=<=<=:=090000000?0?0?0?8;000000>?>?>?:?0;:;0?>?0?>?<?:?:;:;0?:?:?0?:?:=4545250;4;:;:;0;05000000:;:=0=:=250000008=0=<=:=4300000000<=<=:=0;0;0000000?0?0?8;:;000000<?>=:?:;0;:;0?>=0?<?:?0;:;:;0?:?:?0=:=454525430;6=:=:=450000000=:=<=0=250000000=<=0=:=430000000000:=:;0;0=0=0000000=0=6=:=<=000000<=:=:=<=0=:=0=<=0=:=:=0=:=:;0=:=:=0;45052327470;:;:;45000000690;:;:;25000000870;:;0;43000000000000:;0;0=0=0=0000000;8;:=<=<=000000:;:;:=<=0=<=0=:;0;:;:=0=:=:=0=:;:;454505274;8;0;89450000006;:90;89250000000;8;0;8943000000:90000000=0=0=0=0=000000<;:=<=<=<=000000:=:=<=<=0=<=0=89:;:=:=0=:=:=0=89454525076;6;:;0;450000000;:=:=0=250000008;0=<;0=43000000:;:=00000=0=0=0=0=0=0000<=<=<=<=<=<=0000:=<=<=<=<=0=<=0=:=:=:=:=0=:=:=0=",
  "054325298=0=:=:=050000000=<=<=:=01000000<=<=<=:=01000000<?<?<?:?00008=<?>=<?>=<?00000=0?0?0?0?0?0000<=<=<=<=<=<=0=<=0=:=:=:=:=:=2303254;8;:=0=:=23000000:=0=<=:=230000000=<=<=:=23000000<?<?<?:?000000<?>=<?>=:?0000000?0?0?0?0?000000<=<=<=<=:=:00;:=0=:=:=:=:=4545254;4=<=<=0=45000000:=:=0=:=25000000<=0=<=:=050000000?<?<?:?40000000>=<?>=:?0;0000000?0?0?0?:;000000<=<=<=:=0;:;0;:=0=:=:=:=454545076=6=:=:=450000006=<=<=0=05000000<=<=0=:=27000000<=0=<=:=4765000000<=<=:=0;0;0000000=0=0=:;:;000000<=<=:=:;0;:;0;:=0=:=:=454525430;8;:;:;050000000=:=:=:=230000000=<=<=0=270000000=<=0=:=476987000000<=:=0;0;0;0000000=0=:;:;:;000000:;:;:;:;0;:;0;:;0;:;45452527470;:;:;45000000690;:;:;250000008;0;:;:;27000000:;0;:;0;47698;:;000000:;0;0;0;0;0000000;:;:;:;:;000000:;:;:;:;0;:;0;:;0;450525494;8;0;89450000008=:=0=89250000008=<=0=89270000000?<?0=8947698=<?>=0000000;0=0=0?0?000000:;:=<;:=<;000000:;:=:=:=0=:=0;:0454505276;6;:;0;450000006=:=:=0=250000000=<=<=0=27000000:?0?<=0=47698=<?>=<?00000=0=0=0?0?0?0000:=<=<=<=<=<=0000:=:=:=:=:=0=<=0=",
  "0543254;8;:=0=:=05000000:=0=<=:=010000000?<?<?:?09000000>?>?>?:?098=0?:?>A>A<A:?0000<?>?>A@?>A:?00000?0?0A0A0A0?00008989898989892303254;4=:=:=0;23000000:=<=0=:=23000000<?0?<?:?250000000?>?>?:?43098?0?>?>?<?:?000000>?>?>?>?:?0000000?0?0?0?0?0000008989898989454545476=6=<=:=450000006=<=<=0=25000000<?<?0?:?47000000>?0?>?:?07670;:?0?>?<?:?67000000>?>?>?:?0;0000000?0?0?0?:0000000898989894545450;8;8;:;:;45000000:=:=:=:=250000008?<?<=0=05000000>?<?0=:=4909870?>?0?<=:=8769000000<?<=:=09090000000=0=0=8989000000898989454525430=<;:=:;450000000=:=:=:=050000000=<=<=:=270000000=<=<=0=4;6;0;:90=<=0=:=8;:98;000000<=:=0;0;0;0000000=0=898989000000898945452527470;:;:;05000000690=:=:=250000008=0=<;:=49000000<?0?:=:=4;8=8=0?>=0?<;0=8;:=<=<?000000:=0;0=0=0=0000000;89898989000000:0454525494;8;0;89450000008=:=0=89250000008=<=0=8949000000:?<?0?894;8=8=:?0?>?0?898;:=<=<?>?0000000;0=0=0?0?00000089898989890000004505254;6;6;:;0;45000000:=:=:=0=250000008=<=<=0=490000000?<?<=0=4;8=8?:?>?0?<?0=8;:=<?>?>?>?00000;0=0?0?0?0?00008989898989890000",
  "0543254;4=:=:=0;05000000:=<=0=:=01000000<?0?<?:?0;0000000?>?>?:?0;:;:?0?>?>?>?:?0;:=0?>?>?>?>?:?0000<?>?>?>?>?:?00000?0?0?0?0?0?230545476=6=:=:=230000006=<=<=0=23000000<?<?0?:?25000000>?0?>?:?450=:=<?0?>?>?:?450=<?0?>?>?>?:?000000>?>?>?>?:?0000000?0?0?0?0?4545454;8;8;:;:;45000000:=:=:=:=250000008?<?<=0=29000000>?<?0?:?4;8;0=<?>?0?>?:?0;:90=<?0?<?>?:?8;000000>?>?<?:?090000000?0?0?0=4545450;8;:;:;:;45000000:=:=:=:=25000000:=<=<=:=47000000:?<?<=0=0769890?>?<?0?:?6;0;8;0?>?0?>=:?8;:9000000<?<?:?0;0;0000000=0=0=454525430=<=:=:=450000000=<=<=:=250000000=<=<=:=070000000=<=<=:=6;0;8;:;0=<=<=0=6;:=0=:=0=<=0=:=:;:=<;000000<=:=0;0=0=0000000=0=45452527470=:=:=45000000690=<=:=050000008=0=<=:=27000000<?0?<=:=6;6=0=:?>=0?<=:=6;:=<=0?<?0?<=0=:;:=<=<=000000<=0;0=0=0=0000000=454525494;8;0;89050000008=:=0=89250000008?<?0?894;000000:?>?0?896;:=8=0?>?>?0?896;:=<=<?0?>?0?89:;:=<=<=<?0000000;0=0=0=0=0000004545254;6;6=<;0=45000000:=:=:=0=25000000:=<=<=0=4;000000<?<?<?0?6;:=:=<?0?>?>?0?6=:=<=<?>?0?>?0?<;:=<=<?>?>?00000=0=0=0?0?0?0000",
  "00000;0?0A0A0A0A00008=:A>A@A@A>A00000=<A@A@A@A>A0000:A0A>C@C@C>A0000<A@C0CBC@C>A8;:=<A>CBC0C@C>A8;:=<?:C>C@C0A>A8;:=8=:?8A@A@A0A0000000?0A0A0A0A000000:?>A@A@A>A00008?0?<C@C@C>A0000<?>A0CBC@C>C0000<?<A@C0CBC>C890=<=<A@A@C0C>C890=<=<A<A@A@A0A890=:=:=:A:A>A>A070000000?0A0A0A60000000:A>A@A>A00000?<?0A@C@C>C00000?>A>A0CBA>C00000?>A@A@C0C>C8;:90?>A<A@A@A0A8;8;0?>?>A>A>A>A89890?<?<?<?>?>?07070000000?0?0?6769000000>A>A>A00008=0A<A0A@A>A0000<=0A@A@A0A>A0000<=0A>A@A@A0A8;:=:=0?>A@A@A>A8;:;8;0?>A>A>A>A8;8;:;0?>?>?>?>?070;0;0000000A0A676;:=000000>A@?00000?<?0A@A0A>A0000:?>?0A@A@A0A0000<?>?0A@A@A>A8;:=<?<?0A@A@A>A8;8=:=:=0A@A@A>A898;8;:;0A@A>A>A070;0=0=0000000A676;:=<=000000@A0000:?0?<?0A@A0A00000?>A>A0A@A>A0000<?<A@?0A@A>A0;:=<=<A<A0A@A>A8;:=<=<=<=0A@A>A8;8=8=8=<=0A@A>A09090=0=0=000000698=8?<?<A0000000000<?>?0A@A0A<=0000>?0?>A@A0A<=00000?>?>A@A0A<=8;0=<?>?<A@A0A<=0;:=<?>?<A>A0A<=8;:=8?:?8?<?0?<=090;0;0?0?0?0000698;:?:?>?>A000000008A>A>A0A@A0A0000<A@A0A@A@A0A0000<A0A@A@A@A0A:;:=0=<A>A@A@A0A8;0=<=<?>A>A>A0A0;:=:=:?:?:?>?0?",
  "000069898;:=<=<=00000=0A0A0A0A0A0000:?<C@C@C@C>A00000?>CBCBC@C>A0000<?0C@CBC@C>A8;:?>?>A0C@C@C>A8;:?:?>?>A0A@A>A8;8;8?8?>A@A0A>A000000898;:=<=<=0000000A0A0A0A0A000000<A@A@A@A>A0000:A0A>C@C@C>A0000<A@C0CBC@C>A870=<A>CBC0C@C>A690=<?:C>C@C0A>A870=8=:?8A>A>A0?600000008;:=<=<=070000000A0A0A0A00000000<C@C@C>A00000?>A0CBC@C>C00000?<A@C0CBC>C8;:90=<A@A@C0C>C8;8;0=<A<A@A@A0A89890=:=:A:A>A>A4545000000:=<=<=05050000000A0A0A0000000000@A@A>A0000<=0A>A0A@A>A0000<=0A@A@A0A>A8;:=:=0A<A@A@A0A8;:;8;0?>A>A>A>A8;8;:;0?<?<?>?>?454545000000<=<=0509090000000A0A00008?000000@A@A00000?>=0A@A0A>A0000<?<?0A@A@A0A0;:=<=<=0A@A@A>A8;8=:=:=0A>A>A>A898;8;:;0A@?>A>?45476547000000>0050;0=0=0000000?0000:=<?000000>A0000<=0A>A0A@?0A00000=<A@?0A>A>A8;0=<=<A<A0A@?>A0;:=<=<=<=0A>A>A8;8=8=8=<=0?>?>?454767676700000005090?0?0?00000000008?>?<A0000000000<?>?0A@A0A<=0000<?0?>A@A0A<=8;:=0=<?<A@A0A<=8;0=<=<=<A>A0A<=0;:=8=:=8?<?0?<=4547698989890000050;0=0?0A0A00000000:?<A>A@A00000000:?>A@A0A@A0A0000<?>A0A@A@A0A8;:=<?0?<A@A@A0A8;8=0=:?>A>A>A0A890;:;:?:?:?>?0?",
  "098;0=:=:?<A>A>A090;:=<=<?>A@A@A00000?0A0A0C0C0C0000<?>A@A@CBA@C00000?>A@A@C@C>C8;:?>?0A@A@A@A>A8;8?<?>A0A@A@A>A898=8?<?>A0A>A>A80098=0=:?<A>A>A09090=<=<?>A@?>A00000?0A0A0C0C0C00000?>A@A@CBA>C0000<?0A@A@C@C>C870?>?>A0A@A@A>A690?:?>?>A0A@A>A870;8?8?<?>A0A>A07670;:=0?<A>A>A67000000<?>A@?>A000000000A0A0A0A00000000>A@A@A>A00000?>A0A@A@A>A8;:90?>A@A0A@A>A8;8;0?:A>A@A0A>A89890;:?8A>A>A0?6707670;:?0A>A>A6767000000>A@?>A00000000000A0A0A0000000000@A@A>A0000<;0A@A0A@A>A0;:=:=0A@A@A0A>A8;:;8;0A<A@A@A0A8;8;:;0=:A:A>A>A474909890=<?0?>?676989000000>?>?00000;0000000A0A0000:=000000@A>A00000=<=0A@A0A>A890=<=<=0A@A@A0A098=:=:=0A>A>A>A898;8;:;0?<?>?>?496;6;0;890?>?0?698;:98;000000>?00000?0?0000000?0000<?>?000000>?0000<?0?>?0?>?0?8;:=0=<?<?0?>?>?8;0=<=<=<=0?>?>?098=8=8=<=0?>?>?494;6;8;0;:;0?>0698;:;:;:;00000000000?0?0?0000000000:?>?>?0000000000<?>?0A>A0A<=8;:=<?0?<A@?0A<=8;8=0=:=<A>A0A<=89098;:=8?<?0?<=496;8=8=8?0?<?0=698;:=<=<?>=000000000?0A0A0A00000000<?>A@A@A00000000<?<A>A0A@A0A8;:=<=<?0A@A@A0A8;:=:=0=<A>A>A0A8;8;0;:=:?:?>?0?",
  "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000004709898;0?<?>?>?65098=0=:?>A>A>A00000=<=<?>A@?>A00000?0?0A0A0A0A00000?>?>A@A@A@A870=<?0?<A@A@A>A690=<=<=0A>A@A>A870=8=:=<?0A>A>A47470;8=<?0?>?>?07650;:=0?>?>?>?00000000<?>?>?>?000000000A0A0A0A00000000>A@A@A>A0;:90=<?0A@A@A>A8;8;0=<?>A0A@A>A89890=8?<?>A0A>A0767470=<=<?0?>?6707670=:?0?>?>?0000000000>?>?>?00000000000A0A0A0000000000@A@A>A8;0;:;0?<A0A@A>A0;:;8;0?>?>A0A>A8;8;8;0?8?>?>?0?670769870?<?>?0?676909690?>?0?>?000087000000>?>?00000;0000000?0?0000:;000000>A>?8;:;0;:;0A@A0A>A6;0;:;:;0A>A@A0A098;8;:;0?:A>A>A4749098;8;0?>?>?6769890;:90?>?0?0000898;000000>?00000=0=0000000?0000<=:=000000>?8;:=<=0=<;0?>?0?8;8=0=:=:=0?>?>?89098;8=<;0?>?>?47696;0;8=<;0=<=67698;:=0=:=0=<=00008;:=<;00000000000=0?0?0000000000<=<?>=0000008;:=<=<?0?<?0?<=8;:=:=0=<?>=0?<=8;8;0;:=8?<?0?<=47496;8;0;:?<?0?67698=:=:=0?>=0?00008=<=<=<?000000000?0?0?0?00000000<?>?>?>A00008;:=<?<?<?0A@?0A8;8=<=<=0?>A>A0A898=8=0=:?:?>?0?",
  "474;:=<?0?>A>A>A676;:=0?>A>A@A>A00000?<?<A@A@A>A0000:?>?>A@A@A@A00000?0?0A0A0A0A090=<=<=<A@A@A@A098=0=:=<A>A>A>A098;:;0=<?<?>?>?470;6;:=<?0A>A>A650;:;:=0A>A@A>A0000:?0?<A@A@A>A00000?>?>A@A@A@A00000?0?0A0A0A0A070=0=<=<A@A@A@A690=<=0=<A>A>A>A870=:=:=0?<?>?>?47470;8?<?>A0A>A67670=:?>A0A@A>A00000=<?0A@A@A>A00000000>A@A@A>A000000000A0A0A0A87000000<?>?>?>?09690;:=0?>?>?>?89890;:=<?0?>?>?4769490?8?>?>?0?0769890?>?>A0A>A0000890?<A0A@A>A0000000000@A@A>A00000000000A0A0A8;:9000000>?>?>?8;0;8;0=<?0?>?>?0989890=<=<?0?>?07496;8;0?:A>A>A65098;:90A>A@A0A00000;8;0A@A0A>A0000:9000000>A>?00000;0000000?0?8;:98;000000>?>?8;8;0;890?>?0?>?890989890?<?>?0?69096;8;:;0?>?>?69890;:=:=0?>?>?00008;0=<;0?>?0?0000:;:=000000>?00000;0;0000000?8;:;:;:;000000>?8;:;:;0;:;0?>?0?8;8;0;8;8;0?>?>?474;0;8;8?<?0?<=676;:=0=:?>=0?<=0000:=<?0?<?0?<=0000:=<?>=00000000000=0?0?0000008;:=<=:=<;0000008;8=<=:=0=:=0=<=898=8=0=8=<;0=<=496;6;0;:?:?>?0?698;:=:=0?>A>A0A0000:?<?<?0A@?0A0000:?>?>?>A000000000?0?0?0?00008;:=<=<=<=<?00008;:=<=:=<=0?>=0?8;8=8=8=0=:?<?0?",
  "476;6?<?<A0A>A>A676=:?>A0A@A@A>A0000<?0A@A@A@A>A00000A>A>A@C@C>C0000<A@A@A@CBA@C00000A0A0A0C0C0C0000:=<=<?>A@A@A0;:;0=:=<?>A>A>A47096?8?<?>A0A>A650=8?>?>A0A@A>A0000<?<?0A@A@A>A0000<?0A>A@C@C>C000000>A@A@CBA>C0000000A0A0C0C0C000000<=<?>A@?>A800;:=0=<?>A>A>A47470;8?8A>A>A0?67670=:A>A@A0A>A00000?<A@A0A@A>A00000?>A0A@A@A>A00000000@A@A@A>A090000000A0A0A0A89000000<?>A@?>A09890;:=0?>A>A>A4769490;:A:A>A>A676;8;0A:A@A@A0A0000:;0A@A@A0A>A0000:;0A>A0A@A>A0000000000@A@A>A09090000000A0A0A8989000000>A@?>A8909890=<?0A>A>A474;6;8;0?<?>?>?076;:=:=0A>A>A>A00008=<;0A@A@A0A00000=:=0A@A0A>A0000<;000000@A>A090=0=0000000A0A898989000000>?>?898909890?>?0?>?07696;8;:;0?>?>?67098=:=:=0?>?>?00000=<?<?0?>?>?0000:=0?>=0?>?0?0000<=<?000000>?090=0=0=0000000?898;:;:;000000>?898;8;0;8;0?>?0?69098;8=8?<?0?<=69890;:=<A>A0A<=00008?0?<A@?0A<=0000<?>?0A>A0A<=0000<?<?>?0000000;0=0=0?0?0000008;:;:;:=<;0000008;8;8;8=0=:=0?>0474;0;:;:?:?>?0?676;:=0=:A>A>A0A0000:?<?0A@A@A0A0000<?>A>A0A@A0A0000<?>A@A@A00000;0=0?0A0A0A00008;:;:=<=<?>=00008;:;8=:=8?0?<?0=",
  "49696?8?>A@A0A>A698=8?>?>A0A@A>A0000<?>C0C@C@C>A0000<?0CBCBC@C>A00000?>C@CBC@C>A0000<?>A@C@C@C>A00000?0A0A0A0A0A000089898;:=<=<=470;8;8?8A>A>A0?650;:?:A>A@A0A>A00008?>A@C0C@C>A0000<?>A0CBA@C>A0000<?0A@C@C@C>A000000<A@A@A@A>A0000000A0A0A0A0A000000898;:=<=<=67470;:;:A:A>A>A67670=:A:A@A@A0A00000?<A@A@C0C>C00000?>A@C0CBC>C00000?>A0CBC@C>C80000000<C@C@C>A090000000A0A0A0A800000008;:=<=<=4769490?<?<?>?>?676;8;0?>A>A>A>A0000:;0A<A@A@A0A0000:;0A@A@A0A>A00008;0A>A0A@A>A8769000000@A@A>A09090000000A0A0A6767000000:=<=<=494;6;8;0A@?>A>?698;:=:=0A>A>A>A00008=<=0A@A@A>A0000:=<=0A@A@A0A00000=<=0A@A0A>A8;:=<=000000@A@A0;0=0=0000000A0A676767000000<=<=476;6=8=:=0?>?>?076;:=<=:=0A>A>A0000:?<?<?0A@?>A00000?>A>A0A>A>A0000<?0A@?0A@?0A8;:=<=<A000000>A0;0=0=0=0000000?67676767000000>007698;8=8?<?0?<=67098=:=<A>A0A<=00000=<?<A@A0A<=0000:?0?>A@A0A<=0000<?>?0A@A0A<=8;:=<?>?<A0000000;0=0?0?0?000000676987698700000069098;8?:?:?>?0?69890;:?>A>A>A0A00008?0?<A@A@A0A0000<?>A0A@A@A0A0000<?<A@A0A@A0A8;:=<=<A>A@A00000;0=0=0?0A0A00006769898989890000",
  "496;8;8?8A@A@A0A698;:A:A>A@A0A>A00008A@A@C0C@C>A0000<A>A0CBA@C>A0000<?0A@C@C@C>A0;:=0=<A@A@A@A>A0000<=<A>A@A@A>A00000=0?0A0A0A0A670;:;:;:A:A>A>A670;:=:A:A@A@A0A0000:?<A@A@C0C>C0000:?>A@C0CBC>C0000<?>A0CBC@C>C800=<?0?<C@C@C>A000000:?>A@A@A>A0000000?0A0A0A0A67470?<?<?<?>?>?67670?>?>A>A>A>A00000?<A<A@A@A0A00000?>A@A@C0C>C00000?<A>A0CBA>C0;:90=<?0A@C@C>C8;000000<A>A@A>A090000000?0A0A0A4769490?<?>?>?>?676;8;0?>A>A>A>A0000:=0?>A@A@A>A0000<;0A>A@A@A0A0000:=0A@A@A0A>A890;8;0A<A0A@A>A8969000000>A>A>A09090000000?0?0?494;6;8;0A@A>A>A698;:=:=0A@A@A>A00008?<?0A@A@A>A0000:?>=0A@A@A>A0000<?<?0A@A@A0A8;:=0=<=0A@A0A>A8;8;:=000000>A@?090;0;0000000A0A496;6=8=:=0A@A>A698;:=<=:=0A@A>A0000:?<?<?0A@A>A0000<?>A>A0A@A>A00000?<A@?0A@A>A8;:=<=0A<A0A@A0A8;8=<=<=000000@A090=0=0=0000000A476;8=8=8?<?0?<=076;:=<=<A>A0A<=0000:?<?<A@A0A<=00000?>?>A@A0A<=0000<?0?>A@A0A<=8;:=<?>?0A@A0A<=8;:=:?>?<A0000000;0;0?0?0?00000007698;:?:?:?>?0?67098=:?>A>A>A0A00000=<?>A@A@A0A0000:A0A>A@A@A0A0000<A@?0A@A@A0A8;:=<A>A>A0A@A0A8;:=<?:?>?>A00000;0=0=0?0?0?0000",
  "00000;0?0?0?0?0?00008;:?>?>?>?<?000000:?>?>?>?<?0000000?>A>A>A<A000000>A0A@A@A<A0;:;:?>A@A0A>A<A0;8;:?:A>A>A0?<?098;8;8?8?<?<?0=0000000;0?0?0?0?0000008=:?>?>?<?0000000=<?>A>A<A000000:?0?>A@?<A000000<?>A0A>A<A6;:;:=<?>A@?0A<?6;8;:=<?<A>A>A0?698;:=8=:?8?>?<?070000000?0?0?0?60000000:?>?>?<?000000:?0?<?>?<?000000<?>A0A>A<?000000<?<A@?0A<?8;:90=<=<A>A>A0?8;8;0=<=<?<?<?<?89890=<=:=<=<=<=07070000000=0=0=4765000000:?<?<?0000000?<?0?>?<?0000000?>?>?0?<?0000000?>?>?>?0?8969890?>?>?>?<?898;8;0?>?>?>?<?898;:90?>?<?<?<?0707070000000?0?47676;000000>=<?000000:=0?<?0?<?000000<?0?>?>?0?000000>=0?>?>?<?8;:;:?<?0?>?>?<?8;8;:=8=0?>?>?<?898;8;:;0?>?<?<?07070;0;0000000?47676;:=000000>?0000000?<?0?>?0?000000:?>?0?>?<?000000<?>?0?>?<?0;:;:=<?<?0?>?<?8;8;8=:=<=0?>?<?89898;8=:=0?>?<?07090;0=0=00000047698;:=<=000000000000:?0?<?0?:;0000000?>A>A0A:;000000<?<A@?0A:;890;:=<=<A>A0A:;098;:=<=<?<?0?:;898;8=8=8=<=0=:;0709090=0?0?000047698=8?<?>?0000000000<?>?0?>?0?000000>?0?>?>?0?0000000?>?>?>?0?8;:;0=<?>?>?>?0?8;0;:=<?>?>?>?0?098;:=8?:?8?<?0?",
  "00004769898;:;:;00000=0?0?0?0?0?000000<A>A>A>A<?000000<A@A@A>A<?0000000A@A@A>A<?0;:;:?>A0A>A>A<?0;8;8?>?>?0?>?<?09898?8?:?<?0?<?00000069898;:;:;0000000?0?0?0?0?000000:?>?>?>?<?0000000?>A>A>A<?000000>A0A@A>A<?6;:;:?>A@A0A>A<?6;8;:?:A>A>A0?<?698;8;8?8?>?>?0?60000000898;:;:;070000000?0?0?0?00000000<?>A>A<A000000:?0?>A@?<A000000<?>A0A>A<A8;:90=<?>A@?0A<?8;8;0=<?<A>A>A0?89890=8=:?8?<?<?45450000008;:;:;05050000000?0?0?0000000000<?>?<?0000000?>?0?>?<?0000000?<?>?0?<?8969890=<?>?>?0?898;8;0=<?<?<?<?898;:90=<=<=<=<=454545000000:;:;0505050000000?0?000000000000>?>?000000<=0?>?0?<?000000<=0?>?>?0?0;:;:=<=0?>?>?<?8;8;:=8=0?>?>?<?898;8;:;0?<?<?<?45454545000000<005050;0;0000000=000000:?000000<=0000000?>?0?<?0?000000<?>?0?>=<?890;:=<?<?0?<?<?098;8=:=<=0?>=<?89898;8=:=0?<?<?454547654700000005050;0=0=000000000000:=<?000000000000<=0?>?0?:;0000000=<?>?0?:;8;:;0=<=<?>?0?:;8;0;:=<=<?<?0?:;098;8=8=8=<=0=:;454547676767000005050;0?0?0?0000000000:?>?<?0000000000<?>?0?>?0?000000<?0?>?>?0?8;:;:=0=<?>?>?0?8;8;0;:=<?>?>?0?890;:;8=:?8?<?0?",
  "09890;8=:?:?<?<?09098;:=<?>?>?>?0000000?0A0A0A0?000000>?>A@?>A>?000000>?>A>A>A<?0;:;:?>?>?>?>?<?0;8;:?>?>?>?>?<?098;:?:?:?<?<?<?80098;0=:?:?<?<=09090;:=<?>=<?<=0000000?0A0A0A0?000000<?>A@?>A<?0000000?>A>A>A<?6;:;:?>?0?>?>?<?6;8;8?>?>?0?>?<?69898?8?>?>?0?<?0767098=0?:?<?<=6707090=<?>=<?<=0000000?0?0?0?0?0000000?>?>?>?<?000000>?0?>?>?<?8;:90?>?>?0?>?<?8;8;0?:?>?>?0?<?89890;8?8?<?<?0=6707670;:?0?<?<=6767000000>=<?<=00000000000?0?0?0000000000>?>?<?0000000?>?0?>?<?0969890?>?>?0?<?8989890?<?>?>?0?8989890=:?8?<?<?474707670;:=0=<=676767000000<=<=0000000000000?0?000000000000>?<?000000<=0?>?0?<?890;:=<=0?>?>?0?098;:=8=0?<?<?<?898;8;:;0=<=<=<=47676909890=<=0=67676989000000<=0000000;0000000=000000:=000000<=0000000=<=0=<=0=8;:90=<=<=0=<=<=8;0;8=:=<=0=<=<=09898;8=:=0=<=<=47496;6;0;890=<067698;:98;0000000000000?0?000000000000<?>?000000000000<?0?>?0?:;8;:;:=0=<?>?0?:;8;8;0;:=<?<?0?:;89098;8=8=<=0=:;47696;6;8;0=<;0=67698;:;:;:=00000000000?0?0?0000000000:?>?>?0000000000<?>?0?>?0?896;:=<?0?>?>?0?898;8=0=<?>?>?0?8989098=:?8?<?0?",
  "07476=0=:?<?<?<?07670?<?<?>?>?>?000000>?<?>?<?>?000000>?>?>?>?>?000000>?>?>?>?>?09690?>?>?>?>?>?09898?0?>?>?>?>?09898;:?0?<?<?<?00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000474709898;0=<=<=0765098=0=:=<=<=0000000=<=<=<=<=0000000?0?0?0?0?0000000?>?>?>?<?0;:90=<?0?>?>?<?8;8;0=<=<?0?>?<?89890=8=:=<?0?<?0767470;8=<=0=<=6707670;:=0=<=<=0000000000<=<=<=00000000000?0?0?0000000000>?>?<?8909890=<?0?>?<?0989890=<?>?0?<?8989890=8?<?<?0=670767470=<=<=0=676707670=:=0=<=000000000000<=<=0000000000000?0?000000000000>?<?8;:;0;:;0?>?0?<?6;0;:;8;0?>?>?0?098;8;8;0?8?<?<?47490969870=<=<=67698909690=<=0=00000089000000<=0000000;0000000=000000:;000000<=8;:;:;0;:;0=<=0=8;8;0;:;:;0=<=<=89098;8;:;0=<=<=476769098;8;0;:;67676;8;0;:90;:;000000:98;0000000000000=0=000000000000<=:=000000896;:=<=0=<=0=:;898;8=0=<=:=0=:;8989098=8=<=0=:;4749696;0;8=<;0=67698;8;:=0=:=0=000000:;:=<;00000000000=0?0?0000000000<=<?>=00008;:;8=<=<?0?<?0=8;8;:=:=0=<=<=0=898;8;0;:=8=<=0=",
  "09496;:;:?<?<?<?09898;:=:?>?>?<?000000:?<?<?>?<?000000:?>?>?>?>?0000000?0?0?0?0?09098=<=<?>?>?>?098;0=:=<?<?<?<?098;:;0=:=<=<=<=47474;:=<?0?<?<?47676;:=0?>?>?<?0000000?<?<?>?<?000000:?>?>?>?>?0000000?0?0?0?0?07090=<=<?>?>?>?670;8=0=<?<?<?<?670;:;:=0=<=<=<=47470;6;:=<?0?<?67670;:;:=0?>?<?000000:?0?<?>?<?0000000?>?>?>?<?0000000?0?0?0?0?87090;0=<?>?>?<?09690;:=0?<?<?<?89890;:;:=0=<=<=4769490;8?<?<?0=0769870=:?>?0?<?0000000=<?0?>?<?0000000000>?>?<?00000000000?0?0?8969000000<=<=<=8909890=<=0=<=<=0989890=:=<=0=<=074769490?8?<?<?650769890?>?>?0?000000890?<?0?<?000000000000>=<?0000000000000?0?8;:98;000000<=<=8;8;0;890=<=0=<=890989890=<=<=0=6707496;8;0=<=<=6767098;:90=<=<=0000000;8;0=<=0=000000:9000000<=0000000;0000000=896;:;:;000000<=898;8;0;8;0=<=0=89890989890=<=<=4749096;8;:;0;:;67698;0;:=:=0=:;000000:;0=<;0=:;000000:;:=0000000000000;0;0000008;:;8;:;:;0000008;8;:;:;0;:;0;:;898;8;0;8;8;0;:;47676;0;8;8=<=0=67676;:=0=:=<=0=000000:=<?0?<?0=000000:=<?>=00000000000=0?0?00008;:;:=<=:=<=00008;8;8=:=<=0=:=0=89898;8=0=8=<;0=",
  "07476=:=:?0?<?<?07676=<?0?>?>?<?0000000?>?>?>?<?000000<?>A>A>A<?000000>?>A@?>A>?00000?0?0A0A0A0?0000:;:=<?>?>?>?098;0;:=:?<?<?<?47496=6?<?<?0?<?47698=<?>?0?>?<?000000<?0?>?>?<?0000000?>A>A>A<?000000>?>A@?>A<?0000000?0A0A0A0?000000:=<?>=<?<=800;:;0=:?<?<?<=4747096?8?<?<?0=67670=8?>?>?0?<?000000<?>?0?>?<?000000<?0?>?>?<?00000000>?>?>?<?090000000?0?0?0?89000000<?>=<?<=09890;:=0?<?<?<=4769490;8?8?<?<?6769870?:?>?>?0?0000000?>?>?0?<?0000000?>?0?>?<?0000000000>?>?<?09090000000?0?0?8989000000>=<?<=8909890;:?0?<?<=474769490=<=<=<=07676;8;0?:?<?<?000000:;0?>?>?0?000000:;0?>?0?<?000000000000>?<?0909090000000?0?898989000000<=<=898909890=<=0=<=07696;6;8;0=<=<=67098;:=:=0=<=<=000000:=<=0=<=<=0000000=<=0=<=0=000000<=000000<=09090=0=0000000=89898989000000<=89898909890=<=0=6707696;8;:;0;:;6767098=:=:=0=:;0000000=<?<?0?:;000000:=0?>=0?:;000000<=<?00000009090=0=0=00000089898;:;:;00000089898;8;0;8;0=<04749098;8?8?<?0?67698;0;:?>?>?0?000000:?0?<?>?0?000000<?>?0?>?0?000000<?<?>?0000090;0=0=0?0?0000898;:;:=<=<=0000898;8;8=8=0=<=0=",
  "07496=6?:?<?0?<?07698?<?>?0?>?<?000000>A0A>A>A<?0000000A@A@A>A<?000000>A@A@A>A<A0000:?>A@A@A@A<A00000?0A0A0A0A0A00006989898;:;:;4749696?8?>?<?0=47698=8A>A>A0?<?000000<A@A0A>A<?000000<A0A@A>A<?0000000?>A>A>A<?000000<?>?>?>?<?0000000?0?0?0?0?00000089898;:;:;67470;8;8?8?<?<?67670;:?:?>?>?0?000000:?>?>?0?<?000000<?>A0A>A<A000000<?0A@A@A<A80000000<A>A>A<A090000000?0?0?0?80000000898;:;:;4769490=<=<=<=<=6769870=:?:?<?<?0000000?<?>?>?0?0000000?>?>?0?<?0000000?>?0?>?<?4765000000>?>?<?07070000000?0?0?67670000008;:;:;474769490?<?<?<?67676;8;0?>?>?<?000000:=0?<?>?<?000000<;0?>?>?0?000000:=0?>?0?<?47698;000000>?>?0709090000000?0?676767000000:;:;47696;6;8;0?<?<?07698;:=:=0?>=<?000000:?<?0?<?<?000000:?>?0?>=<?0000000?>?0?<?0?476;:=<?000000<=070;0=0=0000000=67676767000000<007696;6=8=:=0;:;67098;:=<=:=0=:;000000:?<?<?0?:;0000000?>?>?0?:;000000<?0?>?0?:;476;:=<=<?000000070;0=0=0=00000067676767670000006707698;8?8?<?0?6767098=:?>?>?0?0000000=<?<?>?0?000000:?0?>?>?0?000000<?>?0?>?0?476;:=<?>?>?0000070;0=0?0?0?00006767698769870000",
  "0749696?8?<?<?0=07698=8A>A>A0?<?000000<A@A0A>A<A000000>A0A@A@A<A0000000?>A>A>A<A0;:;0=<?>?>?>?<?0000:=<?>?>?>?<?00000=0?0?0?0?0?47696;8;8?8?<?<?47698;:A:A>A>A0?000000:A@A@A0A<?000000<A>A0A>A<A000000<?0A@A@A<A40098=0=<A>A>A<A000000:=<?>?>?<?0000000=0?0?0?0?67470=:=:=<=<=<=67670=<=:?:?<?<?000000:?<A>A>A0?000000:?>A@?0A<?000000<?>A0A>A<?09690=<?0?>?>?<?87000000<?>?>?<?090000000?0?0?0?4769490?<?<?<?<?6769870?>?>?>?<?0000000?>?<?>?<?0000000?>?>?>?0?0000000?<?>?0?<?8909870=<?0?>?<?8969000000<?<?<?09090000000=0=0=474769490?<?<?<?67676;8;0?>?>?<?000000:=0?>?>?<?000000<=0?>?>?<?000000<=0?>?>?0?89690=:=0?>?0?<?89898;000000>?<?0909090000000?0?47696;6;8;0?<?<?67698;:=:=0?>?<?000000:?<?0?>?<?000000:?>?0?>?<?000000<?>?0?>?<?8;:98=0?<?0?>?0?8;8;8;:=000000>?09090;0;0000000?47696;6=8=:=0;:;07698;:=<=:=0=:;000000:?<?<?0?:;000000<?>A>A0A:;0000000?<A@?0A:;8;:98=<=0A>A0A:;8;8;8=<=<?00000009090=0=0=00000007696;8=8?8?<?0?67098;:?<?>?>?0?000000:?>?<?>?0?0000000?>?>?>?0?000000>?0?>?>?0?8;:;8?>?>?0?>?0?8;8;:?:?<?>?0000090;0;0=0?0?0000",
  "0000090=0=0=0=0=0000698=<=<=<=:=01000000<=<=<=:=01000000<?<?<?:=0;0000000?>?<?:=0;:;:;:?>?0?<?:=0;8;:;8?<?<?0=:=098;8;8=8=:=:=0;0000000;0=0=0=0=0000008;:=<=<=:=23000000:=<=<=:=230000000?<?<?:?25000000>?0?>=:?470;:=<?>?<?0?:?670;8=:?<?<?<=0=67098;8=8=8=:=:=070000000;0=0=0=600000008=:=<=:=070000000=<?<?:?25000000:=0?>=:?4;000000<=<?0?:?8;:;:=<=<=<=<=0=8;8;:=:=<=<=:=:=898;:;:=:=:=:=:;07070000000;0;0;4765000000:=:=:=27000000:=0=<=:=05000000<=<=0=:=49000000<=<=<=0=8969890=<=<=<=:=898;8;0=<=<=<=:=898;:90=<=:=:=:=0707070000000;0;476767000000:=:;270000000=<=0=:=230000000=<=<=0=0;0000000=<=<=:=8;:;8;:;0=<=<=:=8;8;:;8;0=<=<=:=898;8;:;0=<=:=:=070707070000000=4767676;000000<=27000000:=0=<=0=25000000<?0?<=:=4;000000>=0?<=:=8;:;:;:?<?0?<=:=8;8;8;:=8=0=<=:=89898;8;:;0=:=:=0707070;0;0000004767676;:=000000270000000?<?0?8923000000:?>?0?8929000000<?>?0?89890;:=<=<?<?0?89098;:=8=<=<=0=89898;8;8=8=:=0=890707090;0;0;00004767698;:;:=000027000000:?0?<?0?250000000?>?>?0?4;000000<?<?<?0?8;:;0=<=<=<=<=0=8;0;:=:=<=<=<=0=098;8;8=8=8=:=0=",
  "00004547698989890000050?0?0?0?0?00000000>?>?>?<?01000000>?>?<?:?0;000000>?>?>?:?0;:;:=<?>?>?<?:?0;8;8=:?>?>?>?:?09898;:?:?:?:?:?00000047698989890000000=0=0=0=0=00000000<=<=<=:=23000000<?<?<?:=250000000?>?<?:=470;:;:?>?0?<?:=670;8;:?<?<?0=:=67098;8=8=:=:=0;6000000069898989070000000=0=0=0=20000000:=<=<=:=050000000?<?<?:?4;000000>?0?>=:?8;:;:=<?>?<?0?:?8;8;:=:?<?<?<=0=898;8;8=8=8=<=:=454500000089898905050000000=0=0=4300000000<=<=:=25000000:=0=<=:=09000000<=<=0=:=8969890=<=<=<=0=898;8;0=<=<=:=:=898;:90=:=:=:=:;45454500000089890505050000000=0=430000000000<=:=250000000=<=0=:=4;0000000=<=<=0=8;:;8;:;0=<=<=:=8;8;:;8;0=<=<=:=898;8;:;0=<=:=:=45454545000000:0050505050000000;43000000000000:=25000000<?0?<;0=29000000>=0?:=:=890;:;:?<?0?<;:=098;8;:=8=0=:=:=89898;8;:;0;:;:;45454545450000000505050;0;00000043000000:?000000250000000?>?0?894;000000<?>?0?898;:;0=<=<?<?0?898;0;:=:=<=<=0=89098;8;8=8=:=0=8945454547654700000505050;0=0=000043000000:=<=000025000000<=0=<=0=4;0000000=<=<=0=4;:;:;0=<=<=<=0=8;8;0;:=<=<=<=0=89098;8=8=8=:=0=",
  "0987096;8=:=:=:=0000698;:=<=<=<=000000000?0?0?0?00000000>?<?>?<?0;000000>?>?<?:?0;:;8;0?>?<?<?:=0;8;:;8?0?<?<=:=098;8;8;:=0=:=:=6007690;8;:=:=:=0707098;:;:=<;:=010000000?0?0?0?03000000>?<?>?<?25000000>?>?<?:?470;:=<?>?<?<?:=670;8=:?<?<?<=:=67098;:=:=:=:=:=0767098;0;:=:=:=6707090;:;:=<;:=070000000=0=0=0=20000000<?<?<?:=0;0000000?>?<?:=8;:;:;:?>?0?<?:=8;8;:;8?<?:?0=:=898;8;8=8=<=<=0=670767098;0=:=:=676707090;:=<;:=070000000=0=0=0=450000000?<?<=:=49000000>?0?<=:=8969890?>?<?0=:=8989890?<?<?<=0=8989890=8=8=:=:=47470767098;0;:;676767000000:;:;0700000000000=0=230000000000<=:=290000000=<=0=:=890;8;:;0=<=<=0=098;:;8;0=<=:=:=898;8;8;0=:=:=:;47676707670;:;0;67676767000000:;070000000000000;25000000000000:;4;000000<=0=:;0;8;:90;:=<=0=:;:;8;0;8;:=8=0=:;:;09898;8;:;0;:;:;4747676909890;:06767676989000000070000000;00000045000000:=0000004;0000000=<=0=894;:;:;0=<=<=0=898;8;0;8=<=<=0=898909898=8=:=0=894767696;6;0;8;096767698;:;:;0000070000000=0=000045000000<=<=000049000000<=0=<=0=896;:=<=0=<=<=0=898;8=0=<=<=<=0=8989098=8=8=:=0=",
  "0747690=:=:=:=:=0767098=<=:=<=<=00000000<?:?<?:?00000000>?>?>?<?00000000>?<?<?<?09690;:?>?<?<=<=09898;0?<?<?<=<=09898;:=0=:=:=:=4509496=0=:=:=:=4509870=<=:=<=<=05000000<?:?<?:?01000000>?>?>?<?05000000>?<?<?<?47098;0?>?<?<=<=67098;:?0?<?<=<=67098;:;:=0=:=:=0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000007674709898;0;:;670767098;0;:;:;270000000;:;:;:;230000000=0=0=0=290000000=<=<=:=8909890=<=0=<=:=0989890=<=<=0=:=8989890=8=:=:=0;670767470;8;:;0;676707670;:;0;:;470000000000:;:;2500000000000=0=4;0000000000<=:=8;:;0;:;0=<=0=:=6;0;:;8;0=<=<=0=098;8;8;0=8=:=:=47470767470;:;:;67676707670;:;0;47000000000000:;450000000000000;4;000000000000:;4;:;:;0;:;0;:;0;8;8;0;:;8;0;:;:;89098;8;:;0;:;:;476769096987098967676989096909894700000089000000450000000;00000049000000:=000000896;:=<;0=:;0;89898;8=0=:=:;0;898989098;8;:;0;8947476769098;8;0;6767676;8;0;:90;47000000:98;0000450000000=0=00004;000000<=:=00008;:;8;:=<=0=<;0=8;8;:;:=0=:=:=0=898;8;0;8;8;:;0;",
  "0747674;0;:=:=:=0767670;:=:=<=:=07000000:=<=<=:=00000000:=<=<=<=000000000=0=0=0=00008=<=<=<=<=<=09890=:=<=<=:=:=09898;0=:=:=:=:;4509496;:;:=:=:=4509898;:=:=<=:=25000000:=<=<=:=03000000:=<=<=<=010000000=0=0=0=07090;:=<=<=<=<=67098;0=<=<=:=:=67098;:=0=:=:=:;4747674;:;:=0=:=6767676;:=0=<=:=070000000=<=<=:=20000000:=<=<=:=090000000=0=0=0=8709090=<=<=<=:=0969098=0=<=:=:=8989098;:=0=:=:;4767470;6;:;:;0;6767670;:;:=0=:=47000000:=0=<=:=250000000=<=<=:=090000000=0=0=0=8969090=0=<=<=:=8909890=<=0=:=:=0989890=:=:=0;:;074769490;8=:=:=650769870=:=<=0=270000000=<=0=:=230000000000:=:;0;00000000000;0;4;:98;000000:;:;8;8;0;890;:;0;:;890989890;:;:;0;67074769490;:;:;67670769890;:;:;47000000890;:;0;45000000000000:;090000000000000;896;:;:;000000:;898;8;0;8;0;:;0;89890989890;:;:;474707496;8;0;89676767098;:90;89470000000;8;0;8945000000:90000000;0000000;0000008;:;8;:;:;0000008;8;:;:;0;8;0989898;8;0;8;890989476769096;8;:;0;6767698;0;:=:=0=47000000:;0=<;0=45000000:;:=00000;0000000;0;00008;:;:;:;:;:;00008;8;8;:;:;0;:;0;89898;8;0;8;8;0;",
  "0949696=:=:=:=:=0987698=<=<=<=:=09000000<=<=<=:=01000000<?<?<?:?00000000>=<?>=<?00000;0?0?0?0?0?0000:;:=<=<=<=<=098;0;:=:=:=:=:=4507476=:=:=0=:=4507676=<=0=<=:=250000000=<=<=:=23000000<?<?<?:?00000000>=<?>=:?0000000?0?0?0?0?000000:=<;:=<;:=80098;0=:=:=:=:=4747696=6=<=<=0=6767698=<=:=0=:=47000000<=0=<=:=050000000?<?<=:=20000000>=<?<=:=090000000?0?0=0=89000000<;:=<;:=09890;:=0=:=:=:=476747096=8=:=:=6767670=8=<=<=0=07000000<=<=0=:=25000000<=0=<=:=4300000000<=<=:=09090000000=0=0=8989000000:=<;:=8909890;:;0=:=:=474769490;8;:;:;676769870=:=:=:=470000000=<=<=0=250000000=<=0=:=430000000000<=:=0909090000000=0=898989000000:;:;898909890;:;0;:;07676769490;:;:;6707676;8;0;:;:;27000000:;0;:;:;25000000:;0;:;0;43000000000000:;090909090000000;89898989000000:;89898909890;:;0;6707696;6;8;0;896767098;:=:=0=8947000000:=<=0=89250000000=<=0=8943000000<=00000009090;0=0=00000089898;:98;00000089898;8;0;890;:0474707696;8;:;0;676767098=:=:=0=470000000=<=<=0=25000000:=0=<=0=43000000<=<=0000090;0;0=0=0=0000898;:;:;:;:;0000898;8;8;8;0;:;0;",
  "0747674=:=:=0=:=0767676=<=0=<=:=070000000?<?<?:=01000000>?>?<?:=01000000>?>?<?:=00008=<?>?>?<?:=00000=0?0?0?0?0=00006769898989894507496=6=:=:=0;4507698?<?<?0=:=25000000>?0?<?:?230000000?>?>?:?23000000>?>?<?:?000000<?>?>?<?:=0000000?0?0?0?0=0000006989898989674769696=8=<=:=6767698=8=<=<=0=47000000<?<?0?:?25000000>=0?>=:?050000000?<?<?:?40000000<=<=<=:=090000000=0=0=0=80000000898989894769490;:;8;:;:;6769870;:=:=:=:=47000000:=<=<=0=05000000<?<?0=:=27000000>=0?<=:=4765000000<?<=:=07070000000=0=0=6767000000898989474769490=<;:=:;676769870=:=:=:=070000000=<=<=:=230000000=<=<=0=270000000=<=0=:=476987000000<=:=0709090000000=0=676767000000898947676769490;:;:;6767676;8;0=:=:=47000000:=0=<;:=25000000<=0=:=:=27000000<=0=<;0=47698;:=000000:=07090;0;0000000;67676767000000:00767694;6;8;0;896707698;:=:=0=8927000000:=<=0=8923000000:?<?0?89270000000?>=0?8947698;:=<?00000007090;0=0=00000067676767670000006707696;6;8;:;0;6767098;:=:=:=0=47000000:=<=<=0=250000000=<=<=0=27000000<=0=<=0=47698=<=<=<=000007090=0=0=0=00006767676767670000",
  "0747696=6=:=:=0;0767698?<?<?0=:=07000000>?0?<?:?010000000?>?>?:?09000000>?>?<?:?09890=:?>?>?<?:=00008=<?<?>?<?:=00000=0=0?0?0?0=450749696=8=:=:=4507698=8=<=<=0=25000000<?<?0?:?23000000>=0?>=:?250000000?<?<?:?43098;0=<=<=<=:=000000:=<=<=<=:=0000000=0=0=0=0=6949696;:;8;:;:;6989898;:=:=:=:=69000000:=<=<=0=27000000<?<?0?:?47000000>=0?>=:?09690;:?0?<?<?:?87000000<=<=<=:=090000000=0=0=0=4769490=:=:=:;:;6769870=<=:=:=:=47000000:=<=<=:=25000000:=<=<=0=05000000<=<=0=:=4909870=<=0=<=:=8769000000:=:=:=09090000000;0;0;474769490=<=:=:=676769870=<=<=:=470000000=<=<=:=050000000=<=<=:=270000000=<=<=0=49690;:90=<=0=:=89898;000000<=:=0909090000000=0=47676769490=:=:=6767676;8;0=<=:=07000000:=0=<=:=25000000<?0?<=:=4;000000>=0?<=:=4;:98;0?<?0?<=0=8;8;8;:=000000<=09090;0;0000000=4767696;6;8;0;896767698;:=:=0=8947000000:?<?0?8925000000:?>?0?894;000000<?>?0?894;:98;:=0?<?0?898;8;8;:=<=00000009090;0=0=0000000767696=6=8=:=0;6707698=<=<=:=0=27000000:=<=<=0=25000000<=<=<=0=4;0000000=<=<=0=4;:;8;:=<=0=<=0=8;8;:;:=:=:=0000090;0;0;0;0;0000",
  "0000070;0;0;0;090000676;:=:=8=8;0767000000<=:=8;0;6;000000<=8=8;0;:=000000<=:=8;0;:=<=<=<=<=:=8;0;8=:=8=:=:=:=8;098;8;8;8;8;8;8;000000090;0;0;09000000698;:;8;894505000000:;8;8;4505000000:;:;8;470=0000000=:=8;670=<=<=<=<=0=8;670=8=:=8=:=8=0967098;8;8;8;8;89090000000;0;0;09870000008;:;8;8;0969000000:;:;8;69690000000=8=8;8;8;000000<=0=8;8;:;0=<=<=<=:=0;8;:;0=8=:=:=:=8;8;:;0;:;8;8;8;8;0707000000090909476700000089898967070000000;8;890;6;000000:=0=8;6;:;000000<=:=0;8;:;:=<=<=<=:=8;8;:;8=:=:=:=:=8;8;:;:;:;:;:;:;8;09090900000009094989890000008;896969000000:;0;8;4909000000:=:=0;0;8;000000<=:=8;8;:;:;:;0=<=:=8;8;8;:;8;0=:=:=8;898;8;:;0;:;8;8;0909090900000009498989690000008;69690000000;:;0;67670000000;:;8;6;0;0000000=:;8;0;:;:;:=<;0=:;8;8;8;8;:=8=0=:;8;89898;8;:;0;:;8;0909090907000000498989696;0000006969000000:=0=674969000000<?0?676;8=000000>=0?678;:=<=<=<?<?0?678;8=:=8=:=8=0=67898;8;8;8;:;0;670909090909090000498989696989000069690000000;8;0;6767000000:=:=0;6;6;000000<=:=0;8;:;0;:=<=<=:=0;8;0;:;:=8=:=:=0;098;8;8;8;8;8;0;",
  "0000454547676767000005050=0=0=090000000000<=8=8;0969000000<=:=8;0;8;000000<=8=8;0;:;:;:;0=<=:=8;0;8;8;:;:=0=8=8;09898;8;8;8;09890000004547676767000000050=0=0=0;0000000000<=8=:;4505000000<=:=8;470=000000<=:=8;670=<=<=<=<=:=8;670=8=:=:=:=:=8;670;:;8;8;8;8;8;6000000047676767070000000;0;0;096700000000:;8;8;0969000000:;:;8;6;8;0000000=8=8;8;:90=<=<=<=0=898;8;0=8=:=:=8=098989098;8;8;8;89454500000067676707070000000;0;094767000000:;8;8;69090000000=:=8;0;8;000000<=0=8;8;:;:=<=<=<=:=0;8;:;8=:=:=:=:=8;8;:;:;:;:;:;:;8;454545000000676709090900000009094987000000008;896969000000:=0=8=4;0;000000<=<=0=0;:;:;:;0=<=:=8=8;8;:;8;0=<=:=8;898;8;:;0=:=8=8;45454545000000800909090500000009498700000000008969690000000;8;0;6;8;0000000=:;8;8;:;:;:=<;0=:;8;8;8;8;:=8=0=:;8;89898;8;:;0;:;8;4545454545000000090909050500000049870000000000006969000000:=0=674;6;000000<=0=678;:;0;:=<=<=0=678;0;:;:=:=8=0=67098;8;8;8;8;09674545454545450000090909050;0;00004987000000:;000069690000000=:=0;6;8=000000<=:=0;6;:=<;0=<=<=:=0;8;8=0=:=:=:=:=0;89098;8;8;8;8;0;",
  "098709698;8;8;8;000069698;:;:;:;00000000000=0=0;0000000000<=8=:;0;8;000000<=:=8;0;:;:;0=<=<=:=8;0;8;:;8=0=:=:=8;098;8;8;8;0;8;8;600767096;8;8;89000000698;:98;8900000000000=0=090000000000<=8=8;470;000000<=:=8;670;:;:;0=<=:=8;670;8;:;8=0=8=8;67098;8;8;890989076707690;8;8;89670707098;:98;8907070000000=0=096909000000<=8=8;0;8;000000<=:=8;8;:90=<=<=<=:=8;8;8;0=8=:=:=:=8;8989098;8;8;8;8;690969098;0;8;89698709090;:98;8909090000000;0;094767000000:;8;8;6;0;0000000=:=8;0;:;:=<=<=<=0=8;8;8;8=:=8=:=8=0;89898;8;8;8;:;8;69690969098909896989890909098989090900000009090949890000000=8=896;8;000000<=0=8;8;:;:;:;0=<=:=0;8;8;:;8;0=:=:=8;898;8;8;0;:;8;8;696969096709890969898969000000890909000000000009476700000000008;6;6;0000000=:;0;8;:90;:=<;0=:;8;8;0;8;:=8=0=:;8;09898;8;8;0;8;8;69696969076709806989896967000000090900000000000049690000000000006;8=000000<=0=676;:=<;0=<=<=0=678;8=0=8=:=8=0=678909898;8;8;09676969696969098909698989696989000009090000000;00004989000000:;0000698;0000000=:=0;898;:=<;0=<;:=0;898;8=0=8=:=:=0;898909898;8;8;0;",
  "0747670;6;8;8;8;0767076;:;:;:;:;0000000000:=8=:;0000000000<=:=:;0000000000<=:=:;09890;:=<=<=:=:;09898;0=:=:=:=:;0989898;0;8;8;8;450747690;8;8;8;450767098;:;:;:;0000000000:=8=:;0000000000<=:=:;0000000000<=:=:;670;:;0=<=<=:=:;670;8;:=0=:=:=:;67098;8;8;0;8;8;696909476;0;8;89098709670;:;8;896909000000:=8=8;0909000000<=:=8;8;0;000000<=8=8;0;:90;:;0=<=:=8;8;8;0;8;:=0=8=:;8989098;8;8;0;8;0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000069096947098989096987096709890989696900000009898967670000000909094;6;0000000=8=898;:;0;:;0=<;0=896;0;:;8;0=:=8=09098;8;8;0;8;8;8969690969470989896989890967098909698900000000008969690000000000096;8;00000000008;6;:;:;0;:;0;:;0;8;8;0;:;8;0;:;8;89098;8;8;0;8;8;696;6;0;67470767698;:96;07670767698;0000000000006989000000000000698;000000000000898;:=<;0=:;0;67898;8=0=:=8;0;678989098;8;8;096769696969096987096989896989096909698900000089000069890000000;00006;8;000000:=00008;:;:;:=<;0=:;0;8;8;:;:=0=:=:;0;898;8;0;8;8;8;0;",
  "094969490;8;8;89098969098;:;8;8;0989000000:;:;8;0000000000:;8;:;00000000000=0=0;0000:;:=<=<=:=:;098;0;:=:=:=:=8;09898;0;8;8;8;8;450949694;0;8;89450987690;:;8;8;4509000000:;:;8;0000000000:;8;:;00000000000=0=0=000000:=<=<=<=:=67098;0=<=:=:=8=6709898=0=8=8;8;696909496;8;8;89698909898;:;8;8;0989000000:;:;8;6909000000:;8;8;09090000000=0=0;8909090=<=<=:=:;0989098=0=:=:=8;898909898;0;8;8;696969674;8;6;09098769676;:;0;8;69090000000;:;8;4767000000:;8;8;09090000000=0=0;898909090=<;:=8;890989098=0=8=8;0989890989890989696969490;6;8;89698989690;:;8;096989000000:;0;8949690000000;8;890;0;0000000;0;0;6;:;:;0;0;0;:;8;8;8;0;8;0;:;0;8;890989890;8;8;096909496949098989698709698709898969690000000989094767000000000089090;000000000009898;:;:;00000089898;8;0;8;098909898909898909898969690949694909676989890969890967698900000089096749890000000000000;0;0000000000008;:;:;:;:;0000008;8;:;:;0;8;0967898;8;0;8;8909676969690949698909698989690989890969890000000;8;094989000000:900000;0;0000000;00008;:;:;:;:;:;00008;8;8;:;:;0;8;0989898;8;0;8;8909",
  "094969676;0;8;89098969670;:;8;890989000000:;8;8;0969000000:=:=8;0000000000<;8=:;00000;0;0=0=0=0;0000:;:;:;:;:;:;098;0;8;8;8;8;8;450949696;8;8;89450987698;:;8;894509000000:;8;8;4505000000:=:=8;0000000000<;8=:;0000000;0=0=0=0;0000008;:;:;:;:;8009890;8;8;8;8;696909476;8;8;09698909676;:90;8969890000000;8;8;0969000000:=:=8;6700000000<;8=8;090000000=0=0=0;89000000:;:;:;8;0989098;0;8;8;8;696969696;6;8;89698989698;:;8;090989000000:;0;8;69090000000;:;8;4767000000:;8;8;09090000000;0;0;8989000000:;:;8;890989098;0;8;8;6969694709898989098769670;8;8;894909000000:;8;096969000000:;0;894987000000008;89090909000000090989898900000089898989098909890989696969694909898969898969870989896989000000098989696900000009890949870000000000890909090900000009898989890000008989898909890989096909696769490967698709676;8;0;676969000000:;0;676969000000:;0;67498700000000000009090;0;0;00000089898;:98;00000089898;8;0;890980696909696;6;8;09698989098;:;8;096989000000:;8;0;69690000000=:=0;4987000000<;0000090;0;0;0=0=0000898;:;:;:;:;0000898;8;8;8;0;8;09",
  "094969496;8;8;89098969698=:=8=8;0989000000<=:=8;0969000000<=8=8;076;000000<?:=8;0000:=<?>=<?8=:;00000=0?0?0?0=0;0000676767676767450949694;8;8;09450987696;:;0;8;45090000000;:;8;4505000000:=:=8;4505000000<=:=8;000000:=<=<=8=8;0000000=0=0=0=090000006767676767696909496;6;8;89698909698=:=8=096989000000<;0=8969690000000=8=8;0767000000<=:=8;67000000<=<=8=8;090000000=0=0=09800000006767676769696969698989896;8;8;898;8;8;896;:9000000:=8=090;6;000000<;0=8;67070000000=:=8;4767000000:;8;8;07070000000;0;096767000000676767696969490;8;8;89698989890;:;8;8;0989000000:;:;8;4909000000:;:;0;6969000000:;0;8;4989890000008;89090909000000090967676700000067676969696949098989098769698709898969090000000;8;8;67670000000;:98;696;0000000;8;0;498;:;:;00000089090;0;0;0000000967676767000000806969694969490967698989696;8;0;676989000000:;0;674969000000:=0=67696;000000<=0=67498;:;:=<=000000090;0;0=0=0000006767676767000000690969694;6;8;09698709698;:;8;096969000000:;8;0;6767000000:;:;0;696;0000000=:=0;498;:=<=<=<=0000090;0=0=0=0=00006767676767670000",
  "094969676;8;8;09098969676;:;0;8;09890000000;:;8;0969000000:=:=8;0969000000<=8=8;09890;:=<=<=:=8;00008;:=:=:=:=8;00000;0;0;0;0;0;450949696;6;8;89450987698=:=8=094509000000<;0=8;45050000000=:=8;450;000000<=:=8;450;:;0=<=<=:=8;000000:=:=:=:=8;0000000;0;0;0;0;6969094969898989698909898;8;8;896989000000:=8=096969000000<;0=8969690000000=8=8;09890;:;0=<;:=8;89000000:=:=:=8;090000000;0;0;0;696969696;8;8;89698989898;:;8;8;6989000000:;:;8;6969000000:=:=0;0989000000<;0=8;6909890;:=0=:=8;8769000000:;:;8;09090000000;0;0;696969490;8;8;89698989890;:;8;896989000000:;8;8;0969000000:;:;8;4909000000:;:;0;69890;:90;:;0;8;89898;0000008;890909090000000909696969694909898969898969870;8;8;09890000000;:;8;69090000000;:;8;6;8;0000000=:;8;6;:;:;0=<;0=:;0;8;8;8;:=0000008;09090;0;000000096969696769490967098769676;8;0;676909000000:=0=676969000000<=0=674;8;000000<=0=676;:;:;:;0=<=0=678;8;8;:;:=00000009090;0;0;000000696969696;6;8;09698989698;:;8;0;6989000000:;:;0;6969000000:=:=0;6;8;000000<=:=0;6;:;:;:=<=0=8=0;8;8;:;:=:=8=0000090;0;0;0;0;0000",
 })
 function majorProbe(b,n)
  if b.white~=0 or b.black~=0 or (b.phase~=510 and b.phase~=950) then return end
  local q=b.phase==950
  local p,s=next(q and b.queens or b.rooks)
  if not p then return end
  local a=s==1 and b.wk or b.bk
  local z=s==1 and b.bk or b.wk
  if not q and not b[-a] and not b[-p] and a==(s==1 and 25 or 95) and (p==a+3 or p==a-4) then return end
  local fx,fy=a%10>4,a>=60
  local x,y=a%10-1,F(a/10)-2
  if fx then x=7-x end
  if fy then y=7-y end
  local swap=x>y
  if swap then x,y=y,x end
  local function code(i)
   local f,r=i%10-1,F(i/10)-2
   if fx then f=7-f end
   if fy then r=7-r end
   return swap and f*8+r or r*8+f
  end
  local index=(((q and 10 or 0)+y*(y+1)/2+x)*64+code(p))*128+2*code(z)+(s==b.s and 1 or 2)
  local d=data:byte(index)-49
  if d<0 or d>0 and (b.half or 0)+d>100 then return 0 end
  return s*b.s*(100000-n-d)
 end
end
local centralSquares={44,45,54,55,64,65,74,75}
-- Conversion patterns against a bare king. These are evaluation terms,
-- not FIDE draw adjudications. Mate and stalemate always take precedence.
function Coach.ending(b)
 if b.phase==650 and b.white==0 and b.black==0 and (#b.units[1]==1 or #b.units[-1]==1) then
  -- Two knights cannot force mate without help. Keep immediate mates in search.
  return #b.units[b.s]==1 and -6 or 6
 end
 if b.phase~=340 or b.white~=0 and b.black~=0 then return end
 local side=b.wb==1 and 1 or -1
 if #b.units[-side]~=1 or #b.units[side]<3 then return end
 local file,bishop
 for _,i in ipairs(b.units[side]) do
  if b[i]==side then
   if i%10~=1 and i%10~=8 or file and file~=i%10 then return end
   file=i%10
  elseif b[i]==3*side then bishop=i end
 end
 if not file or not bishop then return end
 local corner=(side==1 and 90 or 20)+file
 local defender=side==1 and b.bk or b.wk
 if defender==corner and (F(bishop/10)+bishop%10-F(corner/10)-file)%2~=0 then return 0 end
end
function Coach.driveCorner(b)
 if b.phase~=665 or b.white~=0 or b.black~=0 or #b.units[1]~=1 and #b.units[-1]~=1 then return 0 end
 local s=b.wb==1 and 1 or -1
 local enemy=s==1 and b.bk or b.wk
 for _,q in ipairs(b.units[s]) do
  if b[q]==3*s then
   local dark=(F(q/10)+q%10)%2==1
   local d=math.min(distance[enemy][dark and 21 or 28],distance[enemy][dark and 98 or 91])
   return s*(6-d)*19
  end
 end
 return 0
end
-- Absolute pins suppress mobility. The pinned piece may still slide
-- on the line or capture the pinner, so this is not a material loss.
function Coach.pinCost(b,h,s,lines)
 local penalty=0
 for k=1,8 do
  local d=D[k];local i=h+d
  while b[i]==0 do i=i+d end
  local x=b[i]
  if x and x*s>0 and x~=6*s then
   local q=i+d
   while b[q]==0 do q=q+d end
   local p=b[q]
   if p==-5*s or p==-(k<=4 and 3 or 4)*s then
    local pc=x*s
    local loss=pc==1 and 6 or pc==2 and 27 or pc==5 and 29 or pc==4 and 22 or 17
    if pc==5 or pc==(k<=4 and 3 or 4) then loss=F(loss*.45) end
    if b[i+10*s-1]==-s or b[i+10*s+1]==-s then loss=loss+12 end
    penalty=penalty+loss
    if lines then lines[#lines+1]={from=q,victim=i,anchor=h,absolute=b[h]==6*s} end
   end
  end
 end
 return penalty
end
function Coach.pins(b,s,relative)
 local list={}
 for _,i in ipairs(S) do
  if b[i]==6*s or relative and b[i]==5*s then Coach.pinCost(b,i,s,list) end
 end
 return list
end
local function evaluateRaw(b,ctx)
 if b.phase==0 then
  local solved=kpk(b)
  if solved then return solved end
 end
 if b.phase==340 or b.phase==650 then
  local outcome=Coach.ending(b)
  if outcome then return outcome end
 end
 local pawns=pawnData(b,ctx)
 local eg=math.min(1,math.max(0,(4100-b.phase)/2500))
 local val=b.base+pawns.structure+pawns.pass*(2+3.5*eg)
 if #pawns.passed>0 then
  if eg>.15 then val=val+race(b,pawns)*eg end
  for _,q in ipairs(pawns.passed) do
   local s=b[q]
   local rank=advance[s*q]
   if rank>=5 and b[q+10*s]==0 then
    local bonus=(rank-4)^2*13
    if b[q-10*s-1]==s or b[q-10*s+1]==s then bonus=bonus+18 end
    val=val+bonus*s
   end
  end
 end
 if b.phase==665 then val=val+Coach.driveCorner(b) end
 if b.wb>=2 then val=val+32 end
 if b.bb>=2 then val=val-32 end
 for i,s in pairs(b.rooks) do
  local f=s*(i%10)
  if not pawns.count[f] then
   val=val+s*(pawns.count[-f] and 15 or 28)
   if A(i%10-(s==1 and b.bk or b.wk)%10)<=1 then val=val+s*13 end
  end
 end
 for q,s in pairs(b.queens) do
  local h=s==1 and b.bk or b.wk
  local d=distance[h][q]
  if d<=4 then
   local danger=(5-d)*7
   local front=h-10*s
   if b[front]~=-s then danger=danger+8 end
   if d<=3 then
    for target=front-1,front+1 do
     if b[target] and step[q][target] then
      local dir=step[q][target]
      local j=q+dir
      while j~=target and b[j]==0 do j=j+dir end
      if j==target and b[target]*s<=0 then danger=danger+9 end
     end
    end
   end
   val=val+s*danger
  end
 end
 val=val+royal(b,b.wk,1,eg)-royal(b,b.bk,-1,eg)
 if b.phase>=650 then val=val+Coach.pinCost(b,b.bk,-1)-Coach.pinCost(b,b.wk,1) end
 if b.phase>=1750 then
  if b.wk<30 and (b.wk<=23 or b.wk>=27) then val=val+cover(b,b.wk,1) end
  if b.bk>90 and (b.bk<=93 or b.bk>=97) then val=val-cover(b,b.bk,-1) end
 end
 -- Central space, protected outposts and seventh-rank rooks.
 for _,i in ipairs(centralSquares) do
  local p=b[i]
  if p==1 or p==-1 then val=val+p*(8+advance[p*i]*2)*(1-eg*.5) end
  if p==2 or p==-2 then
   local side=p>0 and 1 or -1
   if (b[i-10*side-1]==side or b[i-10*side+1]==side) and b[i+10*side-1]~=-side and b[i+10*side+1]~=-side then val=val+side*14 end
  end
 end
 for i,side in pairs(b.rooks) do
  if eg>.25 then
   for _,q in ipairs(pawns.passed) do
    if i%10==q%10 and (q-i)*b[q]>0 then
     local j=i+10*b[q]
     while b[j]==0 do j=j+10*b[q] end
     if j==q then val=val+side*eg*(side==b[q] and 18 or 23) end
    end
   end
  end
  if advance[side*i]==7 then val=val+side*(14+12*eg) end
 end
 if eg>.6 and A(val)>300 then
  local dist=distance[b.wk][b.bk]
  local loser=val>0 and b.bk or b.wk
  val=val+(val>0 and 1 or -1)*(math.max(A(loser%10-4.5),A(F(loser/10)-5.5))-.5)*12*eg
  val=val+(val>0 and 1 or -1)*(7-dist)*5
 end
 -- Discourage blocking an unmoved central pawn with its own bishop.
 if b[34]==1 and b[44]==3 or b[35]==1 and b[45]==3 then val=val-24 end
 if b[84]==-1 and b[74]==-3 or b[85]==-1 and b[75]==-3 then val=val+24 end
 if b.phase>4500 then
  if b[25]==6 and b[-25] then val=val-24 end
  if b[95]==-6 and b[-95] then val=val+24 end
  if b[23]==3 then val=val-9 end
  if b[26]==3 then val=val-9 end
  if b[93]==-3 then val=val+9 end
  if b[96]==-3 then val=val+9 end
  if b[22]==2 then val=val-10 end
  if b[27]==2 then val=val-10 end
  if b[92]==-2 then val=val+10 end
  if b[97]==-2 then val=val+10 end
 end
 if b.phase>0 and b.acc1 then
  val=val+residual(b)*math.min(1,b.phase/1700)
 end
 if b.nn then val=val+NN.score(b) end
 return F(val*b.s+.5)+(b.phase>=1750 and 25 or b.phase>1500 and 9 or 0)
end
local trainedWeights={0,0,0,0}
local function learningFeatures(b)
  local x={0,0,0,0}
  for _,i in ipairs(S) do
   local p=b[i]; local t=A(p)
   if t>0 then
    local s=p>0 and 1 or -1; local f=i%10; local r=F(i/10)-1
    local center=(7-A(f-4.5)-A(r-4.5))/7
    if t==1 then x[1]=x[1]+s*center; x[2]=x[2]+s*((s==1 and r or 9-r)-2)/6
    elseif t==2 or t==3 then x[3]=x[3]+s*center
    elseif t==6 then x[4]=x[4]+s*center end
   end
  end
  return x
 end

local function evaluate(b,ctx)
 if not ctx then return evaluateRaw(b,ctx) end
 local k=b.hash or boardHash(b)
 local rights=(b[-25] and 1 or 0)+(b[-95] and 2 or 0)
 local slot=(k%8192+rights*257+(b.s==1 and 0 or 4096))%8192
 local row=ctx.evalCache[slot]
 if row and row.k==k and row.s==b.s and row.rights==rights then return row.v end
 local v=evaluateRaw(b,ctx)
 if ctx.learnWeights and (ctx.learnWeights[1]~=0 or ctx.learnWeights[2]~=0 or ctx.learnWeights[3]~=0 or ctx.learnWeights[4]~=0) and b.phase~=0 and A(v)<90000 then local x=learningFeatures(b); for j=1,4 do v=v+b.s*x[j]*ctx.learnWeights[j] end end
 row=row or {};row.k,row.s,row.v,row.rights=k,b.s,v,rights;ctx.evalCache[slot]=row
 return v
end
local function eval(b,ctx) return evaluate(b.base and b or prepare(b),ctx) end
-- Recent tendencies are compared with the legal choices the opponent actually had.
-- A weak pattern reduces ordering bias; it never lowers the worst-case score.
local positionKey
local function tracker()
 return {weights={},memory={},trials=0,lift=0,hits=0,conditional={},seen={},n=0,takes=0,checks=0,early=0,kind={},file={},events={},available={},masses={},
  reply={},routes={},timing={},samples=0,lastPiece=0,windows=0,success=0,expected=0,weight=0}
end
local function features(b,u,full)
 local i,j=u[1],u[2]
 local p=A(b[i])
 local takes=b[j]~=0 or p==1 and j==b.e
 local attacking=(b.s==1 and j>=60 or b.s==-1 and j<=59)
 local f={takes=takes,recapture=takes and b.prevTake and b.prevTo==j,
   castle=p==6 and A(j-i)==2,advance=attacking,center=center[j]>=5,
   kingside=j%10>=6,queenside=j%10<=3,earlyQueen=p==5 and (b.ply or 0)<16,pawn=p==1}
 local rank=b.s==1 and F(j/10)-1 or 10-F(j/10)
 f.develop=(p==2 or p==3) and (b.s==1 and i<30 or b.s==-1 and i>90)
 f.passedPush=p==1 and rank>=6
 f.retreat=(j-i)*b.s<0
 f.trade=takes and A(b[j])==p
 f.kingMove=p==6 and not f.castle
 if full then
  local c=play(b,u)
  f.checks=hit(c,king(c),-c.s)
  f.escape=hit(b,i,-b.s) and not hit(c,j,-b.s)
  f.risk=p~=6 and hit(c,j,-b.s) and not hit(c,j,b.s) and (V[A(b[j])] or 0)<V[p]
  if p==1 then f.fork=fork(b,b.s,p,j) end
  if p==2 then
   local important=0
   for _,d in ipairs(N) do
    local x=c[j+d]
    if x and x*b.s<=-4 then important=important+1 end
   end
   f.fork=important>=2
  end
 end
 return f
end
local function bias(t,name)
 local weight=t.masses[name] or 0
 if weight<1.6 then return 0 end
 return ((t.events[name] or 0)-(t.available[name] or 0))/(weight+2)
end
local function pattern(t)
 if t.windows<6 then return .38 end
 local lift=(t.success-t.expected)/math.max(1,t.weight)
 return math.max(.06,math.min(1,.24+2.5*lift))
end
local function routeKey(b,u)
 local stage=(b.ply or 0)<20 and 1 or (b.ply or 0)<60 and 2 or 3
 return stage*1000000+A(b[u[1]])*10000+u[1]*100+u[2]
end
local function replyType(b)
 return (b.prevPiece or 0)*100+(b.prevTake and 10 or 0)+(hit(b,king(b),-b.s) and 1 or 0)
end
local function learned(t,b,f)
 local row=t.conditional[replyType(b)]
 if not row or row.n<1.6 then return 0 end
 local sum=0
 for name,z in pairs(row) do if name~="n" and f[name] then sum=sum+z end end
 return math.max(-24,math.min(24,sum*30/(row.n+2)))
end
local function prior(t,b,u,full,observed)
 if t.n<3 then return 0 end
 local f=observed or features(b,u,full)
 local p,j=A(b[u[1]]),u[2]%10
 local v=(16*(t.kind[p] or 0)+12*(t.file[j] or 0))/t.early
 for name,yes in pairs(f) do if yes then v=v+55*bias(t,name) end end
 if full then v=v+learned(t,b,f) end
 local response=t.reply[(b.prevPiece or 0)*10+p] or 0
 local stage=((b.ply or 0)<20 and 1 or 2)
 local contextual=t.context and t.context[tostring(stage)..":"..p..":"..j] or 0
 v=v+math.min(24,contextual*8)
 local rk=routeKey(b,u)
 local route=t.routes[rk] or 0
 local timing=t.timing[rk]
 local urgency=timing and timing.n>=2 and math.max(0,8-timing.mean*2) or 0
 return F(pattern(t)*(v+math.min(12,response*4)+math.min(30,route*10)+urgency)+.5)
end
-- Online conditional choice model. Compute the distribution BEFORE observing the move.
-- All examples are relative to the legal alternatives in that particular position.
local Adapt={}
do
 local function vector(b,m,f)
  local p=A(b[m[1]])
  local x={p,10+m[2]%10,20+10*(b.prevPiece or 0)+p}
  if f.takes then x[#x+1]=101;x[#x+1]=110+A(b[m[2]]) end
  if f.checks then x[#x+1]=102 end
  if f.recapture then x[#x+1]=103 end
  if f.escape then x[#x+1]=104 end
  if f.risk then x[#x+1]=105 end
  if f.retreat then x[#x+1]=106 end
  if f.center then x[#x+1]=107 end
  if f.develop then x[#x+1]=108 end
  if f.castle then x[#x+1]=109 end
  if f.fork then x[#x+1]=117 end
  if f.trade then x[#x+1]=118 end
  if f.passedPush then x[#x+1]=119 end
  if f.advance then x[#x+1]=120 end
  x[#x+1]=200+p*100+m[2]
  return x
 end
 local function distribution(t,b,options)
  local out,total,base={},0,0
  local known=t.memory[positionKey(b)]
  for i,m in ipairs(options) do
   local f=features(b,m,true)
   local x=vector(b,m,f)
   local p=A(b[m[1]])
   local v=(f.takes and 1.15 or 0)+(f.recapture and 1.25 or 0)+(f.escape and 1.15 or 0)
    +(f.checks and 1.05 or 0)+(f.castle and 1.4 or 0)+(f.develop and .55 or 0)
    +(f.fork and 1.1 or 0)+(f.risk and -2.6 or 0)+(f.center and .25 or 0)
    +(m[3]==5 and 3 or 0)+(f.takes and math.min(1.7,(V[A(b[m[2]])] or 0)/350) or 0)
   local raw=math.exp(v)
   local word=uci(m)
   for _,j in ipairs(x) do v=v+(t.weights[j] or 0) end
   if known==word then v=v+1.6 end
   local z=math.exp(math.max(-10,math.min(10,v)))
   out[i]={m=m,u=word,x=x,f=f,p=z,base=raw}
   total=total+z;base=base+raw
  end
  for _,q in ipairs(out) do q.p=q.p/total;q.base=q.base/base end
  table.sort(out,function(x,y)return x.p>y.p or x.p==y.p and x.u<y.u end)
  return out
 end
 function Adapt.predict(t,b) return distribution(t,b,moves(b)) end
 function Adapt.learn(t,b,m,options)
  local out=distribution(t,b,options)
  local word=uci(m)
  local chosen,rank
  for i,q in ipairs(out) do if q.u==word then chosen=q;rank=i;break end end
  if not chosen then return end
  if #out>1 then
   if #out>3 then
    t.trials=t.trials+1
    if rank<=3 then t.hits=t.hits+1 end
    t.lift=.87*t.lift+.13*math.log(chosen.p/chosen.base)
   end
   local eta=t.trials<=12 and .29 or .19
   for id,v in pairs(t.weights) do t.weights[id]=v*.968 end
   for _,q in ipairs(out) do
    local diff=eta*((q==chosen and 1 or 0)-q.p)
    for _,id in ipairs(q.x) do t.weights[id]=math.max(-1.6,math.min(1.6,(t.weights[id] or 0)+diff)) end
   end
   t.memory[positionKey(b)]=word
  end
  return out,chosen.f
 end
 function Adapt.record(t,b,c)
  local k=positionKey(b)
  if t.lastObserved~=k then t.seen[k]=(t.seen[k] or 0)+1 end
  local h=positionKey(c)
  t.seen[h]=(t.seen[h] or 0)+1;t.lastObserved=h
 end
 function Adapt.confidence(t)
  return math.min(1,t.trials/7)*math.max(.08,math.min(1,.52+t.lift*1.6))
 end
end
local function observe(t,b,m,seconds)
 local options=moves(b)
 local choices,picked=Adapt.learn(t,b,m,options)
 if not choices then return false end
 Adapt.record(t,b,play(b,m))
 local available={}
 local chosen=prior(t,b,m,true,picked)
 local better,ties=0,0
 for _,candidate in ipairs(choices) do
  local u,desc=candidate.m,candidate.f
  for name,yes in pairs(desc) do if yes then available[name]=(available[name] or 0)+1 end end
  if t.n>=3 then
   local v=prior(t,b,u,true,desc)
   if v>chosen then better=better+1 elseif v==chosen then ties=ties+1 end
  end
 end
 local count=#options
 if count>1 then
  local tag=replyType(b)
  local row=t.conditional[tag] or {n=0}
  row.n=row.n*.90+1
  for k,v in pairs(row) do if k~="n" then row[k]=v*.90 end end
  for k,num in pairs(available) do
   if num<count then row[k]=(row[k] or 0)+(picked[k] and 1 or 0)-num/count end
  end
  t.conditional[tag]=row
 end
 if count>3 and t.n>=3 then
  t.windows=t.windows+1
  t.weight=t.weight*.90+1
  t.success=t.success*.90+math.min(1,math.max(0,3-better)/math.max(1,ties))
  t.expected=t.expected*.90+3/count
 end
 local p,f=A(b[m[1]]),m[2]%10
 t.context=t.context or {}
 for k,v in pairs(t.context) do t.context[k]=v*.94;if t.context[k]<.02 then t.context[k]=nil end end
 local stage=(b.ply or 0)<20 and 1 or 2
 local ck=tostring(stage)..":"..p..":"..f
 t.context[ck]=(t.context[ck] or 0)+1
 for k,v in pairs(t.routes) do t.routes[k]=v*.94;if t.routes[k]<.03 then t.routes[k]=nil;t.timing[k]=nil end end
 local rk=routeKey(b,m)
 t.routes[rk]=(t.routes[rk] or 0)+1
 if type(seconds)=="number" and seconds>=0 and seconds<3600 then
  local z=t.timing[rk] or {n=0,mean=0};z.n=z.n+1;z.mean=z.mean+(seconds-z.mean)/z.n;t.timing[rk]=z
  t.samples=t.samples+1
 end
 t.n=t.n+1;t.early=t.early*.89+1
 t.takes=t.takes*.89+(picked.takes and 1 or 0)
 t.checks=t.checks*.89+(picked.checks and 1 or 0)
 for _,tab in ipairs({t.kind,t.file,t.reply,t.events,t.available,t.masses}) do
  for k,v in pairs(tab) do tab[k]=v*.89 end
 end
 for name,num in pairs(available) do
  if num<count then
   t.events[name]=(t.events[name] or 0)+(picked[name] and 1 or 0)
   t.available[name]=(t.available[name] or 0)+num/count
   t.masses[name]=(t.masses[name] or 0)+1
  end
 end
 t.kind[p]=(t.kind[p] or 0)+1;t.file[f]=(t.file[f] or 0)+1
 local k=(b.prevPiece or 0)*10+p
 t.reply[k]=(t.reply[k] or 0)+1
end
local function style(t)
 if t.n<3 then return "Наблюдаю",0 end
 if t.windows>=8 and pattern(t)<.19 then return "Мало закономерностей",1 end
 if t.checks/t.early>=.2 or bias(t,"checks")>.20 then return "Частые шахи",2 end
 if bias(t,"fork")>.18 then return "Вилки конём",2 end
 if bias(t,"recapture")>.26 then return "Ответные взятия",1 end
 if t.takes/t.early>=.38 then return "Частые взятия",1 end
 if bias(t,"risk")>.2 then return "Игра с риском",1 end
 if t.n>=6 and bias(t,"advance")>.18 and bias(t,"checks")>.04 then return "Агрессивная игра",2 end
 if t.n>=6 and bias(t,"retreat")>.2 and bias(t,"takes")<0 then return "Пассивная игра",0 end
 if bias(t,"escape")>.26 then return "Оборона",0 end
 if bias(t,"kingside")>.2 then return "Королевский фланг",1 end
 if bias(t,"queenside")>.2 then return "Ферзевый фланг",1 end
 if (t.kind[1] or 0)/t.early>.6 then return "Игра пешками",0 end
 return "Смешанная игра",0
end
local function epKey(b)
 local j=b.e
 if j==0 then return 0 end
 local s=b.s
 local y=j-10*s
 for i=y-1,y+1,2 do
  if b[i]==s then
   local h=king(b)
   b[i],b[y],b[j]=0,0,s
   local legal=not hit(b,h,-s)
   b[i],b[y],b[j]=s,-s,0
   if legal then return j end
  end
 end
 return 0
end
-- Incremental 52-bit modular position fingerprint, compatible with Luau doubles.
local HASHMOD=4503599627370496
local function fastKey(b)
 local ep=b.e==0 and 0 or epKey(b)
 local rights=(b[-25] and 3 or (b[-21] and 1 or 0)+(b[-28] and 2 or 0))
  +(b[-95] and 12 or (b[-91] and 4 or 0)+(b[-98] and 8 or 0))
 if b.phase==0 then rights=0 end
 return ((b.hash or boardHash(b))+stateHash[1+rights+16*ep+1600*(b.s==1 and 1 or 0)])%HASHMOD
end
local function key(b)
 if b.phase~=nil then return fastKey(b) end
 for _,i in ipairs(S) do local p=A(b[i]);if p>1 and p<6 then return fastKey(b) end end
 return fastKey(prepare(b))
end
local function phase(b)
 local material,minor,home=0,0,0
 for _,i in ipairs(S) do
  local p=A(b[i])
  if p>1 then material=material+V[p] end
  if p==2 or p==3 then minor=minor+1 end
  if (i<30 and b[i]>0 or i>90 and b[i]<0) and (p==2 or p==3) then home=home+1 end
 end
 if material<=2600 then return "Эндшпиль" end
 if (b.ply or 0)<22 and home>=3 and minor>=6 then return "Дебют" end
 return "Миттельшпиль"
end
local function dead(b)
 local minors,color,knights=0,nil,0
 for _,i in ipairs(S) do
  local p=A(b[i])
  if p==1 or p==4 or p==5 then return false end
  if p==2 then knights=knights+1;minors=minors+1 end
  if p==3 then
   local c=(i%10+F(i/10))%2
   if color and color~=c then return false end
   color=c;minors=minors+1
  end
 end
 return minors<=1 or knights==0
end
local MAX_PLY=96
local function cache()
 return {captures={},refute={},pass=0,prob=0,multi=0,iid=0,buffers={},singular=0,learnWeights=trainedWeights,tt={},evalCache={},tendency={},qcache={},ring={},slot=1,count=0,kill={},kill2={},history={},continuation={},continuationKeys={},correction={},reply={},pawns={},pawnHits=0,hits=0,
  nodes=0,peak=0,cuts=0,pruned=0,reduced=0,path={},previous={},repeatCount=0,rootScores={}}
end
local function remember(ctx,k,entry)
 if not ctx.tt[k] then
  local index=ctx.slot
  local expired=ctx.ring[index]
  -- Sample two possible victims. Prefer to keep a deep, recent exact entry.
  if expired then
   local j=index%24000+1
   local x,y=ctx.tt[expired],ctx.tt[ctx.ring[j]]
   if x and y and x.depth+(x.flag==0 and 2 or 0)-math.min(8,ctx.pass-x.age)>
      y.depth+(y.flag==0 and 2 or 0)-math.min(8,ctx.pass-y.age) then
    ctx.ring[j],expired=expired,ctx.ring[j]
   end
  end
  if expired then ctx.tt[expired]=nil else ctx.count=ctx.count+1 end
  ctx.ring[index]=k
  ctx.slot=index%24000+1
 end
 entry.age=ctx.pass;ctx.tt[k]=entry
end
local function metrics(ctx)
 ctx.prob=0;ctx.multi=0;ctx.iid=0;ctx.auditNodes=0;ctx.risk=0;ctx.refutation=nil
 ctx.pass=(ctx.pass or 0)+1
 ctx.singular=0;ctx.nodes=0;ctx.peak=0;ctx.cuts=0;ctx.pruned=0;ctx.reduced=0;ctx.hits=0;ctx.pawnHits=0
 ctx.repeatCount=0;ctx.tendency={};ctx.rootScores={};ctx.path={};ctx.previous={}
end
local function shift(b,x,i,j)
 if A(x)==6 then return end
 b.base=b.base+pst[x][j]-pst[x][i]
 if x==1 then b.white=b.white-bits[i]+bits[j]
 elseif x==-1 then b.black=b.black-bits[i]+bits[j]
 elseif A(x)==4 then b.rooks[i]=nil;b.rooks[j]=x/4
 elseif A(x)==5 then b.queens[i]=nil;b.queens[j]=x/5 end
end
-- Search on a private position. The caller never observes a partially made move.
local function apply(b,m)
 local i,j,s=m[1],m[2],b.s
 local x=b[i]
 m.prev,m.take,m.piece=b.prevTo,b.prevTake,b.prevPiece
 m.half=b.half
 b.half=(x==s or b[j]~=0) and 0 or (b.half or 0)+1
 m.ply=b.ply;b.ply=(b.ply or 0)+1
 b.prevTo=j;b.prevTake=b[j]~=0 or x==s and j==b.e;b.prevPiece=A(x)
 m.x,m.y,m.ep,m.left,m.right=x,b[j],b.e,b[-i],b[-j]
 m.hash=b.hash
 if b.units then
  local index=b.index
  if b.prevTake then
   local q=m.y~=0 and j or j-10*s
   local other=b.units[-s];local last=other[#other]
   m.removed=index[q];other[m.removed]=last;index[last]=m.removed
   other[#other]=nil;index[q]=nil
  end
  local own=b.units[s];local slot=index[i]
  own[slot]=j;index[j],index[i]=slot,nil
  if x==s*6 and A(i-j)==2 then
   local a,z=j>i and i+3 or i-4,(i+j)/2
   own[index[a]]=z;index[z],index[a]=index[a],nil
  end
 end
 if b.hash then
  m.a1,m.a2=b.acc1,b.acc2
  local t=m[3] and s*m[3] or x
  b.acc1=b.acc1+net1[t][j]-net1[x][i]-net1[m.y][j]
  b.acc2=b.acc2+net2[t][j]-net2[x][i]-net2[m.y][j]
  if x==s and j==m.ep then
   b.acc1=b.acc1-net1[-s][j-10*s];b.acc2=b.acc2-net2[-s][j-10*s]
  elseif x==6*s and A(i-j)==2 then
   local r,k=j>i and i+3 or i-4,(i+j)/2
   b.acc1=b.acc1+net1[4*s][k]-net1[4*s][r]
   b.acc2=b.acc2+net2[4*s][k]-net2[4*s][r]
  end
  local delta=pieceHash[m[3] and s*m[3] or x][j]-pieceHash[x][i]
  local h=(b.hash+delta)%hashMod
  if m.y~=0 then h=(h-pieceHash[m.y][j])%hashMod end
  if x==s and j==m.ep then h=(h-pieceHash[-s][j-10*s])%hashMod end
  if x==6*s and A(i-j)==2 then
   h=(h-pieceHash[4*s][j>i and i+3 or i-4]+pieceHash[4*s][(i+j)/2])%hashMod
  end
  b.hash=h
 end
 if b.base then
  if b[j]~=0 then material(b,b[j],j,-1)
  elseif x==s and j==m.ep then material(b,-s,j-10*s,-1) end
  if m[3] then material(b,x,i,-1);material(b,s*m[3],j,1)
  elseif x==6*s and A(i-j)==2 then shift(b,4*s,j>i and i+3 or i-4,(i+j)/2)
  else shift(b,x,i,j) end
 end
 b.e=0;b[i]=0;b[j]=m[3] and s*m[3] or x
 if i==25 or i==95 or i==21 or i==28 or i==91 or i==98 then b[-i]=true end
 if j==21 or j==28 or j==91 or j==98 then b[-j]=true end
 if x==s then
  if j==m.ep then b[j-10*s]=0 end
  if A(i-j)==20 then b.e=i+10*s end
 elseif x==6*s then
  if s==1 then b.wk=j else b.bk=j end
  if A(i-j)==2 then b[j>i and i+3 or i-4]=0;b[(i+j)/2]=4*s end
 end
 b.s=-s
 if b.nn then NN.update(b,m,1) end
end
local function undo(b,m)
 local i,j,s=m[1],m[2],-b.s
 if b.units then
  local index=b.index;local own=b.units[s]
  own[index[j]]=i;index[i],index[j]=index[j],nil
  if b.prevTake then
   local q=m.y~=0 and j or j-10*s
   local other=b.units[-s];local slot=m.removed
   local last=other[slot]
   if last then other[#other+1]=last;index[last]=#other end
   other[slot]=q;index[q]=slot
  elseif m.x==s*6 and A(i-j)==2 then
   local a,z=j>i and i+3 or i-4,(i+j)/2
   own[index[z]]=a;index[a],index[z]=index[z],nil
  end
 end
 b.half=m.half
 b.hash=m.hash;b.acc1=m.a1;b.acc2=m.a2
 if b.base then
  if m[3] then material(b,s*m[3],j,-1);material(b,m.x,i,1)
  elseif m.x==6*s and A(i-j)==2 then shift(b,4*s,(i+j)/2,j>i and i+3 or i-4)
  else shift(b,m.x,j,i) end
  if m.y~=0 then material(b,m.y,j,1)
  elseif m.x==s and j==m.ep then material(b,-s,j-10*s,1) end
 end
 b.prevTo=m.prev;b.prevTake=m.take;b.prevPiece=m.piece;b.ply=m.ply
 b.s=s;b.e=m.ep;b[i]=m.x;b[j]=m.y;b[-i]=m.left;b[-j]=m.right
 if m.x==s and j==m.ep then b[j-10*s]=-s
 elseif m.x==6*s then
  if s==1 then b.wk=i else b.bk=i end
  if A(i-j)==2 then b[j>i and i+3 or i-4]=s*4;b[(i+j)/2]=0 end
 end
 if b.nn then NN.update(b,m,-1) end
end
-- In a non-checked position an unpinned pawn push proves that stalemate is impossible.
local function hasEasy(b,s,h)
 local line=aligned[h]
 local off=10*s
 local first=s==1 and 31 or 81
 for i=first,first+7 do
  if b[i]==s and not line[i] and b[i+off]==0 then return true end
 end
 if b.units then
  local units=b.units[s]
  for t=1,#units do
   local i=units[t]
   if b[i]==s and not line[i] and b[i+off]==0 then return true end
   if b[i]==s*2 and not line[i] then
    local j=leaps[i]
    if b[j[1]]*s<=0 or b[j[2]]*s<=0 then return true end
   end
  end
 end
 return false
end
local function anyMove(b,h)
 return hasEasy(b,b.s,h) or moves(b,true,true,false).any
end
-- Repetition data is scoped to one game. Only auto-claim the third occurrence.
positionKey=key
local function repetition(ctx,b,n,k)
 if n==0 then return false end
 local played=ctx.seen and ctx.seen[k] or 0
 if played>=2 then return true end
 for ply=n-2,0,-2 do
  if ctx.path[ply]==k then
   if ply~=0 or not ctx.seen or not ctx.seen[k] then played=played+1 end
   if played>=2 then return true end
  end
 end
 return false
end
-- Exchange estimate: alternating least valuable pseudo-legal attackers, with x-rays.
local function exchange(b,m)
 local i,j,s=m[1],m[2],b.s
 local x,y=b[i],b[j]
 if A(x)==6 then return V[A(y)] or 0 end
 local ep=x==s and j==b.e
 if y==0 and not ep and not m[3] then return 0 end
 local take=ep and 100 or V[A(y)] or 0
 local gain={take+(m[3] and V[m[3]]-100 or 0)}
 local removed={i};local pieces={x}
 if ep then b[j-10*s]=0 end
 b[i]=0;local occupant=m[3] and s*m[3] or x; b[j]=occupant;local side=-s
 for n=2,16 do
  local best,cost=nil,10001
  local function offer(q)
   local p=b[q];if p and p*side>0 then
    local v=A(p)==6 and 10000 or V[A(p)]
    if v<cost then
     local k=(side==1 and b.wk or b.bk)
     if not k then for _,sqIndex in ipairs(S) do if b[sqIndex]==6*side then k=sqIndex;break end end end
     if k and v<10000 then
      local tmp=b[j];b[q],b[j]=0,p
      local bad=hit(b,k,-side);b[q],b[j]=p,tmp
      if bad then return end
     end
     best,cost=q,v
    end
   end
  end
  for q=j-10*side-1,j-10*side+1,2 do if b[q]==side then offer(q) end end
  if not best then
   for _,q in ipairs(leaps[j]) do if b[q]==2*side then offer(q);if best then break end end end
  end
  if not best then
   for k=1,8 do
    local d=D[k];local q=j+d;local p=b[q]
    if p==6*side then offer(q) end
    while p==0 do q=q+d;p=b[q] end
    if p==5*side or p==side*(k<=4 and 3 or 4) then
     offer(q)
     if cost<=340 or k>=5 and cost<=510 then break end
    end
   end
  end
  if not best then break end
  -- Kings may recapture only on a safe square. Removing the king can open a ray.
  if cost==10000 then
   local kingPiece=b[best];b[best]=0
   local saved=b[j];b[j]=kingPiece
   local unsafe=hit(b,j,-side)
   b[j]=saved
   b[best]=kingPiece
   if not unsafe then gain[n]=V[A(occupant)]-gain[n-1] end
   break
  end
  gain[n]=V[A(occupant)]-gain[n-1]
  occupant=b[best];removed[#removed+1]=best;pieces[#pieces+1]=occupant;b[best]=0
  if occupant==side and (j>90 or j<30) then
   gain[n]=gain[n]+V[5]-100;occupant=side*5
  end
  b[j]=occupant
  side=-side
 end
 b[j]=y
 if ep then b[j-10*s]=-s end
 for n=#removed,1,-1 do b[removed[n]]=pieces[n] end
 for n=#gain,2,-1 do gain[n-1]=-math.max(-gain[n-1],gain[n]) end
 return gain[1]
end
local function direct(b,i,j,p,h)
 if p==2 then return knightTo[h][j] end
 if p==1 then return A(j+10*b.s-h)==1 end
 if p==6 then return false end
 local dir=step[h][j]
 if not dir then return false end
 local straight=A(dir)==1 or A(dir)==10
 if p==3 and straight or p==4 and not straight then return false end
 local z=h+dir
 while z~=j do if z~=i and b[z]~=0 then return false end;z=z+dir end
 return true
end
Coach.direct=direct
-- A sliding move may immobilise a defender without giving check.
function Coach.binds(b,from,to,pc,h)
 if pc<3 or pc>5 then return false end
 local dir=step[h][to]
 if not dir then return false end
 local straight=A(dir)==1 or A(dir)==10
 if pc==3 and straight or pc==4 and not straight then return false end
 local victim=false
 for i=h+dir,to-dir,dir do
  if i~=from and b[i]~=0 then
   if victim or b[i]*b.s>0 then return false end
   victim=true
  end
 end
 return victim
end
local function order(u,v) return u.w>v.w end
local function captureKey(x,j,y) return (x+6)*1000+j*10+A(y) end
local function corrIndex(b)
 return ((b.white%8191)*13+(b.black%8179)*37+b.wk*41+b.bk*11)%8192*b.s
end
-- A zero-window cut often needs just one response. Try a legal hash
-- move or the cheapest legal capture on the preceding destination first.
-- If it fails, do a normal search of every remaining alternative.
function Coach.lead(b,h,entry)
 local s=b.s
 if entry and entry.m then
  local u=entry.m
  if b[u[1]] and b[u[1]]*s>0 then
   for _,m in ipairs(moves(b,false,false,false,nil,nil,nil,nil,nil,nil,u[1])) do
    if m[2]==u[2] and m[3]==u[3] then return m end
   end
  end
 end
 local j=b.prevTo
 if not j or b[j]*s>=0 or b[j]==-s*6 then return end
 local function take(i)
  if i~=h and pinned(b,h,i,s) and step[h][i]~=step[h][j] then return end
  local promote=b[i]==s and (j>90 or j<30) and 5 or nil
  return {i,j,promote}
 end
 for i=j-10*s-1,j-10*s+1,2 do
  if b[i]==s then local m=take(i);if m then return m end end
 end
 for _,i in ipairs(leaps[j]) do
  if b[i]==2*s then local m=take(i);if m then return m end end
 end
 local queen
 for k=1,8 do
  local d=D[k];local i=j+d
  while b[i]==0 do i=i+d end
  local pc=b[i]
  if pc==(k<=4 and 3*s or 4*s) then local m=take(i);if m then return m end
  elseif pc==5*s then queen=take(i) or queen end
 end
 return queen
end
local function search(b,d,a,beta,n,tick,pv,ctx,nullBranch,exclude)
 if not tick() then return nil end
 ctx=ctx or cache()
 if n>0 then
  -- A shorter win already found cannot be displaced by a deeper mate.
  a=math.max(a,n-100000);beta=math.min(beta,99999-n)
  if a>=beta then return a end
 end
 if n==0 then
  b=prepare(b);d=math.min(d,MAX_PLY);ctx.rootScores={}
 end
 ctx.nodes=ctx.nodes+1
 if n>ctx.peak then ctx.peak=n end
 local half=b.half or 0
 if half>=100 and not nullBranch then
  ctx.repeatCount=ctx.repeatCount+1
  if hit(b,king(b),-b.s) and not moves(b,true,true,true).any then return n-100000 end
  return 0
 end
 local alpha,cycle=a,ctx.repeatCount
 local requested=d
 local k,old
 if d>=-2 or not b.prevTake and half>=4 then
  k=fastKey(b)
  if n>0 and (half>=4 or ctx.seen and ctx.seen[k]) and not nullBranch and repetition(ctx,b,n,k) then ctx.repeatCount=cycle+1;return 0 end
  ctx.path[n]=k
  old=not exclude and ctx.tt[k]
  if old and (ctx.pass-old.age>8 or half~=old.half and math.max(half,old.half or 0)+d>=86) then old=nil end
  if old and (d>0 or n>0 and old.age==ctx.pass and not ctx.audit) and not nullBranch and not (n==0 and (ctx.seen or ctx.collect)) and old.depth>=d then
   -- TT mate scores are relative to the stored position, not the old root.
   local v=old.v
   if A(v)>99000 then
    if half~=old.half and math.max(half,old.half or 0)+100000-A(v)>100 then v=nil
    else v=v+(v>0 and -n or n) end
   end
   if v and (old.flag==0 or old.flag==1 and v>=beta or old.flag==-1 and v<=a) then
    ctx.hits=ctx.hits+1
    return v,old.m
   end
  end
 end
 local h=king(b)
 local check=hit(b,h,-b.s)
 if b.phase<1400 and b.white==0 and b.black==0 and dead(b) then return 0 end
 if n>0 and b.phase<=950 and b.white==0 and b.black==0 then
  local v=majorProbe(b,n)
  if v then return v end
 end
 if b.phase==0 and n>0 and half<80 then
  local solved=kpk(b)
  if solved then return solved end
 end
 if n>=MAX_PLY then
  if not moves(b,true,true,check).any then return check and n-100000 or 0 end
  return evaluate(b,ctx)
 end
 local quiet=d<=0 and not check
 if quiet and not ctx.quick and d>=-2 and not nullBranch then
  k=k or fastKey(b)
  local q=ctx.qcache[k%8192]
  if q and q.k==k and q.age==ctx.pass and (half<86 and q.half<86 or half==q.half) and q.d==d and (d~=0 or q.narrow==(beta==a+1 and A(beta)<8000 and n>0)) and q.to==(b.prevTake and b.prevTo or 0) and q.root==(n==1) and (d~=0 or q.near==(n<=6)) and (q.f==0 or q.f>0 and q.v>=beta or q.f<0 and q.v<=a) then
   ctx.hits=ctx.hits+1
   return q.v
  end
 end
 local narrow=beta==a+1 and A(beta)<8000 and not check and n>0
 local static
 if narrow and not ctx.audit and not exclude and d>=1 and b.phase>=850 then
  static=evaluate(b,ctx)
  if d>=2 then static=static+F(ctx.correction[corrIndex(b)] or 0) end
  if d<=5 and static>=beta+62*d and hasEasy(b,b.s,h) then ctx.pruned=ctx.pruned+1;return static end
  -- Null-move test only with non-pawn material and safe beta margins.
  if d>=3 and half<85 and not nullBranch and static>=beta+6 and b.phase>=3000 and hasEasy(b,b.s,h) then
   local strong=false
   for _,i in ipairs(b.units[b.s]) do
    local p=b[i]*b.s
    if p>1 and p<6 then strong=true;break end
   end
   if strong then
    local ep,pt,pk,pp=b.e,b.prevTo,b.prevTake,b.prevPiece
    b.s=-b.s;b.e=0;b.prevTo=nil;b.prevTake=false;b.prevPiece=nil
    ctx.previous[n+1]=nil
    local v=search(b,d-3-F(d/5)-math.min(2,F((static-beta)/185)),-beta,1-beta,n+1,tick,nil,ctx,true)
    b.s=-b.s;b.e=ep;b.prevTo=pt;b.prevTake=pk;b.prevPiece=pp
    if not v then return nil end
    if -v>=beta and A(v)<90000 then
     local verified=beta
     if d>=7 or b.phase<3600 then
      verified=search(b,math.max(1,d-4),beta-1,beta,n,tick,nil,ctx,true)
      if not verified then return nil end
     end
     if verified>=beta then ctx.pruned=ctx.pruned+1;return beta end
    end
   end
  end
 end
 -- Razoring at shallow cut nodes still requires a failed tactical search.
 if static and d<=2 and static+215*d<a and b.phase>2600 and not nullBranch then
  local q=search(b,0,a,beta,n,tick,nil,ctx,false)
  if not q then return nil end
  if q<=a then ctx.pruned=ctx.pruned+1;return q end
 end
 local best,m=-200000,nil
 if quiet then
  -- Cheap stand-pat bound only in extreme material mismatches, never in
  -- check, pawn endings, mate windows or positions with no proven move.
  if narrow and d<0 and b.phase>=2900 and b.base*b.s>beta+540 and hasEasy(b,b.s,h) then
   ctx.pruned=ctx.pruned+1;return beta
  end
  best=evaluate(b,ctx)
  if best>=beta or d<=-7 or (ctx.quick and d<=-2 and not b.prevTake) then
   return anyMove(b,h) and best or 0
  end
  a=math.max(a,best)
 end
 -- Internal iterative deepening at a PV node without a usable hash move.
 if not old and not narrow and n>0 and d>=5 and not check and not nullBranch and not exclude and not ctx.testing and not ctx.seedSearch then
  ctx.seedSearch=true;ctx.iid=ctx.iid+1
  local seed=search(b,d-2,a,beta,n,tick,nil,ctx,false)
  ctx.seedSearch=nil
  if not seed then return nil end
  old=ctx.tt[k]
 end
 -- Verify the hash move against all alternatives before touching this ply's buffer.
 local singular
 if old and old.m and n>0 and n<=6 and d>=6 and b.phase>=1000 and not nullBranch and not ctx.testing and
    old.flag>=0 and old.depth>=d-2 and A(old.v)<8000 and half<80 then
  local bound=old.v-8*d
  ctx.testing=true
  local alt=search(b,F((d-1)/2),bound-1,bound,n,tick,nil,ctx,false,old.m)
  ctx.testing=nil
  if not alt then return nil end
  if alt<bound then singular=old.m;ctx.singular=ctx.singular+1 end
 end
 local lead,leadValue
 if narrow and d>0 and d<=4 and not ctx.audit and not ctx.testing and not exclude and not nullBranch
   and (old and old.m or b.prevTake) then
  lead=Coach.lead(b,h,old)
  if lead then
   ctx.previous[n+1]=lead[1]*100+lead[2]
   apply(b,lead)
   leadValue=search(b,d-1,-beta,-a,n+1,tick,nil,ctx,false)
   undo(b,lead)
   if not leadValue then return nil end
   if -leadValue>=beta then
    ctx.cuts=ctx.cuts+1
    if ctx.repeatCount==cycle and not ctx.quick and (not old or old.depth<=d) then
     local v=-leadValue
     remember(ctx,k,{half=half,depth=d,v=A(v)>99000 and v+(v>0 and n or -n) or v,m={lead[1],lead[2],lead[3]},flag=1})
    end
    return -leadValue,lead
   end
  end
 end
 local pool
 if n>0 then pool=ctx.buffers[n] or {};ctx.buffers[n]=pool end
 -- At the quiet horizon a push to the seventh can threaten promotion.
 local pushes=(d==0 or d==1) and not check and b.phase<=2600 and not narrow and n<=6
 local theirKing=b.s==1 and b.bk or b.wk
 local counterBlow=b.prevTake and n<=2 and d==0
 local wantChecks=quiet and d==0 and (not narrow or ctx.audit or counterBlow) and n<=6 and b.phase>1350 and best+(counterBlow and 600 or 280)>=a
  and (ctx.audit or counterBlow or theirKing>=41 and theirKing<=78 or b[theirKing-10*b.s]~=-b.s)
 local l=moves(b,quiet,false,check,quiet and hasEasy(b,b.s,h),false,quiet and d==0 and n==1,pool,pushes,wantChecks)
 if exclude then
  for i,u in ipairs(l) do
   if u[1]==exclude[1] and u[2]==exclude[2] and u[3]==exclude[3] then table.remove(l,i);break end
  end
  if #l==0 then return a end
 end
 -- Extend forced replies where the defender has no choice. A bounded
 -- extension budget prevents long checks from exhausting the stack.
 if not singular and check and d>=1 and n>0 and n<=6 then
  if #l==1 or n==1 and #l<=2 and d<=4 then d=d+1 end
 end
 if not l.any then return check and n-100000 or 0 end
 if #l==0 then return best end
 if quiet and d<=-2 and b.prevTake then
  local recapture=false
  for _,u in ipairs(l) do if u[2]==b.prevTo or u[3] or A(b[u[2]])>=4 then recapture=true;break end end
  if not recapture and ctx.quick then return best end
 end
 if not check and (d<=-7 or ctx.quick and d<=-5) then return evaluate(b,ctx) end
 local previous=ctx.previous[n]
 local killer,killer2=ctx.kill[n],ctx.kill2[n]
 local hist,cont,contKey=ctx.history,ctx.continuation,ctx.continuationKeys
 local side=b.s
 local hashMove=lead or old and old.m
 local counter=previous and ctx.reply[previous]
 local ref=k and ctx.refute[k%4096]
 if ref and (ref.k~=k or ctx.pass-ref.age>4) then ref=nil end
 for _,u in ipairs(l) do
  local i,j=u[1],u[2]
  local code=i*100+j
  if b[j]~=0 then
   u.w=u.w+(ctx.captures[captureKey(b[i],j,b[j])] or 0)
  end
  if ref and ref.move==code then u.w=u.w+1300 end
  if quiet then
   if b.prevTake and j==b.prevTo then u.w=u.w+1200 end
  else
  if b[j]==0 and not u[3] and b[i]~=6*side then
   u.w=u.w+(pst[b[i]][j]-pst[b[i]][i])*b.s
  end
  if n<=3 and b[j]~=0 and V[A(b[i])]>V[A(b[j])] then
   local ex=exchange(b,u)
   if ex<0 then u.w=u.w-13000+ex end
  end
  if n<=3 and b.s==ctx.bot and ctx.profile and ctx.profile.n>=3 and d>=2 then
   local id=routeKey(b,u)*100+(b.prevPiece or 0)
   local cheap=ctx.tendency[id]
   if not cheap then
    local p=A(b[i]);local t=ctx.profile
    cheap=F(pattern(t)*(120*(t.kind[p] or 0)/math.max(1,t.early)+80*(t.file[j%10] or 0)/math.max(1,t.early)+28*(t.reply[(b.prevPiece or 0)*10+p] or 0)+28*(t.routes[routeKey(b,u)] or 0)))
    ctx.tendency[id]=cheap
   end
   u.w=u.w+math.min(240,cheap)
   if n<=1 and k then
    local t=ctx.profile
    local w=t.weights
    local p=A(b[i])
    local signal=(w[p] or 0)+(w[10+j%10] or 0)+(w[200+p*100+j] or 0)+(w[20+10*(b.prevPiece or 0)+p] or 0)
    if b[j]~=0 then signal=signal+(w[101] or 0)+(w[110+A(b[j])] or 0) end
    if b.prevTake and j==b.prevTo then signal=signal+(w[103] or 0) end
    if center[j]>=5 then signal=signal+(w[107] or 0) end
    if (j-i)*b.s<0 then signal=signal+(w[106] or 0) end
    if direct(b,i,j,p,b.s==1 and b.bk or b.wk) then signal=signal+(w[102] or 0) end
    if t.memory[k] and t.memory[k]==uci(u) then signal=signal+2 end
    u.w=u.w+math.min(1800,math.max(0,signal)*700*Adapt.confidence(t))
   end
  end
  if (n==0 and d==1 and A(b[i])>=2 and A(b[i])<=5 or n==1 and A(b[i])==5) and hit(b,i,-b.s) then
   if not hit(b,j,-b.s) then u.w=u.w+2300+V[A(b[i])] end
  end
  if n==0 and ctx.rank then
   local rank=ctx.rank[uci(u)]
   if rank then u.w=rank+math.min(80,u.w*.002) end
  end
  if n<=1 and A(b[i])==1 and A(j-i)==20 and (i%10==4 or i%10==5) then u.w=u.w+25 end
  if hashMove and not (n==0 and pv) and i==hashMove[1] and j==hashMove[2] and u[3]==hashMove[3] or pv and uci(u)==pv then
   u.w=100000
  elseif u.w<10000 then
   local bonus=hist[side*code] or 0
   if bonus>2800 then bonus=2800 end
   if previous then
    local full=(previous*10000+code)*side
    local slot=full%8192
    if contKey[slot]==full then bonus=bonus+cont[slot] end
   end
   u.w=u.w+(killer==code and 5000 or killer2==code and 4200 or counter==code and 3400 or 0)+bonus
  end
  if d>0 and n<=2 and b[i]*side<=2 and fork(b,side,b[i]*side,j) then u.w=u.w+6500 end
  if d>0 and n<=2 then
   local pc=b[i]*side
   if direct(b,i,j,pc,theirKing) then u.w=u.w+(n==0 and 5200 or 2250)
   elseif n<=1 and aligned[theirKing][i] and step[theirKing][i]~=step[theirKing][j] and revealed(b,theirKing,i,side) then
    u.w=u.w+6000
   elseif n<=1 and Coach.binds(b,i,j,pc,theirKing) then u.w=u.w+950 end
  end
  if previous and previous%100==j and b[j]~=0 then u.w=u.w+175 end
  end
 end
 -- Selection on demand in cut nodes: most need only one or two moves.
 local selective=static and narrow and not nullBranch and not exclude and not ctx.testing and d>=5
  and half<74 and b.phase>=3200 and A(beta)<4000 and #l>=6 and not ctx.audit
 local lazy=#l>4 and narrow and not selective
 if #l>1 and not lazy then table.sort(l,order) end
 -- Both speculative tests are confined to non-PV nodes. Never prune evasions,
 -- promotions, pawn endings, mate windows or near a draw claim.
 if selective then
  local hits=0
  local threshold=beta+165
  local probe=static>=beta-180 and (not old or old.flag~=-1 or old.depth<d-3)
  local multi=d>=7 and static>=beta-40 and (not old or old.flag==1)
  if probe or multi then
   for idx=1,math.min(6,#l) do
    local u=l[idx];local i,j=u[1],u[2]
    local cap=probe and b[j]~=0 and not u[3] and exchange(b,u)>=math.max(40,threshold-static)
    if not u[3] and (cap or multi) then
     ctx.previous[n+1]=100*i+j
     apply(b,u)
     local checking=hit(b,king(b),-b.s)
     local v=200000
     if cap and not checking then
      v=search(b,0,-threshold,1-threshold,n+1,tick,nil,ctx,false)
      if v and -v>=threshold then v=search(b,d-4,-threshold,1-threshold,n+1,tick,nil,ctx,false) end
      if v and -v>=threshold and A(v)<8000 then
       undo(b,u);ctx.prob=ctx.prob+1;return beta
      end
     end
     if v and multi then
      v=search(b,d-4,-beta,1-beta,n+1,tick,nil,ctx,false)
      if v and -v>=beta and A(v)<8000 then hits=hits+1 end
     end
     undo(b,u)
     if not v then return nil end
     if hits>=3 then ctx.multi=ctx.multi+1;return beta end
    end
   end
  end
 end
 local first,second,third=-200000,-200000,-200000
 for idx,u in ipairs(l) do
  if lazy then
   local bestIndex=idx
   for j=idx+1,#l do if l[j].w>u.w then u=l[j];bestIndex=j end end
   l[bestIndex],l[idx]=l[idx],u
  end
  local code=u[1]*100+u[2]
  local skip=not ctx.audit and quiet and d<=0 and b.phase>1800 and not u[3] and b[u[2]]~=0 and best+V[A(b[u[2]])]+180<a
  if quiet and not ctx.audit and not skip and not u[3] and b[u[2]]~=0 then
   local i,j=u[1],u[2]
   if V[A(b[i])]>V[A(b[j])] and (n>1 or d<0) and exchange(b,u)<-110 then skip=true end
  end
  local from,to=u[1],u[2]
  local pc=A(b[from])
  if narrow and d<=3 and static and idx>2 and not u[3] and b[to]==0 and u.w<1600
    and (pc~=1 or (to>=41 and to<=78 and to~=b.e))
    and (static+100*d<=a or idx>3*d and static+22*d<=a or idx>4+2*d*d and static<beta+36*d) then skip=true end
  local enemy=theirKing
  -- A discovered check, castling rook or en-passant file must be tested
  -- after the actual move. Other checks can be ruled out geometrically.
  local test=skip or d>=2 and not check and b[to]==0 and not u[3] and u.w<3300
  local possible=test and (aligned[enemy][from] or pc==6 or pc==1 and to==b.e or direct(b,from,to,pc,enemy))
  if skip and not possible then
   ctx.pruned=ctx.pruned+1
  else
   ctx.previous[n+1]=code
   apply(b,u)
   local v=lead and lead[1]==from and lead[2]==to and lead[3]==u[3] and leadValue or nil
   local givesCheck=possible and hit(b,enemy,-b.s)
   if skip and not givesCheck then
    ctx.pruned=ctx.pruned+1
    undo(b,u)
   else
   local ext=singular and singular[1]==from and singular[2]==to and singular[3]==u[3] and 1 or 0
   if pushes and pc==1 and u.y==0 and not u[3] and to~=u.ep
      and (u.x==1 and to>=81 or u.x==-1 and to<=38) then ext=2-d end
   local reduce=not v and not ctx.audit and ext==0 and (d>=3 or d==2 and narrow and idx>6) and idx>(n==0 and 5 or narrow and 2 or 4)
    and not check and u.y==0 and not u[3] and u.w<3200 and not givesCheck
    and (pc~=1 or to~=u.ep and to>=41 and to<=78 and (idx>5 or narrow))
   if reduce and n<=1 and pc>=2 and pc<=5 and u.w>850 then reduce=false end
   if reduce then
    ctx.reduced=ctx.reduced+1
    local cut=math.min(d>2 and d-1 or d,2+(narrow and idx>=7 and d>=4 and 1 or 0)+(idx>=13 and d>=5 and 1 or 0)+(idx>=18 and d>=6 and 1 or 0))
    if (n==0 and idx<8) or (d<=3 and idx<=5) or u.w>1050 or (ctx.history[-b.s*code] or 0)>350 or (ctx.profile and ctx.bot and b.s==-ctx.bot and ctx.profile.n>=3 and u.w>300 and ctx.profile.checks/math.max(1,ctx.profile.early)>.18) then cut=math.max(1,cut-1) end
    local quality=ctx.history[-b.s*code] or 0
    if narrow and quality< -250 and idx>=8 and d>=4 then cut=math.min(d-1,cut+1) end
    if quality>800 or (ref and ref.move==code) then cut=math.max(1,cut-1) end
    v=search(b,d-cut,-a-1,-a,n+1,tick,nil,ctx,nullBranch)
    if not v then undo(b,u);return nil end
    if -v>a then v=nil end
   end
   local oldAlpha=a
   if n==0 and d==1 and ctx.collect and not ctx.fastRoot then
    -- Only a score above the current third move can enter the shortlist.
    oldAlpha=third
    v=search(b,0,-200000,-third,1,tick,nil,ctx)
    if not v then undo(b,u);return nil end
    local x=-v
    if x>first then first,second,third=x,first,second
    elseif x>second then second,third=x,second
    elseif x>third then third=x end
   end
   if not v and idx>1 and d>=1 and beta>a+1 then
    v=search(b,d-1+ext,-a-1,-a,n+1,tick,nil,ctx,nullBranch)
    if not v then undo(b,u);return nil end
    if -v>a and -v<beta then v=search(b,d-1+ext,-beta,-a,n+1,tick,nil,ctx,nullBranch) end
   elseif not v then v=search(b,d-1+ext,-beta,-a,n+1,tick,nil,ctx,nullBranch) end
   undo(b,u)
   if not v then return nil end
   if n==0 then
    ctx.rootScores[#ctx.rootScores+1]={m=u,v=-v,flag=-v<=oldAlpha and -1 or -v>=beta and 1 or 0}
   end
   if -v>best then best,m=-v,u end
   a=math.max(a,best)
   if best>=99999-n then break end
   if a>=beta then
    ctx.cuts=ctx.cuts+1
    if k and d>=2 and not nullBranch and not exclude then
     ctx.refute[k%4096]={k=k,age=ctx.pass,move=code}
    end
    if d>0 and u.y~=0 then
     local id=captureKey(u.x,u[2],u.y)
     local prev=ctx.captures[id] or 0
     local reward=math.min(175,6*d*d+8)
     ctx.captures[id]=prev+reward*(1-prev/850)
     for j=1,idx-1 do
      local q=l[j]
      if q.y and q.y~=0 then
       local qid=captureKey(q.x,q[2],q.y)
       local bad=ctx.captures[qid] or 0
       ctx.captures[qid]=bad-reward*.4*(1+bad/650)
      end
     end
    end
    if d>0 and u.y==0 and not u[3] then
     if ctx.kill[n]~=code then ctx.kill2[n]=ctx.kill[n];ctx.kill[n]=code end
     if previous then ctx.reply[previous]=code end
     local id=b.s*code
     local value=ctx.history[id] or 0
     local reward=math.min(400,4*d*d+6)
     ctx.history[id]=value+reward*(1-value/3000)
     for t=1,idx-1 do
      local q=l[t]
      if q.y==0 and not q[3] then
       local key=b.s*(100*q[1]+q[2])
       local prev=ctx.history[key] or 0
       ctx.history[key]=prev-reward*.4*(1+prev/1800)
      end
     end
     if previous then
      local ci=(previous*10000+code)*b.s
      local slot=ci%8192
      local cv=ctx.continuationKeys[slot]==ci and ctx.continuation[slot] or 0
      ctx.continuationKeys[slot]=ci
      ctx.continuation[slot]=cv+math.min(100,d*d)*(1-cv/800)
     end
    end
    break
   end
  end
  end
 end
 if static and d>=2 and m and m.y==0 and not m[3] and not nullBranch and not exclude
   and A(best)<3000 and ctx.repeatCount==cycle and ((best>=beta and best>static) or (best<=alpha and best<static)) then
  local ci=corrIndex(b)
  ctx.correction[ci]=math.max(-36,math.min(36,(ctx.correction[ci] or 0)*.96+math.max(-120,math.min(120,best-static))*.05))
 end
 if k and quiet and not ctx.quick and not nullBranch and A(best)<99000 and ctx.repeatCount==cycle then
  local slot=k%8192
  local row=ctx.qcache[slot] or {}
  row.age=ctx.pass
  row.half,row.k,row.v,row.d,row.narrow=half,k,best,d,narrow
  row.near=n<=6
  row.to,row.root,row.f=b.prevTake and b.prevTo or 0,n==1,best<=alpha and -1 or best>=beta and 1 or 0
  ctx.qcache[slot]=row
 end
 if k and not exclude and d>0 and not ctx.quick and not nullBranch and m and ctx.repeatCount==cycle and (not old or old.depth<=requested) then
  local stored=best
  if A(best)>99000 then stored=best+(best>0 and n or -n) end
  remember(ctx,k,{half=half,depth=requested,v=stored,m={m[1],m[2],m[3]},flag=best<=alpha and -1 or best>=beta and 1 or 0})
 end
 return best,m
end
local piece={P=1,N=2,B=3,R=4,Q=5,K=6}
local function square(s)
 if not s or not s:match("^[a-h][1-8]$") then return nil end
 return (tonumber(s:sub(2))+1)*10+s:byte()-96
end
local function fen(t)
 if type(t)~="string" or #t>200 then return end
 local rows,side,rights,ep,rest=t:match("^%s*([%a1-8/]+)%s+([wb])%s+([KQkq%-]+)%s+(%S+)%s*(.-)%s*$")
 if not rows or rows:find("%d%d") then return end
 local half,full="",""
 if rest~="" then
  half,full=rest:match("^(%d+)%s+(%d+)$")
  if not half then return end
 end
 if not rows or rows:find("//",1,true) or rows:sub(1,1)=="/" or rows:sub(-1)=="/" then return end
 if (half=="")~=(full=="") or full~="" and (tonumber(full)<1 or tonumber(full)>1000000 or tonumber(half)>1000000) then return end
 if rights~="-" and (rights:find("-",1,true) or #rights>4 or rights:find("(.).*%1")) then return end
 local b={s=side=="w" and 1 or -1,e=0,half=tonumber(half) or 0}
 local r,wk,bk=9,0,0
 if full~="" then b.ply=2*(tonumber(full)-1)+(side=="b" and 1 or 0) end
 for row in rows:gmatch("[^/]+") do
  local f=1
  for c in row:gmatch(".") do
   local p=piece[c:upper()]
   if p then
    if p==1 and (r==9 or r==2) then return end
    b[10*r+f]=c==c:upper() and p or -p
    if c=="K" then wk=wk+1;b.wk=10*r+f elseif c=="k" then bk=bk+1;b.bk=10*r+f end
    f=f+1
   elseif tonumber(c) then
    for _=1,tonumber(c) do b[10*r+f]=0;f=f+1 end
   else return end
  end
  if f~=9 then return end
  r=r-1
 end
 if r~=1 or wk~=1 or bk~=1 then return end
 for i,c in pairs({[21]="Q",[28]="K",[91]="q",[98]="k"}) do
  if not rights:find(c,1,true) then b[-i]=true
  else
   local side=i<30 and 1 or -1
   if b[i]~=4*side or b[side==1 and 25 or 95]~=6*side then return end
  end
 end
 if ep~="-" then
  b.e=square(ep)
  if not b.e or F(b.e/10)~=(b.s==1 and 7 or 4) or b[b.e]~=0 or b[b.e-b.s*10]~=-b.s or b[b.e+b.s*10]~=0 then return end
 end
 for _,i in ipairs(S) do if b[i]==-6*b.s and hit(b,i,b.s) then return end end
 return b
end
local function clean(t)
 return (t:gsub("<.->",""):gsub(" "," "):gsub(" "," "):gsub("​",""):gsub("️","")
  :gsub("♘","N"):gsub("♞","N"):gsub("♗","B"):gsub("♝","B")
  :gsub("♖","R"):gsub("♜","R"):gsub("♕","Q"):gsub("♛","Q")
  :gsub("♔","K"):gsub("♚","K"):gsub("♙",""):gsub("♟",""):gsub("0%-0","O-O"):gsub("O%-O%-0","O-O-O"):gsub("[+#!?]",""):gsub("–","-"):gsub("×","x"))
end
local function notation(b,t)
 t=clean(t)
 local castle=t=="O-O" or t=="O-O-O"
 local direct=t:match("^[a-h][1-8][a-h][1-8][qrbn]?$")
 if direct then
  local x,y=square(t:sub(1,2)),square(t:sub(3,4))
  local promote=piece[t:sub(5):upper()]
  for _,u in ipairs(moves(b,false,false,nil,nil,nil,nil,nil,nil,nil,x)) do
   if u[1]==x and u[2]==y and u[3]==promote then return u end
  end
  return
 end
 local p,file,rank,capture,dest,prom=t:match("^([KQRBN]?)([a-h]?)([1-8]?)(x?)([a-h][1-8])=?([QRBN]?)$")
 if not p and not castle then return end
 local found
 for _,m in ipairs(moves(b)) do
  local i,j=m[1],m[2]
  local yes=false
  if castle then yes=b[i]==6*b.s and j-i==(t=="O-O" and 2 or -2)
  else
   local takes=b[j]~=0 or (b[i]==b.s and j==b.e)
   yes=A(b[i])==(piece[p] or 1) and square(dest)==j and piece[prom]==m[3]
    and (file=="" or i%10==file:byte()-96) and (rank=="" or F(i/10)==tonumber(rank)+1)
    and (capture=="x")==takes
  end
  if yes then if found then return end;found=m end
 end
 return found
end
-- First listed continuation wins. Replayed and checked against legal moves.
-- Fixed-width UCI lines validated at build time. Share common prefixes on load.
local lines={
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8",
 "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3",
 "e2e4e7e5g1f3d7d6d2d4e5d4f3d4g8f6b1c3f8e7",
 "e2e4e7e5g1f3b8c6d2d4e5d4f3d4f8c5c1e3d8f6",
 "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6",
 "e2e4e7e5f1c4g8f6d2d3f8c5g1f3b8c6",
 "e2e4e7e5b1c3g8f6f1c4b8c6d2d3",
 "e2e4e7e5f2f4e5f4g1f3g7g5h2h4g5g4f3e5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8",
 "e2e4c7c5c2c3g8f6e4e5f6d5d2d4c5d4g1f3",
 "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7",
 "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3d8b6",
 "e2e4e7e6d2d4d7d5e4d5e6d5f1d3g8f6",
 "e2e4c7c6d2d4d7d5e4e5c8f5g1f3e7e6f1e2c6c5",
 "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6",
 "e2e4d7d6d2d4g8f6b1c3g7g6g1f3f8g7f1e2e8g8",
 "e2e4g7g6d2d4f8g7b1c3d7d6g1f3",
 "e2e4g8f6e4e5f6d5d2d4d7d6g1f3",
 "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3",
 "d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5",
 "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5",
 "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2",
 "d2d4d7d5g1f3g8f6c2c4e7e6b1c3f8e7",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5",
 "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5",
 "d2d4g8f6c2c4g7g6b1c3d7d5c4d5f6d5e2e4d5c3b2c3f8g7",
 "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6",
 "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1",
 "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5",
 "c2c4c7c5g1f3b8c6b1c3g8f6g2g3g7g6",
 "g1f3d7d5g2g3g8f6f1g2e7e6e1g1f8e7",
 "g1f3g8f6c2c4g7g6b1c3f8g7e2e4d7d6",
 "b2b3e7e5c1b2b8c6e2e3g8f6",
 "f2f4d7d5g1f3g8f6e2e3g7g6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4d1d4d8d4f3d4",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5a4b3d7d5d4e5c8e6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5e4d5f6d5f3e5c6e5e1e5c7c6",
 "e2e4e7e5g1f3b8c6f1b5f7f5b1c3f5e4c3e4d7d5f3e5d5e4e5c6d8g5",
 "e2e4e7e5g1f3b8c6f1b5f8c5c2c3g8f6e1g1e8g8d2d4c5b6",
 "e2e4e7e5g1f3b8c6f1b5d7d6d2d4c8d7b1c3g8f6e1g1f8e7",
 "e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4e5d4e1g1d7d6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4c1d2b4d2b1d2d7d5",
 "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d4e5d4e1g1f6e4f1e1d7d5c4d5d8d5b1c3",
 "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8d2d3d7d6c1g5",
 "e2e4e7e5g1f3b8c6b1c3g8f6d2d4e5d4f3d4f8b4d4c6b7c6f1d3d7d5",
 "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5d8e7d1e2f6d5",
 "e2e4e7e5g1f3b8c6d2d4e5d4c2c3d7d5e4d5d8d5c3d4f8b4b1c3",
 "e2e4e7e5g1f3g8f6d2d4f6e4f1d3d7d5f3e5b8d7e1g1f8d6",
 "e2e4e7e5g1f3d7d6d2d4g8f6b1c3b8d7f1c4f8e7e1g1e8g8",
 "e2e4e7e5g1f3f7f5f3e5d8f6d2d4d7d6e5c4f5e4b1c3",
 "e2e4e7e5g1f3f7f6f3e5f6e5d1h5e8e7h5e5e7f7f1c4d7d5c4d5",
 "e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7",
 "e2e4e7e5d1f3b8c6f1c4g8f6d2d3c6d4f3d1d7d5",
 "e2e4e7e5f1c4f8c5d1h5d8e7g1f3b8c6e1g1g8f6",
 "e2e4e7e5b1c3b8c6f2f4e5f4g1f3g7g5d2d4g5g4c1f4",
 "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4d1f3b8c6",
 "e2e4e7e5f2f4d7d5e4d5e5e4d2d3g8f6d3e4f6e4g1f3",
 "e2e4e7e5d2d4e5d4d1d4b8c6d4e3g8f6b1c3f8b4c1d2e8g8",
 "e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7f1e1e7e5b5c6d7c6",
 "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7e1g1b8c6c2c3g8f6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6f1e2f8e7e1g1e8g8f2f4b8c6",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3e8g8",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6f1d3f8c5d4b3c5e7",
 "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6f2f4e7e6",
 "e2e4c7c5b1c3d7d6f2f4g7g6g1f3f8g7f1c4b8c6d2d3",
 "e2e4c7c5d2d4c5d4c2c3d4c3b1c3b8c6g1f3d7d6f1c4e7e6",
 "e2e4c7c5c2c3d7d5e4d5d8d5d2d4g8f6g1f3c8g4f1e2",
 "e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c2c4b8c6c1e3",
 "e2e4e7e6d2d4d7d5b1d2c7c5e4d5e6d5g1f3b8c6f1b5f8d6",
 "e2e4e7e6d2d4d7d5b1c3g8f6c1g5f8e7e4e5f6d7g5e7d8e7f2f4",
 "e2e4e7e6d2d4d7d5b1c3d5e4c3e4b8d7g1f3g8f6e4f6d7f6",
 "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3e7e6g1f3f8b4",
 "e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4",
 "e2e4c7c6d2d4d7d5e4e5c6c5d4c5e7e6c1e3b8d7f1b5",
 "e2e4d7d5e4d5g8f6d2d4f6d5g1f3g7g6f1e2f8g7e1g1",
 "e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6f3e5",
 "e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1d3b8a6",
 "e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6e5d6c7d6b1c3",
 "e2e4b8c6d2d4d7d5e4e5c8f5c2c3e7e6f1d3f5d3d1d3",
 "e2e4b7b6d2d4c8b7f1d3e7e6g1f3g8f6d1e2",
 "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8f1d3",
 "d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1c2a7a6",
 "d2d4d7d5c2c4c7c6g1f3g8f6b1c3e7e6e2e3b8d7f1d3d5c4d3c4b7b5",
 "d2d4d7d5c2c4c7c6c4d5c6d5b1c3g8f6c1f4b8c6e2e3c8f5",
 "d2d4d7d5c2c4d5c4e2e4e7e5g1f3e5d4f1c4b8c6e1g1",
 "d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3c8e6f1g2",
 "d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6c2c3d8b6d1b3",
 "d2d4g8f6g1f3g7g6c1f4f8g7e2e3e8g8f1e2d7d6e1g1",
 "d2d4g8f6c1g5f6e4g5f4c7c5d4d5d8b6f4c1e7e6",
 "d2d4g8f6c2c4e7e6g1f3b7b6g2g3c8a6b2b3f8b4c1d2b4e7",
 "d2d4g8f6c2c4e7e6g1f3f8b4c1d2d8e7g2g3b8c6f1g2",
 "d2d4g8f6c2c4e7e6b1c3f8b4d1c2e8g8a2a3b4c3c2c3b7b6",
 "d2d4g8f6c2c4e7e6b1c3f8b4f2f3d7d5a2a3b4c3b2c3e8g8",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6f2f3e8g8c1e3e7e5d4d5",
 "d2d4g8f6c2c4g7g6g1f3f8g7g2g3e8g8f1g2d7d6e1g1b8d7",
 "d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5a6c8a6b1c3d7d6",
 "d2d4g8f6c2c4e7e5d4e5f6g4c1f4b8c6g1f3f8b4b1d2",
 "d2d4e7e6c2c4d7d5b1c3c7c5c4d5e6d5g1f3b8c6g2g3",
 "d2d4c7c5d4d5g8f6b1c3d7d6e2e4g7g6g1f3f8g7",
 "d2d4d7d6e2e4g8f6b1c3e7e5g1f3b8d7f1c4f8e7",
 "c2c4g8f6b1c3e7e5g1f3b8c6g2g3f8b4f1g2e8g8",
 "c2c4e7e6b1c3d7d5d2d4g8f6g1f3f8e7c1g5e8g8",
 "c2c4c7c6d2d4d7d5g1f3g8f6e2e3c8f5b1c3e7e6",
 "g1f3d7d5c2c4d5d4g2g3b8c6f1g2e7e5d2d3g8f6",
 "g1f3c7c5c2c4b8c6b1c3g8f6g2g3d7d5c4d5f6d5",
 "g2g3d7d5f1g2e7e5d2d3b8c6g1f3g8f6e1g1f8e7",
 "b2b4e7e5c1b2f8b4b2e5g8f6g1f3e8g8",
 "f2f4e7e5f4e5d7d6e5d6f8d6g1f3g7g5d2d4",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5e4d5f6d5f3e5c6e5e1e5c7c6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3b7b5a4b3f8c5c2c3d7d6e1g1e8g8",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4d1d4d8d4f3d4",
 "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6b5c6d7c6d4e5d6f5d1d8e8d8",
 "e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5c2c3e8g8e1g1d7d6f1e1",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4b5f6e4c3d4c5b6",
 "e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4d7d6e1g1a5b6",
 "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4",
 "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8d2d3d7d6c1g5b4c3b2c3d8e7",
 "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5d8e7d1e2f6d5c2c4c8a6",
 "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8e7e1g1b8c6c2c4c6b4",
 "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4g1f3f8e7d2d4e8g8",
 "e2e4e7e5g1f3f7f5f3e5d8f6d2d4d7d6e5c4f5e4b1c3",
 "e2e4e7e5f1c4b8c6d1h5g7g6h5f3g8f6g1e2f8g7d2d3e8g8",
 "e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7d2d3d7d6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7e1c1b8d7",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2b7b5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8d1d2b8c6f1c4c8d7e1c1",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5c3d5f8e7",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3e8g8f1e2",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7c1e3a7a6d1d2g8f6e1c1f8b4",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6f1d3f8c5d4b3c5a7d1e2b8c6",
 "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3f8g7h2h3g8f6b1c3e8g8",
 "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7e1g1b8c6c2c3g8f6f1e1",
 "e2e4c7c5c2c3d7d5e4d5d8d5d2d4g8f6g1f3c8g4f1e2e7e6",
 "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6f2f4e7e6g1f3g8e7",
 "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8c7g4g7h8g8",
 "e2e4e7e6d2d4d7d5b1c3g8f6c1g5f8e7e4e5f6d7g5e7d8e7f2f4e8g8g1f3c7c5",
 "e2e4e7e6d2d4d7d5b1d2c7c5e4d5d8d5g1f3c5d4f1c4d5d6e1g1g8f6",
 "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3d8b6a2a3g8h6b2b4c5d4",
 "e2e4c7c6d2d4d7d5e4e5c8f5g1f3e7e6f1e2c6c5e1g1b8c6c1e3c5d4",
 "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6h2h4h7h6g1f3b8d7h4h5g6h7f1d3h7d3",
 "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3e7e6g1f3f8b4c4d5f6d5",
 "e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1d3b8a6e1g1c7c5",
 "e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6f1c4c8f5",
 "e2e4g8f6e4e5f6d5d2d4d7d6g1f3c8g4f1e2e7e6e1g1f8e7",
 "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1c7c6f1d3d5c4d3c4f6d5",
 "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8f1d3b8d7d1c2f8e8",
 "d2d4d7d5c2c4c7c6g1f3g8f6b1c3e7e6e2e3b8d7f1d3d5c4d3c4b7b5c4d3a7a6",
 "d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5e2e3e7e6f1c4f8b4e1g1e8g8",
 "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1a7a6d1e2b7b5",
 "d2d4d7d5c1f4c7c5e2e3b8c6c2c3d8b6d1b3c5c4b3c2c8f5c2c1",
 "d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8e7f1g2e8g8e1g1d5c4d1c2a7a6a2a4c8d7",
 "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5g1f3c7c5e1g1b8c6a2a3b4c3b2c3",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8c6d4d5c6e7f3e1f6d7",
 "d2d4g8f6c2c4g7g6b1c3d7d5c4d5f6d5e2e4d5c3b2c3f8g7f1c4c7c5g1e2b8c6",
 "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6g1f3f8g7f1e2e8g8",
 "d2d4g8f6g1f3g7g6c1f4f8g7e2e3d7d6h2h3e8g8f1e2c7c5e1g1b8c6",
 "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1e8g8c2c4d7d6b1c3d8e8",
 "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2d5b6e1g1f8e7",
 "c2c4c7c5b1c3g8f6g1f3b8c6g2g3g7g6f1g2f8g7e1g1e8g8d2d4c5d4f3d4",
 "g1f3g8f6c2c4e7e6g2g3d7d5f1g2f8e7e1g1e8g8d2d4d5c4",
 "g1f3d7d5g2g3g8f6f1g2c7c6e1g1c8f5d2d3e7e6b1d2f8e7",
 "b2b3d7d5c1b2g8f6e2e3c8f5g1f3e7e6c2c4c7c6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3f8c5d2d3d7d6e1g1e8g8",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3d7d6f3g5c8e6g5e6f7e6b3e6c6d4",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8c5c2c3b7b5a4c2d7d5e4d5d8d5",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1b7b5a4b3c8b7d2d3f8c5a2a4d7d6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6c4b3c5a7h2h3h7h6b1d2f8e8",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4b5f6e4c3d4c5b6b1c3e8g8",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5e5f6d5c4f6g7h8g8c3d4c5b4b1c3g8g7e1g1c8h3",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4c1d2b4d2b1d2d7d5e4d5f6d5",
 "e2e4e7e5g1f3b8c6f1c4f8c5d2d3d7d6c2c3g8f6e1g1e8g8f1e1a7a6",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d4e5d4e4e5d7d5c4b5f6e4f3d4c8d7",
 "e2e4e7e5g1f3b8c6b1c3g8f6d2d4e5d4f3d4f8b4d4c6b7c6f1d3d7d5",
 "e2e4e7e5g1f3g8f6d2d4f6e4f1d3d7d5f3e5b8d7e1g1d7e5d4e5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e5f1b5c8d7b5d7d8d7d4f5d6d5c1g5d5d4",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e5d4e2f8e7c1g5e8g8g5f6e7f6c3d5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3b8c6c1g5e7e6d1d2a7a6e1c1c8d7",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f1e2e7e5d4b3f8e7e1g1e8g8c1e3c8e6",
 "e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c2c4b8c6c1e3g8f6b1c3e8g8",
 "e2e4e7e6d2d4d7d5e4d5e6d5f1d3f8d6g1f3g8f6e1g1e8g8c1g5c7c6",
 "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4e8g8f1d3b8c6",
 "e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4d1b3d8d7",
 "e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g2g4f5g6g1e2c6c5h2h4h7h5",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8f5c1d2e7e6",
 "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5h4b7b6c4d5f6d5",
 "d2d4d7d5c2c4e7e6b1c3g8f6g1f3f8e7c1f4e8g8e2e3c7c5d4c5e7c5",
 "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2e7e6g1f3f8d6f4g3e8g8",
 "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8g1f3d7d5f1d3c7c5e1g1d5c4d3c4",
 "d2d4g8f6c2c4e7e6b1c3f8b4d1c2d7d5c4d5e6d5c1g5h7h6g5h4c7c5",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8a6f1e1c7c6",
 "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2c8e6e1g1f8e7d2d4e5d4f3d4",
 "c2c4e7e5b1c3g8f6g2g3d7d5c4d5f6d5f1g2d5b6g1f3b8c6e1g1f8e7",
 "g1f3d7d5g2g3g8f6f1g2e7e6e1g1f8e7d2d4e8g8c2c4d5c4d1c2a7a6",
 "g1f3g8f6g2g3d7d5f1g2g7g6e1g1f8g7d2d3e8g8b1d2c7c5e2e4b8c6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6c4b3c5a7b1d2h7h6d2f1f8e8f1g3c8e6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6b1d2c5a7c4b3h7h6d2f1f8e8f1g3",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8f1e1a7a5b1d2c8e6c4b5d8b8",
 "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4f3e5f8d6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8h2h3c6a5b3c2c7c5d2d4d8c7",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8d2d4c8g4c1e3e5d4c3d4",
 "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6b5c6d7c6d4e5d6f5d1d8e8d8b1c3d8e8",
 "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7f1d3d5c4d3c4c7c5e1g1a7a6d1e2b7b5",
 "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1c7c6f1d3d5c4d3c4f6d5g5e7d8e7e1g1d5c3c1c3e6e5",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8c6d4d5c6e7f3e1f6d7c1e3f7f5f2f3f5f4",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4e5d6e5d1d8f8d8c1g5d8e8c3d5f6d5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2b7b5e1c1f8e7c1b1e8g8",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2f8e7e1c1e8g8g2g4b7b5g4g5f6h5",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7e1c1b8d7f1d3",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8d1d2b8c6f1c4c8d7e1c1a8c8",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5c3d5f8e7",
 "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8c7g4g7h8g8g7h7c5d4",
 "e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4d1b3d8d7b1d2e7e6g1f3f8d6",
 "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5g1f3c7c5e1g1b8c6a2a3b4c3b2c3d5c4d3c4d8c7",
 "e2e4e7e5g1f3b8c6f1c4c6d4f3d4e5d4e1g1d7d6c2c3d4c3b1c3g8f6d2d4f8e7",
 "d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6a2a3g8e7b2b4e7g6c1b2g6e5f3e5c6e5d1d4",
}
local punish={
 "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5f6d5g5f7e8f7d1f3f7e6b1c3c6b4e1g1c7c6d2d4",
 "e2e4e7e5g1f3g8f6f3e5f6e4d1e2d8e7e2e4d7d6d2d4d6e5d4e5b8c6b1c3",
 "e2e4e7e5g1f3d7d6f1c4c8g4b1c3g7g6f3e5g4d1c4f7e8e7c3d5",
}
local transposed={
 "e2e4b8c6g1f3e7e5",
 "e2e4e7e5f1b5b8c6g1f3",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1d7d6a4b3b7b5",
 "e2e4e7e5g1f3b8c6c2c3f8c5f1c4",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3d7d6d2d3g8f6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3e8g8e1g1d7d6",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6f1e1e8g8",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1e8g8c2c3d7d6",
 "e2e4d7d6g1f3e7e5",
 "e2e4e7e5d2d4d7d6g1f3",
 "e2e4e7e5d2d4b8c6g1f3",
 "e2e4e7e5f1c4f8c5d2d3g8f6",
 "e2e4e7e5f1c4g8f6d2d3b8c6g1f3f8c5",
 "b1c3e7e5e2e4",
 "e2e4g8f6b1c3e7e5",
 "e2e4e7e5b1c3b8c6f1c4g8f6",
 "e2e4e7e5f2f4e5f4h2h4g7g5g1f3",
 "e2e4c7c5d2d4d7d6g1f3",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4a7a6b1c3g8f6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6d4b3e7e5c1e3",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3d7d6d4b5e7e5",
 "e2e4e7e6g1f3c7c5",
 "e2e4c7c5d2d4e7e6g1f3",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4d8c7b1c3b8c6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g7g6b1c3g8f6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6f2f3f8g7c1e3",
 "c2c3c7c5e2e4",
 "e2e4e7e6b1c3d7d5d2d4",
 "e2e4e7e6e4e5d7d5d2d4",
 "e2e4e7e6d2d4d7d5e4e5c7c5g1f3b8c6c2c3",
 "e2e4e7e6d2d4d7d5e4e5c7c5c2c3d8b6g1f3b8c6",
 "d2d4c7c6e2e4",
 "e2e4c7c6e4e5d7d5d2d4",
 "e2e4c7c6d2d4d7d5e4e5c8f5f1e2e7e6g1f3",
 "e2e4c7c6b1c3d7d5d2d4",
 "e2e4d7d5e4d5d8d5b1c3d5a5g1f3g8f6d2d4",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4c7c6g1f3g8f6",
 "e2e4d7d6b1c3g8f6d2d4",
 "e2e4d7d6d2d4g7g6b1c3g8f6",
 "e2e4d7d6d2d4g8f6b1c3g7g6f1e2f8g7g1f3",
 "d2d4g7g6e2e4",
 "e2e4g7g6b1c3f8g7d2d4",
 "e2e4g8f6e4e5f6d5g1f3d7d6d2d4",
 "d2d4g8f6c1f4d7d5",
 "d2d4g7g6c2c4g8f6",
 "d2d4g8f6c2c4g7g6b1c3d7d6e2e4f8g7",
 "d2d4g8f6c2c4g7g6b1c3f8g7g1f3d7d6e2e4",
 "d2d4g8f6c2c4c7c5b1c3e7e6d4d5",
 "g2g3f7f5d2d4",
 "d2d4f7f5g2g3g7g6f1g2g8f6",
 "d2d4f7f5g2g3g8f6g1f3g7g6f1g2",
 "c2c4e7e5b1c3b8c6g1f3g8f6",
 "c2c4e7e5b1c3g8f6g2g3b8c6g1f3",
 "c2c4c7c5b1c3b8c6g1f3",
 "c2c4c7c5g1f3g8f6b1c3b8c6",
 "c2c4c7c5g1f3b8c6g2g3g8f6b1c3",
 "c2c4c7c5g1f3b8c6b1c3g7g6g2g3g8f6",
 "g1f3d7d5g2g3e7e6f1g2g8f6",
 "g1f3g7g6c2c4g8f6",
 "b2b3b8c6c1b2e7e5",
 "b2b3e7e5e2e3b8c6c1b2",
 "f2f4g8f6g1f3d7d5",
 "f2f4d7d5e2e3g8f6g1f3",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1e8g8a4b3b7b5",
 "e2e4e7e5g1f3b8c6d2d4d7d6f1b5",
 "e2e4e7e5g1f3b8c6f1b5d7d6b1c3c8d7d2d4",
 "e2e4e7e5g1f3b8c6f1b5d7d6d2d4c8d7e1g1g8f6b1c3",
 "e2e4e7e5g1f3b8c6b1c3f8b4f1b5g8f6",
 "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4d2d3e8g8e1g1",
 "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1d7d6d2d3e8g8",
 "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6d1e2d8e7e4e5",
 "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5f6d5d1e2d8e7",
 "e2e4f7f6g1f3e7e5",
 "e2e4b8c6d1h5e7e5",
 "e2e4e7e5d1h5b8c6h5f3g7g6f1c4",
 "e2e4b8c6d1f3e7e5",
 "e2e4e7e5d1f3g8f6f1c4b8c6",
 "e2e4b8c6b1c3e7e5",
 "e2e4e7e5b1c3b8c6f2f4e5f4d2d4g7g5g1f3",
 "e2e4e7e5d2d4e5d4d1d4g8f6d4e3b8c6",
 "e2e4e7e5d2d4e5d4d1d4b8c6d4e3g8f6c1d2f8b4b1c3",
 "e2e4c7c5f1b5b8c6g1f3",
 "e2e4c7c5g1f3g7g6f1b5b8c6",
 "e2e4c7c5g1f3b8c6f1b5g7g6e1g1e7e5f1e1f8g7",
 "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7c2c3b8c6e1g1",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6c1g5a7a6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4e7e6b1c3g8f6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6f1e2f8e7f2f4e8g8e1g1",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3f8g7c2c4",
 "b1c3c7c5e2e4",
 "e2e4c7c5g2g3b8c6b1c3",
 "e2e4c7c5b1c3g7g6g2g3b8c6",
 "e2e4c7c5b1c3b8c6g2g3g7g6d2d3f8g7f1g2",
 "e2e4c7c5b1c3b8c6g2g3g7g6f1g2d7d6d2d3f8g7",
 "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7f2f4d7d6d2d3",
 "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3e7e6f2f4d7d6",
 "e2e4c7c5f2f4d7d6b1c3",
 "e2e4c7c5b1c3g7g6f2f4d7d6",
 "e2e4c7c5b1c3d7d6f2f4g7g6f1c4f8g7g1f3",
 "e2e4c7c5b1c3d7d6f2f4g7g6g1f3b8c6f1c4f8g7",
 "e2e4c7c5d2d4c5d4c2c3d4c3b1c3d7d6g1f3b8c6",
 "e2e4c7c5d2d4c5d4c2c3d4c3b1c3b8c6f1c4d7d6g1f3",
 "e2e4c7c5c2c3d7d5e4d5d8d5g1f3g8f6d2d4",
 "e2e4g7g6g1f3c7c5",
 "e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c1e3b8c6c2c4",
 "e2e4e7e6d2d4g8f6b1c3d7d5",
 "e2e4c7c6d2d4d7d5e4d5c6d5c2c4e7e6b1c3g8f6",
 "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3e7e6b1c3",
 "e2e4c7c6d2d4d7d5e4d5c6d5c2c3b8c6f1d3",
 "e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6c2c3b8c6",
 "e2e4d7d5e4d5g8f6d2d4f6d5f1e2g7g6g1f3",
 "e2e4d7d5e4d5d8d5d2d4d5d6b1c3",
 "e2e4d7d5e4d5d8d5b1c3d5d6g1f3g8f6d2d4",
 "e2e4d7d5e4d5d8d5b1c3d5d6d2d4c7c6g1f3g8f6",
 "e2e4g8f6e4e5f6d5d2d4d5b6c2c4d7d6",
 "d2d4b8c6e2e4",
 "d2d4b7b6e2e4",
 "e2e4b7b6d2d4e7e6f1d3c8b7",
 "d2d4d7d5c2c4c7c6g1f3g8f6b1c3b8d7e2e3e7e6",
 "d2d4d7d5c2c4c7c6c4d5c6d5c1f4g8f6b1c3",
 "d2d4d7d5c2c4c7c6c4d5c6d5b1c3b8c6c1f4g8f6",
 "d2d4d7d5c2c4e7e5d4e5d5d4g2g3b8c6g1f3",
 "d2d4g7g6g1f3g8f6",
 "d2d4g8f6c1f4g7g6g1f3",
 "d2d4g8f6g1f3g7g6c1f4f8g7e2e3d7d6f1e2e8g8",
 "d2d4g8f6c1g5f6e4g5f4c7c5f4c1d8b6d4d5",
 "d2d4g8f6g1f3e7e6c2c4",
 "d2d4g8f6c2c4b7b6g1f3e7e6",
 "d2d4g8f6c2c4e7e6g2g3b7b6g1f3",
 "d2d4g8f6c2c4e7e6g1f3b7b6b2b3c8a6g2g3",
 "d2d4g8f6c2c4e7e6g1f3f8b4c1d2b8c6g2g3d8e7",
 "d2d4g8f6c2c4g7g6b1c3f8g7f2f3d7d6e2e4",
 "d2d4g8f6c2c4g7g6g2g3f8g7g1f3",
 "d2d4g8f6c2c4g7g6g1f3f8g7g2g3d7d6f1g2e8g8",
 "d2d4g8f6c2c4e7e5d4e5f6g4g1f3b8c6c1f4",
 "d2d4c7c5d4d5d7d6b1c3g8f6",
 "d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6",
 "d2d4c7c5d4d5g8f6b1c3d7d6g1f3g7g6e2e4",
 "d2d4d7d6b1c3g8f6e2e4",
 "d2d4d7d6e2e4e7e5b1c3g8f6",
 "d2d4d7d6e2e4g8f6b1c3b8d7g1f3e7e5",
 "d2d4d7d6e2e4g8f6b1c3e7e5f1c4b8d7g1f3",
 "c2c4g8f6b1c3b8c6g1f3e7e5",
 "c2c4c7c6d2d4d7d5g1f3c8f5e2e3g8f6",
 "g1f3d7d5c2c4d5d4g2g3b8c6d2d3e7e5f1g2",
 "g2g3e7e5f1g2d7d5",
 "g2g3d7d5d2d3e7e5f1g2",
 "g2g3d7d5f1g2b8c6d2d3e7e5",
 "g2g3d7d5f1g2e7e5g1f3b8c6d2d3",
 "g2g3d7d5f1g2e7e5d2d3g8f6g1f3b8c6",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3f8c5a4b3b7b5",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3b7b5a4b3f8c5e1g1d7d6c2c3",
 "e2e4e7e5g1f3b8c6f1b5f8c5d2d3g8f6",
 "e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5e1g1e8g8c2c3",
 "e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5c2c3d7d6e1g1e8g8",
 "e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5e1g1d7d6d2d4",
 "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3d6d5",
 "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7",
 "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8e7c2c4b8c6e1g1",
 "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4d2d4f8e7g1f3",
 "e2e4b8c6f1c4e7e5",
 "e2e4e7e5f1c4b8c6d1h5g7g6h5f3g8f6d2d3f8g7g1e2",
 "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6b5a3a7a6c1g5",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6c1e3d8c7b1c3",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3a7a6c1e3d8c7",
 "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7c1e3g8f6d1d2a7a6",
 "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7d2d3",
 "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3g8f6h2h3f8g7",
 "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3f8g7b1c3g8f6h2h3",
 "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6a2a3d8b6g1f3",
 "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3g8h6a2a3d8b6",
 "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6g1f3h7h6h2h4",
 "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6h2h4b8d7g1f3h7h6",
 "e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6f1c4c7c6g1f3",
 "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3b8d7f1d3e8g8",
 "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8d1c2b8d7f1d3",
 "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4a7a6e1g1c7c5",
 "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5d1e2a7a6e1g1",
 "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2b8c6e1g1e7e5",
 "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5g7g6e2e4d7d6",
 "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6e2e4",
 "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6f1e2f8g7g1f3",
 "d2d4g8f6g1f3g7g6c1f4d7d6e2e3f8g7",
 "d2d4g8f6g1f3g7g6c1f4f8g7h2h3d7d6e2e3",
 "d2d4g8f6g1f3g7g6c1f4f8g7e2e3e8g8h2h3d7d6",
 "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7c2c4e8g8e1g1",
 "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1d7d6c2c4e8g8",
 "c2c4c7c5b1c3g8f6g2g3b8c6g1f3",
 "c2c4c7c5b1c3g8f6g1f3g7g6g2g3b8c6",
 "g1f3e7e6c2c4g8f6",
 "g1f3g8f6g2g3e7e6c2c4",
 "g1f3d7d5g2g3c7c6f1g2g8f6",
 "g1f3d7d5g2g3g8f6f1g2c8f5e1g1c7c6",
 "g1f3d7d5g2g3g8f6f1g2c7c6d2d3c8f5e1g1",
 "b2b3g8f6c1b2d7d5",
 "b2b3d7d5e2e3g8f6c1b2",
 "b2b3d7d5c1b2c8f5e2e3g8f6",
 "b2b3d7d5c1b2g8f6g1f3c8f5e2e3",
 "b2b3d7d5c1b2g8f6e2e3c8f5c2c4e7e6g1f3",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3f8c5a4b3b7b5",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3f8c5e1g1d7d6d2d3",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4b3b7b5",
 "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1b7b5a4b3f8c5d2d3c8b7",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8c4b3a7a6f1e1",
 "e2e4e7e5g1f3b8c6f1c4f8c5d2d3d7d6e1g1g8f6c2c3",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4b8c6b1c3g8f6",
 "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3b8c6c1g5a7a6d1d2e7e6",
 "e2e4e7e6d2d4d7d5e4d5e6d5g1f3f8d6f1d3",
 "e2e4e7e6d2d4d7d5e4d5e6d5f1d3g8f6g1f3f8d6",
 "e2e4e7e6d2d4d7d5e4d5e6d5f1d3f8d6g1f3g8f6c1g5e8g8e1g1",
 "e2e4c7c6d2d4d7d5e4e5c8f5b1c3f5g6g2g4e7e6",
 "e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1e2f5g6g2g4",
 "e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g2g4f5g6h2h4c6c5g1e2",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6f1c4c7c6g1f3",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c8f5f1c4c7c6",
 "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6c1d2c8f5f1c4",
 "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6g1f3e7e6b1d2",
 "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2e7e6f4g3f8d6g1f3",
 "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2f8e7e1g1c8e6",
 "c2c4e7e5g2g3g8f6b1c3",
 "g1f3d7d5g2g3g8f6f1g2e7e6d2d4f8e7e1g1",
 "g2g3g8f6g1f3",
 "g1f3g8f6g2g3g7g6f1g2d7d5",
 "g1f3g8f6g2g3d7d5f1g2g7g6d2d3f8g7e1g1",
 "g1f3g8f6g2g3d7d5f1g2g7g6e1g1f8g7d2d3c7c5b1d2e8g8",
 "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8b1d2a7a6f1e1",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6f1e1e8g8c2c3",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a5f1e1e8g8",
 "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8b1d2a7a5f1e1",
 "d2d4d7d5c2c4e7e5d4e5d5d4a2a3b8c6g1f3",
}
local book,alternatives,bookList,orderingOnly={},{},{},{}
local function learnBook(yieldFn)
 local root={b=start()}
 local all={}
 for _,v in ipairs(lines) do all[#all+1]=v end
 for _,v in ipairs(punish) do all[#all+1]=v end
 local original=#all
 for _,v in ipairs(transposed) do all[#all+1]=v end
 for idx,line in ipairs(all) do
  local node=root
  for u in line:gmatch("....") do
   if not node[u] then
    local b=node.b
    local k=key(b)
    local m={square(u:sub(1,2)),square(u:sub(3))}
    if idx<=#lines or idx>original or b.s==1 and (b.ply or 0)>=4 then
    if idx>original and not book[k] then orderingOnly[k]=true end
    book[k]=book[k] or u
    alternatives[k]=alternatives[k] or {}
    bookList[k]=bookList[k] or {}
    if not alternatives[k][u] then bookList[k][#bookList[k]+1]=u end
    alternatives[k][u]=true
    end
    node[u]={b=play(b,m)}
   end
   node=node[u]
  end
  if yieldFn then yieldFn() end
 end
 return true
end
local Bridge={endpoint="http://127.0.0.1:5000/bestmove",request="dogma12-in.txt",response="dogma12-out.txt"}
Bridge.history=setmetatable({},{__mode="k"})
-- Accept a whole numbered PGN label, numbered rows, or separate SAN columns.
local function journal(labels)
 local rows,words={},{}
 for _,o in ipairs(labels) do
  local t=clean(o.raw or o.t):match("^%s*(.-)%s*$")
  if t:match("^%d+%.") then
   t=t:gsub("(%d+%.)"," %1 ")
   local row
   for u in t:gmatch("%S+") do
    local no=tonumber(u:match("^(%d+)%.$"))
    if no and no<=500 then
     row={x=o.x,y=o.y,parts={}};rows[no]=row
    elseif row and #row.parts<2 then table.insert(row.parts,u) end
   end
  elseif t:match("^[KQRBN]?[a-h]?[1-8]?x?[a-h][1-8]=?[QRBN]?$") or t=="O-O" or t=="O-O-O" or t:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then
   words[#words+1]={v=t,x=o.x,y=o.y}
  end
 end
 -- Some themes omit the dot after the move number.
 if not rows[1] then
  for _,o in ipairs(labels) do
   local no=tonumber(o.t:match("^(%d+)$"))
   if no and no<=500 then
    for _,w in ipairs(words) do
     if w.x>o.x and w.x-o.x<300 and A(w.y-o.y)<7 then
      if not rows[no] or rows[no].x<o.x then rows[no]={x=o.x,y=o.y,parts={}} end
     end
    end
   end
  end
 end
 local out={}
 for i=1,500 do
  local r=rows[i]
  if not r then break end
  if #r.parts<2 then
   -- The row number and White's move can share one label. Black's
   -- reply can be a separate button with a slightly different baseline.
   local a={}
   for _,w in ipairs(words) do
    if w.x>r.x and w.x-r.x<340 and A(w.y-r.y)<=11 then a[#a+1]=w end
   end
   table.sort(a,function(x,y) if x.x~=y.x then return x.x<y.x end;return x.v<y.v end)
   local last
   for _,w in ipairs(a) do
    if #r.parts==2 then break end
    if not (last and last.v==w.v and A(last.x-w.x)<4) and r.parts[1]~=w.v then
     r.parts[#r.parts+1]=w.v
    end
    last=w
   end
  end
  for _,u in ipairs(r.parts) do out[#out+1]=u end
  if #r.parts<2 then break end
 end
 return out
end
local function recover(labels,yieldFn,memo)
 for _,o in ipairs(labels) do
  local t=o.raw or o.t
  if t:find("/",1,true) then
   local b=fen(t)
   if b then return b,"FEN" end
  end
 end
 local a=journal(labels)
 if #a==0 and labels.moves then
  local m=labels.moves
  table.sort(m,function(i,j)if i.y~=j.y then return i.y<j.y end;return i.x<j.x end)
  local left=1
  while left<=#m do
   local right=left
   while right<#m and m[right+1].y-m[left].y<6 do right=right+1 end
   local row={}
   for j=left,right do row[#row+1]=m[j] end
   table.sort(row,function(i,j)return i.x<j.x end)
   for _,w in ipairs(row) do
    for v in w.t:gmatch("[^,%s;]+") do
     if #a>=500 then return end
     a[#a+1]=v
    end
   end
   left=right+1
  end
 end
 if labels.uci then
  local t={}
  for v in labels.uci:gmatch("[^,%s;]+") do
   if #t>=500 or not v:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then t={};break end
   t[#t+1]=v
  end
  if #t>0 then a=t end
 end
 if #a==0 then return end
 local b=start()
 local states={}
 local sequence={}
 local shared=memo and memo.words
 for j,t in ipairs(a) do
  if shared and memo.sequence and shared[j]==t then b=memo.states[j];sequence[j]=memo.sequence[j]
  else
   shared=nil
   local m=notation(b,t)
   if not m then return end
   sequence[j]=uci(m);b=play(b,m)
   if yieldFn and j%10==0 then yieldFn() end
  end
  states[j]=b
 end
 Bridge.history[b]=table.concat(sequence," ")
 if memo then memo.words=a;memo.states=states;memo.sequence=sequence end
 return b,"Журнал"
end
-- Rebuild tendencies only from an unbroken log that ends on the observed board.
local function replayModel(labels,pos,side,yieldFn)
 local raw=Bridge.history[pos]
 if not raw and (labels.uci or labels.moves) then
  local recovered=recover(labels,yieldFn)
  if recovered then raw=Bridge.history[recovered] end
 end
 local words={}
 if raw then
  for u in raw:gmatch("%S+") do words[#words+1]=u end
 else words=journal(labels) end
 if #words<1 or #words>320 then return end
 local model,board=tracker(),start()
 for step,word in ipairs(words) do
  if yieldFn and step%6==0 then yieldFn() end
  local m=notation(board,word)
  if not m then return end
  local child=play(board,m)
  if board.s~=side then observe(model,board,m)
  else Coach.observeSelf(model,board,m);Adapt.record(model,board,child) end
  board=child
 end
 if key(board)==key(pos) and (board.half or 0)==(pos.half or 0) and (not pos.ply or board.ply==pos.ply) then return model end
end
-- Enumerate every legal checking move before claiming a forced win.
local function forcing(b,depth,tick,priority,path,seen)
 if not tick() then return nil end
 local checks={}
 path=path or {}
 local node=key(b)
 if path[node] then return nil end
 path[node]=true
 local list=moves(b,false,false,hit(b,king(b),-b.s),false,true)
 for _,m in ipairs(list) do
  local s=b.s
  apply(b,m)
  local checked=hit(b,king(b),s)
  if checked then
   local replies=moves(b,depth==1,depth==1,true)
   if not replies.any then undo(b,m);path[node]=nil;return m,1,{uci(m)} end
   if depth>1 and b.half<100 and not (seen and (seen[key(b)] or 0)>=2) then
    local rank=#replies
    if priority and m[1]==priority[1] and m[2]==priority[2] then rank=-1 end
    checks[#checks+1]={m=m,replies=replies,rank=rank}
   end
  end
  undo(b,m)
 end
 table.sort(checks,function(a,z) return a.rank<z.rank end)
 for _,line in ipairs(checks) do
  local win,max,proof=true,0,{}
  apply(b,line.m)
  for _,u in ipairs(line.replies) do
   apply(b,u)
   local nextMove,length,tail
   if b.half<100 and (not seen or (seen[key(b)] or 0)<2) then nextMove,length,tail=forcing(b,depth-1,tick,nil,path,seen) end
   undo(b,u)
   if not nextMove then win=false;break end
   if length>max then
    max=length;proof={uci(line.m),uci(u)}
    for _,step in ipairs(tail) do proof[#proof+1]=step end
   end
  end
  undo(b,line.m)
  if win then path[node]=nil;return line.m,max+1,proof end
  if not tick() then break end
 end
 path[node]=nil
end
-- A quiet sacrifice is admitted only after an exhaustive mate-in-two proof.
-- A real legal capture of the offered major piece must exist. Test it first,
-- then require a mate on the next move against every alternative defense.
-- Proof search in sparse positions. A single legal defense without mate
-- refutes the candidate. A timeout is never a proof.
local function proofTwo(b,list,tick,seen)
 local function drawn()
  return b.half>=100 or seen and (seen[fastKey(b)] or 0)>=2
 end
 local checks,answers={},{}
 local function mateOne()
  local s=b.s
  for _,u in ipairs(moves(b,false,false,hit(b,king(b),-s),false,true,false,checks)) do
   apply(b,u)
   local mate=hit(b,king(b),s) and not moves(b,false,true,true).any
   undo(b,u)
   if mate then return u end
  end
 end
 local function prove(m)
  if drawn() then return end
  local h=king(b)
  local replies=moves(b,false,false,hit(b,h,-b.s),false,false,false,answers)
  local first=1
  for j,u in ipairs(replies) do
   if u[2]==m[2] then first=j;break end
   if u[1]==h then first=j end
  end
  if #replies==0 then return end
  replies[first],replies[1]=replies[1],replies[first]
  local line
  for _,u in ipairs(replies) do
   if not tick() then return end
   apply(b,u)
   local win=not drawn() and mateOne()
   undo(b,u)
   if not win then return end
   if not line then line={uci(m),uci(u),uci(win)} end
  end
  return line
 end
 for _,m in ipairs(list) do
  if not tick() then break end
  apply(b,m)
  local line=prove(m)
  undo(b,m)
  if line then return m,line end
 end
end
local function quietGift(b,list,tick,seen)
 local side=b.s
 local target=side==1 and b.bk or b.wk
 local exits=0
 for _,j in ipairs(near[target]) do
  if b[j]*side>=0 and not hit(b,j,side) then exits=exits+1 end
 end
 if exits>2 then return end
 for p=5,3,-1 do
  for _,m in ipairs(list) do
   if not tick() then return end
   local to=m[2]
   if b[m[1]]==side*p and b[to]==0 and hit(b,to,-side) then
    apply(b,m)
    local proof
    if b.half<100 and not hit(b,target,side) and not (seen and (seen[key(b)] or 0)>=2) then
     local replies=moves(b,false,false,false)
     local take
     for i,r in ipairs(replies) do if r[2]==to then take=i;break end end
     if take then
      replies[1],replies[take]=replies[take],replies[1]
      for i,r in ipairs(replies) do
       if not tick() then proof=nil;break end
       apply(b,r)
       local mate
       if b.half<100 and (not seen or (seen[key(b)] or 0)<2) then mate=forcing(b,1,tick) end
       undo(b,r)
       if not mate then proof=nil;break end
       if i==1 then proof={uci(m),uci(r),uci(mate)} end
      end
     end
    end
    undo(b,m)
    if proof then return m,proof end
   end
  end
 end
end
local modes={
 {name="Лёгкое",limit=.125,depth=16,probe=1,warm=.18,forecast=6},
 {name="Углубление",limit=.210,depth=32,probe=3,warm=.8,forecast=16},
 {name="Ультра",limit=.290,depth=64,probe=5,warm=4.5,forecast=35}
}
local function clockSeconds(raw)
 local t=tostring(raw):match("^%s*(.-)%s*$")
 local h,m,sec=t:match("^(%d+):(%d%d):(%d%d%.?%d*)$")
 if h then h,m,sec=tonumber(h),tonumber(m),tonumber(sec);if m<60 and sec<60 then return h*3600+m*60+sec end;return end
 m,sec=t:match("^(%d+):(%d%d%.?%d*)$")
 if m then m,sec=tonumber(m),tonumber(sec);if sec<60 then return m*60+sec end;return end
 if t:match("^%d+%.%d+$") then return tonumber(t) end
end
local function clockBudget(cap,remaining)
 if remaining==nil then return cap end
 return math.min(cap,math.max(.006,(remaining-.12)*.18))
end
local function clockSide(name)
 local t=name:lower()
 if not (t:find("clock",1,true) or t:find("timer",1,true) or t:find("timeleft",1,true)) then return end
 local w=t:find("white",1,true);local b=t:find("black",1,true)
 if w and not b then return 1 elseif b and not w then return -1 end
end
local function neverStop() return true end
-- Independent check before publication, including when a search has timed out.
local function guard(board,list,pick,score,seen,depth,ctx)
 local started=os.clock()
 local window=ctx and ctx.guardWindow or (ctx and ctx.pause and .030 or .024)
 local function more()
  if os.clock()-started>=window then return false end
  if ctx and ctx.pause and not ctx.pause() then return false end
  return os.clock()-started<window
 end
 local function exposed(c)
  local s=board.s
  local h=king(c)
  local shield=0
  for i=h+10*s-1,h+10*s+1 do if c[i]==s then shield=shield+1 end end
  if s==1 and h>=41 or s==-1 and h<=78 then return true end
  if shield>=2 then return false end
  for _,i in ipairs(S) do if c[i]==-5*s then return true end end
  return false
 end
 if score>99000 then return pick,score end
 local killer
 local function threat(m,d)
  local c=prepare(play(board,m))
  if seen and (seen[key(c)] or 0)>=2 then return 0,"draw" end
  if dead(c) then return 0,"draw" end
  if not moves(c,true,true).any then
   if hit(c,king(c),-c.s) then return 99999,"win" end
   return 0,"draw"
  end
  if c.half>=100 then return 0,"draw" end
  local mate,len=forcing(c,1,neverStop)
  if mate then killer=killer or mate;return -99998,"mate" end
  if depth<6 or killer then
   local saved=c.s;c.s=-saved
   local open=exposed(c)
   c.s=saved
   if open or killer then d=3 end
  end
  if d>1 then
   local complete=true
   local function allow()
    if not more() then complete=false;return false end
    return true
   end
   mate,len=forcing(c,d,allow,killer,nil,seen)
   if not mate and not complete then
    mate,len=forcing(c,1,neverStop)
    if not mate and killer then return -100001,"unknown" end
   end
  end
  if mate then killer=killer or mate;return -100000+len*2,"mate" end
 end
 local d=depth<4 and 2 or 1
 local v,why=threat(pick,d)
 if not why and ctx and more() then
  -- Recheck an apparent sacrifice with a fresh cache. Consider only legal
  -- captures, include recaptures and counterchecks. Do not trade a proven
  -- mate for a static material advantage or replace a move on timeout.
  local function loss(m,inspect)
   local c=prepare(play(board,m))
   local paid=(V[A(board[m[2]])] or 0)+(m[3] and V[m[3]]-100 or 0)
   if board[m[1]]==board.s and m[2]==board.e then paid=100 end
   local worst,reply=0,nil
   local check=hit(c,king(c),-c.s)
   for _,r in ipairs(moves(c,not check,false,check,false,false,inspect)) do
    local target=c[r[2]]
    local cost=0
    if target~=0 or r[3] or c[r[1]]==c.s and r[2]==c.e then
     cost=exchange(c,r)-paid
    elseif inspect and fork(c,c.s,A(c[r[1]]),r[2]) then
     cost=160-paid
    end
    if cost>worst then worst,reply=cost,r end
   end
   if inspect and worst<145 then
    -- A loose major piece plus a check is worth a second look, even if SEE is neutral.
    for _,q in ipairs(c.units[-c.s]) do
     local pc=A(c[q])
     if pc>=2 and pc<=5 and hit(c,q,c.s) and not hit(c,q,-c.s) then
      worst=math.max(worst,(pc==5 and 250 or 150)-paid)
     end
    end
   end
   return worst,c,reply
  end
  local cost,c,reply=loss(pick,true)
  ctx.risk=cost
  if (cost>=145 or ctx.partialDepth and cost>55 or depth<=2 and ctx.cautious) and more() then
   local audit=cache();audit.seen=seen;audit.audit=true
   local function verify(z,d,alpha,beta,preferred)
    local before=audit.nodes
    local value,response=search(z,d,alpha,beta,0,more,preferred,audit)
    ctx.auditNodes=ctx.auditNodes+audit.nodes-before
    return value,response
   end
   local dep=ctx.cautious and 2 or 1
   local bound,response=verify(c,dep,-200000,200000,reply and uci(reply))
   if bound and response then ctx.refutation=uci(response) end
   if bound and depth<=dep+1 and -bound<score-75 and cost>=115 then
    local best=-bound
    local alt,tried=nil,0
    for _,row in ipairs(ctx.finished or {}) do
     if not more() or tried>=3 then break end
     local m=row.m
     if uci(m)~=uci(pick) then
      local risk,z=loss(m,false)
      if risk<100 and z.half<100 and (not seen or (seen[key(z)] or 0)<2) and more() then
       tried=tried+1
       local x=verify(z,dep,-200000,200000)
       if x and -x>best+65 and -x>score-120 and not forcing(z,1,neverStop) then
        alt,best=m,-x
       end
      end
     end
    end
    if alt then ctx.refutation=nil;return alt,best,true end
   end
  end
 end
 if not why or why=="win" then return pick,v or score end
 -- Never reject a known draw on an unverified static evaluation.
 if why=="draw" then return pick,0 end
 local options={}
 for _,m in ipairs(list) do
  if uci(m)~=uci(pick) then
   local c=prepare(play(board,m))
   local value=-eval(c)
   if hit(c,m[2],c.s) then
    -- A defended queen can still lose to a rook. Look at legal recaptures.
    if not hit(c,m[2],-c.s) then value=value-V[A(c[m[2]])]
    else
     local loss=0
     for _,cap in ipairs(moves(c,true,false,hit(c,king(c),-c.s),true)) do
      if cap[2]==m[2] then loss=math.max(loss,exchange(c,cap)) end
     end
     value=value-loss
    end
   end
   local bonus=0
   if killer then
    if m[2]==killer[1] then bonus=bonus+160 end
    if hit(c,king(c),-c.s) then bonus=bonus+82 end
    if A(board[m[1]])==6 then bonus=bonus+50 end
    if hit(c,killer[2],-c.s) then bonus=bonus+84 end
    if m[2]==killer[2] then bonus=bonus+50 end
    if A(board[m[1]])==6 and not hit(c,m[2],c.s) then bonus=bonus+75 end
   end
   options[#options+1]={m=m,w=value+bonus,base=value}
  end
 end
 table.sort(options,order)
 local selected,best=pick,v
 if why=="mate" and v==-99998 then
  -- Always try a legal immediate escape before spending time on longer threats.
  for _,opt in ipairs(options) do
   if ctx and ctx.cancelled then break end
   local c=play(board,opt.m)
   if not forcing(c,1,neverStop) then
    selected,best=opt.m,opt.base-240
    break
   end
   if not more() and (ctx and ctx.cancelled or opt==options[5]) then break end
  end
 end
 local startTime=os.clock()
 local tested=0
 for _,opt in ipairs(options) do
  if not more() or ctx and ctx.cancelled then break end
  local c=play(board,opt.m)
  local limit=d
  if os.clock()-startTime>.015 then limit=1 end
  local danger,kind=threat(opt.m,limit)
  if kind=="win" then return opt.m,99999,true end
  if not kind then
   -- Use a fresh exchange search. A check must be answered even at depth zero.
   local replies=cache()
   replies.seen=seen
   local bound=search(c,0,-200000,200000,0,more,nil,replies)
   if bound and -bound>best then selected,best=opt.m,-bound end
   tested=tested+1
  elseif danger>best then selected,best=opt.m,danger end
  if tested>=4 or (tested>=1 and not more()) or (ctx and ctx.cancelled) then break end
 end
 return selected,best,selected~=pick
end
local function scoreText(v)
 if not v then return "—" end
 if A(v)>99000 then return (v>0 and "Мат в " or "Мат против вас в ")..math.ceil((100000-A(v))/2) end
 return (string.format("%+.2f",v/100):gsub("%.",","))
end
-- Extract only exact entries belonging to the chosen line. A forecast is separate.
local function principal(board,m,d,ctx)
 local out,visited={uci(m)},{[key(board)]=true}
 local pos=play(board,m)
 for i=2,math.min(64,d) do
  local k=key(pos)
  local node=ctx.tt[k]
  if visited[k] or not node or node.flag~=0 or node.depth<d-i+1 then break end
  visited[k]=true
  local legal=notation(pos,uci(node.m))
  if not legal then break end
  out[i]=uci(legal)
  pos=play(pos,legal)
 end
 return out
end
-- Bounded persistent experience: verified root search hints, never trusted scores.
local experience={}
local experienceFile="dogma12-experience.txt"
local function experienceLoad(raw)
 if type(raw)~="string" or #raw>160000 then return end
 for k,u,d in raw:gmatch("(%d+) ([a-h][1-8][a-h][1-8][qrbn]?) (%d+)\n") do
  local n=tonumber(k);local depth=tonumber(d)
  if n and n<4503599627370496 and depth>=3 and depth<=64 and (not experience[n] or experience[n].d<depth) then experience[n]={u=u,d=depth} end
 end
end
local dirty=0
local function experienceSave()
 dirty=0
 local rows={}
 for k,e in pairs(experience) do rows[#rows+1]={k=k,u=e.u,d=e.d} end
 table.sort(rows,function(a,b) return a.d>b.d or a.d==b.d and a.k<b.k end)
 local out={};local keep={}
 for i=1,math.min(2048,#rows) do local e=rows[i];keep[e.k]=e;out[i]=string.format("%.0f %s %d\n",e.k,e.u,e.d) end
 experience=keep
 if type(writefile)=="function" then pcall(writefile,experienceFile,table.concat(out)) end
 return table.concat(out)
end
if type(readfile)=="function" then local ok,raw=pcall(readfile,experienceFile);if ok then experienceLoad(raw) end end
-- Session-only coaching. Observed human choices affect time allocation and
-- move order, never the numerical value of a position or the legal replies.
function Coach.observeSelf(t,b,m,seconds,report)
 if b.assumed or not m or not notation(b,uci(m)) then return false end
 local p=t.self
 if not p then p={n=0,timed=0,compared=0,matched=0,pace=0};t.self=p end
 local choices=moves(b)
 if #choices<=1 then return false end
 p.n=p.n+1
 -- Learn preferences relative to the moves that were actually available.
 -- This is only used to order equal scores. Do not treat forced captures
 -- or an absence of checks as a decision about playing style.
 local counts,picked={},nil
 for _,u in ipairs(choices) do
  local f=features(b,u,false)
  if u[1]==m[1] and u[2]==m[2] and u[3]==m[3] then picked=f end
  for _,k in ipairs({"takes","center","develop","advance","castle"}) do
   if f[k] then counts[k]=(counts[k] or 0)+1 end
  end
 end
 for k,total in pairs(counts) do
  if total<#choices then p[k]=.84*(p[k] or 0)+.16*((picked[k] and 1 or 0)-total/#choices) end
 end
 if type(seconds)=="number" and seconds>=.12 and seconds<=180 then
  local dt=math.min(30,seconds)
  p.pace=p.timed==0 and dt or .72*p.pace+.28*dt
  p.timed=p.timed+1
 end
 if report and report.pv and report.pv[1] and report.key==key(b) and not report.unscored
   and (report.depth>=2 or report.bookDepth or A(report.score or 0)>99000) then
  p.compared=p.compared+1
  if uci(m)==report.pv[1] then p.matched=p.matched+1 end
 end
 return true
end
function Coach.preference(t,b,m)
 local p=t and t.self
 if not p or p.n<3 then return 0 end
 local f=features(b,m,false)
 local v=0
 for _,k in ipairs({"takes","center","develop","advance","castle"}) do
  if f[k] then v=v+(p[k] or 0) end
 end
 return math.max(-1,math.min(1,v))
end
function Coach.personalBook(b,m,r,t)
 if not t or not t.self or t.self.n<3 then return m end
 local favorite=Coach.preference(t,b,m)
 local chosen=1
 for i,x in ipairs(r.candidates) do
  if i~=1 and x.v==r.score and x.d==r.bookDepth then
   local candidate=notation(b,x.u)
   if candidate then
    local v=Coach.preference(t,b,candidate)
    if v>favorite+.02 then chosen=i;favorite=v;m=candidate end
   end
  end
 end
 if chosen~=1 then
  local a=r.candidates
  a[1],a[chosen]=a[chosen],a[1]
  r.pv={table.unpack(a[1].line)}
  r.bookPeak=a[1].peak;r.personalized=true
 end
 return m
end
function Coach.tempo(t)
 local p=t and t.self
 if not p or p.timed<3 then return "Наблюдаю",1 end
 if p.pace<1.6 then return "Быстрый темп",.68 end
 if p.pace<3 then return "Активный темп",.86 end
 if p.pace>9 then return "Вдумчивый темп",1.17 end
 return "Ровный темп",1
end
function Coach.settings(b,profile,level,clock,touch,requested,count)
 local cfg=modes[level]
 local checked=hit(b,king(b),-b.s)
 local _,pressure=style(profile or tracker())
 local name,pace=Coach.tempo(profile)
 local units,contact=0,0
 for _,i in ipairs(S) do
  local p=b[i]
  if p~=0 then
   units=units+1
   if A(p)>=2 and A(p)<=5 and hit(b,i,p>0 and -1 or 1) then contact=contact+1 end
  end
 end
 local complexity=math.min(4,(checked and 2 or 0)+(b.prevTake and 1 or 0)+math.min(2,contact)
  +(pressure>0 and profile and profile.trials>=4 and 1 or 0))
 local forced=count==1
 local manual=type(requested)=="number" and requested>=1 and requested<=64 and requested==F(requested)
 local factor=(forced and .56 or .91+complexity*.075)*(units<=10 and 1.07 or 1)
 local target=manual and requested or math.min(cfg.depth,({5,8,12})[level]+complexity+(units<=10 and 8 or units<=18 and 3 or 0))
 if not manual then
  if pace<.8 then target=math.max(4,target-2) end
  if clock and clock<5 then target=math.min(target,clock<1 and 3 or 5) end
 end
 local initial=clockBudget(math.min(cfg.limit*1.16,cfg.limit*pace*factor),clock)
 local refine=math.min(1.38,pace*(.84+.10*complexity)*(units<=10 and 1.15 or 1))
 local warm=math.min(cfg.warm, cfg.warm*pace*(touch and .65 or 1))
 if clock and clock<10 then warm=math.min(warm,math.max(0,clock-.5)*.09) end
 if forced then refine=0 end
 return {depth=target,manual=manual,initial=initial,refine=refine,warm=warm,tempo=name,
  complexity=complexity,confidence=profile and Adapt.confidence(profile) or 0}
end
function Coach.depthLabel(n)
 n=math.max(0,F(n or 0))
 local count=n==1 and "½" or tostring(F(n/2))..(n%2==1 and "½" or "")
 return n.." пх · "..count.." х."
end
-- Describe only motifs that are actually present after this legal move.
function Coach.tactics(board,m)
 local from,to,s=m[1],m[2],board.s
 local c=play(board,m)
 local h=king(c)
 local pc=A(c[to])
 local checking=hit(c,h,s)
 local directCheck=checking and direct(board,from,to,pc,h)
 local out={check=checking or false}
 if pc==6 and A(from-to)==2 then out.castle=true end
 if checking and not out.castle then
  -- Inspect the resulting rays. An en-passant capture can open a rook
  -- line by removing two pawns, even if neither was a sole blocker.
  local count=0
  for k=1,8 do
   local d=D[k];local q=h+d
   while c[q]==0 do q=q+d end
   if q~=to and (c[q]==5*s or c[q]==(k<=4 and 3 or 4)*s) then count=count+1 end
  end
  if count>0 then out.discovery=true;out.double=count>1 or directCheck or false end
 end
 if m[3] then out.promotion=m[3] end
 if board[from]==s and to==board.e then out.ep=true end
 if pc~=6 then
  local targets={}
  local own=s==1 and c.wk or c.bk
  local bound=own and pinned(c,own,to,s)
  for _,i in ipairs(S) do
   local victim=-s*c[i]
   -- A pawn may legally advance along a pin while having no legal
   -- diagonal capture. Do not promise a fork in that case.
   if victim>=2 and (victim==6 or not bound or step[own][i]==step[own][to]) then
    if pc~=1 and direct(c,to,to,pc,i) or pc==1 and A(to+10*s-i)==1 then targets[#targets+1]=i end
   end
  end
  if #targets>=2 then out.fork=targets end
 end
 for _,p in ipairs(Coach.pins(c,-s,true)) do
  local dir=step[p.anchor][p.from]
  local opened=dir and step[p.anchor][from]==dir and A(from-p.anchor)<A(p.from-p.anchor)
  if p.from==to or opened then
   out.pin=p
   if p.absolute then break end
  end
 end
 if checking and pc>=3 and pc<=5 and directCheck then
  local d=step[to][h];local q=h+d
  while c[q]==0 do q=q+d end
  if c[q] and -s*c[q]>=4 then out.skewer=q end
 end
 out.name=out.double and "Двойной шах" or out.discovery and "Вскрытый шах"
  or out.promotion and ("Превращение на "..sq(to)) or out.ep and "Взятие на проходе"
  or out.skewer and ("Сквозной удар · "..sq(out.skewer))
  or out.pin and ((out.pin.absolute and "Связка " or "Связка с ферзём ")..sq(out.pin.victim))
  or out.fork and ("Вилка "..sq(out.fork[1]).." / "..sq(out.fork[2]))
  or out.castle and "Рокировка" or checking and "Шах" or nil
 return out
end
-- Only count a legal, materially profitable acceptance. A pinned defender,
-- an ordinary recapture, a promotion and a forced move do not qualify.
function Coach.offer(board,m)
 local pc=A(board[m[1]])
 if pc<2 or pc>5 or m[3] then return end
 local c=prepare(play(board,m))
 if not hit(c,m[2],c.s) then return end
 local paid=V[A(board[m[2]])] or 0
 local best,take=0,nil
 local check=hit(c,king(c),-c.s)
 for _,u in ipairs(moves(c,not check,false,check,true)) do
  if u[2]==m[2] then
   local profit=exchange(c,u)-paid
   if profit>best then best=profit;take=uci(u) end
  end
 end
 if take and best>=140 then return take,best,c end
end
-- Verify a checking continuation against EVERY legal defence to the offer.
-- A stopped proof has no authority, regardless of score or the displayed PV.
function Coach.proveOffer(c,turns,tick,seen)
 if not c or not tick() or turns<1 or turns>3 or (c.half or 0)>=100 or seen and (seen[key(c)] or 0)>=2 then return false end
 local legal=moves(c)
 if #legal==0 then return false end
 for _,reply in ipairs(legal) do
  if not tick() then return false end
  apply(c,reply)
  local win=c.half<100 and not (seen and (seen[fastKey(c)] or 0)>=2) and forcing(c,turns,tick,nil,nil,seen)
  undo(c,reply)
  if not win then return false end
 end
 return true
end
-- Rate alternatives only within a common, completed depth. CP labels are
-- local thresholds, unrelated to ratings or third-party game review tools.
function Coach.rate(list)
 local depth,best=list[1] and list[1].d or 0,-200000
 for _,x in ipairs(list) do
  if x.d==depth and x.v then best=math.max(best,x.v) end
 end
 for _,x in ipairs(list) do
  if depth>0 and x.d==depth and x.v then
   local loss=best-x.v
   x.loss=loss
   if loss==0 then x.rating="Лучший"
   elseif A(x.v)>99000 or A(best)>99000 then x.rating="Вариант"
   elseif loss<=15 then x.rating="Отличный"
   elseif loss<=45 then x.rating="Хороший"
   elseif loss<=100 then x.rating="Неточность"
   else x.rating="Слабее" end
  end
 end
 return list
end
function Coach.describe(board,m,r,ctx,count)
 if not r or not m or not r.pv or r.pv[1]~=uci(m) then return r end
 local k=key(board)
 if r.key==k and r.grade then return r end
 r.key=k
 r.motifs=Coach.tactics(board,m)
 r.goal=ctx and ctx.target or nil
 r.requested=ctx and ctx.maxDepth or nil
 r.halfMoves=r.depth or 0
 r.fullMoves=F(r.halfMoves/2)
 r.extraPly=r.halfMoves%2
 r.matePlies=r.score and A(r.score)>99000 and 100000-A(r.score) or nil
 local v=r.score or 0
 local grade,title="best","Лучший"
 if count==1 then grade,title="forced","Единственный"
 elseif r.unscored or r.halfMoves<2 and not r.bookDepth and not r.matePlies and not r.tablebase then
  grade,title="initial","Предварительно"
 elseif r.bookDepth then grade,title="book","Дебют"
 elseif v>99000 then grade,title="great","Матовая линия"
 elseif r.gap and r.gap>=125 and r.depth>=4 and v>=-35 then grade,title="great","Сильный !"
 end
 if count~=1 and not r.unscored and v>=60 and not r.bookDepth and not r.tablebase then
  local capture,price,c=Coach.offer(board,m)
  if capture then
   r.acceptance=capture;r.offered=price
   local proven=r.forcedProof==true
   if not proven and v>99000 and r.matePlies>=3 and r.matePlies<=7 then
    local untilTime=os.clock()+.005
    local function tick() return os.clock()<untilTime and (not ctx or not ctx.pause or ctx.pause()) end
    proven=Coach.proveOffer(c,F(r.matePlies/2),tick,ctx and ctx.seen)
   end
   if proven and v>99000 and r.matePlies>=3 then
    grade,title="brilliant","Бриллиантовый !!"
   elseif r.depth>=5 and v>=125 then grade,title="sacrifice","Жертва !" end
  end
 end
 r.grade,r.title=grade,title
 if r.candidates and r.candidates[1] and r.candidates[1].u==r.pv[1] then
  r.candidates[1].line=r.pv
  Coach.rate(r.candidates)
 end
 return r
end

local function plan(board,speed,ctx,tick,progress)
 local cfg=modes[speed]
 local list=moves(board)
 ctx.target=ctx.maxDepth or ctx.settings and ctx.settings.depth or cfg.depth
 ctx.target=math.max(1,math.min(64,F(tonumber(ctx.target) or cfg.depth)))
 if not list.any then return nil,hit(board,king(board),-board.s) and "Мат" or "Пат" end
 if (board.half or 0)>=100 or dead(board) or ctx.profile and (ctx.profile.seen[key(board)] or 0)>=3 then return nil,"Ничья" end
 metrics(ctx)
 ctx.seen=ctx.profile and ctx.profile.seen or nil
 ctx.finished=nil;ctx.cautious=speed==3;ctx.rank=nil;ctx.collect=true;ctx.fastRoot=true;ctx.firstPass=nil;ctx.partialDepth=nil;ctx.completedScores=nil
 local begin=os.clock()
 local k=key(board)
 local opening=book[k]
 local first=not ctx.maxDepth and not ctx.skipBook and opening and not orderingOnly[k] and notation(board,opening)
 local choice,score,depth,stable=nil,nil,0,0
 local hint=experience[k]
 local last=opening or (hint and notation(board,hint.u) and hint.u)
 local candidates,pv={},{}
 local pool={}
 local function record(u,v,d)
  local z=pool[u]
  if not z or z.d<=d then pool[u]={u=u,v=v,d=d} end
 end
 local function shortlist(u,v,d,why)
  pool[u]=nil
  local options={}
  for _,x in pairs(pool) do
   if x.v and x.v>-99000 then options[#options+1]=x end
  end
  table.sort(options,function(x,y)
   if x.d~=y.d then return x.d>y.d end
   if x.v~=y.v then return x.v>y.v end
   return x.u<y.u
  end)
  candidates={{u=u,v=v,d=d}}
  if why=="Книга" then
   for _,w in ipairs(bookList[k] or {}) do
    if w~=u and #candidates<3 and notation(board,w) then candidates[#candidates+1]={u=w,d=0} end
   end
  elseif A(v)<99000 then
   for _,x in ipairs(options) do
    if #candidates==3 then break end
    candidates[#candidates+1]=x
   end
   -- Fail-low bounds are ordering hints only, never advertised as exact scores.
   for _,x in ipairs(ctx.finished or ctx.firstPass or {}) do
    if #candidates==3 then break end
    local q=uci(x.m)
    if q~=u and not pool[q] then candidates[#candidates+1]={u=q,d=0} end
   end
  end
 end
 local seed=0
 local function finish(m,why,v,line,proof)
  if not ctx.cancelled and why~="Таблица KQK" and why~="Таблица KRK" then
   local final,scoreNow,adjusted=guard(board,list,m,v,ctx.seen,depth,ctx)
   if adjusted then why="Защита";line=nil;depth=0;ctx.partialDepth=nil end
   m,v=final,scoreNow
  end
  if not ctx.cancelled and not ctx.partialDepth and depth>=3 and m and A(v)<99000 then
   local old=experience[k]
   if not old or depth>old.d or depth==old.d and old.u~=uci(m) then experience[k]={u=uci(m),d=depth};dirty=dirty+1 end
  end
  if not ctx.cancelled and A(v)>99000 and line and #line<100000-A(v) then
   local pos=board
   for _,token in ipairs(line) do
    local nextMove=notation(pos,token)
    if not nextMove then pos=nil;break end
    pos=play(pos,nextMove)
   end
   if pos then
    local z=prepare(pos)
    local value=#line%2==0 and v or -v
    -- Follow only a matching tablebase distance. Never inflate search depth.
    while #line<64 and #line<100000-A(v) and tick() do
     -- A final capture in quiescence may be the entry into a solved ending.
     if majorProbe(z,#line)~=value and not (value>0 and #z.units[1]+#z.units[-1]==4) then break end
     local found
     for _,step in ipairs(moves(z,false,false,hit(z,king(z),-z.s))) do
      apply(z,step)
      if majorProbe(z,#line+1)==-value and (not ctx.seen or (ctx.seen[fastKey(z)] or 0)<2) then
       line[#line+1]=uci(step);value=-value;found=true;break
      end
      undo(z,step)
     end
     if not found then break end
    end
   end
  end
  shortlist(uci(m),v,depth,why)
  local elapsed=math.max(.0001,os.clock()-begin)
  ctx.collect=false;ctx.rank=nil;ctx.fastRoot=false
  local gap
  if depth>0 and ctx.finished and #ctx.finished==#list and #list>1 then
   -- Fail-low results are upper bounds. They can prove a minimum gap
   -- but cannot be shown as exact evaluations for alternative moves.
   local rival=-200000
   for _,row in ipairs(ctx.finished) do
    if uci(row.m)~=uci(m) then rival=math.max(rival,row.flag>0 and 200000 or row.v) end
   end
   gap=math.max(0,v-rival)
  end
  local report={gap=gap,forcedProof=proof,tablebase=why:find("Таблица",1,true)~=nil,prob=ctx.prob,multi=ctx.multi,iid=ctx.iid,auditNodes=ctx.auditNodes,risk=ctx.risk,refutation=ctx.refutation,singular=ctx.singular,partialDepth=ctx.partialDepth,seed=seed,score=v,depth=depth,peak=math.max(ctx.peak,depth),nodes=ctx.nodes,
   nps=F(ctx.nodes/elapsed),cuts=ctx.cuts,pruned=ctx.pruned,hits=ctx.hits,pawnHits=ctx.pawnHits,
   candidates=candidates,pv=line or {uci(m)},elapsed=elapsed}
  if not ctx.cancelled then Coach.describe(board,m,report,ctx,#list) end
  return m,why,report
 end
 local function budgetProbe()
  return os.clock()-begin<math.min(speed==3 and .016 or .005,(ctx.budget or cfg.limit)*.048) and tick()
 end
 -- Start from a fully searched predicted reply only on an exact match.
 local work=prepare(board)
 if majorProbe(work,0)~=nil then
  local best,pick=-200000
  for _,u in ipairs(list) do
   local c=prepare(play(board,u))
   local v=-(majorProbe(c,1) or 0)
   if ctx.seen and (ctx.seen[key(c)] or 0)>=2 then v=0 end
   if v>best then best,pick=v,u end
  end
  return finish(pick,work.phase==950 and "Таблица KQK" or "Таблица KRK",best,{uci(pick)})
 end
 local ready=ctx.ready
 if ready and ready.d and ready.d<=ctx.target and ready.half==(board.half or 0) and (board.half or 0)<75 and ready.k==k and ready.level==speed and ready.d>=2 and (not ctx.seen or (ctx.seen[k] or 0)<=1) then
  local m=notation(board,ready.u)
  if m then
   for _,x in ipairs(ready.pool or {}) do record(x.u,x.v,x.d) end
   seed=ready.d;depth=seed;choice=m;last=ready.u;score=ready.v;pv=ready.pv
  end
 end
 if seed==0 and first and speed==1 and (board.ply or 0)<6 and not (ctx.seen and ctx.seen[k] and ctx.seen[k]>1) then
  local function bookTick() return os.clock()-begin<.024 and tick() end
  ctx.quick=true
  local v=search(play(board,first),1,-200000,200000,0,bookTick,nil,ctx)
  ctx.quick=false
  ctx.rootScores={}
  if v and v<65 then
   local line={opening}
   local reply=book[key(play(board,first))]
   if reply then line[2]=reply end
   return finish(first,"Книга",v and -v or -eval(play(board,first)),line)
  end
 end
 if not first or (board.ply or 0)>3 then
  for d=1,math.min(cfg.probe,math.ceil(ctx.target/2)) do
   local mate,length,line=forcing(work,d,budgetProbe,nil,nil,ctx.seen)
   if mate then
    ctx.peak=math.max(ctx.peak,length*2-1)
    local v=100000-(length*2-1)
    return finish(mate,scoreText(v),v,line,true)
   end
   if d==1 and ctx.target>=3 and #work.units[1]+#work.units[-1]<=12 and work.phase>=850 then
    local untilTime=begin+math.min(.025,(ctx.budget or cfg.limit)*.22)
    local function proveTick() return os.clock()<untilTime and tick() end
    local win,proof=proofTwo(work,list,proveTick,ctx.seen)
    if win then
     ctx.peak=math.max(ctx.peak,3)
     return finish(win,scoreText(99997),99997,proof,true)
    end
   end
   if d==2 and speed==3 and budgetProbe() then
    local gift,proof=quietGift(work,list,budgetProbe,ctx.seen)
    if gift then
     ctx.peak=math.max(ctx.peak,3)
     return finish(gift,"Жертва · мат в 2",99997,proof,true)
    end
   end
   if not budgetProbe() then break end
  end
 end
 -- Match an exact outcome and prefer the shortest winning conversion.
 local exact
 if (board.half or 0)<80 then exact=kpk(work) end
 if exact~=nil then
  local best,chosen=-200000,nil
  for _,u in ipairs(list) do
   local c=prepare(play(board,u))
   local v=kpk(c)
   if v then v=-v
   elseif u[3] then
    v=0
    if u[3]>=4 then
     -- Promotion leads directly into the verified KQK or KRK table.
     -- A stalemate or an immediate capture of the new piece scores zero.
     v=-(majorProbe(c,1) or 0)
    end
   else v=0 end
   if ctx.seen and (ctx.seen[key(c)] or 0)>=2 then v=0 end
   record(uci(u),v,0)
   if v>best then best,chosen=v,u end
  end
  return finish(chosen,"Таблица KPK",best,{uci(chosen)})
 end
 local _,pressure=style(ctx.profile or tracker())
 local hard=hit(board,king(board),-board.s) or pressure>0
 local minDepth=speed==1 and 2 or speed==2 and 4 or 6
 local lastTime,volatility=0,30
 for d=seed+1,ctx.target do
  if not tick() then break end
  local before=os.clock()
  local low,hi=-200000,200000
  if d>=5 and score and A(score)<8000 then
   local margin=math.min(155,F(28+volatility*.9)+(work.phase<2000 and 28 or 0)+(stable==0 and 14 or 0))
   low=score-margin;hi=score+margin
  end
  ctx.quick=d==1
  local v,m=search(board,d,low,hi,0,tick,last,ctx)
  ctx.quick=false
  if v and (v<=low or v>=hi) then
   local margin=96
   while v and (v<=low or v>=hi) do
    if v<=low then low=math.max(-200000,v-margin) else hi=math.min(200000,v+margin) end
    margin=margin*3
    v,m=search(board,d,low,hi,0,tick,last,ctx)
   end
  end
  if not v or not m then
   -- An interrupted root pass cannot displace a completed iteration.
   break
  end
  local now=uci(m)
  if #ctx.rootScores>0 then
   table.sort(ctx.rootScores,function(x,y) return x.v>y.v or x.v==y.v and x.flag==0 and y.flag~=0 end)
   if d==1 then ctx.firstPass=ctx.rootScores end
   ctx.finished=ctx.rootScores
   ctx.rank=ctx.rank or {}
   for rank,item in ipairs(ctx.rootScores) do
    local u=uci(item.m)
    if item.flag==-1 and pool[u] and pool[u].v>item.v then pool[u]=nil end
    if item.flag==0 then
     record(u,item.v,d)
     ctx.rank[u]=3000+math.max(-2000,math.min(2000,(item.v-v)*3))+(rank<=3 and 650 or 0)
    end
   end
  end
  -- Ties only: keep the full minimax score, prefer a practical continuation.
  if d>=2 and A(v)<8000 and speed==3 then
   local merit=-1000000
   for _,row in ipairs(ctx.rootScores) do
    if row.flag==0 and row.v==v then
     local move=row.m
     local c=play(board,move)
     local styleScore=-eval(c,ctx)*.10+5*Coach.preference(ctx.profile,board,move)
     if hit(c,king(c),-c.s) then styleScore=styleScore+3 end
     if ctx.profile and ctx.profile.n>=4 then
      local f=features(board,move,true)
      if f.castle then styleScore=styleScore+6 end
      if f.trade then styleScore=styleScore+(v>55 and 8 or v< -55 and -8 or 0) end
      if f.risk then styleScore=styleScore-6 end
      local reply=ctx.tt[key(c)]
      if reply and reply.m then styleScore=styleScore-math.min(8,prior(ctx.profile,c,reply.m,true)*.2) end
     end
     if last==uci(move) then styleScore=styleScore+1 end
     if styleScore>merit then merit=styleScore;m=move;now=uci(m) end
    end
   end
  end
  if last==now and score and A(v-score)<=30 then stable=stable+1 else stable=0 end
  if score then volatility=volatility*.55+.45*math.min(240,A(score-v)) end
  choice,score,depth,last=m,v,d,now
  pv=principal(board,m,d,ctx)
  progress(d,choice,score)
  if A(v)>99000 then return finish(m,scoreText(v),v,pv) end
  if speed==1 and first and (board.ply or 0)<6 and d>=(speed==2 and 2 or 1) then
   if now==opening or speed==3 and alternatives[k] and alternatives[k][now] then return finish(m,"Книга",v,pv) end
   local other=search(play(board,first),d-1,-200000,200000,0,tick,nil,ctx)
   ctx.rootScores={}
   if other and -other>=v-(speed==3 and 26 or 55) then
    return finish(first,"Книга",-other,principal(board,first,d,ctx))
   end
   first=nil
  end
  local spent=os.clock()-begin
  local iteration=os.clock()-before
  if not ctx.maxDepth and d>=minDepth and stable>=2 and spent>(ctx.budget or cfg.limit)*.63 and spent+math.min(iteration*1.5,iteration*iteration/math.max(lastTime,.001))>(ctx.budget or cfg.limit) and not hard then break end
  lastTime=iteration
 end
 if ctx.cancelled then return end
 if choice then return finish(choice,#list==1 and "Единственный" or seed>0 and "Предрасчёт" or "Поиск",score,pv) end
 -- Use completed tactical scores if a slow frame interrupted pass one.
 local best=-200000
 local examined={}
 for _,item in ipairs(ctx.rootScores) do
  if item.flag==0 and notation(board,uci(item.m)) then
   examined[uci(item.m)]=item.v
   if item.v>best then choice,best=item.m,item.v end
  end
 end
 local partial=choice~=nil
 for _,u in ipairs(list) do
  if choice and ctx.pause and not ctx.pause() then break end
  local c=play(board,u)
  local v=-eval(c)
  if not moves(c,true,true).any then v=hit(c,king(c),-c.s) and 99999 or 0
  elseif c.half>=100 or dead(c) or ctx.seen and (ctx.seen[key(c)] or 0)>=2 then v=0
  elseif not examined[uci(u)] and v<99000 then
   local cost=V[A(c[u[2]])]
   if cost>0 and hit(c,u[2],c.s) then
    if not hit(c,u[2],-c.s) then v=v-cost
    elseif c[u[2]+10*board.s-1]==c.s or c[u[2]+10*board.s+1]==c.s then v=v-math.max(0,cost-100) end
   end
   if partial then v=v-35 end
   if v>best then
    for _,cap in ipairs(moves(c,true,false,hit(c,king(c),-c.s))) do
     local gain=exchange(c,cap)
     if gain>0 then v=math.min(v,-eval(c,ctx)-gain) end
    end
   end
  end
  if not examined[uci(u)] and v>best then best=v;choice=u end
 end
 
 return finish(choice,partial and "Быстрая оценка" or "Статика",best)
end
-- Optional continuation. Each predicted turn ranks the entire legal move set, then
-- compares replies to a shortlist. The forecast never overwrites the tree result.
local function compareLines(board,report,alive,model)
 local pool,taken={},{}
 local ctx=cache()
 ctx.profile=model;ctx.bot=-board.s;ctx.seen=model and model.seen
 local function offer(m)
  if m and not taken[uci(m)] and #pool<3 then
   taken[uci(m)]=true;pool[#pool+1]=m
  end
 end
 for _,x in ipairs(report.candidates) do offer(notation(board,x.u)) end
 if #pool<3 then
  ctx.collect=true;ctx.quick=true
  local v=search(board,1,-200000,200000,0,alive,report.pv[1],ctx)
  ctx.collect=false;ctx.quick=false
  if not v then return end
  table.sort(ctx.rootScores,function(a,b)return a.v>b.v end)
  for _,x in ipairs(ctx.rootScores) do if x.flag==0 then offer(x.m) end end
 end
 local batch
 for depth=math.min(2,report.requested or 2),math.min(15,report.requested or 15,math.max(4,report.depth+1)) do
  local result={}
  for i,m in ipairs(pool) do
   if not alive() then return batch end
   local pos=play(board,m)
   local val,reply=search(pos,depth-1,-200000,200000,0,alive,nil,ctx)
   if not val then return batch end
   local line={uci(m)}
   if reply and depth>1 then
    for _,u in ipairs(principal(pos,reply,depth-1,ctx)) do line[#line+1]=u end
   end
   if ctx.seen and (ctx.seen[key(pos)] or 0)>=2 then val=0;line={uci(m)} end
   if A(val)>99000 then val=val+(val>0 and -1 or 1) end
   result[i]={u=uci(m),v=-val,d=depth,line=line}
  end
  if #result==0 then return end
  if #result==3 and result[3].v>result[2].v then result[2],result[3]=result[3],result[2] end
  batch=Coach.rate(result)
 end
 return batch
end

-- Optional second opinion for the chosen move. A narrow, alternating tree with
-- two ranked continuations at ordinary nodes and all legal evasions in check.
-- Separate cache and labels: its horizon never counts as the main search depth.
local function explore(board,report,allow,profile)
 local root=notation(board,report.pv[1])
 if not root or A(report.score or 0)>99000 then return end
 local pos=prepare(play(board,root))
 local ctx=cache()
 local lineKeys={[key(board)]=true}
 local preferences={}
 local function walk(n,limit,alpha,beta)
  if not allow() then return nil end
  ctx.nodes=ctx.nodes+1
  local k=fastKey(pos)
  if lineKeys[k] or profile and (profile.seen[k] or 0)>=2 then return 0,{} end
  local check=hit(pos,king(pos),-pos.s)
  if pos.phase<1400 and pos.white==0 and pos.black==0 and dead(pos) then return 0,{} end
  if (pos.half or 0)>=100 then
   if check and not moves(pos,true,true,true).any then return n-100000,{} end
   return 0,{}
  end
  if n>=limit then
   if not moves(pos,true,true,check).any then return check and n-100000 or 0,{} end
   return evaluate(pos,ctx),{}
  end
  local l=moves(pos,false,false,check)
  if not l.any then return check and n-100000 or 0,{} end
  local old=preferences[k]
  local one,two
  for _,u in ipairs(l) do
   local i,j=u[1],u[2]
   local pc=pos[i]
   if old and old[1]==i and old[2]==j and old[3]==u[3] then u.w=u.w+40000 end
   if n<=#report.pv and report.pv[n+1] and uci(u)==report.pv[n+1] then u.w=u.w+1000 end
   if pos[j]~=0 and V[A(pc)]>V[A(pos[j])] then
    if exchange(pos,u)<0 then u.w=u.w-13000 end
   elseif pos[j]==0 and A(pc)~=6 then
    u.w=u.w+pos.s*(pst[pc][j]-pst[pc][i])
   end
   if fork(pos,pos.s,A(pc),j) then u.w=u.w+2500 end
   if not one or u.w>one.w then two=one;one=u
   elseif not two or u.w>two.w then two=u end
  end
  if not check then l={one,two} end
  lineKeys[k]=true
  local best,bestMove,pv=-200000,nil,{}
  for _,u in ipairs(l) do
   apply(pos,u)
   local v,tail=walk(n+1,limit,-beta,-alpha)
   undo(pos,u)
   if not v then lineKeys[k]=nil;return nil end
   if -v>best then
    best=-v;bestMove=u;pv={uci(u)}
    for _,step in ipairs(tail) do pv[#pv+1]=step end
   end
   alpha=math.max(alpha,best)
   if alpha>=beta then break end
  end
  preferences[k]=bestMove
  lineKeys[k]=nil
  return best,pv
 end
 local complete
 for _,limit in ipairs({10,12,15}) do
  local val,tail=walk(1,limit,-200000,200000)
  if not val then break end
  local line={uci(root)}
  for _,u in ipairs(tail) do line[#line+1]=u end
  if #line>=#report.pv then complete={line=line,horizon=limit,nodes=ctx.nodes} end
 end
 return complete
end

local function forecast(board,report,level,ctx,tick)
 local out,seen={},{}
 local b=board
 local width=({2,4,6})[level]
 for n=1,modes[level].forecast do
  if not tick() or dead(b) or (b.half or 0)>=100 then break end
  local k=key(b)
  if seen[k] then break end
  seen[k]=true
  local forced=report.pv[n]
  local pick=forced and notation(b,forced)
  if forced and not pick then break end
  if not pick then
   local available=moves(b)
   if not available.any then break end
   local choices={}
   for _,u in ipairs(available) do
    if not tick() then return out end
    local c=play(b,u)
    local target=u[2]
    local val=-eval(c)
    local preference=0
    if hit(c,target,c.s) and A(c[target])~=6 then
     if not hit(c,target,-c.s) then val=val-V[A(c[target])]
     elseif c[target+10*b.s-1]==c.s or c[target+10*b.s+1]==c.s then val=val-math.max(0,V[A(c[target])]-100) end
    end
    local check=hit(c,king(c),-c.s)
    if check then val=val+40 end
    if seen[key(c)] then preference=-80 end
    if b.s==ctx.bot and ctx.profile then preference=preference+prior(ctx.profile,b,u,true) end
    if book[k]==uci(u) then preference=preference+32 end
    choices[#choices+1]={m=u,pos=c,w=val+preference,bonus=preference,check=check}
   end
   table.sort(choices,order)
   local best=-200000
   for idx,item in ipairs(choices) do
    if idx<=width or item.check then
     local c=item.pos
     local reply=moves(c,false,false,item.check)
     local worst=200000
     if not reply.any then worst=item.check and 99999 or 0
     elseif dead(c) or c.half>=100 then worst=0
     else
      table.sort(reply,order)
      for _,u in ipairs(reply) do
       if not tick() then return out end
       local z=play(c,u)
       local v=eval(z)
       if hit(z,king(z),-z.s) then
        if not moves(z,true,true,true).any then v=-99999 else v=v-20 end
       end
       if dead(z) or z.half>=100 and v> -99000 then v=0 end
       if A(v)<99000 then v=v+item.bonus end
       worst=math.min(worst,v)
       if worst<=best then break end
      end
     end
     if worst>best then best=worst;pick=item.m end
     if best==99999 then break end
    end
   end
  end
  out[#out+1]=uci(pick)
  b=play(b,pick)
 end
 return out
end
local function cell(x,y,s)
 local i=91+x-10*y
 return s==1 and i or 119-i
end
local function read(g,list,map)
 local r={}
 for _,o in ipairs(list) do
  local x,y=(o.x-g.x)/g.d,(o.y-g.y)/g.d
  local a,b=F(x+.5),F(y+.5)
  if a>=0 and a<8 and b>=0 and b<8 and A(x-a)<.36 and A(y-b)<.36
   and o.w>g.d*.26 and o.w<g.d*1.40 then
   local p=map and map[o.key] or nil
   if not map then p=o.key end
   if p then
    local i=cell(a,b,g.s)
    if r[i] and r[i]~=p then return nil end
    r[i]=p
   end
  end
 end
 return r
end
local function same(b,r)
 if not r or not b then return false end
 for _,i in ipairs(S) do if (b[i] or 0)~=(r[i] or 0) then return false end end
 return true
end
local function sync(b,r)
 local l=moves(b)
 for _,m in ipairs(l) do
  local c=play(b,m)
  if same(c,r) then return c,m end
 end
 for _,m in ipairs(l) do
  if (r[m[1]] or 0)*b.s<=0 then
   local c=play(b,m)
   for _,u in ipairs(moves(c)) do
    local z=play(c,u)
    if same(z,r) then return z,m,u end
   end
  end
 end
end
local function bind(g,list,pos,known)
 local visible=read(g,list)
 if not visible then return end
 local map={}
 if known then for k,v in pairs(known) do map[k]=v end end
 for _,i in ipairs(S) do
  local k,p=visible[i],pos[i]
  if k then
   if p==0 or map[k] and map[k]~=p then return end
   map[k]=p
  elseif p~=0 then return end
 end
 g.map=map
 return true
end
-- Recover clipped coordinate strips without requiring a1/h8. A strip
-- is a line fit through distinct labels, not a row of equally spaced text.
-- Both axes must independently agree about orientation and pitch.
function Coach.strips(labels,files)
 local pts={}
 for _,o in ipairs(labels) do
  local t=o.t
  if type(t)=="string" and #t==1 and o.x and o.y and
    (files and t:match("^[a-h]$") or not files and t:match("^[1-8]$")) then
   pts[#pts+1]={i=files and t:byte()-97 or 8-tonumber(t),u=files and o.x or o.y,v=files and o.y or o.x}
   if #pts==32 then break end
  end
 end
 local fits,done={},{}
 for a=1,#pts do
  local p=pts[a]
  for b=a+1,#pts do
   local q=pts[b];local gap=q.i-p.i
   if A(gap)>=3 then
    local slope=(q.u-p.u)/gap;local d=A(slope)
    if d>=10 and A(q.v-p.v)<.19*d then
     local intercept=p.u-p.i*slope
     local id=F(intercept/2+.5).."/"..F(slope*2+.5).."/"..F(p.v/3+.5)
     if not done[id] then
      done[id]=true
      local n,x,y,xx,xy,edge=0,0,0,0,0,0
      local mask=0
      for _,r in ipairs(pts) do
       if A(r.v-p.v)<.20*d and A(r.u-intercept-r.i*slope)<.17*d and F(mask/2^r.i)%2==0 then
        mask=mask+2^r.i
        n=n+1;x=x+r.i;y=y+r.u;xx=xx+r.i*r.i;xy=xy+r.i*r.u;edge=edge+r.v
       end
      end
      if n>=4 then
       local k=(n*xy-x*y)/(n*xx-x*x)
       local start=(y-x*k)/n
       fits[#fits+1]={s=k>0 and 1 or -1,d=A(k),p=math.min(start,start+7*k),edge=edge/n,n=n}
      end
     end
    end
   end
  end
 end
 table.sort(fits,function(a,b) return a.n>b.n or a.n==b.n and a.d>b.d end)
 return fits
end
-- Use the file and rank labels as independent rulers, then refine using sprites.
local function rulers(labels,forced)
 local axes={}
 for _,o in ipairs(labels) do
  if o.t=="a" or o.t=="h" or o.t=="1" or o.t=="8" then
   axes[o.t]=axes[o.t] or {}
   if #axes[o.t]<24 then table.insert(axes[o.t],o) end
  end
 end
 local grids={}
 for _,a in ipairs(axes.a or {}) do for _,h in ipairs(axes.h or {}) do
  local d=A(a.x-h.x)/7
  if d>=10 and A(a.y-h.y)<.22*d then
   local orient=a.x<h.x and 1 or -1
   local left=math.min(a.x,h.x)
   for _,top in ipairs(axes[orient==1 and "8" or "1"] or {}) do
    local x0=top.x-(top.x-left>3.5*d and 7*d or 0)
    local y0=a.y-(a.y-top.y>3.5*d and 7*d or 0)
    if A(x0-left)<d*1.1 and A(y0-top.y)<d*1.1 then
     for _,last in ipairs(axes[orient==1 and "1" or "8"] or {}) do
      if A(last.x-top.x)<.22*d and A(last.y-top.y-7*d)<.3*d then
       grids[#grids+1]={x=(left+x0)/2,y=(y0+top.y)/2,d=d,s=forced or orient}
      end
     end
    end
   end
  end
 end end
 if #grids==0 and #labels>=9 then
  local files=Coach.strips(labels,true)
  local ranks=#files>0 and Coach.strips(labels,false) or {}
  for i=1,math.min(6,#files) do for j=1,math.min(6,#ranks) do
   local x,y=files[i],ranks[j]
   local d=(x.d+y.d)/2
   if x.s==y.s and x.n+y.n>=9 and A(x.d-y.d)<.035*d
    and A(A((y.edge-x.p)/d-3.5)-3.5)<.84 and A(A((x.edge-y.p)/d-3.5)-3.5)<.84 then
    grids[#grids+1]={x=x.p,y=y.p,d=d,s=forced or x.s,partial=true}
   end
  end end
 end
 table.sort(grids,function(x,y) return x.d>y.d end)
 return grids
end
local function refine(g,list)
 local dx,dy,n=0,0,0
 for _,o in ipairs(list) do
  local x,y=(o.x-g.x)/g.d,(o.y-g.y)/g.d
  local u,v=F(x+.5),F(y+.5)
  if u>=0 and u<=7 and v>=0 and v<=7 and o.w>g.d*.26 and o.w<g.d*1.40 and A(x-u)<.45 and A(y-v)<.45 then
   dx=dx+x-u;dy=dy+y-v;n=n+1
  end
 end
 if n>=2 then g.x=g.x+g.d*dx/n;g.y=g.y+g.d*dy/n end
end
-- Infer a grid from two occupied image centers and validate every square.
local function infer(list,pos,forced,grids)
 if not pos or #list>240 then return end
 local count=0
 for _,i in ipairs(S) do if pos[i]~=0 then count=count+1 end end
 for s=-1,1,2 do
  if not forced or forced==s then
   local x1,x2,y1,y2=8,-1,8,-1
   for x=0,7 do for y=0,7 do
    if pos[cell(x,y,s)]~=0 then
     x1=math.min(x1,x);x2=math.max(x2,x);y1=math.min(y1,y);y2=math.max(y2,y)
    end
   end end
   if x2>x1 and y2>y1 then
    local leftY, rightY
    for y=0,7 do
     if not leftY and pos[cell(x1,y,s)]~=0 then leftY=y end
     if pos[cell(x2,y,s)]~=0 then rightY=y end
    end
    local tries=0
    for _,a in ipairs(list) do
     for _,b in ipairs(list) do
      local d=(b.x-a.x)/(x2-x1)
      if d>=10 and a.w>.38*d and a.w<1.25*d and b.w>.38*d and b.w<1.25*d
       and A(b.y-a.y-(rightY-leftY)*d)<.20*d then
       local g={x=a.x-x1*d,y=a.y-leftY*d,d=d,s=s}
       tries=tries+1
       if bind(g,list,pos) then
        local good=forced~=nil
        if not good then
         local opp={x=g.x,y=g.y,d=g.d,s=-s}
         good=not bind(opp,list,pos)
        end
        if good then grids[#grids+1]=g;break end
       end
       if tries>200 then break end
      end
     end
     if tries>200 or #grids>0 then break end
    end
   end
  end
 end
end
-- Camera-independent recognition. Coordinates refer to the centre of a8
-- (h1 for a black view). Pixel geometry and the side to move are separate.
local Vision={}
do
 -- Find a board by repeated cell geometry, independent of sprite artwork.
 -- A complete outer span and coverage on both axes fix the origin.
 local function axis(points,field)
  local values={}
  for i,q in ipairs(points) do values[i]=q[field] end
  table.sort(values)
  local bands={}
  local n,sum,last=0,0
  for i=1,#values+1 do
   local x=values[i]
   if last and (not x or x-last>2.5) then
    if n>=3 then bands[#bands+1]=sum/n end
    n,sum=0,0
   end
   if x then n=n+1;sum=sum+x;last=x end
  end
  local best,cost
  for i=1,#bands-7 do
   local step=(bands[i+7]-bands[i])/7
   local e=0
   for j=1,6 do e=e+A(bands[i+j]-bands[i]-j*step) end
   if step>=10 and e<.45*step and (not cost or cost>e) then best,cost=i,e end
  end
  if best then return bands[best],bands[best+7] end
 end
 -- Named board cells are independent of piece textures. Two least-squares
 -- fits with outlier rejection handle UI scaling, borders and missing corners.
 function Vision.tileName(raw)
  if type(raw)~="string" or #raw>32 then return end
  local t=raw:lower():gsub("[%s_%-%[%]]",""):gsub("^chess",""):gsub("^square",""):gsub("^cell",""):gsub("^tile","")
  return t:match("^[a-h][1-8]$")
 end
 function Vision.namedGrid(row)
  if #row<6 or #row>192 then return end
  local seen,data={},{}
  for _,o in ipairs(row) do
   if o.name and not seen[o.name] then
    seen[o.name]=true
    data[#data+1]={i=o.name:byte()-97,j=8-tonumber(o.name:sub(2)),x=o.x,y=o.y}
   end
  end
  if #data<6 then return end
  local x,y,d,sign
  for pass=1,3 do
   local n,sx,sy,si,sj,xx,yy,xy=0,0,0,0,0,0,0,0
   local lo,hi,top,bot=7,0,7,0
   for _,o in ipairs(data) do
    if not d or math.max(A(o.x-x-o.i*d),A(o.y-y-o.j*d))<(pass==2 and .54 or .15)*A(d) then
     local i,j=o.i,o.j
     n=n+1;sx=sx+o.x;sy=sy+o.y;si=si+i;sj=sj+j
     xx=xx+i*i;yy=yy+j*j;xy=xy+o.x*i+o.y*j
     lo=math.min(lo,i);hi=math.max(hi,i);top=math.min(top,j);bot=math.max(bot,j)
    end
   end
   if n<6 or n<.78*#data or hi-lo<3 or bot-top<3 then return end
   d=(n*xy-si*sx-sj*sy)/(n*(xx+yy)-si*si-sj*sj)
   if A(d)<10 then return end
   x,y=(sx-si*d)/n,(sy-sj*d)/n
  end
  sign=d>0 and 1 or -1
  if d<0 then x,y=x+7*d,y+7*d end
  return {x=x,y=y,d=A(d),s=sign,priority=16,named=true}
 end
 function Vision.tiles(groups,rects)
  for _,row in pairs(groups) do
   local named=Vision.namedGrid(row)
   if named then rects[#rects+1]=named
   elseif #row>=28 and #row<=192 then
    local x,y,X,Y=1e8,1e8,-1e8,-1e8
    for _,p in ipairs(row) do
     x=math.min(x,p.x);y=math.min(y,p.y);X=math.max(X,p.x);Y=math.max(Y,p.y)
    end
    local left,right=axis(row,"x")
    local top,bottom=axis(row,"y")
    if left and top then x,X,y,Y=left,right,top,bottom end
    local d=(X-x+Y-y)/14
    if d>=10 and A(X-x-Y+y)<.24*d then
     local seen,files,ranks,n,nx,ny,light={},{},{},0,0,0,0
     for _,p in ipairs(row) do
      local a,b=(p.x-x)/d,(p.y-y)/d
      local i,j=F(a+.5),F(b+.5)
      if i>=0 and i<8 and j>=0 and j<8 and A(a-i)<.13 and A(b-j)<.13 and not seen[8*i+j] then
       seen[8*i+j]=true;n=n+1
       if (i+j)%2==0 then light=light+1 end
       if not files[i] then files[i]=true;nx=nx+1 end
       if not ranks[j] then ranks[j]=true;ny=ny+1 end
      end
     end
     local parity=n>=28 and n<=32 and (light==0 or light==n) and left and top
     if (n>=48 or n>=40 and left and top or parity) and nx==8 and ny==8 then
      rects[#rects+1]={x=x,y=y,d=d,priority=parity and 13 or 15}
     end
    end
   end
  end
 end
 -- Resolve identity independently of the position. Never infer a piece
 -- from the rank it occupies in a game already in progress.
 local russian={["пешка"]=1,["конь"]=2,["слон"]=3,["ладья"]=4,["ферзь"]=5,["королева"]=5,["король"]=6}
 local upperRus={["Ё"]="е"}
 for i=0,31 do
  upperRus[string.char(208,144+i)]=i<16 and string.char(208,176+i) or string.char(209,112+i)
 end
 local function norm(raw)
  local t=tostring(raw or ""):lower()
  if t:find("[\128-\255]") then t=t:gsub("[\208\209][\128-\191]",upperRus):gsub("ё","е") end
  return t:gsub("[%s%p%d]","")
 end
 function Vision.side(raw)
  if raw==1 or raw==-1 then return raw end
  if raw==nil then return end
  local t=norm(raw)
  if t=="white" or t=="w" or t=="light" or t=="whiteplayer" or t:find("^бел") then return 1 end
  if t=="black" or t=="b" or t=="dark" or t=="blackplayer" or t:find("^черн") then return -1 end
 end
 local glyph={["♙"]=1,["♘"]=2,["♗"]=3,["♖"]=4,["♕"]=5,["♔"]=6,
  ["♟"]=-1,["♞"]=-2,["♝"]=-3,["♜"]=-4,["♛"]=-5,["♚"]=-6}
 local names={pawn=1,knight=2,horse=2,bishop=3,rook=4,castle=4,queen=5,king=6}
 local short={p=1,n=2,b=3,r=4,q=5,k=6}
 local function parts(raw,allowShort)
  if not raw then return end
  if glyph[raw] then return A(glyph[raw]),glyph[raw]>0 and 1 or -1 end
  local t=norm(raw):gsub("chess",""):gsub("pieces?",""):gsub("image",""):gsub("sprite",""):gsub("icon",""):gsub("png$","")
  if t=="" then return end
  local w=t:find("white",1,true) or t:find("бел",1,true)
  local b=t:find("black",1,true) or t:find("черн",1,true)
  if w and b then return end
  local c=w and 1 or b and -1
  local z=t:gsub("white",""):gsub("black","")
  if c and short[z] then return short[z],c end
  if #t==2 and short[t:sub(2)] and (t:sub(1,1)=="w" or t:sub(1,1)=="b") then
   return short[t:sub(2)],t:sub(1,1)=="w" and 1 or -1
  end
  for k,v in pairs(names) do
   if t=="w"..k or t==k.."w" then return v,1 end
   if t=="b"..k or t==k.."b" then return v,-1 end
   if z==k or c and t:find(k,1,true) then return v,c end
  end
  for k,v in pairs(russian) do if t:find(k,1,true) then return v,c end end
  if allowShort and short[t] then return short[t],c end
  return nil,c
 end
 function Vision.name(raw)
  local p,c=parts(raw)
  if p and c then return p*c end
 end
 local function property(o,keys)
  for _,k in ipairs(keys) do
   local v=o:GetAttribute(k)
   if v~=nil then return v end
  end
 end
 local types={"PieceType","Piece","pieceType","piece","PieceName","ChessPiece","Figure","Kind","Type","Symbol"}
 local colors={"PieceColor","Side","pieceColor","side","Color","Colour","Team","color"}
 local function inspect(o)
  local raw=property(o,types)
  local p,c=parts(raw,true)
  -- A lone K on a button can be a label. Case encodes colour only in
  -- dedicated FEN fields, never for a generic type or square name.
  if not p then
   local code=o:GetAttribute("FenPiece") or o:GetAttribute("FENPiece") or o:GetAttribute("PieceFEN")
   if type(code)=="string" and #code==1 and short[code:lower()] then
    p=short[code:lower()];c=code==code:upper() and 1 or -1
   end
  end
  local side=Vision.side(property(o,colors))
  local flag=o:GetAttribute("IsWhite")
  if type(flag)=="boolean" then side=flag and 1 or -1 end
  local n,s=parts(o.Name)
  if not p and side and (o:IsA("TextLabel") or o:IsA("TextButton")) then p=short[o.Text:lower()] end
  if not p and side and not o.Name:match("^[a-hA-H][1-8]$") then n=n or short[o.Name:lower()] end
  return {p=p or n,c=side or c or s,explicit=raw~=nil,name=o.Name}
 end
 function Vision.identity(o,root,cache,sensor)
  local node=o
  local p,c
  for j=1,5 do
   if not node or node==root or node:IsA("ScreenGui") then break end
   local tag=node.Name:lower()
   if j>1 and (tag:find("board",1,true) or tag=="grid") then break end
   local meta=cache[node]
   if not meta then
    if sensor and sensor.static[node] and sensor.static[node].name==node.Name then
     meta=sensor.static[node]
    else
     meta=inspect(node)
     if sensor and node.AttributeChanged and not node:IsA("TextLabel") and not node:IsA("TextButton") then
      local item=node
      if not sensor.events[item] then
       sensor.events[item]=item.AttributeChanged:Connect(function() sensor.static[item]=nil end)
      end
      sensor.static[item]=meta
     end
    end
    cache[node]=meta
   end
   p=p or meta.p;c=c or meta.c
   if p and c then return p*c,p,c end
   node=node.Parent
  end
  return nil,p,c
 end
 function Vision.asset(raw,p,c)
  local kind,side=parts(raw)
  if p and kind and p~=kind or c and side and c~=side then return end
  kind=kind or p;side=side or c
  if kind and side then return kind*side end
 end
 function Vision.valid(b)
  if not b or b.s~=1 and b.s~=-1 then return false end
  local kings,counts,pawns={},{[1]=0,[-1]=0},{[1]=0,[-1]=0}
  local pieces={}
  for _,i in ipairs(S) do
   local p=b[i]
   if type(p)~="number" or A(p)>6 or p~=F(p) then return false end
   if p~=0 then
    local s=p>0 and 1 or -1
    counts[s]=counts[s]+1;pieces[p]=(pieces[p] or 0)+1
    if A(p)==6 then if kings[s] then return false end;kings[s]=i end
    if A(p)==1 then
     if i<30 or i>90 then return false end
     pawns[s]=pawns[s]+1
    end
   end
  end
  for s=-1,1,2 do
   local extra=math.max(0,(pieces[5*s] or 0)-1)
   for p=2,4 do extra=extra+math.max(0,(pieces[p*s] or 0)-2) end
   if not kings[s] or counts[s]>16 or pawns[s]+extra>8 then return false end
  end
  return not hit(b,kings[-b.s],b.s)
 end
 -- Sample board-local layers by square. Keep explicit piece metadata above
 -- artwork. Suppress complete checkerboard backgrounds and duplicate sprites.
 local function sample(g,list,map,expected)
  local counts,points={},{}
  for _,o in ipairs(list) do
   if o.w>g.d*.26 and o.w<g.d*1.40 and not o.decor then
    local x,y=(o.x-g.x)/g.d,(o.y-g.y)/g.d
    local a,b=F(x+.5),F(y+.5)
    if a>=0 and a<8 and b>=0 and b<8 then
     local i=cell(a,b,g.s)
     local p=o.p or map[o.key]
     local miss=math.max(A(x-a),A(y-b))
     if miss>.29 then
      if p or o.piece then return nil end
     else
      local k=o.key
      local t=counts[k]
      if not t then t={n=0,light=0,wide=0};counts[k]=t end
      if not t[i] then
       t[i]=true;t.n=t.n+1
       if (a+b)%2==0 then t.light=t.light+1 end
       if o.w>=.94*g.d then t.wide=t.wide+1 end
      end
      local row=points[i] or {};points[i]=row
      row[#row+1]=o
     end
    end
   end
  end
  -- Drop tiles BEFORE counting occupied squares. Otherwise two sets of
  -- 32 alternating tile images swamp the extra-layer check after captures.
  for i,row in pairs(points) do
   for j=#row,1,-1 do
    local o=row[j]
    local t=counts[o.key]
    if not o.p and (t.n>=48 or t.n>=28 and t.wide>=28 and (t.light==0 or t.light==t.n)) then
     table.remove(row,j)
    end
   end
   if #row==0 then points[i]=nil end
  end
  -- Never treat an anonymous animation layer as a new chessman.
  -- A replay is useful only if all required squares have actual sprites.
  local function anonymous(o)
   return not (o.p or map[o.key] or o.piece or o.kindHint)
  end
  local total,identified,expectedCount=0,0,0
  local overlap,needed={},{}
  for i,row in pairs(points) do
   total=total+1
   local verified=false
   for _,o in ipairs(row) do
    if o.p or map[o.key] then verified=true end
    if #row>1 then overlap[o.key]=true end
   end
   if verified then identified=identified+1 end
  end
  if expected then
   for _,i in ipairs(S) do
    if expected[i]~=0 then
     expectedCount=expectedCount+1
     if not points[i] then expected=nil;break end
    end
   end
   if total-expectedCount>8 then expected=nil end
  end
  -- Layers on empty squares must never enter the persistent piece map.
  -- A second copy over a man usually marks the destination of the last move.
  local ignore,extra,skip={},0,{}
  for i,row in pairs(points) do
   local possible=true
   for _,o in ipairs(row) do
    if not anonymous(o) then possible=false;break end
   end
   if possible then
    if expected and expected[i]==0 or identified==32 and total<=40 then
     skip[i]=true
     for _,o in ipairs(row) do
      if counts[o.key].n<=4 and overlap[o.key] then ignore[o.key]=true end
     end
    elseif total>32 and #row==1 then
     local o=row[1]
     if counts[o.key].n==2 and overlap[o.key] and o.w>=.90*g.d then
      needed[o.key]=i;extra=extra+1
     end
    end
   end
  end
  if extra>0 and total-extra==32 then for k,i in pairs(needed) do ignore[k]=true;skip[i]=true end end
  local out={}
  for i,row in pairs(points) do
   local winner,weight
   for _,o in ipairs(row) do
    local t=counts[o.key]
    if not skip[i] and not (ignore[o.key] and #row>1 and anonymous(o)) then
     local w=(o.p and 500 or map[o.key] and 300 or o.piece and 200 or t.n>1 and 100 or 0)+math.min(30,o.z or 0)
     if #row>1 and o.w<.95*g.d then w=w+32 end
     if winner and winner.p and o.p and o.p~=winner.p then return nil end
     if not winner or w>weight or w==weight and o.key<winner.key then winner,weight=o,w end
    end
   end
   if winner then out[#out+1]=winner end
  end
  -- A board with a complete army plus smaller square markers may yield
  -- more than 32 occupied squares. Only strip size outliers, never pieces.
  if #out>32 or g.normalWidth then
   local widths={}
   for _,o in ipairs(out) do widths[#widths+1]=o.w end
   table.sort(widths)
   local typical=g.normalWidth or widths[math.ceil(#out/2)]
   local clean={}
   for _,o in ipairs(out) do
    if o.p or o.piece or map[o.key] or o.w>=typical*.8 then clean[#clean+1]=o end
   end
   if g.normalWidth or #clean==32 then
    if not g.normalWidth and #out>32 then g.normalWidth=typical end
    out=clean
   end
  end
  return out
 end
 -- Reconstruct a position from occupancy only if exactly one legal result
 -- fits it. This covers sprites sharing an atlas or having per-instance IDs.
 local function compatible(pos,obs)
  for _,i in ipairs(S) do
   local p,v=pos[i],obs[i]
   if (p~=0)~=(v~=nil) then return false end
   if type(v)=="table" then
    if not v[p] then return false end
   elseif v and v~=0 and p~=v then return false end
  end
  return true
 end
 local function observeCells(g,items,map)
  local obs={}
  for _,o in ipairs(items) do
   local x,y=F((o.x-g.x)/g.d+.5),F((o.y-g.y)/g.d+.5)
   local i=cell(x,y,g.s)
   local instance=g.instances and g.instances[o.object]
   local tracked=instance and instance.i~=i and instance.key==o.key and instance.p or nil
   obs[i]=o.p or tracked or map[o.key] or (g.allowed and g.allowed[o.key]) or 0
  end
  return obs
 end
 local function marksFor(g,labels)
  if not labels then return end
  if labels.lastPair and labels.lastPair[1]~=labels.lastPair[2] then return {[labels.lastPair[1]]=true,[labels.lastPair[2]]=true} end
  if not labels.lastMove then return end
  local t,n={},0
  for _,o in ipairs(labels.lastMove) do
   local x,y=(o.x-g.x)/g.d,(o.y-g.y)/g.d
   local a,b=F(x+.5),F(y+.5)
   if a>=0 and a<=7 and b>=0 and b<=7 and A(x-a)<.28 and A(y-b)<.28 then
    local i=cell(a,b,g.s)
    if not t[i] then t[i]=true;n=n+1 end
   end
  end
  if n==2 then return t end
 end
 local function reconcile(base,obs,signal,marks)
  if compatible(base,obs) then return base end
  local answer,ambiguous,marked,markedConflict
  local function check(c,move)
   if (not signal or signal==c.s) and compatible(c,obs) then
    if answer and not same(answer,c) then ambiguous=true end
    if marks and marks[move[1]] and marks[move[2]] then
     if marked and not same(marked,c) then markedConflict=true end
     marked=c
    end
    answer=c
   end
  end
  local lost=0
  for _,i in ipairs(S) do if base[i]~=0 and not obs[i] then lost=lost+1 end end
  if lost==0 or lost>5 then return end
  local first=moves(base)
  for _,u in ipairs(first) do
   if not obs[u[1]] and obs[u[2]] then check(play(base,u),u) end
  end
  if answer then if not ambiguous then return answer elseif not markedConflict then return marked end;return end
  if lost<2 then return end
  for _,u in ipairs(first) do
   local v0=obs[u[1]]
   if not v0 or type(v0)=="table" or v0*base.s<=0 then
    local child=play(base,u)
    for _,v in ipairs(moves(child)) do
     if not obs[v[1]] and obs[v[2]] then
      check(play(child,v),v)
      if ambiguous and (not marks or markedConflict) then return end
     end
    end
   end
  end
  if not ambiguous then return answer end
  if not markedConflict then return marked end
 end
 local function pattern(g,items,base,signal,strict)
  if #items<2 or #items>32 or not base then return end
  local obs=observeCells(g,items,{})
  local pos
  if strict then
   if compatible(base,obs) then pos=base end
  else pos=reconcile(base,obs,signal) end
  if not pos or not Vision.valid(pos) then return end
  local learned,shared,allowed={},{},{}
  for _,o in ipairs(items) do
   local i=cell(F((o.x-g.x)/g.d+.5),F((o.y-g.y)/g.d+.5),g.s)
   local k=o.key
   allowed[k]=allowed[k] or {};allowed[k][pos[i]]=true
   if learned[k] and learned[k]~=pos[i] then shared[k]=true end
   learned[k]=pos[i]
  end
  for k in pairs(shared) do learned[k]=nil end
  g.map=learned;g.shape=true;g.reference=pos;g.allowed=allowed
  return pos
 end
 function Vision.track(g,pos,images)
  if g.textOnly or not images then return end
  local t={}
  for _,o in ipairs(images) do
   if o.object then
    local x,y=F((o.x-g.x)/g.d+.5),F((o.y-g.y)/g.d+.5)
    if x>=0 and x<8 and y>=0 and y<8 then
     local i=cell(x,y,g.s)
     if pos[i] and pos[i]~=0 then t[o.object]={key=o.key,i=i,p=pos[i]} end
    end
   end
  end
  g.instances=t
 end
 function Vision.stable(g,list)
  if not g.map then return false end
  for _,o in ipairs(list) do
   if not g.shape and not g.map[o.key] then return false end
  end
  return true
 end
 function Vision.turn(labels,view,ignoreClock)
  local found=labels.turn
  for _,o in ipairs(labels) do
   local t=norm(o.raw or o.t)
   t=t:gsub("’",""):gsub("['%s!%.,:%-]","")
   local s
   if t=="yourturn" or t=="yourmove" or t=="вашход" or t=="твойход" or t=="вашаочередь" or t=="ходите" then s=labels.player or view
   elseif t=="opponentsturn" or t=="opponentturn" or t=="ходсоперника" or t=="ходбота" or t=="ходпротивника" or t=="opponentsmove" then s=-(labels.player or view)
   elseif t=="whitetomove" or t=="whitesturn" or t=="whiteturn" or t=="ходбелых" or t=="белыеходят" then s=1
   elseif t=="blacktomove" or t=="blacksturn" or t=="blackturn" or t=="ходчерных" or t=="черныеходят" then s=-1 end
   if s then if found and found~=s then return nil end;found=s end
  end
  if found then return found end
  if not ignoreClock then return labels.running end
 end
 function Vision.map(list,old)
  local map={}
  for k,v in pairs(old or {}) do map[k]=v end
  for _,o in ipairs(list) do if o.p then map[o.key]=o.p end end
  return map
 end
 function Vision.snapshot(g,list,labels,expected)
  if not g or g.textOnly or not g.map then return end
  local items=sample(g,list,g.map,expected)
  if not items or #items<2 then return end
  local obs=observeCells(g,items,g.map)
  local unknown=false
  for _,v in pairs(obs) do if v==0 then unknown=true;break end end
  if expected and (unknown or g.shape) and compatible(expected,obs) then return expected end
  if unknown or g.shape then
   if not g.reference then return end
   local signal=labels and Vision.turn(labels,g.s,true)
   local c=reconcile(g.reference,obs,signal,marksFor(g,labels))
   if c then return c end
   return
  end
  return obs
 end
 function Vision.link(b,r)
  if not b or not r then return end
  if same(b,r) then return b end
  local count=0
  for _,i in ipairs(S) do if b[i]~=(r[i] or 0) then count=count+1 end end
  if count<2 or count>8 then return end
  local z,m,n=sync(b,r)
  if z then z.assumed=nil;return z,m,n end
  -- A cold join with no move label may observe the opposite side first.
  if b.assumed then
   local other=prepare(b);other.s=-b.s;other.e=0
   if not hit(other,other.s==1 and other.bk or other.wk,other.s) then
    local c,first,second=sync(other,r)
    if c then c.assumed=nil;return c,first,second end
   end
  end
 end
 -- Infer the moving side only from a credible completed move. Two selection
 -- marks without a valid origin/destination are not a move.
 function Vision.recent(g,labels,b)
  local marked=marksFor(g,labels)
  if not marked then return end
  local src,dst
  for i in pairs(marked) do
   if b[i]==0 then src=i else dst=i end
  end
  if not src or not dst then return end
  local p=b[dst]
  local side=p>0 and 1 or -1
  local dy=F(dst/10)-F(src/10)
  local dx=dst%10-src%10
  local a,z=A(dx),A(dy)
  local k=A(p)
  if k==1 then
   if dy==side*2 and dx==0 and F(src/10)==(side==1 and 3 or 8) and b[src+10*side]==0 then
    return -side,src+10*side
   end
   if dy==side and a<=1 then return -side end
  elseif k==2 then
   if a*z==2 then return -side end
  elseif k==6 then
   if a<=1 and z<=1 or z==0 and a==2 and src%10==5 then return -side end
  elseif k==3 and a==z or k==4 and a*z==0 or k==5 and (a==z or a*z==0) then
   local step=(dx==0 and 0 or dx/a)+(dy==0 and 0 or dy/z)*10
   for i=src+step,dst-step,step do if b[i]~=0 then return end end
   return -side
  end
 end
 local function decode(g,list,labels,map)
  local a=read(g,list,map)
  if not a then return end
  local b={e=0,limited=true,[-25]=true,[-95]=true}
  local wk,bk
  local n1,n2,p1,p2,orient=0,0,0,0,0
  for _,i in ipairs(S) do
   local p=a[i] or 0;b[i]=p
   if p~=0 then
    if p==6 then if wk then return end;wk=i end
    if p==-6 then if bk then return end;bk=i end
    if A(p)==1 and (i<30 or i>90) then return end
    if p>0 then n1=n1+1 else n2=n2+1 end
    if p==1 then p1=p1+1 elseif p==-1 then p2=p2+1 end
    local weight=A(p)==6 and 3 or A(p)==1 and 2 or 1
    orient=orient+(p>0 and 1 or -1)*(5.5-F(i/10))*weight
   end
  end
  if not wk or not bk or n1>16 or n2>16 or p1>8 or p2>8 then return end
  local white,black=hit(b,wk,-1),hit(b,bk,1)
  if white and black then return end
  local signal=Vision.turn(labels,g.s,true)
  local checked=white and 1 or black and -1
  if checked and signal and signal~=checked then return end
  local last,ep=Vision.recent(g,labels,b)
  b.s=checked or signal or last or labels.running or labels.player or g.s
  if ep and last==b.s then b.e=ep end
  b.assumed=not checked and not signal and not last and not labels.running or nil
  g.map=map
  return b,n1+n2,orient
 end
 -- The phone layout exposes a legal move list to the left of a labelled
 -- board. Use the record for state, and the rulers only for drawing.
 -- Unknown artwork is not a reason to interrupt a verified game.
 function Vision.direct(labels,rects,list,record,forced,old)
  if not record or not Vision.valid(record) then return end
  if labels.turn and labels.turn~=record.s then return end
  local side=forced or labels.orientation or old and old.s
  if not side then
   for _,h in ipairs(rects or {}) do
    if h.named then
     if side and h.s~=side then return end
     side=h.s
    end
   end
  end
  local frame
  local candidates=rulers(labels,side)
  if #candidates==0 then
   -- Corner labels may be clipped by the phone's safe area. Only accept
   -- a frame if the remaining files AND ranks agree with its geometry.
   for _,h in ipairs(rects or {}) do
    if h.d>=12 and (h.priority or 0)>=8 then
     for k=1,-1,-2 do
      if not side or side==k then candidates[#candidates+1]={s=k,x=h.x,y=h.y,d=h.d} end
     end
    end
   end
  end
  for _,q in ipairs(candidates) do
   local files,ranks={},{}
   for _,o in ipairs(labels) do
    if o.t:match("^[a-h]$") then
     local f=o.t:byte()-97;if q.s<0 then f=7-f end
     if A((o.x-q.x)/q.d-f)<.65 and A(A((o.y-q.y)/q.d-3.5)-3.5)<.68 then files[f]=true end
    elseif o.t:match("^[1-8]$") then
     local r=q.s==1 and 8-tonumber(o.t) or tonumber(o.t)-1
     if A((o.y-q.y)/q.d-r)<.65 and A(A((o.x-q.x)/q.d-3.5)-3.5)<.68 then ranks[r]=true end
    end
   end
   local nf,nr=0,0
   for _ in pairs(files) do nf=nf+1 end
   for _ in pairs(ranks) do nr=nr+1 end
   if nf>=5 and nr>=5 or q.partial and nf>=4 and nr>=4 and nf+nr>=9 then frame=q;break end
  end
  -- A unique board with explicit orientation can work without coordinate labels.
  if not frame and side then
   local candidate
   for _,h in ipairs(rects or {}) do
    if (h.priority or 0)>=11 then
     if candidate and (A(candidate.x-h.x)>.20*h.d or A(candidate.y-h.y)>.20*h.d or A(candidate.d-h.d)>.04*h.d) then return end
     candidate=candidate or h
    end
   end
   if candidate then frame={s=side,x=candidate.x,y=candidate.y,d=candidate.d} end
  end
  if not frame then return end
  for _,h in ipairs(rects or {}) do
   if A(frame.d-h.d)<.025*frame.d and A(frame.x-h.x)<.17*frame.d and A(frame.y-h.y)<.17*frame.d then
    frame.x,frame.y,frame.d=h.x,h.y,h.d;break
   end
  end
  local map=old and old.map or {}
  -- A real piece on a contradictory square means that the board and
  -- list have not settled. Do not mask an actual move with a stale log.
  for _,o in ipairs(list) do
   local p=o.p or map[o.key]
   if p and o.w>frame.d*.32 and o.w<frame.d*1.35 then
    local x,y=(o.x-frame.x)/frame.d,(o.y-frame.y)/frame.d
    local u,v=F(x+.5),F(y+.5)
    if u>=0 and u<=7 and v>=0 and v<=7 and A(x-u)<.24 and A(y-v)<.24 and record[cell(u,v,frame.s)]~=p then return end
   end
  end
  frame.direct=true;frame.source="Журнал";frame.player=labels.player or frame.s
  frame.reference=record;frame.map=map
  if not old then
   local items=sample(frame,list,{},record)
   if items and #items>=2 then
    if not bind(frame,items,record,{}) then pattern(frame,items,record,nil,true) end
    Vision.track(frame,record,items)
   end
  end
  return frame
 end
 local function chooseView(labels,forced)
  if forced then return forced end
  for _,x in ipairs(labels) do
   if x.t:match("^[a-h]$") then
    for _,y in ipairs(labels) do
     if y.t:match("^[a-h]$") and A(x.t:byte()-y.t:byte())>=3 and A(x.y-y.y)<8 and A(x.x-y.x)>36 then
      return (x.t:byte()-y.t:byte())*(x.x-y.x)>0 and 1 or -1
     end
    end
   end
  end
 end
 -- Reconstruct a regular lattice from named sprites even when the old
 -- game has no rank/file labels. Sparse endgames need a board rectangle.
 local function lattice(list,add)
  if #list<4 or #list>64 then return end
  local xmin,xmax,ymin,ymax=1e6,-1e6,1e6,-1e6
  local widths={}
  for i,o in ipairs(list) do
   xmin=math.min(xmin,o.x);xmax=math.max(xmax,o.x)
   ymin=math.min(ymin,o.y);ymax=math.max(ymax,o.y)
   widths[i]=o.w
  end
  table.sort(widths)
  local width=widths[math.ceil(#widths/2)]
  local span=math.max(xmax-xmin,ymax-ymin)
  for n=7,4,-1 do
   local d=span/n
   if d>=10 and width>=.34*d and width<=1.28*d then
    local valid=true
    for _,o in ipairs(list) do
     local x,y=(o.x-xmin)/d,(o.y-ymin)/d
     if A(x-F(x+.5))>.16 or A(y-F(y+.5))>.16 then valid=false;break end
    end
    local dx,dy=7-F((xmax-xmin)/d+.5),7-F((ymax-ymin)/d+.5)
    if valid and dx==0 and dy==0 then add(xmin,ymin,d,5) end
   end
  end
 end
 function Vision.find(list,labels,forced,prior,known,yieldFn,hints)
  local pos,source=recover(labels,yieldFn)
  local map=Vision.map(list,known)
  local typed={}
  for _,o in ipairs(list) do if map[o.key] then typed[#typed+1]=o end end
  local view=chooseView(labels,forced or labels.orientation)
  local grids,used={},{}
  local function add(x,y,d,priority,s)
   if not d or d<10 or #grids>94 then return end
   for side=1,-1,-2 do
    if (not view or view==side) and (not s or s==side) then
     local id=F(x+.5).."/"..F(y+.5).."/"..F(d*4).."/"..side
     if not used[id] then
      used[id]=true
      grids[#grids+1]={x=x,y=y,d=d,s=side,priority=priority}
     end
    end
   end
  end
  for _,g in ipairs(rulers(labels,view)) do add(g.x,g.y,g.d,12,g.s) end
  for _,g in ipairs(hints or {}) do add(g.x,g.y,g.d,g.priority or 8,forced or g.s) end
  lattice(typed,add)
  if #typed<8 then lattice(list,add) end
  -- A full pawn rank supplies file spacing without any text or board frame.
  local groups={}
  for _,o in ipairs(list) do
   local t=groups[o.key] or {};groups[o.key]=t
   if #t<32 then t[#t+1]=o end
  end
  for _,t in pairs(groups) do
   if #t>=8 and #t<32 then
    table.sort(t,function(a,b)return a.x<b.x end)
    local done={}
    for _,o in ipairs(t) do
     local row={}
     for _,q in ipairs(t) do if A(q.y-o.y)<o.w*.20 then row[#row+1]=q end end
     if #row==8 and not done[row[1]] then
      done[row[1]]=true
      local d=(row[8].x-row[1].x)/7
      add(row[1].x,o.y-d,d,4);add(row[1].x,o.y-6*d,d,4)
     end
    end
   end
  end
  if (#grids==0 or grids[1].priority<8) and (pos or prior) then
   local tmp={}
   for side=1,-1,-2 do
    if not view or view==side then
     infer(#typed>=2 and typed or list,pos or prior,side,tmp)
     for _,g in ipairs(tmp) do add(g.x,g.y,g.d,3,g.s) end
     tmp={}
    end
   end
  end
  table.sort(grids,function(a,b)
   if a.priority~=b.priority then return a.priority>b.priority end
   if a.d~=b.d then return a.d>b.d end
   return a.s>b.s
  end)
  local best,chosen,label,quality=nil,nil,nil,-1e6
  local function offer(g,b,why,q)
   if not Vision.valid(b) or not Vision.stable(g,g.items) then return end
   g.reference=b
   Vision.track(g,b,g.items)
   g.player=labels.player or g.s
   g.source=why
   q=q+g.priority+(g.s==1 and .001 or 0)
   if q>quality then best,chosen,label,quality=g,b,why,q end
  end
  local initial=start()
  local function consider(g,list)
   g.items=list
   local r=read(g,list,map)
   local function match(p)
    if not p then return false end
    if r and same(p,r) and #typed>=2 then g.map=map;return Vision.stable(g,list) end
    return bind(g,list,p,map)
   end
   if match(pos) then offer(g,pos,source,10000)
   elseif match(initial) then offer(g,initial,"Старт",9900)
   elseif match(prior) then offer(g,prior,"Доска",9800)
   else
    local c=prior and r and Vision.link(prior,r)
    if c and #typed>=2 then g.map=map end
    if c and Vision.stable(g,list) then offer(g,c,"Синхронизация",9700)
    else
     local signal=Vision.turn(labels,g.s,true)
     local exact=pos and pattern(g,list,pos,signal,true)
     if exact then offer(g,exact,source,9950);return end
     local linked=prior and pattern(g,list,prior,signal,false)
     if linked then offer(g,linked,"По ходам",9650);return end
     if #list==32 and not prior and not pos then
      local base=pattern(g,list,initial,signal,false)
      if base then offer(g,base,"Расстановка",9600);return end
     elseif #list==32 and pattern(g,list,initial,signal,true) then
      offer(g,initial,"Старт",9600);return
     end
     local b,n,orientation=decode(g,list,labels,map)
     if b and (n==#typed or g.priority>=8 or n>=#typed-2 and n>=8) then
      local raw=read(g,list)
      local unknown=false
      -- Captured-piece trays may contain many more sprites off-board.
      -- A disappearance on just one square is not a legal chess move.
      if prior then
       local delta,flipped=0,0
       for _,i in ipairs(S) do
        if prior[i]~=b[i] then delta=delta+1 end
        if prior[i]~=b[119-i] then flipped=flipped+1 end
       end
       if delta==1 or flipped==1 then unknown=true end
      end
      if raw then for _,k in pairs(raw) do if not map[k] then unknown=true;break end end end
      if not unknown and (not raw or not pos or not same(b,pos) or b.s==pos.s) then
       offer(g,b,"Без истории",n*100+math.min(30,math.max(-30,orientation)))
      end
     end
    end
   end
  end
  local most=0
  for index,g in ipairs(grids) do
   if yieldFn and index%12==0 then yieldFn() end
   -- Prefer the actual square or board frame to the center of the artwork.
   -- Piece artwork may have asymmetric padding or shift during a capture.
   local fixed=g.priority>=14 or g.priority==11
   if g.priority==12 then
    for _,h in ipairs(hints or {}) do
     if (h.priority or 0)>=11 and A(g.d-h.d)<.03*g.d and A(g.x-h.x)<.22*g.d and A(g.y-h.y)<.22*g.d then
      g.x,g.y,g.d=h.x,h.y,h.d;fixed=true;break
     end
    end
   end
   if not fixed then refine(g,#typed>=2 and typed or list) end
   local items=sample(g,list,map,pos)
   if items then
    most=math.max(most,#items)
    if #items>=2 then consider(g,items) end
   end
   g.items=nil
  end
  if best then
   if not view and best.priority~=16 and best.priority~=12 then best.guessed=true;best.both=not labels.player end
   return best,chosen,label
  end
  -- Some clients paint the pieces into one surface and expose only a
  -- few highlight images. Require a numbered legal game plus the board
  -- rulers before drawing on such a surface. Never override named pieces.
  if pos and Vision.valid(pos) and #typed==0 and most<=6 and view and source=="Журнал" and (pos.ply or 0)>=1 then
   for _,grid in ipairs(grids) do
    if grid.priority==12 and grid.s==view then
     grid.textOnly=true;grid.ruler=true;grid.player=labels.player or view
     grid.map={};grid.source="Журнал и координаты"
     return grid,pos,grid.source
    end
   end
  end
  if pos and Vision.valid(pos) and not (#typed>=2 and #grids>0 or most>6 and #grids>0) then
   local g={x=0,y=0,d=0,s=view or labels.player or pos.s,player=labels.player or view}
   g.textOnly=true;g.both=not view;g.map=known or {}
   return g,pos,source
  end
  return nil,nil,#grids==0 and "Поиск доски" or most==0 and "Жду фигуры" or "Жду позицию"
 end
end
-- The board may move in the same frame as a chess move. Validate the
-- replacement geometry on a temporary grid, preserving sprite identities.
function Vision.relocate(g,b,list,labels,hints)
 if g.textOnly or g.direct or not g.map then return end
 local active,best,unchanged,tied=0
 for _,h in ipairs(hints) do
  local near=A(h.x-g.x)<=.8 and A(h.y-g.y)<=.8 and A(h.d-g.d)<=.12
  local priority=h.priority or 0
  if priority>=11 and (not h.s or h.s==g.s) then
   if near then
    active=math.max(active,priority)
   elseif not best or priority>=best.priority then
    local test={x=h.x,y=h.y,d=h.d,s=g.s,map=g.map,shape=g.shape,reference=b,
     allowed=g.allowed,instances=g.instances,priority=priority,normalWidth=g.normalWidth and g.normalWidth*h.d/g.d}
    local obs=Vision.snapshot(test,list,labels)
    local matches=same(b,obs)
    if matches or obs and Vision.link(b,obs) then
     if best and priority==best.priority then
      if A(best.x-test.x)+A(best.y-test.y)+7*A(best.d-test.d)>.36*test.d then tied=true end
     else best,unchanged,tied=test,matches,false end
    end
   end
  end
 end
 if not best or tied then return end
 -- Do not jump to a duplicate thumbnail when the live board still fits.
 if active>=best.priority then
  local observed=Vision.snapshot(g,list,labels)
  if same(b,observed) or observed and Vision.link(b,observed) then return end
 end
 return best,unchanged
end
-- Explicit recovery for a flat, static diagram without visible square labels.
-- A manual grid never reads changing positions or simulates input.
function Vision.calibrate(x0,y0,x1,y1,w,h,side)
 local dx,dy=x1-x0,y1-y0
 local d=(dx+dy)/14
 if dx<0 or dy<0 or d<12 or A(dx-dy)>.48*d+1 then return end
 local x,y=(x0+x1-7*d)*.5,(y0+y1-7*d)*.5
 if x<.35*d or y<.35*d or x+7.35*d>w or y+7.35*d>h then return end
 return {x=x,y=y,d=d,s=side==-1 and -1 or 1,textOnly=true,ruler=true,manual=true,
  both=true,fixed=true,source="Привязка FEN"}
end
function Vision.settle(state,grid,b,labels,now)
 if not grid or not b then state.signals=nil;return end
 local signals=state.signals
 if not signals or signals.grid~=grid or signals.board~=b then
  signals={grid=grid,board=b};state.signals=signals
 end
 local function check(k,current,delay)
  local v=labels[k]
  if not v or v==current then signals[k]=nil;return end
  local t=signals[k]
  if not t or t.value~=v then t={value=v,since=now};signals[k]=t end
  if now-t.since<delay then labels[k]=nil end
 end
 check("turn",b.s,.10)
 check("player",grid.player,.15)
 check("orientation",grid.s,.15)
end
-- A log can briefly revert while the client rebuilds its move list.
-- Return no evidence while a change is pending, never the stale board.
function Vision.logFrame(state,grid,b,record,now)
 if not grid or not b or not record then state.logChange=nil;return record end
 local k=key(record)
 if k==key(b) and (b.half or 0)==(record.half or 0) and same(b,record) then
  state.logChange=nil;return record
 end
 local t=state.logChange
 if not t or t.grid~=grid or t.board~=b or t.k~=k or t.half~=record.half then
  state.logChange={grid=grid,board=b,k=k,half=record.half,since=now}
  return
 end
 local rollback=record.ply and b.ply and record.ply<=b.ply
 if now-t.since>=(rollback and .16 or .055) then return record end
end
function Vision.history(labels,raw)
 if type(raw)~="string" or #raw>8192 then return end
 local t=raw:match("^%s*(.-)%s*$")
 t=t:gsub("^[Pp]osition%s+",""):gsub("^[Ff][Ee][Nn]%s*:?%s*","")
 if t:find("/",1,true) and #t<180 and fen(t) then
  labels[#labels+1]={raw=t,t=t:lower(),x=0,y=0}
 elseif t:match("^1%.") then
  labels[#labels+1]={raw=t,t=t:lower(),x=0,y=0}
 else
  t=t:lower():gsub("^startpos%s+moves%s+","")
  if t:match("^[a-h][1-8][a-h][1-8]") then labels.uci=t end
 end
end
local find=Vision.find
-- Opening reference computed offline with Stockfish 17.1. A stored
-- variation is never counted as search depth on the device.
do
 local index={}
 local records={
  {"",{"e2e4", "e7e5", "g1f3"},40,14},
  {"e2e4",{"e7e5", "g1f3", "b8c6"},-30,14},
  {"e2e4d7d5",{"e4d5", "g8f6", "d2d4"},64,16},
  {"e2e4d7d5e4d5",{"g8f6", "d2d4", "f6d5"},-69,16},
  {"e2e4d7d5e4d5d8d5",{"b1c3", "d5d8", "d2d4"},73,16},
  {"e2e4d7d5e4d5d8d5b1c3",{"d5d8", "d2d4", "g7g6"},-84,16},
  {"e2e4d7d5e4d5d8d5b1c3d5a5",{"d2d4", "g8f6", "c1d2"},70,16},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4",{"g8f6", "c1d2", "a5b6"},-85,16},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6",{"g1f3", "c8f5", "f3e5"},72,16},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3",{"g7g6", "f1c4", "f8g7"},-75,16},
  {"e2e4d7d5e4d5g8f6",{"f1b5", "c8d7", "b5c4"},64,16},
  {"e2e4d7d5e4d5g8f6d2d4",{"f6d5", "g1f3", "c8f5"},-60,16},
  {"e2e4d7d5e4d5g8f6d2d4f6d5",{"c2c4", "d5f6", "g1f3"},71,16},
  {"e2e4e7e5",{"g1f3", "b8c6", "f1b5"},33,14},
  {"d2d4",{"d7d5", "c2c4", "e7e6"},-20,14},
  {"e2e4e7e5g1f3",{"b8c6", "b1c3", "g8f6"},-41,14},
  {"e2e4e7e5g1f3b8c6",{"f1b5", "a7a6", "b5a4"},39,14},
  {"e2e4c7c5",{"g1f3", "d7d6", "d2d4"},44,14},
  {"e2e4c7c5g1f3",{"d7d6", "b1c3", "e7e5"},-29,14},
  {"d2d4g8f6",{"c2c4", "e7e6", "b1c3"},26,14},
  {"d2d4g8f6c2c4",{"e7e6", "b1c3", "d7d5"},-33,14},
  {"d2d4d7d5",{"c2c4", "e7e6", "g1f3"},24,14},
  {"d2d4d7d5c2c4",{"e7e6", "b1c3", "g8f6"},-34,14},
  {"e2e4c7c5g1f3d7d6",{"d2d4", "c5d4", "f3d4"},38,14},
  {"e2e4e7e6",{"d2d4", "d7d5", "b1c3"},45,14},
  {"e2e4c7c6",{"g1f3", "d7d6", "d2d4"},62,14},
  {"e2e4e7e6d2d4",{"d7d5", "b1c3", "g8f6"},-39,14},
  {"e2e4c7c6d2d4",{"d7d6", "g1f3", "b8d7"},-64,14},
  {"e2e4c7c6d2d4d7d5",{"e4e5", "c6c5", "g1f3"},43,14},
  {"c2c4",{"e7e5", "d2d3", "g8f6"},-9,14},
  {"e2e4e7e6d2d4d7d5",{"b1c3", "g8f6", "c1g5"},47,14},
  {"g1f3",{"d7d5", "d2d4", "g8f6"},-27,14},
  {"d2d4g8f6c2c4g7g6",{"g1f3", "f8g7", "b1c3"},34,14},
  {"e2e4c7c5g1f3b8c6",{"d2d4", "c5d4", "f3d4"},41,14},
  {"d2d4g8f6c2c4e7e6",{"g1f3", "d7d5", "c4d5"},17,14},
  {"d2d4d7d5c2c4e7e6",{"b1c3", "f8e7", "g1f3"},29,14},
  {"e2e4c7c5b1c3",{"e7e6", "g1f3", "b8c6"},-40,14},
  {"g1f3d7d5",{"e2e3", "e7e6", "d2d4"},18,14},
  {"b2b3",{"e7e5", "c1b2", "b8c6"},25,14},
  {"e2e4e7e5g1f3g8f6",{"d2d4", "f6e4", "f3e5"},58,14},
  {"e2e4c7c5g1f3e7e6",{"b1c3", "b8c6", "d2d4"},39,14},
  {"d2d4d7d5c2c4c7c6",{"g1f3", "g8f6", "e2e3"},37,14},
  {"c2c4e7e5",{"d2d3", "g8f6", "g1f3"},21,14},
  {"c2c4c7c5",{"g1f3", "g7g6", "e2e3"},20,14},
  {"g1f3d7d5g2g3",{"g7g6", "f1g2", "g8f6"},-20,14},
  {"g2g3",{"e7e5", "c2c4", "c7c6"},-7,14},
  {"e2e4e7e5b1c3",{"b8c6", "g1f3", "g8f6"},-25,14},
  {"e2e4d7d6",{"d2d4", "g8f6", "b1c3"},47,14},
  {"d2d4g8f6c2c4c7c5",{"d4d5", "g7g6", "b1c3"},68,14},
  {"c2c4e7e5b1c3",{"g8f6", "e2e3", "f8b4"},-4,14},
  {"g1f3g8f6",{"d2d4", "d7d5", "c2c4"},29,14},
  {"d2d4g8f6g1f3",{"d7d5", "c2c4", "e7e6"},-25,14},
  {"e2e4e7e5f1c4",{"g8f6", "b1c3", "f8c5"},1,14},
  {"e2e4e7e5g1f3b8c6f1b5",{"a7a6", "b5a4", "g8f6"},-35,14},
  {"e2e4e7e5g1f3b8c6f1c4",{"g8f6", "d2d3", "f8c5"},-29,14},
  {"e2e4c7c5g1f3d7d6d2d4",{"c5d4", "d1d4", "b8c6"},-6,14},
  {"e2e4c7c5g1f3d7d6d2d4c5d4",{"f3d4", "g8f6", "b1c3"},43,14},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4",{"g8f6", "b1c3", "a7a6"},-42,14},
  {"e2e4e7e5g1f3b8c6f1b5a7a6",{"b5a4", "g8f6", "e1g1"},36,14},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6",{"b1c3", "b8c6", "c1g5"},47,14},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3",{"a7a6", "c1g5", "b8d7"},-39,14},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4",{"g8f6", "e1g1", "f8e7"},-32,14},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6",{"d2d3", "d7d6", "c2c3"},29,14},
  {"e2e4e7e5g1f3b8c6f1c4f8c5",{"e1g1", "d7d6", "c2c3"},29,14},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3",{"g8f6", "d2d3", "d7d6"},-24,14},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6",{"d2d4", "e5d4", "c3d4"},16,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6",{"b1c3", "f8c5", "d2d3"},27,14},
  {"d2d4g8f6c2c4g7g6b1c3",{"d7d5", "g1f3", "f8g7"},-32,14},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1",{"f8e7", "d2d3", "b7b5"},-44,14},
  {"d2d4d7d5c2c4e7e6b1c3",{"g8f6", "c1g5", "f8e7"},-29,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6",{"c1g5", "f8e7", "e2e3"},30,14},
  {"d2d4g8f6c2c4g7g6b1c3f8g7",{"e2e4", "d7d6", "f1e2"},48,14},
  {"e2e4c7c6d2d4d7d5e4d5",{"c6d5", "g1f3", "g8f6"},-29,14},
  {"e2e4c7c6d2d4d7d5e4d5c6d5",{"c2c4", "g8f6", "b1c3"},23,14},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3",{"d7d6", "a2a4", "a7a5"},-18,14},
  {"e2e4c7c5g1f3b8c6d2d4",{"c5d4", "f3d4", "e7e5"},-35,14},
  {"e2e4c7c5g1f3b8c6d2d4c5d4",{"f3d4", "e7e5", "d4b5"},38,14},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4",{"g7g6", "c1e3", "f8g7"},-35,14},
  {"e2e4c7c5g1f3e7e6d2d4",{"c5d4", "f3d4", "g8f6"},-32,14},
  {"e2e4c7c5g1f3e7e6d2d4c5d4",{"f3d4", "a7a6", "f1d3"},58,14},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4",{"g8f6", "b1c3", "b8c6"},-37,14},
  {"e2e4c7c6d2d4d7d5e4e5",{"c8f5", "g2g4", "f5d7"},-33,14},
  {"e2e4e7e5g1f3b8c6d2d4",{"e5d4", "f3d4", "g8f6"},-27,14},
  {"e2e4e7e6d2d4d7d5b1c3",{"g8f6", "c1g5", "d5e4"},-51,14},
  {"e2e4c7c6d2d4d7d5e4e5c8f5",{"g1f3", "e7e6", "f1e2"},37,14},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4",{"e8g8", "f1e2", "d7d6"},-44,14},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6",{"g1f3", "e8g8", "h2h3"},49,14},
  {"d2d4g8f6c2c4e7e6b1c3",{"d7d5", "c1g5", "f8e7"},-30,14},
  {"d2d4g8f6c2c4e7e6b1c3f8b4",{"e2e3", "c7c5", "f1d3"},23,14},
  {"e2e4e7e5g1f3b8c6b1c3",{"g8f6", "d2d4", "e5d4"},-25,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3",{"f8c5", "b1c3", "e8g8"},-22,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5",{"c2c3", "d7d6", "e1g1"},12,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1",{"d7d6", "a2a4", "a7a6"},-16,14},
  {"e2e4e7e5g1f3g8f6f3e5",{"d7d6", "e5f3", "f6e4"},-40,14},
  {"e2e4e7e5g1f3b8c6d2d4e5d4",{"f3d4", "g8f6", "d4c6"},40,14},
  {"e2e4e7e5g1f3b8c6f1b5g8f6",{"d2d3", "d7d6", "c2c3"},22,14},
  {"e2e4e7e6d2d4d7d5e4e5",{"c7c5", "c2c3", "d8b6"},-30,14},
  {"e2e4e7e6d2d4d7d5e4e5c7c5",{"c2c3", "d8b6", "g1f3"},42,14},
  {"e2e4g8f6",{"e4e5", "f6d5", "d2d4"},54,14},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3",{"e8g8", "c1e3", "e7e5"},-48,14},
  {"d2d4g8f6c2c4c7c5d4d5",{"d7d6", "b1c3", "g7g6"},-88,14},
  {"d2d4f7f5",{"c1g5", "g7g6", "e2e3"},50,14},
  {"d2d4f7f5g2g3",{"g8f6", "c2c4", "e7e6"},-57,14},
  {"c2c4e7e5b1c3g8f6",{"g1f3", "b8c6", "a2a3"},0,14},
  {"g1f3d7d5g2g3g8f6",{"d2d4", "g7g6", "c2c4"},21,14},
  {"g1f3d7d5g2g3g8f6f1g2",{"c7c5", "e1g1", "b8c6"},-29,14},
  {"e2e4e7e5g1f3b8c6b1c3g8f6",{"f1b5", "f8b4", "e1g1"},17,14},
  {"e2e4c7c5g1f3b8c6f1b5",{"e7e6", "b5c6", "b7c6"},-38,14},
  {"e2e4c7c5g1f3b8c6f1b5g7g6",{"e1g1", "f8g7", "d2d3"},24,14},
  {"e2e4c7c5b1c3b8c6",{"g1f3", "e7e5", "f1c4"},38,14},
  {"e2e4c7c5b1c3b8c6g2g3",{"g7g6", "g1f3", "f8g7"},12,14},
  {"e2e4c7c5b1c3b8c6g2g3g7g6",{"g1f3", "f8g7", "f1g2"},-8,14},
  {"e2e4b8c6",{"d2d4", "d7d5", "e4e5"},46,14},
  {"d2d4g8f6g1f3g7g6",{"c2c4", "f8g7", "b1c3"},23,14},
  {"d2d4g8f6g1f3g7g6c1f4",{"f8g7", "b1d2", "c7c5"},-13,14},
  {"e2e4e7e5g1f3g8f6f3e5d7d6",{"e5f3", "f6e4", "d2d4"},42,14},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3",{"f6e4", "d2d4", "d6d5"},-39,14},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4",{"d2d4", "d6d5", "f1d3"},53,14},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4",{"d6d5", "f1d3", "f8d6"},-43,14},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4",{"g8f6", "d4c6", "b7c6"},-36,14},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6",{"b1c3", "d7d6", "c1g5"},49,14},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3",{"e7e5", "d4b5", "d7d6"},-39,14},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6",{"b1c3", "d7d6", "c1e3"},58,14},
  {"e2e4e7e6d2d4d7d5e4e5c7c5c2c3",{"b8c6", "g1f3", "c8d7"},-34,14},
  {"e2e4e7e6d2d4d7d5e4d5",{"e6d5", "f1d3", "f8d6"},-15,14},
  {"e2e4e7e6d2d4d7d5e4d5e6d5",{"g1f3", "g8f6", "f1d3"},23,14},
  {"e2e4d7d6d2d4",{"e7e5", "c2c3", "f8e7"},-48,14},
  {"e2e4g8f6e4e5",{"f6d5", "g1f3", "d7d6"},-63,14},
  {"e2e4g8f6e4e5f6d5",{"g1f3", "d7d6", "c2c4"},60,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5",{"f8e7", "e2e3", "e8g8"},-30,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7",{"e2e3", "e8g8", "g1f3"},24,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3",{"h7h6", "g5h4", "e8g8"},-27,14},
  {"d2d4d7d5c2c4c7c6g1f3",{"g8f6", "b1c3", "d5c4"},-32,14},
  {"d2d4d7d5c2c4c7c6g1f3g8f6",{"b1c3", "d5c4", "a2a4"},36,14},
  {"d2d4d7d5c2c4c7c6g1f3g8f6b1c3",{"d5c4", "a2a4", "c8f5"},-24,14},
  {"d2d4d7d5c2c4d5c4",{"e2e4", "e7e5", "g1f3"},36,14},
  {"d2d4d7d5c1f4",{"c7c5", "d4c5", "e7e6"},-13,14},
  {"d2d4g8f6c2c4c7c5d4d5e7e6",{"b1c3", "g7g6", "e2e4"},77,14},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3",{"d7d6", "e2e4", "g7g6"},-87,14},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5",{"c4d5", "d7d6", "e2e4"},91,14},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5",{"d7d6", "g1f3", "g7g6"},-83,14},
  {"d2d4f7f5g2g3g8f6",{"c2c4", "e7e6", "g1f3"},49,14},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4",{"e5d4", "c3d4", "c5b4"},-20,14},
  {"e2e4e7e5d2d4",{"e5d4", "g1f3", "f8b4"},-19,14},
  {"e2e4c7c5b1c3b8c6g2g3g7g6f1g2",{"d7d6", "d2d3", "f8g7"},15,14},
  {"e2e4c7c5d2d4",{"c5d4", "g1f3", "e7e5"},-23,14},
  {"e2e4d7d5e4d5d8d5b1c3d5d6",{"g1f3", "g8f6", "d2d4"},96,14},
  {"d2d4g8f6g1f3g7g6c1f4f8g7",{"c2c3", "e8g8", "e2e3"},11,14},
  {"d2d4g8f6c2c4e7e6g1f3",{"d7d5", "b1c3", "c7c5"},-20,14},
  {"d2d4d7d6",{"e2e4", "g8f6", "b1c3"},48,14},
  {"g2g3d7d5",{"g1f3", "g8f6", "f1g2"},16,14},
  {"b2b3d7d5",{"g1f3", "g8f6", "c1b2"},10,14},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3",{"f8c5", "d2d3", "c5a7"},-23,14},
  {"g1f3g8f6g2g3",{"d7d5", "f1g2", "c7c5"},-25,14},
  {"e2e4e7e5b1c3g8f6",{"g1f3", "b8c6", "d2d4"},25,14},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3",{"g8f6", "d4b5", "f8b4"},-58,14},
  {"e2e4c7c5c2c3",{"e7e6", "d2d4", "d7d5"},-40,14},
  {"e2e4e7e6d2d4d7d5b1c3f8b4",{"e4e5", "c7c5", "a2a3"},63,14},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5",{"c7c5", "d1g4", "e8f8"},-74,14},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5",{"a2a3", "b4c3", "b2c3"},53,14},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3",{"b4c3", "b2c3", "d8c7"},-63,14},
  {"e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6",{"g1f3", "g8e7", "b1a3"},36,14},
  {"e2e4e7e6d2d4d7d5e4d5e6d5f1d3",{"g8f6", "g1f3", "f8d6"},-17,14},
  {"e2e4c7c6d2d4d7d5b1c3",{"d5e4", "c3e4", "g8f6"},-22,14},
  {"e2e4c7c6d2d4d7d5b1c3d5e4",{"c3e4", "g8f6", "e4f6"},26,14},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4",{"g8f6", "e4f6", "e7f6"},-16,14},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5",{"e4g3", "f5g6", "g1e2"},30,14},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3",{"f5g6", "g1h3", "e7e6"},-28,14},
  {"e2e4d7d6d2d4g8f6",{"b1c3", "e7e5", "g1f3"},40,14},
  {"e2e4d7d6d2d4g8f6b1c3",{"e7e5", "g1f3", "b8c6"},-58,14},
  {"e2e4d7d6d2d4g8f6b1c3g7g6",{"c1e3", "c7c6", "f1d3"},73,14},
  {"e2e4g8f6e4e5f6d5d2d4",{"d7d6", "c2c4", "d5b6"},-65,14},
  {"d2d4d7d5c2c4d5c4g1f3",{"a7a6", "e2e3", "g8f6"},-26,14},
  {"d2d4d7d5c2c4d5c4g1f3g8f6",{"e2e3", "c8e6", "b1d2"},41,14},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3",{"a7a6", "f1c4", "e7e6"},-52,14},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6",{"f1c4", "c7c5", "e1g1"},31,14},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4",{"c7c5", "e1g1", "a7a6"},-34,14},
  {"d2d4d7d5c1f4g8f6",{"e2e3", "e7e6", "g1f3"},16,14},
  {"d2d4d7d5c1f4g8f6e2e3",{"e7e6", "g1f3", "f8d6"},-20,14},
  {"d2d4d7d5c1f4g8f6e2e3c7c5",{"b1c3", "a7a6", "g1f3"},11,14},
  {"d2d4d7d5c1f4g8f6e2e3c7c5c2c3",{"b8c6", "b1d2", "c8f5"},-10,14},
  {"d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6",{"g1f3", "d8b6", "d1c2"},10,14},
  {"d2d4g8f6c2c4e7e6b1c3f8b4e2e3",{"c7c5", "g1f3", "e8g8"},-17,14},
  {"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8",{"c1d2", "d7d5", "a2a3"},18,14},
  {"d2d4f7f5g2g3g8f6f1g2",{"e7e6", "c2c4", "f8e7"},-48,14},
  {"d2d4f7f5g2g3g8f6f1g2g7g6",{"c2c4", "f8g7", "b1c3"},64,14},
  {"d2d4f7f5g2g3g8f6f1g2g7g6g1f3",{"f8g7", "c2c4", "a7a5"},-61,14},
  {"d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7",{"c2c4", "e8g8", "e1g1"},57,14},
  {"c2c4e7e5b1c3g8f6g1f3",{"b8c6", "g2g3", "d7d5"},-5,14},
  {"c2c4e7e5b1c3g8f6g1f3b8c6",{"e2e4", "f8b4", "d2d3"},6,14},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3",{"d7d5", "c4d5", "f6d5"},-13,14},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5",{"c4d5", "f6d5", "f1g2"},22,14},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5",{"f6d5", "f1g2", "d5f6"},-24,14},
  {"c2c4c7c5g1f3",{"g7g6", "b1c3", "f8g7"},-19,14},
  {"f2f4",{"d7d5", "e2e3", "c7c5"},23,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5",{"d7d5", "e4d5", "c6a5"},-22,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5",{"e4d5", "c6a5", "c4b5"},55,14},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5",{"c6a5", "c4b5", "c8d7"},-26,14},
  {"e2e4e7e5g1f3b8c6b1c3g8f6f1b5",{"f8b4", "e1g1", "e8g8"},-15,14},
  {"e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4",{"e1g1", "e8g8", "b5c6"},16,14},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6",{"d4c6", "b7c6", "f1d3"},28,14},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6",{"b7c6", "b1c3", "f8b4"},-19,14},
  {"e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7",{"g1f3", "e7e6", "e1g1"},-8,14},
  {"e2e4c7c5g1f3g7g6",{"c2c3", "d7d5", "e4d5"},55,14},
  {"e2e4c7c6d2d4d7d5e4d5c6d5c2c4",{"g8f6", "b1c3", "e7e6"},-27,14},
  {"e2e4c7c6d2d4d7d5e4d5c6d5f1d3",{"b8c6", "c2c3", "g8f6"},-36,14},
  {"e2e4d7d5e4d5d8d5b1c3d5d6d2d4",{"g8f6", "g1f3", "g7g6"},-83,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5",{"e6d5", "c1g5", "c7c6"},-30,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5",{"c1g5", "c7c6", "e2e3"},29,14},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5",{"c7c6", "e2e3", "c8f5"},-32,14},
  {"d2d4d7d5c2c4e7e5",{"d4e5", "g8e7", "g1f3"},61,14},
  {"d2d4d7d5c2c4e7e5d4e5",{"d5c4", "d1d8", "e8d8"},-59,14},
  {"d2d4d7d5c2c4e7e5d4e5d5d4",{"g1f3", "b8c6", "b1d2"},74,14},
  {"d2d4g8f6g1f3g7g6c1f4f8g7e2e3",{"d7d6", "h2h3", "c7c5"},-6,14},
  {"d2d4c7c5",{"d4d5", "d7d6", "c2c4"},47,14},
  {"d2d4c7c5d4d5",{"d7d6", "g1f3", "g8f6"},-76,14},
  {"g2g3d7d5f1g2",{"e7e5", "d2d3", "g8f6"},38,14},
  {"e2e4c7c5g1f3b8c6f1b5g7g6b5c6",{"b7c6", "d2d4", "f8g7"},-23,14},
  {"e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6",{"h2h3", "f8g7", "d2d3"},50,14},
  {"c2c4c7c5b1c3",{"g7g6", "e2e3", "f8g7"},-16,14},
  {"b2b3d7d5c1b2",{"e7e6", "g1f3", "g8f6"},10,14},
  {"e2e4c7c6d2d4d7d5e4e5c8f5b1c3",{"e7e6", "g1f3", "c6c5"},-36,14},
  {"e2e4e7e5g1f3d7d6",{"d2d4", "e5d4", "f3d4"},47,14},
  {"e2e4e7e5g1f3b8c6f1b5g8f6e1g1",{"f6e4", "f1e1", "e4d6"},-30,14},
  {"e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4",{"f1e1", "e4d6", "b5a4"},38,14},
  {"e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4",{"e4d6", "b5c6", "d7c6"},-23,14},
  {"e2e4e7e5f2f4",{"e5f4", "g1f3", "g7g5"},64,14},
  {"e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3",{"c8d7", "f1e2", "g8e7"},-34,14},
  {"e2e4g7g6",{"d2d4", "d7d6", "g1f3"},65,14},
  {"e2e4g8f6e4e5f6d5d2d4d7d6",{"c2c4", "d5b6", "f2f4"},78,14},
  {"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3",{"d7d5", "g1e2", "d5c4"},-24,14},
  {"c2c4c7c5g1f3b8c6",{"b1c3", "g7g6", "g2g3"},25,14},
  {"g1f3d7d5g2g3g8f6f1g2e7e6",{"c2c4", "b8c6", "d2d4"},42,14},
 }
 local positions={[""]=start()}
 local function build(path)
  if positions[path] then return positions[path] end
  local b=play(build(path:sub(1,-5)),{square(path:sub(-4,-3)),square(path:sub(-2))})
  positions[path]=b
  return b
 end
 for _,row in ipairs(records) do
  local b=build(row[1])
  index[key(b)]={position=b,options={{row[2],row[3],row[4]}},engine="17.1"}
 end
 -- Offline Stockfish 19 scores from the mover's point of view. Depth and
 -- seldepth here belong to the stored analysis, never to the live search.
 local fresh={
  {"e2e4",{{"c7c5","g1f3"},-29,18,31},{{"e7e5","g1f3","b8c6","f1b5","a7a6","b5a4"},-31,18,28},{{"c7c6","d2d4","d7d5","e4e5","c6c5","d4c5"},-42,18,28}},
  {"",{{"e2e4","c7c5"},31,19,30}},
  {"d2d4",{{"g8f6","c2c4","e7e6","b1c3","f8b4","g1f3"},-23,18,30},{{"d7d5","c2c4"},-26,18,25},{{"e7e6","e2e4","d7d5","b1c3","g8f6","c1g5"},-38,17,27}},
  {"c2c4",{{"e7e5","g2g3","g8f6","f1g2","d7d5","c4d5"},-16,18,30},{{"e7e6","d2d4","g8f6","g1f3","d7d5","b1c3"},-23,18,24},{{"g8f6","g1f3"},-28,18,26}},
  {"g1f3",{{"e7e6","d2d4","g8f6","c2c4","d7d5","g2g3"},-27,18,28},{{"d7d5","d2d4","e7e6","c2c4","g8f6","g2g3"},-27,18,26},{{"g8f6"},-31,18,23}},
  {"b2b3",{{"e7e5","c1b2"},16,19,27},{{"c7c5","c1b2","g8f6","c2c4","b8c6","g1f3"},4,18,29},{{"g8f6","c1b2","c7c5","c2c4","b8c6","g1f3"},2,18,26}},
  {"g2g3",{{"e7e5","c2c4"},-19,19,28},{{"d7d5","g1f3","g7g6","f1g2","f8g7","d2d4"},-19,18,26},{{"g7g6","f1g2","f8g7","d2d4","d7d5","g1f3"},-19,18,22}},
  {"f2f4",{{"g8f6","g1f3","c7c5","c2c4","e7e6","g2g3"},23,18,22},{{"d7d5","g1f3","g7g6","d2d4","f8g7","c2c4"},23,18,27}},
  {"b1c3",{{"d7d5","d2d4","g8f6","c1f4","a7a6","e2e3"},2,19,25}},
  {"c2c3",{{"g8f6","d2d4"},-7,17,25}},
  {"b2b4",{{"e7e5","a2a3"},33,17,28}},
  {"g1h3",{{"e7e5","d2d4"},62,17,27}},
  {"b1a3",{{"e7e5","c2c4"},69,17,28}},
  {"h2h3",{{"e7e5","e2e4","g8f6","b1c3","f8b4","a2a3"},9,19,30}},
  {"f2f3",{{"e7e5","e2e3"},68,16,31}},
  {"e2e3",{{"d7d5","d2d4","e7e6","g1f3","g8f6","f1e2"},-10,19,22}},
  {"d2d3",{{"g8f6","e2e4"},2,17,24}},
  {"a2a3",{{"e7e5","c2c4","g8f6","b1c3","c7c6","e2e4"},4,19,29}},
  {"h2h4",{{"e7e5","c2c4"},42,17,32}},
  {"g2g4",{{"d7d5","h2h3","e7e5","d2d4","e5d4","d1d4"},129,17,25}},
  {"a2a4",{{"e7e5","e2e4"},9,18,29}},
  {"e2e4e7e5",{{"g1f3","b8c6"},37,18,24}},
  {"e2e4e7e5g1f3b8c6",{{"f1b5","g8f6"},29,18,25}},
  {"e2e4c7c5",{{"g1f3","b8c6"},33,17,26}},
  {"d2d4g8f6",{{"c2c4","e7e6"},28,18,28}},
  {"d2d4d7d5",{{"c2c4","e7e6"},20,18,28}},
  {"e2e4e7e5g1f3",{{"b8c6","f1b5","g8f6","e1g1","f6e4","f1e1"},-22,18,30}},
  {"e2e4e7e6",{{"d2d4","d7d5"},46,18,30}},
  {"e2e4c7c6",{{"d2d4","d7d5","e4e5","c8f5","c2c4","e7e6"},29,16,25}},
  {"e2e4c7c5g1f3d7d6",{{"d2d4","g8f6"},45,16,27}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6",{{"b5a4","g8f6"},33,17,29}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5",{{"e1g1","g8f6"},7,16,21}},
  {"d2d4d7d5c2c4e7e6",{{"b1c3","g8f6"},27,18,21}},
  {"d2d4g8f6c2c4g7g6",{{"g1f3","f8g7"},31,18,27}},
  {"d2d4g8f6c2c4e7e6",{{"g1f3","d7d5"},21,17,28}},
  {"c2c4e7e5",{{"g2g3","g8f6","f1g2","d7d5","c4d5","f6d5"},9,20,30}},
  {"g1f3d7d5",{{"d2d4","g8f6","c2c4","e7e6","g2g3","d5c4"},18,19,28}},
  {"d2d4d7d5c1f4g8f6",{{"e2e3","c7c5"},7,18,24}},
  {"e2e4c7c5g1f3",{{"b8c6","f1b5","g7g6","b5c6","b7c6","e1g1"},-34,17,27}},
  {"d2d4g8f6c2c4",{{"e7e6","g2g3"},-20,18,22}},
  {"d2d4d7d5c2c4",{{"d5c4","g1f3"},-18,19,29}},
  {"e2e4e7e5g1f3b8c6f1c4",{{"g8f6","d2d3"},-23,19,22}},
  {"e2e4e7e5g1f3b8c6f1b5",{{"a7a6","b5a4"},-32,18,31}},
  {"e2e4e7e6d2d4",{{"d7d5","b1c3","g8f6","e4e5","f6d7","f2f4"},-43,19,31}},
  {"e2e4c7c6d2d4",{{"d7d5","e4e5"},-31,16,30}},
  {"e2e4e7e6d2d4d7d5",{{"b1c3","g8f6"},36,19,28}},
  {"e2e4c7c6d2d4d7d5",{{"e4e5","c8f5"},31,15,31}},
  {"e2e4c7c5g1f3d7d6d2d4",{{"c5d4","f3d4","g8f6","b1c3","a7a6","f2f3"},-44,18,28}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4",{{"f3d4","g8f6"},26,16,31}},
  {"e2e4d7d5",{{"e4d5","d8d5"},74,18,28}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4",{{"g8f6","e1g1"},-39,18,31}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4",{{"g8f6","b1c3"},-33,18,32}},
  {"e2e4d7d5e4d5",{{"g8f6","d2d4","f6d5","g1f3","c8f5","f1d3"},-59,19,40}},
  {"e2e4c7c5b1c3",{{"b8c6","g1e2"},-26,18,24}},
  {"e2e4c7c5g1f3b8c6",{{"f1b5","g7g6"},32,17,29}},
  {"d2d4d7d5c2c4e7e6b1c3",{{"g8f6","c1g5"},-18,18,25}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6",{{"e1g1","f6e4"},31,17,33}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3",{{"g8f6","d2d3","a7a5","e1g1","d7d6","f1e1"},-20,18,22}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6",{{"b1c3","a7a6"},33,17,28}},
  {"c2c4e7e5b1c3",{{"g8f6","g1f3"},-2,18,29}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3",{{"a7a6","f2f3"},-41,17,24}},
  {"e2e4d7d5e4d5d8d5",{{"b1c3","d5d8"},75,16,22}},
  {"d2d4g8f6c2c4g7g6b1c3",{{"d7d5","g1f3"},-24,17,24}},
  {"g1f3d7d5g2g3",{{"g7g6","d2d4"},-11,19,30}},
  {"d2d4g8f6g1f3",{{"d7d5","c2c4","d5c4","e2e3","e7e6","f1c4"},-21,21,31}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6",{{"d2d3","f8c5"},21,22,26}},
  {"e2e4d7d5e4d5d8d5b1c3",{{"d5d8","d2d4","g8f6","g1f3","g7g6","f1e2"},-70,18,26}},
  {"d2d4d7d5c1f4",{{"e7e6","g1f3","g8f6","e2e3","c7c5","f1e2"},-9,18,20}},
  {"d2d4d7d5g1f3",{{"g8f6","c2c4"},-25,21,30}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6",{{"c4d5","e6d5"},20,19,27}},
  {"e2e4e7e5b1c3",{{"b8c6","g1f3"},-15,18,27}},
  {"e2e4e7e5c2c4",{{"f8c5","g1f3"},28,17,30}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6",{{"d2d3","a7a6"},16,17,25}},
  {"e2e4e7e5g1f3b8c6d2d4",{{"e5d4","f1c4"},-14,17,39}},
  {"d2d4g8f6c2c4e7e6b1c3",{{"f8b4","a2a3"},-11,17,27}},
  {"e2e4e7e5f1c4",{{"g8f6","d2d3"},1,17,28}},
  {"e2e4e7e5g1f3b8c6b1c3",{{"g8f6","d2d4"},-3,18,29}},
  {"e2e4e7e5g1f3g8f6",{{"f3e5","d7d6"},40,18,36}},
  {"e2e4c7c5g1f3e7e6",{{"d2d4","c5d4"},35,18,32}},
  {"d2d4d7d5c2c4c7c6",{{"g1f3","g8f6"},31,17,25}},
  {"e2e4e7e5d2d4",{{"e5d4","g1f3"},0,17,33}},
  {"e2e4c7c5d2d4",{{"c5d4","g1f3"},-10,18,28}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1",{{"a7a6","a2a4","e8g8","f1e1","c5a7","h2h3"},-18,18,25}},
  {"e2e4c7c5g1f3b8c6d2d4",{{"c5d4","f3d4"},-28,18,38}},
  {"e2e4c7c5g1f3e7e6d2d4",{{"c5d4","f3d4"},-37,17,34}},
  {"e2e4c7c5c2c3",{{"g8f6","e4e5","f6d5","d2d4","c5d4","c3d4"},-16,19,27}},
  {"e2e4d7d6d2d4",{{"g8f6","b1c3"},-39,17,26}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7",{{"e2e4","d7d6"},58,17,30}},
  {"d2d4g8f6c2c4c7c5",{{"d4d5","b7b5"},50,17,27}},
  {"d2d4f7f5",{{"c1g5","g7g6","b1c3","f8g7","g1f3","d7d5"},58,17,27}},
  {"c2c4e7e5b1c3g8f6",{{"g1f3","b8c6"},4,17,28}},
  {"e2e4c7c6d2d4d7d5e4d5",{{"c6d5","c2c4"},-14,19,21}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1",{{"f6e4","d2d4","b7b5","a4b3","d7d5","d4e5"},-23,18,30}},
  {"e2e4e7e5f2f4",{{"e5f4","g1f3"},48,17,32}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4",{{"f3d4","e7e6"},34,17,32}},
  {"e2e4c7c5g1f3e7e6d2d4c5d4",{{"f3d4","g8f6","b1c3","b8c6","d4c6","b7c6"},37,18,27}},
  {"e2e4e7e6d2d4d7d5b1c3",{{"g8f6","e4e5"},-36,17,27}},
  {"e2e4d7d6",{{"d2d4","g8f6","b1c3","e7e5","g1f3","b8d7"},58,19,27}},
  {"d2d4d7d5c1f4g8f6e2e3",{{"c7c5","d4c5"},-7,16,23}},
  {"d2d4f7f5g2g3",{{"e7e6","c2c4"},-49,18,25}},
  {"c2c4c7c5",{{"g1f3","g8f6"},25,18,22}},
  {"g1f3d7d5g2g3g8f6",{{"f1g2","g7g6","d2d4","f8g7","c2c4","c7c6"},14,17,26}},
  {"e2e4e7e5d1h5",{{"d7d6","f1c4"},35,18,26}},
  {"e2e4c7c6d2d4d7d5e4d5c6d5",{{"c2c4","g8f6","b1c3","g7g6","c4d5","f8g7"},22,18,34}},
  {"e2e4e7e5g1f3g8f6f3e5",{{"d7d6","e5f3"},-42,17,26}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4",{{"g7g6","c1e3","g8f6","b1c3","f8g7","d4b3"},-22,17,28}},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4",{{"a7a6","c2c4","g8f6","b1c3","f8b4","f1d3"},-44,16,26}},
  {"e2e4e7e6d2d4d7d5e4e5",{{"c7c5","c2c3"},-24,19,26}},
  {"e2e4c7c6d2d4d7d5e4e5",{{"c8f5","g1f3"},-30,17,26}},
  {"e2e4d7d5e4d5d8d5b1c3d5a5",{{"d2d4","c8f5"},77,18,32}},
  {"e2e4g8f6",{{"e4e5","f6d5"},78,18,29}},
  {"d2d4d7d5c2c4d5c4",{{"e2e4","e7e5"},26,18,28}},
  {"d2d4g8f6c2c4e7e6b1c3f8b4",{{"e2e3","e8g8"},20,16,21}},
  {"d2d4g8f6c2c4c7c5d4d5",{{"b7b5","c4b5","a7a6","e2e3","e7e6","d5e6"},-50,18,28}},
  {"g1f3d7d5g2g3g8f6f1g2",{{"g7g6","c2c4","c7c6","e1g1","d5c4","d1c2"},-20,20,23}},
  {"e2e4e7e5d1f3",{{"g8f6","f1c4","c7c6","b1c3","b7b5","c4b3"},38,18,30}},
  {"e2e4c7c5b1c3b8c6",{{"g1f3","e7e5"},24,19,18}},
  {"d2d4g8f6c1g5",{{"d7d5","g1f3"},2,17,23}},
  {"g1f3d7d5c2c4",{{"d5d4","b2b4"},3,17,24}},
  {"d2d4g8f6c1f4",{{"e7e6","e2e3"},-15,18,26}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3",{{"f8c5","b1c3","h7h6","a2a3","a7a6","c1e3"},-11,18,24}},
  {"e2e4e7e5g1f3b8c6d2d4e5d4",{{"f3d4","g8f6"},8,18,22}},
  {"e2e4e7e5g1f3b8c6f1b5g8f6",{{"e1g1","f6e4"},22,18,31}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6",{{"c1e3","f6g4"},20,15,32}},
  {"e2e4e7e6d2d4d7d5e4e5c7c5",{{"c2c3","b8c6"},28,17,28}},
  {"e2e4d7d6d2d4g8f6",{{"b1c3","e7e5"},50,18,28}},
  {"d2d4d7d5c2c4c7c6g1f3",{{"g8f6","e2e3"},-25,17,23}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4",{{"d7d6","f1e2"},-53,18,22}},
  {"d2d4f7f5g2g3g8f6",{{"f1g2","d7d5","g1h3","e7e6","e1g1","f8d6"},52,19,31}},
  {"c2c4e7e5b1c3g8f6g1f3",{{"b8c6","e2e3"},-7,18,26}},
  {"e2e4c7c5g1f3b8c6f1b5",{{"g7g6","e1g1","f8g7","b5c6","b7c6","f1e1"},-30,15,28}},
  {"e2e4c7c5b1c3b8c6g2g3",{{"g7g6","g1e2","f8g7","d2d3","g8f6","f1g2"},0,17,26}},
  {"d2d4g8f6g1f3g7g6",{{"c2c4","f8g7"},39,17,31}},
  {"d2d4g8f6c2c4e7e6g1f3",{{"d7d5","g2g3"},-23,15,25}},
  {"e2e4e7e5f1b5",{{"c7c6","b5e2"},29,15,28}},
  {"e2e4e7e6g1f3",{{"d7d5","e4d5"},-13,17,23}},
  {"e2e4e7e6b1c3",{{"d7d5","d2d4"},-33,17,27}},
  {"e2e4e7e6e4e5",{{"c7c5","g1f3"},23,17,23}},
  {"e2e4c7c6e4e5",{{"d7d6","e5d6"},3,16,26}},
  {"e2e4c7c6b1c3",{{"d7d5","d2d4"},-22,17,23}},
  {"e2e4c7c5f1b5",{{"a7a6","b5e2","b8c6","g1f3","g8f6","e4e5"},14,16,25}},
  {"e2e4c7c5g2g3",{{"g7g6","f1g2"},12,15,22}},
  {"e2e4c7c5f2f4",{{"e7e6","g1f3"},-4,13,23}},
  {"c2c4e7e5g2g3",{{"g8f6","f1g2"},-13,16,27}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3",{{"d7d6","b2b4"},-19,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6",{{"e1g1","a7a6"},17,16,22}},
  {"e2e4e7e5g1f3g8f6f3e5d7d6",{{"e5f3","f6e4","d2d4","d6d5","f1d3","f8d6"},43,17,22}},
  {"e2e4c7c6d2d4d7d5e4e5c8f5",{{"h2h4","h7h5"},26,14,22}},
  {"e2e4c7c6d2d4d7d5b1c3",{{"d5e4","c3e4"},-18,17,24}},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4",{{"c8f5","g1f3"},-70,14,26}},
  {"e2e4d7d6d2d4g8f6b1c3",{{"e7e5","g1f3"},-59,15,27}},
  {"e2e4g8f6e4e5",{{"f6d5","g1f3","d7d6","c2c4","d5b6","e5d6"},-54,17,21}},
  {"d2d4d7d5c2c4d5c4g1f3",{{"a7a6","e2e3"},-33,16,25}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6",{{"g1f3","e8g8"},45,14,23}},
  {"d2d4g8f6c2c4c7c5d4d5e7e6",{{"b1c3","g7g6"},78,16,29}},
  {"c2c4e7e5b1c3g8f6g1f3b8c6",{{"g2g3","f8b4"},9,16,26}},
  {"g1f3g8f6",{{"c2c4","c7c5"},16,15,25}},
  {"e2e4e7e5g1f3b8c6b1c3g8f6",{{"f1b5","f8d6"},11,15,20}},
  {"e2e4c7c5g1f3b8c6f1b5g7g6",{{"e1g1","f8g7"},34,16,26}},
  {"e2e4c7c5b1c3b8c6g2g3g7g6",{{"g1e2","f8g7"},-5,16,24}},
  {"d2d4g8f6g1f3g7g6c1f4",{{"f8g7","b1c3","d7d5","e2e3","e8g8","c3b5"},-2,15,22}},
  {"e2e4e7e5g1h3",{{"d7d5","d2d3"},94,15,30}},
  {"e2e4e7e5g1e2",{{"g8f6","b1c3","d7d5","e4d5","f6d5","g2g3"},24,17,21}},
  {"e2e4e7e5f1a6",{{"b8a6","g1f3","d7d6","e1g1","g8e7","d2d4"},766,15,16}},
  {"e2e4e7e5f1d3",{{"g8f6","b1c3"},19,16,22}},
  {"e2e4e7e5f1e2",{{"g8f6","g1f3"},9,16,27}},
  {"e2e4e7e5e1e2",{{"g8f6","b1c3","f8c5","e2e1","d7d5","e4d5"},145,17,24}},
  {"e2e4e7e5d1g4",{{"g8f6","g4e2"},96,15,23}},
  {"e2e4e7e5d1e2",{{"b8c6","g1f3"},37,15,23}},
  {"e2e4e7e5b1a3",{{"g8f6","a3c4"},87,15,26}},
  {"e2e4e7e5h2h3",{{"g8f6","b1c3"},17,15,24}},
  {"e2e4e7e5g2g3",{{"d7d5","e4d5"},64,17,31}},
  {"e2e4e7e5f2f3",{{"g8f6","d2d4"},79,14,23}},
  {"e2e4e7e5d2d3",{{"g8f6","g1f3","b8c6","g2g3","f8c5","f1g2"},12,16,21}},
  {"e2e4e7e5c2c3",{{"g8f6","d2d4"},26,15,19}},
  {"e2e4e7e5b2b3",{{"g8f6","b1c3"},68,14,26}},
  {"e2e4e7e5a2a3",{{"g8f6","b1c3"},7,15,19}},
  {"e2e4e7e5h2h4",{{"g8f6","b1c3","f8c5","g1f3","d7d6","c3a4"},46,16,27}},
  {"e2e4e7e5g2g4",{{"d7d5","d2d3","d5e4","b1c3","e4d3","f1d3"},167,16,26}},
  {"e2e4e7e5b2b4",{{"f8b4","g1f3"},157,15,31}},
  {"e2e4e7e5a2a4",{{"g8f6","b1c3"},13,16,19}},
  {"e2e4c7c5g1h3",{{"b8c6","d2d3"},37,15,17}},
  {"e2e4c7c5g1e2",{{"g8f6","b1c3"},-22,15,29}},
  {"e2e4c7c5f1a6",{{"b8a6","g1f3","g7g6","e1g1","d7d6","c2c3"},771,16,20}},
  {"e2e4c7c5f1c4",{{"e7e6","g1f3"},-5,14,18}},
  {"e2e4c7c5f1d3",{{"g7g6","g1f3"},7,15,23}},
  {"e2e4c7c5f1e2",{{"b8c6","g1f3","g8f6","b1c3","d7d6","h2h3"},-10,16,21}},
  {"e2e4c7c5e1e2",{{"g8f6","b1c3","b8c6","e2e1","e7e6","f1b5"},77,15,22}},
  {"e2e4c7c5d1h5",{{"d7d6","f1c4","g7g6","h5e2","a7a6","a2a4"},23,16,17}},
  {"e2e4c7c5d1g4",{{"g8f6","g4e2"},82,15,23}},
  {"e2e4c7c5d1f3",{{"b8c6","c2c3","a7a6","f3e2","g8f6","g1f3"},54,15,26}},
  {"e2e4c7c5d1e2",{{"b8c6","d2d3","g7g6","g2g3","f8g7","f1g2"},26,14,27}},
  {"e2e4c7c5b1a3",{{"d7d6","g2g3"},4,14,21}},
  {"e2e4c7c5e4e5",{{"b8c6","g1f3"},27,15,15}},
  {"e2e4c7c5h2h3",{{"g7g6","f1c4","d7d6","f2f4","e7e6","g1f3"},-13,15,25}},
  {"e2e4c7c5f2f3",{{"e7e6","f3f4"},33,15,20}},
  {"e2e4c7c5d2d3",{{"b8c6","g2g3","g7g6","f1g2","f8g7","g1e2"},-4,15,20}},
  {"e2e4c7c5b2b3",{{"b8c6","f1b5"},11,14,24}},
  {"e2e4c7c5a2a3",{{"g7g6","g1f3"},11,16,23}},
  {"e2e4c7c5h2h4",{{"b8c6","g1f3"},22,15,23}},
  {"e2e4c7c5g2g4",{{"d7d5","d2d3"},94,16,17}},
  {"e2e4c7c5c2c4",{{"d7d6","g1f3"},4,15,24}},
  {"e2e4c7c5b2b4",{{"c5b4","a2a3"},45,15,18}},
  {"e2e4c7c5a2a4",{{"b8c6","f1b5","g8f6","d2d3","g7g6","b5c6"},-4,16,20}},
  {"d2d4d7d5g1h3",{{"c7c5","e2e4"},60,15,21}},
  {"d2d4d7d5e1d2",{{"g8f6","c2c3","c7c5","d2e1","b8c6","g1f3"},82,15,25}},
  {"d2d4d7d5d1d3",{{"c7c5","e2e3"},48,14,23}},
  {"d2d4d7d5d1d2",{{"g8f6","g1f3"},37,14,23}},
  {"d2d4d7d5c1h6",{{"g8h6","d1d2","e7e6","g1f3","c7c6","b1c3"},809,17,21}},
  {"d2d4d7d5c1g5",{{"b8c6","g1f3"},9,15,19}},
  {"d2d4d7d5c1e3",{{"c7c5","c2c3"},27,15,24}},
  {"d2d4d7d5c1d2",{{"c7c5","e2e3","e7e6","g1f3","g8f6","c2c4"},13,18,25}},
  {"d2d4d7d5b1c3",{{"g8f6","c1f4"},3,16,22}},
  {"d2d4d7d5b1a3",{{"e7e6","e2e3"},34,15,20}},
  {"d2d4d7d5b1d2",{{"g8f6","g1f3"},1,16,23}},
  {"d2d4d7d5h2h3",{{"c7c5","e2e3","g8f6","g1f3","b8c6","a2a3"},2,16,22}},
  {"d2d4d7d5g2g3",{{"c7c5","g1f3","g8f6","f1g2","c5d4","e1g1"},3,16,20}},
  {"d2d4d7d5f2f3",{{"e7e6","b1c3"},53,14,25}},
  {"d2d4d7d5e2e3",{{"e7e6","c2c4","g8f6","g1f3","f8e7","b1c3"},-7,17,22}},
  {"d2d4d7d5c2c3",{{"e7e6","c1f4"},-10,17,19}},
  {"d2d4d7d5b2b3",{{"c7c5","e2e3","c5d4","e3d4","b8c6","g1f3"},20,17,23}},
  {"d2d4d7d5a2a3",{{"c7c6","e2e3","c8f5","c2c4","e7e6","f1d3"},6,15,22}},
  {"d2d4d7d5h2h4",{{"c7c5","c2c3"},42,16,24}},
  {"d2d4d7d5g2g4",{{"c8g4","c2c4"},193,15,25}},
  {"d2d4d7d5f2f4",{{"g8f6","g1f3"},42,14,23}},
  {"d2d4d7d5e2e4",{{"d5e4","b1c3"},61,17,27}},
  {"d2d4d7d5b2b4",{{"e7e5","d4e5"},77,17,27}},
  {"d2d4d7d5a2a4",{{"c8f5","c1f4","c7c5","g1f3","e7e6","e2e3"},6,15,24}},
  {"d2d4g8f6g1h3",{{"d7d5","h3g5"},54,16,23}},
  {"d2d4g8f6e1d2",{{"c7c5","e2e3"},93,16,30}},
  {"d2d4g8f6d1d3",{{"d7d5","e2e3"},31,13,28}},
  {"d2d4g8f6d1d2",{{"d7d5","e2e3","c7c5","g1f3","b8c6","c2c4"},35,17,24}},
  {"d2d4g8f6c1h6",{{"g7h6","b1c3","d7d5","f2f3","c7c5","d4c5"},755,15,21}},
  {"d2d4g8f6c1e3",{{"e7e6","g1f3"},8,13,27}},
  {"d2d4g8f6c1d2",{{"c7c5","d4c5"},25,15,22}},
  {"d2d4g8f6b1c3",{{"d7d5","g1f3","e7e6","c1g5","f8b4","e2e3"},6,15,19}},
  {"d2d4g8f6b1a3",{{"e7e6","g1f3"},29,17,21}},
  {"d2d4g8f6b1d2",{{"c7c5","e2e3"},1,16,28}},
  {"d2d4g8f6d4d5",{{"e7e6","d5e6"},25,14,24}},
  {"d2d4g8f6h2h3",{{"d7d5","g1f3","e7e6","e2e3","f8d6","c2c4"},4,17,21}},
  {"d2d4g8f6g2g3",{{"d7d5","g1f3"},-13,16,22}},
  {"d2d4g8f6f2f3",{{"d7d5","b1c3"},53,16,23}},
  {"d2d4g8f6e2e3",{{"e7e6","g1f3"},-8,18,27}},
  {"d2d4g8f6c2c3",{{"d7d5","g1f3","e7e6","c1f4","f8d6","e2e3"},-10,15,23}},
  {"d2d4g8f6b2b3",{{"d7d5","c1a3"},10,16,22}},
  {"d2d4g8f6a2a3",{{"d7d5","g1f3","e7e6","c1f4","c7c5","e2e3"},1,15,23}},
  {"d2d4g8f6h2h4",{{"d7d5","c2c3"},43,14,21}},
  {"d2d4g8f6g2g4",{{"f6g4","e2e4"},68,15,24}},
  {"d2d4g8f6f2f4",{{"d7d5","g1f3"},47,17,25}},
  {"d2d4g8f6e2e4",{{"f6e4","g1f3"},64,17,22}},
  {"d2d4g8f6b2b4",{{"d7d5","e2e3"},29,15,18}},
  {"d2d4g8f6a2a4",{{"e7e6","g1f3","c7c5","e2e3","d7d5","b2b3"},11,18,24}},
  {"c2c4e7e5g1h3",{{"g8f6","b1c3"},76,15,21}},
  {"c2c4e7e5g1f3",{{"e5e4","f3d4"},4,15,26}},
  {"c2c4e7e5d1a4",{{"g8f6","b1c3"},13,16,27}},
  {"c2c4e7e5d1b3",{{"g8f6","b1c3"},23,17,19}},
  {"c2c4e7e5d1c2",{{"g8f6","b1c3"},8,15,24}},
  {"c2c4e7e5b1a3",{{"g8f6","d2d3","b8c6","g1f3","f8b4","c1d2"},63,14,19}},
  {"c2c4e7e5c4c5",{{"f8c5","b1c3","b8c6","g1f3","c5b6","e2e3"},231,16,24}},
  {"c2c4e7e5h2h3",{{"g8f6","d2d3"},19,15,19}},
  {"c2c4e7e5f2f3",{{"d8h4","g2g3"},121,16,22}},
  {"c2c4e7e5e2e3",{{"g8f6","b1c3"},-6,15,24}},
  {"c2c4e7e5d2d3",{{"g8f6","g1f3"},-5,14,29}},
  {"c2c4e7e5b2b3",{{"g8f6","c1b2"},18,15,19}},
  {"c2c4e7e5a2a3",{{"g8f6","b1c3"},8,16,23}},
  {"c2c4e7e5h2h4",{{"g8f6","d2d3"},32,16,17}},
  {"c2c4e7e5g2g4",{{"d7d5","c4d5"},106,15,27}},
  {"c2c4e7e5f2f4",{{"e5f4","g1f3"},99,16,27}},
  {"c2c4e7e5d2d4",{{"e5d4","d1d4"},12,15,29}},
  {"c2c4e7e5b2b4",{{"f8b4","c1b2","d7d6","g1f3","g8f6","e2e3"},136,17,28}},
  {"c2c4e7e5a2a4",{{"g8f6","g1f3"},87,16,24}},
  {"g1f3d7d5f3g5",{{"e7e5","d2d3"},108,16,25}},
  {"g1f3d7d5f3e5",{{"f7f6","e5f3","e7e5","d2d4","e5e4","f3d2"},52,16,29}},
  {"g1f3d7d5f3h4",{{"e7e5","g2g3"},116,15,29}},
  {"g1f3d7d5f3d4",{{"e7e5","d4b3"},107,15,21}},
  {"g1f3d7d5f3g1",{{"e7e5","c2c3"},100,15,22}},
  {"g1f3d7d5h1g1",{{"c7c5","e2e3"},68,16,27}},
  {"g1f3d7d5b1c3",{{"d5d4","c3e4","e7e5","e2e3","g8f6","d2d3"},20,14,24}},
  {"g1f3d7d5b1a3",{{"c7c5","e2e3"},25,15,21}},
  {"g1f3d7d5h2h3",{{"g8f6","d2d4"},-1,17,22}},
  {"g1f3d7d5e2e3",{{"g8f6","d2d4","e7e6","b2b3","f8e7","f1e2"},-13,16,25}},
  {"g1f3d7d5d2d3",{{"g8f6","g2g3"},12,14,23}},
  {"g1f3d7d5c2c3",{{"c7c5","d2d4"},-5,14,24}},
  {"g1f3d7d5b2b3",{{"c8g4","e2e3"},0,16,20}},
  {"g1f3d7d5a2a3",{{"c7c5","c2c3"},13,15,19}},
  {"g1f3d7d5h2h4",{{"c7c5","e2e3"},42,16,23}},
  {"g1f3d7d5g2g4",{{"c8g4","f1g2"},192,16,26}},
  {"g1f3d7d5e2e4",{{"d5e4","f3g5"},101,15,21}},
  {"g1f3d7d5b2b4",{{"g8f6","c1b2","e7e5","f3e5","f8b4","e2e3"},17,15,23}},
  {"g1f3d7d5a2a4",{{"c7c5","e2e3","b8c6","d2d4","c8g4","f1e2"},20,17,26}},
  {"e2e4e7e6g1h3",{{"d7d5","e4d5"},32,16,23}},
  {"e2e4e7e6g1e2",{{"d7d5","e4d5"},9,15,26}},
  {"e2e4e7e6f1a6",{{"b8a6","g1f3","d7d5","e4d5","e6d5","e1g1"},780,18,23}},
  {"e2e4e7e6f1b5",{{"a7a6","b5e2"},16,17,22}},
  {"e2e4e7e6f1c4",{{"d7d5","e4d5","e6d5","c4e2","g8f6","d2d4"},27,19,29}},
  {"e2e4e7e6f1d3",{{"d7d5","e4d5"},11,15,19}},
  {"e2e4e7e6f1e2",{{"d7d5","e4d5"},-11,18,23}},
  {"e2e4e7e6e1e2",{{"d7d5","d2d3","b8c6","e2e1","g8f6","b1d2"},87,15,23}},
  {"e2e4e7e6d1h5",{{"d7d5","d2d3","b8c6","h5e2","e6e5","g1f3"},60,16,17}},
  {"e2e4e7e6d1g4",{{"d7d5","e4d5"},57,16,24}},
  {"e2e4e7e6d1f3",{{"c7c5","f3e2"},24,15,19}},
  {"e2e4e7e6d1e2",{{"c7c5","g1f3"},-9,15,21}},
  {"e2e4e7e6b1a3",{{"d7d5","e4d5","f8a3","b2a3","e6d5","d2d4"},32,17,23}},
  {"e2e4e7e6h2h3",{{"c7c5","g1f3","b8c6","b1c3","d8b6","a2a4"},-19,17,23}},
  {"e2e4e7e6g2g3",{{"d7d5","e4e5","c7c5","g1f3","b8c6","c2c3"},5,17,29}},
  {"e2e4e7e6f2f3",{{"c7c5","b1c3"},49,14,23}},
  {"e2e4e7e6d2d3",{{"d7d5","b1d2"},2,16,17}},
  {"e2e4e7e6c2c3",{{"d7d5","e4e5"},-12,16,30}},
  {"e2e4e7e6b2b3",{{"d7d5","c1b2"},12,15,19}},
  {"e2e4e7e6a2a3",{{"d7d5","e4d5"},9,16,22}},
  {"e2e4e7e6h2h4",{{"d7d5","e4e5"},14,15,22}},
  {"e2e4e7e6g2g4",{{"d7d5","d2d3"},84,15,20}},
  {"e2e4e7e6f2f4",{{"d7d5","b1c3"},16,16,26}},
  {"e2e4e7e6c2c4",{{"d7d5","e4d5"},8,16,22}},
  {"e2e4e7e6b2b4",{{"f8b4","c2c3","b4e7","d2d4","d7d5","e4e5"},113,15,25}},
  {"e2e4e7e6a2a4",{{"d7d5","e4d5","e6d5","d2d4","g8f6","g1f3"},11,17,26}},
  {"e2e4c7c6g1h3",{{"d7d5","b1c3"},52,17,22}},
  {"e2e4c7c6g1f3",{{"d7d5","e4e5"},-21,16,25}},
  {"e2e4c7c6g1e2",{{"d7d5","e4d5","c6d5","d2d4","b8c6","b1d2"},-1,15,23}},
  {"e2e4c7c6f1a6",{{"b8a6","g1f3","d7d5","e4e5","c8f5","f3h4"},788,15,19}},
  {"e2e4c7c6f1b5",{{"c6b5","g1f3","e7e6","e1g1","f8e7","f1e1"},715,16,23}},
  {"e2e4c7c6f1c4",{{"d7d5","e4d5"},39,17,19}},
  {"e2e4c7c6f1d3",{{"d7d5","g1f3"},12,16,20}},
  {"e2e4c7c6f1e2",{{"d7d5","e4e5"},-18,16,26}},
  {"e2e4c7c6e1e2",{{"d7d5","e4d5"},88,15,23}},
  {"e2e4c7c6d1h5",{{"g8f6","h5e2"},59,16,23}},
  {"e2e4c7c6d1g4",{{"d7d5","g4h4"},41,15,25}},
  {"e2e4c7c6d1f3",{{"e7e5","f3g3"},10,14,16}},
  {"e2e4c7c6d1e2",{{"c6c5","f2f4"},-1,16,22}},
  {"e2e4c7c6b1a3",{{"d7d5","e4e5"},9,15,23}},
  {"e2e4c7c6h2h3",{{"d7d5","e4e5","c8f5","d2d4","e7e6","g1f3"},-13,16,23}},
  {"e2e4c7c6g2g3",{{"d7d5","e4e5"},12,16,23}},
  {"e2e4c7c6f2f3",{{"d7d5","d2d4"},-24,13,27}},
  {"e2e4c7c6d2d3",{{"d7d5","f2f4","d5e4","d3e4","d8d1","e1d1"},-6,16,30}},
  {"e2e4c7c6c2c3",{{"d7d5","e4e5","c8f5","d2d4","e7e6","g1f3"},-30,17,22}},
  {"e2e4c7c6b2b3",{{"d7d5","e4d5","c6d5","g1f3","b8c6","f1b5"},13,17,23}},
  {"e2e4c7c6a2a3",{{"d7d5","e4e5"},-16,15,24}},
  {"e2e4c7c6h2h4",{{"d7d5","e4e5"},2,15,25}},
  {"e2e4c7c6g2g4",{{"d7d5","d2d4"},54,16,23}},
  {"e2e4c7c6f2f4",{{"d7d5","d2d3"},-1,17,24}},
  {"e2e4c7c6c2c4",{{"d7d5","c4d5","c6d5","e4d5","g8f6","f1b5"},-11,18,26}},
  {"e2e4c7c6b2b4",{{"e7e5","d2d4"},43,15,21}},
  {"e2e4c7c6a2a4",{{"d7d5","b1c3"},3,16,23}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7",{{"f1e1","b7b5","a4b3","e8g8","c2c3","d7d5"},34,16,25}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1",{{"b7b5","a4b3","e8g8","c2c3","c6a5","d2d4"},-42,15,26}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5",{{"c2c3","d7d6"},21,15,17}},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3",{{"f6e4","d2d4","d6d5","f1d3","f8d6","e1g1"},-37,16,27}},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4",{{"g8f6","d4c6"},-7,15,16}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4",{{"e4e5","c7c5"},60,15,18}},
  {"e2e4e7e6d2d4d7d5e4e5c7c5c2c3",{{"b8c6","g1f3","c8d7","f1e2","c5d4","c3d4"},-27,15,22}},
  {"e2e4e7e6d2d4d7d5e4d5",{{"e6d5","g1f3","g8f6","f1d3","c7c5","c2c3"},-14,17,19}},
  {"e2e4c7c6d2d4d7d5b1c3d5e4",{{"c3e4","g8f6","e4f6","e7f6","f1c4","d8e7"},14,17,25}},
  {"e2e4g8f6e4e5f6d5",{{"c2c4","d5b6"},62,15,25}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5",{{"f8e7","g1f3"},-17,16,25}},
  {"d2d4d7d5c2c4c7c6g1f3g8f6",{{"e2e3","e7e6","d1c2","f8e7","b1c3","e8g8"},30,15,26}},
  {"d2d4d7d5c2c4d5c4g1f3g8f6",{{"e2e3","a7a6"},23,16,26}},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3",{{"g7g6","e2e4","d7d6","h2h3","f8g7","g1f3"},-89,18,20}},
  {"d2d4f7f5g2g3g8f6f1g2",{{"e7e6","g1h3"},-46,15,21}},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3",{{"f8b4","f1g2"},-10,15,25}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5b2b4",{{"c5b4","c2c3"},0,13,30}},
  {"e2e4c7c5g1f3d7d6f1b5",{{"b8d7","d2d4"},-24,15,26}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1",{{"d7d6","c2c3","a7a6","f1e1","e8g8","a2a4"},-17,18,23}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6",{{"c2c3","a7a6","b1d2","c5a7","a2a4","e8g8"},25,16,20}},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4",{{"d2d4","d6d5"},39,15,22}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6",{{"b1c3","e7e5"},24,15,21}},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6",{{"b1c3","g8f6"},40,15,21}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5",{{"c7c5","a2a3"},-70,13,26}},
  {"e2e4e7e6d2d4d7d5e4d5e6d5",{{"g1f3","g8f6","f1d3","c7c5","e1g1","c5c4"},13,17,24}},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4",{{"g8f6","e4f6","e7f6","f1c4","f8d6","d1e2"},-19,18,28}},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6",{{"g1f3","c7c6"},85,15,25}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7",{{"e2e3","h7h6"},25,16,22}},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3",{{"e7e6","f1c4"},-18,16,23}},
  {"d2d4d7d5c1f4g8f6e2e3c7c5",{{"g1f3","b8c6"},9,15,19}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3",{{"e8g8","c1f4","c8g4","f1e2","f6h5","f4g5"},-43,14,22}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8",{{"f1e2","e7e5","c1e3","e5d4","f3d4","b8c6"},60,15,17}},
  {"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2",{{"e7e5","c1e3"},-55,16,24}},
  {"d2d4g8f6c2c4e7e6b1c3f8b4e2e3",{{"e8g8","f1d3","d7d5","c4d5","e6d5","g1e2"},-16,16,23}},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5",{{"c4d5","d7d6"},82,15,27}},
  {"d2d4f7f5g2g3g8f6f1g2g7g6",{{"g1f3","f8g7"},59,16,23}},
  {"c2c4c7c5g1f3",{{"g8f6","b1c3"},-26,15,22}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5c6",{{"d7c6","e1g1"},-2,16,17}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5",{{"d7d5","e4d5"},-1,16,27}},
  {"e2e4c7c5b1c3b8c6g2g3g7g6f1g2",{{"f8g7","d2d3"},4,16,20}},
  {"e2e4d7d5e4d5d8d5b1c3d5d6",{{"d2d4","g8f6"},72,14,24}},
  {"e2e4b8c6",{{"d2d4","d7d5"},52,16,24}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5",{{"e6d5","c1g5"},-17,16,23}},
  {"d2d4d7d5c2c4e7e5",{{"d4e5","g8e7","b1c3","d5d4","c3b5","e7c6"},68,16,25}},
  {"d2d4g8f6g1f3g7g6c1f4f8g7",{{"b1d2","f6h5"},8,15,16}},
  {"d2d4g8f6c2c4g7g6g1f3",{{"f8g7","b1c3","d7d5","c4d5","f6d5","e2e4"},-34,17,25}},
  {"g2g3d7d5",{{"g1f3","g7g6"},15,15,22}},
  {"b2b3d7d5",{{"c1b2","c8g4","g1f3","g4f3","g2f3","e7e6"},7,15,18}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5d2d3",{{"g8f6","b1c3"},-9,16,17}},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4",{{"f8e7","f1d3"},-36,15,23}},
  {"e2e4e7e5g1f3b8c6f1b5g8f6e1g1",{{"f6e4","f1e1"},-16,16,21}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3",{{"e7e5","d4b5"},-22,16,24}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5",{{"a2a3","b4c3"},54,13,35}},
  {"e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6",{{"g1f3","c8d7"},28,15,28}},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5",{{"f1d3","f5e4"},21,14,15}},
  {"e2e4g8f6e4e5f6d5d2d4",{{"d7d6","c2c4"},-85,14,32}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3",{{"h7h6","g5h4","e8g8","g1f3","b7b6","f1d3"},-17,15,24}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8",{{"g1f3","h7h6"},18,15,23}},
  {"d2d4d7d5c2c4c7c6g1f3g8f6b1c3",{{"d5c4","a2a4"},-30,14,24}},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6",{{"f1c4","a7a6"},23,15,28}},
  {"d2d4d7d5c1f4g8f6e2e3c7c5c2c3",{{"b8c6","b1d2"},-2,15,19}},
  {"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8",{{"f1d3","d7d5"},15,17,15}},
  {"d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5",{{"d7d6","g1f3","g7g6","f3d2","f8g7","e2e4"},-72,16,24}},
  {"d2d4f7f5g2g3g8f6f1g2g7g6g1f3",{{"f8g7","c2c4"},-65,17,25}},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5",{{"c4d5","f6d5","f1g2","d5b6","d2d3","f8e7"},18,18,25}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4",{{"e5d4","c3d4"},-6,15,23}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4",{{"e4e5","d7d5"},-2,15,19}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5",{{"e4d5","c6a5"},7,15,28}},
  {"e2e4e7e5g1f3b8c6b1c3g8f6f1b5",{{"c6d4","f3d4"},-1,17,23}},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6",{{"d4c6","b7c6"},5,14,24}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5",{{"c1g5","c7c6"},14,17,24}},
  {"d2d4d7d5c2c4e7e6g1f3",{{"g8f6","g2g3"},-27,14,20}},
  {"d2d4d7d5c2c4e7e5d4e5",{{"g8e7","b1c3","c8e6","g1f3","b8c6","g2g3"},-68,15,22}},
  {"d2d4d7d5g1f3g8f6c1f4",{{"c7c5","e2e3"},-5,15,16}},
  {"d2d4c7c5",{{"d4d5","g8f6"},67,15,23}},
  {"d2d4d7d6",{{"g1f3","g8f6"},58,15,24}},
  {"e2e4c7c5g1f3b8c6f1b5g7g6b5c6",{{"b7c6","e1g1","f8g7","f1e1","g8f6","e4e5"},-45,15,33}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3",{{"d7d6","a4c6"},-26,14,24}},
  {"g1f3g8f6g2g3",{{"g7g6","f1g2"},-12,17,19}},
  {"e2e4e7e5g1f3b8c6c2c3",{{"d7d5","d1a4"},6,14,24}},
  {"d2d4g8f6c2c4e7e6g2g3",{{"d7d5","f1g2"},-24,15,21}},
  {"d2d4g8f6c2c4g7g6g2g3",{{"c7c6","f1g2","d7d5","g1f3","f8g7","e1g1"},-17,16,26}},
  {"e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5",{{"f1d3","b8c6","e1g1","f8e7","f1e1","c8g4"},38,16,23}},
  {"e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4",{{"f1e1","e4d6"},24,17,32}},
  {"e2e4e7e5b1c3g8f6",{{"g1f3","b8c6","d2d4","e5d4","f3d4","f8b4"},3,16,23}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3",{{"e7e5","d4b3"},-41,16,21}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5",{{"d4b5","d7d6"},22,13,31}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5",{{"d7d6","c1g5","a7a6","b5a3","b7b5","g5f6"},-29,16,28}},
  {"e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3",{{"g8f6","d4c6","b7c6","e4e5","f6d5","c3e4"},-48,15,24}},
  {"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6",{{"c1e3","b8c6"},70,14,26}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3",{{"b4c3","b2c3"},-61,15,22}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3",{{"b2c3","g8e7"},55,16,20}},
  {"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3",{{"g8e7","h2h4"},-54,15,20}},
  {"e2e4e7e6d2d4d7d5e4d5e6d5f1d3",{{"c7c5","g1f3","c5c4","d3e2","g8f6","e1g1"},-14,17,21}},
  {"e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3",{{"f5g6","h2h4"},-29,15,26}},
  {"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3",{{"c7c6","f1d3"},-69,14,16}},
  {"e2e4d7d6d2d4g8f6b1c3g7g6",{{"f2f4","f8g7"},77,15,24}},
  {"d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4",{{"c7c5","e1g1"},-30,16,21}},
  {"d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6",{{"b1d2","d8b6"},-2,16,22}},
  {"d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7",{{"e1g1","d7d6"},58,16,24}},
  {"c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5",{{"f6d5","f1g2"},-22,16,23}},
  {"c2c4c7c5g1f3b8c6",{{"d2d4","c5d4"},26,16,29}},
  {"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5",{{"c6a5","c4b5"},-20,14,26}},
  {"e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4",{{"e1g1","e8g8"},16,13,17}},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6",{{"b7c6","f1d3"},-8,15,25}},
  {"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6",{{"b1c3","f8b4","f1d3","d7d5","e4d5","e8g8"},11,16,24}},
  {"e2e4e7e5d1h5b8c6f1c4",{{"g7g6","h5f3"},29,15,25}},
  {"e2e4e7e5d1h5b8c6f1c4g7g6",{{"h5f3","g8f6"},-26,16,28}},
  {"e2e4e7e5d1h5b8c6f1c4g7g6h5f3",{{"g8f6","g1e2","d7d6","h2h3","c6a5","c4b3"},28,16,20}},
  {"e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6",{{"g1e2","f8g7","b1c3","e8g8","d2d3","c6a5"},-28,17,22}},
  {"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7",{{"c1e3","g8f6","f2f3","e8g8","b1c3","d7d6"},61,15,24}},
  {"e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7",{{"d2d3","d7d6"},-2,15,24}},
  {"e2e4c7c5g1f3g7g6",{{"c2c3","d7d6","d2d4","g8f6","f1d3","f8g7"},50,15,18}},
  {"e2e4c7c6d2d4d7d5e4d5c6d5c2c4",{{"g8f6","g1f3"},-19,15,28}},
  {"e2e4c7c6d2d4d7d5e4d5c6d5f1d3",{{"g8f6","h2h3","b8c6","g1f3","c6b4","e1g1"},-18,15,26}},
  {"e2e4d7d5e4d5g8f6",{{"g1f3","d8d5"},71,15,21}},
  {"e2e4d7d5e4d5d8d5b1c3d5d6d2d4",{{"g8f6","g1f3","c7c6","h2h3","c8f5","f3e5"},-71,17,28}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5",{{"c7c6","e2e3"},-26,14,17}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7",{{"e2e3","h7h6","g5h4","c7c6","f1d3","e8g8"},23,17,20}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3",{{"h7h6","g5h4"},-26,15,20}},
  {"d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1",{{"d5c4","f3e5"},-28,15,28}},
  {"d2d4d7d5c2c4e7e5d4e5d5d4",{{"g1f3","b8c6"},55,14,31}},
  {"d2d4g8f6g1f3g7g6c1f4f8g7e2e3",{{"c7c5","f1e2"},-3,15,21}},
  {"d2d4c7c5d4d5",{{"g8f6","b1c3","g7g6","e2e4","d7d6","h2h3"},-68,17,21}},
  {"g2g3d7d5f1g2",{{"e7e5","d2d4"},32,16,25}},
  {"e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6",{{"h2h3","f8g7","a2a4","a7a5","d2d3","b7b6"},42,15,25}},
  {"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3",{{"b8d7","a1c1"},-25,15,22}},
  {"c2c4c7c5b1c3",{{"g8f6","g1f3"},-19,16,17}},
  {"b2b3d7d5c1b2",{{"c8g4","g2g3","b8c6","d2d4","e7e6","f1g2"},2,16,21}},
  {"e2e4c7c6d2d4d7d5e4e5c8f5b1c3",{{"e7e6","g1f3"},-15,16,17}},
  {"e2e4e7e5g1f3b8c6f3g5",{{"d8g5","b1c3","g5d8","d2d3","d7d6","f2f4"},735,17,20}},
  {"e2e4e7e5g1f3b8c6f3e5",{{"c6e5","b1c3","e5g6","a2a3","c7c6","d2d4"},384,16,26}},
  {"e2e4e7e5g1f3b8c6f3h4",{{"d8h4","b1c3","c6d4","g2g3","h4d8","c3d5"},737,18,22}},
  {"e2e4e7e5g1f3b8c6f3d4",{{"e5d4","f1c4","g8f6","e1g1","d7d6","c4b5"},723,17,18}},
  {"e2e4e7e5g1f3b8c6f3g1",{{"g8f6","b1c3"},82,14,20}},
  {"e2e4e7e5g1f3b8c6h1g1",{{"f8c5","b1c3"},80,14,20}},
  {"e2e4e7e5g1f3b8c6f1a6",{{"b7a6","b1c3","d7d6","d2d4","a8b8","a2a3"},650,15,21}},
  {"e2e4e7e5g1f3b8c6f1d3",{{"g8f6","e1g1"},10,16,19}},
  {"e2e4e7e5g1f3b8c6f1e2",{{"g8f6","b1c3"},2,16,25}},
  {"e2e4e7e5g1f3b8c6e1e2",{{"d7d5","d2d3"},166,14,24}},
  {"e2e4e7e5g1f3b8c6d1e2",{{"f8c5","d2d3"},35,15,18}},
  {"e2e4e7e5g1f3b8c6b1a3",{{"g8f6","a3c4"},67,16,26}},
  {"e2e4e7e5g1f3b8c6h2h3",{{"g8f6","b1c3"},-10,14,22}},
  {"e2e4e7e5g1f3b8c6g2g3",{{"g8f6","d2d3"},1,17,31}},
  {"e2e4e7e5g1f3b8c6d2d3",{{"g8f6","f1e2"},5,15,25}},
  {"e2e4e7e5g1f3b8c6b2b3",{{"f8c5","f1b5","g8e7","c1b2","e8g8","e1g1"},35,15,19}},
  {"e2e4e7e5g1f3b8c6a2a3",{{"g8f6","b1c3"},-3,15,30}},
  {"e2e4e7e5g1f3b8c6h2h4",{{"g8f6","b1c3"},15,13,23}},
  {"e2e4e7e5g1f3b8c6g2g4",{{"g8f6","b1c3"},147,17,25}},
  {"e2e4e7e5g1f3b8c6c2c4",{{"f8c5","d2d3"},26,13,20}},
  {"e2e4e7e5g1f3b8c6b2b4",{{"f8b4","c2c3"},138,15,25}},
  {"e2e4e7e5g1f3b8c6a2a4",{{"g8f6","b1c3","f8b4","f1b5","e8g8","e1g1"},3,16,24}},
  {"d2d4d7d5c2c4e7e6g1h3",{{"c7c5","d4c5","d5d4","a2a3","a7a5","e2e3"},25,17,27}},
  {"d2d4d7d5c2c4e7e6e1d2",{{"f8b4","b1c3"},123,14,23}},
  {"d2d4d7d5c2c4e7e6d1a4",{{"c8d7","a4c2"},38,16,24}},
  {"d2d4d7d5c2c4e7e6d1d3",{{"c7c5","g1f3"},24,16,21}},
  {"d2d4d7d5c2c4e7e6d1b3",{{"c7c5","g1f3"},41,16,17}},
  {"d2d4d7d5c2c4e7e6d1d2",{{"d5c4","e2e3"},22,15,26}},
  {"d2d4d7d5c2c4e7e6d1c2",{{"d5c4","e2e3"},-7,16,23}},
  {"d2d4d7d5c2c4e7e6c1h6",{{"g8h6","b1c3","g7g6","g1f3","f8g7","d1c2"},804,18,21}},
  {"d2d4d7d5c2c4e7e6c1g5",{{"d8g5","b1c3","g5d8","g1f3","g8f6","f3e5"},780,18,19}},
  {"d2d4d7d5c2c4e7e6c1f4",{{"d5c4","e2e3","b7b5","a2a4","c7c6","a4b5"},2,14,24}},
  {"d2d4d7d5c2c4e7e6c1e3",{{"d5c4","d1a4","b8d7","g2g3","a7a6","a4c4"},27,15,18}},
  {"d2d4d7d5c2c4e7e6c1d2",{{"g8f6","e2e3","c7c5","g1f3","c5d4","e3d4"},2,17,22}},
  {"d2d4d7d5c2c4e7e6b1a3",{{"g8f6","e2e3"},35,13,20}},
  {"d2d4d7d5c2c4e7e6b1d2",{{"c7c5","e2e3"},14,16,23}},
  {"d2d4d7d5c2c4e7e6c4d5",{{"e6d5","b1c3","c7c6","c1f4","g8f6","e2e3"},-16,16,23}},
  {"d2d4d7d5c2c4e7e6c4c5",{{"b7b6","c5b6"},42,15,23}},
  {"d2d4d7d5c2c4e7e6h2h3",{{"c7c5","e2e3","g8f6","b1c3","c5d4","e3d4"},0,16,19}},
  {"d2d4d7d5c2c4e7e6g2g3",{{"d5c4","g1f3"},-2,15,27}},
  {"d2d4d7d5c2c4e7e6f2f3",{{"c7c5","c4d5"},77,15,22}},
  {"d2d4d7d5c2c4e7e6e2e3",{{"g8f6","g1f3"},-8,16,22}},
  {"d2d4d7d5c2c4e7e6b2b3",{{"c7c5","e2e3","c5d4","e3d4","b8c6","g1f3"},15,16,17}},
  {"d2d4d7d5c2c4e7e6a2a3",{{"d5c4","e2e3","a7a6","f1c4","c7c5","g1f3"},-4,16,23}},
  {"d2d4d7d5c2c4e7e6h2h4",{{"c7c5","e2e3"},20,16,24}},
  {"d2d4d7d5c2c4e7e6g2g4",{{"c7c5","g1f3"},58,16,29}},
  {"d2d4d7d5c2c4e7e6f2f4",{{"c7c5","e2e3"},48,14,19}},
  {"d2d4d7d5c2c4e7e6e2e4",{{"d5e4","b1c3"},80,15,27}},
  {"d2d4d7d5c2c4e7e6b2b4",{{"d5c4","e2e3"},233,16,26}},
  {"d2d4d7d5c2c4e7e6a2a4",{{"c7c5","e2e3","c5d4","e3d4","f8b4","c1d2"},19,17,26}},
  {"e2e4c7c5g1f3d7d6f3g5",{{"g8f6","b1c3","e7e6","g5f3","b8c6"},22,15,23}},
  {"e2e4c7c5g1f3d7d6f3e5",{{"d6e5","f1c4","g7g6","e1g1","b8c6","c4b5"},776,15,20}},
  {"e2e4c7c5g1f3d7d6f3h4",{{"g8f6","d2d3"},34,16,24}},
  {"e2e4c7c5g1f3d7d6f3d4",{{"c5d4","c2c3","e7e6","c3d4","d6d5","d2d3"},736,18,21}},
  {"e2e4c7c5g1f3d7d6f3g1",{{"g8f6","b1c3"},35,16,21}},
  {"e2e4c7c5g1f3d7d6h1g1",{{"g8f6","b1c3"},28,14,23}},
  {"e2e4c7c5g1f3d7d6f1a6",{{"b8a6","c2c3","g7g6","e1g1","f8g7","d2d4"},767,17,21}},
  {"e2e4c7c5g1f3d7d6f1c4",{{"g8f6","b1c3"},-18,15,23}},
  {"e2e4c7c5g1f3d7d6f1d3",{{"g7g6","e1g1"},-10,16,19}},
  {"e2e4c7c5g1f3d7d6f1e2",{{"g8f6","b1c3"},-11,16,22}},
  {"e2e4c7c5g1f3d7d6e1e2",{{"g8f6","b1c3"},49,15,23}},
  {"e2e4c7c5g1f3d7d6d1e2",{{"b8c6","g2g3","g7g6","f1g2","e7e5","d2d3"},34,17,29}},
  {"e2e4c7c5g1f3d7d6b1c3",{{"e7e5","f1c4","f8e7","a2a4","g8f6","d2d3"},-31,17,25}},
  {"e2e4c7c5g1f3d7d6b1a3",{{"g8f6","e4e5"},13,16,18}},
  {"e2e4c7c5g1f3d7d6e4e5",{{"d6e5","f3e5"},-1,14,23}},
  {"e2e4c7c5g1f3d7d6h2h3",{{"g8f6","b1c3"},-10,16,25}},
  {"e2e4c7c5g1f3d7d6g2g3",{{"g8f6","b1c3","b8c6","d2d4","c8g4","d4d5"},-1,17,24}},
  {"e2e4c7c5g1f3d7d6d2d3",{{"e7e5","g2g3"},0,17,24}},
  {"e2e4c7c5g1f3d7d6c2c3",{{"g8f6","f1d3"},-6,15,22}},
  {"e2e4c7c5g1f3d7d6b2b3",{{"g8f6","e4e5"},8,15,21}},
  {"e2e4c7c5g1f3d7d6a2a3",{{"g8f6","b1c3","a7a6","d2d4","c5d4","f3d4"},-7,18,22}},
  {"e2e4c7c5g1f3d7d6h2h4",{{"c8g4","c2c3"},-8,14,20}},
  {"e2e4c7c5g1f3d7d6g2g4",{{"c8g4","h2h3","g4h5","f1e2","g8f6","d2d3"},257,15,23}},
  {"e2e4c7c5g1f3d7d6c2c4",{{"e7e5","d2d3"},0,17,22}},
  {"e2e4c7c5g1f3d7d6b2b4",{{"c5b4","d2d4"},17,16,26}},
  {"e2e4c7c5g1f3d7d6a2a4",{{"g8f6","b1c3"},-12,15,20}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5a6",{{"a8a6","b1c3","g8f6","d2d4","d7d6","c1g5"},615,16,20}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5c4",{{"g8f6","d2d3","f8c5","e1g1","e8g8","c2c3"},0,16,18}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5d3",{{"f7f5","b1c3"},131,15,19}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5e2",{{"g8f6","b1c3"},17,14,25}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b5f1",{{"d7d5","d2d3"},64,15,29}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6f3g5",{{"a6b5","g5f3","d7d6","e1g1","g8f6","b1c3"},818,16,21}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6f3e5",{{"a6b5","e5f3","d7d6","d2d4","f8e7","e1g1"},641,15,24}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6f3h4",{{"a6b5","h4f3","f8e7","e1g1","d7d6","h2h3"},809,15,18}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6f3d4",{{"c6d4","b5a4","b7b5","a4b3","d4b3","a2b3"},792,17,19}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6f3g1",{{"a6b5","g1f3","d7d6","e1g1","g8e7","f1e1"},804,16,23}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6h1g1",{{"a6b5","b1c3","b5b4","c3d5","d7d6","g1h1"},808,18,20}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6h1f1",{{"a6b5","b1c3","b5b4","c3b5","a8a5","c2c4"},832,15,20}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6e1e2",{{"a6b5","h1e1","g8f6","e2f1","f8e7","b1c3"},782,16,25}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6e1f1",{{"a6b5","b1c3","b5b4","c3d5","d7d6","f1e1"},797,17,24}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6d1e2",{{"a6b5","b1c3","b5b4","c3d5","g8f6","d2d4"},731,15,22}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b1c3",{{"a6b5","c3b5","d7d6","d2d4","e5d4","e1g1"},661,15,20}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b1a3",{{"a6b5","a3b5","f8e7","d2d4","d7d6","e1g1"},674,17,28}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6e1g1",{{"a6b5","d2d4","d7d6","b1c3","b5b4","c3d5"},689,16,29}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6h2h3",{{"a6b5","b1c3","b5b4","c3d5","d7d6","e1g1"},708,18,21}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6g2g3",{{"a6b5","b1c3","b5b4","c3d5","f8e7","e1g1"},777,17,19}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6d2d3",{{"a6b5","e1g1","d7d6","b1c3","b5b4","c3d5"},736,16,22}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6c2c3",{{"a6b5","d1b3","f8e7","d2d4","d7d6","b3b5"},736,15,26}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b2b3",{{"a6b5","c1b2","d7d6","b1c3","g8f6","c3b5"},692,16,22}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6a2a3",{{"a6b5","b1c3","d7d6","c3b5","f8e7","e1g1"},690,16,24}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6h2h4",{{"a6b5","b1c3","d7d6","c3b5","g8f6","d2d4"},748,17,21}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6g2g4",{{"a6b5","b1c3","d7d6","h2h3","h7h5","g4g5"},823,15,21}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6d2d4",{{"a6b5","d4d5","c6e7","f3e5","e7g6","e5d3"},620,16,29}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6c2c4",{{"a6b5","c4b5","c6d4","f3d4","e5d4","d2d3"},661,16,24}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6b2b4",{{"a6b5","e1g1","f8b4","d2d4","d7d6","c1b2"},744,16,25}},
  {"e2e4e7e5g1f3b8c6f1b5a7a6a2a4",{{"a6b5","e1g1","f8e7","b1c3","b5b4","c3d5"},706,17,21}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4f7",{{"e8f7","f3e5","c6e5","d1h5","f7f8","h5e5"},376,15,20}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4e6",{{"d7e6","e1g1","a7a5","c2c3","d8d3","f1e1"},758,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4a6",{{"b7a6","c2c3","d7d6","d2d4","c5b6","e1g1"},710,16,26}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4d5",{{"g8e7","e1g1"},7,14,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4b5",{{"a7a6","b5a4"},16,14,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4d3",{{"f7f5","e1g1"},88,14,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4b3",{{"g8f6","d2d3"},-11,14,23}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4e2",{{"g8f6","b1c3"},25,16,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5c4f1",{{"g8f6","b1c3"},121,15,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5f3g5",{{"d8g5","e1g1","g5h4","c2c3","c5b6","b2b4"},696,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5f3e5",{{"c6e5","c4e2"},432,15,25}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5f3h4",{{"d8h4","e1g1","h4e4","d2d3","e4g6","b1c3"},746,16,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5f3d4",{{"c6d4","c2c3","d4e6","e1g1","c7c6","a2a4"},694,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5f3g1",{{"d8h4","d1e2","c6d4","g1f3","d4e2","f3h4"},118,15,31}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5h1g1",{{"g8f6","d2d3"},74,15,24}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5h1f1",{{"g8f6","d2d3","c6a5","b1c3","e8g8","a2a3"},83,15,24}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5e1e2",{{"g8f6","d2d3"},119,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5e1f1",{{"g8f6","d2d3","d7d6","h2h3","c6a5","c4d5"},68,15,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5d1e2",{{"g8f6","d2d3","e8g8","e1g1","f8e8","f3g5"},8,16,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5b1c3",{{"g8f6","d2d3","h7h6","h2h3","a7a6","c1e3"},-14,16,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5b1a3",{{"g8f6","d2d3"},31,14,21}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5e1g1",{{"g8f6","d2d3"},-24,17,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5h2h3",{{"g8f6","d2d3","d7d6","a2a4","h7h6","c2c3"},-7,16,25}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5g2g3",{{"g8f6","b1c3","c6d4","f3d4","c5d4","d2d3"},81,16,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5b2b3",{{"g8f6","d2d3"},42,15,19}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5a2a3",{{"g8f6","b1c3","d7d6","d2d3","a7a6","h2h3"},-4,16,24}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5h2h4",{{"g8f6","d2d3","d7d6","a2a4","e8g8","c2c3"},73,16,22}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5g2g4",{{"g8f6","d2d3","f6g4","h1f1","d7d6","h2h3"},174,17,28}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5d2d4",{{"c6d4","c1e3"},10,15,16}},
  {"e2e4e7e5g1f3b8c6f1c4f8c5a2a4",{{"g8f6","d2d3","d7d6","c2c3","a7a5","e1g1"},-12,16,27}},
  {"d2d4g8f6c2c4e7e6g1h3",{{"d7d5","c4d5"},19,15,18}},
  {"d2d4g8f6c2c4e7e6e1d2",{{"f8b4","d2c2"},209,16,26}},
  {"d2d4g8f6c2c4e7e6d1a4",{{"c7c5","e2e3"},28,16,22}},
  {"d2d4g8f6c2c4e7e6d1d3",{{"d7d5","e2e3","c7c5","f1e2","c5d4","e3d4"},28,16,26}},
  {"d2d4g8f6c2c4e7e6d1b3",{{"d7d5","g1f3"},32,16,14}},
  {"d2d4g8f6c2c4e7e6d1d2",{{"d7d5","e2e3"},20,16,25}},
  {"d2d4g8f6c2c4e7e6d1c2",{{"c7c5","e2e3"},10,16,25}},
  {"d2d4g8f6c2c4e7e6c1h6",{{"g7h6","b1c3","c7c5","d4d5","f8g7","e2e4"},731,19,22}},
  {"d2d4g8f6c2c4e7e6c1g5",{{"h7h6","g5h4"},-1,14,26}},
  {"d2d4g8f6c2c4e7e6c1f4",{{"f8b4","b1c3","d7d5","e2e3"},-4,16,23}},
  {"d2d4g8f6c2c4e7e6c1e3",{{"d7d5","c4d5","f6d5","e3d2","c7c5","d4c5"},26,16,23}},
 }
 for _,row in ipairs(fresh) do
  local b=build(row[1])
  local options={}
  for i=2,#row do options[#options+1]=row[i] end
  index[key(b)]={position=b,options=options,engine="19"}
 end
 -- Standard openings from lichess-org/chess-openings (CC0), extra deviations
 -- and the original repertoire. SF19 single PV and three-way MultiPV.
 -- Each row contains an exact encoded position and one or more scored lines.
 -- Keep this data flat. No board replay or tree of Lua tables on UI startup.
 local extra=[=[
!
00666JAC6W66q9AK8qKr5qIqj41q6J6206|-34 11 16 aRKRpj54qxLa|-53 11 17 mWFNaRKRpj54|-53 11 19 zx54aSLBpjIY
00666JAC6W66qNK8q97sVIqJ41q6J6206|-44 14 18 iaQHaSLB-_3A
0066AJAC6W66qLK8q97qhqVIqJ41q6J6206|-31 12 15 zxICZj3AnfKS
0066CA666qB66m8M7qL7sH5H5j3TJ62J206|-49 10 17 gRBR|-88 10 22 gWEUWQHQwQ21|-99 10 17 ga21meKlslBl
0066CA666qB66q8M7q987sH5H5j3TW6J206|-66 13 20 uwQHgRKRnXRm
0066CA6JqB66q8r877r9h554q663q6W206|-56 12 17 tlFVxfRgngIO
0066CA6qZ6qLOq3XsHUqWq6W206|67 10 11 zyKcjScxgxIS|-25 10 19 mW6CzyDLpZKD|-40 10 20 PWKMpZSZgqBc
00J666AC6J6B8qKMqM77qIqV4iW66TWW206|-28 10 18 xoQXgWCM|-31 10 22 wn03uwKlgWQJ|-31 10 12 gWQJqaKlaRIR
00J666AC6W6BqLK8q97qVmIi4WJ43q6W206|40 12 15 nXQHwn53tlcV
00J666AC6b8ZqY7k7MqIqI5I4j643q6W206|-13 14 21 jdTawnQZiZCS
00J6JAC66J66qLK8XM7qVmIi4WJ43q6W206|-14 12 17 YRKRpfQHwp3J|-17 12 24 tlcVYRKRpfQH|-31 12 20 nfRZjZQZiZ3Z
00J6JAC66W9qLMkY7sH5H5j6TWW206|-22 12 13 hZIZjZSZgRKR|-23 12 14 wp54gW3Buw03|-30 12 19 meRgngOWuv9H
00J6JAC6J668qKMqM77qIqhij6TWW206|-34 13 24 nf3Bwn03uwKl
00J6JAC6JJ6qK7LqXq9VMh5HqJ6q6W206|-10 13 21 gqLVqkXQ-_DL
00J6JAC6W66qLK8q97qVmqI4q643q6W206|-10 13 19 YRKRtlcVme8O
00J6JAC6W68qL97qXqiZiUq643q6W206|-14 12 20 jdcqxqEUdjCM
00J6JAC6W69qLMqK87sH5H5j6TWW206|-61 12 18 gRKRwp3JmWJK|-62 12 21 me02gRKRwp9P|-68 12 22 wpRAjy3BxWKl
00J6JAC6W69qLYqX93i7qiH5j66GjJ206|-47 12 17 ULCLxq8OvpOW|-51 12 23 xqLBUC3CjdTK|-74 12 22 meFNULCLnXSa
00J6JAC6W6ZlY7q7qV5ZhUq663q6W206|-33 14 17 YQLawiCKmecj
00J6JAC6W6Zlki7qi8MhUq663q6W206|-31 11 17 wiCKuwDTjyag|-41 11 18 jUcqgq3BUj53|-60 11 19 wbcjqjIZgaRa
00J6JAC6W6Zlkq8qiZhUq663q6W206|-57 13 19 zycKwUFNUi3O
00J6JAC6W9ZlY7k7sIV4gTqJJ206|-40 11 19 pZLaog3OjpaU|-49 11 16 ogCSpZSZgZLa|-58 11 18 veLanE6ExwCS
00J6JAC6j6qL7LgXq9VMh5HqJ6q6W206|-11 13 15 PI9IgqXQqkLV
00J6JAC6j96l8Mqk7s45345j6TW6J206|-6 13 16 uw67meEUnXUc
00J6JAC6j9q88MqkqiiVHWJ63qj206|-22 13 21 wiIZjZSZib3B
00J6JAC6j9q88MqksH5H5j6TWW206|-7 13 15 me8OwiDTiHAH
00J6JAC6j9q8ZqkqY5iV34WJ63qJJ206|-24 12 15 vp3JiZSZjyJB|-26 12 18 jZSZib8OvpHB|-30 12 22 iZSZvp8OjSCJ
00J6JAC6j9qLMqY7sVH5j6TqJ206|-33 13 18 vg8Owp3BuwFN
00J6JAC6l6qZLqKTq5Zq3HqJ6qJJ206|-18 11 20 zyAQZQJQvgFN|-23 11 20 tlcVzy54scVM|-25 11 18 oYAQZQBQvgFN
00J6LAC66J696XLM7q7KiX55qIVJU463WW206|-70 11 15 -_4Jnf9Pq-32|-70 11 17 nf9P-_4Jq-3B|-82 11 21 oY4J
00J6LAC6W696q8M7q7KqX55qIVq4463WW206|-58 12 13 mW8Gnf9P-_4J
00J6LAC6W69qLMqKKqX5qVVq44GWW206|-72 13 16 rbDLmW8Gnf9P
00JJ6AC6b6ZlY7k7qiIq5I4q6636qW206|-51 11 13 jS2Tvp03mWIS|-60 11 15 mW2Tvp03jSIS|-60 11 17 vp2TjS03tlIS
00JJ6AC6b8ZqY7k7qiqVI4q643q6W206|-53 12 15 mW53tlCSWOSa
00JJ6AC6b8ZqY7k7sIV4gTqJJ206|-14 12 16 pZ53oYRYfYQZ|-19 12 16 oYCSYRLRxw9H|-32 12 19 ve53oY8GuwRY
00JJ6AC6j6qLYsX4q5r66q6D6J|2 13 20 wp53xwLcpyEU
00JJ6AC6j6qLbh97qh5qIDqJ666jWJ|-122 12 13 xjL3aRISjk8G
00JJ6AC6q6qLbh9r45qdqW66jWJ|-137 13 13 ogBRxjL3aRIS
00JW6C6W8Aq977LqXHqIiH5q3W6q6W206|-22 12 19 -_B5rbSbwb5M|-33 12 14 UjB5jd5KwiKZ|-46 12 22 UlB5wUC4-_5M
00JWAC666666W7K978KX7qV5qUI4q166q6J6206|-8 12 22 zyGOgWQZiZ2G|-13 12 18 gWQZiZGOzy2G|-20 12 18 zxQZiZGOnf54
00JWAC666666W7KK8KZ7qVqhI4q166q6J6206|-18 13 20 nfQJwn54ux29|-19 13 19 iaGOnfQCwn2G|-21 13 17 tl54iaGOzxQX
00JWAC666666kK978q77qV5qUI4q666q6W206|-17 12 15 xoFNZQJQiaGO
00JWAC666666kKK8q97qVqhI4q666q6W206|-19 12 18 xoFNtl54iaRZ
00JWAC66J66kL978g77qV5qUI4q666q6W206|-11 14 15 PI9Izy54xoFN
00JWAC66J66qLKk397lqGq5I4q666qJJ206|-26 12 12 vp3CpfVbibQJ|-45 12 19 mWDLbkKSvpVk|-49 12 20 xqVbib3AskDL
00JWAC66W6qLYXM77qiqVHqH3q6W206|-46 12 15 aRLRpaQ8ag54|-49 12 20 og54aRLRpaQH|-54 12 20 mWFNog54tl2K
00JWAC6J668qKqm77qIrij6TqJ206|-36 11 16 vg2Knf01wnRY|-41 11 22 YRIRvg2KgWQJ|-46 11 20 wUDLUp01YRIR
00JWAC6J669qLYk7KqX5qVH5q64GWW206|-74 12 20 mWPWuWLBWuBH
00JWAC6J669qLYq7KkX5qVH5JW4GWW206|-61 12 18 uW8OWuLBoYBH|-69 12 16 jyLBuW8OWuBH|-87 12 21 tlLBuWBHWu8O
00JWAC6JJ6qK7LqXq9VqHUqWq6W206|-16 13 15 ph54zy2ctlcV
00JWAC6W66MlY7k77qiqVH5q46GWW206|-41 13 21 aRLRpY3AjSIS
00JWAC6W66Mlkk87sVH5q46GWW206|-59 13 15 zyFNpY54mW3A|-61 13 21 pYFNzy54mW3A|-66 13 21 mWFNzy2KWO3A
00JWAC6W66qL978g77qV5r54q666qj206|-17 13 15 ZQJQvgRYPY3A
00JWAC6W66qL978g77qiqUI4qJ6q6W206|-35 12 15 ZQJQPhKSiaRZ
00JWAC6W66qL978g77sIV4gWqJJ206|-22 12 18 pZQZiZ8GPI9I
00JWAC6W66qL978gKqkqIV4gJ6qJJ206|-27 13 17 iZ8GPh9Pme3A|-84 13 21 PI9IiZ2GzyIQ|-106 13 21 jZ3AtlKSZI9I
00JWAC6W66qL978q77qiqVU5j6TqJ206|-42 12 27 wUFNUL3Lqi53
00JWAC6W66qLK8g97qVrI4q666qj206|-7 13 20 YRKRnf3OPq53
00JWAC6W66qLK8g97sUI4qJ6q6W206|-25 10 12 PhKSiaRZgqFN|-41 10 15 tlFNPhQXiaXg|-48 10 20 meQHPhKSiaRa
00JWAC6W66qLK8q97t54qJ3qj206|-44 13 23 oYRYx353qYLa
00JWAC6W69qLK8q77siH5q4TWW206|-28 13 20 qaKSxqRapaLa
00JWAC6W69qLYq777qiqVH5q46GWW206|-29 11 14 xq2ctlcKjUKB|-34 11 19 aRLRzyDLog8O|-39 11 19 zyRZpY3AmW2c
00JWAC6W69qLYq777qiqVH5q66GqJ206|-48 16 24 aRLRzyDLvg2K
00JWAC6W69qLYq777sH5H5q6TWW206|-67 14 24 qaRZgq9PmWPW
00JWAC6W69qLYq7KqX5qH5H5q66GWW206|-66 14 30 gqL4nf4JjpDL
00JWAC6W69qLYqXqI7qiH5j66GqJ206|-40 16 22 wU2Tzy3AmeFN
00JWAC6W6Z6YY77X7r5qVH5q46GWW206|-43 12 17 aRLRpf9HhZ2G|-59 12 23 zyCSaRLRpY54|-68 12 15 mW3Azy53aRLR
00JWAC6W6ZlY7k7qVqhU5jgWW206|-32 13 15 phRYhY2KxfIO
00JWAC6W6ZlY7k7qVr5H5j6TqJ206|-27 14 19 vgRYhY2TxW3O
00JWAC6W6ZlY7k7qiIqV4qJ36qW206|-48 13 15 og3AjS8OmWLa
00JWAC6W6ZlY7k7rIqI54qJ36qW206|-46 12 18 jS2B-_3ASBAB
00JWAC6W6ZlY7k7rIqIH5q6J3qJ206|-54 13 18 og01mW9HjS29
00JWAC6W6ZlY7k7sIV4gTqJJ206|-18 12 18 jSISnSLaSE6E
00JWAC6W6ZlY7k7sU5H5q6TWW206|-33 14 16 qaRZgqCSnf01
00JWAC6W6ZlY7k7sV5H5j6TqJ206|-40 13 17 wbLBxfCKqaRZ
00JWAC6W6ZlY7k7siH5q4TWW206|-48 13 21 qaFNzyCSaRLR
00JWAC6W6ZlY7kqkqh5H5j6TWW206|-21 12 25 hY2Knf3xgx9H|-111 12 22 jyYhyhQYsI9I|-174 12 22 wiYhxh3hqh9H
00JWAC6W6ZlY7kr75qH5H5q66GWW206|-41 12 16 gqCSjp2KmW01|-47 12 19 gvCSmW8Gvp2K|-68 12 17 gWLBnf9PWn8G
00JWAC6W6ZlY7q7qirH5j6TqJ206|-16 14 20 jSLaSI9Ivgag
00JWAC6W6ZlY7q7sHq5q6TqJ206|-45 11 18 vg2KfQKTgRLR|-70 11 21 mW2Tog32wU53|-73 11 16 ve2ToYRZsI9I
00JWAC6W6ZlY7ri7qiH5j66GqJ206|-28 12 19 me8Ovp2T|-37 12 14 zy54me8Ovp2T|-49 12 22 veCSzy54YQLB
00JWAC6W6Zlkk8sUU5jgWW206|-45 13 18 xWRHWdIZuvZT
00JWAC6W6Zlkq74qV8rIj6TqJ206|-15 14 24 wb2TSI9Ivgag|-20 14 25 SI9Ivgagng3O|-21 14 21 vgISZSagng2K
00JWAC6W6Zlkq7qi8qHU5j6TWW206|-23 11 14 wiagng2T|-27 11 20 wb2KxfagngIO|-28 11 20 qiagng2Twe3O
00JWAC6W86qK7Lq9KqGIqH5HqJ6q6W206|-17 13 17 mW54wiQXjU45
00JWAC6W89qLrKqI7qiH5j66GqF606|-64 13 17 veFNeo8Ome
00JWAC6W8Zlkk7rGq55H5j6TjJ206|-35 11 16 xfBHmWQYfmCS|-38 11 15 veFNqaBHxwMU|-42 11 13 mWCSbU3HxwBL
00JWAC6W8ZqY7T77sIV4gWqJJ206|-15 12 17 Pq3ApZ53oYRY
00JWAC6j66JYYKZ7tH5q6TqJ206|69 11 22 vg2cme8GtlcK|55 11 17 me8Ovg2KwbQH|55 11 20 nf2cwn3BnL5L
00JWAC6j66q89LqK77rUVH5q6TWW206|-80 13 17 oYRZwU2Kuw01
00JWAC6j66q89LqX7q57q4VH5j6TWW206|-73 11 16 wUFNUL5Leo8O|-95 11 17 eo8OwUTbme34|-108 11 18 ePJCPeFNeo8O
00JWAC6j6qL7LgXq9VqHUqWq6W206|-11 13 26 gRLRaRICpZSZ
00JWAC6j6qL7qGL7q9Vr4qWq6W206|-30 13 27 aRICpZSajUAI|-95 13 18 meXpwpRHzy2c|-154 13 21 ogRCgX2cPYIX
00JWAC6j6qLqU97qh5qID1q6666jJ6J|-131 10 24 aRISjk8Gip54|-136 10 17 iq54jk4aqxQZ|-178 10 28 ipRajVQZPZIZ
00JWAC6j96q8r877sI54q663qj206|-17 14 15 iaRbwbSbaT2T
00JWAC6j9qLYqK7sVH5q6TqJ206|-44 12 18 qaRahaLajSIS
00JWAC6l6Mq7L7qKqI5rH5j6TqJ206|14 13 19 vg54wiSZiZAQ
00JWAC6lZq7L7s5rH5q6TqJ206|7 14 22 oYCSvg54wiSZ
00JYAC6W69qLqkKqX5qVH5q64GWW206|-69 13 22 jyDLrb2KmW8G
00Ja6C6JJ6qK7LqXq9VqH5HqJ6q6W206|-14 12 16 wp8OmeXQgWQ8|-17 12 18 meXgngLBtlB5|-22 12 20 zy8OmeXQtlOW
00Ja6C6W66q977L8qKqiiH5HI3W6WJS606|-10 12 14 wi2KiH3HmK4K
00Ja6C6W69qLYq777qihVH5q66GWW206|-54 13 18 wU2KULCLaRKR
00Ja6C6W86WM77LKq7qiiH5HI3W6WJW206|-20 14 16 wiB5zy5MiH3H
00Ja6C6W86WM7YKk7q5ViVHW6H3q6W206|-54 12 14 oYB5xoHAwnRZ|-57 12 18 wnHAoYB5xo5M|-61 12 18 uvB5oYHAzyRZ
00Ja6C6W86WX7LKZKiGIqH534WW6q66J206|-13 12 14 iQBQtl8Ozy2K|-13 12 17 xvQXvm4CWOXg|-19 12 17 WOQXxv9POHBH
00Ja6C6W86q977LqXqiiH5HTW6q6W206|-15 14 17 jU4C-_FNUlB5
00Ja6C6W86qK7Lq9KiGIqH5HWW6q6W206|-19 13 16 wiFNtlQXxv8O
00Ja6C6W86qK7Lq9KqGIiH5HWW6q6W206|-20 12 17 tl9PYm8OwiFN
00Ja6C6W86qK7LqXi93IqH534WW6q66J206|-18 13 20 xvB5vm5KYfXO
00Ja6C6Z86WXYKk7h55IiVHW6163q6J6206|-36 12 21 YRIRWgB5gRLR
00Ja6C6j6qLYq977qiqVHqH3q6W206|-41 12 20 mWFNWOQXaRLR|-44 12 16 og8OmWFNxoQH|-48 12 20 aRLRzy8OqzFN
00Ja6C6l6Mq7L7qKqI5qUU5j6TWW206|22 11 16 qaSZjZAItlBQ|4 11 11 nfAIZSBSjSJS|0 11 15 ZSJSjp3CgRC3
00Ja8C6W66q977LqXqiiH5HI3W6WJW206|-22 13 16 wi2KmK5KzyFN
00Ja8C6W66qK7LqXi93IqH534WW6q1666206|-21 11 13 vm2KYK5KgqJR|-59 11 20 YfJRaRIRiU2K|-77 11 19 gqJRYf5MogXJ
00W66AC6b6ZqY7k7MqIqVI4q643q6W206|-14 12 19 nfQZgZToxy1I
00W66AC6b6ZqY7q7MqKqI5I4j643q6W206|-9 13 14 gZ1IjdTBwn52|-46 13 16 jZAgwe1IZIgI|-373 13 28 iZAgwe1IzyLa
00W66AC6b9ZqY7k7qiqVI4q663qj206|-25 13 20 mWBTvp9HjS1B
00W66AC6b9ZqY7k7qir54qH3q6W206|-14 13 16 og9Hnf1IwnCS
00WJAC66W6q9KLXkq53IMIHUW3Wq66J206|-42 11 17 tlcVscOXeX0u|-42 11 13 YqOXeX0unu1G|-50 11 22 gRLRYROXeX0u
00WJAC6MJ6q7M78qKqiqg54qH6q6W206|-18 13 15 nfLawn3CuwDT
00WJAC6W9ZqY7k7qir54qJ3qj206|-22 14 20 og3AvpBTmW53
00WJAC6j6qZLqKqiZq3HqJ6qj206|-16 13 18 wU54vp1BtlcV
00WJAC6j9Wq78KkMq5r5H5j6TqJ206|-13 12 20 jZTFxf32YRKR
00WJAC6j9Wq78KqMq57qU5H5j6TWW206|-28 12 14 ga1IaLCLuv8O|-36 12 16 gW1Ime8OwpKS|-52 12 23 qaZiwiThjShz
00WJAC6j9Zq78KkqV4qiVj6TqJ206|-23 11 20 xf32YRKRvgAI|-25 11 14 YRKRxf32vgAI|-46 11 21 ZjAQxf32vg53
00WJAC6j9qk8qKMsIH5q6TqJ206|6 15 19 jdTctlcVkcL4
00WJAC6m9s3Rq8r4rJq6D66|-33 11 14 PB1BSbCJbTEM|-45 11 13 me1ISa8GPqDT|-56 11 16 -j1ISb8GPIBI
00WN6C6W66q97M8qK7GVViH5HW6J3q66J206|-16 14 22 aRIRgWHAoYRY
00j6AC66J6ZqY7KO7s5i4WT3qJJ206|-23 11 18 pg2KeW1Itl53|-48 11 16 vg2BtlCKqh|-50 11 18 nXQAvg2BXO52
00j6AC66O6ZqY7KI7s5i4WW3qj206|-30 13 18 wpAQpg2Tvp1I
00j6AC6JB6ZXl7k7qiqVI4q643q6W206|-41 14 18 jS29mWL4pjDL
00j6AC6b6ZqY7i7t54qJ3qj206|-22 15 16 me8OwpAQpg2T
00j6AC6b6ZqY7k7qiqVI4q663qj206|-41 12 18 ZQ8Onf1BwnLa
00j6AC6b6ZqY7k7qir54qH3q6W206|-48 13 21 ZQAQpfQAwp8O
00q66C6W66q97r7qIHAiqj3J3q66J206|-58 11 18 qja4xh1BuyBL|-67 11 16 Zj2cqha4oYRY|-75 11 19 Zf3UqjaCeWHA
00q66C6WJq97sVHAiqj6J3q6W206|-40 15 25 wnBRqja4zy1B
00q6AC6J66ZXl7k7qiIqV4qJ36qW206|-44 14 19 wpLaog1Ipy3A
00q6AC6J66ZXl7k7qiqVU5j6TqJ206|-11 12 23 mW1IjS29SI9I|-11 12 19 jS29mW1ISI9I|-18 12 18 wb29mW1IjSLa
00q6AC6J6JMXX87kqi5r54q663qj206|4 12 15 ZRLajpKRYRap
00q6AC6J6mXl7kr5r54qJ3qj206|-12 12 16 oYQZiZBRjSRY
00q6AC6J6mXl7ri7r54q663qj206|-12 12 18 iZBRjSRYqjLR|-23 12 24 jZ29vgBRnfRY|-62 12 18 xZ29Zd1GvgGQ
00q6AC6JJ6q7M78qKqiqg54qJ6qj206|-13 12 19 oYRYhY29vpAQ
00q6AC6W66WX7LKZKqGIqH5HqJ6q6W206|-17 13 18 mW54Ym8OgqJR|-19 13 20 tl54me8Ogq1B|-22 13 18 me54wi9PYm1B
00q6AC6W66q977LqXqGIqH5HqJ6q6W206|-14 12 16 mW54tlJRYmFN
00q6AC6W66qK7Lq9KqGIqHUqWq6W206|-22 15 20 Yf2ctlcVph1B
00q6AC6W66qK7LqXq93IqHUqWq6W206|-16 14 21 pZSZxZXQZx1B
00q6AC6W66qKYqK7q93IqHUqWq6W206|-51 12 16 Yf2cphcVaRIR
00q6AC6W66qZLq774qVqgqj6qj206|-43 12 22 og54wb3HvpQZ
00q6AC6W6Zq7L7kr5rH5q6TqJ206|17 12 17 ZQJQx353jSLR|10 12 18 oY3AvgQZxZ2T|8 12 16 vgQZjZ1IZI9I
00q6AC6W6ZqY7k7qirH5q6TqJ206|-16 14 15 og9HmW29WOQZ
00q6AC6W6ZqY7k7rIqV4qT6qW206|-54 13 22 pZ3AjS2Tog1B
00q6AC6W6ZqY7k7rIqh5qW3qJ206|-69 13 18 ph1Iog54jS3A
00q6AC6W6ZqY7k7sVU5jgqJ206|-19 15 19 pZ9Hwb29vp1I
00q6AC6W6ZqY7k7siH5q6TqJ206|-41 16 19 og1IwbLBxfBH
00q6AC6W6ZqY7kr7qIV4gTqJJ206|-35 13 17 iZLRogQZzyRb
00q6AC6W6ZqY7q7qhrVq6TqJ206|-35 12 19 Zf1IvgRZgWCS
00q6AC6W6ZqY7q7qkqVU5j6TqJ206|-13 16 23 gZ1IvgLawbag
00q6AC6W6Zqki7r8qi4qJ3qj206|-18 12 14 vgEgngagxygq|-36 12 18 oYRYxoaQzx3H|-37 12 17 tlaQoYRYqY1I
00q6AC6W6Zqkkq8iqIhgTqJJ206|-20 12 20 ogQZjZVbqYCS|-68 12 19 jSQZqVESVj3A|-76 12 18 phQZogZgng1I
00q6AC6W6Zqkq7qi8r45j6TqJ206|-13 13 18 vg1Iwb2Kuw3H
00q6AC6jZqY7q7tH5qgqJ206|-13 13 18 pZAQogQZgZ1I
00qA6C6W66WM77LKq7qiiH5HTW6q6W206|-18 14 24 tlJRzyHAhZSZ
00qA6C6W66WM7YKk7q5ViH534W6J3q66J206|-52 12 18 iH8HzyRZgv3A|-66 12 22 ipHAtl2KzyRZ|-68 12 20 aRHiriIRxp1I
00qA6C6W66WM7YKk7q5ViVHW6J3qj206|-43 12 13 vp1BwnHAzyB5
00qA6C6W66WX7LKZKiGIqH5HWW6q6W206|-20 11 20 Ym1GtlGXmvJR|-20 11 15 Yf8Otl1GwiQH|-22 11 15 tlJRYmQHzyHA
00qA6C6W66q977LqXq53IiH5HW6J6q6W206|-7 13 22 tlFNYf8OwpHA|-12 13 22 uvFNYf8OXP1B|-12 13 19 Yf8OXP1BuvFN
00qA6C6W66q977LqXqGIiH5HWW6q6W206|-18 12 19 wi2ctlcViH8H
00qA6C6W66q97YqK7q5ViH5HW6J3q6W206|-17 13 19 wU2KUdFNaRIR
00qA6C6W66qK7Lq9KqGIqH5HqJ6q6W206|11 13 20 jU4CgW1BWQBQ
00qA6C6W66qK7LqXq93IqH5HqJ6q6W206|-1 12 22 jUJRaRXg
00qA6C6W66qZLq774qVqV3qW66qj206|-35 11 18 zyJSyS4SZSLc|-42 11 12 wb3HveQZgZ1I|-55 11 19 tlJSZS4SwbS4
00qA6C6WJWM7YKq7q5ViH5HW6J3q6W206|-43 15 21 wiBRiH3Hzy8O
00qA6C6WJq97YqXq5ViHUW6Tq6W206|-49 12 21 pZSZjZLaga4a
00qA6C6WJq97YriK5iHUW6J3q6W206|-52 14 27 jZLaga4aZjBR
00qA6C6WJq97sVH8iHqJ6J3q6W206|-43 13 18 ga4awnBRqja4
00qA6C6Z66WXYKk7h55IiVHW6663q6W206|-42 15 26 YRIRaRLRwp1I
00qA6C6ZJWXYKq7h5ViVHW6J3q6W206|-55 15 23 oYBRaRIRYRLR
00qA6C6q6q9lqXqiiHUWgq6W206|-27 13 17 phAIwUFNUdBJ
10666JAC6W66qNK8q97r5qIqj41q6J6206|36 15 15 QHaRKRqhRZgZ
1066AJAC6W66qHK8q97sVIqJ41q6J6206|51 12 18 2IiaQHaRKRpj
1066AJAC6W66qLK8q97qhqVIqJ41q6F6606|40 11 15 54ZI2Inf3AgY|39 11 19 FNZI2IgY3Anf|28 11 21 ICZj3HnfCTwn
1066CA666qB66q8M7q987sH5H5j3TJ62J206|51 13 17 RgpgQHnXKmXP
1066CA6JqB66q8r877r9h554IW63WJW206|61 11 17 FVgRBRlcVcjU|55 11 17 cViaRbwbSbaT|54 11 22 cjqjRXiaEMwU
1066CA6JqB6qLr87rMh554q663q6W206|46 13 28 DTtlcVgRBRxW
1066CA6qZ6qLOq3XsHUqWq6S606|-43 11 21 KTPIBIySTBpZ|-53 11 17 5Qph6LwiQiyi|-61 11 18 KMjSISySBPSP
10J6JAC6JJ6qK7LqXq9VMh5HqJ1q6J6206|17 13 20 JRtlcVwU54me
10J6JAC6JJ6qK7LqXq9VMq5HqJ4q6W206|9 13 18 cjsjJRqk54-_|8 13 21 LVqkXQkT54tl|7 13 22 XQqkLVkT54tl
10J6JAC6W66qLK8q95rZqI4q643q6W206|21 12 19 KRme8OpfQHwp|19 12 15 LRxWcVpaQCwp|12 12 17 3RxfRfpfQCzx
10J6JAC6W66qLK8q97qVmIi4WJ43q6W206|16 12 16 8OYRKRtlcVpf
10J6JAC6W6ZlY7i7qiZhUq663q6W206|36 12 18 LawiCKuw02tl|30 12 18 CKwi9HQHcjqj|30 12 16 02wiCKuwLatl
10J6JAC6W6ZlY7q5qiZhUq663q6W206|64 13 20 LRxfRHwicjqj
10J6JAC6W6ZlY7q7qV5ZhG4q663q66J206|79 13 20 RYqYcjxjIZj9
10J6JAC6j6qG7LqXq9VMh5HqJ6q6W206|9 14 18 9IgqXQqkLVkT
10J6JAC6j96l8Mqk7UrV345j6TW6J206|26 12 20 Tbip34
10J6JAC6j9q88MqkqiiV34WJ63qJJ206|25 13 23 3Jvg8GuwIZiZ
10J6JAC6j9q88MqksH5345j6TW6J206|6 13 15 FNxoIZiZSZga
10J6JAC6j9qLMqY7sH5H5j6TWW206|17 13 21 3BwpDTme8Ouw
10J6LAC6W696q8M7q7K5qK5qVVq4463WW206|62 14 23 KDtd9PkcQYpj
10J6LAC6W696q8M7q7KiX55qIVJU463WW206|72 13 24 8Gnf9Ptl4J-t|68 13 25 4Jnf8Gpj9Pjd|59 13 14 01-_8Gnf9Pq-
10J6LAC6W69qLMqKKqX55qIVq4463WW206|61 12 14 DL-_4Jnf8GmW
10JJ6AC6j6qLYsX4q5r66q6JW|5 13 18 53bqLRwpFNqb
10JJ6AC6j6qLbh97qh5qID1q6666jJ6J|129 10 17 L3aRISjk8GPe|62 10 21 LCipRajk8GZI|-13 10 19 LdipISjkdaky
10JJ6AC6q6qLbh9r45qIDqJ666jWJ|103 14 16 BRxjL3aRISjk
10JW6C6W8Aq977LqXHqIiH5q3W6q6W260|9 11 13 B5rbSbwb5Mbk|5 11 21 FNUlB5rb2cxy|-29 11 27 HOrbOgngJRhZ
10JWAC666666W7KK8KZ7qVIqHUq166q6J6206|22 10 16 GOtl54wb2Gnf|11 10 13 29wbQXaSLBzx|8 10 13 54wbGOzx2GaR
10JWAC666666kK978q57qVqhI4q666q6W206|29 13 20 JQxoFNiaGOaS
10JWAC666666kK978q77qV5qUI4q166q6J6206|10 14 17 FNzyQZiZRYgW|10 14 19 GOZQJQzx54tl|4 14 16 QZiZRYwUFNUd
10JWAC666666kKK8q97qVqhI4q166q6J6206|26 12 17 FNiaGOaS
10JWAC66J66kG978q77qV5qUI4q666q6W206|4 13 20 9IxoFNgWQZiZ
10JWAC66J66qLK8X397rGq5I4q666qJJ206|22 13 22 LVvpDLbkKSia
10JWAC66J66qLKk397lqGq5I4q646q66J206|30 11 20 DLbkKSiaRapa|26 11 21 Vbib3A|22 11 19 3CpfQHtlI8
10JWAC6J669qLYk7KiX5qVH5JW4GWW206|91 12 16 PWog8OxW3AnX|47 12 18 2GnfPWuWGPWu|23 12 20 3OwpPXjd54nf
10JWAC6JJ6qK7LqXq9VqH5HqJ6q6W206|14 12 17 54wp8OmeXQtl|11 12 17 8OmeXQtl54wi|11 12 20 FNtl8Owp54zy
10JWAC6W66MlY7k57sVH5q46GWW206|50 13 20 LRzyFNpY54wp|-60 13 21 3Rzy2ctlcjxj|-178 13 18 IXmeXRjS54zy
10JWAC6W66qL978g57qVrI4q666qj206|13 13 23 JQvg8GPI9Ixo
10JWAC6W66qL978g57sUI4qJ6q6W206|32 11 12 JQPh54iaRZgq|-9 11 17 JAPhLBgWKSia|-19 11 14 JCgWLanfaQWQ
10JWAC6W66qL978g77qV5qUI4q666q6W206|26 12 16 QZiZRYPI9IxW
10JWAC6W66qL978g77qVqVV4g6JqJJ206|27 13 16 IOYRKRnL3Lvg
10JWAC6W66qL978g77qiqIV4gJ6qJJ206|23 12 21 8GPhQZiZ9Pme|23 12 17 QZiZ8GPh9Pme|11 12 18 3CvpQZiZLaoY
10JWAC6W66qL978q77qV5qU354q666q6W206|23 13 17 QZiZRYhYFNzy
10JWAC6W66qLK8g97qVqhI4q666q6W206|15 11 16 8GPW3JWf53YR|8 11 19 RYPY3Anf53xq|7 11 19 54nf8GPI9Iwn
10JWAC6W69qLK8q77r5qVH5q46GWW206|39 12 14 KSzyRZpY3AmW
10JWAC6W69qLYq777qihVH5q66GWW206|58 13 14 2KxqRahaIZqx
10JWAC6W69qLYq777qiqH5H5q66GWW206|57 16 21 RZgqL4mW2Knf
10JWAC6W69qLYq777qiqVH5q46GWW206|72 12 17 2KmW3AjUKcsj
10JWAC6W69qLYq7KqX5qVH5q64GWW206|67 14 17 9PmWPWuW8Onf
10JWAC6W69qLYqXqI7qiH5j66GqF606|74 13 21 LBveDLjp67eo
10JWAC6W6Zl7L7kqiIqHijHGWW206|37 12 21 8Guv2Bph9Pnf|32 12 19 L4ph4Axp01nf|31 12 18 01uvL4ph4Awi
10JWAC6W6ZlY7k5sUU5jgWW206|52 13 18 LRgR3Rph9HjU
10JWAC6W6ZlY7k74s5Vq3TqJJ206|33 12 17 2BpZQZiZ3HoY|29 12 17 3JSIJIoY2Tqj|26 12 19 3ASIAIph53nS
10JWAC6W6ZlY7k7qVqh5H5j6TWW206|26 13 24 RYhY2KxW3HjU
10JWAC6W6ZlY7k7qiIq5I4q6636qW206|46 13 14 3Avp2TjdTBqh
10JWAC6W6ZlY7k7r5qH5H5q66GWW206|43 11 16 RZgvCSmWFNwp|30 11 17 Raha2cx303tl|25 11 21 9HgRLRaR3RjS
10JWAC6W6ZlY7k7r5qVH5q46GWW206|58 13 16 CSaRLRzy54pY
10JWAC6W6ZlY7k7rGq55H5j6TjJ206|41 11 17 54jSISbSE5SL|36 11 15 2Kve02jSLVSI|35 11 16 LcqaRZxqZgng
10JWAC6W6ZlY7k7rIq55H5j6J3qJ206|62 11 18 RZqaZiwi3Hve|62 11 13 9Pvp3HjS29pj|42 11 21 3Hve53tlQY-t
10JWAC6W6ZlY7k7rIqI54qJ36qJ1206|77 12 19 54jS3ASI9Iqj
10JWAC6W6ZlY7k7rIqIH5q6J3q61206|71 12 15 54mW2cqaCSjS
10JWAC6W6ZlY7k7s5H5H5JWTWW206|55 13 23 9HqaRaha29wp
10JWAC6W6ZlY7kqiqhU5j6TWW206|33 10 12 2TxfLazx3HgR|26 10 14 2KxfIOfWKYwi|21 10 22 3HgWHGnf53xy
10JWAC6W6ZlY7q74qVrVj6TqJ206|33 12 16 LBSjBHqi2Tvg|13 12 20 CKSI9IvgLBgW|9 12 22 LawbMUbiISZS
10JWAC6W6ZlY7q7qV5qUUq663q6W206|37 13 17 2cYQCKwUFNUi
10JWAC6W6ZlY7ri7qiH5j66GqF606|32 12 19 2Tve54jS02kc|31 12 16 54jSISyS2cxo|26 12 17 FNvp3Ame8Ouv
10JWAC6W86qK7Lq9KiGIqH5HWW6q6W206|17 12 14 54wiQXjU45rb
10JWAC6W86qK7Lq9KqGIiH5HWW6q6W206|16 12 18 8OYmFNtl54wi
10JWAC6W89qLrKqI7q4VH5j66GWS606|72 11 19 8OeoDLnf67jp|67 11 17 DLjpBQpfQKeo|51 11 18 54eoC5uv8Ome
10JWAC6W8ZqY7k7sIV4gTqJJ206|20 11 16 9HoY29YRLRnE|19 11 17 3ApZ53vpQZiZ|14 11 17 CKoY9HYRLRnE
10JWAC6WmlY7kqiqhU5jgWW206|31 13 16 BRpZRYZQ3OjZ
10JWAC6j66q89LqK77q5qHVH5j6TWW206|82 13 19 RZuvJCeo8Ome
10JWAC6j66q8Yq97tH5q6TqJ206|-72 16 21 2KvgFNgWQJwi
10JWAC6j6q987LqXq53IiH5HW6J6q6W206|23 13 15 IZtlAIuvJRYm
10JWAC6j6qG7LqXq9VqHUqWq6W206|26 13 19 9Iph54wpJRgR
10JWAC6j6qL7LgH7q9Vr4qWq6W206|23 12 18 LRaRICpZSajU|17 12 19 XQRL3LphFNwi|8 12 17 XORL3LogLMph
10JWAC6j6qL7LgXq9VqH5HqJ6q6W206|22 15 19 ICgqCMogXOqk
10JWAC6j6qLYq977qiqVHqH3q6W206|46 13 20 8OogFNaR3RpY
10JWAC6j96q8r877qVqVHq663qj206|28 11 16 RHwp3Jpg2Kvp|26 11 16 RbwbSbaT2Tvg|18 11 14 RLvp67pYCJxo
10JWAC6j96q8r877s4554q663q6W206|17 13 20 2KiaRHaTKTme
10JWAC6j9q88rKqiiVHWJ63qj206|31 14 20 2KwiIZjSKfxp
10JWAC6j9qLr87sV54q663qj206|17 13 18 2Kvg3BmeDTgR
10JWAC6j9qLr87sVH5j6TqJ206|23 13 18 2Kvg8OgRKRnf
10JWAC6l6Mq7L7qKqI5qUU5j6TWW206|-5 12 19 54qaSZjZBQrj
10JWAC6lZq7L7ri5rH5j6TqJ206|5 12 13 CSvg54ZSJS
10JWAC6q6qLYgXq9VqHUqWq6W206|11 16 18 BJPI9IphXgng
10JWAC6q6qLYq9KqGIqHUqWq6W206|13 13 15 BJtl8OphOWme
10JYAC6W69qLqkKqX5qVVq44GWW206|52 14 23 DLrb4Jtl2Knf
10Ja6C6W69qLYq777qihI5H5j66GWW206|70 12 16 RZgZQZeY3Axo
10Ja6C6W86WM77LKq7qiiH534I3W6WJ6J206|15 12 16 B5iH3Hxp2KmK|8 12 20 3AiHAHxpB5zx|8 12 20 HAzyB5hZSZjZ
10Ja6C6W86q977LqXHqIiH5q3W6q6W206|17 13 14 4C-_FNUlB5rb|1 13 25 45-_FNUlJRrb|-215 13 21 JRaR45RI9Ixj
10Ja6C6W86q977LqXqiiH5HI3W6WJW206|24 12 23 B5wiHAzy5MeW
10Ja6C6W86qK7Lq9KiGIqH534WW6q66J206|28 12 15 QXgqJRYfFNqk
10Ja6C6W86qK7Lq9KqiiH5HTW6q6W206|13 13 25 QHjU4C-_FNUl
10Ja6C6W86qK7LqXi93IqH534WW6q1666206|24 14 20 B5vm4CiU2cUL
10Ja8C6W66WM77LKq7qiiH534I3W6WJ6F606|11 12 22 5MiH8HhZ3Cyi|8 12 16 2KmK5Kxp3Agq|8 12 17 Hiyi3AhZ2KZR
10Ja8C6W66q977LqXqiiH534I3W6WJ6J206|22 11 18 FNzyHiyi2KmK|20 11 17 2KmK5KzyFNuv|18 11 17 5MzyFNiH3Huv
10Ja8C6W66q977LqXqiiH5HI3W6WJS606|24 13 16 FNwi5MhZ2BZS
10Ja8C6W66qK7LqXi93IqH534RW6q6666206|30 10 15 3AjU4CrbSbib|27 10 15 4CiU2cULELgq|14 10 15 3CjU2KYKDKUj
10W66AC6b6ZqY7k7MVVqVI4WJ43q6W206|22 11 13 53nf1Bwe|12 11 21 1BjdTKnf53we|8 11 23 52WO1BjdTKrb
10W66AC6b6ZqY7k7MqIqI5I4j643q6W206|25 12 17 QZgZ52wnToxy
10W66AC6b6ZqY7q7MqIqIV4j643q6W206|27 11 16 52wn1BuwToxy|6 11 18 AOwn52uw1Bme|4 11 16 FVwn1BuwAOme
10W66AC6b9ZqY7k7q5VqVI4WJ63qj206|42 11 15 53vpBTnfLawn|35 11 16 9HnfBIwn53gY|24 11 16 BTZQAQjZTvuv
10W66AC6b9ZqY7k7qiqVI4q643q6W206|20 13 17 BTmW53nf1Iwe
10WJAC6MJ6q7M78qKqiqIG54jH6q6W206|25 11 15 Lawn3Cuw8OoY|19 11 15 AQwn1Ime3Axq|14 11 21 3CwnLamW8OhP
10WJAC6MJ6q7M78qKqiqV354q646q6W206|64 12 15 1BnfLa
10WJAC6W9ZqY7k7qiqVI4q663qj206|18 13 20 3AmWBctlcjqj
10WJAC6W9ZqY7k7qir54qH3q6W206|19 12 20 8OmW3AogBIjS
10WJAC6W9ZqY7k7sIV4gTqJJ206|55 14 16 1Ive3HpZLa
10WJAC6j6qZLqKTq5Zq3HqJ6qJJ206|19 13 22 1BoYAQZQBQvg|18 13 22 FNUd1BoYAQZQ|8 13 19 AIvp1Bog3Axo
10WJAC6j6qZLqKqiZi3Hq666qj206|30 12 19 1BzyAQtl
10WJAC6j9Wq78KkMq54qiVj6TqJ206|28 12 20 TFYRKRxfAQZo|26 12 21 TMxf32vg53Zj|0 12 23 TctlcVYRLRxf
10WJAC6j9Wq78KkMq5qh5H5j6TWW206|35 14 14 RZga1IaLCLnX
10WN6C6W66q97M8qK7q5VT5H5HW6J3q66J206|30 12 16 FNaRIRgW1IWH|20 12 16 1BaRIRgWHAoY|14 12 21 8OaRIRgP1IoY
10j6AC66J6ZqY7KO7s5GI4WW3qJJ206|24 11 17 2cvp53eWcj|20 11 12 1BnXQAXOBQgZ|20 11 16 2TqhTajZ53vp
10j6AC66O6ZqY7KI7s5i4WT3qJJ206|28 13 19 AQpg2cgZQJoY
10j6AC6b6ZqY7i7s5i4WW3qj206|29 12 19 8OnXOXwnXeve
10j6AC6b6ZqY7k7qiqI5I4j663qj206|38 13 16 9HmW53vpLBgY
10j6AC6b6ZqY7k7qiqVI4q643q6W206|52 13 19 1BgY53zy9Hnf
10j6AC6j6r8sX4q5r66q6D6J|15 15 19 1IxyFNmWISzq
10j6AC6qBq9lqXq5ViHUW6Tq6W206|29 11 23 BRphAIaRIRwU|15 11 17 8OwnBJzyOXeX|7 11 19 BJphAItlFNuv
10q66C6WJq97sVHAiIqJ6663q6W206|69 13 22 BReWa4wb8GWO
10q66C6WJq97sVHAiqj3J3q66J206|27 11 20 BRqja4zy1BXP|13 11 18 3LqhHZoga4gZ|1 11 19 BJqja4XPIQZq
10q6AC66W6q9KLXkq53IiHUW3Wq66J206|39 12 19 2KYKDKph34gq|32 12 21 OXeX0unu1IXP|26 12 22 2ctlcVscOXeX
10q6AC6J6mXl7kqi5r54q663qj206|14 13 20 QZjZ1IvgIZiZ
10q6AC6JJ6q7M78qKqV5qg54q666qj206|13 13 20 RYhY1Bvg29xq|12 13 19 AQYRKRnf2ctl|4 13 19 29YRKRnfLawn
10q6AC6JJ6q7M78qKqiqg54qH6q6W206|18 14 16 29nf3CwnLauw
10q6AC6W66q977LqXq53IiH5HW6J6q6W206|10 12 21 2ctlcVscVMYf
10q6AC6W66q977LqXqGIiH5HWW6q6W206|18 13 20 54Ym1BwiB5tl
10q6AC6W66qK7Lq9KqGIqH5HqJ6q6W206|21 14 30 FNtl8OmW54wi
10q6AC6W66qK7LqXq9355qHUqJ6q6W206|18 12 23 1BwUSZjZ|17 12 20 SZxZXQZx9PYh|0 12 15 3AYh54gWIQZS
10q6AC6W66qK7LqXq93IqH5HqJ6q6W206|27 14 19 FNYf8OmeXgng
10q6AC6W66qKYqK7q9Vq34UqWq6W206|47 14 21 8OmeXgpgLagY
10q6AC6W66qZLq774qVqV3qW66qj206|46 12 17 54wUJSZS4SUd|41 12 20 QZgZ1ISI9Itl|37 12 19 3Atl1BveBSeP
10q6AC6W66qk8q97t54qJ3qj206|56 15 23 3CmeKSnXQJvp
10q6AC6W6Zq7L7itU5q6TqJ206|-16 11 17 JQog3OmW|-55 11 18 JRvg1Iuv3OgR|-88 11 19 LaQJaJvgEgng
10q6AC6W6ZqY7i7t54qJ3qj206|26 14 21 LavgEgngagxy
10q6AC6W6ZqY7k7qVr5H5j6TqJ206|40 14 26 RZnXQXme1Ivp
10q6AC6W6ZqY7k7qiIqV4qJ36qW206|49 13 15 1IjSLaogISbS
10q6AC6W6ZqY7k7qiqVI4q663qj206|39 13 19 9Hvp1Inf29we
10q6AC6W6ZqY7k7qiqVU5j6TqJ206|22 14 19 9HgY29ZQHQYR
10q6AC6W6ZqY7k7qir54qH3q6W206|50 13 21 3AmW53WOLa
10q6AC6W6ZqY7k7rIqI54qJ36qW206|59 12 19 1IhZ3Hog8OmW
10q6AC6W6ZqY7k7rIqIH5q6J3qJ206|55 14 19 1Iog9HqaRaha
10q6AC6W6ZqY7k7sIV4gTqJJ206|36 13 24 RZiZLVogQZjZ
10q6AC6W6ZqY7k7sU5H5q6TWW206|55 14 22 RZgW1GoY54wb
10q6AC6W6ZqY7k7siH5q4TWW206|58 13 23 1IqaFNzyCSaR
10q6AC6W6ZqY7kr5qIhgTqJJ206|27 12 17 LVogQZjZVbZo
10q6AC6W6ZqY7q7qirH5j6TqJ206|15 15 22 1IjSLawbISZS
10q6AC6W6ZqY7q7sHq5q6TqJ206|43 11 20 1Ivg2TgRLRsR|32 11 14 CSwURZogFNUL|31 11 19 CKoYRYx353fO
10q6AC6W6Zqkkq8iqI5Ug6GqJJ206|39 11 21 QZjZVbZo1IpZ|-77 11 20 VbZQ9HzyHQve|-77 11 19 9HZQHQzyVbve
10q6AC6WJqKYqXq93IqHUqWq6W206|59 13 16 BRYf54phFNmW
10q6AC6WmqY7kr5r54qJ3qj206|19 14 21 BRZQ3OmeOQnX
10q6AC6j6qXLq9KqGIqHUqWq6W206|23 17 18 AIphFNmW1Btl
10q6AC6j6qXLqXq93IqHUqWq6W206|115 14 23 XgngLapZJRYf
10q6AC6j6qZ78qKqiqg54qJ6qj206|7 13 20 9HoYAQYRKRnf
10q6AC6j6qZLqK4qVqgqj6qj206|54 15 25 AQog54wb3Hvp
10q6AC6j6qZLqKqiqgHqJ6qj206|17 12 16 2cwU1BoYFNUd
10q6AC6jZq7L7s5rH5q6TqJ206|-4 13 15 AQZQJQog3Awb
10q6AC6jZqY7q7qir54qJ3qj206|23 14 27 AQZQ3AnX8Ome
10q6AC6jZqY7q7qirH5q6TqJ206|16 12 19 AQogQZgZ1IjS
10q6AC6jZqY7q7rIqh5qW3qJ206|56 15 27 AQph1IogRZqa
10qA6C6W66WM77LKq7qiiH5HI3W6WJW206|29 14 18 1BwiHAzyB5hZ
10qA6C6W66WM7YKk7q5ViVHW6H3q6W206|56 12 20 1BwnHAzyB5qz|50 12 17 HAwn1BzyB5qz|48 12 26 IQwn1Itl8OXP
10qA6C6W66WX7LKZKiGIqH534WW6q66J206|27 11 23 QXgqJRYmXJog|14 11 17 1Bxv8Otl3CYm|7 11 20 9HhZSZjZQXgm
10qA6C6W66q977LqXqiiH5HTW6q6W206|19 15 19 1BjU4C-_FNUl
10qA6C6W66q97YqK7GVViH5HW6J3q66J206|17 13 18 2KUdFNaRIRgW
10qA6C6W66qK7Lq9KiGIqH5HWW6q6W206|17 12 20 FNwi1BYf8Otl
10qA6C6W66qK7Lq9KqGIiH5HWW6q6W206|29 13 18 FNwiQiri9PYm
10qA6C6WJWM7YKq7h5ViVHW6J3q6W206|72 13 18 HAoYBRxoRZWQ
10qA6C6WJWM7YKq7q5ViH534W6J3q66J206|43 12 18 BRiH8HaRIRhZ|41 12 22 HiriBRtl1Bxy|7 12 26 BJiH3Htl8OgW
10qA6C6WJWM7YKq7q5ViVHW6J3qj206|46 13 25 BRvp1Bwn8Otl
10qA6C6WJq97YqXq5I5iHUW6J3q6W206|72 13 22 SZgWLaWH
10qA6C6WJq97YqXq5ViH5HW6J3q6W206|51 18 22 FNwiBRiH8HaR
10qA6C6WJq97YriH5iHqJ6J3q6W206|54 15 19 Laga4aZjBRqh
10qA6C6WJq97sVH4iqj6J3q6W206|41 16 20 4awnBRqja4zy
10qA6C6Z66WXYKi7h55qIVHW6663q6W206|56 12 22 IRYRLRwp8Ozy|-39 12 18 9HRI1IWg29wn|-46 12 16 3JRI1IYQJ3Wg
10qA6C6Z66WXYKk7h55IiVHW6163q6J6206|55 13 21 RZWQ9HQf2Ktl
10qA6C6ZJWXYKq7h55IiVHW6663q6W206|62 12 21 BRaRIRYRLRwp
10qA6C6j6qXLq9KqGIqH5HqJ6q6W206|20 15 18 AImWFNwiQXYf
10qA6C6q6q9lqXq5ViHUW6Tq6W206|49 13 18 AIpZSZjZLaga
10qA6C6q6r8ZkqiiHUWgq6W206|124 13 15 OgngLazyBJeW
2066A6Wo66qLK8q77miqVI4IW43WJW206|-21 12 22 meQZgZ5JnX46|-25 12 18 nfQZjZIZgZAg|-32 12 22 jyVMyhQZiZ5J
2066A6Wo66qLK8q77qiZiI4q643q6W206|-29 14 22 tlcVme5CZQCQ
2066AW6j66qL978q77qiZiI4q643q6W206|-17 15 18 ZQJQmeKSgYSa
2066AW6j66qLK8q97qhqVIqJ49q6W206|-27 12 16 xq46ZI2Iia3H
2066AW6j66qLK8q97rZiI4q643q6W206|-21 13 21 me46nXcjpjQJ
2066Ajj66qLK8q774qVr5Vj1Wj6206|-25 12 19 SI2Iog5JZQJQ|-26 12 15 og3ASIAIvp5J|-30 12 18 SjQZiZ5Jog46
2066Ajj66qLK8q77MqIqUI4Ij3WJW206|-57 12 21 qhTMjSQYhMFM|-68 12 21 mW8GqhThohQZ|-70 12 23 ZQ5QjZTMZI9I
2066Ajj66qLK8q77mir54Ih3WJW206|-14 12 20 ZQ5Qme8OoY46|-25 12 19 oYQZjZVqZq5C|-32 12 19 og3AgYRYpYQZ
2066Ajj66qLK8q77qiZhI4qJ3q6W206|-52 13 16 tlcVjSVMSI9I
2066Ajj66qLK8q77qiZqI4qH3q6W206|-17 16 21 tlcVoYQZjZVq
2066Ajj66qLK8qKqX5ZIi4WU3q6W206|-44 14 21 jScqxq5CrbIO
2066Aqj66qLKqK7MqIrH5q6TqJ206|-11 13 20 oYRYjSQZSI9I
2066Aqj66qLKqKZq75rH5j6TqJ206|-19 13 24 ZQ5Qx323vp6C
3066A6Wo66qLK8q77qiZIII4WJ43q6W206|28 12 23 QZgZ5JtlcTjd
3066A6Wo66qLK8q77qiZiI4IW43WJW206|25 11 19 cVmeQZgZ8OxW|25 11 14 cTjdTadjaMgY|8 11 16 FVzycTgYRYqY
3066AW6j66qL978q57rZiI4q643q6W206|21 16 19 JQme8OnXQJwn
3066AW6j66qLK8q97qhZiIqJ43q6W206|36 15 20 cqxq46zxFNnf
3066AW6j66qLK8q97qhqVIqJ41q6J6206|28 13 17 ICnXQJwn46Zj
3066AW6j66qLK8q97rZIII4WJ43q6W206|21 12 27 QJgYJ1nXRYpY|17 12 22 QCnXLapaRajp|15 12 25 KSgYSajZFVZI
3066Ajj66qHK8q77qir5Vj1Wj6206|25 13 16 2IZQ5Qvp46og|-7 13 16 9IZQ5QnfQJvp|-655 13 19 3HIS5JzxFVmW
3066Ajj66qLK8q77qiZIi4WU3q6W206|51 14 18 QZiZ5Jsk46og
3066Ajj66qLK8q77qiZhI4Ij3WJW206|44 12 19 cTqhTMhMFMxq
3066Ajj66qLK8q77qiZiI4q643q6W206|33 13 16 3AtlcVnf5CZQ
3066Ajj66qLK8q77qiZqI4Ih3WJW206|22 11 17 cVoYQZjZVqZq|13 11 17 cjpjQYog5Jnf|-4 11 17 cToYTMYRLRia
3066Aqj66qLKqK7Mq55rH5j6TqJ206|8 13 18 RYjSQZSI9IxW
3066Aqj66qLKqKH9q75rVj6TqJ206|40 13 19 QZSI9IxW|1 13 18 6LvpIZs9Toxy|-7 13 23 6CqaISZSTMve
306Aq6W666qKYqK7qIrij6TqJ206|29 11 19 5CvgRZgaLasa|16 11 21 FNnf5JvgRZsI|7 11 17 2KwU3BULELqi
60J66J6j69qLYq7KqiMqU5q66Gq26606|-10 13 15 xyIZjZQZog46
60J66J6j69r8q7KqY5MqU5q66Gq62606|13 14 20 jZQZog03tlcK
60J66J6j69r8qXqX5Mqiq66Gq62606|-2 13 19 ogCQgZQZvgZg|-7 13 22 tlcKogCQgZQZ|-46 13 26 sz46tlcKog53
60J66J6qB66q8M7q987sH5H5j6TWW206|-48 13 19 gRKRwiQHxW42
60J66JqB66qL97qXqiZqUqH3q6W206|-35 13 19 oY6LmeRYpY03
60J66WW666qB7K8qKqirij1Wj6206|-14 13 14 zxIQog8OwULa|-22 13 15 og5Jzx46gYHG|-33 13 19 qx5CvgHXxh46
60J66WZB66q78K8q77qiqV354q646q6W206|6 14 19 iaRapa42xqQZ
60J66WZB66q78K8q7r57qI3Hq646q6W206|0 12 15 paLaha5JZQHQ|-98 12 22 haLapaIZgZ9a|-757 12 16 hYajpj5Jzy
60J66Wj66qLM8qB77GsU5q6TjJ206|-49 13 24 jp42pfQJve5C
60J66Wo66qLK8q77qiZqI4qH3q6W206|-19 16 20 oYQZjZcqxqIZ
60J66Wo66qLK8q7Zq35r54q666qj206|-41 11 20 vg03xW8GYq5C|-44 11 15 YP5CxW46PI9I|-51 11 20 me03xW5CZQ
60J66WqB666lM7qL7Krh5H5j6TWW206|-60 13 19 wiRiri42ga5C|-69 13 18 gRKRxWFVtdUc|-81 13 25 tdFNhZUcjySZ
60J66WqB66q8M7qL7sVH5j6TqJ206|-59 13 16 vgEUgRKRwi
60J66WqB66q8YqKKq557qiqJ41qW6206|-39 12 15 vg42me21gRLR|-40 12 18 me42vg21nXEU|-53 12 17 YRLRvg42meFV
60J66qWB66q8M7q7KqX5UiVq66GqJ206|-103 11 15 rb42vpSbkb6C|-106 11 16 mWEUdT42WOFV|-112 11 20 vpEUdT42rbUb
60J66qWB66q8Xq7KqI7Zq5545j66GqJ206|-15 14 23 iZQZme8Ozy6C
60J66qb66qLKqXqiZqUqJ3qj206|-15 15 20 tlcVzy6Log5J
60J6W6Z669q78K8q77qiqV354q646q6W206|-19 12 19 nf46wnCJxq54|-22 12 18 jS46xq3ArbEM|-26 12 16 xq46jS3ArbEM
60J6W6j66qL978q77qiZqI4qH3q6W206|-14 16 24 ZQJQoY46me8O
60J6W6j66qLK8q97rZqI4qH3q6W206|-16 13 20 me8OoY46YRKR
60J6W6j69qLM8q777qiqVH5q66GqJ206|-48 12 16 aRLRzyDLvg46|-52 12 21 xyRajUKctlcB|-53 12 16 tlFNaRLRzy3A
60J6W6j69qLMqK87sHU5jgWW206|-63 12 20 ph46zyDLgRKR
60J6W6j86qK9789q7qV5qU354q666q6W206|-14 11 13 YRIRhq8Gxf01|-20 11 16 nfKShqLawnag|-26 11 16 skMVhq46nfVc
60J6W6q69q88MqksHU5jgWW206|-6 11 15 ph3BjUCUwUKl|-17 11 20 mW8Oph46wiHR|-24 11 19 meIZphKfxpZj
60J6W6q69qLM8qK7sVH5q6TqJ206|-44 12 18 qaRaha3xzxLa|-59 12 23 vpFNog8OqaRa|-61 12 20 vgRZgP3BqiZi
60J6Wq666qL97qXmirHIj3Wq6206|-25 13 22 vp6Log3AzyLB|-27 13 18 og6Cvp3Azy46|-28 13 14 zyFNog6Cvp46
60J6Wq666qL97qXqiZqUqJ3qj206|-30 15 19 tlcVog6CzyFN
60J6Wq669qLqk77rMq5H5q6TqJ206|-46 14 20 oYRYtlcKhYSa
60J6Wq669qLqkKqI7Zq5H5j6TqJ206|-47 13 15 qi6LiZQZwULB
60J6jW666qKK8qKqkr5Vj1Wj6206|-14 14 16 iZ3HzxIQvpQZ
60J6jj66qLK8q774qVr5Vj9Wq6206|-30 14 17 xq02SI2Iog3A
60J6jj66qLK8q77MqIr54qJ3qj206|-30 14 20 nf02oYQZjZIZ
60J6jj66qLK8q77mir54Ij3Wq6206|-17 15 19 nf02wnVjqjQZ
60J6jj66qLK8q7Zq75r54q663qj206|-37 13 22 vg8GjSISZSLa
60J6jj66qLK8qK4qXr5Vj1Wj6206|-14 14 19 SI9IiZ5Jwi46
60J6jj66qLK8qKmkqIV4IJJ3Wq6206|-4 16 26 jZVqxqIZiZ5C
60J6jj66qLK8qKqhqIVVJJ9Wq6206|-5 13 16 xqIZiZ02wi5J|-32 13 19 Zq5Cwn46vp3A|-420 13 24 ZIqxI3xq39qz
60J6jj686q8M7q777qIr5H5j6TqJ206|-23 11 17 vgRZgaCMme5C|-30 11 17 jpRZpaCMme5C|-30 11 19 xWC2YR2HWoHR
60J6jj686q8M7q777qiqVH5q66GqJ206|-71 13 17 aRCRvg3Bme5C
60J6jj686q8M7q777sH5H5q6TWW206|-58 13 18 me9Huv02wp3B
60J6jj96qLK8g77qir54qJ6qj206|-19 13 15 nfQZiZ5Jzy02
60J6jq666q8YqKKqI7qiqU1qW6206|-32 12 22 oY3Bvg42meFV
60J6jq66qLrKqY5qV33q666qJJ206|19 12 19 vg5Quw3Jjc8O|10 12 15 me8OvgOWgWZj|9 12 14 jc5Qvg3Juw8O
60J6jq68qLrKqiqVMq663qj206|13 13 18 qjIZwiCIvp5Q
60J6jq68skqY5qVGq666qj206|6 13 26 wiCIvg5QuwQH
60J6qj666q8M7q777sVH5q6TqJ206|-27 15 28 oY6CxW3BvgRZ
60J6qj666q8M7q7KqKr5H5j6TqJ206|-38 11 16 hY3xzxKYvgYG|-127 11 16 wiYhvg02uw3B|-128 11 17 vgYhwi02uw9H
60J6qj666q8M7q7KqX5qVH5q66GqJ206|-81 13 16 jp3Brb42bSIS
60J6qj666q8Xq777rMq5H5q6TqJ206|-16 14 18 oY6CYRCRvgcK
60J6qj666q8Xq7KqI7Zq5H5j6TqJ206|-3 12 17 me5CnXQXtlcK
60JJJ6j69qLYq7Kqir45q66GqB6206|-8 14 17 zx2cxyIZjZQZ
60JJJ6qJqLbq9r45qHDqW66jWJ|-82 12 14 gP46ogBRxjLC
60JJJW6J6kK9qkbi57qiqJ64qj206|-76 12 17 rbajzj2cjr6L
60JJWJJ6q7OYq77qir54qJ6qj206|-14 12 21 vpCKnfQZiZ9P|-18 12 17 ZQIQnf2ToY03|-19 12 20 nf2cZQIQweQA
60JJWj66qB8K8q77qirH5q6TqJ206|7 13 18 qi5Cnf2BoY03
60JJWj66qLYqB77t45q6TqJ206|-28 12 19 me2TnXQoxoTo
60JJq6J6q7Oqk7t54qWqj206|-19 17 18 pZ6LZQIQnf2c
60JJq6O66kkqK74qVr5qW6qj206|-31 11 16 oY6LwpRYmWQZ|-39 11 19 nf5JSj6L|-60 11 16 Sj6Lvp9Pnf29
60JJq6O6q7LqT77t54qWqj206|-13 13 23 PIAItlFVnf2T
60JJq6O6q7LqT7qkrI4q6Jqj206|-36 12 18 PY6LpZ2TxWCK|-93 12 21 PIAImWEUjSIR|-116 12 22 xW2Bvg6LPIBI
60Jj6W668qKqm77tIq6TqJ206|-17 13 16 oY46vg2KnfRY
60Jj6j66MlY7k77sI5H5j6TqJ206|-39 11 17 wU2KgYRZqiFN|-47 11 16 gYRZqi46iZSZ|-60 11 16 wi3CiUFNULEL
60Jj6j66WYYKk4q9I7q34r66q6W206|9 11 18 rj46jaXgngIS|-20 11 18 fW2BrjXgWIBI|-25 11 16 gqXJwb46oYRY
60Jj6j66qL978g77qir54qJ6qj206|-9 15 19 oY46vg8GPI9I
60Jj6j696q8Yq7777q5r5H5j6TqJ206|0 15 11 YRLRxfRAfgAP
60Jj6j696q8Yq7K7q57qi545j66GqJ206|-21 12 22 iZQZnXSahaTa|-46 12 18 zySahaTajU2c|-84 12 18 tl46iZQZvp8O
60Jj6j696q8YqX7q57qiH5j66GqJ206|-10 14 26 vpLBzy46YQSa
60Jj6j696q8qk877sIH5j6TqJ206|0 13 7 xfRAfgAPgYPA|-30 13 20 vg2KqaRgngTa|-37 13 18 qaTahaRXvg3x
60Jj6j69qLK8q77siH5q6TqJ206|-21 14 27 qaRahaLax3C3
60Jj6j69qLYq7KqX5qVH5q66GqJ206|-30 12 17 mWFNjdEMrbSb
60Jj6j69qLYq7KqkqVH5q66GqJ206|-32 12 25 ha2cx303wicK
60Jj6j6ZlY7k7sVU5jgqJ206|-10 11 16 pZ3HZQHQnXQJ|-46 11 14 xW46pZ3HzxLa|-60 11 20 tlCSpZSajSFV
60Jj6j6ZlY7k7siH5q6TqJ206|-46 14 21 ogCSqa46vpFN
60Jj6jmqY7T7r85qHUqWq6W206|-24 11 23 aSLVzy46PzDL|-24 11 19 PY46phCKmW9H|-25 11 14 mW8GPYCKYm9P
60Jj6q666q89LqK77sIH5q6TqJ206|-61 12 19 vgSahaTajdIC
60Jj6q666q89LqKKqXqH5H5q6TWW206|-52 12 25 jpFVhaTagPVd|-53 12 20 haTajd2KwUJC|-68 12 20 jd46haRarjaj
60Jj6q66qLr77qiLq5HqH39jW206|0 12 25 zrcixyioyxou
60Jj6q66qLr77qiqV84qH32jW606|0 13 23 xyioyxounfIX|-504 13 25 aRixqx3RjU46|-505 13 24 jSISxyioyxou
60JjW6666kK97qK7qir54qJ6qj206|-11 13 22 nfQZiZ6CoYCT
60JjWJ66kL97q377qir54qJ6qj206|-14 13 21 ZQJQPI9IoY6L
60Jjj66ZX8kk7sUU5qgWW206|-29 12 21 phFNmW6LqaRZ|-37 12 20 mW6LpZ29wUCK|-38 12 21 uv29ph6LqaRZ
60Jjq666qL97q377t54qWqj206|-9 17 20 pZ6LoY46vgRY
60Jjq6696q8qk777sIH5q6TqJ206|-40 12 25 oYRZqi6Lzy46
60Jjq6696q8qkK7q57qiH5j6TqJ206|-6 11 22 qi6LiZQZnXSa|-14 11 20 nXQXmeSahaTa|-52 11 25 zy6LqiSahaTa
60Jjq66Zlkk7tH5qgqJ206|-37 12 21 vg9HmW6Lph46
60Jq6W666q78K8q77qir54qJ3qj206|8 13 19 oY5Jvg46ZQHQ
60Jq6j666q8Yq7777sIH5q6TqJ206|-23 13 19 oY5CYRLRvg2K
60Jq6j666q8Yq7K7q57qiH5j6TqJ206|-23 14 16 qi5JiZQZYQJQ
60Jq6j66qLK8g77t54qWqj206|-18 14 19 oY5JpZ46ZQJQ
60Jq6j66qLK8q77tH5qgqJ206|4 13 17 pZQZjZ5CoY3H
60Jq6j66qLK8qKqkrH5q6TqJ206|-4 13 19 jZ3HZI9IoY5C|-106 13 18 wb3HoYZgvgHn|-128 13 17 wUFNUL3Log5Q
60Jq6j686q8Xq777sVH5q6TqJ206|-29 13 15 oY2KvgRYhY3x
60Jq6j68qLKq377t54qWqj206|-7 15 21 pZ8GPqCMoYRY
60Jq6q666q8YqKKqXqVH5q6TqJ206|-32 12 15 haRax343jd34
60Jq6qJqLrKsVHqJ60qWJ|73 11 23 oY5QwiQiriBR|67 11 15 wiBRr-5C|57 11 17 zqBRoY5QryRY
60JqW666JXKXqKqkr54qJ6qj206|-13 12 14 iZCKnf5JweJe|-67 12 16 jZCSZq5QoY6C|-91 12 19 xZCSZp5Qnf3J
60JrJ6qLr77t5qdqW|-244 14 17 qiFVpZSZiZ3d|-277 14 21 ogRZry5Qxo2K|-282 14 23 ry5Qog6LnXQJ
60WW6q69Wq78KkMsIH5q6TqJ206|-10 14 17 oY46jZTFYRKR
60WW6q69qk8qKMsh5qgqJ206|-7 13 20 phFNoY1InfRZ
60WjZ666q7X8q77qir54qJ3qj206|-8 16 21 oYRYvpQZjZYg
60Wjj66WXK8KkMq5rU5jgqJ206|10 12 20 xf3Hph1BwiHf|2 12 16 YRKRph1Gvg5C|-18 12 23 nf5Cph1B
60Wjq66Wq78KkMsh5qgqJ206|1 14 18 oYAIYRIRxf3H
60jJ6qJrBq9r45qHr660jWJ|-89 13 31 ri1IgPQHog8G
60jJ6qJrOqKqZrQq666qW|-397 12 22 xcMo-qFVqZow|-648 12 16 kjBRtlMVsc2c|-717 12 23 kdBRscFVzPAI
60jJ6qJsMKqosj0qW|-443 17 31 pZQZrkaMxcMo
60jJ6qJskqZBsW60qW|-289 13 18 rkaMxcMo-qoh
60jJqWshrbsDqWJ|114 13 17 r-dZqiZSpZSK|52 13 26 skdZryZSvg1I|-9 13 20 ridUirUSpZSL
60jWqJskqosd6qW|-431 13 38 qr5QpZQZrkaM
60qJ6j6ZqY7k7tH5qgqJ206|-18 16 25 og46pZ9HZQHQ
60qJ6j6ZqY7q7qkrH5q6TqJ206|-36 13 20 jZ46Zf1IvgRZ
60qJ6qJ6JrZK557siq6066q6|186 13 15 pZQZryBRTLEL
60qWq666Jrk7557siq6066q6|202 12 25 pZ1I-j2TZSTa
60qWqJskqlsdqj|-388 14 31 phaLqyBRzq5J|-396 14 16 vgBRqy5QzP1I|-412 14 18 ogBRphaLhZ5J
60rW6skqksdr6|-424 13 30 ogZgpyCSng|-438 13 30 py1IogZgvgRZ|-443 13 25 -jCSpy1IogZg
70J66J6j69qLYq7KqiMqU5q66Gq62606|0 13 21 LBogFVvpVdsz
70J66J6j69r8q7KqU5Mqiq66Gq62606|0 14 25 QZogCQgZQZve|-88 14 24 SZaSLBs9019s|-750 14 19 Laya42acQZca
70J66J6qB66q8M7q987sH5H5j3TW6J206|66 13 16 42uwQHgRKRnX
70J66JqB66qL97qXqiZqUqH3q6S606|31 12 22 6LtlcToY46me
70J66WZB66q78K8q77qi5qI3Hq646q6W206|7 12 16 RapaLaha5Jzy|-8 12 24 QZgZRapaLaha|-13 12 21 LapaRaha5Jzy
70J66Wj66qLM8qB77Gsiq4TjJ206|63 12 24 QHULELoYRZpa
70J66Wo66qLK8q77qV5ZqI4q643q6W206|13 15 21 03tlcVnfRYpY
70J66Wo66qLK8q77qiZiI4q643q6W206|28 14 20 QZiZ5JtlcVzy
70J66WqB666lM7qH7Ks5H5j6TWW206|86 14 24 KRxW42wi21zw|-477 14 25 BRjURJUKJKwi|-638 14 16 BDRLDLjU42UK
70J66WqB66q8M7qL7sH5H5j6TWW206|55 14 22 EUgRKRxW42wi
70J66WqB66q8YqKKq557qHIqJ41q6J6206|49 10 14 42meFVrjajqj|12 10 18 EMme42nXFVYQ|1 10 15 RYpYBKme5JnX
70J66qWB66q8M7q7KqX55HiVq6663qJ206|122 11 17 Sbkb42ve5JeY|91 11 16 42bSISdjSjxj|62 11 18 5JxV43Vq6C-_
70J66qb66qLKqXqiZiUq663qj206|20 12 16 6LtlcTqhThxh
70J66qb66qLKqXqiZqUqH3q6W206|39 12 16 6Lme03tlcVnX
70J66qm6qLOq3XsHUqWq6W206|-54 13 14 42zyKTga6Cog
70J6W6W668qKMqM77qIqhij6TWW206|25 13 23 46nf3BgWQJqa
70J6W6j66qL978q57rZqI4qH3q6W206|23 13 19 JQoY46YRKRpf
70J6W6j66qLK8q97qVmqI4q643q6W206|19 15 21 46tlcVYRKRme
70J6W6j68qL97qXqiZiUq643q6W206|20 12 15 3Azy46skDLpz
70J6W6j69qLMqK87sH5H5j6TWW206|66 14 17 46gRKRwp3Auw|56 14 21 FNgRKRwp3AmW|44 14 18 3BxWDLwi46gR
70J6W6q69qLMqY7sHU5jgWW206|12 13 15 46pZIZjSRgng
70J6Wq666qL97qXqiZqUIj3Wq6206|27 13 19 cVog6CjdVqxq|18 13 21 cToY6CYRCRvg|5 13 20 cjqj6LoYRYjI
70J6Wq666qL97qXqiZqUqH3q6W206|33 13 15 FNogcTzy6Lsk
70J6Wq669qLqk77qImq5H5j6TqJ206|48 13 17 RZme8Oqi6LiZ
70J6Wq669qLqk77rMHVH5q6TWW206|72 13 27 FNqaRZtlcKeY
70J6jW666qKK8qKqirij1Wj6206|14 12 20 5Jwi46vp54pj|12 12 14 8Owi5JvpOWoY|11 12 16 31oY5JYQJt-_
70J6jZ666q78K8q77qiqV354q646q6W206|18 13 15 5CjS46rb02xq
70J6jj66qHK8qKqkr5Vj1Wj6206|20 15 23 9IiZ3Hog5Cwi
70J6jj66qLK8q774Zir5Vj3Wq6206|35 14 16 Vqxq02Sj3HZQ
70J6jj66qLK8q774qVr5Vj1Wj6206|25 15 23 02SI2Iog5JZQ
70J6jj66qLK8q77Mq55r54q663qj206|35 14 18 RYqY3Avp03xW
70J6jj66qLK8q77MqIqIV4jJ3qj206|41 12 19 QZjZIZiZ5JoY|28 12 16 5CZQCQoYRYx3|24 12 19 02oYRYfY5Cwn
70J6jj66qLK8q77MqIr54qH3q6W206|31 13 24 QYjd5JdTKTnf
70J6jj66qLK8q77miqIV4IJJ3Wq6206|22 13 18 QZjZVqZq5Cvp
70J6jj66qLK8q77qiZhI4qJ3q6W206|54 13 23 02tlcTZQ5QjZ
70J6jj66qLK8q77qiZqI4Ij3Wq6206|22 14 19 cVnf5JoYRYfY
70J6jj66qLK8q77qiZqI4qH3q6W206|20 15 19 02tlcVoYQZjZ
70J6jj66qLK8q7Zq35r54q666qj206|39 12 21 3Avg8Gxq03zx
70J6jj66qLK8qKmhqIVVJJ3Wq6206|14 13 19 VqxqIZiZ02wi
70J6jj66qLK8qKqhqIVVJJ1Wj6206|4 13 18 02wnIZnZ5CoY|4 13 18 IZiZ02wi5JoY|-9 13 22 3Hwn5CoY46zw
70J6jj66qLMqK87sHU5jgWW206|74 12 17 5Cnf3BwnDLph
70J6jj686q8M7q777qiqI5H5j66GqJ206|73 15 23 3BvpRZgZQZme
70J6jj686q8M7q777riH5H5JWTWW206|55 13 23 3BuvFVtdIZjt
70J6jj6qYYg77qiZqI4qJ6qj206|28 11 13 3HoYRYveCKtl|25 11 16 CKoYQZiZ5JwU|22 11 16 QZiZ3AtlcVPI
70J6jj6qYYq77MqIr54qJ3qj206|23 13 17 CKvp5CoYRYpY
70J6jj6qYYq77mir54Ij3Wq6206|24 13 18 CKjSVqxq3ASI
70J6jj6qYYq77qiZqI4qJ3qj206|26 18 21 CKtlcVnfQZjZ
70J6jj86qKK89q7qV5qU354q666q6W206|23 13 20 5JmW8GhqRYqY
70J6jj96qLK8g77qiqUI4qJ6q6W206|53 13 20 8GPIBInf02gq
70J6jq666q8M7qL7sVH5j6TqJ206|114 16 28 3Bvg42gRKRwi
70J6jq666q8YqKKq557qiqJ41qW6206|29 13 22 3Bvg42meFVrj
70J6jq66qLK8qKMqIrH5q6TqJ206|0 11 12 IXveXIev|0 11 15 5CoYRYxW46WY|-4 11 15 01jdTcnfcVwn
70J6jq66qLr879sIHqJ3qj206|71 10 13 3Bme42nXRbwb|49 10 19 5Cme|39 10 19 EMzy3BoYRXme
70J6jq68qLrKqiMq5Hq663qj206|-1 13 18 CMvg5Jwi46uw
70J6jq68qLrKqiqVGq666qj206|-6 15 21 IZwiZjxj3Bvg
70J6jq68skqY5qV33q666qJJ206|-3 12 18 CIvg5Quw46jc|-12 12 20 EMvpCIuw5Epf|-14 12 17 8OvgCIuw5Q-_
70J6qj666q8M7q777qIr5H5j6TqJ206|23 13 21 RYhY3xzxKYvg
70J6qj666q8M7q777qiqVH5q66GqJ206|96 14 18 RZjd3BrbSbkb
70J6qj666q8M7q777sH5H5q6TWW206|61 13 24 3Bme02wp6Cuv
70J6qj666q8M7q7KqIrU5j6TqJ206|30 11 18 3xzxKYvgIZqi|14 11 20 KYxoYKzx32wp|-10 11 25 SajpLTvg5Crj
70J6qj666q8M7q7KqX5UiVq66GqJ206|97 14 20 3BrbSbkb42vp
70J6qj666q8Xq777qImq5H5j6TqJ206|20 14 18 RZme8Oqi3BxW
70J6qj666q8Xq7KqI7ZIVH5JJ6TqJ206|5 12 18 8Oqi3BiZQZzy|2 12 27 32nXQXqi6NiZ|2 12 19 3BnXQXxW8Ovp
70J6qj666q8Xq7KqI7Zq5545j66GqJ206|30 13 14 3BxWIXWf8OiZ
70J6qj66qLKqK7MqIrH5q6TqJ206|10 13 19 02oYRYjSQZSI
70J6qj66qLKqXqiZqUqJ3qj206|21 14 19 5JtlcVzyFNjS
70J6r666q8r7KqI7qiqU1qW6206|29 12 21 6LoY3Bvg42me
70JGJ6qJqLrKqlqVVq6096jJ|99999 245 2 IZ
70JJJ6j69qLYq7Kqir45q66Gq26606|18 12 15 2cxyIZjZQZog
70JJJ6qJqLbh9r45qdqW66jWJ|160 13 21 46ogBRip8Gxj
70JJJW6J6kK9qkbi57qHIqJ64q6W206|75 13 24 2cxW6Cqk46WO
70JJWWB66q78K8q77qiqV354q646q6W206|6 14 24 5CiaQZgZIXhP
70JJWj66qLYqB77GsU5q6TjJ206|74 12 18 2Kvp5Cjy03yh
70JJWj66qLYqB77riq45JWTqJ206|21 11 21 5CnXQHvgSajU|17 11 17 QHvgRZgWHGnf|11 11 16 Sajp2KnXQZpf
70JJWj6qYYqB7tH5q6TqJ206|31 12 18 CSmeSanXQHjp
70JJq66J6kKr7bi57qiqJ64qj206|72 13 25 5Jvg6Lrbajzj
70JJq6J6q7Oqk7qir54qJ6qj206|25 11 22 6Lvp2ctlcVoY|11 11 14 2coYQZYRIRvg|3 11 17 CKnfQZiZ5Jwe
70JJq6J6q7Oqk7sIV4jWqj206|22 12 21 2cwnDLtlcVpZ
70JJq6O6q7Gqk7t54qWqj206|15 14 25 AIpZ6Lnf2cZQ
70JJq6O6q7LqkqgrI4q6Jqj206|28 12 16 6LvgCKnf5Jwn|14 12 21 CKnf6Lwn5JnL|12 12 17 2TiaTMYR6LRI
70JJq6O6q7rK74qVr5qW6qj206|45 11 20 CKoY6LYRKRvg|32 11 20 6LvpCKnf9PmW|16 11 20 2ToYDLShRYhQ
70JJqb6qYqT77t54qWqj206|51 12 19 CSphSahaRajU
70JJqb6qYqT7qkrI4q6Jqj206|36 15 18 8GPY6Lvg9PgR
70Jj6W668qKqm77qIrij6TqJ206|37 12 20 46vg2Kxo|32 12 15 2Kvg02YRIRxW|12 12 21 RZvp46paQHqi
70Jj6j66MlY7k77qiqI5H5j66GqJ206|65 12 18 FNzy46vp2KaR|55 12 19 46wURZve2KgZ|18 12 15 Raha46xqFNve
70Jj6j66qL978g77qV5r54q666qj206|8 17 22 46ZQJQvg54xo
70Jj6j66qL978g77qiqUI4qJ6q6W206|43 12 17 46ZQJQPhQXia
70Jj6j66qL978g77sIV4gWqJJ206|30 13 18 46pZQZiZ8GPI
70Jj6j66qL978q77qiqVU5j6TqJ206|42 13 21 46ZQJQnXQJvp
70Jj6j66qLYqK4q9I7q34r66q6W206|-3 15 16 2KwU3AULELSc
70Jj6j696q8Yq7577sIH5j6TqJ206|12 12 15 LRxfRAfgAPgY|-72 12 24 3RvgRBxfBKjU|-460 12 15 IXjS46vgXRxf
70Jj6j696q8Yq7K7q55qiH5j66GqJ206|6 11 21 QZnXSahaTajU|-3 11 17 SZzy46veFNwp|-19 11 19 SajSIZvg46ha
70Jj6j696q8YqX7q57qiH5j46GWW206|43 10 15 8OzyLBYQ|31 10 21 LBzy46YQ8OpY|21 10 22 46zyLBYQCLpY
70Jj6j69qLK8q77siH5q4TWW206|35 13 15 KSqaRZpY3AmW
70Jj6j69qLYq777qiqVH5q66GqJ206|43 14 19 46vgRZgq67tl
70Jj6j69qLYq777sH5H5q6TWW206|78 13 23 RZgP46mW2KPe
70Jj6j69qLYq7KqX5qVH5q46GWW206|65 13 14 2KjUKcrjc2mW
70Jj6j69qLYq7Kqir45q66GqJ206|31 13 19 46vgFNwi2Kx3
70Jj6j69qLYqXqI7qiH5j66GqJ206|83 14 19 LBve46uv54jp
70Jj6j6ZlY7k7qVr5H5j6TqJ206|45 12 14 RZqi46iZQZzy|32 12 20 46vgRZgWLBqi|30 12 17 RYhY3xzxLajp
70Jj6j6ZlY7k7sU5H5q6TWW206|44 13 18 46qaRZgvCSmW
70Jj6j6ZlY7k7sV5H5j6TqJ206|60 13 14 CSqa46wURZgZ
70Jj6j6ZlY7k7siH5q4TWW206|49 13 22 CSqa46aRLRzy
70Jj6j6ZlY7ri7qiH5j66GqJ206|40 13 23 46zy54jSISyS
70Jj6j8ZqY7T77sIV4gWqJJ206|13 14 15 46pZ3APqQZiZ
70Jj6jmlY7T7rIqHUqWq6W206|13 13 19 IZaSLVph46sc
70Jj6jmqY7T7IqYqUUqWq6W206|14 11 28 LVzy46PYBJSJ|-14 11 23 L6phZPgP8GPg|-66 11 19 LcjZQZxcZgpg
70Jj6q666q89LqK77rUVH5q6TWW206|76 14 22 46oYRZwUTbuw
70Jj6q666q89LqK77s45H5q6TWW206|70 12 21 46wUSajp2KgP|63 12 22 SajpFVhaTapf|55 12 17 FNgPJCjd46dM
70Jj6q66WY7LKq7qIqiU5j6TWW206|55 13 22 2Tjy3BrjSakc
70Jj6q66qL7LgXq9VqHUqWq6W206|9 12 21 46gRLRaRICog
70Jj6q66qL9qGXsIUjWq6W206|3 13 15 46pZ2BzySZgZ|1 13 21 2Bzy46PIBIjS|0 13 20 3LpZ46PI9IZS
70Jj6q66qL9qGrKqVUjJ6q6W206|1 11 16 46gZ3Log2Ttl|-15 11 19 Zgzy2KjU3LPI|-20 11 19 2KgZ46ogKTwU
70Jj6q66qLYq9KqI7qiH5j6TqJ206|68 11 17 46wUFNUL3Lvp|49 11 20 8Oqi46iZIZjZ|26 11 18 2Bqi46iZQZvg
70Jj6q66qLqm77qiLq5HqH3q6W206|0 15 19 Qrzrcixyioyx
70Jj6q66qLr77qiLq5HqH32jW606|-28 12 17 cixyioyxounf|-191 12 22 RapaDTjUcrar|-201 12 20 cr-r8OmW2K
70Jj6q696q8r877sI54q663qj206|17 13 13 2KiaRHwp3Bpg
70Jj6q69qLYqK7sVH5q6TqJ206|58 13 20 2KmeFVnX
70JjW6666kK97qK7qVqhI4q6Jq6W206|41 12 16 6Cia46phCMgW
70JjWJ66kG97qK7qir54qJ6qj206|21 12 19 9IZQJQoY6Cxo
70Jjj666qKqm77tIq6TqJ206|31 12 21 6CoY46vg2Knf
70Jjq666qL97q377qir54qJ6qj206|16 14 23 6LoY46nfRYZQ
70Jjq669qLqk77sVH5q6TqJ206|53 15 24 6Lqa46tlRaha
70Jjq66Zlkk7sUU5qgWW206|50 12 21 6LpZQZjZ46wb|46 12 17 FNph6LmWRZgP|39 12 23 CKph6CqaRZgq
70Jjq66Zlkk7siH5q6TqJ206|38 14 19 6Lvg46qaRaha
70Jjq6mqkT7r85qHUqWq6W206|34 12 16 8GPhZjxj9Phq|24 12 21 CKjZQZgq6Cph|19 12 25 ZPgP8GPg9Pzy
70Jq6W666q78K8q77qiqIV4jJ3qj206|7 13 19 QZjZIZxZ5Jwe
70Jq6j666q8Yq7777q5r5H5j6TqJ206|25 15 18 RZqi5CiZQZzy
70Jq6j666q8Yq7K7q57qi545j66GqJ206|25 14 25 5CiZQZzySaha
70Jq6j666q8YqX7q57qiH5j66GqJ206|24 13 20 5CnXSahaTajU
70Jq6j66WYYKq7qI7qiH5j66GqJ206|71 10 20 5JnXJXjSISxW|62 10 22 3Anf5Cwe2Tzy|56 10 24 LBnf5Qvp46
70Jq6j66qLK8g77qir54qJ6qj206|16 15 21 5JoY46ZQJQnf
70Jq6j66qLK8q77qir54qJ3qj206|8 15 17 5Cnf46wn9HZQ
70Jq6j66qLK8q77qirH5q6TqJ206|7 14 19 QZjZ5CoY3HZI
70Jq6j66qLK8q77siH5q6TqJ206|22 14 19 KSqaRZve8Gog
70Jq6j66qLK8qKqhrVq6TqJ206|9 12 19 5QZfQHoY46wU|8 12 17 3HZI9IoY5Cxo|2 12 24 2BoY3HZIBIvp
70Jq6j68qLqT77t54q6Jqj206|29 12 17 8GPICIzy5CpZ
70Jq6j6WlY7k7siH5q6TqJ206|39 13 20 5EoYRZqi46iZ
70Jq6j6qYYq77tH5qgqJ206|47 14 18 CSph5Cqa46aR
70Jq6q666q8YqK4qV7sW3qj206|16 13 21 5Jwb3CSI9IbJ
70Jq6q666q8YqK77sIH5q6TqJ206|60 12 20 5JvgSajdJCha
70JqW666JXKXq77qir54qJ6qj206|28 12 21 QZiZCKnf5Jwe
70JqW666JXKXqKqirHqJ6qj206|6 12 17 CKzy5Jnf6Cwe|6 12 17 08zyCKnfEUoY|-9 12 25 01oYCKYQ6Cvg
70JqW666q7Kqk7t54qWqj206|5 12 21 CKnf5JpZ6Lwe|2 12 20 6Lph2cxqCKia|2 12 20 2coYCKYRcjxj
70Jr6666q8Xq777sVH5q6TqJ206|27 15 34 2KoYRYhY3xzx
70Jr6666q8qk777sIH5q6TqJ206|24 14 30 6LoYRZqiZiri
70WW6j9ZqY7k7qir54qJ3qj206|22 15 19 3Aog46nfLawn
70WW6q66qZLqKqiZq3HqJ6qj206|16 14 19 46wU1BzyAQtl
70WW6q69Wq78KkMq5r5H5j6TqJ206|11 12 15 46vgRZjZ3Zwi
70WW6q69qk8qKMsIH5q6TqJ206|22 12 17 1Inf46
70WW6q99s3Rq8r4rJq6D66|28 11 27 AIPq46meCLSJ|26 11 15 46PB1BSbBH-j|-52 11 18 1ISECLEkIZkb
70WjWWqk8grI9r4qJ6qj206|-27 11 19 AQwbQZjZ5CoY|-32 11 21 8GPqAQwbQZjZ|-49 11 24 AIPW3OWfajxj
70WjWrlgrZr4qWqj206|-23 12 15 CKpZAQwUa9
70WjZ6Jq7X8q7r5r54qJ3qj206|8 14 20 5CoY46ZQHQnf
70WjZ6rYk7tU5qgqJ206|8 12 20 CKvePXeY8Ome|-9 12 14 8GmWCKWPGPu0|-10 12 19 1IzyBRvg8Gqa
70Wjq66Wq78KkMq5rU5jgqJ206|0 12 21 RYjSTaxW1Bsa|-2 12 15 AIYRKRvg5Cxf|-2 12 17 1BYRKRvgAIph
70Wjq66Wq78KkMsIH5q6TqJ206|17 13 19 AIvp5CnX8OXP
70Wjq66qk8qKMsh5qgqJ206|11 14 19 1IpZ5CoYRYvp
70jJ6q68qXOq9KqiqHU5qJGWW206|-20 13 21 1IgW8OphFNWQ
70jJ6qJrBq9r45qHDqW66jWJ|158 13 31 1IgRQZipLUph
70jJ6qJsMKqVBsW60qW|290 15 23 QZrkaMxcMovp
70jJ6qJskqZBrDq666qW|410 12 14 FVtlZnzhaW-q|391 12 25 aMxcMovpFVca|230 12 27 aTtdTrktSaxV
70jJ6qOr8q9KqGIr4qWqj206|-21 11 18 1IogQHpZBJZR|-25 11 19 BJog8Gtl9PpZ|-30 11 16 QHmW8OpZBJZS
70jJqWshrbsJqWD|-100 14 17 dZqiZSpZSKia|-742 14 20 dCpZ1ISj6Lvg|-750 14 15 1ISjdCoY6Lvg
70jWqJskqibs06qW|474 14 38 daqr5QpZQZrk
70jWqJskqosj0qW|459 14 33 5QpZQZrkaMxc
70qJ6j66qK7Lq9KqGIqHUqWq6W206|8 12 18 2cYq1BtlcVph
70qJ6j66qK7LqXq93IqHUqWq6W206|19 13 23 46pZ1BYhSZjZ
70qJ6j6ZqY7k7qir54qJ3qj206|40 14 20 46ZQ3Ame8Owp
70qJ6j6ZqY7k7qirH5q6TqJ206|40 15 24 QZjZ46Zf1Ivg
70qJ6j6ZqY7k7rIqV4qT6qW206|46 14 19 46pZ9HjS29vp
70qJ6j6ZqY7k7rIqh5qW3qJ206|50 15 15 1Iph46og01mW
70qJ6j6ZqY7k7sVU5jgqJ206|18 14 21 9HpZ29gYRYZQ
70qJ6j6ZqY7k7siH5q6TqJ206|54 15 16 1IhZQZjZ46ZI
70qJ6j6ZqY7q7qhrVq6TqJ206|38 13 21 46Zf1IvgCKmW
70qJ6q6ZqY7q7tH5qgqJ206|18 15 24 AQog1IpZQZgZ
70qJ6qJr8q9KqiqHrDq6W|220 14 15 BRph46aRLRqy
70qJ6qJr8qXq9VqHrDq6W|181 15 18 BRaRLRqy1I-q
70qJ6qJsMr45qHr660jWJ|158 13 25 3Lri1IgP46og
70qJq66Zqkk7tH5qgqJ206|38 15 20 1Ivg9HmW6Lph
70qJqWshv0qWJ|-101 15 31 3dr-dZqiZSpZ|-613 15 21 6Lr-AQSjBRph|-615 15 20 AQqi6Lr-46Sj
70qWW666q7X8q77qir54qJ3qj206|-2 12 16 1BoYRYvpQZjZ
70qWj66qk8q77tH5qgqJ206|6 12 20 1IpZQZjZ5CoY|3 12 17 5CoYRZqi1IiZ|-7 12 23 5JpZ46oY1IYR
70qWj6WqY7k7tH5qgqJ206|15 16 29 5Eog1IpZQZgZ
70qWq666Jrk7557irij6066q6|-156 11 20 2T-j1Irs5JZS|-181 11 23 1I-j2Trs3BZS|-231 11 23 SaTLELzq2KqV
70qWqJ6Js7557siq6066q6|-113 13 21 BRpZ2T-j1IZS
70qWqJr8qXqisdqj|380 16 25 LaphaL-j1Iqy
70qWqJsksVHqJ60qWJ|-78 15 17 1IoY5QwiQiri
70rW6sX7qisdr6|415 16 30 QZpy1I-jCSog
70rj6sX7t5qdqW|228 12 23 1IqiRZiaDTph
E0JjWW6Ml7XKkqIqhijgJ2j|-2 12 17 ph6CmeIZqiZK|-6 12 17 me6Lph46-jIZ|-7 12 19 qi6Lph2KiaIZ
F0qJ6qJr8q9KqiqHrJj2|101 15 23 BRaR46-jLcga
F0qJ6qJr8qXq9VqHrJj2|88 12 22 46-q1IphBRme
G0JWC6j66qLYg57sUr61KWJJ26|43 11 12 PI9I-sRZgaLa|0 11 15 wi3APIAtrj9I|-68 11 18 rj2lwi3AywRZ
H0qA6C6j6r8q55qTqhGqW6KW6W26|1 12 18 2cYqcqyq1BxZ|-36 12 31 LcxZ1IZbISyw|-118 12 20 2T-s1BYq3CsU
M0JJWJ6J8kKr5qi7qiqE64JBjJ26|-61 12 23 RIDTvgtJwpJI|-72 12 27 vgDTwptJRIJI|-184 12 24 oaIRao2TiaTa
M0JJq66J6kKr7qV57qiqE64JBjJ26|-70 14 17 YR6CRIDTvgtJ
M0Jj6j66qLYg57sUr66KWj26|34 13 14 xq45wi3AywAt
M0WW6j66qm8q54qTt66KWj26|90 12 22 RL3LYKLKxqKq|87 12 29 wUKRUL3LxR46|38 12 20 Ri1Ix303-s46
M0qJ6j66r8q57qTqhr66KWj26|86 15 26 gR2KwUKRUL3L
N0JJWJ6J8kIt57qiqE64JBjJ26|70 11 22 DTvgtJwpJIyw|50 11 22 FVvgDTwptJyw|50 11 13 01oaFVvp2Taj
N0JJq66J6kKr5qi7qiqE64JBjJ26|55 12 23 6CRIDTwptNpX
N0JJq66J6kKr7qV57qiqE64Oq6J26|49 12 21 stYR6CRIFVvg
N0JJr6qLqTXqir4qWOqW26|21 13 22 sl-klKph6LPY|-594 13 20 sjxjIZjk6CPY|-622 13 21 sM-MFMpZIZjZ
N0Jj6j66qLYg57sUr61KWJJ26|-1 10 11 45wi3AywAt|-75 10 29 2Kwi46-s8GPI|-95 10 18 3CqC4CwU2K-s
N0qJ6j66qKYq55qTqhr66KWj26|-102 15 19 IRgR2KwUKRUL
N0qJ6j66r8g57sUr66KWj26|-34 13 18 1Ixq45wi3Ayw
N0qJ6j66r8q54qTt66KWj26|-77 11 12 2KwUKRUL3LxR|-107 11 24 46-s2KwNKRYR|-132 11 27 1IwU2KULELxp
N0rW6sX7tHt26|148 15 24 1Iph6LqaCSaR
O066CA666q666q89OqL77r9IV54WE43q6JJ6|-22 13 22 nX74wn8GuwLN
O066CA6Jq6666lbqL777qmIV54WE43q6JJ6|-30 11 12 nXcjpj8GjpUc|-51 11 20 tlcjqjFVpfUc|-95 11 21 pY5Ey-SahaTa
O066CA6Jq666q8bqL77r9IV54WE63qWJ6|-53 13 24 vpEUnXcjpjUc
O066CA6Jq66qLrB7rMq554q663q6j6|-51 12 22 y-SahaRawpaM|-69 12 21 meDTtlcVy-5J|-103 12 24 tl5XyzcVmeSa
O066CA6JqB66l8M7qXq5ViV34W6646q66j|-25 12 19 zqEUXPIZiZSZ
O066CA6JqB66l8M7qXqiiV34WJ43q66W6|-18 13 14 td21uwIZiZSZ
O066CA6JqB66q8r877r9IH554WJ36q66j|-30 11 12 tlcjxjRLjx5Q|-44 11 16 nXB4gR3RxfRJ|-47 11 21 zq5CtlcVnXVj
O066CA6JqB6qLMqY7riHI4WEJq6JW|-33 13 15 zqDTnXRg
O066CA6JqB6qLr87rMIH554WJ66q6q6|-30 13 17 wpDTnXcjsjRg
O066CA6JqB6qLr87rMh554q663q6j6|-51 12 14 gRBRwpDTpg5X
O0J6JAC6j9qLMqY7riHI4WEJq6JW|-38 11 20 zqDTph8Oy-67|-40 11 21 ph67zqDTy-8O|-44 11 17 zPIOnXRgpgOY
O0J6JAC6j9qLMqY7sH5H5j6TWj6|-25 12 17 y-8Owp3Buw53|-30 12 20 wp8Oy-RHuwDT|-31 12 17 me8Oy-FNwp3B
O0JJ6AC6J666qLYbM77GrT45qj6q66W|0 13 19 UpO3gWQJ-qFN
O0JJ6AC6W6BqLYq9KsH554q666q6q6|12 12 16 zq53iaFNy-2K|0 12 16 wp53xv2TjdTK|-10 12 22 me53xo2TjdTK
O0JJ6AC6WJqLqmKrbiqj3q6j|-189 13 24 skdC-jBRy-Sa|-307 13 26 -lBRwUdXUpXn|-455 13 16 hZIZxhZohodr
O0JJ6AC6q66q8bq9K5s4rJJW|167 10 16 zY67xVIC-jBR|157 10 15 xVBRgRLJzYQr|124 10 22 gaLTxjTj-jQC
O0JJ6AC6q66q8bq9K5seqWJq6|147 12 20 -q67vgIXgaLI
O0JWAC66J66qLK8X397rGq5I4q666qJW6|-39 14 19 tlLay-DLjpaJ
O0JWAC66JmKLY7sIq44r63q6j6|-13 11 12 wiBJy-2Krb02|-19 11 19 mWBJwi2Ky-Kf|-22 11 19 y-9Pwi01rj3A
O0JWAC6J666qLYq977s345qj6q6j|-25 13 26 wUIZUL3LfR01
O0JWAC6W66q98K8qKqIqVi4W3J6qJj|-11 14 18 oY3Cvp53xf8O|-14 14 19 zq3CvpKSXPSa|-15 14 22 zP8GPI9IoYLa
O0JWAC6W66qGYq9HqXqUrJq6j6|23 14 25 gaQHy-9ISI3B
O0JWAC6W66qL978q77qV5qU354q666q6j6|-11 14 20 ZQJQYRKRtl3C
O0JWAC6W66qL978q77qVqVV4g6GqJW6|-45 11 22 YRKRpZQZjZLa|-53 11 23 pZQZiZJXngXg|-61 11 19 tlKSYRLRphDT
O0JWAC6W66qL978qKqIr5I4g646q66j|-16 12 21 me8OzqISjSJS|-27 12 20 XPISjSJSzq2B|-43 12 20 zqKSXPIOuw8G
O0JWAC6W66qLYg974sHrJq6j6|30 16 21 PIRZga3Cy-9I
O0JWAC6W66qLYq9KriHIjJJq6|24 11 12 nXQJwn2K-q54|17 11 14 -qFVnXQCwnVd|2 11 17 zYSapZahxh3C
O0JWAC6W66qLYq9KsH55qJ66q6|24 13 24 -j3Czq53ia2c
O0JWAC6W66qLqm77sVHqJ6q6q6|-170 14 30 zqSahaRax353
O0JWAC6W66qLqm7r7qVHqJ3q6j6|-178 12 13 haRax353jpIX|-415 12 27 jUFNUl2lsl3d|-427 12 23 jp3Hy-Qrzrai
O0JWAC6W6Zl7L7kqiIqHijHGWj6|-40 13 19 y-01ph8Gnf9P
O0JWAC6W6ZlY7k7qVqVV4g6GqJW6|-16 12 14 YRLRnE6ExoCS|-37 12 15 jSISnSRZy-L4|-111 12 21 y-RZphCSiZQZ
O0JWAC6W6ZlY7q7qV5qUUq663q6j6|-36 13 20 y-2cYQLatlcj
O0JWAC6W6ZlY7q7qh5qHGqW3q66W6|-48 13 17 aRIXy-LRgRXR
O0JWAC6W6Zlkq8qhqUGqW3q66W6|-24 13 14 ZI9IgRIRog01
O0JWAC6W6ZqY7q5qLHqUGqW3q66W6|-49 12 20 y-XRgRLRiw3H|-64 12 24 RJLRgRXRJC3C|-72 12 23 qjLRgRXRjR3R
O0JWAC6W86q97YqUq5I7iHGj6J3q66W6|-37 12 22 xpHASB2BZRAS|-40 12 20 SYLRgRIRYHBH|-44 12 20 y-HAibLRgRIR
O0JWAC6WJqLqmKsVqj6q6|-214 12 28 zq3dskdXogXH
O0JWAC6WmlY7kqiIqHijJGWj|-36 16 21 -qBJy-L4ph4A
O0JWAC6WmlY7kqiqVV4g6JqJj|-34 15 16 zqBRYR3Ry-2T
O0JWAC6WmlY7kqiqh5Vj6TWj|-15 10 13 wb54uwBJxp01|-20 10 15 wi9Hxp29td01|-28 10 19 -lCKy-9Huv
O0JWAC6WmlY7kqiqhU5jgWj6|-30 13 19 pZBRZQ3OYRLR
O0JWAC6WmlY7kqiqhi4WgWj6|-14 12 17 y-CKlb01uv8G|-14 12 15 phBRYR2lslLR|-16 12 23 lbCKy-8GnfBR
O0JWAC6WmlY7s45qHGqW6q66j|-43 13 20 zqBRaRIXRJ3J
O0JWAC6WmlY7s45qHr63q6j6|-20 12 16 ZjBJy-2cmW02
O0JWAC6WmlY7sIq44r66q6q6|-10 13 19 zq8Gwi54rbBJ
O0JWAC6j66q87Lq9K7q5qh55Ij66GWj|6 11 18 -q34y-QHme4V|-10 11 19 tl8G-qIChZQ8|-31 11 15 meTb-jbiwiQi
O0JWAC6j66q8Yq97tH5q6TqW6|84 13 18 y-FNvg8Owb2K
O0JWAC6j6q8lq95se54q666qWW|-26 12 13 vgHRgRLRwp9H|-33 12 16 meHRvgRghgQJ|-46 12 20 ho3CmeHRzY53
O0JWAC6j6q987LqXq53IiH5HW6J6q6j6|23 14 23 gWICYfCMWH8H
O0JWAC6j6qL7LgXq9VqH5HqJ6q6j6|-19 13 17 PI9Iy-54tlFN
O0JWAC6j6qLYq977qiqVHqH3q6j6|-50 14 23 y-54aR3RogFN
O0JWAC6j6qLYqK7q9VqH5HqG6q66j|-41 16 22 aRLRzqRgpgXg
O0JWAC6j6qLr87q9r45HqG6q66j|-65 12 20 gRXpxp3Rzq53|-69 12 16 zqRgpgXgngDT|-74 12 15 tlRgngXezqeJ
O0JWAC6j9q88rKqiiVHWJ63r66|-14 13 16 wiDTy-Tbip2c
O0JWAC6j9qLr87riHIjEJq6J|-30 14 20 -j2KzPRgpgDT
O0JWAC6j9qLr87riV54WJ66rJ|-22 14 20 wp3JzqJMy-53
O0JWAC6j9qLr87sV54q663r66|-18 12 14 y-3JiaRHve53
O0JWAC6j9qLr87sVH5j6TqW6|-29 13 21 vg2Ky-8OhZRg
O0JWAC6l6Mq7L7qKqI5qUU5j6TWj6|24 11 17 qaSZjZLc|22 11 13 y-SZjZ54qa|6 11 16 ZSJSy-3CqaAI
O0JWAC6l6q9lqUq5I7iHGj6J6q66j|-19 13 21 SYAIZRHiYiLR
O0JWAC6l6r8q95se5qJ66qW|-24 13 20 -jBHvgHRgRLR
O0JWAC6lZq7L7ri5rH5j6TqW6|9 12 16 vgCSy-54ZSJS
O0JWAC6lZq7L7s5Gq5I4q666qJj|-10 13 18 tlAQzq3Hxf8O
O0JWAC6q66q8Yq9K55rhrJJW|146 13 29 UL3LxVBRgRLJ
O0JWAC6q66q8Yq9K7q5qh5Vj6TWj|11 12 17 qiBJ-qQHy-34|-4 12 13 meQHqi8O-qIC|-19 12 21 -jBJme8OwUFN
O0JWAC6q6q98YqXq53IiHUW6Wq6j6|-36 13 24 wnBJy-8OgWH8
O0JWAC6q6qLYgXq9VqHUqWq6j6|-16 15 26 y-54gRLRaRSa
O0JWAC6q6qLYq9KqGIqHUqWq6j6|-6 12 16 phFNy-54gRLR
O0JWCqJ66q8qm775EqVsJGq6J|12 13 25 -q6LVdFVtl56
O0JWCqW66lkmK5EqVsJGq6J|-20 13 29 TM5EsI3LrbBI
O0JWCqW6q8qmK5EqVsJJq6|23 14 25 -q6LVdFVtlQC
O0JWqWC6q8r775ErUrJq6J|49 12 19 Vd6LscC4cULa
O0Ja6C6j6qLYqI4qRqUr66q6JW|4 12 22 ZWISwiSczqci
O0Ja6C6j6qLqi5qT1YhG7qJ6q666J6|12 12 19 ZbISywEUbajs
O0Ja6C6j6sI58qGR8hG7qJ6q666J6|-21 12 23 ywEUbacirijs|-78 12 19 Yfjs_-EUbkci|-109 12 23 YzcryrScr-4i
O0WJAC6MJ6q7M78qKqV5qUI4q663q6j6|-17 13 18 nf1Bwn54y-8G|-18 13 20 y-8Gnf1BwnRY|-37 13 18 tlRYy-8GqYHP
O0WJAC6W9ZqY7k7qiqVI4q663r66|-19 12 18 y-3Avp9Hnf1I|-23 12 15 vp9Hnf1Iwn3A|-30 12 17 mW3Ay-53vpBT
O0WJAC6W9ZqY7k7qir54qH3q6j6|-26 14 21 y-3AogBTnfQZ
O0WJAC6W9ZqY7k7sIV4gTqJW6|-44 14 15 y-1Iog3ApZ03
O0WJAC6j6sM47Zq5r4Iq6WJj6|19 11 27 xqDTqYTaRL67|4 11 23 phDTwUVjU3jx|-15 11 19 RiQipi3Lwp1B
O0WJAC6j6sM47qiMqUqWq6j6|30 13 16 tlcVxqDTqYTa
O0WJAC6j9qm8qKqV573q4IqJ66q66|-10 14 26 YRLRgRKR-qCX
O0WJAC6j9qmqYqi73q4IqJ66q66|-13 12 22 gR3R-qROqg53|-17 12 17 -qAIga1BagEU|-125 12 22 xpRbibDTZRKD
O0j6AC66W6rkY7riIVWT66j66|50 12 19 yw2KeW53nfDL|43 12 15 -qRHqk2KywOW|39 12 21 td2KywDL-lRH
O0j6AC6J666qB7Yq977GGiqH5qj6q66W|24 10 16 ULQryzELaRrd|-8 10 16 xp1B-jRahaQX|-169 10 18 tlQryz1BWfrk
O0j6AC6J666qKYbM77giqH5HqJ6q6j6|18 11 24 jpQZWf2cgqRa|12 11 13 aRSajpQZWfIR|-35 11 15 meQZWfRahaZg
O0j6AC6W6Bq9X8qKqI5qIi4W6666rJ|1 12 17 wn53vpKSnSRZ
O0j6AC6W6BqZ78qKqI5qIi4W6666rJ|-15 12 18 vpKSYR8OXOSa|-25 12 20 YR53wn8O|-30 12 20 vg8OYQJAwnOX
O0j6AC6W6Bqk8q97qVqIi4WJ66rJ|-13 15 17 nXQHwn1Ivp53
O0j6AC6j66qKOq9K5seqWJq6|107 10 13 vg2Tph1IjsIZ|60 10 21 ph1I-q2TvgIX|60 10 8 zY67
O0j6AC6j6r8qO7riIVWW66j|73 15 23 xRLRwp2KywDL
O0j6AC6j6r8sX4q5r66q6OW|-9 13 18 yx1IxyFNbq53
O0j6AC6j6sY7riIVWW66jJ|36 16 17 wp8Oyw2K-lDL
O0j6AC6jBq9lqUq5I7iHGj6J6q66j|-32 13 25 zq53y-AQXQHQ
O0j6AC6jBr8qK4q9VqHrGq6j6|-54 15 15 ShXgngRahn2K
O0j6AC6jBr8qKr5qM4r3q6j6|-45 13 18 ngRahn2Ky-54
O0j6AC6jBr8sXqI4qJTq6j6|-51 13 23 hn54y-1InY2K
O0j6AC6q66qoq9K5uWJ|114 13 26 xjBJvg2Tph1I
O0j6AC6q66qoq9VqXr1qWJq6|182 13 24 jaBJzl2B-q1I
O0j6AC6q6r8q9KqGIbUrEq6JJ|15 13 16 tlBJskdVqVLV
O0j6AC6qBq9lqXq5ViHUW6Tq6j6|-11 13 20 y-AIpZBRaRSa
O0j6AC6qBr8ZkqiiHUWgq6j6|-4 13 14 nXOHy-54zyBJ
O0jA6C6W66qB79LqK4Gq5Iq4r636j6W6|0 10 11 y-1BgWHOWg|-14 10 18 xh1BywJXqjHO|-35 10 19 meLBUdDLSB1B
O0n66C6W6Bq9X8qKqI5qIi4W3666qJj|-2 10 13 vpKSnSLcSbRZ|-7 10 19 zq1IxoKSYRLR|-22 10 17 xfKSYRSajpLR
O0q666qPr8q9KqiqHUqWq6q6|229 14 24 jSBJSj74pZQX
O0q6AC66J66kK9LqIqi7q14IqJ36q666|-8 11 19 RI1IgR9PRL3L|-11 11 17 -q54qkFVRI1I|-21 11 20 uw54-lFNzqJA
O0q6AC66J66qK7LXMKqGIiH5HWW6q6j6|-20 16 21 Ym54y-FNwi1B
O0q6AC66W6q9KLXkq53IiHUW3Wq66W6|-46 13 17 y-2ctlcVscOX
O0q6AC6J666qKYq957grHrJq6j|20 13 26 -j2GphSaRIaj
O0q6AC6J666qKYq957qGqhrJq6j|-23 14 21 YfIRph1IgW3O
O0q6AC6J666qKYq977giqH5qj6q6j|46 12 23 wU3HULQryzEL
O0q6AC6J666qKYq977giqHUqWq6j6|32 13 16 ph3OjpQZWf2c
O0q6AC6J666r8q977qGqh5qj6q6j|-19 13 17 YfRZgWQXog
O0q6AC6J666r8q9KqXqG45qj6q6j|-29 12 17 gWQJ-q1Iy-IO|-41 12 22 gqSahaLa-j2G|-90 12 19 gaLaha1Bwp8O
O0q6AC6J6JqKYq9KgiqHrJq6j|25 14 19 phBRwU3HULQr
O0q6AC6JJ6q7M78qKqV5qUI4q666q6q6|-11 14 18 zq29y-54nfRY
O0q6AC6W66q977LqXq53IiH5HW6J6q6j6|-16 15 22 y-54Yf1BtlFN
O0q6AC6W66q97YqUq5I7iHGj6J6q66j|-17 12 20 zY3Cy-2KiU1B
O0q6AC6W66qIYg9KsHrJq6j|-29 13 24 -jSapZajZQjs|-43 13 22 I929-jLcy-Sa|-47 13 17 -q9IPYLcpZQZ
O0q6AC6W66qK7LqXq93IqH5HqJ6q6j6|-13 12 15 y-54YfFNgqJR
O0q6AC6W66qK9LqIqi7q14IqJ66q6J|-21 13 17 wp8GRI1IgR54
O0q6AC6W66qKYqK7qIqh5Hq61qJ66W|-39 12 22 jSRZgaLaha54|-58 12 25 YRIRhZSaj-1I|-75 12 17 hZSZpZRYZY3H
O0q6AC6W66qZ78q77qVqVV4g6JqJj|-27 14 17 zq1IYRKRpZQZ
O0q6AC6W66qZLq774qVqUr63q6j6|-41 13 21 gPJCZQCQy-1I
O0q6AC6W66qk8q97qVrI4q666rJ|-22 16 20 meQHzq3Cy-RY
O0q6AC6W66qk8q97s5i4WW6rJ|-24 12 14 oYRYzY3xyxQC
O0q6AC6W66qk8q97t54qJ3r66|-41 13 21 me3CnXQJvp8O
O0q6AC6W66qk8q9qkqIi4WJ66rJ|-16 13 16 zY3xyx9HnXQJ|-32 13 18 x353zYQCvpLR|-65 13 16 vg3AzYQey-AY
O0q6AC6W66r8q957sHr66q6|-10 12 18 wiQXzYXgng
O0q6AC6W69qKYqKqV573q4IqJ66q66|-25 12 17 bU1BYRIRUdFN|-25 12 17 bk8G-l9PYQ2l|-27 12 18 me2KxfLVbkVk
O0q6AC6W69r8h774qVsj3q6j6|-35 11 13 y-8GPgQZxZ1I|-48 11 19 wi3OxpOpyp1I|-54 11 23 wb8GPgQZxZ1I
O0q6AC6W6Zq7L7k5r5qHUqJ6q6q6|12 11 19 wUFNUbCKRK2K|8 11 22 zhCKy-KRgRLR|7 11 19 mWCKzYKRgRLa
O0q6AC6W6Zq7L7kr5Gq5UIW6jWj|-43 13 19 ZQCSbUSajpJQ
O0q6AC6W6ZqY7i7t54qJ3r66|-42 12 22 vg3Oy-OQxZQO|-43 12 17 y-3AvgAQxZQO|-52 12 21 wpLapgagvgCK
O0q6AC6W6ZqY7k7Tq5qVUq64qJ6j|-8 13 20 qiFNUb1Itl54
O0q6AC6W6ZqY7k7qiqVU5j6TqW6|-17 12 18 y-QZgZ1IjS2T|-20 12 24 ZQ8OjS1GSh54|-28 12 17 wbLaZQ1Gy-GQ
O0q6AC6W6ZqY7k7rIqIH5q6J3qW6|-47 13 16 y-1IogRZqaZi
O0q6AC6W6ZqY7k7sIV4gTqJW6|-47 13 28 y-RZiZLVogQZ
O0q6AC6WJqKYZkqGIiHUWjq6j6|-35 13 21 nXOApZBRZSRa
O0q6AC6WJqKYqXq93IqHUqWq6j6|-48 13 16 y-BRYf54ph8O
O0q6AC6WJqKYqXq95qhijgWj|-22 13 26 qaBRaRIRYR2T
O0q6AC6WJqKYqXqIqh5qW1qJ66|-6 12 19 -jBRYRIRhZSa
O0q6AC6WJqKqm57sVqj6q6|-136 14 19 -jIRzq1IjS3H
O0q6AC6WJsM77sVHqJ6q6q6|-144 13 25 ogBJhZQHzq1I|-144 13 19 zqBJog1IhZQH|-179 13 26 hZSZzq1Ime8O
O0q6AC6WmqY7kqiqhijgWj|-15 13 21 -l1IlbBJuv2B
O0q6AC6WmqY7kr5r54qJ3r66|-27 15 21 y-BRZQLavgEg
O0q6AC6WmqY7s45qHr66q6q6|-17 13 19 Zf1IzqCKy-BR|-20 13 20 zqBRaSLarbag|-26 13 15 ZjBJzhJRy-
O0q6AC6Z66qKYqKqI315iHUW6J6q6JJ6|-18 11 16 aR8OXP54wiAH|-143 11 21 Yf54y-Laga4a|-151 11 26 Ym54y-Laga4a
O0q6AC6ZJqKYqXq53IiHUW6Wq6j6|-34 13 22 pZSZxZBRaRAH
O0q6AC6ZJqKYri375iHUW6J6q6j6|-28 14 23 xZBRaRAHZh54
O0q6AC6j66qiq9775uWJ|164 10 12 ph3Lxj67vg2T|149 10 18 pZSZxj5LzlLD|76 10 23 vg3LxVAIzlEM
O0q6AC6j6q9KLqXq53IiHUW6Wq6j6|-14 15 26 phAIy-FNtl8O
O0q6AC6j6q9KLqXq5ViHUW3Wq66j|-38 15 22 zq54ph8GgWH8
O0q6AC6j6q9lqK4q5ViHqJ6Wq6q6|-36 16 29 pZRawiAIzq1B
O0q6AC6j6q9lqUq5I7iHqJ6J6q6q6|-35 16 30 wiAIzq1BSYHA
O0q6AC6j6qXLq9KqGIqH5qj6q6j|-19 15 18 -jAImWFNtlJR
O0q6AC6j6qXLqXq93IqHUqWq6j6|-6 12 17 gRLRYRAIRf1B
O0q6AC6j6qZ78qKqiqg54qJ6r66|-17 13 17 vp1BoY9HiaRa
O0q6AC6j6qZ78qKsIV4gWqJj|-6 16 20 pZ3CoYAQZQJQ
O0q6AC6j6qZLqK4qVqUr66q6q6|-39 15 23 zq1Iwb34ShIZ
O0q6AC6j6qZLqK4qVqgqj6r66|-48 15 20 y-AQog54wb3H
O0q6AC6j6qZLqK4qVsj3r66|-40 14 18 vg54y-AQSj1I
O0q6AC6j6qZLqKqiqgHqJ6r66|-10 13 19 y-2cwU1BvpAQ
O0q6AC6j6qZqk4qV8sU6q6q6|-21 13 20 paRaSY1IzqDT
O0q6AC6j6qZr4qV7sW6q6q6|-20 13 19 SYJCog2KzqDT
O0q6AC6j6r8ZVr7iHUWgq6j6|8 14 15 jSLRy-RbpZOg
O0q6AC6j6r8ZX4qiiHqJjq6q6|-47 16 17 nXOHpZRawiAI
O0q6AC6j6r8ZX7qiiHUWgq6j6|0 12 22 aRSajSLRy-Rb
O0q6AC6j6r8q957qGqhrJq6j|15 13 16 ph9PYPAIRI3H
O0q6AC6j6r8q957sHUqWq6q6|14 13 27 jS54pZQZxZ1I
O0q6AC6j6r8q95qT5qUXqJ6q6j6|-16 17 26 ZQ54wijs_-2c
O0q6AC6j6r8q95qTKqHUqWq6j6|-15 13 28 pZajZQjs_-54
O0q6AC6j6r8q977qGIqHUqWq6j6|36 12 15 YRLRgR2ctlcV
O0q6AC6j6r8q977qiqI5qW46q6|-50 13 17 zq8O-j1Iy-OW
O0q6AC6j6r8qK4q9VqHrJq6q6|-14 17 27 ShXgpgRahb3x
O0q6AC6j6r8qK7q9VqH5HqJ6q6q6|-58 14 15 wpRZgqXpxp54
O0q6AC6j6r8qK7q9VqH5qg6q66|-55 13 14 gRLRaRXpxp3R
O0q6AC6j6r8qK7qiiI5HW6J6q6q6|-37 14 29 jpAQeW3AgYRa
O0q6AC6j6r8qK7qiiIVWW66j|-12 14 19 aRLRgYRHx353
O0q6AC6j6r8qKr5qM4r6q6q6|-15 14 22 pgRahb3xyxFN
O0q6AC6j6r8qXq9K5qH5HqG6q66j|-62 15 19 gvXJmWAQve1I|-63 15 18 gqXpxp3Jsk8O|-69 15 19 gPXpxpAQmW1I
O0q6AC6j6r8sXqI4qj6q6q6|-13 15 26 hb3xyx53xy1I
O0q6AC6j6rmY4qkiHqJgq6j6|8 11 18 y-Rbga54pZbq|-7 11 20 gR3RSY1Iy-IZ|-9 11 14 SYRbqz54skOg
O0q6AC6j6sM87qiqHUqWq6j6|8 12 18 gR2ctlcVxqDT
O0q6AC6j6sY7riIVWW66j|-34 11 14 gYRCzh1I-q2T|-34 11 18 zh2K-q3dqkRb|-37 11 18 -q2Kqk3dzhRb
O0q6AC6j9r8qKTq47qV5qW6qJj|-79 13 22 zqAQZfFNUd1I
O0q6AC6j9r8qKqV573qVqJ66qJ|-19 14 14 vgAIbU1BYRLR
O0q6AC6j9r8qKqhrVq6TqW6|-73 13 24 y-AQZf1IwUQY
O0q6AC6jZq7L7s55qHGqW6q66|23 10 14 rjAImW1B|19 10 15 -j1BmWAQzqQZ|6 10 18 xp1BrjAI-q9P
O0q6AC6jZq7L7s55qHUqJ6q6q6|24 13 20 wiLciUAQZQEg
O0q6AC6jZq7L7s5Gq5Uq66qWj|-31 14 28 vpLVbUFNUd1B
O0q6AC6jZq7L7s5rH5q6TqW6|20 13 17 oYLay-8OwiCS
O0q6AC6jZq7Xr8iGq5I4q666qJj|-32 11 15 bU34zqFNUdDT|-52 11 19 zqVbib1By-AQ|-55 11 17 zYVbibJRYfAQ
O0q6AC6jZq7Xr8iGq5Uq64qJ6j|-47 12 25 bUFNUd34qaCS|-50 12 17 bkVktkCSZSJS|-54 12 17 biDTsk8OzsOW
O0q6AC6jZqY7q7Tq5qVUq66qWj|-18 14 16 vpAQqiQZiZ1I
O0q6AC6jZqY7q7qV5qUUq66qJq6|-21 11 17 qiAQZQRYx353|-35 11 18 wbAQZQRYqa2K|-43 11 23 YRLRqaRgngAQ
O0q6AC6jZqY7q7qV5r54q666rJ|-1 12 17 YRLRiaRHtlAQ|-30 12 17 vgAQZQRYx353|-44 12 21 zqRYqYAQy-3A
O0q6AC6jZqY7q7qir54qJ3r66|-18 13 24 y-AQZQLavgEg
O0q6AC6jZqY7q7qirH5q6TqW6|-18 11 14 ogAQy-9HmW29|-21 11 14 y-AQog9HmW29|-29 11 16 mWAQZQ1Gy-GQ
O0q6AC6jZqY7q7rIqh5qW3qW6|-53 12 23 y-AQph1ImW54
O0q6AC6q66qlq9K55uJJ|102 13 34 UL3LxjBJvg2T
O0q6AC6q6q9lqXq5ViHUW6Wq6q6|-41 15 33 jSBRpZRawiAI
O0q6AC6q6q9lqXq5ViHqJ3Wq66|-41 11 17 -j54zYAIYfBR|-43 11 15 zq54-jBRphAI|-72 11 18 ph8O-jOXeX0u
O0q6AC6q6r8ZkqiiH5q6W6q6|-41 12 17 wpBR-j54gROp
O0q6AC6q6r8q9KqiqHUqWq6q6|32 12 21 jSQXShXgpgLa
O0q6AC6q6r8qUq9VqHrJq6q6|54 13 16 zq54ShXgpgLa|40 13 23 ShXgpgLazq54|11 13 20 SY54YiAImeXg
O0q6AC6q6r8qXq95qh5qW6qJ|-48 15 20 wp54-jAImeX5
O0q6AC6q6r8qXq95qhijjW|-36 15 19 zsAI-j54y-BR
O0q6AC6q6r8qXqIr5qW1qW6|-13 15 25 -j54qiAIvgBR
O0q6AC6q6r8qXqiiIqJW6q6|3 13 19 rjBRaRLRgYRC
O0q6AC6q6r8qXqiiM5HWW6q6q6|-18 15 26 ngBRaR3Rzq
O0q6AC6q6sM57ujq6|-111 12 21 og54-lBJxV3L
O0q6AC6qJ6qk9qIqIsj6qJ|116 14 24 TMFMzqBR-j1I
O0q6AC6qZqY7qgq5qVqj6qW|-14 12 20 qiFNUdBR-jAQ
O0q6AC6qZqY7ri5rHq66rW|-20 11 19 skAQzsBRYRLR|-21 11 19 vgBRqiAQZQLa|-23 11 16 qiAQZRCKvgKR
O0q6AC6qZqY7s5GqhqJqWj|-23 15 20 qiBJvpAQogQZ
O0q6AC6qZqY7s5qVUq66rW|-11 16 23 wUAQqi3HxfBJ
O0q6AC6qZqY7s5r54qJ6rJ|-25 14 21 oYBRYRLRiaRH
O0q6AC6qZqY7s5rH5q6Wqj|-14 14 24 zsBRy-AQog9H
O0q6C6q666s977551q8rUq6Jq6W|44 13 21 TL1ILE5EphaJ
O0q6C6qJ3s9KqiqHUqW8jj6|-126 11 22 xqr_pZSZgRZh|-480 11 26 pZrxZQxgDVEM|-504 11 25 gRrxpZSZDV
O0q6C6qJ6s9K551q8sjJq6|209 14 28 vgQryqagpgrQ
O0q6C6qJ6sX551q8qHrJ96WJ|218 12 24 yxBR-lrZgaRa|169 12 19 yqr-_-BRphaJ
O0q6C6qJr8q9KqiqHUqWq6q6|221 14 18 jSQZSjZgpgLa
O0q6CqW6s9K5Eu6qW|77 14 18 pZQZ-qBRsc1I
O0q6CqW6sX5Emsj6qW|41 13 27 scBRzs6LVdFV
O0q6qJCsX7tH5qjqj|132 14 21 oYCKYRKRzsB4
O0q6qjCsX5uW|262 13 23 -jD4pZSZjZ5Q
O0q6qpskqVsj|229 16 21 ZSC4-j1IwbBR
O0q6rCqksVsj|184 15 21 pZCKZRD4wiKS
O0qA6C66J66qK7LXMKqiiH5HTW6q6j6|-17 12 19 jU4Cy-FNUj2K|-25 12 20 tl9Py-1BwiFN|-26 12 17 y-FNwiQiri9P
O0qA6C66jr8XkqIIqIij66GWj|-25 11 12 wiBJrj2KnfOW|-28 11 20 -lOWrjBJwi2K|-28 11 15 rjAI-lBRYRIR
O0qA6C6W66q97YqUq5I7iHGj6J3q66W6|-30 12 17 y-1BSYLRgRIR
O0qA6C6W66qK7Lq9KiGIqH5HWW6q6j6|-25 14 17 y-FNwiQXgqJR
O0qA6C6W66qK7Lq9KqGIiH5HWW6q6j6|-23 15 15 Ym1Bwi8Oxp9P
O0qA6C6W66qK9LqK4Gq5qUr63q66W6|-29 13 20 rb3Hxh1BywJX
O0qA6C6W66qZLq774Gq5qUr63q66W6|-41 13 20 Sj1Iy-QZgRJt|-50 13 25 UL3LSj1IgRLM|-98 13 16 gPQZPJ3JShFN
O0qA6C6WJq97YqXq5ViH5HW6J3q6j6|-47 15 18 y-FNwiBRiH8H
O0qA6C6WJqKYZkqiiH5HWW3q6j6|-42 13 20 y-BRnXOAaRIR|-44 13 21 nXOAy-BRaRLR|-45 13 18 wUBJnXOAy-1B
O0qA6C6WJqKYqXq95qhU5jgWj6|-38 12 19 y-FNqaBRYRIR|-46 12 19 phBRYRIRmeXg|-46 12 20 meXgpgFNnXBR
O0qA6C6WJqKYqXqIqh5Hq61qJ66W|-11 13 20 qiBRYRIRhZSa
O0qA6C6Z66qKYqK7h55IiVHW6663q6j6|-49 15 19 YRIRwURZxoAJ
O0qA6C6Z66r8qK7h5ViVHW6663q6j6|-51 11 16 wURaUL3Lha43|-53 11 16 y-1IwURaUL3L|-57 11 14 wiRZipFNxoAJ
O0qA6C6ZJqKYqXh5ViVHW6J3q6j6|-59 16 18 oYBRYRIRWgRZ
O0qA6C6j6qXLq9KqGIqH5HqJ6q6j6|-22 12 14 wiQiriAIme9P
O0qA6C6j6qZLqK4qVqUr63q6j6|-28 13 20 wUAQSjQZUL3L
O0qA6C6j6r8q55qTqhGqW6KW6W6|-22 14 18 _-2cYqcqxqLR|-721 14 23 xjs_~qj_2cQI32|-742 14 22 yps_~rx_1Iu-IS
O0qA6C6j6r8q55qTqhXqJ6q6j6|-1 13 16 wijs_-2cYqcq
O0qA6C6j6r8q954sHrJq6q6|30 13 20 pZQZxZ1IZdIS
O0qA6C6j6r8qI4qZqUr66q6q6|16 14 23 xZ1IZdISwi2c
O0qA6C6j6sI5qTlhG7qJ6q66W6|-30 13 29 xZ1IZbISywEU
O0qA6C6q6q9lqXq5ViHUW6Tq6j6|-40 14 29 y-AIpZSZjZLa
O0qA6C6q6q9lqXqiiH5HWW3q6j6|11 12 15 gWAQoYHOWgOg
O0qA6C6q6r8qUq9VqHrJq6q6|-24 11 13 ShLazqX5ga4a|-57 11 17 SjBRaS1IzqIS|-145 11 24 rbXgpgLaxRBJ
O0qA6C6q6r8qXq95IqHijJJW|-2 12 17 -q9PYP8GzsGP
O0qA6C6q6r8qXq95qh5qW3qJ6|-50 12 21 -jFNqi|-55 12 16 meXgpgBRYRLR|-67 12 19 qiAIgaX5aL3L
O0qA6C6q6r8qXq95qhijgWj|-25 14 22 qaXgpg8OmWFN
O0qA6C6q6r8qXqIIqMijJGWj|-33 13 26 ngAI-qBRYRIR
O0qA6C6q6r8qXqIr5Hq61qW6W|-22 12 21 vgBRgRLRYR2c|-24 12 19 qiBRYRLRmeAQ|-41 12 17 skAIzsBRy-RZ
O0qA6C6q6sM57sIqjJq6|-125 11 16 phAIzqIRhZQH|-138 11 16 xVAIzYEMVj9P|-149 11 20 skBJph3Lwi1B
P066CA6Jq6666lbqL777qmIV54I6E43WJJJ6|55 10 18 cjqjFVpfUcjR|10 10 21 cVnX8GuvV4pY|2 10 21 LNnXcjqjUcjR
P066CA6Jq666q8bqL77r9IV54WE43q6JJ6|25 13 14 EUtlLNnXcjqj
P066CA6JqB66q8r877iq9IH554W6636q66j|66 10 19 BKxfSahaTajZ|41 10 21 cjsjRgpgBKtd|40 10 21 RgpgBKzqcjqj
P066CA6JqB6qLMq3L7riHI4WEJq6JJ6|61 12 16 DLga5CnXEUy-
P066CA6JqB6qLMqY7riHI4WEGq6JJ6|55 11 17 DTjUK6nX5CUj|32 11 19 21nXDLwnEUgR|31 11 19 DLnXEUy-21wn
P066CA6JqB6qLr47rMq554q663q6j6|66 13 19 BRmeDTnX5Cwn|-557 13 18 DTiaIXy-XRaR|-600 13 22 IXRXcjsj5Xwp
P066CA6JqB6qLr87rMIH554WJ36q66j|37 13 21 DTnXcjsj21XP
P0J6JAC6j9qLMq3L7riHI4WEJq6JJ6|49 10 13 IOPhRgngOfuv|29 10 18 RgngIOPhOfuv|8 10 15 KcPqRgng3RpZ
P0JWAC66JmKLY7sIq44GqW3q66W6|25 12 17 01mW9PWPGPrj|24 12 15 9PgR01RLELog|18 12 18 BJy-9PmWPXgR
P0JWAC6J666qLYq977GrT45qj6q66W|48 12 14 QXmeXOfWIZ
P0JWAC6W66q98K8qKqI5qIi4W3666qJj|21 11 13 3CvpKSYRLRxf|8 11 20 KSYRLRvgRgx3|-19 11 20 FNvp3CzhHAYR
P0JWAC6W66qGYq974sHrJq6j6|-22 12 23 RZga3Cy-9IaL
P0JWAC6W66qGYq9HqX4sjq6j6|-6 12 23 9IaQ3Ry-RQSj|-10 12 21 3Cy-9IaQCQSh|-95 12 25 QCy-3Aph9IaL
P0JWAC6W66qHYg97sUrJq6j6|102 13 15 9IpZIPZQ54gq
P0JWAC6W66qL978q75sIV4g6GqJW6|28 13 20 KRpZQZjZLay-|20 13 24 LRvgRgpg9Hxo|-147 13 21 IXRK2Ky-JAph
P0JWAC6W66qL978qKqIqVII4W3646q66j|19 13 23 KSgYRZYQJAxo|2 13 17 8OzqOXeX0uxu|1 13 18 ISgYSjpjRYzY
P0JWAC6W66qLYq9KriH55jJ66q6|-4 14 15 3C-qFVqkVdka
P0JWAC6W66qLqm77sVHqJ3q6j6|167 13 22 SahaRax353jp
P0JWAC6W66qLqm7r5r4qJ3q6j6|186 11 19 Rax353jUIXqx|108 11 21 3HaRQryzICoY|-28 11 24 3OwpOHaRQryz
P0JWAC6W6ZlY7k5sIV4g6GqJW6|33 12 18 3Ry-53ph2ctl|19 12 21 LRnE6Ey-CSxo|-12 12 14 IXmeXRy-9Hph
P0JWAC6W6ZlY7q5qhqUGqW3q66W6|50 12 18 IXxpLRgRXRog
P0JWAC6WJqLqmKsVHqJ6q6q6|345 16 22 3HwiQiriHixq
P0JWAC6WJqLqmKsVqj3q6j|208 12 24 3dskd3ogBRnX|193 12 22 3H-lBRy-2lsl|156 12 35 BR-jSahaRax3
P0JWAC6WmlY7kqiIqHijHGWj6|30 13 22 BJy-L4ph01wi
P0JWAC6WmlY7kqiqVV4g6GqJW6|26 14 15 BRYR3Rph53y-
P0JWAC6WmlY7s45qHGqW3q66W6|50 12 20 BRZI9IaSL4rb
P0JWAC6WmlY7sIq44r63q6j6|19 13 20 8Gwi01rbBJmW
P0JWAC6j6qLYqK7q9VqH5HqG3q66W6|59 13 19 RZgvXCmW8Ove
P0JWAC6j9qLr87riHI4WEJq6JW|41 13 17 2KzPIOPhDTjS
P0JWAC6l6r8q95se54q666qWW|27 12 19 54vgBSjS4Szq
P0JWAC6lZq7L7ri5qUU5j6TWj6|-1 12 13 CSy-54xoAI|-18 12 16 AIy-8OxoCSzx|-23 12 18 54qaCSZRBQxo
P0JWAC6lZq7L7s5Gq5I4q663qJW6|40 14 22 LVbUFNUdMUdk
P0JWAC6q66q8Vq9K5s4rJJW|-155 13 21 3LzY67xVIXga
P0JWAC6q66q8Yq9K7q5qh55Ij66GWj|0 12 15 34-qBJy-QHhZ|-1 12 19 QH-qBJy-34hZ|-1 12 16 BJ-q34y-QHhZ
P0JWAC6q6q98YqXq53IiH5HW6J6q6j6|17 13 15 IZjS3CSjBRgR
P0JWAC6q6qLYgXq9VqH5HqJ6q6j6|140 15 24 IZjZSZmeXOnX
P0JWCqJ66q8qm775EqVsHGq6J6|1 13 26 EMVlFVph5Evg
P0JWCqW66limKRqVsJGq6J|22 10 24 3LME5E-lLMvg|7 10 23 5EphFMVU35Up|-171 10 22 BRMF6LVN5D-l
P0JWCqW6q8qmK5EqVsJGq6J|-20 13 19 EMTM3LMELE-q
P0Ja6C6j6qLqi5qTR8hG7qJ6q666J6|50 10 13 ISywSYbYjs_-|-16 10 20 js_-ISYqSMbk|-35 10 14 EUbkISYfDTRJ
P0WJAC6j6sM47qiMqUIq6WJj6|-18 11 18 cVscDTpZTcjS|-53 11 21 cKRgQJph1Iwi|-78 11 27 DTlcTaRgajsj
P0WJAC6j9qm8qIqi73q4IqJ66q66|5 12 14 LRgRKR-qEUbk
P0WJAC6j9qmqUqi73qVqJ66q66|8 12 20 3R-qCXqgROxw|3 12 20 KR-qAIqg1Buw|-468 12 15 EURC3CbkDT-q
P0j6AC6J666qKYbM77giqH5qh6q6j6|-9 13 19 QXWfXgngOgwe|-22 13 18 Lcy-crzrQr-r|-25 13 24 QZWf2cgqRaha
P0j6AC6W6Bq9X8qKqI5qIi4W3666qJj|14 13 17 53zq1IxoKSYR
P0j6AC6W6BqZ78qKqI5qIi4W6646q6q6|14 11 15 53wnRYzY8OXO|11 11 25 KSYR8OXOSajZ|10 11 21 8OYQJAwnKSzq
P0j6AC6W6Bqk8q97qI5qIi4W6666rJ|18 14 25 QJvp8OYQJAwn
P0j6AC6j66qKOq9K5s4RqWJWJ|-64 11 18 2TgRLdRiQipi|-75 11 12 1IgaLdaQJQjR|-250 11 19 LDnf67wn1IzY
P0j6AC6j6r8qE7riIVWW66jJ|-38 13 19 LRwp8Oyw2K-l
P0j6AC6j6sY7riIVWT66j66|-42 12 16 DLyw2K-q6Dnf|-49 12 18 53ywDLxy8O-q|-52 12 17 2K-qDLyw53nf
P0j6AC6jBr8qKqMVqH4r3q6j6|46 13 23 XgngRahnLRy-
P0j6AC6jBr8qKr5qI4qJTq6j6|53 16 17 Rahn2KnYKYqY
P0j6AC6jBr8sXqIqUTq6j6|49 13 16 1Iy-54nY2KYi
P0j6AC6q66qoq9K5seqWJq6|-110 15 19 BJvg2Tph1Ijs
P0j6AC6q6r8q9KqGIbUUqRq6JJ6|-31 14 18 dVph1ItlBJ_-
P0j6AC6qBr8Zkq5ViHUW6Tq6j6|7 12 21 OHy-BRphRaga
P0q6AC66J66qK7LXMKqiiH5HTW6q6j6|26 13 15 54y-FNzyOWtl|17 13 17 1By-FNwi54tl|17 13 23 FNy-54tl1Bgq
P0q6AC66W6q9KLXkq53IiH5HW3J6q66W6|51 13 20 OXeX0unu1IXP
P0q6AC6J666qIYq9KgrHrJq6j|46 14 21 3HxjSajb1I-q
P0q6AC6J666qKYq957grH5qj6q6j|34 14 18 3HxqIRWf1IgR
P0q6AC6J666qKYq957grHUqWq6j6|12 12 28 SajS|-5 12 22 IRjSRZgq3RSj|-19 12 18 2GjS54pZQXxj
P0q6AC6J666qKYq957qGqh5qj6q6j|26 12 21 IRYfFNgWQJ-q
P0q6AC6J666qKYq977GGiqH5qj6q66W|-7 10 13 3OaRIR|-38 10 19 3HULQryzELWf|-44 10 19 QZUL3LxjZgng
P0q6AC6J666qKYq977giqH5HqJ6q6j6|1 11 15 3OjpLcy-Qrzr|-31 11 19 RagaLaha3Aog|-70 11 22 3Ay-RagaLaha
P0q6AC6J666qKYq977qiq345qj6q6j|-11 13 19 Raha3xgxLa-j
P0q6AC6J666r8q977s345qj6q6j|36 13 17 RZgq8O-jSaha
P0q6AC6J6JqKYq9KgiqH5qj6q6j|-29 13 22 BR-j3OjpQZWf
P0q6AC6J6JqKYq9KgiqHUqWq6j6|-20 13 21 BRph3OjpLcy-
P0q6AC6JJ6q7M78qKqV5qUI4q663q6j6|19 13 16 29y-8Gxo1Bnf|17 13 17 8Gy-29nf54wn|17 13 20 1By-29nf8Gtl
P0q6AC6W66q977LqXq53IiH5HI66J6WJj6|12 14 21 8OwpJRYf2Ky-|9 14 27 FNy-54Yf8Owp|6 14 23 54y-FNYf8Owp
P0q6AC6W66q97YqUq5357iHGj6J6q66W6|39 13 14 1By-HASD5DYD
P0q6AC6W66q97YqUq5I7iHGj6J3q66W6|35 12 15 1BSYHAZRBHRJ
P0q6AC6W66qK7Lq9KiGIqH5HWW6q6j6|22 13 20 54y-FNwiQXYf
P0q6AC6W66qK7Lq9KqGIiH5HWW6q6j6|22 14 20 8OYm54y-FNwi
P0q6AC6W66qK7Lq9KqGIqH5HIj6WJj6|22 12 19 JRYfRagaLaha
P0q6AC6W66qK9LqIqi7q14IqJ36q666|24 11 20 54-lFNlbJbib|11 11 20 8G-q54qkFVzq|11 11 15 JA-qFVRI1Iqk
P0q6AC6W66qZ78q77qVqVV4g6GqJW6|37 13 17 1Ime9HYRKRpZ
P0q6AC6W66qZLh774qVsj3q6j6|49 13 21 JCZQCQy-1ISj
P0q6AC6W66qZLq77qiqUUqJ3q6j6|44 11 12 QZgPJXwpXpxp|39 11 16 1Iy-QZjZ|33 11 17 FNgPJCZQCQy-
P0q6AC6W66qk8q97qVqIi4WJ66rJ|24 13 23 RYzY3xyx53xy
P0q6AC6W66qk8q9qgqIi4WJ66r66|34 12 18 3xyx1BxyQCwp|16 12 16 8Gy-9PYq3CnX|16 12 17 QJy-1Ivg8GYh
P0q6AC6W66r8q957sHGqW6q66|59 11 20 1BiQBQzY3H-q|44 11 20 Qiri3HxpHnuv|15 11 23 QXzY9PYf8Ome
P0q6AC6W69qKYqKTi57qHIqJ66q66|29 11 16 1BYRIRUdFNxf|26 11 19 2K-qRYULCLga|18 11 21 2TULCL-qLUYR
P0q6AC6W69r8h574uW3q6j6|41 11 18 CQSj1IogLay-|22 11 14 1BSB2BPJ|19 11 15 54y-CQShQHwU
P0q6AC6W6Zq7L7irTq5UIW6jWj|53 12 20 LavpaQqa1Bbi|36 12 18 JRvp1GqiGQzq|36 12 22 CSbUSajpJQsk
P0q6AC6W6ZqY7k7Tq5qVI4q646q66j|4 11 15 3Hxf1IzqQYfH|4 11 14 QZiZ1IzhL4y-|-2 11 18 FNUbMUbk3Hxf
P0q6AC6WJqIqmKsVqj6q6|230 14 29 1Izq3dskdXog
P0q6AC6WJqKYZkq53IiHUW6Wq6j6|32 15 20 OAphBRYfFNwn
P0q6AC6WJqKYqXq95qhU5jgWj6|32 12 18 54meX5phFNqa
P0q6AC6WJqKYqXqIqh5Hq61qJ66W|23 12 23 BRjSRZgaLaha
P0q6AC6WJqKqm57sVHqJ6q6q6|148 12 18 IRhZSZzq1Ime|132 12 28 BJhZSZjZ3Hog|127 12 18 54zqIRogRZy-
P0q6AC6WmqY7sIq44r66q6q6|30 11 14 9Hrj29wi3Axp|17 11 18 1Izq9HtdBRaR|9 11 21 BJzq9Hwi29
P0q6AC6Z66qKYqIqI31q5HUW6J6q6JJ6|10 10 19 AHZh54yz1B|-1 10 18 8OXPAHZh54wi|-20 10 18 2cwi1Byw8OXP
P0q6AC6ZJqKYqXq5355iHUW6J6q6j6|53 12 19 SZxZBRaRAHZh
P0q6AC6ZJqKYqXq53IiH5HW6J6q6j6|41 11 19 BRYfFNwn54y-|37 11 18 FNYfBRwn2KaR|35 11 22 54YfFNy-BRzy
P0q6AC6ZJqKYri315iHUW6J6q6JJ6|21 13 21 BRaRAHZh54yz
P0q6AC6j66qiq9775qIsj6J|-162 12 19 SZwU34-q2Tzs|-255 12 25 QZwU5Dvg2T-q|-392 12 24 QXog3LgXLTwi
P0q6AC6j6q9KLqXq53IiH5HW6J6q6j6|15 15 18 AItl54y-FNzy
P0q6AC6j6q9KLqXq53IiHUW3Wq66W6|38 12 20 8Oy-2ctlcVsc
P0q6AC6j6q9lqK4q5I5iHqJ6J6q6q6|38 14 24 RawiAIzY1By-
P0q6AC6j6q9lqUq5I7iHGj6J6q66j|23 12 20 AIzYHAy-8Orj
P0q6AC6j6qZ78qKqVqVV4g6JqJj|24 14 19 AQzq1IYRKRpZ
P0q6AC6j6qZ78qKqiqIV4gJ6qJj|15 11 16 AQZQJQme3CoY|9 11 15 9HoY29zq1By-|6 11 19 3CvpAQzh1Iy-
P0q6AC6j6qZLqK4qVqUr63q6j6|35 12 17 AQSj1IZQJQy-
P0q6AC6j6qZqk4qV4sW6q6q6|19 13 19 RaSYDTsk1Iog
P0q6AC6j6qZqk4qV8qTqh6q6j6|45 12 19 1BpjAQSB2BZQ
P0q6AC6j6qZsU57sW6q6q6|21 12 19 2KogDTsk1BYJ|11 12 21 JCog2KYiCUzq|8 12 26 DTYJ3Jsk2KoY
P0q6AC6j6r8ZV4qkiHqJgq6j6|-6 11 13 LRy-54gR3RSY|-12 11 18 FNy-54SYOgpg|-30 11 21 54SYOgpgLRYi
P0q6AC6j6r8ZV7riHUWgq6j6|3 13 23 SajSLRy-RbpZ
P0q6AC6j6r8ZX4q5ViHqJ6Wq6q6|37 18 20 OHpZRawiAIzq
P0q6AC6j6r8q55qTqhXqJ6q6j6|17 13 23 54wijs_-2cYq
P0q6AC6j6r8q937qiqHUqWq6j6|-14 15 16 LRgR2cphDTwi
P0q6AC6j6r8q954sHrJq6q6|-14 13 26 54pZQZxZ1IZW
P0q6AC6j6r8q957qGqhUqWq6j6|23 14 20 SapZajZQjs_-
P0q6AC6j6r8q95UgKqHrJq6j6|66 13 16 AIpZQHRJ3JUa
P0q6AC6j6r8qI7riI5HW6J6q6q6|34 12 20 LRwp54zq1Iy-|23 12 15 3RzqSahaRxqx|12 12 18 54gYAIRI1Izq
P0q6AC6j6r8qI7riIVWW66j|13 14 21 LRgYRHx353zh
P0q6AC6j6r8qK4q9VqHrGq6j6|52 14 18 3CShXgngRahb
P0q6AC6j6r8qK7q9VqH5HqG6q66j|59 15 18 RZgvXJmWAQve
P0q6AC6j6r8qKqMVqH4r6q6q6|21 15 25 XgpgRahb3xyx
P0q6AC6j6r8qKr5qI4qj6q6q6|14 15 25 Rahb3xyx53xy
P0q6AC6j6r8sX4q5r66q6q6|20 14 16 3xyx1IxyISbq
P0q6AC6j6sM47qir4qWq6j6|-19 13 21 2KRgDTaTKTph
P0q6AC6j6sY7qIqIq5WW66j|21 13 24 RHx353zhHWnX|17 13 17 RCx353wU1Izh|-20 13 26 RLx353zh34
P0q6AC6j9r8qKTq47qV5qW3qJW6|85 14 17 FNUbAQZPahoh
P0q6AC6j9r8qKqV573q4IqJ66q66|19 14 17 AIbU1BYRLRUC
P0q6AC6jZq7L7ri5rH5j6TqW6|-14 14 20 1BvgCSy-54uv
P0q6AC6jZq7L7s55qHUIj6WJq6|-15 12 19 AQZQJQzh1Iy-|-18 12 22 8GmW9HaS|-24 12 22 9Hzh29y-1BmW
P0q6AC6jZq7L7s55qHUqJ3q6j6|-7 14 16 AQZQJQy-1Itl
P0q6AC6jZq7L7s5Gq5I4q666qJj|30 16 20 LVbU34zqDTUd
P0q6AC6jZq7L7s5Gq5UIW6jWj|46 12 22 AQZQLavpaQqa
P0q6AC6jZq7L7s5Gq5Uq64qJ6j|39 12 19 LVbUFNUd34qi|31 12 20 1BtlCSZSJSjS|13 12 19 9Hqi1BzYLVbU
P0q6AC6jZq7Xqg8iqVI4q666qJj|36 10 15 DTjd34zqCSZS|35 10 18 34zqDTy-67jy|29 10 20 FNUdDTjp1Bzq
P0q6AC6jZqY7q5qiqUUq66qJq6|31 11 16 LRwURgngAQqi|-22 11 17 2TjdTagaLarj|-38 11 15 AIqaIRaSLazh
P0q6AC6jZqY7q7Tq5qVUq64qJ6j|12 12 22 AQqiQZiZ3Hpf
P0q6AC6jZqY7q7rIqIH5q6J3qW6|48 12 22 AQy-1Iog3Hve
P0q6AC6q66qiq9K5uWJ|-90 12 21 3LxcBJph2TcU
P0q6AC6q6q9lqUq5ViHqJ6Wq6q6|63 11 24 54pZ1ISIBIwi|52 11 21 1ISjBRaRLcpZ|30 11 23 8Own3CSYOXeX
P0q6AC6q6q9lqXq53IiHUW6Wq6j6|43 12 16 8OwnBJy-2ctl
P0q6AC6q6q9lqXq5ViH5HW6J6q6q6|50 13 17 AIzqFNy-54wi
P0q6AC6q6q9lqXq5ViHUW3Wq66j|34 13 16 54zYAIYfBRph
P0q6AC6q6r8ZhqiiHqJjq6q6|43 14 24 BRnXOHpZRawi
P0q6AC6q6r8Zkq5ViHUW6Wq6q6|36 15 22 OHjSBRpZRawi
P0q6AC6q6r8ZkqGIiHUWjq6j6|49 13 23 AInXOAphBRYf
P0q6AC6q6r8ZkqiiH5HWW6q6q6|33 12 25 AIzq54nXOAy-
P0q6AC6q6r8q9KqGIqHUqWq6j6|10 13 19 BJtlAIph9P
P0q6AC6q6r8qXq93IqHUqWq6j6|61 14 26 LagaBRmeXCph
P0q6AC6q6r8qXq95IqHijJJW|161 14 19 XgngLa-j54zs
P0q6AC6q6r8qXq95qh5qW3qJ6|50 13 17 54-jAImeX5qa
P0q6AC6q6r8qXq95qhijgWj|47 15 32 54-j1Iy-Sajy
P0q6AC6q6r8qXq9VqH5HqJ6q6q6|50 14 16 BRaRLRwpRgpg
P0q6AC6q6r8qXqIqh5qW1qJ66|9 12 19 AIhZBRZSLaga
P0q6AC6q6r8qXqIr5Hq61qW6W|21 12 19 3CqiAIvg|9 12 19 54vgAIqiBRYR|3 12 16 BJqi3CzqAQvg
P0q6AC6q6r8qXqiiI5HW6J6q6q6|28 14 19 BRaR3RgYRJzq
P0q6AC6q6r8qXqiiIVWW66j|16 14 22 BRwURax353ja
P0q6AC6q6r8rmVqH4r6q6q6|-31 12 14 XgpgLazqFNy-|-53 12 17 XOnXOHaSL4gW|-72 12 25 8OaSL4sk1Ime
P0q6AC6q6sM57sIqjJq6|134 11 14 54skBJph1Bzs|129 11 19 BJ-j54phAInX|95 11 18 QHpZSZgZ3C-q
P0q6AC6q6sM57sVqj6q6|150 15 21 AI-jIRhZSZzq
P0q6AC6qZqY7qgq5qVUq66qWj|18 13 18 FNULCLqi54mW
P0q6AC6qZqY7qgq5qVqj4qJ6|21 13 19 FNUdBRqiAQ-j
P0q6AC6qZqY7ri5r54q666rJ|22 14 19 AQZRCKzqBJy-|22 14 23 BRYRLRzqAQy-|14 14 18 BJzqCSvg3CZS
P0q6AC6qZqY7s5Gq5Uq66qWj|35 12 15 BJqiLVbUFNUd
P0q6AC6qZqY7s5qVU5j6Wqj|21 13 17 BRzs9Hy-29mW|20 13 20 9Hzs29y-AQwb|17 13 21 8OmW1GzsAQy-
P0q6AC6qZqY7s5r54qJ3r66|27 14 19 AQy-BRZQLavg
P0q6AC6qZqY7s5rH5q6TqW6|20 13 20 AQZQ3OogOQy-
P0q6C6qJ6s9K551q8qHrJJWJ|-104 11 18 BRgaRazY34Vl|-156 11 24 QryqBRgar-_-|-158 11 20 arzYBRgR9PYf
P0q6C6qJ6s9K551q8rUq6Jq6W|-49 12 26 BRphaJTL1Ivg
P0q6CqW6s9K5Eisj6qW|-48 11 18 QZsc34Vd4C-j|-71 11 19 6LVdSZzh1IwU|-90 11 22 SZzh34V454me
P0q6CqW6s9K5EqVsJJq6|-6 13 29 1Izs6LVdFVtl
P0q6CqW6sX5Emsj4qWW|-31 10 18 1Isc6LVdFVcU|-37 10 15 6LVd1IscFVtl|-59 10 15 BJvg1IscZgng
P0q6qcskqVrUq6rj|-65 11 18 CKvgB4pZ6LwU|-105 11 22 AIYRIRqaB4aR|-162 11 20 B4YR6LqaAIRI
P0q6qcskqirHqJrW|-66 10 14 AIoYB4skEMzs|-86 10 21 B4skCKoY5Czs|-92 10 20 CKskB4oY1B
P0q6qjCsX5shqWrJ|-287 12 19 BJpZ2TzYD4vg|-295 12 17 D4pZSZjZ6Lvg|-394 12 24 1IpZBRjSISZS
P0q6qpsiuW|-206 11 14 C4qaBJ-j2cSJ|-232 11 16 1IwUDLSL6LUL|-235 11 18 FNqa1I-jC4vg
P0q6qpskqIrUq6rj|-72 12 20 1IvgC4qiDTpZ|-86 12 22 BJpZSajUDTrj|-116 12 24 SajUDTphC4vg
P0q6qpskqVqVqj6|-61 11 14 SZwUDLUbC4gZ|-89 11 21 1IZRI1-jBJqa|-108 11 26 BJqaC4-j3CzY
P0q6qpskqVr5qW6|-82 11 18 BJ-j1BvgC4ia|-94 11 21 SavpDTrjBRja|-114 11 18 SZiZC4-j6Lzh
P0q6qpskqir4qWrJ|-121 12 16 BJpZSZwU6LUL|-124 12 19 1IpZSZwUDLUb|-193 12 20 C4jS3CSjBRaS
P0q6rCqksI5sW6|-184 12 14 CKZRD4wiKStd|-192 12 20 AIZR3AvgD4wi|-208 12 15 D4vgCK-q5Xqb
P0qA6C66jr8XkiIIqIiJJ66GWj|26 12 22 1G-qBJrj|21 12 23 FN-q1Gy-GQrj|21 12 19 BJ-q1Gy-GQxo
P0qA6C6W66qK9LqK4Gq5Iq4r636j6W6|0 13 25 3Hy-1BgWHOWg
P0qA6C6W66qZLq77Tq5qUUqJ3q66W6|44 11 19 1Iy-QZjZFNUd|9 11 13 QZUL3LxZLNgR|-2 11 20 JCZQFNULCLy-
P0qA6C6WJq97YqXh5ViVHW6J3q6j6|54 13 22 HAoYFNWgBRYR
P0qA6C6Z66qKYqI7h5ViVHW6663q6j6|56 12 18 IRwURZuwAJy-|-52 12 22 8ORI9PWg1IgP|-54 12 14 9PWgIRwU29y-
P0qA6C6ZJqKYqXh55IiVHW6663q6j6|53 13 18 BRYRIRwURZuw
P0qA6C6j6qZLqK4Gq5qUr63q66W6|18 12 17 AQSj1IUL3LgR
P0qA6C6j6r8q55qTqhG7qJ6q66W6|23 14 26 js_-2cYqcqyq
P0qA6C6j6r8q954qVqUr66q6q6|-10 16 28 QZxZ1IZdISzq
P0qA6C6j6r8qI4qRqUr66q6JW|-3 14 17 1IZx4SzqLRrb
P0qA6C6j6sI5qT1YhG7qJ6q666J6|30 13 32 1IZbISywciri
P0qA6C6q6q9lqXq5ViH5HW6J3q6j6|48 17 23 AIy-FNwiBRiH
P0qA6C6q6r8Zkq5ViHUW6Tq6j6|47 14 25 OHphAIwUFNUd
P0qA6C6q6r8ZkqiiH5HWW3q6j6|50 13 15 AIwUFNUL3Ly-
P0qA6C6q6r8qXq95IqHijJGWj|43 12 23 Xgpg8OmWFN-l
P0qA6C6q6r8qXq95qh5Hq63qJ6j|56 11 17 AImeX5pUBRUL|44 11 17 FNqiAIgaXpxp|30 11 17 BRYRLRgRXpxp
P0qA6C6q6r8qXqIIqIij66GWj|33 13 18 8OmWFN-qBJy-
P4q6AC6j6r8q95qT57qHUqJ6q6j6|31 12 23 ajZQjs_-54wi
Q06Aq6W666qKYqK7qIrij6TqW6|-24 12 15 y-FNvgRZgaLa|-35 12 21 YRIRy-FNvgRZ|-52 12 20 wU5XvgRZmeZg
Q06Ar66skqksjqW|-83 12 18 xZ6L-jCKqi3O|-145 12 20 -jCSjS3HSh2T|-252 12 22 ogZgvg6LqaRa
Q06At8sisj|55 15 20 pZCKmeBRqiEM
Q06qjqnqkrisj|390 16 24 zG1G-j9HoY29
R06Ar66skqesjqW6|99 11 20 6L-j|83 11 17 CKvg6CqiCIzP|64 11 17 8Gvg6Lyw2K-j
R06At8si5sW6|-58 12 18 BR-j2cYRcjsj|-58 12 17 CK-jBRqi6Lvp|-58 12 17 6L-jCKqiBRvp
R06qjqgqkrisjr6|-365 15 25 1Gvg9HpZ29-q|-468 15 24 9G-j29phCKvg|-784 15 18 6LGhCSvg5Qxq
S0qJA6q6r8q9KqiqHUqWq6q6|261 14 24 jS1ISjBRaRLR
S0qN66q6r8q9KqiqHUqWq6q6|250 14 19 jS1ISj3CzPBR
S0qa6WrYq75uj|138 14 18 vgBJqa67tlCS
S0qjqjqnqkisj|392 14 21 wN6NqaEM-jBJ
T0qa6WrYq75sUr6qJ|-143 13 22 3Owp9Pme8Gqa|-149 13 22 BJqa67mWCKwU|-149 13 18 67qaBJmWCKwU
T0qa6sLs55sW6|-64 11 17 CKvg5X-j67xf|-65 11 18 AIvgBR-j67qi|-97 11 22 67vgBRYRLRqa
T0qjqjqgqkisjqW|-363 14 20 6NqaEMvgAI-j|-474 14 17 ENqiAQogBR-j|-828 14 17 CKNi6LskLazs
U0J66J6j86qB79LqKM3q5qUI4q616q666W|-15 16 20 zhThphFNUd46
U0J66J6j86qB79LqKTq5qU954q616q666J6|-13 13 18 ph46ULBLy-04|-29 13 15 ULhaLd46y-54|-707 13 16 gRIRphFVULBL
U0J66J6j86qBlq97qhqUr66q6j6|0 12 6 gWHOWgOHgW|-11 12 15 gq46y-8Gog54|-22 12 23 wiHnZPnXuvXO
U0J66Jq686qB79qkM3q5qUUq61qJ66W|-14 12 19 qi6LzhLapo46
U0J66JqB66qL97qXqiZiUq643q6j6|-16 12 15 jdcqxq42pf21|-20 12 15 tlcVjdVqxq6C|-31 12 16 y-FNzy6Lpz46
U0J66Wj8qO8qT7qkqhIqJJq6j6|27 12 18 PYCKy-5Cme|8 12 18 y-CKPY5CnfBS|3 12 18 uvCKPY5Cnf8G
U0J66Wj9qO8Yg7HqKqhIqJJq6j6|5 15 19 SBLBPY03y-EM
U0J66Wo6qYYqKqiZiUq646q6q6|-23 11 21 xWcBWoCSZSIS|-28 11 18 zqCKy-5JtlcV|-33 11 22 tlcVzqCKy-5J
U0J66Wq666JYMBKksVUq66qWj|12 11 18 qi5JvpKBzP8G|7 11 18 vpEUpf5Jqi75|-26 11 24 xW5Qqi42zPIC
U0J66Wq666q8bqL77r9IV54WJ63r66|-38 13 21 vp42xoEUtlcj
U0J66Wq66qLBql7rMIH5HWJ6qJq6|-38 12 20 wp42qiDTtlcV|-43 12 19 xfcKfo42qiDT|-53 12 23 gRJRqi5Czq42
U0J66WqB666Y8M7qXKqIiV34WJ43q66W6|-41 12 21 y-Ucjd42nXIZ|-47 12 21 tl8OxoFVuwOW|-48 12 24 nXUcjd76xo42
U0J66WqB66l8M7qXqiiV34WJ46q66j|-13 14 18 tdIZiZSZsk42
U0J66WqB66q8M7qL7rViH5j6T6qJ6|-74 13 17 meFNvg42wp21|-76 13 19 vg42wp21uwRH|-78 13 20 wp42vg21uwRg
U0J66WqB66q8M7qL7sH5H5j6TWj6|-93 13 17 me42tdFNwp5C
U0J66WqB6qLMqY7riHIjEJq6J|-43 13 15 -j42zqDLnX21
U0J66WqB6qLMqY7sHI4q1Jq6JW|-39 15 21 me42zq5CnXRg
U0J66WqB6qLr87rMIH5HWJ6qJq6|-39 12 17 wp42qiDTzqRH
U0J66WqB6qLr87rMh554q666q6q6|-46 14 19 me42wpDTtlcj
U0J66qJM6qKr74Oq57qiVj6WqJ6|-52 11 15 skBKoY5JSIRY|-55 11 15 yzFVoY7Nvg5J|-178 11 18 _-BloY5JYR6C
U0J66qW6qYrBqkZqI4q666rJ|-17 11 20 zq42iZcjqjRZ|-76 11 20 vgcjsjROiZCK|-145 11 16 tlcjxjRjsjCK
U0J66qW86qB7KqXMq55qE4Uq66qJJW|-4 12 28 YQHAskFNwbA2|-7 12 22 fH8Hjd6CqiTo|-20 12 17 qi6Lzq5CwpHf
U0J66qb66qLKqXqiZiUq663r66|-22 15 22 tlcTy-6Lqh5J
U0J66qb6qYqTKmirHIj6WqJ6|-5 12 15 y-6LoYCKYQLa
U0J66qb6qYqTKqiZqUqJ6r66|-3 13 21 tlcjxj8GPIAI
U0J66qb6qYr7qiZiUq666rJ|-26 13 16 tlcVzqCKy-5J
U0J66qm6qLOq3XsHUqWq6j6|59 13 14 y-42zyDLpZKD
U0J66qm6qLqTK5OsIqW6r6|4 12 22 -jUs_-slxR6C
U0J66qm6qLqTK5si4qJ6OqW6|6 12 18 _-slxR6CRaBT|-90 12 19 _z6Cz-slnf8G|-213 12 17 yq6C_-slnf42
U0J66qo6qLMqX7sI5H5j6Wqj|-71 13 18 nX8Gvp6Lxo5J
U0J66qo6qLMqX7sVH5q6TqW6|-72 11 18 ogKlslBlxW5J|-75 11 17 hZSajUKToYRY|-79 11 14 y-42ogDLnXFV
U0J6W6W668qKMqM77qIqhij6TWj6|-31 13 15 YRIRgWQJy-46
U0J6W6W668qmqM77sHij6TWj6|-23 10 19 nXQZwp46y-Sa|-35 10 15 y-46wUDLgWQJ|-40 10 19 xWKBWdRZgaQX
U0J6W6j66qL978qKqiZiUq643q6j6|-25 12 20 jScTscTarjaM|-27 12 17 y-LBzy46tlcT|-31 12 23 tlcTjdTadj46
U0J6W6j68qL97qXqiZiUq643q6j6|-20 13 17 tlcVjSVqSI9I
U0J6W6j69qLYqX93i7qiH5j66GjW6|-66 12 23 y-46meFNULCL|-72 12 19 UL3OvpELy-Th|-97 12 24 jdTcsjcjxjSa
U0J6W6j86r8q977sHUqWq6j6|-16 13 19 pZSZjZ3Hgq46
U0J6W6j86r8q97qkqUUqJ6q6j6|0 16 20 jZ3HgWHOWg
U0J6W6q66WY798Kq7qIqiij4TWj6|-42 13 23 qa3BxqKlslBl|-45 13 17 nf3Btl8OmW46|-49 13 21 y-3BqaKlslBl
U0J6W6q66qLMqM87sH554q666q6q6|-38 13 18 zq3Cxo42meQH
U0J6W6q66qLMqM87sHU5jgWj6|-18 13 18 phDLxf01wp46
U0J6W6q66qLrKqV589qUq616qJ6W|16 13 20 jSISZS3UvgUS
U0J6W6q696q8M7qL7sH5H5j6TWj6|-20 10 17 y-3BhZ42ZSRg|-60 10 16 gRKRwi3By-|-64 10 15 me3BgRKRwiEU
U0J6W6q69qLMqY7sH5H5j6WWq6|-28 15 16 zsDLhZCXy-Rg
U0J6W6q69qLMqY7sHU5jgWj6|-19 12 17 y-RHph46meDL
U0J6W6q69qLMqY7sV54q663r66|-14 11 16 y-EUhZSZjZIZ|-31 11 19 vg3BiaRg|-50 11 15 meDTy-EUiaTa
U0J6W6q69qLMqY7sVH5j6TqW6|-21 13 17 vg3BjUCUwUFN
U0J6W6q96qLYq97q1q3q5Uq66qW6W|-86 15 17 qiIZWxZjsj46
U0J6W6q96r8q97q1YGq5I4q666qJ6W|-67 13 15 WxZjxj3CbU42|-492 13 22 gZBWZQLazq46|-553 13 21 WZQZgZLVbSDL
U0J6Wq666qL97qXqiZiUq663r66|-33 12 16 vp6Ljdcqxq46
U0J6Wq666qL97qXqiZqUqH3q6j6|-34 13 15 og3AtlcVy-6C
U0J6jJ6M6qKYXXq1I57qHIqJ64q6JJ6|-37 12 16 wp5XWo46gWXC
U0J6jJJ66qMK8XI7qIr5Iq6666r6|-36 12 19 -jOXgX9Hy-HQ|-49 12 20 -qOXgX9HmWHQ|-79 12 16 xZ5C-q46mWOX
U0J6jJJ6q7LYq77qiZVV4gJ6qJj|-16 12 13 zqQZjZIZiZcq|-27 12 20 vpQZiZCKzq5J|-52 12 25 zhCKtlcVhq3A
U0J6jJJ96qLK8X357qIr5Iq6666r6|-25 13 18 PIBI-jOXgX9H
U0J6jWM6qEYqXqKrijjq6J|-22 13 18 IY5Jph46-jBl|-151 13 16 IGSaGY01nf5C|-296 13 23 IsSavg5Q-lQZ
U0J6jZ666q78K8q77qiqV354q646q6j6|-19 15 19 xq5CjSISZSLa
U0J6jj66qLK8q77MqIqUI4Ij3WJj6|-60 14 19 qhTMjS5JSI9I|-62 14 20 jSQZiZ5JSI9I|-63 14 19 y-02ZQ5QjZTM
U0J6jj66qLK8q77qiZhI4qJ3q6j6|-56 14 15 tlcTy-02qhTM
U0J6jj66qLK8q77qiZiI4q646q6q6|-24 13 17 xW3HjScTzq02
U0J6jj66qLK8q77qiZiI4q663r66|-44 13 18 tlcVy-
U0J6jj66qLK8q77qiqVI1IW66WjW|-21 12 17 vp5JzP46y-3A|-25 12 18 zh5JZQJQjq8G|-26 12 17 zP3Hjq5JZQHQ
U0J6jj66qLK8qKMqIGq4Uq66qJ6j|-32 11 18 qi5XzP46y-Xg|-55 11 20 meLaqiEUgaUb|-56 11 20 jdTctlcVscLa
U0J6jj66qLK8qKMqIqUI4q666q6q6|-26 12 16 zhLahaTagaRa|-29 12 18 zqFVqhLay-5J|-39 12 16 me5JzhTcgPJC
U0J6jj66qLK8qKq1XZiI4q646q6JW|-9 13 22 jZ3HzP02tlcV
U0J6jj66qLK8qKqiZiUq646q6q6|-28 13 19 tlcVscVMjd5J
U0J6jj66qLMqK87sHU5jgWj6|-66 13 20 y-5Cph46wpFN
U0J6jj66qLYq577rMiI4q666rJ|-54 15 33 nXSatlcVscLc
U0J6jj66qLYq57mIXqII4IJ666WqW|-43 17 26 scLclcVcvpEM
U0J6jj66qLYq57qIXMiI4j666rJ|-59 12 20 tlcVscLclcVc
U0J6jj66qLYqX9s4IqJJq6|17 11 16 zP5Qph46-jSa|9 11 17 me5Jph46-qSa|-5 11 15 phSahZ5JzP46
U0J6jj66qLqi7mIXLiI4IJ666J6qW|-49 13 21 lcVcvpEM_-FV
U0J6jj66qLqi7qIXMiI4j666J6qW|-23 10 15 vpEM_-cjpjaj|-66 10 22 zqajqjcjxjEM|-137 10 16 xfcj_-EMvpjV
U0J6jj6qYYg77qiZqI4qJ6r66|-28 13 17 tl3OvgcjxjQZ
U0J6jj6qYYg7Z4qKqHrJq6j6|-46 11 23 PI9Ixq3Zrjaj|-70 11 19 xq3HPWEMqYCK|-163 11 25 rjajPI9IxjCK
U0J6jj6qYYq57rZiIqJ66|15 12 15 zqcq-q3O
U0J6jj6qYYq57rZqI4qJ6rJ|-12 13 15 meCKnX8OXPIS
U0J6jj6qYYq77MqIr54qJ3r66|-20 13 18 y-3AZQ
U0J6jj6qYYq77MqIrH5q6TqW6|-8 12 14 y-02oYRYZQ3x
U0J6jj6qYYq77mir54Ij3WqJ6|-24 14 21 y-CKjSVqxq3H
U0J6jj6qYYq77qV5ZqI4q666rJ|-8 13 21 YR3RvgcjsjRV
U0J6jj6qYYq77qiZhI4qJ6q6q6|-44 13 19 zqCKy-5CZQCQ
U0J6jj6qYYq77qiZiI4q666rJ|-24 14 19 vpQZiZ3AtlcV
U0J6jj6qYYq77qiZqI4qH6q6q6|-26 13 15 tlcVzqCKy-02
U0J6jj6qYYq77qiZqI4qJ3r66|-19 17 22 y-CKvp02tlcV
U0J6jj6qYYq77qiqVI9IW66WqW|-15 15 17 xjCKzh5Cvp46
U0J6jj6qYYqKMqIqUUq66qJq6|-27 12 14 qiCKzhTMhqLa
U0J6jj6qYYqKMqIr54q666rJ|-17 12 17 zhThxhCKwpLa|-21 12 16 xf01zhThfhCK|-29 12 20 vgCKzhLahaTa
U0J6jj6qYYqKMqIrHqH6q6q6|-22 13 14 pfCKwb5CogLV|-25 13 17 zP3AoYCKxW5C|-25 13 17 ogCKjdTczqcq
U0J6jj6qYYqKqV5Zhqj66q6|-5 13 23 zqcq-qRYZRIS
U0J6jj6qYYqKqV5qUqj69q6j|-2 12 18 -q3BYQ9HQH8H|-85 12 23 yqCKYRLRqy3O|-182 12 22 xqIZqxRY-jZI
U0J6jj6qYYqKqiZqUqH6q6q6|-26 15 21 zPCKoY5CPI9I
U0J6jj86qKK89q7qV5qU354q666q6j6|-16 12 17 y-5JYRIRhMFM
U0J6jj86qKK8qKMq55qUI4q666q6q6|-11 12 16 zhTMy-5XhMFM
U0J6jj86qKK8qKqV5ZhI4q666q6q6|-16 11 21 YRKRzh5JxocV|-18 11 20 tlcVxf01YRKR|-21 11 20 xf01tlcVYRKR
U0J6jj86qKK8qKqV5ZqI4q646q6q6|-7 12 15 zh5JxoKSZSBS
U0J6jj86qLKqI7q1rII9q646q6JW|-28 13 20 pjBQWo02wp5J|-58 13 21 sjBQWx|-503 13 14 WPjVP902nX5C
U0J6jj86qLKqK7q1VZiI4q646q6JW|-20 12 14 ZQcjpjBQWo5J
U0J6jj8rLg7Z4qKqHrJq6j6|-36 16 19 xqCKUa5Cph8G
U0J6jj96qLK8g77qV5r54q666r66|-7 13 21 YR3OvgLRwpRg|-19 13 26 y-8GPIBIYR3R|-24 13 11 ZQ5QYRKRy-46
U0J6jj96qLqT787rii4WJJr66|-46 11 22 y-SaPIBIjSIP|-55 11 15 xo5JvgRLPq46|-79 11 14 xfRAPY3Cph9P
U0J6jq666l8M7qXqiiV34WJ66qJj|-42 14 20 vg3CnX42gW21
U0J6jq666l8M7qXqiiVHWJ63r66|-33 12 18 wi3BtdIZiZSZ|-42 12 24 y-3Bwi42vpEU|-52 12 25 tlIOvpAQy-3B
U0J6jq666q8M7qL7sVH5j6TqW6|-71 17 20 td3Bvg42wpFN
U0J6jq666q8M8qKKq557qHIqJ46q6q6|-33 12 20 YRLRxf8GzYIO|-38 12 16 zq3By-5Cme46|-39 12 19 me3BnX8Gwn5J
U0J6jq666q8YqK795rhrJJW|181 12 20 UL3Bzl42lTBT
U0J6jq666q8YqKrZqU5q6Wqj|63 11 22 zs3By-FNoYRZ|50 11 19 ogFNzs3By-cl|39 11 21 vp3Bzscly-ls
U0J6jq666q8r877r9IV54WJ66rJ|-16 13 22 xfcjsj3Bf901
U0J6jq66JlMqY7KrIV54WJ66rJ|-22 12 15 iaRbtdKcdUcj
U0J6jq66lLrKq5ViH5MW6666q6q6|-26 13 15 sjIZjbSbwb3L
U0J6jq66lLrKqiMIH5HWJ66q6q6|-37 14 16 nXcjsjIZzs5J
U0J6jq66lrkq5L5MIH5HW6666q6q6|-8 14 19 zqcjqjAQXPGA
U0J6jq66lrkq5L5iH5IW6666JWq6|-16 12 18 jb5JwiAIzs3d
U0J6jq66lrkq5L5iH5MW6663q6j6|-32 13 21 qjAIy-GAjc8O|-138 13 17 sj3dwiEMiZSZ|-308 13 20 xWAIqjZjsj3h
U0J6jq66q88MqkqiiVHWJ66rJ|-34 13 22 zqDLwi3Btd5C
U0J6jq66qLK8qKMqIrH5q6TqW6|-8 11 18 y-5CoY46nfLa|-16 11 19 jdTcy-5Cog46|-25 11 19 nfIXveFNy-5C
U0J6jq66qLM8qK7sVH5q6TqW6|-62 11 16 ogFNy-8Onf3B|-66 11 14 y-FNog8Onf3B|-74 11 17 me5JwUFNUL3L
U0J6jq66qLMqY7riHIjJJq6|-37 12 20 -jRgngSajZIZ
U0J6jq66qLMqY7sHIqEJq6J|-42 13 17 me3B-j42zqDT
U0J6jq66qLMqY7sHU5jjWq6|-44 11 12 zsRgngSaj-DT|-66 11 18 uvDLzsEUph3B|-66 11 23 phDLtd3BgRKR
U0J6jq66qLMqY7sHijgWj|-16 12 19 -jRHy-5Cph46
U0J6jq66qLMqY7sVH5j6Wqj|-69 14 19 zsDLme3BnX8O
U0J6jq66qLMqksLU5jgWj6|-15 13 19 ngSaj-DTrj5Q|-48 13 18 pg3xyx42xyFN|-709 13 21 xogRmeFNqaRL
U0J6jq66qLr879sIHqJ3r66|-75 11 19 og3Jy-42nXSa|-78 11 14 y-3Bvg42gRBR|-93 11 19 vg3By-42gRBR
U0J6jq66qLr87rMIVHWJ6rW|-21 14 19 qiEMzq5Ey-cK
U0J6jq66qLr87rMh5Hq66qJq6|-42 14 22 me3Jwp42tlRg
U0J6jq66qLr87rMq554q666rJ|-13 13 21 me3CnX8OXPI8
U0J6jq66qLrK9lr4554q666q6q6|-31 13 25 iaTcmeXGnXcj|-244 13 23 ga3RzqXhxhTa|-280 13 26 zqXhyzhQx303
U0J6jq66qLrKq8VMh5Hq666q6q6|-39 13 22 meXGnXcjsjIZ
U0J6jq66r8qK8si5qJ3JqW6|-34 14 20 vp5JoY3CxWAI|-35 14 21 meEMnX3Cwn5E|-38 14 23 jbSIxh3CmeEM
U0J6jq68qLrKqiMq5Hq663r66|10 12 20 y-EMwi5Evp46
U0J6jq6qYYqKMqIrH5q6Wqj|-5 15 21 zsCKy-IXveXI
U0J6jq6qYYqKqiZqI4qJ6rJ|11 12 21 vpCStlcjpj5X|8 12 21 zqcjqjCSy-5C|8 12 17 zPCKtlcVscVM
U0J6jq6qYYqKqiZqUqHqJq6|5 12 17 mecVnXLawnCK
U0J6jq86qk8qKMq55qUUq66qJq6|-15 13 20 jdRYdTKTxWAI
U0J6jq86qk8qKqV5ZqI4q666rJ|-11 13 19 tlcVxf01
U0J6jq8rLqKqiZqI4qJ6rJ|-12 12 23 oYCSYRSatlcV|-24 12 18 vpCStlcjpjSa|-24 12 19 zqCKoYAIwpLa
U0J6jq8rLqKrZqU5qgqW6|-4 13 17 oYcjsjBSxfSj
U0J6jq966q8YgK4qV7sW6r66|20 11 20 oY5Xvg46y-8G|-11 11 25 vg5XPIBIy-46|-11 11 21 PI9IwU5JoY3C
U0J6jq96qLYqKq1rIUq66qjW|-72 13 21 wb5Qqi3CWo42
U0J6qWM6qKr7qi7qi4Ij6WqJ6|-50 15 20 jS3Usk5JSB4B
U0J6qZ6qX8qkrIqHUqWq6q6|42 12 15 pZQZjZ6L|4 12 21 zqIZphCKy-6C|0 12 19 skEMpZQZjZ5E
U0J6qj66qLKq377mVrI4IWJWqJ6|-8 12 21 xW6CjS8GPI9I|-11 12 19 YRKRpZ02y-6L|-19 12 28 vg02YRKRpZ6L
U0J6qj66qLKqK7MqIrH5q6TqW6|-9 12 18 oYRYxW02jSQZ
U0J6qj66qLKqK7qiZqI4qH6q6q6|-20 15 21 tlcVzq6Ly-02
U0J6qj66qLKqXMqIqUUq66qJq6|-23 14 16 qi6LzhTMy-5J
U0J6qj66qLKqXMqIr54q666rJ|-21 12 17 zhTMxf01jSIS|-30 12 20 vg5JzhThxhDT|-37 12 18 xf5Jwp02zq2A
U0J6qj66qLKqXmiqVUIW66WqW|-21 14 14 zq3Ay-5Jzy6C|-25 14 18 wb3LbtVjxjLj|-34 14 32 vp5JzqVMqP8G
U0J6qj66qLKqXmirHIj3WqJ6|-20 14 23 vp3Aog5Jy-6L|-23 14 20 og5Jy-6Cvp3A|-23 14 16 y-5Jog6Cvp3A
U0J6qj66qLKqXqiZiUq666rJ|-29 13 15 tlcVzq5JvpVM
U0J6qj66qLqk7qiZhUq66qJq6|-6 13 17 wi5CxW6LZQ46
U0J6qj66s9718sIIqJ66qWJ|-34 13 16 RS6CvePh-q3H|-813 13 19 RaDLvePIaoSh|-860 13 14 R303veShyz
U0J6qj6qYqT77ms54Iq6WqJ6|-16 13 20 oYCKxW6CYRKR
U0J6qj6qYqT77rZqI4qWr66|7 14 24 oY6LtlcBYRLR
U0J6qj6qYqT7q9V7r54IWJWqJ6|4 13 22 PI9Iph6LscVM
U0J6qj6qYqk7MqIrH5q6Wqj|-8 13 17 zsCKy-02oYRY
U0J6qj6qYqk7Msh5qgqW6|-8 12 24 pZ6Ly-02oYRY|-20 12 17 ph6Ly-CSwU5C|-20 12 21 y-CSph6LwU5C
U0J6qj6qYqk7qiZqU5q6Wqj|-16 15 18 jSFVzsQZSI9I
U0J6qj6qYr7MqIqUqj6qJ|-20 14 18 wbCKqi02zP5X
U0J6qj6qYr7MqIrHq66rW|-17 13 21 qi6LzhTMvgCK
U0J6qj6qYr7qV7ZqI4q666rJ|-31 13 16 YR3RzqCSvgRK
U0J6qj86qKKMq7qV5qUI4q666q6q6|-7 14 17 zq5Jy-FNYQJA
U0J6qj86qKKqXMq55qUUq66qJq6|5 14 19 xf3HYQHAjdTM
U0J6qj96s3778sIIqJ66r6|-25 12 24 xRBPRS6CvePh
U0J6r666q8XqK5rMqU5qW6qj|-6 12 18 pZLSjSISZS5Q|-18 12 20 SL6LpZ5XogXJ|-64 12 14 oYRYzs3BvgLS
U0J6r666q8r7KqI7qiqU1qWJ6|-27 15 23 y-6LoY3Bme42
U0J6r66WYr7ki7MqIqU3r66|-59 12 17 qcVcxc6NcVEM
U0J6r66qLKqXqV5ZqUq66rW|22 12 16 qi6LmeEMvg5E|16 12 18 vg5XYRKRwU6L|12 12 14 YRKRvg6Ltlcj
U0J6r66qLMqX7sVH5q6Wqj|-68 12 19 zs3By-DLqaRa
U0J6r66qLMqX7sVVq6TqW|-53 10 17 -jFNvp6Ly-Sa|-54 10 12 ogFN-j6Ly-8O|-63 10 15 vpDTog8Oqa6L
U0J6r66qLqTKqi7MqI4qJ6r66|-46 17 26 tlcBPI9IjS3U
U0J6r66qLqTKqiZqI7Ij6WqJ6|-36 12 21 lcjs_-8GPI9I
U0J6r66qLqTKqkZqI4qJ6r66|-9 14 17 xZ6LjScBPI9I
U0J6r66qLr75rMqUqJrW|61 13 16 wb3Cvp42qiRZ
U0J6r66qLr75rMqUqjr6|-19 12 17 skDLpZLSjSIS
U0J6r66qLr77qVZqI4qJ6rJ|-32 15 20 ZSISzqcjsj6L
U0J6r66qLr77qVr59qJ3r66|11 12 20 qj6Ly-3BoYSZ
U0J6r66qLr7qi7MqI4qJ3r66|-50 16 35 jpFVy-3doY5J
U0J6r66qLr7qi7qiqU9r66|-39 15 23 xqDTy-6LoY3B
U0J6r66qLr7qiZqUqJ6rJ|3 13 18 zq6Lvg5Xy-Xg
U0J6r66sX8rMqI4qJ6rJ|-30 13 22 zqcjsj6Lvp3C
U0J6r66sX8si9qJ3r66|-29 14 24 sj6LjbSIvp5J
U0J6r6qYr7MqIr5qW6|1 13 19 zP3J-j8GPhTh
U0J6r6qYr7MqIrHqJrW|12 12 16 me6LqiCKoY5C
U0J6r6qYr7qiZqUqJrW|15 13 18 oYCKqi5Cvg6L
U0J6r6qYr7rI9qUqjr6|-60 12 17 pZcjqjCKwiFV|-74 12 18 ogcjqjCKpZFV|-90 12 22 vgRZga6LaLCL
U0J6r6sk8qVZs6rW|-55 14 16 ZSAIogCKxZFV|-75 14 23 tlcqzqSIoYCK|-168 14 15 rjSjqjcBzhCK
U0J6r8sk4ZrVqjrj|-34 12 17 xWAIWdBSdVSB|-42 12 19 scBScVCKxf01|-52 12 23 SB3BpZDLwb42
U0J6r96qLqTK7qVr5qW6r6|18 12 21 ZS3U-jUs_-sl
U0J6r96qLqTKqV57qiqJ66r6|-41 13 18 vg8GPI9IYR3U
U0J6r96qLqTKqi7qi4Ij6WqJ6|-55 13 25 PI9IjS3UskFV
U0JGJ6qJqLrKqlqVVq6696j|-99998 245 3 yqIZ
U0JJJ6j6BqLYq9KsH55qJ66q6|18 11 18 zq46-j53wp2T|13 11 17 -j46wp53zq2T|11 11 12 wp2Tzq03iaTK
U0JJJ6j6BqLYq9KsHIqEJq6J|8 12 18 zY46-q53y-IX
U0JJJ6o66qL978g774s5Vq3WqJW6|-26 12 23 PI9Irb46y-LB|-30 12 21 rb46PI9Iy-8O|-42 12 16 SI9IPqFVtlVd
U0JJJ6q66WoL8q7rkVq5W4jJ6|-26 13 20 qi2B-j42zq21|-43 13 25 -j2Tqi42xW21|-48 13 17 xo2Bqi42-jMS
U0JJJ6q68qL7Oq9KqiqH5H5q66GWj6|31 10 11 y-8GgRCRaRIZ|15 10 12 wULKgWQHy-DL|15 10 15 gWIZWQ
U0JJJ6q6BqL9ql7q5qVij36JqJ|-30 11 13 vgRgng46-q8O|-31 11 18 xo46zq8GvgRg|-36 11 17 XPIO-jDTzq46
U0JJJ6qJqLqmKOqIrIq66Jj|-242 14 17 vgBJ-jULzs8O|-251 14 19 tdULxpIZvgAI|-267 14 24 -jULzsIZy-Zj
U0JJJ6qOr8qYq9VqHUqW6jq6|-47 12 15 pZSjsjBRzsRa|-57 12 18 xq46pZSjsjBR|-82 12 25 jSCSzqLagaSa
U0JJJ6qOsiq9q1lr666jJ|-96 11 22 -jgmyxmwcEC5|-258 11 34 zhDTcT75TVEM|-299 11 18 wb46cjgaogBR
U0JJJq686qKBqkqi7qHIqR6q666|-46 10 11 rjDTsc6CcTBL|-50 10 16 -q6Nqk9Pzq46|-51 10 13 gxBLoY6Cxg
U0JJJqJBqZqkrYU5I4q666q6q6|-22 11 16 tlcLgYRYfpLa|-53 11 17 gYRYzY6Ly-2B|-71 11 18 fZ8Gzh6LZT2T
U0JJJqJBsM7rYiI4q646q6q6|-22 12 21 pfQJtlcLgYRY
U0JJJqW6q8bqUq9I7qHr66q6q6|20 12 17 SIBIxVEMVSLS|-3 12 15 wpISZSLSxq6L|-12 12 22 xVEMVqBRSILI
U0JJJqWq98tIbhr6rJ|64 13 19 vgBRgR6Lzqda
U0JJJqWqLbq9KqiqIUq6JrJ|46 11 14 zq8GnXQ8y-6C|34 11 21 nXQHXPIOpZBJ|19 11 21 zY8Oy-
U0JJJqWqLqmHqibs6rJ|-17 16 21 ShdaxqaqzqQC
U0JJJqWqLqmrOqUr6rJ|-6 14 19 xqaqzqQHhbIZ|-162 14 28 zqasqjsUhQUQ
U0JJWJ6O6qKYXXq1I57qHIqJ64q6JJ6|-52 12 22 nf5Xwe01eXOX|-59 12 19 wp2GYRIRWB4B|-69 12 19 YRIRWB4BgWFV
U0JJWWB66q78K8q77qiqI5I4j646q6q6|-20 13 24 wn5Juw46zP8G
U0JJWWB66q78K8q77qiqV354q646q6j6|3 13 24 y-29iaRapa42
U0JJWj6qO8Yg77qVrI4q6Jr66|-1 12 18 y-CKpZRYPY5C|-1 12 22 pZRYvgCKPY5C|-1 12 24 vgRZgWHAWQCS
U0JJWj6qO8Yg77sIV4jWr66|-18 12 18 oY2ctlcVscVM|-24 12 18 mW2ctlcVscVM|-29 12 19 xqEMjS5EwnLa
U0JJWj6qO8Yg7qkqhI4q6Jq6j6|-5 13 19 PY2Tnf03wnCK
U0JJWj6qO8Yq77qirH5q6TqW6|-15 14 17 ZQHQwbQXvpXn
U0JJWj6qYYqB7tH5q6TqW6|-40 14 22 ogCSy-5CnXQH
U0JJWj6qYYqOqkr54q666rJ|-11 12 14 iZ2czqCKy-03|-68 12 27 jZCSvg5XZIRI|-161 12 17 xWCSiZSavg5X
U0JJWjJqOK8q7rIqHUqWq6j6|-2 11 11 xq9Hy-5C|-12 11 21 ph5CjSIAwbBJ|-25 11 20 jSIASjBJy-5C
U0JJWo66qLK8g774s5Vq6Wr66|-11 13 17 wn5Jrb46PI9I
U0JJWo66qLK8g77qiqUI4qJ6q6j6|-43 12 13 y-2Bnf8GPIBI|-53 12 26 PI9Iy-5Jzy46|-61 12 22 tl2BmW5Cy-46
U0JJWo66qLK8q77qiqVI4q646q6q6|-13 14 23 zh5Cy-46iaQZ
U0JJWo66qLYq777qVqV354q646q6j6|13 15 22 ZSISjSASiaRa
U0JJWo6qYYg77sUI4qWq6j6|-42 15 21 pZCKy-2BZQ5Q
U0JJWoJqLK8g7rIqHUqWq6j6|11 13 21 PIAIxq5Cy-46
U0JJWq666JYbKktHqJqWj|10 12 24 og2Kqi5JvpEU
U0JJWq66qLBqGK7qlqHUqRq6JJ6|-40 10 18 gaRaqa2By-42|-41 10 21 PIJIjSIKgaKS|-98 10 20 y-agngDLpZSa
U0JJWq66qLrOqkqHr61q6JW|-58 12 17 qaSaga2T
U0JJq66J6kKr7bi57qiqJ64r66|-51 13 20 YRUs_-stxo6C
U0JJq66J6kKr7qV57qiqE64Oq6J6|-43 13 23 _-stYR6CRIFV
U0JJq6J6q7Oqk7qir54qJ6r66|-7 13 20 y-6LvpEMoYQZ
U0JJq6O6q7LqT77qir54qJ6r66|-8 15 20 PIAIy-6Lvp9P
U0JJq6O6q7rK74qVr5qW6r66|-47 13 23 y-CKoY6LYRKR
U0JJq6W6kLOq3XsHUqWq6j6|29 11 16 PIKIy-DLpZ2c|-7 11 25 PW2By-42zy6C|-29 11 19 Pq2BpZSZjZKM
U0JJq6W6qIqXqBq57qiqJ66r6|-114 12 24 -qUs_-stvgFV|-122 12 20 I929xq6LrbUT|-152 12 14 sk6LxoUR-q5J
U0JJqW6qO8qT77t54qWr66|1 15 20 oY6LvgCKpZRY
U0JJqW6qO8qT7qkrI4q6Jr66|1 12 19 vg6LjS2BSBLB
U0JJqb6qYqT77t54qWr66|-17 15 22 pZCKy-6Lnf2B
U0JJqb6qYqT7qkrI4q6Jr66|-30 13 21 y-8GPY6LpZQZ
U0JJqb6qYqTKqkr54qJ6r66|-6 13 22 iZ6Ly-2ctlcV
U0JJqb6qYqk7sIhgr6j|-66 12 13 pZQZjZCSZI9I|-80 12 16 ph6LskCSqaRZ|-80 12 15 skCSph6LqaRZ
U0JJqj6qLOqksHUqWq6q6|29 15 26 zP8GPIKIy-DL
U0JJqj6qLrB7sVqW6|1 12 15 vgRK|-26 12 17 me2K-j42vgRf|-42 12 16 qiRJvg2TiaTK
U0JJqjqYBqkqirHqJrW|70 12 20 oYRYvg6Lqa2c
U0JJqjqYBuUqjqW|0 14 19 skCSzs6Lph5C|-1 14 27 phCSsk5Czs6L|-6 14 25 -jCSsk6LzsIZ
U0JJqjqYBuUrJq6|2 10 13 -jCSpZSZgPJC|-30 10 21 gPJB-j8GPgCS|-36 10 17 zP8GPW2B-j42
U0JJqjqYOuHrJq6|-1 11 22 -qKM|-14 11 20 xqKqzqCS-j2c|-24 11 26 zqIZ-jZjsj6L
U0JJqjqYrBuW|-1 16 23 vgRJsk6LzsCS
U0JJqjqYrBv6|-27 13 18 vgRJ-j2ctlcj
U0JJr66q8bqUqV7sW6rJ|19 14 20 vg5XSIBIxVEM
U0JJr6qLKsV5brj6|36 12 17 -jdazqaTy-BR
U0JJr6qLKsVBr4qJ6rJ|14 12 20 zqaTy-BRzy5J|-109 12 21 wiIXve6LoYLc|-169 12 16 xq6LqaLaogBR
U0JJr6qLbqXqVqVqj6|12 13 19 ZR5QqiICgYBJ
U0JJr6qLqTXOqIsjr6|19 12 21 -jUs_-slPzlK
U0JJr6qLqTXqir4qWOqW6|1 13 26 _-sl-klKph6L|-267 13 24 _zIZjZSZxqAI|-752 13 26 Pzs_phBJog2c
U0JJr6qLrKOgIsjr6|57 12 13 -jUMy-BJpZ2c
U0Jj6JJ66qL978XXqI5qIi4W6666rJ|-21 12 15 XPISvpSjpj46|-44 12 20 YRKRXOLawnJA|-44 12 22 XO3OwpOQYRLR
U0Jj6JJ66qLK8XM7rGq5I4q666qJj|-29 13 17 vp46bkOWnXWf
U0Jj6W666qK978q77qVqhI4q6Jq6j6|-17 13 15 phKSiaFNtl8O
U0Jj6W666qK9qX87rii4WJJr66|-37 12 23 ph46iaRAy-AK|-50 12 16 xo46phDTy-3L|-109 12 26 xW46phRHWo2G
U0Jj6W668qKqm77qIrij6TqW6|-16 16 19 YRIRvg2KnXQZ
U0Jj6WL6q7M78qKqVqVV4g6JqJj|2 14 16 vgAQsk46zs2G
U0Jj6j66q98K8qKqIqVII4W6666rJ|-24 11 17 wn46gY|-28 11 17 gYKSYRLRiaRL|-36 11 16 zP46gY8OwnOX
U0Jj6j66q98K8qKqIqVi4W6J6rJ|-8 14 22 wn46oYKSYRLR
U0Jj6j66qL978g77qVqhI4q6Jq6j6|-17 16 22 pZ46y-8GPI9I
U0Jj6j66qL978g77sIV4gWqJW6|-16 14 22 oY46y-2BYRKR
U0Jj6j66qL978q77qV5qUI4q666q6q6|4 14 20 ZQJQmeQJnf46
U0Jj6j66qL978q77qiq5II4WJ66rJ|0 13 20 ZQJQnXQCwnKS
U0Jj6j66qL978q77qiqIG54jJ6r66|-13 13 19 y-46wnQZiZ9H
U0Jj6j66qL978q77qiqVI4q646q6q6|-24 17 33 ZQJQnXQJwn46
U0Jj6j66qL978q77qiqVU5j6TqW6|-41 13 21 y-46nf3CwnKS
U0Jj6j66qL978qKqIqVII4W6666rJ|-13 13 22 wnKSgYRYzY46
U0Jj6j66qL978qKqIr5I4j646q6q6|-20 13 15 wn46meKSgYSa
U0Jj6j66qL9LqK7q5qVII4W6646q6q6|-21 17 24 gYRZxo46wnZi
U0Jj6j66qL9LqKqI5Kii4W6646q6q6|-6 16 21 YRIXeXajsj46
U0Jj6j66qL9LqXq557q5i4W6646q6q6|-23 11 21 YQJAia46zP2B|-27 11 24 wn46xoZiriSa|-43 11 22 xo46wnJAywZi
U0Jj6j66qL9qG787rii4WJJr66|-42 13 20 PI9Iph46y-2G
U0Jj6j66qLK8q97s5II4WJ66rJ|-23 12 20 nXQHgYKSYRLR
U0Jj6j66qLK8q97s5i4WW6rJ|-14 13 18 nXQJoY8OXPIS
U0Jj6j66qLK8q97sVI4q646q6q6|-25 14 21 nXQJwn8Gzh46
U0Jj6j66qLYg977sHUqWq6j6|37 15 20 jS46PIRZIj54
U0Jj6j66qLYq9KsH5qW6qJ|5 12 20 me2Tqi46-j3C
U0Jj6j66qLYq9KsHIqJJq6|18 12 21 me46nXQJwn54
U0Jj6j66qLYq9KsV5qJ66|26 14 23 vg3Czq46-j53
U0Jj6j66qLYqK4q9I7q34r66q6j6|4 12 14 y-FNfW46WIXg
U0Jj6j66qLYqXq9r45qW6qJ|18 11 12 qa46zq3Z-jXg|2 11 18 wp46meXO-j2T|-4 11 19 -jSaha3xyx46
U0Jj6j66qZLqIqIrV7W6646q6q6|-3 11 15 xf46sj2TzY3C|-6 11 21 sj46xf3CXP8O|-36 11 21 zP2BPB3BxjJX
U0Jj6j66qZLqIqLXii4W6646q6q6|-3 13 17 eXajsj46xf3C
U0Jj6j69qLYgKTq1qUr66q666J|-1 10 13 ULCLZQLgng3C|-41 10 27 ZW46-jFNUdIO|-50 10 20 -j46ZWFNULCL
U0Jj6j69qLYq777qiqVH5q46JWq6|-63 12 17 zs46y-2Kxq3A|-76 12 23 tlFNzs2Ky-3B|-85 12 16 nfRaha3OzsLa
U0Jj6j69qLYqXqI7qiH5j66GqW6|-62 13 19 wU2Ty-46xqLB
U0Jj6j6Zl7L7kqgIqH5HqJ6q6j6|-15 12 15 gR2ctlcjRLEL
U0Jj6j6Zl7L7sIq44r66q6q6|-14 11 14 zq8Gy-9PgRLa|-21 11 14 zY46y-3AYq2K|-23 11 16 wi2KrjJRaRLR
U0Jj6j6ZlY7k7qVqhU5jgWj6|-32 12 18 YRLRy-RAph9H|-52 12 19 y-RZgWLBph01|-52 12 20 gRLRYR3Ry-2T
U0Jj6j6ZlY7k7sIV4gTqJW6|-16 12 15 jS2BpZQZiZ3O
U0Jj6j6ZlY7q7qV5qUUq666q6q6|-27 12 19 tl46wi3H
U0Jj6j6ZlY7ri7qiH5j66GqW6|-34 13 14 y-46zy54jSIS
U0Jj6j86qK7Lq9KqGIqH5HqJ6q6j6|-19 12 19 mW46wiQXy-54
U0Jj6j86qK9LqKqV57qHIqJ46q6q6|-40 12 19 zq46y-54rj3C|-49 12 25 YRIRzq46y-54|-54 12 26 xf46YRIRgRLR
U0Jj6j88qK9qkqV57qHIqJ46q6q6|-28 14 17 YRIRrjCTgR3d
U0Jj6j88qZqkqi7qHIqJ46q6q6|-46 12 18 rjCTgR3dyqTk|-63 12 25 xfBLrjajpj2T|-137 12 19 pf8GmWFVWOVd
U0Jj6j8ZqY7T77sIV4gWqJW6|-17 13 17 y-46Pq3AoYCS
U0Jj6jLMlKKkrIqH5Vq66GWj|-22 14 16 -q46tdFNwiIZ
U0Jj6jLMlkT7KqiqH5HqJ6q6j6|12 12 20 tdFNPYBJdV2c
U0Jj6jmlY7T7rIqHUqWq6j6|-11 14 20 y-IZaSLVph46
U0Jj6jmlY7kqiqVV4j6JrJ|-44 13 23 wn46zqBRYR3R
U0Jj6jmlY7kqiqhI4q6Jq6q6|-28 13 20 pZQZiZBRYRLR|-30 13 19 zqBRpZRYZRIO|-36 13 18 xf9Hzq29y-46
U0Jj6jmlY7kqiqhU5jjWq6|-37 14 18 zsBRy-RYxW46
U0Jj6jmlY7kqiqhijgWj|-14 16 17 ph46wi9Htd29
U0Jj6jmlY7ri4qUqj6qJq6|-7 12 19 ZoBJqa2KzqLB|-9 12 19 sk3Hqi46|-22 12 16 ZIBIx343qa2K
U0Jj6jmlY7s45qHr66q6q6|-19 13 19 ZfBJzq2Ky-46
U0Jj6jmlY7sIq4rJ6rJ|-18 12 21 vgBJzq8Gwi46
U0Jj6q6669l7L7qK7q5qh55Ij66GWj|14 13 23 -q2Ky-46gR3B
U0Jj6q666q87Lq9K7q5qh5Vj6TWj|21 13 14 qi46-qQHuvIC
U0Jj6q666q8Yq9775r5q5ij6J6|48 12 20 vgEMTMFMzs46|47 12 18 zsFVvg3JcUL6|40 12 23 wUFNUdNVvg
U0Jj6q666q8Yq97tH5q6Wqj|71 12 18 zs46y-FNnf2K
U0Jj6q66Mlkq87q5qVij36JqJ|-44 11 18 td46dV54VNE5|-45 11 19 -j46XPIOnSES|-63 11 22 vg46gR3Ruw
U0Jj6q66WY7LKq7qIqiU5j6TWj6|-38 14 15 jp2Kqa8OmW3B
U0Jj6q66WmL8q7rkVq5W4gJ6|-30 14 18 tJ3Jqi2B-j42
U0Jj6q66q987LqXq53IiHUW6Wq6j6|-19 13 18 phIZtlAIwiJR
U0Jj6q66q9KLqXq5385iH5HW6J6q6j6|-29 10 15 tlAIy-8OuvOX|-30 10 14 jZHZwp2cxw46|-38 10 13 gW2cWH8HogZj
U0Jj6q66qL7LgXq9VqHUqWq6j6|16 12 14 gRLRaR8GPW9P
U0Jj6q66qL7Lq9KqGIqHUqWq6j6|-14 13 16 tl46phIOYf8G
U0Jj6q66qL7Lq9KqIIqHqjGq6j|-28 14 20 ph46tlIZ-jAI
U0Jj6q66qL7LqXqIqiij6TWj|-16 12 16 qaICnf46xoFN
U0Jj6q66qL9qGXsIUjWq6j6|0 13 18 pZSZy-46gZ3L
U0Jj6q66qL9qGrKqVUjJ6q6j6|-3 12 16 y-46gZFNtl3L|-3 12 19 gZ46y-2cog3L|-22 12 20 xq3CqC4CgZIX
U0Jj6q66qL9ql7q5qVij66J|-31 13 15 wn3CvgRgng8O
U0Jj6q66qLYq977qiqVHqH6q6q6|-48 15 27 zq46y-8OaR3R
U0Jj6q66qLYq97q1q3qhqJqW6W|-61 13 23 qi2BzP3Cy-42
U0Jj6q66qLYq97q1rIUq66qjW|-75 12 19 wb2BqiIZWxZj
U0Jj6q66qLYq97sV1Hq66qjW|-50 15 21 wU2KjZ46qiIZ
U0Jj6q66qLYq9KqI7qiH5j6TqW6|-72 13 19 y-46wUFNUL3L|-72 13 18 wUFNUL3LvpQC|-77 13 23 me8OwUFNUL3L
U0Jj6q66qLYqK7q9VqH5qg6q66|-40 15 22 aRLR-j46zqRg
U0Jj6q66qLqm77qiLq5HqH3q6j6|18 14 21 y-46aR3RpaQC
U0Jj6q66qLqm7q1l3q5Uq66qW6W|-88 12 15 qiEUbkFVvpap|-163 12 18 bk3Cvp2BWfap|-302 12 27 jZ2BWoIZgZQZ
U0Jj6q66qLqm87riVHWJ6rW|-9 14 17 qiQHnXDLwn2K
U0Jj6q66qLqm87sH5Hq66qJq6|-38 12 18 wpRgngDTqa46
U0Jj6q66qLr87q9VqVHq666rJ|-69 13 14 wpXpxpRCpgCM
U0Jj6q66qLr87q9r45qg6q66|-54 12 20 sk46zsRgngXO|-55 12 21 -j46zqRgpgXg|-61 12 18 zqRgngXJqj46
U0Jj6q66qLr87qiqVHq696qJj|-70 13 19 xpRCtlCMvg2K
U0Jj6q66qLrKqi8qIHq616qJ6W|-9 12 16 jSISpbShzh3h
U0Jj6q66qZLqKt54qJ6q6q6|-45 12 18 oYRYzY2Twp3C|-49 12 24 wp2KpgLagE76|-55 12 18 nf3Czq2Kwn42
U0Jj6q66r8q958sR5qJ66qW|-10 12 17 hPLBvg46-j9H|-29 12 20 hoQHzq3R-j46|-115 12 18 hf3RfRLRme2T
U0Jj6q68qL7qZKhir4qWq6q6|-3 13 19 og8GWQJQzqDT|-4 13 21 zY46phQHmeFN|-13 13 18 me8OWQJQzY3J
U0Jj6q68qLrKqiqVHq616qJ6W|-78 11 14 pgCMvp2csk3L|-85 11 16 tl2Kvg3BnX8G|-100 11 17 zq2cy-CMsk3J
U0Jj6q696q8r877sI54q663r66|-26 12 18 y-46iaRLvp67
U0Jj6q69q88rKqiiVHWJ66rJ|-17 15 18 zqEUtlFVvgUc
U0Jj6q69qLYqK7sVH5q6TqW6|-68 13 16 y-2KwU8Ovp
U0Jj6q69qLqTL7RrUrJq6JJ|-92 11 18 ph46-qRLVjIZ|-92 11 16 -q46phRLVjIZ|-93 11 18 VSRXPI9Iyx46
U0Jj6q69qLr87riVHWJ6rW|-23 14 24 qaRHzq2KwiDT
U0Jj6q69qLr87sH5Hq66qJq6|-14 12 16 qaRLtl46zq8G
U0Jj6q69qLr87sHIqEJq6J|-35 13 18 me46zY2Kph3B
U0Jj6q69qLr87sV54q666rJ|-30 13 16 zq2Ky-3JiaRX
U0Jj6q69qLr87sVH5j6Wqj|-28 13 20 vg2KzsDLy-3B
U0Jj6q86qZ78qKsIV4gWqJj|-11 14 21 pZAQzh46vp3A
U0Jj6q86r8q95qer5qJ66qW|-11 15 24 Zh46-jBHvgHR
U0Jj6q86r8qKqM55qUqj66q6|-35 14 20 xqXCqoRYzYBH
U0Jj6q86r8qKqM55rHq666rJ|-15 12 15 wpXpvp46zqRY|-64 12 22 vg46zqRYqY54|-98 12 28 jp46zqAQy-QZ
U0Jj6q89r8qKqV5qUqj61q6J|-19 12 18 -j46qoAQwiRY|-20 12 18 qoRYzYBHYf46|-36 12 19 YR46-jBHqxHR
U0Jj6qJ6q8Yq9K5r5hrJJW|109 13 17 cU46UL3LgaLT
U0Jj6qJ6q8Yq9K7q5qh5Vj6WW|17 12 16 zs46qiQH-qIC
U0Jj6qJ6q8Yq9K7q5r5Vj6TqW|6 12 18 vgBJqi46-q34
U0Jj6qJ6q8YqX7m55qUIqJ66q6|11 11 21 -qSZiZ46meXg|-27 11 26 zqBJ-jXgngSa|-30 11 17 ZSXgngISweBJ
U0Jj6qJlq8q9KqiqHUqWq6q6|195 16 24 jSBJSj46zG9G
U0Jj6qJq98YqXq5ViHUW6Wq6q6|-22 15 22 zYBJphIZtlAI
U0Jj6qJq98YqXqGIiHUWjq6j6|23 13 18 phBJtl2KYKDK
U0Jj6qJq98YqXqiiH5HWW6q6q6|22 15 16 zqBJgW46y-FN
U0Jj6qJq98rKq5VLIH5HW6J6q6q6|-72 13 15 hZIZgRZKRH8H
U0Jj6qJq98rKq5ViH584W6J6q66j|-251 16 27 riHigRiNzq46
U0Jj6qJq9rXq5L5LIHUW6J6q6q6|-74 13 23 gRZIRH8HXPIC|-81 13 18 tlZjxjcLgW3C|-249 13 24 wiZjxjciriAI
U0Jj6qJqLYgXq9VqHrJq6j|-12 14 17 -j46y-XgpgLa
U0Jj6qJqLYq9HqisjrJ|68 12 22 SIBIrj46phLV
U0Jj6qJqLYq9KGqIqVqj6qJ|-50 13 21 -jFNUiQiriBR
U0Jj6qJqLYq9KqIIqHqjJq6|-29 15 21 zq8O-jBJph2c
U0Jj6qJqLYq9KqIIqVqW66|-27 14 20 vgBJzq8OtlIZ|-29 14 19 zqBJvg8O-j2c|-32 14 16 tlBJzqFN-jLF
U0Jj6qJqLYq9KqiqHUqWq6q6|7 14 25 jSISpZQJZSJS
U0Jj6qJqLYqXq9V5q4rJ6j|-46 13 22 bSIS-j3CpZSM
U0Jj6qJqLYqXq9VqH5qj6q6|-51 16 21 wpBRaRLR-jRg
U0Jj6qJqLYqXqiiIqJW6q6|16 13 21 rjBRaRLRgYRC
U0Jj6qJqLYqXqiiM5HWW6q6q6|-32 13 22 ngBRjp2KeW3B|-777 13 23 yqgOnXOHqy8O|-778 13 17 jpgOoYBJnXOH
U0Jj6qJqLYqXqiiMUWjq6q6|-47 14 21 pgLajSISxZ46
U0Jj6qJqLq9h7q5ViVHW6J66j6j|-210 13 29 scICcUNUjUCR|-240 13 20 oYBJzqICy-46|-249 13 18 zqBJy-46oYIC
U0Jj6qJqLqmKGqLqVVq66Jj|-219 14 21 ha3UvgBJ-jUL
U0Jj6qJqLr47q9Yr4qWq6q6|28 15 23 xqaLRXIXqS3C
U0Jj6qJqLr87q9Vr4qWq6q6|-14 13 22 aRSaRIajxjBI|-113 13 17 meXpjpRbpjbK|-143 13 28 ogRCgXBRphRa
U0Jj6qJqLrKq5ViH594W6J66j6j|-209 14 21 gRiNscICcUNU
U0Jj6qJqLrKqliIUWW6q6q6|-34 12 18 jSISxZ3CZaBR|-140 12 19 zhaLy-46zyBJ|-159 12 19 jpaUnX46zhUK
U0Jj6qJr8q9LqiqHrJq6q6|-2 12 16 pZQJZSJSzhBR|-398 12 15 zPQZgqZHpZSM|-458 12 24 gWQCpZSMaSL6
U0Jj6qJr8qXq8VqHqJjq6|668 13 21 zqBRphRagaLa|645 13 18 phBRwp2czqRZ|631 13 25 -jBRph2cwpcj
U0Jj6qJr8qYq9VqHrJ6j|-57 14 22 -j3CpZSjsjBR
U0Jj6qJsiq9r8r666j|-57 13 27 xZAQZhgmwpXp
U0Jj6qJslq9I8qHr666j|-91 13 14 ZSagxc3C-jgm
U0Jj6qLMlkqKqGIqHUqWq6j6|11 13 17 mWIZph46y-AI
U0Jj6qMqLYqH7qir4qWq6q6|21 12 20 phBJoY46zqLR
U0JjW6666kK97qK7qVqVV4j6Jr66|-7 13 19 wnDLxq6CphKS|-13 13 22 ph6Cwn46xoDL|-21 13 23 vg6Cph46xq54
U0JjW6666kK97qK7qVqhI4q6Jq6j6|-34 12 18 ph6Cwp01xoKS
U0JjW6J6kK9qkqV57qiqJ64r66|-18 13 23 vg3UxW2BYQJC
U0JjWJ66kL97q377qVqhI4q6Jq6j6|-25 13 15 YRGPRI9Iga6L
U0Jjj666qKqm77tIq6TqW6|-26 17 23 oY6Cvg2Ky-46
U0Jjj6mkkuiq6Wqj|-48 12 14 zsFVoYVdvgdk|-54 12 20 oY3OwpOHvgHn|-61 12 22 ogFVzsVdxW6L
U0Jjq666qL97q377qVrI4q6Jr66|-24 14 24 YRKRpZQZiZ8G
U0Jjq666qL97q377sIV4jWr66|-25 13 24 wnDLoY8GYRGP
U0Jjq666qL9qG777s5Vq3WqJW|-45 11 18 rb3dskdNbSJA|-109 11 23 -j3AiaRZmW6C|-114 11 23 PI9I-j3Cxq6L
U0Jjq666qLqmKsHqjqW|31 13 18 qi6Lme2KnXQC
U0Jjq666qLrKqI7q9VH5J666Wjj|-74 13 17 ve6Lzs46y-01|-116 13 20 ue8Ozs6Ly-46|-861 13 16 jpeXzs8Oy-FV
U0Jjq669qLqk77sVH5q6TqW6|-47 15 18 y-6Lqa46vgRZ
U0Jjq669qLrKqI7qiH5j66Jqj|-58 12 18 zs6LwU2Ty-46
U0Jjq66Zl7XkrIqHiqJGWj|-7 14 13 -qCSph6Cy-IZ
U0Jjq66Zlkri7qiH5j66Jqj|-30 13 23 zs6Ly-46zy54
U0Jjq686qK9qkqV57qiqJ46rJ|-35 12 25 YRIRvg6Crjaj
U0Jjq6JM6Yk7G7KqiqH5HqJ6q6j6|-8 11 19 PYBJgR6CRCIC|-8 11 20 mW6CPYBJwi01|-8 11 15 wiBJPY6CmW01
U0Jjq6JMlKKkqiqhijgWj|-13 11 24 qi6C-qBRYRKR|-28 11 20 ph6Cqa46-qBJ|-30 11 15 qaBJph8G-q9P
U0Jjq6JMlKKkrIqHiqJGWj|-34 13 21 ph6CwiBRaRCR
U0Jjq6JMlkT7KqiqHUqWq6j6|10 12 16 phFNmW6CPYBJ
U0Jjq6JqLqmqk47qiqjrJ|-9 13 20 ZIBIvg3dtl6L
U0Jjq6mlkkqiqhijjW|-21 13 24 zsCKqi6C-jBR
U0Jjq6mlkkrIqHUqWq6q6|-24 13 18 zPIZph6LPYCK
U0Jjq6mlkkrIqHiqJJW|-23 13 20 zsBJ-q01mWCK
U0Jjq6mlks45sW6rJ|-18 14 27 Zf6Lvg46zq8O
U0Jjq6mlks4rVq6Wqj|-38 14 15 ZI9Izs01y-1n
U0Jjq6mqkT7r85qHUqWq6j6|-23 11 15 mW8GPYBJtlCK|-24 11 13 jZQZgq8GPW9P|-36 11 17 PYCKph6CjZQZ
U0JjqJ669l7XqK7q5qh5Vj6TWj|27 13 15 uv8O-j6LmeIC
U0JjqJ669l7XqK7q5qhIIjJGWj|37 12 14 -q6L
U0JjqJ66q8qm775s5Uq6JrJ|41 10 17 pZSZgZQXvg2T|28 10 21 zP6CpZSZTLEL|-26 10 21 nXQJXPICpZSa
U0JjqJ6Ml7XqKqIqh5Vj6WW|11 13 16 uv8Ozs6Cme46
U0JjqJ6Ml7XqKqIqhijgWj|18 15 18 uv8O-j6Cme46
U0JjqJ6qL7qZKqiqHUqWq6q6|-5 13 19 gW6CzYCMog8G
U0JjqJ6qLqm77qiqVHqJ6rJ|-14 14 20 aR3RvgR3sk2c
U0JjqJ6qLqm7q1s4qJqjW|-34 13 14 wU6Cvg2BywDL
U0JjqJ6qLqm7seHqJqjW|-39 14 16 wU6LvgRZgaQX
U0JjqJ6qZqk8siqU6q6|-41 12 18 oY6L-jSjpj2K|-51 12 18 nf2Twn3Luv42|-55 12 19 -jSjpj6Lnf3C
U0JjqJ6sM78sIqj4qJ|-40 15 25 -jScqi3CpfQJ
U0JjqJ6sM7rYiUq64qJq6|-17 15 16 qi3CpfQJtlcL
U0JjqJ6sM7sVVq666rJ|-19 12 22 zh3Cxq2Bwi42|-22 12 18 veAIzh3ChqCL|-26 12 17 mW2Tzq6Cy-46
U0JjqJ9qLr77sIijgqW|-69 12 19 pZSa-lDTy-6L|-82 12 21 ph8O-j6LwU46|-83 12 14 mWFNWO
U0JjqJ9qLr77sVH5q6Wqj|-64 14 16 zs2Ky-6LjUKc
U0JjqJZl7Xri5qUqj6qJ|33 12 22 ZREgngIO-j9H|29 12 16 -j8GqiCSZRIC|8 12 18 qiDT-jCSZRIC
U0JjqL6qZqkqi7qiqU6rJ|-41 14 25 oYAIvg6Lxf46
U0JjqW69lkqK7q5qhijgWj|14 14 21 phBJnf6LwnIC
U0JjqW6q8qmK5shqWrJ|33 13 22 ogBRzP6CpZSZ
U0JjqW6q8qmK7q5r5Vj6W|10 13 17 vg6Lzs46qi8G
U0JjqWMlkqKqGIqHrJq6j|7 12 17 mW6LphBJ-j46|-4 12 19 -q6Ly-46phIC|-5 12 19 phIO-qOYhYBJ
U0JjqWMlkqKqiqHUqWq6q6|0 11 5 zYIOYqOI|-24 11 17 gR6CoYBJph46|-32 11 18 zq6Cy-BRaRCR
U0JjqWqLqmIuW|109 13 23 -jDLqiQHSL6L
U0JjqWqLqmKqiqHrJq6|0 14 22 -jBJgW6CzYCM
U0JjqWqLqmKqir4qWrJ|8 14 17 vgQHzY6LphBJ
U0JjqWsMLqisW6|-43 10 17 vg6LzqBRaR46|-58 10 17 rbBRxR3RaRSc|-66 10 16 tl6Lvg46-j54
U0Jq6J6J6kKYqKqV57qHIqJ66q6j|-36 14 17 xW2BWo5C-q01
U0Jq6J6J6kKYqKqV57qiqJ64r66|-49 13 17 xW2BtlFVvgVd
U0Jq6J6J6qKYXXqV57qHIqJ64q6j6|-63 14 26 xW3Bnf5Xwe01
U0Jq6JJ66qLK8X357sVIqJ66r6|-16 15 18 nX2BmWOXPIBI
U0Jq6JJ66qLK8XI7rGq5Uq66qWj|-29 14 24 qi5QzP46y-LV
U0Jq6JJ66qLYX3577sIIqJ66r6|-7 13 17 nX5C-q46y-3A|-9 13 20 -j3AnX5Cwn46|-82 13 19 gY5QYR3RxRLR
U0Jq6JJ6Jq8XXI7r83q5I4q666qJj|-59 10 17 bkCSzq2K|-62 10 18 zqCSbkFV|-69 10 18 vpCSbkaQzq2K
U0Jq6JJ6WlkKL7rGq5Uq14qJ66W|-26 11 20 qaRapa2TjpQa|-75 11 23 ux2TqaRapa32|-94 11 23 pfQKqiKbibOW
U0Jq6JJ6q7LYq77sIV4gWqJj|-17 14 20 pZ2czqCKy-QZ
U0Jq6JJ6q7LYqKqkqIV4gJ6qJj|-7 12 18 jZIZxZCKzq5J
U0Jq6JJ6q7q8qKqlqIVq3J6qJj|-14 12 15 xZCKvp5Jpj46|-27 12 19 iZEMzh2cxp02|-53 12 20 nZ3AxhCShgA3
U0Jq6JJ6qYYXI7sVIqJ66|-13 14 15 zPCS-j3AnX5C
U0Jq6JJ6qYYXI7sVUq66rW|-27 13 20 qiCKgY5Qzq46
U0Jq6JJ6qYqKI7r83q5Uq66qWj|-43 14 27 qiDLzPCSbSLS
U0Jq6JJ6qYqKL7rGq5Uq64qJ6j|-25 12 16 xoEMqa5EbiQa
U0Jq6JJ86kKYq57qi7q14IqJ66q6J|-36 11 12 gWFVwpVd-q01|-56 11 14 rj5CjaLagaRa|-77 11 20 fo9HnXGOXP29
U0Jq6JW6kLr75siqW6r6|-16 11 16 vg2K-j3BgqKc|-61 11 17 -qISy-3Jvg2K|-61 11 16 -j2ctlcjxjIS
U0Jq6JW8kLqTK5siqW6r6|-16 13 18 PICIvg2K-j5C
U0Jq6JY6r8XX7q5qVij3WqJ|-111 12 15 pZSaXO0OvpBH|-120 12 17 XP5JoY46YRLR|-128 12 16 XO5J-j46ph0O
U0Jq6JjkLYqXqiqHUqWq6q6|11 13 19 pZSZjZ5XZI9I
U0Jq6W666q78K8q77qiqV354q666r66|-21 14 25 y-5Cvp29xq46|-21 14 19 vp5Cy-29xq46|-22 14 20 xq29y-5Cvp46
U0Jq6W666q78K8q77qiqVI4q646q6q6|2 14 19 zP2By-5Cnf46
U0Jq6W666qKYqK7qIrIqJ66rJ|-23 16 25 YRIRzP2BPB3B
U0Jq6W666qKYqK7tIq6TqW6|-24 13 19 oY5Xvg01y-46
U0Jq6W666r8qK7siqJ66rJ|-33 12 16 zP2BPB3By-5Q|-49 12 23 vg5CzP2BPB3B|-68 12 20 zq5JqP45y-FV
U0Jq6W6Jq78K8q7r5qVI4q666rJ|-12 13 21 zhBRvp29y-5C
U0Jq6WJ6qKYqXeKrijjq6J|-4 15 24 WI2BIY5Jph46
U0Jq6WJq7XLsI5sW6r6|55 12 15 vgCKxh5C-q46|54 12 21 xhEMvg5Ewi01|45 12 19 xq29vgCK-j5C
U0Jq6j666q8YqX7q57qiH5j66GqW6|-17 15 15 y-5Cvp46zyLB
U0Jq6j66WYYKq7qI7qiH5j66GqW6|-62 12 20 y-5JnXIXzy2c|-91 12 21 me8Oy-5Jvp46|-109 12 20 vp5Jy-46jdJC
U0Jq6j66qLK8g77qVrI4q6Jr66|-16 12 16 y-2BPIBIjS5J|-20 12 14 vg2BYRKRy-8G|-21 12 16 pZ2By-8GPIBI
U0Jq6j66qLK8g77sIV4jWr66|-26 13 20 wn5Jy-46oY2B
U0Jq6j66qLK8q77qV5r54q666rJ|-8 14 22 meRYzY8GYm9P
U0Jq6j66qLK8q77qiGq5Uq66qWj|-22 16 21 qiLVbk3HxfVk
U0Jq6j66qLK8q77qiqIV4jJ6rJ|-10 15 16 zh5Jwn46y-3C
U0Jq6j66qLK8q77qiqVI4q666rJ|-17 16 23 vp5JZQJQnXQJ
U0Jq6j66qLK8q77qiqVU5j6Wqj|-48 13 19 zs5Cy-46zyFN
U0Jq6j66qLK8q77qiqVUq64qJq6|-19 15 24 qi5JZQJQnXQJ
U0Jq6j66qLK8q77qir54qJ3r66|-2 14 16 y-8GnfQZjZIZ
U0Jq6j66qLK8q77qirH5q6TqW6|-8 13 18 y-5CoYRYZQ3x
U0Jq6j66qLK8qKqV4r5qJ66rJ|-18 13 14 zq5Jy-IZiZRY
U0Jq6j66qLK8qKqiGqhq66qWj|-21 13 17 meLavg5Ctl2B
U0Jq6j66qLKqK7liGq5I4q666qJj|-27 12 16 bkVktk2Bvp3H|-30 12 18 bSDLSk2Bvp3H|-59 12 20 skDLtd5Czq46
U0Jq6j66qLYgKqeqUr66q6JJ|14 15 24 wU5CULCLZQ3H
U0Jq6j66qLYgKqkr54q666r66|-23 12 15 iZ5Xwp3Cxq46
U0Jq6j66qLYq577sIUq66rW|7 13 20 nX9HXPSaPIaj
U0Jq6j66qLYq777qiqVHqH6q6q6|-71 15 23 sk5Czs2Ky-RZ
U0Jq6j66qLYq77qiqUUq66qJq6|-22 15 26 wU2cxWcjqjQY
U0Jq6j66qLYq77qir54q666rJ|-10 14 20 zP3HvgQYy-5X
U0Jq6j66qLYqK7qI4r5qJ66rJ|-28 16 25 ZI9IYRIRzP2B
U0Jq6j66qLYqK7qUrVq6TqW6|-28 15 21 ZI9IoY01y-5C
U0Jq6j66qLYqKTq1qUqj6qJ66|-82 11 16 ULIZL3Zoyxou|-257 11 21 ZdRZyw3OULEL|-316 11 25 ZWRZux2BxZIZ
U0Jq6j66qLYqKTq7qUUq66qJ6j|-18 13 27 jZ3HULELqiHn|-101 13 22 UL3LgRL3qaZi|-341 13 22 gv3OvpLaUb5C
U0Jq6j66qLYqKqkqUI4q666q6q6|-21 12 21 iZFNwb5Xzq46
U0Jq6j66qLYqXqI7qiH5j66Jqj|-61 12 15 me8OwU3HULHn
U0Jq6j66qLYqXsHqjqW|18 16 19 ph5Xqa3Z-jXg
U0Jq6j66qLYqXsHrJq6|17 12 17 zY8Gph9PYfIZ
U0Jq6j66qLYqXsVqW6|6 14 19 me5Cqi46zqSa
U0Jq6j66qLYqXsiqJJ|19 13 24 vg5Qph46-j3C
U0Jq6j66qLqk87riH554WJ66q6q6|-17 14 19 zq5ChZSZiZ46|-18 14 15 wp2Kzq5CuwDT|-24 14 21 hZSZiZQZjZRg
U0Jq6j66qLqk87rii4WJJrJ|-43 12 22 zP5JPI9Iph3O
U0Jq6j66qLqkKq8r4554q666q6q6|-32 12 17 meXRxWRHWo2K
U0Jq6j66r8iXq857qiHW666rW|7 11 22 sk5QzsSahaLa|-4 11 26 jS5Qsk3CrbLc|-10 11 20 vp2TjS3CrbLc
U0Jq6j68qLKq377qVrI4q6Jr66|-25 13 24 YRKRy-8GPqCT
U0Jq6j68qLKq377sIV4jWr66|-33 16 24 y-8GPICIpZQZ
U0Jq6j68qLqT77t54q6Jr66|-37 13 28 pZQYjS8GSICI
U0Jq6j68qLqTKqX5r54q666r66|-38 11 21 y-8GPICInf9P|-41 11 21 ia8GPICIaR3R|-44 11 19 jS8GSICIPI9I
U0Jq6j6Wl7L7kqgIqHUqWq6j6|-10 15 17 pZQZjZ5Ey-46
U0Jq6j6WlY7T77qVrI4q6Jr66|-32 13 27 YRLRy-5EpZQZ
U0Jq6j6WlY7k7qV5qUUq66qJq6|-20 13 24 YRLRZQRgx3I3
U0Jq6j6WlY7k7siH5q6TqW6|-38 13 21 y-5EoYRZqi46
U0Jq6j6WlY7q7qV4r5qJ66rJ|-21 14 20 YRIZxZ3RvgRZ
U0Jq6j6WlY7q7qV5qUqj66q6|-27 17 29 YRLRzYRHYP5E
U0Jq6j6WlY7ri7qiH5j66Jqj|-43 12 15 zs5Ey-46zy54|-48 12 20 me8Ozs5Ey-2T|-58 12 22 ve5Ezs46y-54
U0Jq6j6Wlkk8qiqUUq66qJq6|-23 12 20 ZQRgx3I3ng5E|-32 12 28 qaRgng5Ewi2c|-32 12 19 qiQZiZ5EzYRH
U0Jq6j6qLlq75r7qHr64q6q6|-82 12 16 qkHRkaRgx343|-97 12 21 qbCSRK3xgxDK|-130 12 17 tlHRscFNzsCK
U0Jq6j6qYYg77t54qWr66|-22 14 22 nf3HoY8GPIHI
U0Jq6j6qYYg7qi7r54q6Jr66|23 12 17 ph2BiZIZjZQZ
U0Jq6j6qYYq57sUr6qJ|-74 14 23 -jRZgvCSqi5Q
U0Jq6j6qYYq57tHqJrW|16 13 21 meCKnX8OXPIC
U0Jq6j6qYYq77qVqhUq6qWq6|-22 13 18 YRLRqi8GzqCS|-44 13 20 gRLRYR3RphEM|-61 13 24 pZQZjZCSZI9I
U0Jq6j6qYYq77qVrI4q6JrJ|-22 13 18 YRLRzYEMxfIO
U0Jq6j6qYYq77qiGqVqW6qJ|-35 13 15 -j3Hvg2cZQHQ
U0Jq6j6qYYq77qiqUIqW6q6|-48 13 19 zP3A-j2ctlcV
U0Jq6j6qYYq77qiqVIqJ66|-12 13 26 ZQ8OzPCSnX5C
U0Jq6j6qYYq77qir54qJ6rJ|-20 13 15 zP2cy-CKoYQZ
U0Jq6j6qYYq77qir5qW3r6|-23 15 18 -j2Ty-CKvpQY
U0Jq6j6qYYq77qirH5q6Wqj|-38 16 20 zsQZjZCSZI9I
U0Jq6j6qYYq77r5qHUqWq6q6|13 13 17 aRLRzP2cPI9I
U0Jq6j6qYYq77s5i4WjrJ|-40 11 14 pZ2czqCKZQ5Q|-44 11 16 zP2ctlcVphCK|-84 11 21 nXQXeXIXzP2B
U0Jq6j6qYYq77sIV4jWrJ|-17 14 18 zP3HoY2Ty-CK
U0Jq6j6qYYq77siH5q6Wqj|-51 13 15 zsCSy-2KqaRZ|-64 13 24 wUFNULCLzs2K|-72 13 20 veCSzs5Cy-46
U0Jq6j6qYYq77tH5qgqW6|-36 16 26 pZQZjZCSZI9I
U0Jq6j6qYYqKqV5sW66|-36 15 24 YRLR-j2czqCK
U0Jq6j6qYYqKqV7r54q666rJ|-13 15 21 YR3RiZ2czqCK
U0Jq6j6qYYqKqirHq66rW|-17 13 20 qi2TzhThxhCK
U0Jq6j6qYYqKqkr54qH6q6q6|-18 16 26 iZ2TogFNjSIS
U0Jq6j6qYYqKqkrH5q6TqW6|-27 16 24 jZCSZI9IoY01
U0Jq6j6qYYs57q3VHW666qWj|-56 14 18 skEMzs5Evp46
U0Jq6j6qYYs57qiHq666rJ|-73 12 18 skLBzsCSy-5C
U0Jq6j6qYqk8t54q6JrJ|-15 11 14 pZQZjZ2BzPEM|-40 11 20 vgEMxfRXzYXh|-41 11 17 zYEMvgRHYP5E
U0Jq6j6qYr8qisW66|-38 13 20 vgEM-j2KzP5E|-40 13 19 -j2cvgCKzP5X|-59 13 18 zqEMqj5E-q2K
U0Jq6j86qK7LqXqV5qHUqJ6q6q6|22 14 18 zh5Cy-46zySZ|20 14 23 mW5CzY46y-SZ|19 14 16 tl5Czh46y-54
U0Jq6j86qk8q77qiqVI4q666rJ|-22 14 19 gYQZiZ9HYRLR
U0Jq6j8qYsi7qiH5j66Jqj|-67 13 26 me8OvpCSzs5C|-69 13 22 zsCSvp5Cme8O|-71 13 20 vp8OzsCSy-5C
U0Jq6j8rLg77t54qWr66|-35 12 15 y-8GPqCSpZSa
U0Jq6j8rLq75r7qHr66q6|-72 13 17 -qBHqkLRkaCK
U0Jq6jJqLK8q7r5qVUq66rW|-18 15 22 qiBRvp5JZQJQ
U0Jq6jJqLK8q7rIqHUqWq6q6|9 12 18 zPIZaSL6Pq9H
U0Jq6jJqLYq7Kt45qgqW6|-51 14 21 phBRy-5Cqa46
U0Jq6jLqLqkKqIqh5qW6qJ|2 13 15 gR01sk9Pnf29|-2 13 17 wU01nfFNUpBR|-11 13 19 wpBRqaRYhYIZ
U0Jq6jjlY7kqiqhUq6qWq6|-25 16 25 qi5EpZQZiZBR
U0Jq6jjlY7kqiqhijjW|-15 15 18 zs5E-l46lbCK
U0Jq6jjlY7kqirI4q6JrJ|-28 14 27 pZQZiZBRYRLR
U0Jq6jjlY7kqirU5jjqj|-16 15 17 zsBRYRLRpZQZ
U0Jq6jjlY7ri7qUUq66qJq6|-11 14 21 jZ5EZoBJqaLB
U0Jq6jjlY7ri7r54q666rJ|-23 12 14 iZBRtl5Evg46|-42 12 17 jZ5EvgBRYRLR|-89 12 23 zqZiwiLcip5E
U0Jq6jqlYq7qiqhqjqW|-34 15 28 qiBRYRLR-j2T
U0Jq6jqlYq7qirIqJJ|-22 16 19 -jEMpZQZiZBR
U0Jq6jqlYq7qirUq6rj|-24 17 29 qiEMvg5EpZQZ
U0Jq6jqlYq7rIqHrJq6|-23 13 31 -jEMzP5Ey-46
U0Jq6jqlYq7rIqVqj6|-36 13 15 rbCSbSIS-jSj
U0Jq6jqlYq7sIijj|-37 12 21 pZQZiZBRtl2T
U0Jq6jqlYq7shUrjq6|-2 12 20 qaEMpZQZjZ5E
U0Jq6jqlYq7tI4qWrJ|-19 16 23 pZBRoYQZYR3R
U0Jq6jqlYq7tU5qjqj|-43 13 16 zsCSqaLajSIS
U0Jq6jqlYrRtWqj|-55 12 20 oYCSqi5Q|-75 12 15 qaCS-j5QzhBJ|-86 12 19 -jBRjS3A
U0Jq6jqlYs57rHq66rW|-21 13 18 jZ3HqiCSZP5X|-124 13 24 qiZiwiLciw3H|-151 13 19 meCSqiZiwiBR
U0Jq6jqlYsHsjrW|-22 14 21 oYBRZI9IYRIR
U0Jq6jqlqkIrLqUqWrJ|-42 14 29 og3OxqOApZQZ
U0Jq6q666JYYKkTsUqJqWj|-3 13 22 UL3LogEUqiUc
U0Jq6q666q8K8qKIqIrHqJ6rJ|114 12 23 zhKTy-5CoYIX|111 12 15 zP5JoYKTYQJC|95 12 26 TK2Kvg5JgPLa
U0Jq6q666q8Xq875sVRq666qJ|-136 11 20 vgRZgaISaQ5Q|-151 11 22 SL3Lvg5JkULD|-192 11 17 zqISwiQKhZSD
U0Jq6q666q8XqL7sVH5j6Wqj|-59 13 24 vg2KqaRgng5Q
U0Jq6q666q8YqK4qV7sW3r66|29 13 22 qP2BoY5JSB3B
U0Jq6q666q8YqK75r5hrJJW|126 13 21 cULaxV4CgaRa
U0Jq6q666q8YqK77qVqVHqH6q6q6|-75 11 18 aR3RogSahaTa|-105 11 19 tlTahaRajU2T|-128 11 19 aT2Tzq3By-42
U0Jq6q666q8YqK77sIH5q6TqW6|-56 12 13 y-5JvgSajd2K
U0Jq6q666q8YqKKq557qiqJ46rJ|-35 13 19 vg2Kme3BYRLR
U0Jq6q666q8YqKtHqJrW|65 15 23 sk2Tzs3By-42
U0Jq6q666q8Yqkq757qHIqJ46q6q6|21 12 17 zYIOYq2Ky-5J|7 12 20 me2KzY3By-42|-23 12 19 zq8Gy-2KqY3B
U0Jq6q666q8r7755qLqHrJJW|137 11 18 xV4CphagTLEL|94 11 23 gaRaxV4CzY3J|-65 11 18 phaUzs5XxVUD
U0Jq6q666q8r877rVVHWJ6rW|-24 13 17 qaRLvp8Onf5Q
U0Jq6q666q8r877sI54q666rJ|-45 13 25 vg2KzqRHmW8O
U0Jq6q666q8r877sIH5j6Wqj|-16 14 22 vg2Kzs5Cxf3J
U0Jq6q66J6Yr7L77V57Vq5Gj66WW|-26 11 17 ktTdvgRYzYds|-48 11 12 YRTkrkICzPAI|-53 11 20 vgTkrkICYRCR
U0Jq6q66Jlkq87q5qVij66J|-34 13 22 wn5EvgRgng46
U0Jq6q66WYYKkr7qH5hjqJq6|-176 12 20 qiahzh2lsl3B|-187 12 19 me2chZclsl5J|-207 12 17 sk5XmeXOnXOH
U0Jq6q66WYYKksV1Hq66qjW|-59 12 17 wbLVbkVktkEM|-102 12 20 sk5Jzs46y-54|-110 12 22 wi5Jsk46zsIC
U0Jq6q66WqL8q7krVg5W6jW|-58 13 21 vpVdkt5JtJ3J
U0Jq6q66WqL8q7krVgj4qJ6|-36 14 18 tlVdkt5JtJ3J
U0Jq6q66WqL8q7rkVg5W4jJ6|-16 15 22 kt5JtJ3Jqi2B
U0Jq6q66lLrKqiqH5Hq666q6q6|2 13 20 zq2cy-cjqj5Q
U0Jq6q66q88rKriVHWJ6rW|-29 12 16 vg2KjUKctlcB
U0Jq6q66q88rKs34rJq6j|-38 11 14 -j8OmW2ctlcV|-40 11 20 ph8OmeIZfm3L|-50 11 19 xj3C-qFVtl8O
U0Jq6q66qLYqK7Gq5qVqj6qW|-15 12 16 -jSajp5Cqi46|-34 12 14 qi5Czq46-jFN|-47 12 22 ZSIS-jSjqj5J
U0Jq6q66qLYqK7qIqhijjW|-28 12 19 YRLRzs2K-jRg|-122 12 17 zsRZgRFVRL3L|-186 12 18 meRZgWFVphVd
U0Jq6q66qLYqK7qIr5Hq66rW|-31 13 18 YRLRme2cqi3B|-116 13 21 xW2BYRIZWxZj|-140 13 23 xfRZskFNzs5Q
U0Jq6q66qLYqK7qIrijgqW|-27 13 18 YRLRvg2K-jRH
U0Jq6q66qLYqK7qVq5ijW6|-65 12 26 -jSajpICoYAI
U0Jq6q66qLYqK7qVrVq6TqW|-44 11 13 ogSarj2T-lFN|-48 11 19 ZSISvp5Q-jSj|-49 11 17 -jSajSISZSLc
U0Jq6q66qLYqK7qiqHUqWq6q6|-7 15 18 aRLRzPRgng5J
U0Jq6q66qLYqK7qiqVHqJ6rJ|-54 16 35 aRLRzq2Ty-3B
U0Jq6q66qLYqK7sVH5q6Wqj|-58 15 20 zs2cy-3BhZSZ
U0Jq6q66qLYqK7sVHqHqJq6|-53 17 22 qa5Qzq46y-54
U0Jq6q66qLYqK7sVVq6TqW|-60 16 20 -j5Cy-2KvpFN
U0Jq6q66qLYqKq1isW6qW|-125 12 13 aRLR-j3LWa2K
U0Jq6q66qLYqKq1rIqj6qj|-71 13 28 wbLa-j5QqiEU
U0Jq6q66qLYqKqi7ii4WW6rJ|-46 15 23 jpICoYAIvgEM
U0Jq6q66qLYqKqirHqJ6rJ|-2 10 12 zhIXy-Xhxh5C|-15 10 16 zq5Jvg8GwU2K|-23 10 18 wi5JoYJXvg46
U0Jq6q66qLYqKsV1qW6qj|-75 13 16 -jFNwbEUbkLa
U0Jq6q66qLYqKseHqJqjW|-78 13 23 ogLawi2Thx5C
U0Jq6q66qLYqKtHqJrW|-76 14 22 sk2Kzs3By-Kl
U0Jq6q66qLYqXeKrijgq6J|-10 15 23 sI9IWI2BIY5J
U0Jq6q66qLYqXqI7qi54q666rJ|-57 12 20 iZSZzqFNy-5J|-64 12 19 zq5XwpZiriSa|-77 12 26 me8OiZSZzqFN
U0Jq6q66qLYqXqI7qiH5j6Wqj|-72 14 15 zs8Oy-5QwUFN
U0Jq6q66qLYqXqI7qiVj6TqW|-67 12 20 -jFNy-5Qqi46|-82 12 18 me8O-jFNy-5Q|-106 12 20 vp5C-j8Oy-46
U0Jq6q66qLqTK7qlqHUqWq6j6|-37 13 24 xq3JPIJIjSIK
U0Jq6q66qLqTXsLUqWq6j6|0 13 23 ng5JpZSZy-Zg
U0Jq6q66qLql75sVEqJ66qJ|-154 13 22 jkDLvgRZgaIS
U0Jq6q66qLr77qhr4qWq6q6|269 14 26 akSaj-5JpZ46
U0Jq6q66qLr7q1l3qhqJqW6W|-68 11 17 og5QqiEUbkFV|-108 11 23 bi5Jsk46zs9P|-162 11 21 qiEUbkaQWP8G
U0Jq6q66qLr7r7r44qJq6q6|297 12 16 j-5Qph3CzqDT|85 12 22 xq5Cj-FVqx2c|-18 12 17 zPajxj3CyxCQ
U0Jq6q66qLr7r8qI1Hq66qjW|-76 12 20 vpaQho3Lpf2T
U0Jq6q66qLr87RrUrJq6J|-75 14 22 zP5CVSRXPI9I
U0Jq6q66qLr87riVq6J6|-25 12 20 -j2cvp5Cqi3B
U0Jq6q66qLr87riijJJ|-28 12 19 nXEMwn5EvgRH
U0Jq6q66qLr87sH5qW6qJ|-39 12 18 -j2cme3Jqi
U0Jq6q66qLr87sHUqWq6q6|-5 14 20 zPRgng5JpZ2B
U0Jq6q66qLr87sHijjW|-18 13 15 zs2K-j5Cy-DT
U0Jq6q66qLr87sV5qJ66|-59 13 25 vg2K-j3CgRKR
U0Jq6q66qLr87sVHqJ6rJ|-63 13 22 zq2Ty-3BhZRX
U0Jq6q66qLr87sVVj6W|-65 13 24 -j2KmeDLnX3B
U0Jq6q66qLr87si4q6JrJ|-32 14 21 vgRgngSajZIS
U0Jq6q66qLr87siqEJqW|-48 12 18 me3L-j2czq42
U0Jq6q66qLr87tIjgqW|-30 11 15 vg2K-jRgngSa|-44 11 23 ph2K-jDLy-3B|-58 11 20 me2KvgDL-j3B
U0Jq6q66qLrKq8r45Hq66qJq6|11 15 20 meXRwp2Kqi8O
U0Jq6q66qLrKq8r4I4q6Jq6q6|-33 14 21 ph2TiaTcmeXG
U0Jq6q66qLrKsLI4q6Jq6q6|-26 13 17 ngSajZISxoDT|-60 13 18 pg3xyxSajZ2B|-585 13 23 xfgRzY2KiaRb
U0Jq6q66r88q7sVgj6qW|-48 13 18 vpFVtlVdkt5J
U0Jq6q66r8qI7qYqUUqWq6q6|5 14 18 zq5QphLRgR3R
U0Jq6q66r8qK8siqU6q6|-45 13 19 -jSjpjLaoY2K
U0Jq6q66r8qKt58qH6q6q6|-48 13 25 pjLaoY5Xwpap
U0Jq6q66sXr8qi4qJ6q6q6|-51 10 14 jp2TpaTawp3U|-55 10 14 zh2ctlcVhq5J|-59 10 17 oYAIme2Kxo3O
U0Jq6q68J6Yr7X7V57qiGj66qJ|2 12 22 tdCTktUctbIC
U0Jq6q68Jl7XqKqIqhijgWj|2 12 17 uv8OphIZqiZK|0 12 17 ph5Euv8Ome2K|-5 12 14 -j5Eph8Oy-46
U0Jq6q68Jlr7Xq57qIIGj66qJ|-3 15 19 gYFVtdCTktUc
U0Jq6q68qLqTK7qVr5qW6r6|-14 14 15 ZS8GPICIvg2K
U0Jq6q68qLr7qi73q5IqJ66qJ|19 12 19 td2KvpCT-lFN
U0Jq6q68qLrKqiqVHq666rJ|-5 12 19 vgCMwi5C
U0Jq6q68r8qKqi7iijU6rJ|-67 12 18 oYAIvg8GxWFV|-83 12 21 zqFVoYAIvg7N|-105 12 19 tlFVoYAIYRIR
U0Jq6q6q8XLsI5sW6|65 12 16 vgEM-j5EzG9G|58 12 17 zG9GvgCKxh5C|51 12 17 vpEM-j5EzG9G
U0Jq6q6qYYqKqVqhqjqW|5 14 23 pZRY-jCSZRSa
U0Jq6q6qYYqKqirHqJrW|3 11 14 qi2czPCKoYRY|1 11 16 me8Gqi2czqCK|0 11 17 wbLatl2TqiCK
U0Jq6q6qYYqKr5qHrJq6|-18 12 16 aRLR-jCSzPRg
U0Jq6q6qYYqKt54qWrJ|10 13 16 pZ2czqcjqjCS
U0Jq6q6qYYqKtH5qjqj|-1 15 19 pZ2TzsCKy-5C
U0Jq6q6qYYqKtVqgqW|-35 14 18 pZCSZSIS-jSj
U0Jq6q6qYYs57qiHq66rW|-56 16 26 qiCSiZSZzq8O
U0Jq6q6qYr8sUqjqW|-17 11 16 skCSzs2K-j5C|-29 11 27 -jCSqaRXphIZ|-46 11 20 phCS-j2c
U0Jq6q6qYr8sUrJq6|-30 11 15 -j2czPRgPI9I|-40 11 18 zYRbyzCS-j2K|-57 11 19 zPRgpg3xyx2B
U0Jq6q86qXLqXqVr54qJ6rJ|2 13 20 zqSajpJRoYAI
U0Jq6q86r8gI7ujr6|5 11 13 vg5JpZ46-jSa|-19 11 20 -jSajSLRvgAI|-20 11 18 pZLR-qAIPY5X
U0Jq6q86r8qK7q5qVqj3r6|-108 12 13 qi8OXP5JoY46|-122 12 16 -jSajZ8OqiOX|-144 12 21 pZSaqiBHvpHW
U0Jq6q86r8qK7qI5r5qJ66|-19 13 21 vgSZiZ5XYR46|-23 13 18 YRLRvg5XwpRg|-23 13 21 -jSZjZRYzY
U0Jq6q86r8qKqV1r5qJ66qW|-29 17 21 YR5QZhBShPLB
U0Jq6q86r8qKqV5sW66|-11 18 23 -j5XwpXpvp46
U0Jq6qJ66lY7qK5r5hrJJW|62 10 23 cULVgR5QTLBJ|32 10 16 -jLcpZBRwU5C|21 10 23 phBRcULVTLFN
U0Jq6qJ6JYYqX5KqVhrJJW|64 12 25 cULcpZBRtlcr
U0Jq6qJ6JYrK557qYhrJJW|106 13 18 tlcryrBRTLEL
U0Jq6qJ6q8K8qiqIsj6|120 13 20 -jBRzP5Xwp46|98 13 21 zqKT-jBRy-5C|83 13 25 TKBR-j2Kzh5J
U0Jq6qJ6q8YqUqV7sW6rJ|7 14 26 zq3CrbBJSI9I
U0Jq6qJ6q8YqX5s4rJq6|46 14 26 scEM-j5QcULV
U0Jq6qJ6q8YqX7q5qh5qW6qJ|-17 12 16 skBRYRLRzs2K|-25 12 21 -jSahaTajZ5X|-31 12 18 qiBRYRLR-j2K
U0Jq6qJ6q8YqX7q5qhIqJJq6|11 13 20 -l5Qzq46y-8O
U0Jq6qJ6q8YqX7q5r5Vj6W|-10 13 20 zsBRYRLRvgRH
U0Jq6qJ6q8YqX7q5rijgqW|12 12 15 vg5X-lXgngBJ|-12 12 21 phBRYRLRvg2K|-43 12 18 meBRYRLRph5C
U0Jq6qJJlY7qKqIqIijJJ|-30 13 24 ph5EvgBRYRLR|-32 13 21 nX5EwnBRYRLR|-43 13 28 zq5EvgBRYRLR
U0Jq6qJJlY7qKqiqHUqWq6q6|11 15 21 zY5EphBJmW46
U0Jq6qJWYYKq7Gq5qVqj6qW|-20 14 15 UL3LqiBR-j5J
U0Jq6qJlq8qXqisjr6|-786 14 19 pZLaZSBR-jGQ|-795 14 19 vgBRaR5X-q|-808 14 16 phAI-j5Cy-BJ
U0Jq6qJqLYqXqIqIqjJ|-33 16 24 nXBRYRLRqi5J
U0Jq6qJqLYqXqIqhqjqW|-21 14 20 skBRYRLRzs2K
U0Jq6qJqLYqXqIrIqJJ|-26 13 17 meEMnXBJxo5E
U0Jq6qJqLYqXqIrUq6rj|-34 14 15 phBRYRLRvg2c
U0Jq6qJqLYqXqVqVqj6|-19 13 14 ZSIS-jSjqj5Q
U0Jq6qJqLYqXqVr5qW6|14 13 17 ZRI1-jSajpLR
U0Jq6qJqLYqXqi5sW6|-120 13 16 -jSbvgBRaRLR
U0Jq6qJqLYqXqir4qWrJ|-18 17 25 vg5XgRLRaRSa
U0Jq6qJqLYrRtWqj|-69 14 14 -jBRwbLaog5Q
U0Jq6qJqLYs547sJrj|-57 16 23 qiIZiZBRvgRY
U0Jq6qJqLYuEqjqj|-72 13 26 -jBRsk5QzsIX
U0Jq6qJqLqlIt1qW6qJ|-164 11 22 jrQKpZKZwi5Q|-177 11 20 jkIZveBRphZT|-202 11 24 ogISji3dskda
U0Jq6qJqLrKqhsjq6|396 12 16 ak5QzP46PI9I|393 12 19 ogBRak5JpZSa|373 12 23 oYBRYR3RagRJ
U0Jq6qJqLrKqlqHUqWq6q6|276 13 16 gaBRakSaj-5J
U0Jq6qJr8qYsIqj6|-34 12 21 -j3CjSCSxZSV|-45 12 20 wbSMbU5C-jBR|-46 12 23 wUFNUL3Lqi5C
U0Jq6qLJlkqKqIqhijjW|10 12 19 zsBJqi5E-q2K|6 12 15 phBJzs5E-jFN|0 12 15 -j5EzsIZy-BJ
U0Jq6qLqLrKqIqhqjqW|-20 13 14 skBRYRCRzs2K
U0Jq6qLqLrKqIrIqJJ|-31 12 16 meBRYRCRnX5J
U0Jq6qWq8YqiuW|84 11 17 zqCSTKBR-j5J|60 11 20 -jBRpZ2TzP8G|47 11 21 zhCSTK5Qvg
U0Jq6rlYs5sj|-13 14 18 pZBRYR3RqiCS
U0Jq6rlYsVsj|-27 13 20 vgBRaRLRzYRb
U0Jq6rlYuht6|8 12 20 pZBRqi2czqCK
U0Jq6rlsgLsjr6|-167 13 22 -jBRYP2ctlcV|-169 13 23 pZBRYPaJPqEM|-188 13 20 vgagpgEMmW5E
U0Jq6rluir66q6|-136 13 21 wiBJxpEMrb5E|-145 13 22 rbCSzY3CxqBJ|-154 13 20 -jBJjZ2BzPCS
U0JqW6666kKKqK7qVrI4q6Jr66|-19 13 16 nf5JwnDLvg6C
U0JqW666JXKXq77qir54qJ6r66|-14 15 24 y-QZiZCKnf5J
U0JqW666JXKXqKqV7r54q666r66|-10 15 21 iZCKy-5Jnf6C
U0JqW666JXKXs74r5qJ66r66|-16 11 19 xWCSZo2coe6C|-26 11 16 rb6Ny-IQxVND|-54 11 24 vpCSZq2KxW6C
U0JqW666q7Kqk7t54qWr66|-17 12 14 y-CKzy5Jia6C
U0JqW6J6W7Kr7kV57qiqJ64r66|-44 12 14 wpVdxW2Btl3U
U0JqW6J6kKr7qi7qiqW4r66|-54 13 21 oY3Uy-6LYR2c
U0JqW6J6qKqKXqV57qiqJ64r66|-38 13 22 xW6Ltl3Bnf5X
U0JqWJ6JXLXg77qir54qJ6r66|-2 13 19 PI9IoYQZjZRY
U0JqWJ6q7LqT77t54qWr66|-8 13 18 PI9Inf6NvgCS
U0JqWJ6q7Lqk7rIqV4qW6r6|-43 11 13 zq2Tph3Ay-EM|-53 11 16 phCKia|-59 11 22 oYRZph6NzqEM
U0JqWJqKLqkrIr4qWrJ|-2 12 15 pZQZjZ6LZI9I|-5 12 24 vg6LskBJpZ2c|-6 12 15 ogBRaR3RpZCK
U0JqWW6kLqTKqi7qiqW4r66|-60 15 29 PI9Inf3UqkGO
U0JqWW6kLr77sHI4qWq6q6|-70 12 16 zqDTy-2KphFN|-72 12 20 ph6Lme2KjUKT|-84 12 15 me2Kph6LzqFN
U0JqWW6qLqXIqi7qiqJ66r6|-138 13 21 RI3UI929xq6L
U0JqWWqYqKXqiqIqjJ|10 13 17 -j2cme6LwnCK
U0JqWjkLrKqir4qWrJ|16 13 15 pZSZjZ3dvg5X
U0JqWjqLqKkqir4qWrJ|19 11 13 zPIZjZSZy-AI|8 11 19 vg6LpZSZjZ5X|8 11 19 pZSZjZ6LZI9I
U0JqWqkLtIsj|32 13 17 pZBRaR3R-j2c
U0Jqj666qKqkKqI7qiVj6WqW|-60 11 19 -j5JqaDTaT2T|-64 11 14 qaDTaT2TxVEM|-102 11 21 qi5Jxj6CiaDT
U0Jqj666qKr77tIq6Wqj|-33 15 29 zs6LoY01y-5C
U0Jqj66qXqkqi7rVjjqW|-60 13 15 phCSqa5J-j6C
U0JqjJq7Xt5sjr6|61 13 17 pZ6L
U0JqjWq78KsV5sW6|75 12 19 og6Lzh29vpIC|74 12 17 -j29vgBRaRKR|71 12 16 me6LaSLR-j29
U0JqjWq78rKqV5sW6|95 14 17 ZRICvg8GtdFV
U0JqjWq7rYqisW6|29 11 22 -j3Lvg5Xwp29|28 11 18 vg29rbSM-j5X|28 11 17 rb29vgSM-j5X
U0Jqjqk8tIsj|73 13 20 pZCK-j29vg8G
U0Jqjr8qXr5sj|178 12 19 YPI1qa8GpZCK
U0Jr6666q8Xq777sVH5q6TqW6|-28 16 27 y-2KoY6CYRCR
U0Jr6666q8XqXqI7qiH5j66Jqj|-21 12 19 zs8Oy-5Jve6C
U0Jr6666q8qk777sIH5q6TqW6|-25 13 22 oYRZy-5Cqi6L
U0Jr6666q8rK7q57qiH5j66Jqj|-91 13 28 zs5XjpXCxVEM
U0Jr666Jlkk77sVH5q6TqW6|-19 12 18 y-5EoYRYhYSa
U0Jr666Jlqk75KsI4qW6r6|30 11 17 zPUcj-6CpZCT|28 11 21 pZUcj-DLzPLS|8 11 20 tl6CvgUclc2c
U0Jr666WYq7X77sVH5q6TqW6|-60 14 20 qaRaha3xyx2K
U0Jr666WYq7X7sHIVj6Wqj|-85 12 21 wb6Lzs5Cy-46|-86 12 16 zs6Lvg5Cy-46|-86 12 20 vgRZga2KzsDT
U0Jr666WYq7q7qI7qiH5j66Jqj|-83 12 18 zs6Ly-5JnXIX|-101 12 19 vp6Lzs5Jy-46|-101 12 20 me8Ozs5Jvp6L
U0Jr666qLKqK7qiqVIqJ66|-26 16 34 vp6L-j5JZQJQ
U0Jr666qLKqK7qiqVUq66rW|-30 16 25 wbQZgZ3Hbw5J
U0Jr666qLqk75siqW6|81 13 18 rb5C-j6NoYRZ|72 13 25 vg2K-j3Bnf6C|54 13 22 -j6CzqCMnf
U0Jr666qLqk77qIrijgqW|109 13 16 sR5Jph6CRs46
U0Jr666qLqk77qVqVIqJ66|-42 14 21 ZSIS-jSjxj8G
U0Jr666qLqk77s5Vq3WqJ|-61 12 17 zP5Jrb3dskdN
U0Jr666qLqk77sVH5q6Wqj|-55 16 25 zs6Ly-5Cqa46
U0Jr666qLqk77sVHqHqJq6|-58 13 17 sk2Kzs5Cqa6L
U0Jr666qLqk77sVVq6TqW|-58 15 17 oYRZsI9IqaDT
U0Jr666qLqk7qiqUqj6qJ|-20 14 21 -j6LwUQZjZ3H
U0Jr666qLqk7qir5qJ66|-30 14 15 -jQYnf9Pzq5X
U0Jr666qLqk7qirHq66rW|-18 16 30 vg6LwUQZjZ3H
U0Jr666qLqk7sHIqW6rW|-55 14 22 skFNzs5Cy-6L
U0Jr666qLqk7sHIqj6rJ|-66 11 15 vg6LzqFNy-|-66 11 18 wbFVzqEUbp9H|-76 11 17 zq5Jvg6Cqj2K
U0Jr666qLqkKqI7qiVj6TqW|-63 12 13 sI9I-j3Aqa5C
U0Jr666qLr77qUrVq6Wqj|-26 16 23 ZI9Izs6LoY5C
U0Jr666qLr7qX5r54q666rJ|-24 10 17 zq5Jnf9PmWIO|-28 10 14 nf9Pzq5JmWIO|-45 10 18 jSISZS5Qnf6C
U0Jr666qLrKq557rHW66rj|12 14 22 XPIXphSaha5Q
U0Jr666qLrKqI7q3q45J66jjj|-69 12 22 ph5eve2czs6L
U0Jr666qLrKqI7qiHq666rJ|-93 15 27 skFNzs5Jy-6L
U0Jr666qLrKqI7rH5jJJqj|-73 12 26 phFNzs6Ly-2c
U0Jr666qLrKuJ|21 16 23 vg6Lqi5Jph46
U0Jr666qLrKuj|4 11 19 zY6Lph2c-qIZ|4 11 19 zP3RPIRI-j6C|-2 11 18 vg6LzP5QPI9I
U0Jr666s5Xq857rHW66rj|24 12 24 ph6Lsk5QzsSa
U0Jr666sK78sIIqJ66|-36 12 24 zP2BxRBPRS6C
U0Jr66Jq8Xg77t54qWr66|-6 15 17 pZ8GPI9InfQZ
U0Jr66Jq8Xq77qirH5q6Wqj|42 13 20 oYQZjZRYZI3x
U0Jr66Jq8Xq77tH5qgqW6|-23 13 15 pZCSZSLSqaRZ
U0Jr66Wlkri7qiHq666rJ|-29 12 21 sk6LzsLBme8O
U0Jr66jYqk7ksH5qgqW6|-23 11 21 oYRZphCSqi5C|-29 11 13 phCSvp6Ly-5C|-42 11 24 y-CSph5CoYRZ
U0Jr66q8rK7tH5qjqj|28 13 21 oYRZzsEMy-5E
U0Jr66qYqT77t5qjr6|-26 13 14 -jCKy-5JpZ8G
U0Jr66qYqir7qUr6qJ|-44 11 17 ga3Rak6L-jRQ|-86 11 20 gvCSqi6LiZ3Z|-113 11 32 gW3Oog9PnXOW
U0Jr66qYqk7qVrUq6rj|4 17 23 YR3Rqi6LvgRJ
U0Jr66qYqk7qiGsJqW|-38 12 20 qi6L-jQZiZ2c
U0Jr66qYqk7qiqUr6qJ|-57 14 24 qi6L-j2czPCK
U0Jr66qYqk7qiqVqj6|-29 14 23 -j6LZQ8OwbCK
U0Jr66qYqk7rIqVqj6|-49 13 19 zP3Hxq2B-jCK
U0Jr66qYqk7rIqhqjr6|-57 13 17 qi8Gzq2TjSIS
U0Jr66qYqk7rIr5qW6|-67 12 24 -j2czsCKph
U0Jr66qYqk7rVsgqW|-125 13 23 oYRYve2csI9I|-136 13 23 tlFVcUCSph6C|-160 13 21 cUFNtdCSph2K
U0Jr66qYqk7sIVq6W|-54 13 17 pZQZiZEM-j5E
U0Jr66qYqk7sIhjs6|-48 10 19 wnRZqi8GphCS|-72 10 16 phCSqa6LaRLR|-93 10 26 skCSphDTwn5J
U0Jr66qYqk7sIqgr6|-62 14 18 -j3ApZQZjZCS
U0Jr66qYqk7siHqJrW|-59 16 24 skCSzs5CoYRZ
U0Jr66qYqk7tVqgqW|-55 12 22 phCS-j6Ly-2c
U0Jr66qYqk7|-123 13 18 ph6LvpCSqa2K|-125 13 18 -jCSph5Cqa6L|-139 13 21 oYRYqiCSzY8G
U0Jr66qYqkqi7qiHq66rW|-74 11 13 sk6LzsCSwUFN|-96 11 20 qiCSskFNiZQZ|-109 11 21 veFNsk6LzsCS
U0Jr66qYqkqi7rVjgqW|-59 14 23 sI9IqaCSph5J
U0Jr66qYqkr57sW4rJ|-66 12 21 wiCSZS3xyxIS|-67 12 21 ZRIXqg6LwULR|-155 12 26 og6LZQ3xyxCS
U0Jr66qYqkrHsjq6|-17 11 19 zP3Axq6L-jLa|-19 11 17 aQ6LQfCSph|-21 11 18 -j6Lzh2ctlcV
U0Jr66qYr7qV7r5qJ66|-42 15 29 iZ6LYRLR-j2c
U0Jr66qYr7qisW6|-18 14 22 qi2TzhThxhCK
U0Jr66qYr7qkrH5q6Wqj|-30 17 27 jZCSZI9IoY6L
U0Jr66qYsX57q5q4W66rj|-16 13 20 eXIXqiZiriCK
U0Jr66qYsi7q3q4W66qjj|-79 13 23 skCSph5eve6L
U0Jr66qYsi7q7i4W66JrJ|-66 12 20 jZIZiZ3Zvg2B|-70 12 21 iZIZzqCSwe5e|-90 12 21 weCSYQZipi3x
U0Jr66qYsi7q7q45J66jqj|-65 14 21 weCSph5eve6L
U0Jr66uL57rHW66rj|-30 11 12 qiZiriCKpZ6L|-50 11 25 jS3AxWXISI2B|-59 11 36 xWXIjS3ASI2B
U0Jr68sG77t5qjr6|-15 12 15 oYRZ|-36 12 20 nfCKwn6L-j5J|-38 12 19 -j6Ly-8GPqCS
U0Jr68sX7tH5qjqj|12 15 20 phCSqaRZvp5J
U0Jr68sXHqksjrJ|-93 12 16 zP8GPB2BSB3B|-111 12 28 SY9PYi8Gphah|-111 12 26 SB2BphBIvpah
U0Jr6JqLKqKrIqVqj6|-28 12 14 -j6LaSLRoYRA
U0Jr6JqLKqKrIr4qWrJ|-2 12 17 vg6LzPIZ|-4 12 17 zP6CpZQZjZ3H|-15 12 21 pZQZjZ6LZI9I
U0Jr6JqLqkKqIqhqjqW|14 15 16 sk5Czs6L-j
U0Jr6JqLqkKqIr5qW6|9 13 15 vg6CgR01sk9P
U0Jr6JqLqkKr5qhqjr6|4 13 24 bSBRqiEUtl6C
U0Jr6JqLqkKsi4qWrJ|-25 13 25 oYSaj-BRYR3R
U0Jr6JqLqkqiKqi4q6JrJ|-55 14 29 j-BRYR3Rph6L|-504 14 20 zqajqjBJvg5C|-522 14 23 nfajwnBRYR3R
U0Jr6JqLt7rHq66rW|-8 11 14 jZBRvg5QZfQX|-40 11 19 me6LjZ5Qqi46|-56 11 19 vp6Lsk5QpfBJ
U0Jr6Wq8qkXqVr4qWrJ|30 13 22 aTBRpZ2TzPCK
U0Jr6jlkkqiqhqjqW|-21 15 25 sk5EzsCKqi6C
U0Jr6jlkkqirUq6rj|-28 15 22 qi6LpZQZiZBR
U0Jr6jlkkrIqHrJq6|-25 16 23 sk5EzsCKph6L
U0Jr6jlkkrIqVqj6|-32 12 20 zq5Erb6L-j9P
U0Jr6jlkkrIr4qWrJ|-20 14 23 pZQZjZ5EZf6L
U0Jr6jlkktiqgqW|-21 13 21 oY5EvgBJ-j01
U0Jr6jlks4sjrW|-20 13 19 qa5EZf6LvgBJ
U0Jr6jlks75r4qJ6rJ|-19 14 21 jZ5EZf6LvgBJ
U0Jr6qlqkqIsj|-65 12 18 phBRqa6LaRLR|-68 12 22 qa6LvgBRaRLR|-71 12 23 -j6LphBRskCS
U0Jr6qlqkrVsj|-35 15 19 qaBRaR3R-j2c
U0Jr6qlqksIqj|-43 12 16 oY6LskCSvgBR|-51 12 23 qa6LvgCK-jBR|-51 12 22 qiCSoY6LvgBR
U0Jr6qlqktIqj|-18 16 24 pZBR-j6LvpQZ
U0Jr6qlqktUt6|-2 16 19 qa6LvgEMpZQZ
U0Jr6qlqktVqj|-78 11 16 qa8GphBRjbRa|-89 11 21 qiBRjbCSbSIS|-89 11 21 jbBR-jEMqi8G
U0Jr6qlqktiqj|-17 14 16 oYCK-jBRYRKR
U0Jr6qlt1sjqj|-68 13 14 ZWBRqaRavgCS
U0Jr6qlt7rHqJrW|-25 15 23 jZEMqa5EZf6L
U0Jr6sT7r85sjr6|-18 12 13 Pq6LphEMaSLR|-34 12 21 vgZPgP8GPg9P|-34 12 17 mW6Lvg8GPq9H
U0JrJ66JYr775KqVhrJJW|-80 11 21 ph3Jwp6CgPJ3|-130 11 20 zsVcxc6CphIZ|-147 11 27 tdVcxc6Cck
U0JrJ66YrV77s4qjqW|143 11 22 qa6L-jTazP2B|139 11 20 -jSajS6LpZGX|109 11 16 sk6Lzs5Jph2B
U0JrJ66q87r4qV7sW6rJ|64 12 22 SI9IZR6LRIJR
U0JrJ66q87r57shqJrW|179 13 18 wb2KSJ5JbJAJ|132 13 24 wU3BUbISjSJS|105 13 22 SJ3JxJ5Jve
U0JrJ66q8XqK5r5sJJ|-10 11 16 qaRax343vgIZ|-14 11 14 -j2cskLSjSIS|-95 11 20 qiLSzPSbxVEM
U0JrJ66q8XqK5t4qJrW|66 16 29 SL6Lsk5Qzs46
U0JrJ66q8XqK7qVr54qJ6rJ|40 11 17 oY6CZSLSYRCR|8 11 21 zq2KoY5XwpXp|-5 11 19 me2KZSLSoYRY
U0JrJ66q8r74qV7sW6rJ|180 13 19 zP3JoY8GPW6L
U0JrJ66q8r775s4rJq6|42 13 24 xV4CpZSZwU6L
U0JrJ66q8r777q5r5Vj6W|-21 11 25 YR3R-jSavg5X|-63 11 20 zsRZsI9I-j3L|-117 11 21 xWRZ-j2BzsSa
U0JrJ66q8r777sIH5q6Wqj|-57 14 18 zs6Ly-5JvgTb
U0JrJ66q8r777sIHqHqJq6|-77 14 22 qa6LaR3Rog2K
U0JrJ66q8r777sIVq6TqW|-64 12 20 -j6Ly-5JvgFN|-66 12 15 me6LnX5JvpSa|-66 12 20 vg2K-j6Ly-FN
U0JrJ66q8r7KqI7qiqU6rJ|-30 14 15 oY6Lvg2Kzq3B
U0JrJ66q8rXq757qiqJ46rJ|10 13 15 vg6LzY2By-5J
U0JrJ6J6Yr7X7i7qIIGj66qJ|67 12 16 td2czqUdkd3B
U0JrJ6Jl7XqKqIqhIqJJq6|12 13 22 -j6CpZSZiZ5E|11 13 25 pZSZiZ6C-j2c|5 13 25 zq5E-j6CpZSZ
U0JrJ6Jl7XqKqIqhijjW|0 13 20 uv8Ozs5Eph6C
U0JrJ6Jlkq77qVGq4r6qJ6|9 12 17 bSISZSRZgv6C|-16 12 24 ZSRZgaDL-jMU|-157 12 16 bwSZgP6LPZ5E
U0JrJ6Jlr77Hs5qjrW|70 11 17 qaFNaR3Rvg5X|54 11 20 og5CUj2csk3B|53 11 22 sk2cogFNUj3B
U0JrJ6Jlr7Xq573q5IqJ66qJ|11 12 30 bk6CgYFVYRCR
U0JrJ6Jlr7Xq57qIgj6qW|-6 15 25 qi6CgYFVtdCT
U0JrJ6WYr77VsiqW6|-204 14 22 ph6L-j3CzsLV|-216 14 19 me2Kph3B|-221 14 23 zs5Qog7Vph
U0JrJ6WqYq7krVgj6qW|-17 13 19 tl6LvpVdkt5J
U0JrJ6lrX7qIqhqjqW|155 15 16 YRDT-jSajS6L
U0JrJ6lrXseqjqj|-90 14 15 -j6LwbGQhx5J|-92 14 21 hx6Lwb5JbJ3J|-92 14 22 wbGQhxEMbS6L
U0JrJ6qL7r5uW|12 12 15 vgJSx3I3qaAI
U0JrJ6qL7r5v6|-70 13 14 SJ5J-j6NpZNc
U0JrJ6qL7r7qIqhqjqW|10 15 24 qiEMpZSZiZ5E
U0JrJ6qL7r7qVqVqj6|3 13 21 qaSZgZJRaR3R
U0JrJ6qL7r7qVrHqJrW|31 12 17 qaSZjZ6LzP2B
U0JrJ6qLKqXqi5sW6|36 13 21 aSDL-jLSjS5J
U0JrJ6qLqTKqkr5qW6r6|-26 15 16 iZ5J-j6Ly-46
U0JrJ6qLr75uW|55 15 26 -j2cogDLtlcj
U0JrJ6qLr75v6|-2 12 16 -j2cskFVpZVd
U0JrJ6qLr77irijj|-101 12 22 WO8GpZ6LZSIS|-103 12 21 pZ5JZSISvp6L|-116 12 18 tl5JpZ6LzP46
U0JrJ6qLr77qIr5qW6|-4 13 17 YR3RvgRJsk2c
U0JrJ6qLr77qIrijj|-40 12 21 YR3R-j6LvgRO|-71 12 15 zsRYsI9IxW3R|-89 12 20 -jRYxW2BWYIX
U0JrJ6qLr77qVIsJJ|-21 13 15 ZSDL-j2cvg5X
U0JrJ6qLr77qVqUr6qJ|-17 14 20 ZSRZgvISog5Q
U0JrJ6qLr77qVrHqJrW|67 12 21 jSISZS6Csk2K
U0JrJ6qLr77qVrVq6W|-48 11 21 ZSIS-jSjqj6L|-56 11 18 zsSarjDT-l6L|-88 11 19 ogSarjDT-l5J
U0JrJ6qLr77qiqHrJq6|82 13 22 gR6LRLELphLT
U0JrJ6qLr77qiqVqj6|-50 14 27 aR3Rvg5X-qRJ
U0JrJ6qLr77rIsgqW|-205 12 13 tlFVcV5Qph2K|-254 12 23 vgRZga2cog3B|-259 12 21 pZSZ-j5QtlFV
U0JrJ6qLr77rhIqjqW|-100 15 17 eo6Lsk5Czs46
U0JrJ6qLr77sHUrjq6|-90 14 19 qi8GphDTiaRZ
U0JrJ6qLr77sVVq6W|-62 15 24 zs2K-j3Bvp42
U0JrJ6qLr77si4qWrJ|-29 15 19 pZSajpICoYAI
U0JrJ6qLr77si5qW6|-135 13 23 vgRZgaDTar3L|-151 13 17 zP5Jvg3Uxq6C|-168 13 22 og5JpZ6Nzh2B
U0JrJ6qLr77tI4qWqj|-145 15 18 og2Trj3Blr5Q
U0JrJ6qLr77tIqgqW|-69 14 28 phDT-j6Ly-5J
U0JrJ6qLr7qi7qHIqW6q6|-73 12 17 wp6Lrj5X-q46|-75 12 20 rj6LjaLagaRa|-86 12 18 me6Lrj5JjaLa
U0JrJ6qLr7qi7qi4qJ6rJ|-29 17 20 jpDToY6Lvg2K
U0JrJ6qLr7qisj6|-5 14 17 -j6LzhIXy-AI
U0JrJ6qLr7qkr54qJ6rJ|-8 13 22 iZ6Lzh5Jy-46
U0JrJ6qLr7r75sj|-207 14 22 ph3Cqi2K|-228 14 22 pZFVqi2Kme8G|-238 14 23 ogFVph6Lqi76
U0JrJ6qLr7uj|-70 13 21 -j6Lqi2czq3C
U0JrJ6qLrIqI7sWW|-153 13 20 -j6CphCTve5X|-166 13 22 skFVzsVdsI9I|-183 13 19 phIS-jScve6N
U0JrJ6qLrIqXqUr6qJ|-35 15 20 gvISog5QgZ3Z
U0JrJ6qLrIqksW6|38 11 19 x343vgISwb5J|-121 11 17 vg3xgxISxg6L|-121 11 24 xp3CzPCSPI9I
U0JrJ6qLrKqI7qiHq66rW|-64 14 21 qi8OiZSZzq6C
U0JrJ6qLrKqI7r54q6JrJ|-66 10 16 ph5QiZIZzq6C|-152 10 17 xoEUtlDTzq6L|-158 10 17 sk2ctlcVph
U0JrJ6qLrKqI7rH5jjqj|-76 14 28 ph6Lzs5Qme8O
U0JrJ6qLrKqI7rVjgqW|-67 15 22 ph6L-j5Qy-46
U0JrJ6qLrKqKrijgqW|-89 13 14 sI9IxW3R-jRP
U0JrJ6qLrKqXr5qj|-77 10 17 -jFVph2KiZSZ|-86 10 16 iZSZzY3UyzUT|-125 10 19 ph2K-jFNiZSZ
U0JrJ6qLrKqhsjq6|-61 11 15 zYDTag6L-jSa|-87 11 16 ag8G-j3Cph2c|-98 11 25 -jDTagSaj-6L
U0JrJ6qLrKt4qJrW|8 12 19 x343vg2Bwp6L|-21 12 17 vp5Qqa6LzP46|-31 12 17 qa3xyx5QwiQi
U0JrJ6qXr8sIqj6|-14 11 15 sk6L-j5Czs46|-14 11 16 -j6Lsk5Czs46|-43 11 22 qa6Lzq2Bvp3C
U0JrJ6sX8siqW6|-52 13 20 vp5J-jSjpj6L
U0JrJ6sXrYiqj4qJ|-46 12 13 qi5J-j6Lzh3C
U0JrJ6sXsVYq66rW|-23 14 16 qj5QmW8Gzq6C
U0JrJ6slqXsj|-22 12 20 og5QgZ3ZxZQZ|-32 12 16 -jSjqj2TzPAI|-44 12 18 wbSMbw6Cog
U0JrJJq8XqKqirHqJrW|50 13 24 qiCSoYSZjZIZ
U0JrJWl7XriqhqjqW|28 12 24 pZ5E-jCSZRIC
U0JrJWl7Xs5rHqJrW|33 13 16 ZRI1vg6Lqa5E
U0JrJWlkq7qiqUr6qJ|6 13 23 wbCSbSISZSAI
U0JrJWlr7XqVqhqjr6|6 12 20 pZUcjS2TqiCK
U0JrJq8Xt5sj|61 15 20 pZ6LvgCK-j5C
U0JrJqY7sVsj|34 13 21 pZEMvg5E-jCS
U0JrJqY7sisj|40 12 17 qaEMvg5EwiCS
U0JrJqYr7qVsj|-3 16 24 YR3RvgRJskCS
U0JrJqYr7r5sj|-24 13 15 aR3RvgRKzqIZ
U0JrJqYr7rIsj|-59 15 16 -j2cpZcjqjCK
U0JrJqYr7siqj|-40 14 18 -jCSqa6LaRLR
U0JrJqYr7tVqj|-39 15 21 pZCSZSISzs6L
U0JrJqYsi7qiqW6|-61 15 18 qiCS-j5JskJX
U0JrJqYsi7rHq6rj|-68 15 22 qiCSphZiwi6C
U0JrJqYt57sW6|-113 12 23 ZRIXoYCKmeXG|-120 12 23 zP2Bvg6L-q8G|-150 12 22 wiCSzPSZPI9I
U0JrJqYtKr4qWrJ|-228 13 23 jU6Lvg2Tphah|-339 13 21 j-2TphCKvg6L|-686 13 18 pZajZRISwbjs
U0JrL6qXr7qVqVqj6|0 15 27 qa6LzhJRaR5J
U0JrL6qXr7qVr5qW6|11 12 19 oYEMzq6Lvg5E
U0JrL6sX5v6|68 14 25 -jDLpZAIoYLS
U0JrL6sX7q5sgr6|-126 12 20 me8OXP6Lqi5J|-128 12 21 oYRZYQ8Ome9H|-131 12 20 XP5Jqi6NphAI
U0JrL6sX7qVqVqj6|-19 16 27 ZSBS-jSjqj5Q
U0JrL6sX7qVr5qW6|-29 17 27 oY6LvgSZiZ5X
U0JrL6sXqV7r5qJ66|-6 16 23 iZ5XwpXpvp6C
U0JrL6sXqi7qi4qJ6rJ|-39 14 25 jp5JoYAIvg6C
U0JrLqkt5sj|14 13 19 -jCSvg5CpZ6L
U0JrLv7r4qWrJ|-79 12 18 jUCSUaDTag5Q|-200 12 16 j-CSvg6LphBQ|-217 12 16 jZCSZf8OmW6L
U0JrW66lkqK7qVseqW|-66 12 22 aTBRTMFM|-95 12 20 ph6LaTMThZBJ|-152 12 20 vgTaphahqhBJ
U0JrW6q8Kr7qI5sW6|108 12 13 aT6L-jBRTK5J
U0JrW6q8Kr7qVqHrJq6|61 13 19 aTKTxq3CgRCq
U0JrW6q8Kr7qVr4qWrJ|127 13 16 aT6LpZBRzP5J
U0JrW6q8XqVuW|61 14 15 SL6LskBRzs2T
U0JrW6q8XqVv6|-17 14 21 SL6LskBRzsFV
U0JrW6q8XqXqir4qWrJ|91 13 19 zYIOYqBRaR3R
U0JrW6q8rI7uJ|194 15 21 -jBJwbFNtd2K
U0JrW6q8rI7uj|37 12 28 vgIS-jSjqjBR
U0JrW6q8rIqksW6|30 11 15 vgISxZSIZa3C|24 11 17 wbBRSJ5JbJAJ|22 11 18 zYBJvgJSx3I3
U0JrW6q8rK5uW|42 13 31 xV4CpZIZwU6L
U0JrW6q8rK7q55sW6|38 14 20 ZRICvgBJqa6L
U0JrW6q8rK7q5qhqjqW|14 12 13 qi6LpZEMzqBJ
U0JrW6q8rK7q5r5qW6|-8 16 33 skBRYR3R-jSa
U0JrW6q8rK7q5rIqJJ|17 13 20 pZSZiZ5Xvg6L
U0JrW6q8rK7q5rijj|25 14 19 zs6Lvg5Cme46
U0JrW6q8rK7qI5sW6|73 13 19 aTIZxV4CwU6L
U0JrW6q8rK7qIr5qW6|8 12 17 oY5XwpXpxpBJ
U0JrW6q8rK7qVqHrJq6|57 14 18 aT5QgaQCak6L
U0JrW6q8rK7qVqVqj6|11 12 13 aT3LvgLTgP5X
U0JrW6q8rK7qVr1qWqW|-90 14 19 aT6L-qSajlBR
U0JrW6q8rK7qVr4qWrJ|31 14 16 pZSZjZTaxVEM
U0JrW6q8rK7t5qgqW|16 14 17 oY6Lvg5QphBJ
U0JrW6q8rKqV7r4qJ6rJ|19 14 25 jS6LzYBRYP2B
U0JrW6q8rXs4rJq6|56 11 15 -j6LzYBRYf5X|54 11 18 pZ5XZRIS-jSj|54 11 22 zY6L-jBRYf5X
U0JrWJlkqIv6|78 11 14 -jBJSJ3Jqi2c|62 11 19 vg5Eqa6CpZBJ|6 11 20 skISpZSIZRIS
U0JrWJlkqKqIrIqJJ|6 13 25 pZSZiZBRYR3R
U0JrWJlkqKqIrijj|2 14 17 zs6Cvg5Euv8O
U0JrWJlkqKqiqHrJq6|1 13 14 zY5EmW6Lph46
U0JrWJlkqKqir4qWrJ|-1 15 23 pZSZjZ6Lvg5E
U0JrWJlks75r4qJ6rJ|-2 11 16 og6CjZ5EZICI|-4 11 15 jZ5EZI9Izh6L|-19 11 22 zY5EogZgvg6C
U0JrWJlrIKu6|140 15 24 tdUcwU5CUbDL
U0JrWJlrIrK5rjj|129 12 14 wU5CUbDLSLCL|102 12 22 vgISrbSIqa5Q|83 12 25 qaISrbcj-jBJ
U0JrWJlrKKiqhqjqW|49 13 18 phBJsk2Bzs5E
U0JrWJlrKKq5qVqj6|130 16 19 ZRI1-jDLqaBJ
U0JrWJsLKqIsW6|164 12 20 vgBJwi5ExpFN|156 12 20 -jSjxjBJvg2K|137 12 22 wi5Xvp3C-jBJ
U0JrWWYq7q7qVqVqj6|4 14 20 ZRICgY8OqiCM
U0JrWWYq7q7qir4qWrJ|24 11 17 pZSZjZ6LZI9I|-2 11 15 zY6Lph5QwiQi|-5 11 16 vg6LzY5Qph46
U0JrWlrkqVsj|151 15 24 ZSBR-jAIme
U0JrWlrktIqj|-9 13 20 oYAI-jSajZBR|-26 13 25 phBR-j5JqaAI|-28 13 18 -jSajZBRphAQ
U0JrWltU7vJ|-10 13 21 oYBRYR3Rqi6L
U0JrWqLKsVsj|36 13 18 qa6C-jBRaSDL
U0JrWqLKsisj|17 12 18 pZ3dvg5Xzqda
U0JrWqLrKqVsj|44 14 20 ZRICqaBJoYEM
U0JrWqLrKqiqHUqWq6q6|117 11 17 pZSZjZ6LwUFN|91 11 19 zP5JpZSZjZ8G|61 11 16 zq6Ly-5CpZSZ
U0JrWqLrKr5sj|-50 13 20 bSISpZSMoY6L
U0JrWqLrKsHsW|-8 17 34 qa6L-j5XgRLR
U0JrWqLrKsVqj|-35 15 23 oY6L-jBRYRLR
U0JrWqLrKt4t6|-8 15 24 qa6LvgBRaRLR
U0JrWqLrKtIqj|-31 17 29 oYBRYR3R-j2c
U0JrWqLt47vJ|-28 13 15 qiIZiZ6LvgAI
U0JrWqLt57r4qJrW|-24 12 20 jpairi6LskFV
U0JrWqLt7rHqJrW|-21 13 21 jZ6LZI9Isk5Q
U0JrWqLukUq66rW|-71 13 19 vg5Xqa6LzhBR|-163 13 22 ng5Qqi6Lzq46|-169 13 22 qagnwn6Lvp5X
U0JrWrlkqGIsjr6|4 13 18 Yq6L-jLajSBR
U0JrWsLKqiqHrJq6|56 12 16 pZSZxZAIzqQK
U0JrWsLr75qHr66q6|44 12 17 xZAIwp9PmeQK|-95 12 21 gPAIPZQaxq3C|-222 12 18 gqQaxZBRZS6C
U0JrWsLrI7q4rJ6j|36 11 26 -j6LaSLagaQa|35 11 23 pZ3dyq9HZQ2G|25 11 16 zq6LqjBJpZQK
U0JrWsluW|-6 13 18 -jSjqjBRzh5J
U0JrWslv6|-44 12 20 vgBRpZSMqa5X|-44 12 17 -jSjqjBRxq5C|-91 12 23 skBR-jSMvg6L
U0Jrjq8rXqIsj|44 15 23 ZRISvgAI-jSj
U0Jrjq8rXqVsj|102 14 21 aT6LzqCSTKBR
U0Jrjq8rXsIqj|10 12 16 hZ6L-jBJvgCK
U0Jrjq8t57sW6|2 10 21 ZRISvgAIrj6L|-47 10 25 vgBRxVEMVRIZ|-82 10 17 oYCKZRKRYRIS
U0Jrjq8tKqHrJq6|-45 12 17 phahzh6LwUCK|-50 12 30 gaBRakCSzP6L|-61 12 24 pZahzh6LwUCK
U0Jrjq8tKqVqj6|47 13 15 ha6LvgCSzY5Q
U0Jrjq8uh7qj6q6|-45 11 14 zh6L-jCKjUBR|-82 11 17 xhCKhk6LwpBJ|-87 11 21 wUhoxo6LywCK
U0JrjsI87uJ|44 15 19 vg6L-jSjqjAI
U0JrjsI8qksW6|9 10 15 vgAIga6LaLCL|-11 10 22 wbSDvg6LzYCS|-18 10 18 xZBJvgAIga3H
U0JrlsIKqisJJ|-14 10 15 skEMwi5EiZ6L|-22 10 14 -jEMsk6L|-23 10 13 vgAIqaTaga3O
U0Js6LsKsiqj|127 13 25 pZFNtdUcqaBR
U0Js6lkthsW|14 13 19 pZBRwbCSbSIS
U0Js6lrksUt6|73 15 17 jUCSphFNUjBR
U0JsJYs7sVqj|1 13 15 pZVd-jdkrkBR
U0Jv8rIsj|87 12 20 aSQKpZBJZRKQ
U0Jwlsj|-116 12 18 -jBRwnAQqi6L|-118 12 16 oYAQwn6Lqi|-120 12 24 pZBRmeXI-j2c
U0W6J6o9ZqY7k7qir54qH3q6j6|-19 13 21 og46y-BTnfQZ|-23 13 18 y-46ogBTmW1B|-27 13 20 mW9HjS1ISBAB
U0W6Jq666qB79qkM3q5qUUq66qJ6j|-21 13 23 xp1BqiBLzhLa
U0W6WJ966q7r77Br4sW6q6q6|-23 14 17 xR9RaQCKwi5C
U0W6Wj66qB7K8qKMq55qE4Uq66qJJW|25 13 19 YQHfmf5Cwb46
U0W6WjB6qKMqY7qGqhRqUq6JJ6|-5 13 15 ph8OmeDLy-Rg
U0W6WjBWqY7k7t54qRqWJ6|-35 11 21 vg1IpZ5EZQLa|-43 11 20 y-5EpZ46zx52|-43 11 19 pZ5Ey-46zx53
U0W6Wo66qKK8qKMq55qE4Uq66qJJW|-11 12 16 jdRYfYTosk1B|-16 12 16 skFNzs5CwbAH|-26 12 16 me5CwUAHfH8H
U0W6WqB66Jrk7957i8Urj6Jqj|7 11 20 rj1IzsaJZSIS|-46 11 16 zsSZy-1IoYZg|-77 11 18 zh1IdTBTy-Tc
U0W6qW66qB7KqXMq55qE4qj6qJJ|0 12 13 -j1BYQHAskFN
U0W6qb66qKKqI7MqIqE4qj6qJJ|8 13 20 qaRawbA2scTc
U0W6qm6qoqksHUqWq6q6|43 12 22 zq1IpZSZjZKS
U0WW6W69ZXl7k7s35V4jTqJW6|-13 12 15 og46|-23 12 20 y-46og8OpZOW|-31 12 18 pZQZjZ1IvpIZ
U0WW6j66qKMqM87qGqhRqUq6JJ6|-19 12 17 Yf46y-8Oph67|-22 12 14 y-46Yf8Oph54|-23 12 18 nf46y-8GmWDT
U0WW6j66qKMqY7q93qhRqUq6JJ6|-8 13 19 Yf8Oy-46phRA
U0WW6j66qKYq977qiMT4rEq6JJ|-41 10 15 -j46ph|-149 10 18 rjcKph46jbSb|-177 10 19 qz8OaR46tlcV
U0WW6j66r8m974sHrJq6j6|-20 13 24 gPQryr3Hry46|-563 13 23 nXQZgPZuog46|-611 13 19 pZQXwU46xjXg
U0WW6j96r8g957uW6r6|-16 11 16 PB1BoY46vg3H|-43 11 12 xq46PB1B-lLR|-44 11 21 mW3OwpOH-lLR
U0WW6j96r8g977sHUqWq6j6|0 15 24 jSBPgPQryr3H
U0WW6j9Zq7L7T75r5qHr66q6j|10 12 14 mWBPWP46-j1B|-1 12 15 PB1BmW46-q8G|-16 12 16 xh8GPB1BmW3O
U0WW6j9ZqY7T77sIV4gWqJW6|-37 13 20 mW8GPB3By-46
U0WW6j9ZqY7T77sUI4qRq6JJ6|-23 14 27 PB3BjSBAqP45
U0WW6j9ZqY7k7qir54qJ3r66|-10 12 16 og46y-54vp3A
U0WW6q66qZLqKqiZq3HqJ6r66|7 13 18 xq3CqCJCjScK
U0WW6q66qmqY4q9357qHr66q6j6|-2 11 14 wpXgng1Bxq46|-3 11 14 y-RgngKYSYXg|-55 11 18 xV46wpXgngDL
U0WW6q69qk8qKMsIH5q6TqW6|1 15 21 jdTctlcVkcVM
U0WW6q99s3Rq8r4rJq6JJ|-35 13 24 yx46PB1BSbCJ
U0WWm666sMKuj|80 12 13 zP1I-j6Cy-46
U0WWmWq7Xs9I5qHr66q6|20 11 23 zh6Lrj46-lAQ|-3 11 19 xh6C-j46wpAQ|-7 11 18 aS6C-jBJmeXg
U0WWq666qK9qkMqIqUUq66qJq6|-24 15 19 wU3HjdTKqaRa
U0WWq69Zqkk7t54qTr66|-17 15 23 pZ6Ly-46og3A
U0WWqJ6qms9757qiqJ46q6|-38 14 15 -q6Lqb9PbKDK
U0WjJ9666kkq775r4sW6q6q6|-109 13 24 wi9RaQ3AQh1B|-120 13 24 oYKRYR3RxR9R|-132 13 19 mW3RxRKRakPX
U0WjJ966q7q8k75r7qHhq66q6q6|-64 13 15 mWPXgaLakaCK
U0WjJ966q7q8q75q57XqHhJW6q6q6|-75 14 20 gaLakaCKwi9R|-360 14 23 gv9RzqEMwi3A|-412 14 20 gq3RxR9RqbRI
U0WjJ966q7r775r8qHr66q6q6|-101 15 27 gaCKwi9RaQ3A
U0WjJ9rlXr7Iq5i4WW6rJ|8 11 17 vpCKeXOXu090|6 11 22 eXOXu090vpCK|5 11 23 ogCKzhAQy-5C
U0WjJJ6q7q8q77MriV4gWqJj|-30 12 28 ph1ItlFVjSIS|-31 12 19 jS1BphBSnSCK|-31 12 23 zq1IjSISnSCK
U0WjW69WXl7T77s35V4jWqJW6|-22 16 19 Pq5Ey-46pZLa
U0WjWWqk8grI9r4qJ6r66|41 11 14 y-a9oY5Cvg46|24 11 20 oYAIPW3Hvpaj|16 11 16 vpa9y-8Ozy5C
U0WjWrlgrZr4qWr66|48 12 15 pZCKy-AQoYQZ
U0WjZ6Jq7X8q7gq5qVUq66qWj|-5 13 22 UdFNqiEUdkLV|-9 13 21 qiFNUd1IvpEU|-11 13 24 vpFNUL3Lqi1I
U0WjZ6Jq7X8q7r5GqV4qJ6qJj|9 14 18 zqBRog5Ctl1B
U0WjZ6Jq7X8q7r5r54qJ3r66|-13 14 19 oYQZiZ5Cvg46
U0WjZ6Jq7X8s57r54q663r66|-15 12 13 iZBRy-5CxW1B|-77 12 23 xZEUtl1IZx76|-141 12 15 y-Ziwi5Cvg1I
U0WjZ6qXlq7r5qVUq66rW|3 16 19 wUCKqi5CvpFN
U0WjZ6qXlq7r5r54qJ6rJ|-4 14 21 oYCKvgQZiZ5X
U0WjZ6rYk7tU5qgqW6|2 12 19 og1Iph|-6 12 19 y-CKog8Oph5C|-6 12 19 phCKy-5CqaBJ
U0WjZJ6q7X8qKqV5r54q666rJ|0 13 16 YRKRzh5Jvg46
U0WjZWq7X8s55rHq66rW|-5 12 16 qi5Xvp46meXC|-7 12 17 vg5XwpXgpgLa|-16 12 17 meAQqiQZiZBR
U0WjZWq7X8sIGqhqJqWj|7 14 18 qiAQvp1ItlBR
U0WjZWq7XrYiGqV4qJ6qJj|8 12 15 bU5CUC3CoYAQ|-28 12 23 skAQzsQZb101|-35 12 19 vgVbib5Xxh3L
U0WjZqklsIGsJqW|-3 12 17 qiBJ-jEMzq5E|-6 12 17 -jLVbpAQqiVL|-10 12 16 mWAQqiEM-j5E
U0WjZqklsIrHqJrW|-3 13 21 wbLVbpAQqiCK
U0WjZqksLiGqhqJqWj|-2 13 21 bwCKoYVLvgBR|-3 13 22 bpCKoYVLqiAQ|-14 13 22 bUFNUpCKoYAQ
U0WjZrlkrIrHqJrW|19 12 18 qaLazPEMy-5E
U0WjZrlkth5qjqj|-3 13 17 zsAQphCKqaBJ
U0WjZskrI8r4qJ6rJ|11 12 16 zPAQy-QZxZCK|-27 12 21 vg8GmWPXga9a|-27 12 21 vpaJmWPXWOEM
U0Wjj66qKK8qKMq55qUUq66qJq6|6 12 16 xf3AjdRYfYTa
U0Wjj66qKK8qKqV5ZqI4q666rJ|-5 14 19 xf3Avg1BYRKR
U0Wjj66qKMqY7qGqhRqWq6JJ|-21 13 20 -q5Qph46Yf8O
U0Wjj66qmqK87sHijgWj|-64 14 22 ph5Cwi1IgRKR
U0Wjj6qXYqKrZqU5qgqW6|-4 12 15 oYCKxf3HphHf|-7 12 16 phCKy-5CoY46|-10 12 16 tlcVphCKy-1B
U0Wjj6rLq77qiZqI4qJ6rJ|7 14 22 ZQ3Ovp1Imecj
U0Wjj6rLq7Z4qKqHrJq6q6|-46 13 23 zP1Bxq8GPBTB
U0Wjj6rLq7hqKMhrJq6q6|-69 12 13 zqcTqP1Bxq8G|-127 12 24 zP1IrjajPI9I|-202 12 23 rjajUj8Gtlcj
U0Wjj6rLq7qV57ZqI4j6JrJ|-51 12 15 iZQZtlcjxj1I
U0Wjj9WqY7T77qir54qJ6r66|-17 15 18 Pq5Ey-46vp3A
U0Wjj9WqY7T77sUI4qWq6j6|-37 14 15 PB3Bph5Ey-46
U0Wjj9WqY7T77t54qRqWJ6|-40 15 21 PB3Bog5EpZBA
U0Wjj9rLg77t54qWr66|-32 14 22 Pq1IpZBTZQCK
U0Wjq666Jrk7957i8r4qJ6Jqj|-20 13 15 jd3Bzh1IdTBT
U0Wjq66Wq78KkMsIH5q6TqW6|-3 14 18 oY1By-AIYRKR
U0Wjq66qk8qKMq55qUqj6qJ|-8 12 19 -j1BjdRYdTKT|-19 12 18 YRKRwbAQqi1I|-20 12 18 qi5CYRKR-q46
U0Wjq66qk8qKMq55rHq66rW|-7 13 18 vg1BYRLRgRKR
U0Wjq66qk8qKMqIr54qJ6rJ|-11 11 21 zhLay-1BoYAI|-16 11 22 oY1BvgAIxf01|-27 11 17 zqAIjdTadjFN
U0Wjq66qk8qKMsIH5q6Wqj|-14 13 22 oY1IYRKRzsFN
U0Wjq66qk8qKqiZqI4qJ6rJ|-8 14 19 oYAIvg1BtlcV
U0Wjq66qk8qmq75qUUq66qJq6|-3 11 17 qiAQzY5Cy-46|-39 11 19 jSAQqi1BzYQZ|-39 11 17 xW1BWY8GwU5C
U0Wjq66qm8qK7t5qhr6|-121 12 17 og1IpZ5JwU|-128 12 20 qi5JzqAQia|-149 12 19 nfFVqi8Gzq1I
U0Wjq66qmqY7qGqhrJq6j|-13 12 19 xjAI-q5CpZ46
U0Wjq66qmqY7sHIqJJq6|-10 12 15 -j5JiaRgngAQ
U0Wjq66qmqY7sHijjW|-22 13 19 -j1IzsRgngSa
U0Wjq66qmqY7tIjgqW|-22 12 15 -j1Iy-SajyFV
U0Wjq68sX59q5sj6|35 10 16 YR3RxRCRme1I|27 10 16 -j1IYRCRme5C|20 10 19 vgRZqaTMgRMa
U0Wjq6jqLKkMsh5qgqW6|0 12 24 oYCKy-AIphRY
U0Wjq6rLqKMqIqVqj6|-35 11 19 wbCKqiAQzhTh|-35 11 19 xf32wU1BULBL|-36 11 19 -jCKxf32wU1B
U0Wjq6rLqKMqIr5qW6|-11 13 15 -jCKzhTMoYRY
U0Wjq6rLqKMsV4qWrJ|-18 13 19 oYCKpZAIxf3H
U0Wjq6rLqKMt5qgqW|-9 12 20 -jCKoY1IpZ
U0Wjq6rLqKqiZiqj6|-3 12 15 xf1BwbCKvp5J
U0Wjq6rLqKqiZqUqJrW|11 14 17 jScKskEMzsAI
U0Wjq6rLqKrZqI4qWrJ|-17 13 19 pZ1BzqCKoYAI
U0Wjq6rLqKrZqU5qjqj|-4 13 16 zsAIjScVpZ1B
U0Wjq6rLqmqI7qHr66q6|-126 11 20 rjCKscTMcULR|-148 11 20 tlFVwUCK-q5C|-169 11 18 -qCKtl1IscTM
U0Wjq6rLr3qKMq5qj6qJ|-156 11 16 xp1IvgahzhIX|-165 11 16 zqcq-qahoh3R|-208 11 20 rjaj-j1IogFN
U0Wjq96s3XRLr4rJq6JJ|-31 13 24 VS5CyxAIPY46
U0WqJ9qXr7rIqeqjqj|3 12 16 mWPXwbCKqa6L|-9 12 20 qaCKwi6LvpAQ|-16 12 21 vpAQZQ6LnX
U0WqJ9qXr7rIrHqJrW|12 12 21 qi6LoYPYzYCK|12 12 21 mWPXvp6LoYEM|11 12 21 vp6LpfCKqi5C
U0WqJ9qXr7tV4qWrJ|28 12 16 zq6Ly-BJmW|21 12 15 nfCKoYPYfYAQ|9 12 22 oYPYzYCKpZ6L
U0WqJ9qXsi5sWJ|1 12 19 veCSXPGPePBR|1 12 24 vgCSXPGPgPBR|-3 12 17 qiCKpZ5Xwp1I
U0WqJ9sX7rIqVqj6|18 13 14 -jPXqi6LzhCK
U0WqW6qkqTrZr4qWr66|32 13 21 PqajqjBRy-CK|23 13 18 PWCKy-ajxj3d|9 13 22 vgajxjBRPWCK
U0WqWqZ7tIsj|39 15 18 qaGzyzBRxqRa
U0WqWsgrZsjr6|30 14 22 -j6LpZCKvpa9
U0WqZ6Jq7XqKr5GqhqJqWj|49 13 17 vg6LgP1Gqi5C
U0WqZ6qXr7rIqHrJq6|24 12 16 -j1IpZQZjZEM
U0WqZ6sX7tU5qjqj|3 12 20 zs6Ly-CKph5C
U0WqZJqKrKtH5qjqj|-8 12 15 zsCKnfAQwn6L|-8 12 17 nfAQzsCKwn6L|-21 12 23 pZCKnf6Lwn1B
U0WqZWq7XsV5sW6|44 11 12 vpAQogQZgZ|36 11 17 vg5Xxc3LwpLM|26 11 19 zh6LvpAQog1I
U0WqZWq7XsVGsJqW|6 15 20 -j6LqiLVbU5C
U0WqZWq7XsVrHqJrW|5 17 25 wb6LqiAQzq5C
U0WqZWq7XsiqHrJq6|12 14 24 pZ5Xzh6LrjAQ
U0WqZWq7rXqI5sW6|8 12 27 ZS1I-j5XvpBJ
U0WqZWq7rXqVr5qW6|16 12 17 -jSajpDTzqBR
U0WqZWq7rXr5qVqj6|-57 13 17 vgSb-jbipZEM
U0WqZWq7tkq4Iqj6j|-57 12 15 -j6LpZ5Xzh46|-144 12 21 xcbipZ6Lcl1I|-151 12 23 xq6LpZbiwi5C
U0WqZWqkq7rIGsJqW|6 13 20 og6L-j8Gqi5C|5 13 17 qiAQ-jQZiZ6L|5 13 15 -jAQqiQZiZ6L
U0WqZWqkq7rIqVqj6|10 12 16 -j6LqaLazPAQ|3 12 18 wb6LqiAQ-jQZ|-1 12 19 qi8G-jAQmWPX
U0WqZWs3Xsiqjr6|114 12 16 -jSajZ8GPqAQ|56 12 19 Pz6LoYBRYR1B|44 12 21 ia9a-jAIPW3L
U0WqZWs5XuJ|62 13 17 qi8G-jSajZGP
U0WqZWs7XqiqIqjJ|58 13 18 -j9apZavuvSa
U0WqZWs7Xqir5qW6|51 13 18 zPAIPWBR-q1B
U0WqZWs7Xt45qjqj|30 13 19 zs6Ly-BJpZSa
U0WqZjkrkqIrHqJrW|26 13 17 skCKoY6Lzs5X
U0WqZjkrkqVqHrJq6|236 15 23 aT6L-jCKTK1I
U0WqZq6Xs7sU5qjqj|50 12 16 tlCKpZFNoY6C
U0WqZqkt5sj|-2 14 24 vgCKpZ6L-j5X|-4 14 19 -j6LskCKzs5C|-7 14 18 qi6LvgCK-j5X
U0WqZqktVsj|16 14 19 vgCKpZ5Xxc3L
U0WqZqktisj|-41 12 17 pZCKqiEUvgUb
U0WqZqkuiqj|-9 15 18 -jCKwn6LqiAQ|-10 15 19 wnCK-j6LqiAQ|-20 15 20 pZ6L-jAQqiCK
U0WqZqkv4sW|8 13 20 qaCK-j6LaSLR
U0WqZqkvht6|-2 14 19 pZ6LwbLVbpCK
U0WqZqkw5qj|-10 13 18 -jBRzsCKoYRY|-110 13 18 rjCSph1Izs6L|-135 13 25 qa9a-jAQzs6L
U0WqZskrIsj|19 14 18 -j8Gvp6LpfCK
U0WqZskrVsj|40 16 21 zP9a-jAIPqBR
U0WqZskrisj|-17 10 17 qi8G-jCKnf5C|-23 10 18 -j9jqj8GmWPX|-34 10 18 ph6NqaCK-j5C
U0WqZskt5qj|6 15 20 pZCKqi8G-j6L
U0WqZsktVqj|12 15 25 -j8GoYPYzYCK
U0WqZsktht6|17 15 27 pZ8GmW6LWPGP
U0WqZuV7r5qJJ|-7 13 19 gX8GveCSXPGP
U0WqZukVr5qW6|21 13 19 meCKeX5XogXC
U0WqZukrV4qWrJ|19 15 16 pZCKzh6Ly-AQ
U0WqZv7IsJJ|-29 12 20 vg6LzYCKphBR|-72 12 20 xoBRaR3R-jRK|-83 12 21 ph1GhY9a-ja9
U0Wqj666qZqK7r7q44r6qJq6|-70 12 17 wb8Gqi6Lzq5J
U0Wqj66qKKqXMq55qUqj6qJ|2 12 17 -j6Lxf3Ask5C
U0Wqj66qkqXMqIr5qJ66|-16 11 13 zhThxh3UhP1B|-23 11 13 xf3Awp6L-jLa|-25 11 14 -j1IzhTMtl5J
U0Wqj6r9qK7tH5qjqj|37 16 22 zs6Ly-EMpZ1B
U0Wqj6sX749t5qjqj|6 10 16 oY3A|5 10 21 vg6Lph1BqaRa|-3 10 16 qaRavg1BSBTB
U0Wqj6sX7Msh5qjqj|-7 14 16 zs1IpZ02y-CK
U0Wqj6sX7rZqU5qjqj|15 12 15 jScToY3AxW1B
U0Wqj6sX7tH59qWqj|780 15 19 zlFVoYRYxW1I
U0Wqj6sXZ4qKsjrJ|-48 12 28 zP1IPI9Ixq3Z
U0Wqj6skMqIsW6|-22 13 20 qiCKzhTMxf
U0Wqj9WqkT77t54qWr66|-28 14 20 Pq5EpZ6Ly-3A
U0Wqj9sG7r75qHrJq6j|-38 13 20 PB3BgqZhohBh|-551 13 16 mWZgpg3A-j1I|-553 13 24 PYZgpgCK-j3A
U0Wqj9sX7tH5qjqj|-7 12 18 jSBTqaRazP1B
U0Wr66qkqXMq55sW6|-7 13 23 vg6L-j1BYRKR
U0Wr66qkqXMqiqVqj6|-42 11 17 -j8GphAQvp6L|-59 11 17 phAQsk1Izs6L|-60 11 13 vgAQzP1B-j5J
U0Wr66qmqX5uW|76 13 17 -j6CwbAQvg1I
U0Wr66qmqX7qVqUr6qJ|38 13 15 ZSRZgPAQqi8G
U0Wr66qmqX7qVqVqj6|67 12 19 ZSAQ-j1IwbDL
U0Wr66qmqX7qVr5qW6|42 12 20 ZS1I-j6CvpCM
U0Wr66qmsK57qiqJ66|-33 12 14 -lKlsl6Lzs5J
U0Wr66sX79q55sW6|34 12 17 ZS6CYR3RxRCR
U0Wr66sX7rMVqgr6|18 12 14 tlcVnSRZogAQ
U0Wr66sX7rMqI4qWrJ|-12 15 20 tlcjxj1Ivg6L
U0Wr6JqkqK49qIsjrW|-1 12 20 Sj1IqiCSoYIX|-40 12 19 Sh1IogCSqi5J|-91 12 14 scT2Sj2coYCK
U0Wr6Ws7M7qVqVqj6|-36 13 18 pZCK-jUbibAQ
U0Wr6jrk4XqZuj|14 12 15 pZ1BoYBSZSRZ
U0Wr6jrkrXuj|-36 11 18 pZ6Lvg3BwU1I|-38 11 16 ogckrkCSqi6L|-39 11 15 sk1IzsCSphDT
U0Wr6sk49x6|-16 13 19 pZDLSj1IqiCS
U0Wr6sk4ZwW|17 14 29 scDLcVLSoYCK
U0Wr6skMqisj|-44 13 18 qiCK-j5Cnf8G
U0Wr6skrI9sW|-48 13 16 skCKzs6Log1I
U0Wr6skrZsj|-251 12 23 pZCKoYRYxW3B|-259 12 13 oY1IpZCSZSRY|-279 12 17 zs6LoYCKxf1I
U0Wr6t49q57sWrj|-4 12 18 xf1Bf9BS9P3B
U0Wr6tMq75sW6|13 13 22 -j8Gvg6LqiAQ
U0Wr6uV7ZqUq6rj|-13 13 17 jSFVtlcTxf1B
U0Wr96sX7tIqgqW|70 15 20 sRBIRjDTog5Q
U0b6qW66qKKqI7MqIGe4qj6qJ66|28 13 19 qi6Lzq5C-j1B
U0jJ6W666qB7Yq977giqH5qj6q6j|-1 13 20 xpRaWf1Bha8O
U0jJ6j6Bqk8q97qVrI4q666rJ|-15 13 24 meRYzY46y-KS
U0jJ6jmbl7kr5Gq5Uq66qWj|-41 11 16 xfBJqi2KZQKf|-46 11 14 vpHnqaBRaSLV|-62 11 15 xoQZgZ1IqiBJ
U0jJ6q666JoLq9775KqVq5ij6G6qJ|80 11 13 vg1IwUVclc7_|29 11 21 cUL6xjAI-q6C|15 11 16 yz1IvgICxq46
U0jJ6q66q8MOqXriigJJr6|-33 11 17 ph1Ivg2K-j42|-37 11 21 vgLMxj2Tjk1B|-44 11 19 -q1Iy-LMvg2T
U0jJ6q66r8q9B4ujrJ|49 10 25 Sj2c|-33 10 22 SY46|-45 10 22 pZQZSj1Izq2c
U0jJ6q66r8qO7riIqJW6q6|32 13 15 xRLRwp1Iyw2B
U0jJ6q66sY7riIqJW6q6J|25 12 23 wp2Kyw1Bxy42
U0jJ6q66soq9XqHr61q6JW|-57 11 13 wp1Iyw2KqP42|-66 11 19 qPSPzP2BwpBP|-166 11 25 qi1Iwp2TzP46
U0jJ6q68qXOq9KqiqHU5qJGWj6|31 13 17 ph1IgPQHwULM
U0jJ6q6Bq8Mr7riigJJr6|-39 14 23 -qSavg1Iy-FV
U0jJ6q6BqXLq9KqGIqHUqWq6j6|13 13 16 y-46tl8Ozy1I|1 13 18 tl2KYf46y-8O|-2 13 20 phAIy-8OmeFN
U0jJ6q6BqZLqK7s5V4gWqJj|-115 14 24 pZSajpAIoYFV
U0jJ6q6BqZLqKqi7q5V4gJ6qJj|-116 14 17 jpAIoY2KtlFV|-120 14 23 jS46oYAIvg1B|-163 14 18 j-46oYAIme8O
U0jJ6q6BqZLqKqiqgHqJ6r66|-18 13 24 hq46y-54qh1I|-19 13 17 xq1IvgIXgPXh|-24 13 21 wiLcxqciriAI
U0jJ6qJr8q9KqGIbs1qWJ|22 13 20 phBJ-jdc_-
U0jJ6qJrBrU9VLiUj666q6q6|44 13 25 gXLuzqBJy-uL
U0jJ6qLrBq9KqiqHU5qJJWq6|41 12 14 zsBJy-FNmW8G
U0jJ6qLrBq9KqiqHUqWq6q6|15 11 13 gWBJzq1IogLM|13 11 19 pZSZwULHgWHX|6 11 22 phFNzq1IgPQH
U0jJ6qOr8ZkqiiHUWjq6q6|-3 13 17 zqOgpgBJqh1B
U0jJ6qOr8q9KqGIr4qWr66|22 12 13 y-BJogQHzy2c|11 12 20 vg46y-BJzy1I|7 12 16 phBJy-8GogQ8
U0jJ6qOr8q9KqiqHUqWq6q6|12 13 15 zY46y-BJzy2K
U0jJq666qBXqM5uj6|6 14 22 xq2BRKBKqP1I
U0jJq666qKBqkqi7qHIqW6q66|-54 12 14 xp1BmW6CrjBL
U0jJq66ZqkOI7t54qJ6rJ|-22 13 19 vpOQia6LaR46
U0jJq66Zqko7t54qH6q6q6|-26 13 20 meQAoY6LnXRY
U0jJq6mbr7gq5qVqj6qW|119 12 17 qiHnvp1I-qBR|118 12 20 -j1IqiHnvpFN|75 12 21 vpQZgZEZqiZE
U0jJqJ6qXOq9KqiqHU5qJJWq6|108 13 22 gRL3pZSZnXAI
U0jJqJ6qXOq9KqiqHUqWq6q6|103 13 20 gRL3nXQHpZSZ
U0jJqWrBq9KqiqHrJq6|12 13 20 -j6CgWBJog1I
U0jJqWrBq9Kqir4qWrJ|12 12 21 og1InXQHXPIO
U0jJqWrBq9KtIqgqW|39 15 25 qiAI-qBRpZSZ
U0jJqWsMKqGIbs6r6|24 16 19 xq6Lph1I-jdc
U0jJqbsMKqGIsjr6|33 13 19 -j6Ly-BJogQH
U0jWj6BsKr47qIqWRq6JW|2 13 15 weEMsk9Hzs29
U0jWj6WqY7o7rGq5Uq66qWj|-16 13 17 qi5Ezq1Ivp8G|-21 13 15 vp5Eqi46zq1I|-26 13 18 tl5Eqi46zqLa
U0jWj6rLbI7tHqJrW|-19 14 15 ogOQsk1InXQH
U0jWj6rLqB7sVUq66rW|-10 14 21 wbEMqi5Ezq46
U0jWjJqKYbkqV5qHr66q6|22 15 19 wpSZgRO3RL3L
U0jWo66qk8q77qiqVI4q666rJ|-25 12 17 zh5Jvp1I|-28 12 17 zq9Hy-1IgYRY|-32 12 18 vp9Hnf1Iwn29
U0jWq66r8qO4qksjrJ|-89 12 13 pZahSh1IvgRO|-108 12 26 rbajSj1IvgRV|-110 12 24 SY5QvgRTYiTS
U0jWq66r8qO7sVqW6|-14 13 17 vg5XwpRJmeXg
U0jWq66r8qO7tIjj|-46 12 17 -j1IvgROphSa|-183 12 25 rj2TvgRBqaTK|-748 12 17 pZR_ZSLc-j1I
U0jWq66sOKt1qWq6J|-55 12 20 nfQozhoIhaIH|-59 12 23 og1InXQJjiDL|-68 12 28 zh1Iog2K-q42
U0jWq66sXBqlqVqj1qWW|-52 14 25 haRavg5Xwp1I
U0jWq66sb7ujq6|-49 13 16 xjRQog1IzhFV
U0jWq66soqksW1qWW|-60 13 21 vg1IqaSagaIX
U0jWq6B6qlqU7q37sj6r66|-62 13 28 xq2KYh1By-42
U0jWq6BJqks47qIqWRq6JW|10 11 21 mWAQZf1B|0 11 16 rjAQweajqC5C|-4 11 25 skAQwe9Hzs29
U0jWq6Br8qI4qksjrJ|-6 13 22 zP43pZahrb1B
U0jWq6BsksIUjWq6q6|17 14 18 uv1BzqCKy-5J
U0jWq6BuU7qIqWWq6q6|5 13 21 mW1BzqCSy-5J
U0jWq6BukqIUjRq6JW|-5 14 21 jZEMmW5EZf9H
U0jWq6rLqOuW|7 12 15 vgROsk1IphCS|-9 12 19 -j1Iph2c|-13 12 21 phCSvg5XwpRJ
U0jWqJskqibs66|-418 14 20 yqdaqr5QpZQZ
U0jWqJsoqlseqWW|-48 13 20 phBRhaRavg1I
U0jWqOr8qVqXsj6|-95 11 25 -j1IzqISy-Sj|-118 11 21 xqLR-j1IvpEM|-199 11 24 zqCS-jSOogZg
U0jWqOr8qXqir4qWrJ|34 12 21 vgBRgRLRaRSa
U0jWqOshqlsjrJ|-67 15 30 xqCSphBRhaRa
U0jqW6qOr77qiGsJqW|-60 13 17 qa6LvgQZgRLR
U0jqW6qOr77tH5qjqj|-11 14 20 ph6Lvp1IqaCK
U0jqW6qoqX7tH5qjqj|16 14 20 oYRZzsCSph6L
U0jqW6qoqXshqjqW|20 13 16 sk6LphEM|8 13 18 -jCSqi1IzP6L|-3 13 27 qi1I-j6LpZCK
U0jqW6sBI7uj|-7 13 23 vpOQ-j6LqiEM
U0jqW6sBK7tH5qjqj|-1 14 23 zs1Iy-CSph6L
U0jqW6sXBuW|9 14 20 vgRJ-j1Iqi6L|9 14 21 -j1IqiRJvg6L|7 14 22 qi6LvgRJ-j1I
U0jqWBsX7tH5qjqj|8 15 17 zs1IpZQZjZ6L
U0jqWJqKrKqV5brj6|141 12 19 -jdazqBJy-1B
U0jqWOqKrKqiqHrJq6|65 12 19 pZBJwi
U0jqb6sX7tH5qjqj|0 13 23 zs6Ly-CSph8G
U0jqb6sXHqI7sWrj|-135 13 19 xW1BSjCSph6C|-135 13 18 SjCSph5Csk1I|-172 13 22 rb1BxWDLShCS
U0jqj6qbr7sHqjqW|7 11 17 -j1Isk6Lzs5C|6 11 16 sk5Czs1I-j6L|-6 11 18 qi1Ime2TnX6L
U0jqj6qbr7sHrJq6|32 12 19 pZSZgPJCxq1G|20 12 16 -j1IzY5Cy-2c|13 12 24 zY1I-jFNtl2K
U0jqj6qoqksHrJq6|23 17 20 -j1IzP8GPIKI
U0jqj6qoqkt4qWrJ|32 13 18 zq1Iy-2BogSa
U0jqj6sXbi57qiqJ66|73 13 19 vg6LtdUTrjTM
U0jqj6sb7uJ|3 15 22 vgRJ-j1Isk5C
U0jqj6sb7uj|14 16 23 vgRO-j6LzY1I
U0jqjB6sU7qKsj6rJ|-23 12 25 xZ1BrbBSbS2K
U0jqjBsX7qVr5qW6|28 12 21 ZSCS-jSJoY6L
U0jqjBskqV7sW6|-103 11 15 vg1IZRIZ-q2c|-121 11 22 wi6Lvg2czqSZ|-137 11 20 -q1IZRI3qgDT
U0jqjWqBXq7rIqVqj6|-38 12 17 -j5Evg6Nzq46|-38 12 18 vgAQph5EiaRZ|-40 12 23 sk6Lzs5E-j46
U0jqjWqBqkXq5IsJJ|19 13 17 bU1I-j2coY42
U0jqjWqBqkXqVqIqjJ|-53 13 14 bUFN-jNUwU1I
U0jqjWqBqkXqVqVqj6|-25 13 16 pZUbib1Iog2T
U0jqjWqBqkXqVr5qW6|9 13 17 bUFNpZNUvg6L
U0jqjjroku6|72 12 22 vgRSzq2cpZcq|21 12 18 -j2cvgRKxqKq|17 12 19 pZCS-j1Ivg5X
U0jqjqoqkrIsj|-24 14 19 qiEMzq5EpZ
U0jr66qoqX5uW|79 13 26 vgLTzhTK-jBR
U0jr66sX5BuJ|118 13 23 pZUTZS1IrbBJ
U0jr66sX5rOs6|173 14 19 -jdazqaTy-1I
U0jr66sX7q3Ibs6r6|102 13 25 -jdaYq1IvgaX
U0jr66siqkOs66|-195 12 24 skbkxq5Cyx6L
U0jr66sirOqXqJ66|-147 13 14 xq5Cyx1I-jdV|-544 13 28 -jksjds_~qdj5J|-719 13 19 tkd_pZ_a-qaT
U0jr6JqkqIrbsJ|156 15 27 skd3pZ5Eqa6C
U0jr6rBqXqVsj|78 12 18 ZSLS-jSK
U0jr6rBqXqiqHrJq6|135 15 16 -j1IgRL3pZBJ
U0jr6rBqXsHsW|81 12 18 -j1IqaL3
U0jr6rOqKqir4qWrJ|84 11 26 vg1ItdFVgP43|76 11 13 zqBRjSMsqjsl|72 11 21 pZSZog1I
U0jr6skOq5sj|930 15 21 wUSavg5XmeXg
U0jr6skqVorj|167 16 25 -jdCjS1ISjBR
U0jr6skqiBqhqWrJ|297 15 25 vgbLpZSZgRL3
U0jr6skqor4qWrJ|26 14 18 zqaMvgSajdML|-149 14 25 xqaqzq1Ivg5Q
U0jr6skrbUsW|127 13 18 -jdCqaAIpZBJ
U0jrB6sX5uW|90 13 17 pZBRZSCSzqST
U0jrBskqVsj|84 12 19 ZS1IvgISqa6L
U0qJ6J6Wr8X79Kqiq34rJq6j|-31 13 17 meBJ-jAIph46
U0qJ6JW6qXLXkqIqiU5j6WWq6|-39 12 15 zsOWwUFNUL3L|-41 12 15 mW46zs54jpSa|-53 12 22 xo46mW54nf
U0qJ6JjWqLK7kqIqiij6TWj|-41 13 18 qaBJmW1GnfGQ|-42 13 16 mWBJxo46-j2K|-44 13 15 -jBJmW2KYQ46
U0qJ6Jjkq8q9KqiqHUqWq6q6|114 14 16 jSQZSjZgpgLa
U0qJ6Jjr8XMKqiqHUqWq6q6|80 14 15 jS46pZQXzhBJ
U0qJ6W666qK7Lk9KqGIqH5HqJ6q6j6|-25 13 22 Yf8OmWPXgq1B|-377 13 22 gPIPYP2BmWBP|-504 13 29 YD4DmWPXgq74
U0qJ6W666qKYq977giqHrJq6j|6 12 13 aR46-qIRpZSZ
U0qJ6W666qKYq977qGIqHrJq6j|-28 14 26 aRIRYf29-qRZ
U0qJ6W666qKYq977qiqHrGq6j|4 12 16 gWQJph46-jRa|-4 12 20 aRIR-jRZgWQJ|-20 12 20 -l2lslLagaRa
U0qJ6W666r8q977qGqhrJq6j|-24 12 17 Yf46gW2crjQ-|-53 12 22 YP1B-jRZgq3H|-142 12 26 Yq46ph3Oyz1I
U0qJ6W6JqKYg9KqiqHrJq6j|14 16 32 PWBRaR46RJ54
U0qJ6W6mXl7kgq5qVUq66qWj|12 12 17 vp29qi46zhBJ
U0qJ6W6mXl7kr5Gq5Uq66qWj|8 14 19 qi46zqBJtl1G
U0qJ6W6mXl7kr5r54qJ3r66|-11 14 22 ZRCKoYKRYR46
U0qJ6WJ6q7M78qKqV5r54q666rJ|-7 14 17 zh46y-1BYRKR
U0qJ6WWq7lq9KqiqHUqWq6q6|122 14 25 jS46pZQXwUFN
U0qJ6WWr8k9KqiqHUqWq6q6|179 13 23 zPAIPW3Ay-46
U0qJ6WWr8q9Kq7Vq34rJq6j|33 12 20 gWQCpZ1I-jIZ
U0qJ6WWsMKh7Yq3rWq6j|52 14 18 -lQCfR1IRaBR
U0qJ6WZskh7Yq3qHq6q6j6|85 11 15 fR1IRaBRajIZ|-18 11 17 xcBRcECLENAI|-83 11 26 pZBRZS2lslAI
U0qJ6j66q977LqXq53IiHUW6Wq6j6|-11 15 22 y-46ph54tlFN
U0qJ6j66qIYq9KsHrJq6|56 13 24 I929zP1I-j02
U0qJ6j66qK7Lq9KqGIqH5qj6q6j|-16 12 17 -j46mW54y-1B
U0qJ6j66qK7Lq9KqGIqVHqJ6r66|2 11 18 vg46tl8O|0 11 13 Yf2c|-18 11 16 y-2ctlcVscVM
U0qJ6j66qK7LqXq93IqHUqWq6j6|-7 12 19 y-9PYf46ph8O
U0qJ6j66qK9LqKqV57q14IqJ66q6J|-23 13 25 YR46wp8G-qFV
U0qJ6j66qKYZX7qiiH5q6T6q66|-50 12 16 skFNzs46-q2K|-55 12 22 -j1Bsk46nXOH|-64 12 20 tl1BscOgpgRa
U0qJ6j66qKYg957sHrJq6j|-28 14 25 RI46-j9IPYSa
U0qJ6j66qKYq55qTqhr66KWj6|98 14 21 _-IRgR2KwUKR
U0qJ6j66qKYq95qT5qUXqJ6q6j6|87 13 27 ZQjs_-IRgR46
U0qJ6j66qKYq95qTKqHUqWq6j6|-6 15 18 pZQXjSIRYf46
U0qJ6j66qKYq977qGIqHrEq6JJ|-82 13 14 Yf2c-jRZgx8O
U0qJ6j66qKYqIqM357qHUqJ6q6j6|6 14 19 jSIRYf1IwU3O
U0qJ6j66qZ78q77sIV4gWqJj|-14 14 19 pZ46zh9Hy-29
U0qJ6j66qZLq774qVsj3r66|-24 12 14 qP1BSB2BPB3B
U0qJ6j66qZLqKqi7q14IqJ66q6J|0 17 9 wpJC-l1IlbIO
U0qJ6j66r8q957uW6|-21 12 19 zP2BPB1B-jSa
U0qJ6j66r8q977qGqhUqWq6j6|-7 16 19 YP2BjSBPgPQr
U0qJ6j66r8qK4q9357qHr66q6j6|3 15 27 Yf1Iy-FNrj46
U0qJ6j69qKYqK7qIqh5Hq66qJq6|-43 13 24 YRIRjSRZxW1I
U0qJ6j69qKYqKTi1rHq66qW6W|-16 12 19 qi3Ovg46me
U0qJ6j69qKYqKqV1qUUq66qJJW|-15 11 16 YRIRqi46zq1I|-26 11 15 qi1GZxGAwp2T|-41 11 22 wb46qi3Ojp2K
U0qJ6j69qKYqKqV573qVqJ66qJ|-24 11 16 vg46bkFVme2K|-33 11 15 -l1Bvg46meRY|-42 11 15 vp46me2K-qRY
U0qJ6j69qKYqKqV57q14IqJ66q6J|-35 12 18 YRIR-l2lf91B|-60 12 16 -l2lsl3Bwp46|-62 12 25 wp46YRIR-q1I
U0qJ6j69r8qK7sH5Hq66qJq6|-56 13 16 jSRZxW1IgaLa
U0qJ6j69r8qKTq1qUr66q666|9 13 15 yw1IZW2KzY46|-1 13 21 zP1IULCLZQLg|-2 13 22 ULCLZQLgQg46
U0qJ6j69r8qUqXqU5qW6qJq6|-73 11 24 xW1ISI9Igx46|-336 11 22 SjZgng3Axo2c|-396 11 18 xoZgng3ASj46
U0qJ6j6Zq7L7k5r5qHr66q6|10 14 24 -j46zhCKy-KR
U0qJ6j6Zq7L7s45qHr66q6q6|1 13 23 zq1Iwi46xpJR
U0qJ6j6ZqY7i7t54qJ6rJ|-32 13 17 zP2BoY46y-BP
U0qJ6j6ZqY7k5r7qHGqW6q66|-97 13 19 xp46yw3OiNai
U0qJ6j6ZqY7k5r7qHr64q6q6|-67 12 21 qk2cxp46kaLa|-106 12 20 mW46qkCKRJ1I|-116 12 20 wUFNUi1Bqk3H
U0qJ6j6ZqY7k7qiqVU5j6Wqj|-16 11 16 ZQ46zs8Oy-1G|-18 11 14 zs46ZQ8Oy-1G|-35 11 18 wb1IzsLay-46
U0qJ6j6ZqY7k7qir54qJ3r66|-37 15 20 y-46oYQZiZ2c
U0qJ6j6ZqY7k7qirH5q6TqW6|-16 15 21 og46y-9Hwb29
U0qJ6j6ZqY7k7rIqV4qT6qj6|-54 15 18 pZ46og3AvpL4
U0qJ6j6ZqY7k7rIqh5qW3qW6|-52 17 22 ph46y-1Iog54
U0qJ6j6ZqY7k7sIV4gWqJj|-34 13 17 zq46y-1IjS3J
U0qJ6j6ZqY7k7siH5q6TqW6|-44 13 19 y-1IwbLVbwDT
U0qJ6j6ZqY7kqi7qIV4g6JqJj|-56 13 22 iZLVsk1Izs46
U0qJ6j6ZqY7q7qhrVq6TqW6|-30 10 13 y-46Zf1Ivg2T|-30 10 15 Zf46y-1Ivg2T|-42 10 19 vgCSZfRZgW3A
U0qJ6j6Zqkkq8V5qIhg6JqJj|-59 12 17 sk46zs1Iy-2c|-70 12 17 ph1Isk46zs2c|-82 12 23 ve1IskIZjZEZ
U0qJ6jJq97Ys5Kq44qjqWq6|-6 12 20 pZahxh1GwUBR
U0qJ6jJqKYZkqiiH5q6W6q6|-58 13 25 wpBRskFNzs46
U0qJ6jJqKYq9KqiqHUqWq6q6|84 13 15 jSQZSjZgpgLa
U0qJ6jJqKYq9qi47qHqjqWq6|4 15 17 ZfQCphahqaBR
U0qJ6jJqKYqXq93IqHrJq6j|-53 14 19 -q46meXOnXOH
U0qJ6jJqKYqXq9I5qHr66q6|53 13 26 ZSLaxZXgngBR
U0qJ6jJqKYqXq9VqHiqJJW|-46 14 18 meXOzsBRaRIR
U0qJ6jJqKYqXqIr5qW1qW6|0 13 17 -jBJqi46zq54
U0qJ6jMqKYqXqIr5Hq66rW|-13 14 17 sk46zs54y-C5
U0qJ6jMqKYs5Kq44qjqWq6|6 13 21 phBRYRahqaIR|-5 13 19 pZBRYRIRwb46|-6 13 16 sk8OphahxhBR
U0qJ6jmqY7k5sUr6qJ|16 15 16 qaBJtd8GmWCK
U0qJ6jmqY7kgq5qVqj6qW|-20 11 16 qiBRvp46-jLa|-29 11 18 vpQZgZ3H-j1I|-32 11 17 ULELqi3AtdBR
U0qJ6jmqY7kqiqhijjW|-10 13 14 zs1Iph46wb9H
U0qJ6jmqY7kr5qVUq66rW|-16 13 18 ZQ8Owi1GiZ46
U0qJ6jmqY7kr5r54qJ6rJ|-15 14 22 ZRBJvg46iaCK
U0qJ6jmqY7ktU5qgqW6|-17 11 15 og46pZ9Hy-|-17 11 13 y-46ogBRpZQZ|-36 11 19 oYBRxW1I
U0qJ6jmqY7s45sW6rJ|-14 12 17 vg46Zf9Hzh29
U0qJ6q666JqLq9775KqVq5ij6J6|84 13 16 zs3Jvg1IwUIC
U0qJ6q666JqLq9775KqVr5q6G6qJ|65 11 19 vg1Iph3JwUIC|62 11 20 ph3Jvg1IwUIC|21 11 18 meEMpZQZTMVc
U0qJ6q666JrZ7I57k8qTHqJ6JqW6|78 10 14 jd1Iy-aU|49 10 15 y-Vdzy2Tvp46|-13 10 21 xq2TjdTcrj46
U0qJ6q666qlq97755uJJ|167 13 16 UL46pZSZwU34
U0qJ6q666qlq9775sIij6W|62 12 20 sc1IzsFVvg3J
U0qJ6q66WkLKZKqGIqHUqWq6j6|-6 12 17 me46ph1Itl8G|-6 12 17 ph46meAIy-8O|-11 12 16 tl46meAIph54
U0qJ6q66WkLKq7qIqiU5j6WWq6|-38 14 18 zs2Bwi8Oy-46
U0qJ6q66WkLKq7qIqiij6TWj|-32 13 20 qa8OmW2Knf1G
U0qJ6q66q8Mr7qGqIijJJr6|-39 13 16 Ym3Lph1Ivg2K
U0qJ6q66q9KLqXq5ViHUW6Wq6q6|-14 15 24 zY1IphIZtlAI
U0qJ6q66q9KLqXqGIiHUWjq6j6|4 13 17 y-46phAItl54
U0qJ6q66qXLZkqiiHUWjq6q6|-14 16 25 nXOHzYAIph46
U0qJ6q66qXLq9KqGIr4qWr66|-16 14 16 phAIy-2ctlcV
U0qJ6q66qXLq9qHX5r4Ij6WJq6|55 13 25 aS3CWQJQzYFN
U0qJ6q66qXLqXq93IqHrJq6j|-6 14 20 -qAIYf1By-46
U0qJ6q66qXLqXq9VqHUqWq6q6|-13 15 25 zYAIy-2cph1B
U0qJ6q66qXLqXqIqiij6WW|-33 13 21 -j8OmW46zs54
U0qJ6q66qXqZqHX5LqUqJ6q6q6|63 12 22 tlcLaSLRzY2K
U0qJ6q66qZ78qKqVrI4q6JrJ|-7 16 22 pZ9Hzq29nfLa
U0qJ6q66qZ78qKqVrijgqW|5 12 14 pZ46-jAQYRKR
U0qJ6q66qZ78qKqir54qJ6rJ|-10 15 21 oY9Hzq46y-54
U0qJ6q66qZ78qKsIV4jWrJ|-9 16 17 pZ46wn1Bzh9H
U0qJ6q66qZLqK4qVsj6rJ|-42 13 20 vg46wUAQSj1I
U0qJ6q66qZLqK4qisjrJ|-25 16 21 pZLavpapwp46
U0qJ6q66qZLqK4sVqj3r66|-37 14 23 hZ46vg1BSB2B
U0qJ6q66qZLqK7q5qVqj3r6|-97 13 20 qi46oYAIYQJA
U0qJ6q66qZLqK7s5Vq3WqJ|-85 13 14 oYAIzq3Cph
U0qJ6q66qZLqKqhGsJqWj|-60 11 14 bJ3Jqi46oYAQ|-105 11 17 bUAQZj2Kvg46|-114 11 18 xw46bJ3Jqi54
U0qJ6q66qZLqKqiqgqj6r6|-20 12 18 -j3CwiLcxqci
U0qJ6q66qZLqKqirHqJ6rJ|-18 15 23 oYAIvg46YRLR
U0qJ6q66qZqk4qV8sW6rJ|-25 15 16 vpapwp46zq2T
U0qJ6q66qZqk4qVsl6q6q6|-26 12 17 wp46zq1BSjBL|-56 12 18 xp46zq1BSB2B|-125 12 14 yp46py3CzqJS
U0qJ6q66qZql7riijJJ|-30 13 21 zYRHYm1Iph3C
U0qJ6q66r8q957sHrJq6|11 14 29 -jSapZQXjSLR
U0qJ6q66r8q957t4qWrJ|48 12 15 jS3RSj2cvgRK
U0qJ6q66r8q95r7qHUqWq6q6|9 14 18 pZQXjSLRwpRL
U0qJ6q66r8q977qiqHUqWq6q6|11 14 17 aRSapZQXjp46
U0qJ6q66r8q977qiqHVqW6j|-174 12 14 aRLRgR3R-q1I|-184 12 23 phFN-q46me1I|-196 12 20 gRLRaR3R-q1I
U0qJ6q66r8q977qiqHrGq6j|-36 14 19 aRLR-jRgpg3x
U0qJ6q66r8q977qiqVqh6q6|-49 13 18 -j46aR3Rzq1I
U0qJ6q66r8q977qiqVqj1qW|-101 11 21 wU1IvgQX|-102 11 19 wiQiqi1IogLc|-112 11 22 aR46wiQXogXC
U0qJ6q66r8q9HqkqVqj6rJ|-52 11 15 og1ISI9Izq46|-79 11 19 vg46haQZSjZg|-102 11 21 SY1Iwi3Cha2c
U0qJ6q66r8q9KqiqHrJ6j|-161 11 22 -j46zYLcgWQr|-176 11 19 xj46tl1I-qIX|-216 11 24 xq1I-jIZjZSZ
U0qJ6q66r8qIqMI7qHUqJ6q6q6|11 15 28 jp46zqXgngLR
U0qJ6q66r8qK7q9VqH5qj6q6|-53 15 22 aRLRwp1I-j46
U0qJ6q66r8qK7qiiI5q66J6q6|-4 16 19 aR46gYAIRI1I
U0qJ6q66r8qK7qiiIqJW6q6|33 15 16 aR3RxRLRwp1I
U0qJ6q66sM57qGlhrJq6j|0 14 26 -lcrlrQryr3d
U0qJ6q66sM57qGqhq4q68jj6|7 12 25 lrQryr3dskdY|-91 12 22 YPAIlrIPy-PX|-314 12 18 xVr_ga3C
U0qJ6q66sM77ql5qhqR6qJW|-182 11 19 vg46bS2TpZQH|-245 11 23 pharhZr_ZQ1I|-316 11 24 bSQryxrHpZ46
U0qJ6q66sM7qh5Lhr66q6q6|-89 12 17 zqcryr3Lri1I
U0qJ6q66sM87sHrGq6j|-31 11 14 ph1I-jRgng9H|-35 11 16 -jRgngSajZQZ|-69 11 21 qjRgng3dpZSZ
U0qJ6q66sY4q9I7qHr66q6q6|20 13 22 zY2Ky-RgngKY
U0qJ6q68sM74qisjrJ|108 11 21 pZQJaRJSZS3R|108 11 19 aR3RSj1IvgRK|43 11 21 ph1ISICIaR3R
U0qJ6q69qXLqXqiqHUqWq6q6|14 12 14 pZSZjZ46zY54|4 12 23 zYLagaJRYfRa|0 12 24 zq46pZSZjZ54
U0qJ6q69r8qK7qiqHUqWq6q6|55 14 20 aRSajU46zqLR
U0qJ6q69r8qKTq47qVqjqWj|-93 14 26 qi46haLaUC3C
U0qJ6q69r8qKqhrVq6Wqj|-85 12 24 wbLVzsVbkb46
U0qJ6q69r8qKqi73q5IqJ66qJ|-39 14 15 gY46vg2KYRLR
U0qJ6q6J6qk9kIqIsj6qJ|67 12 18 zh3Jvg46TMFM|63 12 19 zPAIPh3H-jIQ|57 12 25 TMFM-j3Jvg2B
U0qJ6q6Zq7L7s55qHr66q6|18 13 19 -j9Hzh29aSJS
U0qJ6q6Zq7L7s55r4qJ6rJ|22 13 19 vg46tlAQZQJQ
U0qJ6q6Zq7L7s5qVUq66rW|-10 14 18 vp46qaAQzhQZ
U0qJ6q6Zq7L7s5rH5q6Wqj|2 16 23 zsAQy-QZjZJR
U0qJ6q6ZqY7q5qisW6|-4 12 15 -j46tl9Hqi29|-5 12 22 tl46-j9Hqi29|-14 12 18 xW2BWfAIvgIR
U0qJ6q6ZqY7q7qV5qUqj6qJ|-26 12 13 qi46YRLR-jAQ
U0qJ6q6ZqY7q7qV5r5qJ66|-30 11 21 YRLR-j46zqAQ|-32 11 16 -jAQvg46zqRY|-36 11 19 vg46-jAQZQRY
U0qJ6q6ZqY7q7qiqVUq66rW|-4 14 22 tlAQwb1Iqi3H
U0qJ6q6ZqY7q7qir54qJ6rJ|-22 14 28 zqAQy-46ZQ3O
U0qJ6q6ZqY7q7qirH5q6Wqj|-15 11 21 zsAQog9Hy-46|-19 11 15 og8OmWAQzs46|-31 11 22 vg46zsAQZQ1G
U0qJ6q6ZqY7q7qirVq6TqW|-22 12 17 og46-jAQy-QZ|-22 12 16 -jAQogQZgZ1I|-38 12 16 vgAQ-jLay-QZ
U0qJ6q6ZqY7q7sIhgr6j|-16 14 21 oY2cYRcjsj46
U0qJ6q6ZqY7q7tH5qgqW6|-18 15 18 pZAQZQ46y-3O
U0qJ6qJ66qY7mK5Gu6r6|86 15 17 TM46pZQZMF67
U0qJ6qJ6JqLq9K5KqVsJGqW|62 13 14 tlBRvg1Iph3J
U0qJ6qJ6JrZK557q8r4qWJqj|86 13 19 pZSZzhBRjd1I
U0qJ6qJ6JrZV57k8r4qJ6Jqj|70 14 21 zhBRjd1IxqQX
U0qJ6qJ6qlq9K5r5sJJ|113 14 21 cULaxV45vgQr
U0qJ6qJ6qlq9K5uTr6|32 14 18 -jSajU46pZah
U0qJ6qJ6qlq9VqXr4qTr66|51 11 24 jd46pZahxhBR|38 11 18 jSQZSc1IogZH|31 11 18 jU46phahxhBR
U0qJ6qJ6qlqX55uJ96|302 12 24 yrLary3U-jUT
U0qJ6qJ6qlqX7m5qhijjW|-17 13 21 -jXgngBJzs1I
U0qJ6qJ6qlqX7q5qmU5jjWq6|-37 11 21 ngBJzs46y-34|-38 11 17 pg1IzsBJYQ46|-523 11 13 zsgZqiZHjSBJ
U0qJ6qJ6s9K55qLsjJ|188 13 23 xV45vgQryqag
U0qJ6qJJqY7mKqiqHUqWq6q6|178 16 24 jS1ISIBItlLV
U0qJ6qJJqYq9KKqIqHUqWq6q6|209 13 26 phFNjSBJSY1I
U0qJ6qJWqLKZKqiqHUqWq6q6|64 13 17 jSQZSY1IphZg
U0qJ6qJWqLKq7qIqiij6WW|-37 14 18 rj8OqaOWwiBJ
U0qJ6qJWqLq9KXq5qHUqWq6q6|143 13 16 jS1ISIBItl2K
U0qJ6qJq9lqXq5ViHqJ6Wq6|-37 13 18 wn46-jAIpZSZ
U0qJ6qJq9lqXqiqHUqWq6q6|76 16 19 jS46pZBJSYLa
U0qJ6qJqZLqXqiqHUqWq6q6|95 14 18 jSJSpZSJaSJC
U0qJ6qJqZs4iLiUj666q6q6|-14 11 22 jZcLzh46ZT54|-28 11 24 jUcSrbJCtdFN|-52 11 23 uv46jZcLzh54
U0qJ6qJr8Zkqisj|-124 11 17 vgBRgRLRaR46|-127 11 19 veLaeYOHYH8H|-141 11 16 -j46jSBRogRa
U0qJ6qJr8q9Kqi5sW6|-38 13 42 bSLaxcBRcE3d
U0qJ6qJr8q9KqiqVqj6|-37 15 16 -j1IwiQiriBR
U0qJ6qJr8q9Kqir1qWqW|-90 13 24 zY1I-q46phBR
U0qJ6qJr8q9Kqir4qWrJ|58 14 25 jSBJSY1IogLa
U0qJ6qJr8q9KqiseqW|-96 12 19 phBRwUAI-j46
U0qJ6qJr8q9KuJ|-325 14 25 qi3Czq1ImeBR|-333 14 29 -j3Cqi1ImeBR|-381 14 23 meBRqiQHnX46
U0qJ6qJr8qXq5VqHqJjq6|789 14 20 XP46pZSZxZ54|779 14 17 ph1I-jIXzq46|766 14 20 zY1IphIXwUXI
U0qJ6qJr8qXq95rijj|-1 14 17 zs46meXQphAI
U0qJ6qJr8qXq9VqHUqWq6q6|41 16 19 jS46ShXgpgLa
U0qJ6qJr8qXqIr5qW9qW|-14 15 21 xp46-j54qiBR
U0qJ6qJr8qXqZ5qHUqWq6q6|35 14 22 jZSZaSZgSL3L
U0qJ6qJr8qXqiiM5q6W6q6|-17 12 20 ngBRaR3RgYRJ
U0qJ6qJr8qXqimHUqWq6q6|716 15 21 neBRphAQzqRZ
U0qJ6qJr8qXqiqHM4qWq6q6|820 15 19 piBJzq9HmW29
U0qJ6qJr8qXqiqHUqW9jq6|539 15 26 yrBRaR46phLR
U0qJ6qJr8rmIKq4r6Jj|-151 12 23 wbLaxhBR-j46|-151 12 14 -j46xhBRwbLa|-151 12 21 xhBRwbLa-j46
U0qJ6qJsM87qiqHUqWq6q6|738 15 19 gRAIRiBRphQi
U0qJ6qJsM87qisjq6|-121 13 21 aR46og54xVEM
U0qJ6qJsMHqlsjrJ|75 12 17 pZBJZQJSx343|-59 12 14 ShQHzqBRvg46|-71 12 21 xjaLjxQHzq
U0qJ6qJsMIqlsW6|-88 12 13 -lBRvpapwp2l|-105 12 25 xRQryxDTSLaL|-131 12 24 xcQryxBRcE75
U0qJ6qJsMIqlsj6|-23 13 32 xcBRcE3dskQr
U0qJ6qJsMIrLqUqJrW|23 11 24 qi1Ivg46zqIS|-59 11 20 wUQrypDLSLEL|-92 11 15 qa1IwUQryqDL
U0qJ6qJsMKYq5qHUqWq6q6|344 14 22 jSVLpZQXzhBJ
U0qJ6qJsMKhlsjq6|-78 12 21 WQaQ-jSapZQG|-325 12 26 xc3L-jarcVBJ|-374 12 29 -lQrlraryr3d
U0qJ6qJsMKqGIqHUqW8jj6|-168 15 18 YD45xqr_DfQr
U0qJ6qJsMKql5qhqW6r6|-158 14 23 xqBRvg46bS2T|-327 14 24 vgarxqr_qS3C|-367 14 20 zParxqr_pZQC
U0qJ6qJsMKqlqHUqWq6q6|455 15 19 gaQHak1IpZIZ
U0qJ6qJsMKqlshq6|-283 15 32 pZSZqZ46-j54|-401 15 27 -lBRphaJogQH|-643 15 21 qgarxVr_pZQC
U0qJ6qJsMKqlsj|-479 14 21 -lBRphaLwiQH|-636 14 22 xc3L-larlrQr|-652 14 24 xqQryxBRphr-
U0qJ6qJsMr45qHr668jq6|-65 12 19 yr3Lri1IgqIZ
U0qJ6qJsY7q9Vsjq6|-43 12 23 aR46ogXQ-jBJ|-92 12 24 meXOaR46-jSa|-151 12 18 ogRLgXBRaRLR
U0qJ6qJskh9Ysjq6|-96 12 32 xcBRcE3LELaL|-220 12 16 meXC-j1IpZSZ|-220 12 23 -jBRmeXJoY46
U0qJ6qJskq9I8qHr66q6|-163 12 19 meXgngBJ-q46
U0qJ6qJskq9Yshq6|-182 11 25 ogXQpZSZqZBR|-183 11 18 -jBRogXQ|-229 11 17 qkBRxqDTrjaL
U0qJ6qJskqGILhUqW9jj6|-87 12 21 yqrQxyBJph1I
U0qJ6qJth9K5LqUqJ6q6q6|-15 17 26 ogZgngXJjZcL
U0qJ6qJth9VLkUq666q6q6|-30 13 18 ngXJjZcLzh46
U0qJ6qLsMKqir4qWrJ|125 15 16 jSBRpZQXwpXp
U0qJ6qMr8qXqIqIqjJ|-25 13 16 phBRYR3RvgRK
U0qJ6qMr8qXqiqHUqWq6q6|127 14 18 jS46zqCXgRLR
U0qJ6qMr8rUiqIUIJ666WJq6|51 13 14 aSLazY46xRaU
U0qJ6qMrYr4iqIUIJ666WJq6|18 13 25 zh1IuvN6|12 13 20 zY46Wn67y-BJ|-3 13 19 uvBJzhN6jZ6L
U0qJ6qMsihlqIUIJ666WJq6|14 13 33 zhBRSJaJy-46
U0qJ6qMthiLiUj666q6q6|19 13 22 tlcNzYBJWn
U0qJ6qW6qk9qKqI5sW6qJ|56 14 16 aTBRTMFM-j1I
U0qJ6qmqY7qgq5sjqW|-15 13 18 ogAQ-j3HxfLa
U0qJ6qmqY7rVrhjs6|-18 11 17 wnBJoY1ImeCS|-34 11 15 pZ8OXPAQPI1I|-43 11 16 meLapZ8OwnBR
U0qJ6qmqY7ri5sW6|-25 13 24 -j46qiBRYRLR
U0qJ6qmqY7s55sW6|42 13 23 aSLRoYRHYQHR
U0qJ6qmqY7s5qVqj6|-13 16 21 wUAQqi46-j3H
U0qJ6qmqY7s5r5qW6|-22 15 20 -j46zqAQoYQZ
U0qJ6qmqY7s5rVq6W|-17 16 20 zsBR-jAQZQ3O
U0qJ6qmqY7uU5qjqj|-23 17 21 zsBRpZAQog9H
U0qJ6qmqkq85qVsj6|46 11 17 oYRXmeXGvg46|13 11 14 -jBJoYRHSJAJ|0 11 18 zqBJoYRHSJAJ
U0qJWWZKXXs55r4qJ6rJ|35 12 19 vg6LmW46zq1I|35 12 18 tl6Lzh1BvgCS|35 12 17 oYAQZR2cvg1B
U0qJWqMKqKs55sW6|37 12 16 -jBJvg6Ltl1I
U0qJj6JqKqT9Kqisjr6|30 11 14 PW6LvgBRph3H|2 11 24 PqBRvg3HgWQr|0 11 18 Ph6LvgBR-j46
U0qJjW6rg9K7qVsjr6|168 14 20 pZSZaT1I-q6C
U0qJjWs79KqGIsjr6|36 13 22 YPAIPW3Hxq6L
U0qJjWs7Xq93Isjr6|116 13 23 YP29-j9aogAI
U0qJjq9qkXrI5sW6|121 13 19 zPAQ-jQZjZ6L
U0qJq666WX9kkqiqUUq66qJq6|-10 12 20 qaRaga2KaJ3J|-20 12 17 sk6Lwb2TbJ3J|-30 12 19 xo6Lsk46wbJX
U0qJq666qIqmKuj|80 12 13 I929-jSazP45
U0qJq666qK9qkqi73q4IqW6q66|-32 13 23 -q6CxpCTyw1B
U0qJq666qK9qkqiqUqj6qJ|-20 13 19 -j2Tsk6Lzs1B
U0qJq666qK9qkqirHq66rW|-17 13 20 vgFNqaRaga3C
U0qJq666qK9r7uJ|-36 13 17 ph6Lvg46-j2c|-47 13 20 skFVtd6Lzs|-52 13 18 vg6Lph46skJQ
U0qJq666qKr77qG95r4qJ6r66|16 11 21 aRIRYP2BPB3B|-38 11 22 YfRajU6NUa3d|-55 11 24 ogZHaR6LjS46
U0qJq666qZqX77s5Vq3WqJ|-74 12 17 vg6CgP1IpZSZ|-86 12 22 zP2BPB3Bvg6L|-94 12 20 -j1IzP3API9I
U0qJq666qZqX7tHt6|77 13 16 sk6LzsFNy-46|71 13 21 ph1Isk2czs3B|68 13 22 vg6LskRZgPJC
U0qJq666qkqM7r5sW6|-26 16 23 aRKRzh6L-j46
U0qJq666sM7qX47qiqjrJ|-26 11 20 nfQZiZ6LfYRY|-32 11 20 phYhoh6LhaRa|-36 11 21 vg6LphYhoh46
U0qJq666sM7uj6|-32 12 20 zh6L-j46y-54|-37 12 24 -j3Hxq6CqP1I|-51 12 24 zP1I-j6Ly-46
U0qJq669qKr7qi73q4IqW6q66|-48 12 14 rjDTzq1B-l6L|-62 12 18 xp1BrjDTscEU|-64 12 21 zq6Lrj46jaRa
U0qJq66Zqkk7qir54qJ6rJ|-21 14 17 vg8GmeQZiZ2c
U0qJq66Zqkk7qirH5q6Wqj|-16 16 24 og6Lzs46y-9H
U0qJq66Zqkk7rIqV4qW6r6|-42 16 24 pZ1Iog6LjS46
U0qJq66Zqkk7rIqh5qW6qj|-53 13 16 og6Lzs46y-1I|-54 13 19 zs1Iy-6Lph46|-56 13 22 ph1Izs6Ly-46
U0qJq66Zqkk7tH5qgqW6|-32 13 14 y-1IoYRZqi6L
U0qJq66Zqkq7qkrH5q6TqW6|-19 12 22 jZ6LZf46y-1I
U0qJq6JMqKKkqirijgqW|-16 11 16 qi6C-qBRYRCR|-21 11 19 vg1IqiBRYRKR|-24 11 13 -j1IqiBRYRKR
U0qJq6JqKqmKqGIsjr6|0 15 26 pZQZ-jBRaRIR
U0qJq6JqKrKqG95sW6r6|-1 16 27 -jBRaRIRYP2B
U0qJq6JsMqk47vJ|-32 13 22 qiBRphYhoh6L
U0qJq6jrk5TtZJqW|65 12 18 vpnuxuDLqaBJ|-500 12 21 qanuog3OxfOH|-532 12 19 ognuqaBJzh1B
U0qJq6mqkkqirijj|-19 13 18 zsCKvg6Cqa46
U0qJq6mqkkr55sW6|29 13 16 ZRBJvg6LzY46
U0qJq6mqkkrIr4qWrJ|-13 12 18 pZQZjZ6Lvg46
U0qJq6mqkktU5qjqj|-30 12 19 oY6LzsBRxW1I
U0qJq6mqks75r4qJ6rJ|-21 16 34 jZ6Lvg46zqBR
U0qJq6mrkgq5sjqW|123 14 25 og3H-j1IqiHn
U0qJq6mrkkq55sW6|119 12 15 ZQ3OogOQwi
U0qJq6mrkkq5qVqj6|122 14 18 ZRFNtdUd-jBJ
U0qJqJ66qMrKuj|32 13 15 -jEUpZUcjS1I|-44 13 19 ph3dypdNpyJk|-54 13 27 -l1Iph2Kvg6L
U0qJqJ66qkqKqMKGqhqJqWj|-40 13 31 bpXpxpAQnXQX
U0qJqJ6WmkkqirHq66rW|-17 13 22 vg6LgP46PJ3J|-27 13 24 qi6Lzh3CvgAI|-29 13 17 sk2Tvg6Lwb46
U0qJqJ6q9Kqh7q5Vr4jWq6q6|101 12 17 pZ1Bwn6LZSJS|75 12 21 mWAIRH8HpZ3C|59 12 19 RH8HpZ3Czh6L
U0qJqJ6qXqZ47qir4qWq6q6|98 12 22 nXQHmWAIRH8H
U0qJqJ6qXqZKqGIsjr6|-5 16 20 -j6LphAIy-46
U0qJqJ6qXqZKqi5sW6|-68 13 23 -j6LbSJSzP1B
U0qJqJ6qXqZKqir4qWrJ|1 15 23 og6LpZQHmW8O
U0qJqJ6qZ7qXqirHqJrW|15 13 14 oY6LwUJCvgRY
U0qJqJ6qZqi7uj|59 14 20 pZ1B-jSajpai
U0qJqJ6qZqk4xJ|80 12 18 pZJSZS1Iqa6C
U0qJqJ6qZqk7qVqVqj6|1 12 19 ZSJS-jSLvp2T
U0qJqJ6qZqk7qVr5qW6|16 14 22 ZSJS-jSJoYAI
U0qJqJ6qZqk7s5Vq6W|-81 15 22 wn6LoYRZiZSZ
U0qJqJ6qZqk7s5qgr6|-78 14 21 qi1I-j6CphRZ
U0qJqJ6qZqk7siVq6W|-48 12 16 pZSaoYAIvg6C|-98 12 17 -jAIphDToY6L|-102 12 15 -q6Lsk2Kzs1I
U0qJqJ6qZqk7tIqgqW|71 14 19 sRDTvg6LRs46
U0qJqJ6sM57uj|29 13 30 -j6LjS3RSj1I
U0qJqJ6sM75uW|93 12 18 vg2Kqa6CaRCR
U0qJqJ6sM77qGIsjr6|10 13 21 YR6LvgLRgR2K
U0qJqJ6sM77qiqIqjJ|-25 15 24 pZSZgZQXwpXp
U0qJqJ6sM77qir4qWrJ|55 13 21 aR3RvgRKzPAI
U0qJqJ6sM77tIqgqW|-33 12 19 ogQHpZSamWAI
U0qJqJ6sM7qk5qIqj66|-34 12 17 gZQXwpXpvpRa|-148 12 25 aR3RgZQZ-j1I|-164 12 22 aSZgvg6C-j1I
U0qJqJ6sX7q9Vr4qWrJ|16 14 17 meRaeXajxj6C
U0qJqJ6sX7q9sgr6|-86 13 20 nS6Lsk46zsXO
U0qJqJ6sX7rm5qjr6|-176 15 21 ve3Cxw6Lqi46|-833 15 17 qieJzP4Cvg6L|-857 15 16 vgeC-jSajZ6L
U0qJqJ6sXTZKrHqJqWj|-59 14 26 vpDLUb1ImeXO
U0qJqJ6sXqMH7s6s6|-205 14 28 oY6Cqi46YRCR|-222 14 21 wn6LqiAQZfQY|-230 14 27 qiXCoYAQZf8O
U0qJqJ6skq9Xiq4WjrJ|9 11 18 eXajxj1Iog6L|-81 11 28 jSXQxV3LScLC|-123 11 15 jU3UeX2cphUM
U0qJqJ9sXqhsjrW|-55 14 19 oYAQZj6LmeRY
U0qJqJ9sXqi73q5qj6qW|-28 13 21 qi6LgY46vgAI
U0qJqJZ6qkkXq55qHr66q6|136 12 17 aRAItdUczhIR|86 12 18 gRAIRi3ZzhZJ|73 12 21 tdRadU3ZxZEZ
U0qJqJZq7Xs55sW6|25 14 16 vg6L-j46tlCS
U0qJqJZq7Xs5qUr6qJ|25 12 16 qa6L-j46tl8G
U0qJqJZqkq7qiqUr6qJ|-31 12 16 -j6LwbAQqi46|-38 12 21 wb6Lqi46gP1G|-47 12 18 wU6Lqi46uvLa
U0qJqJZqkq7rIq5qjW|-51 13 19 -j6NpZAQqi46
U0qJqJZqkq7rIr5qW6|-55 14 17 -jAQph1Izs6N
U0qJqJZs7Xq55sW6|79 13 23 aR3R-q2TvgRO
U0qJqW6qMr75uW|165 14 22 vg1IxV45zY34
U0qJqW6qkq9Kqir4qWrJ|137 14 24 pZQHmW8GZSLS
U0qJqW6s9K5uW|42 14 22 xV45pZQZsc34
U0qJqW6s9K7q3Isjr6|79 13 28 pZQZ-j6LjZSZ
U0qJqW6s9K7qVr4qWrJ|95 14 23 jSBJxVEMSM6L
U0qJqW6s9KqkqHVqW6j|-33 11 19 ja6LzY1I-jBJ|-123 11 21 gaQHjb1IbSBR|-150 11 15 xq6LgaQHpZHZ
U0qJqW6sX5msjW|-19 11 21 ogXOxV45zq1I|-21 11 18 xV45-j3CzqBR|-62 11 18 zqBRqV45ogXJ
U0qJqW6sX5mtW|153 13 14 ogXOxV45-j3C
U0qJqW6sX5qMsj6|44 13 14 xV45-q1Isc34
U0qJqWM6qkq7Kq55qIqj66|90 12 14 tdBRZSRax343|78 12 20 ZRBJ-qNVtl3C|76 12 24 zY3CZRBJ-qNV
U0qJqWMqkqKqIqhqjqW|-4 12 13 sk6CzsBJph46|-5 12 15 -j6Csk1IzsBJ|-21 12 16 qaBJ-q1Iph8O
U0qJqWq9Xs5Vs6W|30 13 24 wn6LoYBJaSLa
U0qJqWq9rXqVqVqj6|103 13 21 ZS1I-j6CwbCM
U0qJqWq9tXq4u6|-9 13 17 oYBJvg8Oqi1I|-22 13 18 phahqhBRmW8O|-22 13 22 pZahqhBRmW8O
U0qJqWqZr7qVsj|44 12 18 ZSJSqaSLog1I
U0qJqWqkqMrIsj|49 13 21 pZQHmWAQZRKR
U0qJqWqks9Vs6W|-107 11 22 wn6LaSLRoYRC|-109 11 14 ogXCpZAQzhBR|-131 11 23 meXOwn6LaSLR
U0qJqWrmkqiqIqW6J|-141 11 13 -j1IzP6Ly-46|-181 11 24 veOHeY6LxW|-223 11 23 pZSZxZ3L-j1I
U0qJqWsMKqVsj|698 17 18 ZQ1GqaGQvg6L
U0qJqWsMKqiqHUqWq6q6|261 15 23 jS1ISIBIzqQZ
U0qJqWsMKsHsW|6 14 20 qi1I-jBRpZSZ
U0qJqWsMKt4t6|113 16 25 jSQryr3dr-dZ
U0qJqWsMKtIqj|-39 13 23 og1Izs6LnX
U0qJqWsMr47vJ|-12 13 24 ZfQHoY8OYQH8
U0qJqWsMr75sW6|-79 11 20 og1InXQHXPIC|-86 11 19 -j1IzhBJtl6L|-86 11 19 zhBJ-j1Iy-6L
U0qJqWsMr7qVqj6|26 12 18 gZQXvgBRxf1I|-71 12 18 -jZgvgBJwU6L|-93 12 17 xo6L-jZgvgFN
U0qJqWsMrI7sW6|-52 10 17 -jQCzqBJ|-124 10 28 pZ3dyqQHvgBJ|-148 10 19 xj6LaS3CjqLR
U0qJqWsMshqj6qJ|-78 12 16 -jFNwb6LqiBJ|-79 12 18 qaBJzh6LtlFN|-82 12 20 tl6LqaBJ-j46
U0qJqWshv9r6|109 14 27 yr3dr-dZqiZS
U0qJqWskq9Isj|67 16 20 ogXJqaSZgZJX
U0qJqWskq9Vs6W|-144 14 27 ogXO-jBJve6L
U0qJqWskq9r4sW|1 13 18 -jXgpg1Iqa6L
U0qJqWskq9sj|-180 14 23 wn1I-jBJqi6L|-195 14 18 qi6Lwn1IzP3C|-200 14 23 ogXCqiBRpZSa
U0qJqWskqVq9rW|802 15 16 veSaoYAIZR6L
U0qJqWu9V7rjW6|-242 13 24 -j6LogXCph46|-272 13 20 xj6Lvg46wnBJ|-312 13 25 zqBRaR6L-j46
U0qJqZ6sX5uW|60 13 19 pZSZ-q6LqZAQ
U0qJqZ6siqksW6|84 12 13 xV45pZ6LVj|38 12 22 -l6LpZBRzhAQ|37 12 23 pZ6L-lBRzhAQ
U0qJqZskqVsj|115 16 22 ZS1I-jBJwbEU
U0qJr96qkqXq55sW6|131 12 16 vgBRaR6LtdUc
U0qJr9qkrVsj|-38 12 23 pZCSZS3Cog1I|-71 12 18 ogCSqiBRpZ1B|-90 12 15 vgCSqi6CzqBR
U0qJr9qksIsj|19 13 20 pZ6LaSLRoYRH
U0qJr9qktVqj|-53 12 17 ogBRpZ1B-jCS|-55 12 21 pZAQogQZgZCS|-93 12 26 vgBRpZAQqi6L
U0qJr9qktiqj|-14 13 19 pZ6Lsk46zsBR|-20 13 16 -j6LpZ46wUFN|-29 13 24 qiBRpZ6L-j46
U0qJr9qkuIqj|-24 12 19 -j6LpZ46oYAQ|-28 12 18 oYAQ-j6LpZQZ|-30 12 15 pZ6LoYBRYRLR
U0qJr9skq5sj|142 14 22 vgAQZREgng3O
U0qJr9skqIsj|88 14 24 tdBRdURavg2T
U0qJr9u5X5rjj|51 10 16 qaBRaR3R-q1I|48 10 14 ZRAIqaBJvgEg|35 10 16 dVFNZRBJqaAI
U0qJr9u5Xiqj6|102 14 18 tlBRlc2cxf6L
U0qJr9u5krjj|87 13 14 qaBRaRAIRI1I
U0qWJ6666kKYkKqV57q14IUW66q6JW|-23 14 26 YRPXgWIRlb1I
U0qWJ666q7q8k75r7qHr64q6q6|-86 13 20 qk29mWPXgaLa
U0qWJ6Jq7q8kIr5sJJ|96 13 21 mWLavgaLWPLR|91 13 20 xoCKRK2KmWPX|85 13 23 vgAI-jIRaSLa
U0qWJ6Wiq8qXuJ|21 10 12 -jSajS2GpZ5C|6 10 17 sk1IzsBRph0G|4 10 14 qiBRnX1GmeGX
U0qWJ6Wkq8iXsiqJJ|42 11 21 -jSajZ5QZfQC|27 11 15 nfGPwnSazPAI|21 11 21 meBRnX5Jwn46
U0qWJ6Wkq8irEsW6qj|42 12 21 qaGPzP1IPIBI
U0qWJ6Wr8krE5sJ66qW|28 12 22 zPAIPYBRaRIR|-10 12 21 -j1IZxLazP5X|-84 12 21 vg1IZxPXgR5Q
U0qWJ6rlX7th5qjqj|9 13 17 phBRzs29y-CK
U0qWJJ66kKYqKqV57q14IqJ66q6J|-28 12 17 wp9PYRIRuw5C
U0qWJJ66kKYqKqV57qHIUW66q6q6|4 12 16 lb9PYRPX
U0qWJJ6q7q8q75r7qHr66q6|-62 13 20 -q9Pqk29mWPX
U0qWJJ6q7q8q77sIV4jWrJ|-16 17 18 wn2TpZQZjZTa
U0qWJW6r8XX7q5qVij6W|-118 12 22 wn1BXP5JoY46|-121 12 23 XP5JoYRZwn3C|-156 12 22 XO5Jph46zq54
U0qWJqJKq87s55sW6|90 12 20 aSL6vgBJrb5E
U0qWJs8Xu4t6|14 13 14 oYCKqiBRzqRY
U0qWW666q7X8q77qir54qJ3r66|-8 13 18 y-29nfQZjZ5Q
U0qWW66WXl7k7s35V4jWqJj|-30 14 20 en5EzP2BmW46
U0qWW66qKlq77sIV4jWrJ|0 16 18 wnCKoYRYfY29
U0qWW6Jq7X8q7r5r54qJ6rJ|1 12 18 oYQZiZ5Xvg29|-5 12 16 zq5CoY46y-BR|-12 12 16 zhBRy-29nf1I
U0qWW6Jqk8k75qVsj6|1 11 18 -jPYvgKRgR5C|-11 11 17 wUKRYR3OUpPX|-26 11 18 RKDKYP8GqiBR
U0qWW6jXl7kr5qVUq66rW|10 15 21 wU5EvpFNUd46
U0qWW6qXlq7qi5sW6|76 13 20 ZRHPYP8GqiEM
U0qWW6qXlq7r5qVqj6|8 13 16 wUCKqi29-jFN
U0qWW6qXlq7r5r5qW6|32 14 20 ZRBJoYCKvgEM
U0qWW6qXlq7siUq6rj|-4 14 18 pZ29wUCKqi1I
U0qWW6qXlq7tI4qWrJ|-2 14 22 oY29vgEMpZQZ
U0qWW6rYk75uj|4 13 20 rjCKqa3OwpPX
U0qWW6rYk7qirUq6rj|92 15 21 YPBRqiCKzq8G
U0qWW6rYk7tU5qjqj|-1 13 17 zsCKph5CqaBR
U0qWW6rYq7qisj6|-29 13 16 -jEMsk29zs5E|-30 13 20 sk29-jEMnf5E|-38 13 22 vgEMsk29-j5E
U0qWWJ6q7X8qKqir54qJ6rJ|-9 14 16 zPAIPq5Cy-29
U0qWWJrLkIuW|93 13 20 qa8GvgPXxWAI
U0qWWJsKIr8sJJ|144 12 21 zP2BPYaJphEM|33 12 19 vgaJgP29xoAI|-24 12 25 mWPXzP2BPYaJ
U0qWWWq7X8sIrHqJrW|0 11 15 wb29qi5Ctl46|-1 11 18 og29wbLVbU5C|-7 11 17 wUFNUd29qi5C
U0qWWWq7lqXqI5sW6|71 14 15 ZSLcwb1I-j5X
U0qWWWq7lqXqIqIqjJ|-7 13 19 vg29-jSajZAQ
U0qWWWq7lqXqIrIqJJ|-13 13 22 vg5X-q46meXg
U0qWWWr8iXuJ|32 11 19 qi8G-jSajZ5Q|30 11 24 nfBRqi8G|29 11 24 -jSajZ8GqiGP
U0qWWWr8kXqIqIqjJ|19 12 13 YP8GqiGPzPAI
U0qWWWr8kXqIqhqjqW|41 12 23 gPAIPgBRYRIR
U0qWWWr8kXqIrIqJJ|16 12 20 YP8GPG5CmeAQ
U0qWWWr8kXqi5sW6|119 13 16 bSLa-jAIpZ5C
U0qWWjqlkksh5qjqj|19 14 19 zs29pZCKy-5C
U0qWWq6Xl7uU5qjqj|10 13 18 pZAQZRHPoYPY
U0qWWq6qY7Xth5qjqj|28 14 16 zs5EjSAIpZ46
U0qWWqklrVsj|-16 13 20 pZCKwb5C-jAQ|-26 13 23 WOCSqiAQOH3H|-28 13 20 -jAQWOHOskCK
U0qWWqkltVqj|-17 12 16 pZ29oYCK-j5C|-27 12 18 -jAQsk29oYEM|-28 12 22 oYAQqiEMvg5E
U0qWWqklu5qj|-1 12 17 pZ29-jAQwbCK|-3 12 14 -jCKpZ5CwUAQ|-12 12 18 phBRhZCKwb5J
U0qWWqkluVqj|-8 14 20 oYCK-j5CnfBR|-10 14 19 pZCKnfBRwn5J|-10 14 18 -jCKoY5Cnf46
U0qWWqkluht6|2 12 20 oYCKsk5CzsAQ
U0qWWrlktht6|35 12 19 qi2GpZCKvpPX
U0qWWrlkuHsW|-17 13 14 pZBRlbCKqaLa|-24 13 18 qi8GpZBRlbCK|-35 13 14 ogCKpZAQqaLa
U0qWj666q7YqK77q3IqVHqJ6r66|11 11 16 aRIRYf8Ovg5X|-70 11 26 Yf8Ovg5XmeXg|-485 11 19 jSRYaT2Ty-5C
U0qWj66qK7LqXqiqHUqWq6q6|13 13 17 pZ1Bzh5CtlSZ
U0qWj66qKYqI7qGtJr6|13 15 18 RI1Iph5Q-jSa
U0qWj66qKYqI7qisJJ|-10 10 19 -j5Qvg46jS3H|-16 10 12 vgIRaRLR-j1I|-101 10 18 zqIRaRLR-j1I
U0qWj66qKYqI7sHrJq6|21 13 21 RI1IzP5Qph3H
U0qWj66qKYqIqh7sJrj|-9 15 19 vgIRph5QZfQX
U0qWj66qKYqIqkqUr66q6|9 15 24 xZIRwU5CULCL
U0qWj66qKYqKqV1qUqj6qJJ|-23 13 16 -j5CYRIRZx46
U0qWj66qKYqKqV1rHq66qjW|-23 16 21 vg5CYRIRZx1I
U0qWj66qKYqKqV47qHqjqWq6|-11 11 15 YRIRph5QhaLa|-65 11 21 phIQZfairiRZ|-143 11 23 qiIQZqRZgRZh
U0qWj66qKYqKqV57q1VqJ66qW|-25 15 18 vg8GYQ1BgW3A
U0qWj66qKYqKqV57qHIqJ66q6|-23 15 18 xf5CYRIR-q1G
U0qWj66qKYqXeKrijgq6J|-63 12 17 WY2KYW1G-j|-90 12 14 -j9PWo5JphYh|-134 12 20 vg2K-jLBy-5C
U0qWj66qk8q57s5qjW|-26 12 18 -j5Qqi46oY8O
U0qWj66qk8q77qiGq5qj6qW|-10 14 16 qi1Ivp5JbJ3J
U0qWj66qk8q77qiqUIqW6q6|-56 12 19 -j1Isk5Jzs8G|-57 12 20 sk8Gme5C-q9P|-60 12 18 me1I-j8Gsk5J
U0qWj66qk8q77qiqVUq66rW|-25 15 22 wb1IqiLVbSDL
U0qWj66qk8q77qir54qJ6rJ|-8 13 16 zq9HoYRYy-1B
U0qWj66qk8q77sIV4jWrJ|-17 13 16 pZ1Izh5JwnQZ
U0qWj66qk8q77tH5qgqW6|-18 10 13 y-5CoYRZqi1I|-32 10 17 oYRZqi1IphFN|-38 10 20 pZQZjZ5XwpXC
U0qWj66qk8qKqkGq5Uq66qWj|-17 13 17 gZ1Iqi3HxoLV
U0qWj66r8q577qisW6|-26 13 20 aR5QzP1Bvg46
U0qWj66r8q777qIrijgqW|-58 12 14 YRLRxfRXfW2B
U0qWj66r8q777sVVq6TqW|-32 14 20 wU5CULCLvg2K
U0qWj66r8q77Tq47qVqjqWj|-88 13 20 ZfahqhFNUd1I
U0qWj66r8q77TrUKqjqWj|-75 11 14 qhFNUdEUdk1I|-78 11 18 oh8OmW1IskFN|-163 11 23 vgQYfpRZgaho
U0qWj66r8q77qirHq66rW|-12 14 16 vgQYsk5XzsFN
U0qWj66r8q7Kq557r54j6JrJ|-38 13 24 jSQXmeZiri5J|-106 13 19 phZiwiQXjS5J|-136 13 25 XQ1Iph5QiaQX
U0qWj66r8q7KqX5qVqj4q6|-86 12 19 sk1Izs8OrbQY|-93 12 21 -j1IskFNzsEU|-103 12 16 me1Isk5Czs46
U0qWj66r8qK7qiqHqjJq6|-9 12 19 aRLR-j1IzPRg|-34 12 26 zP2BPB3BaRLR|-62 12 21 pZLazP1I-qag
U0qWj66r8qKqeqUqj6qJJ|-36 14 22 wU1IULIZL3Zo
U0qWj66r8qKqeqUr66q6J|6 15 23 wU5CULCLzP1I
U0qWj66r8qKqh7qHqjqWq6|-14 12 19 ph5QhaLaqi46|-43 12 20 qi5QzP1BnXQZ|-66 12 20 sk3Hqi1IphIZ
U0qWj66sK87riVq6J6|-61 13 21 sk5Cvg1Izs2K|-67 13 23 -j1Ivg5Csk2K|-74 13 22 vg5Csk2K-j1I
U0qWj66sK87riijJJ|-43 14 27 -j1IxoDTzP5J
U0qWj66sK87sHijjW|-41 12 17 -j1IgRSaRiaj
U0qWj66sK87tIjgqW|-58 13 25 vg2K-j1IjU3U
U0qWj66sKKq8r455qJ66q6|-22 15 25 -j1ImeXRzq2K
U0qWj6Wq7L7k5sUr6qJ|28 13 16 qa5EzY46-j2c
U0qWj6WqY7k5r7qHr66q6|-38 13 21 -q5Eqk2cxpai
U0qWj6WqY7k7qiqVUq66rW|-16 12 24 sk9Hzs5EZQHQ
U0qWj6WqY7k7qir54qJ6rJ|-32 13 19 ZQ5EmeLazP1I
U0qWj6WqY7k7rIqV4qW6r6|-42 13 17 zq1Iy-2TjdTB|-42 13 14 zP1By-5EPq46|-50 13 20 jS5EpZ2Tog46
U0qWj6WqY7k7sIV4jWrJ|-35 14 18 wn5EzP2BPB3B
U0qWj6WqY7k7sIhgr6j|-49 11 19 qi5EzP2BoYBP|-64 11 20 sk5Ezs46y-3A|-65 11 15 vg5Eqi46gW9H
U0qWj6WqY7k7tH5qgqW6|-9 17 27 og5Ey-1IpZQZ
U0qWj6jXYqIkisW6|38 12 17 RI1I-j2cqiCS|35 12 16 vgIRwb3HqiHn|15 12 21 -jIRwb1Ivg2T
U0qWj6qXYqKrIqhqjr6|-23 13 18 qi2TzhThohIQ
U0qWj6qXYqKsIhjs6|-16 13 23 wn2coYCKqi5J
U0qWj6rLq75r7sW6|-68 15 27 vg1B-qBHqbEM
U0qWj6rLq77Ts5qjqW|-70 13 13 skEMzs5E-j1I
U0qWj6rLq77qV5sW6|-39 14 15 qiQZiZ1IvgEM
U0qWj6rLq77qVrIqJJ|-14 16 16 YRLR-j1IpZQZ
U0qWj6rLq77qVrUq6rj|-18 12 14 YRLRpZQZjZCS
U0qWj6rLq77qVrijj|-30 12 20 YRLR-jDLzsCS
U0qWj6rLq77qiGsJqW|-55 12 15 ZQCKog5Qqi46
U0qWj6rLq77qiqUr6qJ|-64 13 18 qiCKme8Gsk1B
U0qWj6rLq77qirHqJrW|-20 15 24 qiEMzP2BPq5E
U0qWj6rLq77r5qVqj6|-23 13 19 aSLcrbFV-j1I|-33 13 18 aRLRsk1IzsEM|-55 13 20 xq1IaSL6ogEM
U0qWj6rLq77rIqVqj6|-37 14 16 -jEMzP1BPq5E
U0qWj6rLq77sIhjs6|-29 15 22 qiEMwn5EzP2B
U0qWj6rLq77sVUq6rj|-27 14 17 pZCKwbQZgZ3H
U0qWj6rLq77siHqJrW|-53 14 15 sk1IzsCSy-5C
U0qWj6rLq77siVq6W|-55 14 19 zsCS-j1Iy-5C
U0qWj6rLq7hqKsjrJ|-45 13 19 vg1IUaLagaCK
U0qWj6rLq7qi7r54q6JrJ|-58 14 17 nXCSjS5JSj46
U0qWj6rLq7r75shq6|-78 12 19 phCSskQY-jYh|-78 12 22 aSLRqk1I-jEM|-81 12 24 qkFVzP1BtdEM
U0qWj6rLqKqV1sW6qj|-54 11 18 YR1IZWLR-jEM|-84 11 20 qi1IZx2T-jCS|-98 11 25 -j1IZxCSqiRZ
U0qWj6rLqKqV7r5qJ66|-38 13 22 iZ1IYRLR-jEM
U0qWj6rLqKqeqUr6qJJ|-32 11 16 qaRaZ343wi|-139 11 22 -j1IZW2BWb02|-152 11 17 qi8G-j1IZW2B
U0qWj6rLqKqhsjrW|-89 13 19 rbCKqi1IZI|-89 13 16 Zf1IskFVtd2T|-93 13 17 skFNzsCSZf5X
U0qWj6rLqKqkqVUq66rW|-16 13 19 gZ2Txf3Avg1I
U0qWj6rLs57rHq6JrJ|-71 16 22 skLBzs1IphCS
U0qWj6rlX7qisjqW|-797 15 16 ZQCKqi5QzP4C|-805 15 16 qiQZxZ1IZW2B|-813 15 19 ogQZgZCKvp1I
U0qWj6rlX7tH5qjqj|18 13 19 pZNcoYQZYR3O
U0qWj6sX8t5qJJ|-13 10 17 -jEMpZ5EiaRX|-31 10 17 zP2BPB3B-j1I|-34 10 20 vgEM-j5EzYRH
U0qWj6sX8tHq6rj|-6 11 15 qaRXzPXIpZQZ|-15 11 17 qi1IpZQZjZ2B|-16 11 18 me1IpZQZjZRH
U0qWjJ6q7YqX7q3IqVqj6r6|-7 12 19 -jBRaRIRYfSa
U0qWjJ6qlq7VqKrHqJ6rJ|48 11 16 ogBRzP1IgZ2T|21 11 17 zhBRy-1IoYIX|-6 11 21 zqBRog2TgZ5C
U0qWjJqKYqXqIq5rWq6|-101 12 13 qiBRpZSZiZ5J|-120 12 22 vgBRpZSZxZ5C|-125 12 24 pZSZxZBRvg5C
U0qWjJqKYqXqIqIqjJ|-45 14 15 pZSZxZ5C-jBR
U0qWjJqKYqXqIrIqJJ|-24 15 24 -jSajZBRYRIR
U0qWjJqKYqXqIrijj|-45 13 18 pZSZxZBR-jRY
U0qWjJqKYqXqIser6|-94 11 19 qiBRpZSZiZ5X|-94 11 17 phBRsk5JwURZ|-96 11 20 skBRphFNzs5J
U0qWjJqKYs51sW6qj|-22 13 23 -jBRvg5CYRIR
U0qWjJqKYs547sJrj|-16 15 24 vgBRYRIRph5Q
U0qWjJqKYs557qiqJ66|-23 12 18 -qBRvgFVYRIR|-24 12 19 vgBRwp5C-q46|-29 12 19 wpBRvg5C-q46
U0qWjJqKYs57q5qjJ6|-44 12 15 xZ1Gqi5Czq46|-48 12 16 -j3OwpOHnX8O|-101 12 22 skIQzs3OvpBJ
U0qWjJqKYs57r5qJ66|-19 13 13 iZ5Xvg46zhBR
U0qWjJqKYs5Kqi4q6JrJ|-28 12 20 jZ5QZfQCph46|-99 12 18 j-BRvg5JYRIR|-152 12 23 jUBRvg5JpZ46
U0qWjJqk8q5v6|-32 13 19 wi3A-j5QiQAQ
U0qWjJqk8q75uj|1 12 21 oYEMvgKRYRBJ
U0qWjJqk8q7qi5sW6|2 16 20 ZR9P-jPYvgKR
U0qWjJqk8q7r5qVqj6|-27 17 24 -j1IqiBRvp5J
U0qWjJqk8q7r5rHqJrW|-7 14 18 qi9Hzq5CoY46
U0qWjJr8q7KqIqIqjJ|-44 15 26 vgBRYRLRqaRb
U0qWjJr8q7KqIrIqJJ|-17 13 18 vg1I-j5CiaBJ
U0qWjJr8q7KqIrijj|-32 13 18 zsBRYRLRvg2K
U0qWjJr8q7Kqi5sW6|-2 12 20 vgSbaSL6zY1I
U0qWjJr8q7Kr5qIqjJ|5 15 18 bSLcqacSvgBJ
U0qWjJr8q7r47qVqjrW|-68 12 19 ZfahohBRsk8O|-89 12 24 ZTahqhBRTi2K|-106 12 22 ZP8GPgBRwUah
U0qWjJr8q7r7qVUq66rW|-14 11 16 gZBRvgFNsk1I|-71 11 20 wU1IgZQZjZ3H|-75 11 19 wb1IgZ3HZQ5Q
U0qWjJr8q7sUKqjrW|-55 11 12 qhBRzq1Iwb5J|-76 11 20 ohBRwU5Csk8O|-118 11 23 wUQYfphoxoBR
U0qWjjqY7k5uj|24 14 20 vg5EqaBJzP2B
U0qWjjqY7kqiqhqjqW|-19 16 25 sk5Ezs1I-l46
U0qWjjqY7kr5qVqj6|-22 12 22 ZQ5E-j46sk3A
U0qWjjqY7kr5r5qW6|-20 15 25 ZQ3OvpOQme5E
U0qWjjqY7ksiUq6rj|-16 19 24 pZBRZQ5Esk46
U0qWjjqY7ktI4qWrJ|-30 15 25 pZ5EzqBRy-46
U0qWjjqY7ktU5qjqj|-18 16 25 zs5Eog46pZ9H
U0qWjrYq7rVsj|-40 14 21 -jEMqi5Eog1I
U0qWjrYq7siqj|-30 17 18 pZBR-j1IZQ8O
U0qWjrYq7tIqj|-20 17 29 pZBR-j1IoYQZ
U0qWjrYq7tUt6|-23 17 26 qiBRpZ1ItlCK
U0qWjrYq7tiqj|-43 13 24 oYCSvgBRYRLR
U0qWjrYq7u5qj|-42 13 21 qiCSoY1IvgBR|-45 13 18 oY1IvgBRYRLR|-46 13 22 -j1IoYCSvgBR
U0qWjrYriKsJJ|-197 11 16 xZ1IZpBRmeEM|-216 11 21 -jCSme3Awn8O|-222 11 12 me8OxZ1IZnOX
U0qWjrYsKrHqJrW|-57 12 19 ogZgvg1IqaCK
U0qWjrYu7Uq66rW|-70 15 24 vgEMqa5ExW46|-221 15 23 ngEMwn9Hqi29|-254 15 28 xognwn1IqaBJ
U0qWjsk85uj|6 11 15 vgCK-jBJzP2B|-7 11 17 pZQZxZCK-jBJ|-10 11 20 -j1IzYRAog9P
U0qWq6666qkq77551q8sjJq6|56 13 20 TM3UVUaUvgAI|-21 13 23 zP2BTM3UPB1B|-245 13 20 Vd5Q-l2TphaJ
U0qWq666Jrk7557i8sW6J|-20 14 17 -j1IzP2TjS5X
U0qWq666qkqL7sVHq66rW|-9 13 17 qaRHhZ2cZRAI
U0qWq666qlqK75r5sJJ|45 14 23 cULaxVEMTM3U
U0qWq666qlqK75s4rJq6|10 11 21 scRZcUZgUL3L|-32 11 13 -jSajU2Tph5J|-49 11 19 pZSZxZ1IzP2T
U0qWq666qlqU7qKsj6rJ|-64 12 24 og5JgZJSZS3x
U0qWq666sK755qLsjJ|47 13 31 xVEMTM3UVUaU
U0qWq66Jq7L7qKqiqHUqWq6q6|7 11 16 zY5Ey-1ImWIZ|-4 11 20 pZSZxZ1IzP5E|-10 11 14 sk5EpZSZjZ1I
U0qWq66WqLKkUqKqH5qjqJq6|-154 12 17 Ul5Xwp1Iqi2c
U0qWq66q8rXqGqhrJq6j|-24 13 20 Yf1Iph5C-j8O
U0qWq66qXLqXqIqIqjJ|-11 14 20 vg5C-j1IphJR
U0qWq66qXLqXqVqVqj6|-7 14 19 ZSJSx343-j1I
U0qWq66qXLqXqir4qWrJ|10 13 14 vgEMzY5EphAI|-2 13 19 pZLaZSJSx343|-6 13 16 phAQoYEMvg1I
U0qWq66qXLqXr5qhqjr6|-54 12 19 phSbwbJRqi5J
U0qWq66qXLskqIHqJJr6|-56 11 15 wbJRqi5Jzq46|-74 11 25 hZJRwb5JbJ3J|-78 11 24 vgJRwbRZgPLR
U0qWq66qk8qIuW|84 16 21 RK2Kqi5C-j46
U0qWq66qk8qK4xJ|-59 12 18 pZAQog1Iqi5J|-61 12 15 qi5JpZAQrb46|-64 12 19 rb5Jqi46pZLa
U0qWq66qk8qKqV5sW6|-15 14 16 qi5Cvg46-jAQ
U0qWq66qk8qKqVrijj|-19 14 19 zs1I-jRY
U0qWq66qk8qKqirHqJrW|-9 15 18 oYRYqi9PnfYf
U0qWq66qk8qKsIhjs6|-10 13 14 qiAQzq5JpZQZ
U0qWq66qk8qKt54qWrJ|-8 17 24 pZ5JoY9Hzq46
U0qWq66qk8qKtH5qjqj|-13 13 15 zsAQy-FNnf1I
U0qWq66qk8qKtVqgqW|-14 13 21 -jAQy-5CoYRZ
U0qWq66r8qI7uJ|-12 13 21 qaAIvgIRaR5Q
U0qWq66r8qI7uj|0 12 22 zP1Bvg8GPB3B
U0qWq66r8qIr7r4qWrJ|-47 14 25 jS3RpZahSh1I
U0qWq66r8qK4xJ|73 13 22 pZAQqi5JzP1B|63 13 20 ph5JSj46sk54|63 13 23 sk5JSj46zsAQ
U0qWq66r8qK7Gs5qjqW|-85 12 23 -jFNUd1Iqi3C|-87 12 15 sk1B-j5JzlFN|-93 12 21 qiFNUd3C-j1I
U0qWq66r8qK7q5qVqj6|-116 13 22 qi8Own1BXP5J
U0qWq66r8qK7qIqIqjJ|-22 13 14 YR5CvgLRqaRb
U0qWq66r8qK7qIrijj|-28 15 27 YR3R-jROvg5X
U0qWq66r8qK7qIs4Wrj|-98 11 19 YR2lsl3R_-1I|-159 11 16 meRYqi9Pph2l|-191 11 19 qiRZph8Ozq1I
U0qWq66r8qK7qVqVqj6|76 12 20 ZSLavp3CpaRa
U0qWq66r8qK7qVr5qW6|83 13 21 ZSLa-j1IzP2c
U0qWq66r8qK7qi5sW6|-50 12 16 bSLBphBSaR5Q
U0qWq66r8qK7qiIsJJ|-314 14 20 tlFVzsLaphar|-328 14 23 aR2czPAIPq3R|-379 14 23 ph2czqcK-j1I
U0qWq66r8qK7qiqVqj6|-61 16 22 -j1Ivp5Qtl46
U0qWq66r8qK7qir4qWrJ|-36 14 22 jS5JpZLavpap
U0qWq66r8qK7rhIqjqW|-96 13 20 sk1Beo5Jzs46|-106 13 17 eo5JpZSawUFN|-108 13 16 ph5Qsk1Izs46
U0qWq66r8qK7rhVqjqJ|-111 13 20 og1Ieo5Jsk46|-119 13 17 sk5eneAQzs46|-125 13 22 -j1Iqi8Gzq5J
U0qWq66r8qK7riijj|-53 14 21 pZ1I-j5JoYSZ
U0qWq66r8qK7s5qgr6|37 13 16 nSRZqi1IzP2B
U0qWq66r8qK7sVHqJrW|74 15 30 jS5JSjAQsk46
U0qWq66r8qK7t5HqJr6|-129 15 17 lr1Iqi5Jzq3C
U0qWq66r8qK7tIqgqW|-66 14 19 ph1I-j5Cog46
U0qWq66r8qKUqKqHsWq6|-151 13 23 ph1IhaRZaSIS
U0qWq66r8qKqV57qiqJ66|20 13 16 YRLR-q2KvgRg
U0qWq66r8qKqVXq4qjWj|-236 13 17 pZ5XwbRYmeXg|-279 13 26 qi1I-jbipi2K|-282 13 22 YRLR-j2KxW1I
U0qWq66r8qKqeqUr6qJJ|-24 11 15 qa1IzPRaZ343|-63 11 19 wU1IZbRZULEL|-93 11 19 -j1IZxFN
U0qWq66r8qKqh7qVqjrW|-62 15 26 haLaqi5Jvp46
U0qWq66r8qKqhsjrW|-64 15 16 wb5JbJ3Jqi46
U0qWq66r8qKqi73q5qj6qW|-33 15 21 qi5CgY2Kxf9H
U0qWq66r8qKqisW6|-21 11 15 vgAQ-j1IwUQZ|-25 11 18 -jAIvgFNwbLa|-33 11 21 wUFNUL3LvgAI
U0qWq66r8qKqisj6|-21 13 18 -j5JoYJXvg46
U0qWq66r8qKr7qHsW|-120 11 14 pZAQwUQZxZ1I|-132 11 18 qi5JgPJCph46|-132 11 18 ph5XmeXgng46
U0qWq66r8qKrIsW6|-168 13 35 zq5J-j46jSAQ|-174 13 20 -j5JjS46zqAQ|-207 13 21 pZ5J-j46zqAQ
U0qWq66r8qXGqKqVqj6qJ|-89 11 20 vpFNUdEUdk2c|-94 11 21 vg5Xha3Z-qZa|-132 11 18 me2TvgahzhTh
U0qWq66r8qXq557rHj6rj|-38 12 26 jS5JxWLBSh8O|-150 12 22 xW2BWf8OXP5J|-157 12 18 qi5XjS46zq54
U0qWq66r8qXqKrijgqW|-42 12 13 xWAIWY2KYWKR
U0qWq66r8qXqX5shq6|-70 12 16 qk2K-jFVtdEM|-82 12 22 phAQsk1IzsQY|-134 12 18 rj1Iph5Xwp8O
U0qWq66r8qXqk5qIqj66|-90 13 15 bSLchZaizP1I
U0qWq66r8qXqkqHVqW6j|-177 13 26 ja5Q-jLcpZSZ|-201 13 25 zY5QxqQ-_-3Z|-228 13 25 xq1IgaLRog2K
U0qWq66r8qXqkqVHqJ6rJ|-46 13 23 jS5Qog46hZQC
U0qWq66r8qXqkqVqg6qJ|-140 12 16 vg2czqcqxqah|-195 12 25 haLaxq2Tscap|-199 12 19 pUahxh3hzhFN
U0qWq66r8qXsIqj6|-20 12 18 x343-j1BvpL4|-67 12 21 -j3xyx1Ixy8O|-80 12 20 xo5Q-jSajZ1I
U0qWq66rYk7qVr5qW6|86 13 16 ZS2KvgNc-j1B
U0qWq66sL77r5qIEqJ66qJ|-158 13 14 bS5CvgRZgR1I
U0qWq66sX5qlqiqW6|82 11 17 -j2czq1Iy-5C|79 11 16 -q3dskdVzsVS|72 11 19 vp1I-j5CzP46
U0qWq66sX7ql5qeqW6qJ|-140 14 24 phaQbS1IjkFV
U0qWq66sX7qlIr5q6J6|-290 12 18 phaQzsAI-q|-311 12 21 vgagpgAI-q|-407 12 24 zs5QsaRavgDT
U0qWq66sY7qGtJr6|1 11 15 -jRHjSHYSY2K|-26 11 15 ph1I-jRHYf2c|-33 11 22 vgRHYP1I-j5J
U0qWq66sY7qisjq6|-55 15 20 aR3RxjRKzPAI
U0qWq66sY7sVqj6|-58 14 19 -j1Izq2Tvg3B
U0qWq66sY7tIjj|-16 13 17 vg5QzsRgng46
U0qWq66siqVYqKqW66|-140 13 17 -jcrxqr_wi1I
U0qWq66siqVr74qJ68r6|-136 13 14 xqr_wi1Ivg5X|-286 13 31 zPAIxqr_PY9P|-772 13 17 wirxiU5XogXC
U0qWq66siqkLq5qj66|-124 12 17 hZaizPAIPYcS
U0qWq66skRLr4rJq6J|-44 14 19 zY3CgRXRYRAI
U0qWq66skq8r4IqJJq6|-23 13 20 phAQ-j1Izq5C
U0qWq66skq8rVqEJqW|-177 11 20 og2TgSTKve1I|-241 11 23 oa2KmeDTaSXo|-432 11 15 oW2BWfBTve1I
U0qWq66ukqIUjWq6q6|-6 15 21 xq3CjZAQwe9H
U0qWq6JqlqIKuW|162 14 22 -jLRzY1IpZRH
U0qWq6JqlqKKqIrHqJrW|45 12 21 wbCKqiAQoY1I|37 12 18 oYRYqi2KvpKR|25 12 18 ogCKwb5Jqi46
U0qWq6JqlqKrVq3qj6JqW|-63 15 26 cULahaRax343
U0qWq6JsKVqLqTqj6JqW|-77 12 17 haRax343wi1I|-131 12 27 wi2T-j1IjdCK|-135 12 21 wbCShaRax343
U0qWq6Wq7XqIYisj6|41 12 15 SJAJ-j|22 12 15 -j5EzPAIPqJS|0 12 14 zPAIPqJSZS3x
U0qWq6WqY7q7qV5sW6|-1 13 22 YR5ExW2BWO46
U0qWq6WqY7q7qir5qW6|-11 12 24 oY5EYR46-jLR|-28 12 19 -j5EoYAQZQ46|-29 12 17 zq5E-jAQy-46
U0qWq6WqY7q7qirHqJrW|-8 13 20 oYRYqi5EzYAQ
U0qWq6WqY7q7rIqVqj6|-49 11 18 zq5E-jAQy-46|-51 11 18 -jAQzq1Iy-2T|-60 11 15 nX3JweAI-j5E
U0qWq6WqY7q7rIqhqjr6|-35 13 20 qiAQzq1Iy-3A
U0qWq6WqY7q7sIhjs6|-33 12 14 wnAQqi5EzP2B
U0qWq6WqY7q7tH5qjqj|-17 14 19 pZ5Ezs46y-AQ
U0qWq6WqY7q7tVqgqW|-22 13 18 pZ5E-j46y-AQ
U0qWq6jqLKkqirHqJrW|3 11 17 qi2TzhThxh1B|0 11 19 oYCKqiAQYRKR|-9 11 18 og2TwbCKqiAQ
U0qWq6jqLqKkV5sW6|41 15 17 YRAIRI1I-jCS
U0qWq6qkLsVsj|-6 12 17 vgAQ-jCSzP1I|-12 12 21 phEMsk5EzsAQ|-31 12 21 ogAQzP1Bph8G
U0qWq6qkLsisj|-30 12 18 vgJRqiAQ-j8G
U0qWq6rLqKqVsj|19 14 15 YRLRpZCSZS1I
U0qWq6rLqKr5sj|52 13 23 aSLBpZCKogAQ
U0qWq6rLqKrIsj|-48 15 20 qiEMzqAQ-j1I
U0qWq6rLqKsUsW|-43 11 16 pZAQqiCK-j8G|-58 11 21 phAQqaRZgqCS|-73 11 22 -jRZgv1IogCS
U0qWq6rLqKsVqj|-22 12 14 pZ2TwUCKvp1B
U0qWq6rLqKsiqj|-60 12 18 -jAQqiEMzq5E
U0qWq6rLqKt5qj|-22 13 20 -jAQpZ1IvpQZ|-23 13 15 pZAQ-j1IoYQZ|-51 13 21 oYCSYRLRmeAQ
U0qWq6rLqKtVqj|-38 15 28 -jAQzs1IpZ3H
U0qWq6rLqKthsW|-112 13 20 skFVpZVdzsAQ
U0qWq6rLrEq7sjqW|-363 13 18 Vx1I-qCSvgFV|-389 13 30 Vq1IvgIZqxCS|-392 13 24 Vd1IzP2B-qIX
U0qWq6rLs57rHq6rj|-47 13 21 qi1IphCSzq5J
U0qWq6rLs75sW6|-12 11 14 -j8Gqi9PmW|-29 11 14 qiCSzYSZiZ3C|-41 11 17 xW1I-jLRWYRH
U0qWq6rLsX5sW6|-283 12 16 ph1Ivg2cxpcT|-288 12 18 vg2TphCKwi5X|-293 12 23 pZ2Tog1B-q
U0qWq6rLsXqHrJq6|-135 14 23 pZ2TtlCK-q1I
U0qWq6rLsXqVqj6|-150 12 21 tl2TvgahzhTh|-152 12 24 wU3RULCLxqRO|-158 12 23 vg2cxpahzh1I
U0qWq6sk5qlsj|88 12 21 pZDLrjaUvgUD
U0qWq6skqi8sW6|-142 12 17 vp2TpaTa-qCK|-144 12 14 -j2TjdTBzhAQ|-149 12 18 vgagngCK-jAQ
U0qWq8sk5uj|38 13 19 -jAQog3O|26 13 20 pZAQog1I-jQZ|19 13 22 rbAQ-j1IogRZ
U0qWqJ6JqLqX5KqVsJJ|69 15 27 cULa-j5QpZSZ
U0qWqJ6Js7557q8sjJ|77 16 23 -j5QpZSZzhBR
U0qWqJ6Js7557qYsJJ|127 14 21 tlcryr3UpZUT
U0qWqJ6Js7557siq6866|157 12 31 yr1I-jBRpZ2T
U0qWqJ6qX8qkqIGsJqW|19 12 13 qi9H-j29me5C|17 12 16 -j5CqiLVoY46|1 12 19 me5Cqi46zq9H
U0qWqJ6qX8qkqIrHqJrW|23 14 18 qi9Hzq29y-5C
U0qWqJ6qlqX5uW|38 14 21 scBRcULaxVEM
U0qWqJ6qlqX7q3Isjr6|-7 13 22 phAI-jBRaRIR
U0qWqJ6qlqX7q55sW6|51 13 16 ZSLarjaQ-l1I
U0qWqJ6qlqX7q5qhqjqW|9 13 21 qi1IpZ5X-q46
U0qWqJ6qlqX7qI5sW6|32 12 16 aTSZ-jAQog1I
U0qWqJ6qlqX7qIr5qW6|109 14 14 ZSLavpBRrb5Q
U0qWqJ6qlqX7qVqHrJq6|-4 13 19 aTBRscRZcUZg
U0qWqJ6qlqiqKsj6|29 14 19 -jAQogBRzP1I
U0qWqJ6rLq75uW|134 12 23 xVND-j1IpZIZ
U0qWqJ6sV7q5LsJ6|26 11 17 vp1I-j5Qqi3C|25 11 20 -j1Ijp5XmeXO|22 11 19 vg1IwpBJgaTa
U0qWqJ6sV7qYqiqW6|134 11 14 vpBRrb1I-j5Q|102 11 19 -q1IvpBRrb5Q|100 11 19 -l1IvpBJpaTa
U0qWqJJqY7qKqIqIqjJ|-24 12 19 vg5E-j1IphBR
U0qWqJJqYqXKqI5sW6|255 14 18 bSLaphaQhZQK
U0qWqJWqLqXXVqhqjqW|5 12 14 -j1IphBRYRLR|0 12 18 phBRYRLR-j1I|-8 12 19 qa5QtlBJ-j1I
U0qWqJqk8s5sj|-11 15 18 qiAQ-jBRpZ8G
U0qWqJqk8uht6|-3 13 21 qiBRzq5JpZ9H
U0qWqJr8qXisj|-83 13 22 qiBRpZSaoYAI|-88 13 19 phBRsk1IzsFN|-89 13 22 skBRph1IzsFN
U0qWqJr8qXq5sj|-92 11 22 wn5XnS46qi|-104 11 22 meBRwn1Bqi8O|-146 11 19 XPBRwn5JoYRZ
U0qWqJr8qXqiqHUqWq6q6|160 15 21 jS5Xzh46y-54
U0qWqJr8qXr5sj|14 13 18 bSLc-jBJqaJS
U0qWqJr8qXrVsj|-88 11 17 oYAIvgBRpZSZ|-119 11 20 ogBRpZSZgZAQ|-124 11 23 qiBRpZSZiZ5J
U0qWqJr8qXrht6|-107 13 15 phBRogFN-j1I
U0qWqJr8qXriqj|-50 12 18 oYAIpZSZxZ5C|-67 12 21 qiBRpZSawpAI|-85 12 20 ogBRpZ1BZSBS
U0qWqJr8qXs5qj|-62 12 19 wn1IoYBRYRLR|-85 12 19 qiBRwn5JoYAI|-85 12 24 oYBRYRLRwn1I
U0qWqJr8qXsHsW|-41 14 17 qa5XmeXgpg46
U0qWqJr8qXsVqj|-38 14 27 -j1IoYBRYRLR
U0qWqJr8qXt4t6|83 12 22 jSBRpZ5Jwb46
U0qWqJr8qXt5qR6qJ|-179 12 17 pZBJvg2KZSJS|-213 12 25 qS5Cvg46pZ54|-300 12 21 vg1IpZIZqSZK
U0qWqJr8qXt5qj|-126 15 26 -lBRlr2Kqi5J
U0qWqJr8qXtIqj|-46 14 19 oYAI-jSajZBR
U0qWqJr8qXtUsW|-121 12 21 ogAQrjBRlr2K|-123 12 18 sk1IogBRpZ2T|-124 12 20 rbBRbS2lSL3L
U0qWqJr8qXtVqj|-54 12 13 oY1IvgBRYRLR|-78 12 23 qiBRpZ1BoYSZ|-85 12 19 phBRvpAQqa1I
U0qWqJr8s57sW6|-117 12 13 -j5XwpXpxpAQ|-128 12 23 xZ1IZxBR-jRY|-145 12 21 meBRqiRYzY5Q
U0qWqJr8s5Kr4q6rj|-51 13 17 jZBRYR3RqiAQ
U0qWqJr8s5Xs6W|-190 14 27 vgBRpZRYwb5X
U0qWqJr8sH7vJ|-60 15 18 phAQZfahqhBR
U0qWqJr8sI7qIqj6|-21 11 16 wUAIrjBRjaRa|-29 11 22 wbBRqi5CgY46|-29 11 16 gYBRYRLRqi2K
U0qWqJr8sI7qiqW6|-19 13 17 oYAIZR5J-q1G
U0qWqJr8sK5sW6|-87 13 30 aS3C-j1IzqIS
U0qWqJr8sKqVqj6|-20 12 16 gZBRvg5Xqi46
U0qWqJr8sKr5qW6|-20 13 18 iZBR-j5Jzh46|-97 13 22 xZBRZx5JoYRY|-136 13 21 -j5XwpXpxpZi
U0qWqJr8sKrHqJrW|-51 11 16 jZBRwb5JbJ3J|-73 11 18 xZBRZx5CwbAQ|-85 11 18 wU5Xvp1ImeXC
U0qWqJr8sV7sW6|-124 13 31 aSLa-j5CzqBJ
U0qWqJr8sXqHUrjq6|-108 15 25 j-BRph5XqiAQ
U0qWqJr8skq4rWj|-150 13 17 pZ5XxhBRwbLa
U0qWqJr8skqVqj6|-181 14 22 ibBRzq5J-j46|-183 14 19 pZbizhBR-j5X|-194 14 28 zqbipZBR-j5X
U0qWqJr8u4qj6qJ|-72 11 22 qaBJ-qEM|-109 11 18 -j5XxfXOwUFN|-114 11 17 xoBRwU5CuxAI
U0qWqJr8uTqW6qJ|-124 12 24 -jEMzYBRYf5E|-130 12 19 zq5XogXCgY46|-138 12 22 meBRoY1I-jRY
U0qWqJrYq7qVsj|99 13 20 wNENvgBJZSJS
U0qWqJsLKr5qeqW6qJ|-156 14 17 bS1IjkBJzPJS
U0qWqJsirLs6|96 13 31 wb1I-jBJbU3B
U0qWqJskYq5sjqW|-816 12 15 pZBRZS3BogRa|-860 12 17 og3LphVbwbSb|-877 12 21 -jVbpZBRwb5X
U0qWqJskilrjj|-181 13 14 xqBRphaLqS5C|-209 13 18 vgagpgBRrb1I|-217 13 21 phaL-j1IhZSZ
U0qWqJskqGLsjr6|-212 13 15 vgagpgAIxq3C
U0qWqJskqGqlrJq6j|-190 12 20 pgAIxV3LVl5Q|-226 12 23 ngBRYfAI-q5J|-684 12 20 YD4DpgBRxVEM
U0qWqJskqILsJJ|-176 13 22 -j1IzqFNy-aU|-197 13 21 vgagng1I-jSa|-208 13 25 xqBRvg1I-j2T
U0qWqJskqIlrjj|-216 12 17 qi3dxj1IjsIX|-263 12 21 vg3dga5Q-lQC|-287 12 21 pZ3d-l5Cvpci
U0qWqJskqV8sW6|-45 12 21 zhBRZS5Qha3d
U0qWqJskqiLsJqW|-830 13 19 pZctZRtz|-856 13 18 tlBR-j5Qlc2c|-887 13 17 vg5Q-lctgRtz
U0qWqJskql5sW6|-157 14 23 -j5QxqBRvg46
U0qWqJskqlVs6W|-216 13 16 xqBRvg1IgaIZ|-222 13 24 pZBR-jSZxZAQ|-237 13 25 vgagpgBRxV1I
U0qWqJskqliqjj|-133 13 15 xqBRphaLqS5C|-170 13 20 pZBR-jSZxZDL|-177 13 23 phaQ-j1IjSIS
U0qWqJskqlq5qjW|-212 15 17 xqBRrjaJqS2K|-236 15 27 ph5XvpapwpXp|-260 15 29 vgagpgBRwn1I
U0qWqJskqlqIqjJ|-113 12 18 xqaLqS5CpZ46|-125 12 14 -j5QpZSZzhBR|-194 12 22 phaLhZSagYAI
U0qWqJskqlr5qW6|-198 12 26 xqaLpZBJvg1I
U0qWqJskqlrIqJJ|-136 12 24 xqBRphaLqS5C|-165 12 21 zsBR-q5Qy-1I|-171 12 24 phaL-j1IzsBR
U0qWqJskqlrUq6rJ|-227 11 13 pZBRZS2lsl5X|-230 11 17 vgagpgBRxV1I|-250 11 17 phaLrbSblbBR
U0qWqJskqlrVq6W|-150 12 14 xqaLqS5CpZ1I|-173 12 17 phaQ-j1IjSIS|-226 12 26 -j5QpZSZzhBR
U0qWqJskqlsgr6|-124 13 18 -j1Iy-BRpZSZ|-165 13 21 pZSZxZBRvgaL|-172 13 21 phaL-j1Iy-BR
U0qWqJskqlshrJ|-163 11 17 pZ1IrjaLZRIC|-192 11 20 vgagqg5QzYAI|-210 11 20 phaLhZSZqZBR
U0qWqJsksIqWWq6|-154 12 18 pZ1Iuv5CZSIS|-170 12 20 uvBRpZ5JZSJS|-195 12 31 -j1IzPSaxq3C
U0qWqJsksLUqWq6q6|-179 15 23 ng1Iuv5CzPSa
U0qWqJsksVHqJ68r6|95 14 15 yr1IwiBRr-5C
U0qWqL6sX5uW|270 14 20 xVEMTMCMzh3L
U0qWqLskqVsj|80 15 21 ZSCMrb1Iqa5Q
U0qWqW6qY7u3HqJ6r66|-27 11 14 y-5Ezy46tlBJ|-31 11 13 tl5EwUBJoY46|-35 11 15 wU5EtlBJy-46
U0qWqW6qk8qKqI5sW6|85 12 20 aS5EzYNDrb
U0qWqWqlqkqIsj|23 16 22 wbCKqi9H-j5J
U0qWqWqlqksht6|29 13 19 skCKzsBRpZ1B
U0qWqWqlqktIqj|11 12 18 -jCKpZAQqi5C
U0qWqWqlsXqHrJq6|-55 11 16 phahzhBR-jCK|-57 11 16 rjBRjaRaph1I|-65 11 20 pZCKrj5Xja46
U0qWqWqlsXshrJ|-138 12 24 qkBRph2cxpah|-139 12 14 oYCKqkBRvg1I|-190 12 21 qbCSbV1IVL3L
U0qWqWqluGqj6r6|-47 13 22 -jEMy-5Ezy46
U0qWqjqY7sIsj|21 14 20 aSLVpZBJrb5N
U0qWqjqY7sVsj|-44 13 15 qi5E|-45 13 19 ogAQqi1I-jBR|-47 13 17 -jAQogBRqi1I
U0qWqjqY7t5sj|-36 13 15 oYAIvgBRpZ5E
U0qWqjqY7tIqj|-33 14 22 qi5EnXLapZ8O|-34 14 18 nXBJwnCSqi8O|-34 14 20 -j5EnXLapZ8O
U0qWqjqk8risj|53 16 24 vgBRqaRagaNT
U0qWqjqk8s5sj|64 12 22 vgAIpZBRwbRa
U0qWqjqkqIYu6|23 12 13 pZBJ-jJSjS1B
U0qWqjqkr8uj|-88 12 20 pZBRoYRYqaCS|-95 12 19 qaBRaR3RvgRJ|-125 12 23 qi5EpZVLoYAI
U0qWqjqks58sW6|-132 13 25 -j5EoYBRzh2K|-133 13 18 zhBRoY5E-j46|-141 13 25 oYBRYR3R-j5E
U0qWqjqks5Ys6W|-121 12 23 qaBRzqcNaR3R|-155 12 16 rjcLvgBRqaAI|-180 12 25 -jcLoY5EvgBJ
U0qWwLsj|-142 14 20 pZBRoY2T
U0qWwlsj|-149 14 14 qaBRzqcNaR3R|-162 14 24 pZBR-jEMoYRY|-171 14 17 -jcLzsEMoY5E
U0qWxlrJq6|-152 15 19 ngCSpZ1IuvSZ
U0r666qK77t55sW6|120 14 14 vgBJrbJR-jRa
U0r66Wkr5XuJ|27 12 20 qa6L-jBRjSLa
U0r66Wkr5rKsW6|52 13 18 xZ6LqaGPzPAI
U0r66qX7tVsj|65 14 23 pZ29zhCKoY1I
U0r66qXr7qVsj|97 14 19 WP29vgGPu090
U0r66qXr7rVsj|42 13 18 pZCKmW29vpAQ
U0r66qXr7tVqj|10 12 19 pZ29-j|9 12 17 -j6LpZ29mWPX|8 12 13 mWPXpZ29-jCK
U0r66sX7qisj|-34 12 22 qiOXzPCSme29|-37 12 16 XO29wn0O-j6L|-48 12 20 ogOXgX1GqiAI
U0r6J66kKr7qV57qHIqJ66q6|4 12 24 rj6LjaLagaRa
U0r6J66rkI77q5sjJ|-43 11 16 ogOXgX1Iwp2c|-74 11 22 wnOXnS1ISZIZ|-113 11 24 qaOXxR3RaR5Q
U0r6J6q7rK5r7sW6|-66 13 21 oYDTvgCKxW3B
U0r6J6q7rK7tH5qjqj|0 16 20 zs6Ly-CKoYRY
U0r6J6s7K7tH5qjqj|8 14 21 zs1IpZ6Ly-QZ
U0r6W6qkqXq7V5qTqj6r6|52 12 18 aSAQog1I-j5C|41 12 17 vgWe-qenwn5C|23 12 16 aRKR-j5Jy-6C
U0r6W6rkXr7q4u6|-85 12 17 mW1Iph6LskFV|-97 12 21 qi6LmW5Jph46|-112 12 24 phOWfpairi6L
U0r6W6rkkqI75qVqW66|-137 14 16 zq1B-j5Xvp6C|-144 14 20 -j1Bzq6Cy-CM|-161 14 20 ve5Xwp6CeoXp
U0r6WWKXXs55sW6|34 11 19 oY5Evg1IZRIZ|33 11 15 mW5Evg1IZRIZ|31 11 15 vg5EmW6L-j9H
U0r6WqksKsgr6|-120 14 19 -j6LmeXeue0e|-131 14 20 meXeue0eve6L|-132 14 21 qi6LzqEMmeXe
U0r6Ws7XsIqj|-3 14 19 -j2cqiCStlcj
U0r6jW7kXri5sW6|47 12 15 ogAQzhBRaS1I|46 12 21 -jBRaSAQog3A|44 12 19 zhBRaSAQog2B
U0r6jkrkisj|-46 12 18 qa6LphBRaRLR|-50 12 19 phBRqaRaha3x|-60 12 23 qi1IpZBRZSIS
U0r6jkrkqVsj|79 14 20 ZSBR-j1IwbDL
U0r6jqkrkV5sW6|61 13 17 zhBRaSAQog2B
U0r6jrkkisj|-28 12 17 qa6L-j1IzPLa|-46 12 25 -jSajZ6LphBR|-63 12 21 qi6LpZSawpBR
U0r6jrkkqVsj|121 13 21 ZS1I-j3CwbDL
U0r6jrkks5qj|-18 12 19 wn1IqiBRzP5J|-35 12 24 qiBRwn5J-j3C|-42 12 27 oY6Lwn1ImeBR
U0r6qJKqKqIqVsj6|92 12 19 -jBJzY1IxqJR|87 12 24 vgBJrb6N-j5E|82 12 19 zYBJ-j1IxqIO
U0r6qJKqKsIsj|37 15 16 pZBJoY6Lvg5E
U0r6qW7qXrisj|45 12 20 qaCK-jBRaS6C
U0r6qW7qXs5sj|57 12 25 pZCKzhBRaSAQ
U0r6qWr7qXq5sj|116 15 21 pZAIvgEM-j5E
U0r6ukisj|56 13 20 -jBJvgEMpZ5E
U0r6v7sj|-129 15 21 wn6LmeXeveEM
U0rJ66qKr77tH5qjqj|3 13 19 zs29pZCKy-6L
U0rJ66sK77tH5qjqj|18 14 19 qaRavg8GgaCK
U0rJ6sX7qisj|56 13 18 YP8GqiCSpZSZ
U0rJ6sX7tUt6|40 15 20 qa8GpZQZjZ29
U0rJJqKrKrVsj|-96 12 17 cUCSpZSZ-j5Q|-98 12 13 tlFVcUCSpZSZ|-104 12 18 qiCSvgFVcU2c
U0rJJqKrKsUsW|-17 12 17 pZ6Lwb8GqiAQ|-24 12 21 sk6LzsCS-jSa|-25 12 21 -jRZgP1IqiCS
U0rJJqKrKsiqj|-11 11 17 sk6LzsCKoY5C|-16 11 16 -j6LskCKzs29|-19 11 17 wbAQqa1IaR3R
U0rJJsKKqVsj|74 13 21 YR6Lqa8Gxo29
U0rJW6krX5uW|286 16 22 xV4CVq34qSC3
U0rJWq7XsIsj|-1 13 21 sk29-j9jqjAQ|-4 13 16 -j29pZ6LvgBR|-4 13 21 vg6Lsk29-jAQ
U0rJWq7XsVsj|30 14 22 qa29zhAQog6L
U0rJWq7Xsisj|20 16 20 pZ29zhAQ-jQZ
U0rJWq7rXq5sj|-30 12 18 wn5XnS6LqiBR|-46 12 18 XPBRwn5J-j3C|-47 12 25 meBRwn5Jqi6L
U0rJWq7rXqVsj|113 15 24 ZS1I-j29wbDL
U0rJWq7rXrVsj|-19 11 20 vg6Lqa5XzY1I|-25 11 16 qa6Lvg29-j3C|-28 11 18 ogBRpZSawb6L
U0rJWq7rXrht6|-46 11 16 pZ5eneSaqiBR|-68 11 18 qi6LpZ1IZSIS|-88 11 17 sk29-j5eneSa
U0rJWq7rXt5qj|-49 11 13 qaBRpZRaZS3x|-53 11 17 vg1Iqa29ph5Q|-57 11 17 ogBRpZ5JqaRa
U0rJWq7rXtUsW|-41 11 17 qiBRpZ5JoYSZ|-45 11 18 ogBRpZ5JZSJS|-50 11 17 qaBRpZRaZS3x
U0rJWq7rXtVqj|-19 13 20 qi29pZSZiZ3C|-21 13 22 vg29qa6L-jLa|-22 13 19 qa29-j6LvgLa
U0rJWq7t57sW6|-40 11 22 xZ1IZx29me6L|-49 11 18 meAQqi1I-jZi|-68 11 19 -j5XvpAQmeXp
U0rJWq7tH7vJ|11 13 31 phAQZP8GPgai
U0rJWq7tKr5qW6|30 12 13 iZ6L-jEMvgBR|-39 12 20 xZ6L-j29ZW5C|-42 12 20 xj1IiZ3Czq29
U0rJWqkq7t5qj|4 13 18 qa29zP9a-ja9|2 13 18 -j6LqaLazPAQ|1 13 20 pZ6LqaLazPaL
U0rJWs3rXqiqjr6|147 13 17 vg3UPzBRnf6L
U0rJWs7XqVsj|200 16 25 ZS29-j8GmW6C
U0rJWs7XsHsW|45 12 21 gPBRpZ8GPgSZ
U0rJWs7rI7qIqj6|34 11 15 wbBRqi8G|11 11 18 xfAIwb8OmWPX|2 11 19 rjBRjaRaxoDT
U0rJWskq7IqVqj6|181 13 20 ZS8O-j29qa9a
U0rJjkrkqIsj|43 14 21 vg29wUFNUdEU
U0rJqJrKqKVsj|84 15 23 YP8Gqa29vg6L
U0rJukr4sW|-6 11 14 gW6L-jCKqi29|-28 11 20 gvCSmeBRqi6L|-38 11 17 gRCKRiBR-j6L
U0rJv7sj|-26 12 18 qaCKzYBRaRKR|-60 12 20 xW29|-79 12 22 qiBRnfYfmfCK
U0rW666q7XqK7qVrVq6TqW|-12 12 19 ZSLSqa6LaRIR|-13 12 19 -l5Cy-1GvpSa|-17 12 19 og1GqaRasaSZ
U0rW666qkq77qkrHqJrW|-92 12 22 ogZgvg2Kqi1I|-112 12 29 qiZiwi2KzP1I|-127 12 20 sk1Izs2KmeFV
U0rW666s77KqXq4IqjrW|-49 13 17 sk6LhaTaoYRZ
U0rW666s77r7q4rJrW|-63 12 26 vg2Kwb1Iqi5C
U0rW666s7K7qUsjrJ|-55 11 13 ag8GmW2Kve3Z|-80 11 20 zP2BagBPgP8G|-141 11 21 ak1IveFVtd6L
U0rW66qK7r7qIqhqjqW|13 14 18 -j6LqaIQsk1I
U0rW66qKr57uJ|23 14 30 RI1Iph6Lvg5X
U0rW66qKr57uj|67 13 20 xqIRqS2K-j1I
U0rW66qKr5qksW6|-23 11 13 xZIRqa1IZR5J|-49 11 20 qaZiwi5XvgIR|-59 11 23 me3OxpOR-jIQ
U0rW66qKr5qksj6|16 12 18 xZ6LwU5CvgIR|5 12 15 -j5XogZgvgIR|-11 12 14 zq5Q-jIRy-1I
U0rW66qKr5r7r4q6rj|-12 12 15 jZIRph6Lvg5Q|-93 12 23 j-IRph6LhaLa|-331 12 25 jS3RpZ
U0rW66qKr77riijj|-62 13 19 oY6LpZSawp5J|-66 13 20 pZSaoY5Jwp6L|-86 13 25 ph6Lnf5Jwn3C
U0rW66qKr7qV1sW6qj|-24 14 24 -j6Lvg5Cqi46
U0rW66qKr7qV47sJrj|-12 14 24 YR6LvgIRph5Q
U0rW66qKr7qi73q4r6qJ6|-43 15 25 qi5CrjDTscCd
U0rW66qKr7qisW6|-21 12 18 vg6Lme2T
U0rW66qkqI7uj|-26 14 25 qa5QaRKRzh6L
U0rW66qkqK5uW|94 16 20 RK2Knf5Cqi1I
U0rW66qkqK7qVrUq6rj|-13 13 18 YRKRpZ6Lvg1I
U0rW66qkqK7r5qVqj6|-29 12 19 og1I-j5Jsk6C|-29 12 20 -j1Iog5Jsk6C|-30 12 18 sk6LaSLBrb1I
U0rW66qkqK7tH5qjqj|-11 12 14 zs1IpZ6Ly-QZ
U0rW66qkqXqeqUr6qJJ|-43 12 17 qa1IzP8GPI9I|-79 12 15 Zx6LqaLagaRa|-95 12 22 -j1IZhRZgv6L
U0rW66qks757q5q4W66rj|-43 13 17 qiZiri6LpZ1I|-78 13 21 eX5Xsk6Lzs46|-81 13 21 sk8Ozs1IeX5X
U0rW66s477qksjqJ|-385 14 25 qi8GPeZiwi6L|-414 14 22 Pe6LqiZiwi1I|-464 14 25 mW8GPe1Isk6L
U0rW66sI77uW|-31 13 22 nX8OogOXgX1I
U0rW66sI7r7r4qJrW|-44 12 17 jZ5Qwb6Cvg1I|-57 12 20 jp5QpfQJvg6C|-130 12 17 j-5Qqi1IvpQH
U0rW66sI7rKsJJ|-144 12 16 wb5Qqi6Lvg1I|-151 12 19 -j5Qwb6Lqi1I|-186 12 25 xh6Lwb5Qqi46
U0rW66sIKqI7sW6|-43 13 20 -j1Iqi5QiZSZ
U0rW66sK77Hwj|-125 13 19 ph6LqaFNUj1I|-197 13 34 UjSaj-3Oog1I|-215 13 20 Ul1Iph6LskFN
U0rW66sK77qVqVqj6|53 14 16 ZS1Iqa6CaR3R
U0rW66sK77r5qVqj6|14 13 19 bS1I-jEUpZUc
U0rW66sK77rUuW|-167 14 18 sk5CphCdkd1I|-206 14 26 djSaj-1IphDT|-496 14 20 oY3dYR5Jskd3
U0rW66sK77riijj|-39 14 21 pZSZiZ1I-j2c
U0rW66sK77s5Vq6W|-66 13 21 zP1Iwn5J-jDL
U0rW66sK77s5ijj|-79 12 17 qa6LaRLRvgRb
U0rW66sK77sIq4Wrj|-112 12 17 sk2Tzs|-128 12 20 ph1IskFVzsVd|-131 12 17 ve1Iph5CskFV
U0rW66sK77t45qjqj|64 13 22 jS5JSj6Lzs1I
U0rW66sK77tI4qWqj|-99 13 16 ph5Czs1IqaRa
U0rW66sK77tIqgqW|-55 14 24 ph1I-j6Ly-5C
U0rW66sK7HqXvJ|-228 13 21 TkFVqi6LphVd|-234 13 23 TiRZiY9PYe6L|-306 13 24 scFVzsVcTk2K
U0rW66sK7qh7qVqjrW|-55 15 24 Zfahqh1Ivg6L
U0rW66sK7r7q4u6|-62 13 19 phahoh1IskFV
U0rW66sK7sHKqjrW|-57 14 23 qh1Izq5Jvg6C
U0rW66sKKHqKsjrJ|-60 13 21 UaDTag2Kve1I
U0rW66sKKqI7rVjgqW|-61 13 17 qi1IphFN-j5J
U0rW66sKKqX4r4rjq6|-30 12 18 qiDTak1IzPSa|-55 12 17 ak1IqaFVtd2c|-90 12 23 ph1IskDTap2K
U0rW66sXqesW6qj|-19 12 21 qa1IZR3RaRIX
U0rW66sXqh7sJrj|-7 12 22 ph6Lvg5QhaLa|-32 12 20 vg5QZfQHqi6L|-39 12 20 qi6Lph5JhaLa
U0rW66sXqkqUqj6qJ|-33 13 20 xZ6Lqa1IzP2B|-189 13 23 gv6L-j5Xvp46|-361 13 29 xW1IgP6L-j2B
U0rW6Jq7r5KuW|122 13 25 oY6L-jIRYRLR|97 13 24 RI1IzY6L-jCS|90 13 26 -jIRzP2BoYBP
U0rW6Jqkq774xJ|-89 12 17 Sj1IphCSqa2K|-202 12 29 ShQYhbCSbl2c|-508 12 18 qaLSaR6LzY8G
U0rW6Jqkq77tH5qjqj|-13 14 25 pZQZjZCSZf2K
U0rW6JqkqKqkrH5q6Wqj|-12 11 20 jZCSZf2KzsLT|-59 11 19 ogCSgZSajp2K|-79 11 20 zsCSogZgvg2K
U0rW6Js77Ksh5qjqj|13 16 26 zs1IpZ6Ly-QZ
U0rW6Wqkk5r7sW6|-60 14 26 -q1Bvg6Lqk5E
U0rW6Wqkk7rIqhqjr6|-50 18 24 qi6LzP2BPq5E
U0rW6Wqkkqi7r54q6JrJ|-39 13 19 ph1IiZQZsk6L
U0rW6Wqkri7rHq6JrJ|-20 13 22 ph1Isk5Ezs6L
U0rW6Wrk7Xs5HqJrW|148 14 18 wU5Eog1Isk3H
U0rW6Wrk7XsI4qWrJ|43 13 19 jU6LUj1IpZ2c
U0rW6Wrk7XsU5qjqj|86 13 23 jUCSph5CUj1I
U0rW6jXr5ku6|99 13 15 RI1I-j3Avg6L
U0rW6jXr7kV5sW6|29 12 17 -j6LvgRYqa9P|20 12 22 vgCSZSRZga3O|18 12 18 qi2Txf3HfH8H
U0rW6jqkX7tH5qjqj|-19 16 19 zs6Ly-1IpZQZ
U0rW6jrX7ksH5qjqj|-22 12 16 zs1IoYRZphCS
U0rW6qXr7qVsj|-10 12 19 -jRYqa9PphYh|-20 12 16 YRIRpZ6Lqi1I|-31 12 18 pZRY-j9PskCK
U0rW6qkqXqisj|1 14 18 vgEMqi6LpZ5E|0 14 21 -jEMvg5Eqi6L|-1 14 20 qiEMvg6LpZ5E
U0rW6qkqXtiqj|10 13 20 zs1I-j2cpZcj|0 13 18 -jEMzs5EpZQZ|-5 13 17 oYEMzs5E-j1I
U0rW6sX7qVsj|3 14 19 YR3RvgRJ-j1I
U0rW6sX7rIsj|-49 16 22 -jEMqi5EzP1B
U0rW6sX7rVsj|-140 13 17 zs1ItlFVcUCS
U0rW6sX7risj|-92 11 16 ph6Lsk1IzsFN|-98 11 17 sk1Izs6LphFN|-100 11 23 qiCSpZSZzP1I
U0rW6sX7s4t6|-63 13 19 -j1IphCSqa6L|-74 13 20 sk1IphCSzs2c|-77 13 20 ph1IskCSzs5C
U0rW6sX7sIqj|-61 12 23 wn1Irb3Aqi8G
U0rW6sX7sUsW|-56 14 22 pZQZxZ6Lqa1I
U0rW6sX7sVqj|-27 18 26 pZ6L-jCKwb1I
U0rW6sX7siqj|-29 14 18 qa6LaSLcrbcN
U0rW6sX7t5qj|-25 18 29 pZ6L-j1IzP2c
U0rW6sX7tVqj|-32 17 27 -j1IpZQZjZCS
U0rW6sX7thsW|-90 10 15 ph1IqaRaha3x|-117 10 18 skFVzs1IpZQZ|-119 10 15 qa6LaS2lSLlT
U0rW6sXqi7qiqW6|-80 12 17 qiCS-j1IskFN|-84 12 15 -j1IskFNzsCS|-87 12 21 skCSzsFN-j1I
U0rW6sXqi7r5qJJ|-95 14 25 -j1IphCSskFN
U0rW6sXqk5sW6|-29 13 23 -jQZqiZhxW1I
U0rW6sXqkrUq6rj|6 14 16 qi2Kve6LzYKR
U0rW6sXr75qHrJq6|-42 14 19 zP2BPB3Bgq1I
U0rW6sXr7qUUrjq6|-43 14 18 gaCSqiDTak1I
U0rW6sXr7rH5qjqj|-7 13 18 ve1IzsCSph5J
U0rW6sXrKqHrJq6|-9 15 22 gaCK-j1IzP2B
U0rW6sXrKqVqj6|16 16 20 ha3xyx1Iwi9H
U0rW6sXrKr4qWrJ|-52 16 25 jU6Lvg2czqcT
U0rW6sXrKsj|-141 13 19 ph6Lwi2cxpah|-144 13 19 vg6L-q1Iqk2c|-156 13 18 -q1Iqk6Lvg2c
U0rW6sXsh7qj6q6|-3 11 15 xh3hzh1IgP|-45 11 22 zhEM-j6Ly-5E|-61 11 23 -j2TzhThoh1I
U0rW6sXt73qW6qJ|-31 11 18 zh6LvgCKxj1I|-70 11 19 xh3hzhCKve6L|-126 11 20 vghoxoCKux2B
U0rW6skTq7sjqW|-214 11 20 -jDLUwCSogZg|-244 11 17 xZ1IZWFNUd3H|-249 11 14 qiZiriFNUdEU
U0rW6skq5Xs6W|-113 12 20 -j6Lwb1IjZ3H|-194 12 22 xZ1IZx6L-jCS|-206 12 24 ogZgvg6LqaRZ
U0rW6skqIKsJJ|-141 12 15 xZ6L-jEMZg5E|-152 12 22 -j6LxZEMZg|-224 12 22 meCSogZgqi6L
U0rW6skqKrhjs6|-123 12 20 meCKsk6Lzs1I|-135 12 18 sk1ImeCSwnSa|-135 12 17 qi6LmeCKzq1I
U0rW6skqV7sW6|-60 13 21 xZ6LYR1IZWLR
U0rW6skqXrU5qjqj|50 14 25 nfYfmf1IwnCK
U0rW6skqkGsJqW|-77 13 17 b101xZCKvg6L
U0rW6skqkIsJJ|-145 13 17 xZ1IZxCSbS5Q|-179 13 20 sk1I-j3HmWCK|-183 13 25 -j1ImeEMjZ5E
U0rW6skqkVs6W|-244 13 22 -j2cjS1IScFV|-262 13 20 tl1IogZgvgRZ|-298 13 26 xZ1IZWCSzs2B
U0rW6skqkirjj|-146 13 18 -j6Lwb1IjZ3H|-187 13 21 ogZgvgRZga1I|-250 13 22 xZ1IZx6L-jCS
U0rW6skqkq4rWqJ|-144 13 21 -j6Lsk1IjZCS|-198 13 22 xZ1IZx6L-jCS|-259 13 19 rb6LqiZiwi1I
U0rW6skqkq5qjW|-98 12 15 -j6LwbEMb101|-148 12 19 xZ1IZxCSoYRZ|-200 12 22 ogZgvg6L-j1I
U0rW6skqkqIqjJ|-125 13 21 -j6LwnCSjS5X|-170 13 19 xZ1IZx6LqiCS|-268 13 21 ogZgqi1Ivg6L
U0rW6skqkqUr6qJ|-44 14 18 xZ6Lqa1IzPRa
U0rW6skqkqVqj6|-17 15 21 gZ2TqiCKzhTM
U0rW6skqkqeqjqj|-114 12 19 -j6Lsk1IjZCS|-181 12 21 hZ1IZxCSqi6L|-198 12 22 rb1I-j6LvpEM
U0rW6skqkr3qWqW|-99 12 14 iZ1IrbCSbS3d|-240 12 19 xZ1IZWCS-j2B|-300 12 23 ipCSog1IgZSZ
U0rW6skqkrHqJrW|-58 13 25 ogZgvg6LwUCK
U0rW6skqkrIqJJ|-201 13 17 xZ1IZr6LqaCS|-255 13 28 ogCSgZSZqi5X|-272 13 20 jb1I-j6Nsk3H
U0rW6skqkrVq6W|-94 12 20 -j6Lzs3OogZg|-133 12 20 zsCSog1IgZIZ|-175 12 27 xZ1IZx6L-jCS
U0rW6skqkrhjrW|-223 13 23 ogZgvg6LqaRZ|-246 13 24 xZ1IZx6LqiCS|-294 13 24 skCSzs6LwU3O
U0rW6skqkrijj|-107 13 18 -j6Lsk3OogZg|-153 13 23 xZ1IZxCSqi6L|-193 13 25 ogZgvgRZga1I
U0rW6skqkseqj|-185 12 22 -j6Lpx1IjZCS|-218 12 20 pZ1IZxCS-j6L|-248 12 16 qiZipi6L-jCK
U0rW6skqksgqW|-182 13 15 -j3HnX1ImW8G|-196 13 27 ogZgpgCK-j6L|-217 13 29 oY1I-j6LYR3R
U0rW6skqkshqJ|-199 14 21 -j1IogZgngCS|-201 14 20 pj6Lwb3OxpOp|-201 14 29 pfCSrbSbwb5X
U0rW6skqkvW|-777 13 15 qiZiri2Bvg|-791 13 16 ogZgngCSpZ1I|-801 13 16 skCSzs6Log3H
U0rW6sksXUq66rW|-53 12 21 vg6LwU1IULCL|-128 12 25 qagnwnRax343|-186 12 15 ng1Ivp6L
U0rW6uK57rHj6rj|-47 16 20 meXeqi1IiZIZ
U0rW6uKKrH5Wq6qj|-7 11 16 meXeogZgvgCK|-43 11 25 zs1ImeCSy-6L|-68 11 21 ogZgmeCSpg3x
U0rW6uV7q7q4W66rj|-41 13 19 qi1IiZIZzqCS
U0rW6uV7sWJ|-85 12 24 phCSskFN-j6L|-89 12 21 -j1IphCSskFN|-109 12 23 skZh-j1Ixf2c
U0rWJ6qXqKXqVr4qWrJ|167 15 22 aT1ITK6LKB2B
U0rWJ6s7XshqWrJ|154 12 20 vg6LpZQZjZ1I|149 12 28 pZQZjZ6LZPBR|115 12 20 zq6Ly-5CpZ46
U0rWJqKrKqVsj|97 16 24 ZSBRSJ5J-j6L
U0rWJqKsi7sW6|-29 16 28 xZBRqi6L-j1G
U0rWJqKsiKr4q6rj|-13 18 20 jZ6LvgBRYRIR
U0rWJqKt75sW6|-1 11 15 -j5QzqBRvp6C|-2 11 20 xZBJ-j6Lzh5C|-12 11 16 zhBRaR6L-j5X
U0rWJqKtI7sW6|-103 11 13 -jBRaR5JzYIR|-106 11 22 xqBRpZ5CvgCd|-120 11 20 xjBRvgRZgq5J
U0rWJsKKqVsj|131 15 23 ZS1Iwb3HxwBR
U0rWJsKKr5sj|-1 13 17 bSBR-j1IqiEU
U0rWJsKKt4t6|92 13 18 jSBRskFNzs5J
U0rWJsKKtIqj|0 13 18 oYBRYR3R-j1I
U0rWJsKr47vJ|-66 15 24 ZfBRphahqh1I
U0rWJsKr57qIqj6|23 13 22 ZRDT-l6LRJ3H
U0rWJsKr7qVqj6|-20 14 20 -j6LgZBRvgQY
U0rWJsKr7r5qW6|-4 12 17 iZQZ-j5Xvp6L|-67 12 23 -jZiwi5Cxq3H|-68 12 14 zYBRYP1IiZQZ
U0rWJsKr7rHqJrW|-23 13 15 og6LgZBRvg1I
U0rWJsKtK4qJ6rJ|-44 12 15 wi5Cxq6L|-101 12 14 ri6LiaLazY5C|-102 12 17 xqBRwi2KqP1B
U0rWJskqX5sW6|-107 12 22 -j1Iog6LgZSZ|-114 12 20 og1IgZSZ-j6L|-136 12 16 rb5Q-jBJbSJS
U0rWJskqXqVqj6|-22 14 22 gZSZ-j5Xvp1I
U0rWJskqXr5qW6|-1 15 22 iZSZ-j5Xvp6L
U0rWJuKKq4u6|-43 13 23 fZ5QqiBRphYh
U0rWJuXsW6|-12 16 22 -j1IjZ6Lvg5X
U0rWJuXsj6|15 12 18 -j5Xvp6LmeXp|-10 12 23 zq1I-j5Qvp6L|-15 12 24 vp1I-j6LzqBR
U0rWWs7XqIsj|57 14 17 qaTaZR6LvgBJ
U0rWWs7Xsht6|32 13 24 qiCKoY5Cvg6L
U0rWjqkkqisj|-14 15 21 vg5Esk1Izs6L
U0rWjqkksHt6|-53 11 16 qi6L-jBRpZ8G|-54 11 16 -j1Iog5EpZQZ|-59 11 23 qa5Eog1I-j6L
U0rWjqkktUt6|-13 14 20 qa5EogBRaR3R
U0rWjqkktVqj|-74 13 16 ogBRqa8GpZQZ|-83 13 15 qa5EogCS-l6C|-91 13 16 jb1I-j5Eqi
U0rWjqkku4sW|-59 11 17 skBRzsFVy-1I|-69 11 20 ph1Isk|-70 11 19 qa1Ivg6LzP5E
U0rWjrkkqVsj|40 14 20 bUFNUMDMqa1I
U0rWq6Xs7q5sj|48 12 19 pZBRvpRapa2T|47 12 19 vgBRpZRaga2T|35 12 16 oYBRYRIRaR3R
U0rWuXsj|-93 11 15 meCKsk6L-j1I|-117 11 24 -jBRmeCKwn6L|-126 11 23 wn6LmeCKsk8G
U0rWv7sj|-69 14 26 ogZgvg1I-j6L
U0rWxKqW6|-128 15 20 wi6LoYCKvg9H|-232 15 28 rb6Lwi1IvgCK|-232 15 23 ri6LvgBR-j1I
U0rj66qKr57qKsj6|-41 17 21 xZ3C-j1IzP2B
U0rj66qKr57uj|31 12 20 SJ5J-j6LpZ46|30 12 18 -jJSjS5JSj6L|-34 12 15 pZJSZS3xyx2K
U0rj66qKr77qIqVqj6|-10 11 17 ZSJSx343-jSa|-25 11 18 gY6LvgAI-lFN|-30 11 16 qi6LgYEM-lAI
U0rj66qKr77qVr4qWrJ|18 16 16 aT2Tvg5CzY6L
U0rj66qkqK5uW|61 12 14 -j1ISL6Lsk2T
U0rj66qkqK7qVqVqj6|-12 13 15 qi1I-jSajpLT
U0rj66qkqK7qVrHqJrW|54 13 17 ZS1ISL6Lsk2c
U0rj66qkqK7qVrVq6W|-7 12 13 zsAIZSLS-jSa
U0rj66qkqK7qir4qWrJ|89 11 13 aR3RvgROpZ1I|-32 11 14 phRaha3xyx5Q|-77 11 17 ogRaxW1IWa6C
U0rj66qkqK7s5qgr6|-27 14 19 pZSaoYAIvgLT
U0rj66qkqK7sVHqJrW|-24 14 20 qaRaha3xyx5Q
U0rj66qkqKTq7rHqJqWj|-86 14 19 UwAQogZgvgRZ
U0rj66sI77u6|68 13 23 vg6LpZSZxZ1B
U0rj66sI77uW|111 13 20 vg6LpZSa-lAI
U0rj66sK75uW|81 13 16 xV4CpZSZwU6L
U0rj66sK77qI5sW6|120 13 15 aR3RZSRSzqSJ
U0rj66sK77sIqhqJ|-62 11 13 qa1IaR3Rog6L|-83 11 16 sk6Lzs1Ime8O|-90 11 16 qi6L-q5JoY1I
U0rj66sK77t5qgqW|-41 14 17 oYRZph6L-j1I
U0rj66sK7sIqj6|-37 11 12 qa6LwU5QvpAI|-84 11 19 vpSask|-100 11 18 sk6Lzs5Q-jSa
U0rj66sK7tIq6W|-37 12 21 zs6LoYRZ-j1I|-43 12 19 oYRZ-j1Izs6L|-53 12 27 -jSajp6Lzs5Q
U0rj66sKKqKrHqJrW|-55 12 22 jZAQZj6Lqi2K|-59 12 21 wb5XogZgxW1I|-59 12 13 xZ6LwbAQZx3H
U0rj66sX7q57rVjgqW|-56 11 21 ph1IsI9I-j3L|-67 11 14 me5J-jAQph6L|-70 11 17 qi6LiZ3Z-qZY
U0rj66sX7qKrHqJ6rJ|-58 14 22 jS5JSjAQog1I
U0rj66sX7qUsjq6|-48 12 26 ag6LzY3C-j2K
U0rj6Jqkq77tIqgqW|-25 14 20 pZSZxZ6LwU5E
U0rj6Js77Hwj|55 13 18 ph1Isk2cog3B
U0rj6Js77IuW|27 13 16 pZ1IZS5E-j6C
U0rj6Js77Kq5qVqj6|65 11 17 -jSajUFNUl2l|49 11 20 ZS1IqaISxR5J|24 11 16 skSagYAIvg2K
U0rj6Wkr5XuJ|8 13 19 SJ5J-j3CqaCa
U0rj6Wrk7XV5sW6|44 13 20 ZSRZme1I-j6C
U0rj6Wrk7XqVr5qW6|-196 16 24 cV1Iph6L-j2T
U0rj6qXr7qVsj|8 15 17 ZSJSx343vg1I
U0rj6qXr7t4t6|6 12 20 qa6Lvg5CzY8G
U0rj6qXsk5sW6|-5 12 16 xZ1IzP6Lvg5C
U0rj6qXt57sW6|-100 11 16 xj1Ijb6LzPJR|-113 11 22 zq1IvgFNpZEU|-123 11 24 xq1Iph3dqrdr
U0rj6qXtKqVqj6|-71 13 16 ib6LpZJRzh5C|-108 13 21 -jbipZ6Lwi1I|-183 13 18 xqbivg6LpZ5C
U0rj6qkqXr5sj|-9 12 16 aSAQ-j1Iog3A
U0rj6sX4qkvJ|-163 12 18 rjDLSc2cjcFV
U0rj6sX7isj|-82 13 17 qi1IpZ5JZSIS
U0rj6sX7q5sj|-98 13 14 wn1Bme6Lqi8O
U0rj6sX7r5sj|-13 16 20 bS1I-j2cskDL
U0rj6sX7rIsj|-194 14 22 tlFVcV6Lph7V
U0rj6sX7rVsj|-117 14 18 og1BpZ6LwUAI
U0rj6sX7rht6|-104 12 16 og1Ieo5Jph|-109 12 17 sk6LzsFVpZSZ|-110 12 24 ph6L-jSajp1I
U0rj6sX7riqj|-71 12 25 qiAIpZSaoY6L
U0rj6sX7s5qj|-90 16 24 wn5Jqi3CpZSa
U0rj6sX7sHsW|-49 14 18 pZSawbAIqi5C
U0rj6sX7t5qj|-145 13 17 qi1Ivg6LpZ8G
U0rj6sX7tIqj|-64 17 20 zs1Iph2Kme8O
U0rj6sX7tUsW|-92 12 18 og1IpZ2lslSZ
U0rj6sX7tVqj|-66 14 20 qi5JpZSaoYAI
U0rj6sXqesjqj|-37 13 21 qa6Cvg1IZWRZ
U0rj6sXqi7qHr6qJ|-45 16 26 wbAIqi5CrjDT
U0rj6sXqkqUr6qJ|-26 13 19 xZ6Lqa1IzP2B
U0rj6sXqkrHqJrW|-65 14 19 xZAQZS6Cqa1I
U0rj6sXr7VqHrJqW|-152 12 20 jZAQZf5Jphah|-179 12 17 j-6Lph1IhZFN|-193 12 22 jU1IphFNUlah
U0rj6sXr7qIUq6rj|-119 12 21 jZAQZo2Ksk|-145 12 21 j-5Jph1BhaRa|-626 12 21 jSDLSjajqjAQ
U0rj6sXr7qi4qWrJ|-112 11 21 jZAQZq6Lphah|-130 11 25 j-6LpZ5JoYAI|-171 11 25 jS6Ntl3UpZDL
U0rj6sXr7r45qjqj|-100 13 18 jd5CphCdkd3d
U0rj6sXr7|-100 13 17 pZ1Iqi2K-qDT
U0rj6sXrKq5qjW|-261 13 19 xW1IveEUtdUc|-321 13 21 -j5Jph2Bqibi|-352 13 21 ph3dyp5Jxyd3
U0rj6sXrKqVqj6|-171 13 22 ib5J-j6LxqJC
U0rj6sXrKr5qW6|-237 13 21 pZ5JwbJbkb3d|-370 13 34 zsbktk5Jvg3L|-389 13 20 vgbktk5Jzs3L
U0rj6sXsXUq66rW|-93 15 18 vg6LwU5XxfXg|-188 15 29 qagnwn6Lvg5X|-214 15 22 xognwn6Lvg1I
U0rj6skqG75sjr6|14 13 14 ph5J-q6Cy-46
U0rj6skqI75sJJ|-126 14 17 -j1Iph6LzqLB
U0rj6skqI7Is6W|-128 14 17 bS1I-jEUskUc
U0rj6skqI7q4rJqW|-103 13 22 eoAQsk1Iph6L|-107 13 19 phAQ-j1Isk5J|-109 13 20 skZhqh1Ieo8O
U0rj6skqI7qIqj6|-123 14 24 sk6Lzs1Iph5X|-133 14 20 me5JphDTqiZi|-146 14 24 wn1Ime8OphDT
U0rj6skqI7r5qJJ|-67 13 16 -j1Iph6Cme8O
U0rj6skqKqHrJqW|-50 12 18 eY1Inf9PYi3Z|-94 12 17 xo1IeYIZox2T|-116 12 24 qi1IzY8G-q6L
U0rj6skqKqVqj6|-94 13 18 fY1Iwn2Tme6L
U0rj6skqKr5qW6|-150 13 18 xW1IWY2KYo3B|-173 13 20 hY3xyx1Ivp2T|-188 13 24 -j1ImeYhqa2K
U0rj6skqV7sW6|-135 11 18 -q1Iwi6CvgCT|-137 11 23 ZS3xyx1Irj2T|-186 11 21 wiSZxZ3ZiZ1I
U0rj6skqX5qHrJq6|-79 14 19 gq6LqkFVtd8O
U0rj6skqXq5HqJr6|-90 12 19 gv6LphAQ-j1I|-129 12 15 gm6LphAQ-j1I|-148 12 23 gaDTakTbka6L
U0rj6skqXqU5qjqJ|-73 11 14 gv1Isk2K-jDT|-117 11 24 gaDTap1Iog6L|-133 11 17 gP2K-j8GPe1I
U0rj6skqX|-83 15 18 qi1I-jZipi3x
U0rj6skqkiqjj|-118 13 26 ph6Lvg2czqcT|-137 13 18 vg6Lph2czqcT|-192 13 27 tl1IvgDTphah
U0rj6skqkqHrJq6|-54 13 14 phahzh1Ixq6L
U0rj6skqkqVqj6|-38 13 19 ha3xyx5Qrj2K
U0rj6skqkr5qW6|-176 11 19 xq1Ija5Qog6L|-178 11 18 vg6Lja5Q-jLc|-210 11 16 zY5Qphahxh3h
U0rj6skqkrVq6W|-140 12 18 ph6Lvp2ThaLa|-148 12 22 vg6L-q2TqkTM|-172 12 21 me1Ivg2TscTM
U0rj6sks74qW6qW|-153 12 22 xf5Jqi6L-q46|-170 12 19 -j5Jxf1Iqi6L|-174 12 16 mf6Lwn5Xqi46
U0rj6sksH7qj6q6|-95 12 23 -jhox343jS2K|-96 12 21 zh1Ixq5J-jFN|-119 12 25 xh3hzh1IgP5J
U0rj6uK57sJ6|-33 13 21 qi2K-l6L
U0rj6uX7r4t6|-247 11 16 j-6Lph1Iqi2T|-579 11 14 jZ3Zph6Lvg5X|-664 11 24 jS3RrbDLqiLS
U0rjJ6qXqKUwj|95 13 25 UjCSpZ1Ivg2K
U0rjJ6qXqKXq5rHqJrW|114 14 17 oYCKvg5EYRKR
U0rjJqkqKrIsj|-15 12 20 pZ1I-j2coYCS|-18 12 14 qi1IzP6N-jCS|-42 12 22 -jCSbSLSjS6L
U0rjJqkqUqI7qEVqJJqWW|-24 11 17 fWAISjCSph8O|-35 11 17 SjCSiZSZphAQ|-98 11 19 Sh1IzqCSy-LT
U0rjJsKKqVsj|109 14 22 aRAIoY6LvgIR
U0rjJsKKqisj|9 13 16 nfAQwn
U0rjW6qkkVuW|9 12 14 pZ1I-jNUwUDL|-42 12 23 qaRapZ5EvgEZ|-47 12 17 ph3J-jNUwUDL
U0rjW6qkkXqVqhqjr6|19 14 22 pZAQqi5Evg1I
U0rjWq7Xq5tHqJrW|49 12 17 vg5Eqa6Lzq46|43 12 19 sk5EoYAIvgEg|41 12 16 qa6Lvg5Ezq46
U0rjWq7XqIt4qWrJ|39 12 18 pZJSjS1Bwb5E|31 12 22 zPAIPYJSjS6N|17 12 19 SJCJpZ6Lzq5E
U0rjWq7Xs5sj|16 14 21 vg6Lqa5E-j46
U0rjWq7rXsiqj|88 13 19 pZ5EqaFNtdUc
U0rjWqkq7q5sj|-32 12 18 -j5EpZ6Lqi46|-32 12 20 pZ6L-jAQqi5E|-38 12 19 qi1IpZCSZSIS
U0rjWqkq7rVsj|-119 12 23 tlFVcU5EpZAQ|-122 12 19 cU5Ezs|-137 12 15 zs2coYAIxfCK
U0rjWqkq7sUsW|-26 11 12 pZ5EwbAQqi6L|-38 11 21 -jRZgv5EqiAQ|-55 11 18 skRZgv1Iph5E
U0rjWqkq7siqj|-17 12 15 qa5EaR6LoYAI|-45 12 15 og6L-jAQvp1I|-45 12 21 -j6LvpAQqa1I
U0rjWqkq7tVqj|-25 11 16 pZ5Ezs6L-jAQ|-38 11 17 -jAQzs5EpZQZ|-40 11 22 zsCSpZSZxZ6L
U0rjWqkq7tiqj|-32 11 18 qi5EpZ6L-j|-34 11 20 pZAQqi5Ezq6L|-36 11 19 -j5EpZAQog3A
U0rjWs7XqVsj|3 15 23 pZ1IbUFN-jNU
U0rjWs7Xqisj|-41 12 18 pZ2cwU1Izs5E|-53 12 18 tlFVpZVcwU3J|-59 12 24 zs1IpZ2cwU3B
U0rjWs7r57sW6|-59 11 14 pZRawb6Lvg1I|-75 11 12 aSAQpZ1IzPQZ|-99 11 27 aRCSxq5EpZ6C
U0rjjqkkrIsj|-35 13 20 qi2T-jCKnf6L
U0rjjrkk5sj|-30 11 18 -j2TskAQzs1I|-31 11 16 pZ2TqiCK-j1I|-50 11 14 phCS-j1IqaRa
U0rjjrkkq5sj|69 13 18 aR6LpZLR-jEM
U0rjjrkkqIsj|-37 11 18 -j2cqiCKoYAQ|-39 11 15 qi2T-jCKoY6L|-64 11 22 ogAQqi1I-j2T
U0rjjrkksVqj|-10 14 20 -jAQoYRZzs1I
U0rjjrkrkqH5qjqj|20 12 15 jdCSph1Idj2K
U0rjsk4qIsjrj|145 14 18 xWAIYR3RpZ6L
U0rjsk4rIsjqj|-63 11 20 cUDLULCLSj2c|-68 11 22 pZDLSh2c_-cT|-68 11 15 tlDLSjCSpZSa
U0rjsk5uj|47 13 23 pZ2TwiCK-j1B
U0rjt4qI7qEr6r6W|-1 15 24 YQCKqiDLfWAI
U0rjuXsj|-16 13 21 qi1IzYCSvg6L
U0rjuk5sj|26 14 19 -j8GzY1Iph6L
U0rjukqUsW|-70 15 17 gvCSph5C-j1I
U0rjv7sj|-137 15 24 vg6Lph2czqcq
U0rjwKqj6|-108 12 13 xf1B-jCSvg6L|-152 12 20 mfCSwn1Isk6L|-183 12 19 -jfmvg6LqaCK
U0s666qkqK5uW|190 14 19 pZ3CTMFMZS1I
U0s666qkqK7Eq5sjqW|-67 14 19 VqBJaT2T
U0s66Js75Ku6|180 12 19 pZSZzq6L-jBR
U0s66qXr7qIsj|29 14 20 wb6Lqi9H-j5J
U0s66qXr7sht6|28 13 20 oY9Hsk29zs6L|22 13 22 sk9Pzs29y-6L|19 13 17 pZ6LoY5XwpXp
U0s66qkqXqVsj|60 14 15 qaBRaR3R-j2c
U0s66qkqXr5sj|34 16 16 qaBRaR3RvgRQ
U0s66sX7isj|-8 11 17 me6LwnBJqi5C|-10 11 16 wn6LnS5Xqi1I|-75 11 18 XPBRwn5J-j3C
U0s66sX7qIsj|182 14 21 ZS1I-jBJwb2K
U0s66sX7qisj|37 15 25 bSBJSJ5J-j1I
U0s66sX7sIqj|-31 12 18 qaBJvg6LskTa
U0s66sX7tHsW|2 11 17 pZSZxZ6Lsk1I|-4 11 18 qi1IoY6Lvg5Q|-13 11 16 og5Cqi1IpZ
U0s66sX7tIqj|-22 14 14 qa1IaTBRxV4C|-28 14 20 qi6LoY1IvgBR|-30 14 21 oY6Lqi1IvgBR
U0s66sXqkIsJJ|-228 12 25 vgBRphahzhAI|-231 12 23 phahxhBRvgAI|-269 12 21 tlBRzs1Iphah
U0s66sXqkr4qWrJ|-12 12 17 jS6Lzq5CpZ46|-313 12 16 j-6Lphahzh1I|-387 12 28 jZSZxVEMVS3C
U0s66sXqkr5qW6|-95 12 19 vg5Qja6LzYAI
U0s66sXv6|-97 10 19 vg6Lqa5Q-jBR|-98 10 22 ph6L-jBRjS1I|-106 10 18 qi1IzP3dskdC
U0s66skq57sW6|-27 13 20 xZ6Lvg1IZx9H
U0s66skqK5sW6|18 15 28 aT6LxZAQZb5C
U0s66skqKsj|-60 13 19 -jBRwU5XogZg
U0s66skqV7sW6|-87 12 27 xq1IaT5CqV45
U0s6JqkqItIqW6|187 14 25 pZ1I-lBJSJ|185 14 18 zsBJSJAJpZ6L|145 14 23 ogFVpZVdzsBJ
U0s6JqkqKqVsj|112 14 21 ZS1I-j5EwUDL
U0s6JqkqKr5sj|61 13 21 bS1I-jBJSJ3J
U0s6JsKKq5sj|148 15 24 ZS1Iqa5EtdUd
U0s6JsKKs5qj|68 15 18 hZFNvgBJtdUc
U0s6Wqkq7qVsj|59 14 23 ZS1I-jBJSJ5J
U0s6Wqkq7rVsj|-65 12 14 oY6Lvg5XgRLR|-74 12 24 qa6LvgBRaR5Q|-82 12 27 og1IpZBRZSIS
U0s6Ws7Xisj|114 15 24 ZS1I-jBRvg2K
U0s6Ws7XqIsj|5 12 21 bSBJvgJSqa2c
U0s6Ws7Xriqj|7 15 21 oY6L-j1Iqa5Q
U0s6uV7sW|17 14 20 oYAIZRIRYR6L
U0s6uis7666|-211 13 22 wn5XvgXgng6L|-1043 13 17 -jnu~qzY5Xyzuv|-1125 13 22 wpnu~qzq3Cvgux
U0s6v7sj|-161 12 21 -jBRqibipZ6L|-183 12 16 qa3dyq6L-jdV|-222 12 25 -l3dlr6Lqibi
U0s6wKqj6|-80 13 19 vg6Lqa5XzhXg
U0s6wkqW6|-106 13 20 wi6L-jBRoY5X
U0sJ6qXr7qIsj|99999 245 2 xV
U0sJ6qkqXqisj|-27 13 20 -jAQsk5Ezs6L|-28 13 14 sk5E-jAQzs6L|-28 13 19 qiAQ-j5EoY9H
U0sJ6sX7q5sj|390 15 21 wUBRqi2Kzh3B
U0sJ6sX7qisj|181 12 22 cTBRqaFVzqUc
U0sJskqIsj|70 12 22 wUFNUdEUqi5E|58 12 15 skCKzs6L-lAI|53 12 16 vg6LwUAIqiBR
U0sJuXsj|-45 15 23 vg6Lphahzh1I
U0sJv7sj|-99 14 18 pZBRtl1IwbCS|-100 14 24 tlBRpZ3Jlc2c|-100 14 21 zsCStl1Ivg6L
U0sJwKqj6|-39 13 17 zh6L-jEMvgBR
U0sJwhq766rJ|-26 13 17 xoCKzh6LjU1I|-617 13 22 xhov~rhvCSzh5X|-766 13 20 xpov~quvBRzh6L
U0sW6qkqXq5sj|137 13 21 tdUdqaBRaRAI
U0sW6qkqXqIsj|128 14 19 pZ5EtdBRaR3R
U0sW6qkqXr5sj|186 12 18 dUBRogCSpZSa
U0sWqkqIuj|40 13 15 pZBJrb6N-j5E
U0sWuXsj|-73 11 22 pZCSskbktk5E|-104 11 22 qibipZ5Nxj1I|-113 11 20 -jBRpZ5Nvg3J
U0sjuXsj|-256 12 19 zsBRpZ1IoYRY|-256 12 18 pZBRzs1I|-284 12 19 vgBRpZ1Iwb2T
U3rJ6Js57KuJ|118 13 22 qa6Lvg8G-jBJ
U4Jr666qLqk75t4qjr6|31 11 17 qiEUzPUcj-DL|24 11 15 SJ5Jsk6Lvg2c|-12 11 19 skDLSL6Lzs5C
U4qJ6q66sM75qlEsJ6qJ|-9 13 17 cE3dskQryxdc|-252 13 17 zP45cbEUbj8G|-536 13 25 cbQryxEUbjrH
U4qJ6q69sX5hlqI3HIJ666WJj6|-4 11 24 SJaJy-46xoEM|-9 11 14 y-46gY1GzyAI|-32 11 27 xoAQy-1IuvQY
U5JrW6q8rK5uW|100 13 17 TKBR-j5JpZ6L
V0Gr66skqksjqW|99 13 19 01-j6LxZCKqi
V0J66J6j86qB79LqKM3q5qU354q616q666J6|16 13 18 ThphFNUbJbib
V0J66J6j86qB79LqKTq5qU154q666q666J6|20 11 13 46y-54ULBLsk|12 11 15 FNUd46ho54y-|12 11 15 8Oy-46ho54Ud
V0J66J6j86qBlq97q4Usj6q6j6|0 13 5 HOWgOHgW|-46 13 15 HGWQBQxqGqZq|-46 13 24 HXogXYnfYGxq
V0J66Jq686qB79qkM3q5qUI4q616q666W|23 14 20 6LzhThph46y-
V0J66Wj4qO8Yg7qkqhIqJJq6j6|9 12 16 LBy-8GPYEMme|-32 12 18 4BPYCKnfB4wn|-827 12 15 HABLELPY5Exq
V0J66Wj9qO8Yg7qhqhIqJJq6j6|31 16 21 HAy-8GPIBImW
V0J66Wq666JYMBKksVI4q666qJj|-10 12 20 5Jvp42zPKBjZ|-10 12 17 8GxW5Jvp46zq|-34 12 21 5CzP8GPWLMy-
V0J66Wq666q8bqL77r9IV54WE63qWJ6|41 13 19 42vpEUtlcjqj
V0J66WqB666Y8M7qXKVViV34W6643q66W6|44 13 21 42pfUcjd|43 13 21 8GpfUcjdHWxo|29 13 27 UcXPICjdCMdM
V0J66WqB66l8M7qXq5ViV34W6646q66j|62 14 18 8OXPIZiZSZpf
V0J66WqB66l8M7qXqiiV34WJ43q66W6|30 15 27 EUnXUcXPcjPI
V0J66WqB6qLMqY7riHI4WEJq6JW|39 14 21 42zqDLnXEUgR
V0J66WqB6qLr87rMIH554WJ66q6q6|39 13 19 42wpDTnXRgpg
V0J66WqB6qLr87rMh554q663q6j6|61 13 18 42gRBRwpcjqj
V0J66qW86qB7KqI7MqIqE4Uq66qJJW|2 14 20 HAskFNzs6Lwb|-46 14 20 HfmfFVfX8Gwb|-211 14 22 BQZQ5QqiQCwp
V0J66qb66qLKqXqiZiUIW63WqJ6|20 13 21 cVy-5JvpFNzy|17 13 24 cTy-6LjdTavp|-3 13 20 cjqj6Ly-5Jjq
V0J66qb6qYqTKmV5rHIW66WqJ6|30 13 21 RYscVMjSCKxW
V0J66qb6qYqTKqiZqUIj6WqJ6|11 13 18 cVoYRYvgCKy-
V0J66qb6qYr7qiZiUq663r66|26 14 25 CKtlcVy-5JgY
V0J66qm6qLqTK5OsI4qJ6r66|-8 12 18 Us_-sl-klVxR|-89 12 23 UVvg6CgRCRxR|-94 12 20 UMvg42PIBIy-
V0J6W6W668qKMqM57sHij6TWj6|20 12 20 IRxWKBWxRZga|-25 12 19 CRwp46y-02gW|-43 12 19 KRy-Rs-sQZwp
V0J6W6j66qLYq9K9rVH55jJ66q6|-17 11 14 46zqFN-j3Cia|-28 11 20 FNnXQH-j46wn|-31 11 18 8Ozq46-j3Cia
V0J6W6j86r8q977qVqUUqJ6q6j6|1 14 19 SZjZ46y-3Atl
V0J6W6j86r8q97qhqUr66q6j6|8 12 18 3HgWHOWgQXwp
V0J6W6q66qLr57qi89qUq616qJ6W|265 15 21 cjRIjaI9a9p3
V0J6W6q69qLMqY7sH5H5j6TWj6|15 13 20 46y-FNhZSZjZ
V0J6W6q96qLYq97q1q3q5I4q666qJ6W|80 12 17 IZWxZjxj3Cvp
V0J6W6q96r8q97qlGq5I4q666qJj|77 12 15 Zjxj3CvpBcjk|8 12 18 ZKbS46zq3Cy-|-5 12 19 ZTzhQJxoJbib
V0J6Wq666qL97qXqiZiUq643q6j6|37 15 25 FNpz3AzicVsk
V0J6jJ6M6qKYXXq1I57qHIqJ34q666J6|47 11 15 5CYQFVrjVdja|38 11 16 32Wo5CtlFVgW|37 11 13 5XmeXCtlFVWo
V0J6jJJ6q7LYq77qiZVV4gJ3qJW6|19 13 22 cjqjQZiZEMy-|10 13 20 CKvp02oYQZjZ|10 13 22 QZjZcqxqIZnZ
V0J6jJJ96qGK8XI7qIr5Iq6666r6|43 12 20 BI-jOXgX9HjZ|-43 12 18 9IvpB2me5Cwn|-593 12 19 OXIBLB-q5Qy-
V0J6jj66qLK8q77q1VZiI4q646q6JW|22 13 24 LBZQcjpjBQWo
V0J6jj66qLK8q77qiZhI4Ij3WJj6|50 11 14 cTy-02jS5JSI|41 11 16 cjqjFVgq3Anf|40 11 18 cVy-QZjZVMZI
V0J6jj66qLK8q77qiZiI4IW63WqJ6|42 11 15 cVy-02vp3Ame|41 11 14 cTvp3Ay-03ZQ|18 11 16 cjqj5JZQJQgY
V0J6jj66qLK8qKMqIqU354q666q6j6|32 12 13 TMhMFMxf01tl|18 12 20 Lay-02xo3Bov|17 12 20 Thxh5Jwp8Gy-
V0J6jj66qLK8qKqiZiUq643q6j6|28 13 20 5JtlcTjdTadj
V0J6jj66qLYgX9s4IqJJq6j|-25 11 16 5Q-jSajS3JpZ|-33 11 25 02-j5Jph46tl|-35 11 17 5Jph02iaTKPI
V0J6jj66qLYq577q5q9iI4j666rJ|53 15 32 SatlcVscLclc
V0J6jj66qLYq57mIXIiI4IJ666J6qW|59 12 26 LclcVcvpEMwn
V0J6jj66qLYq57qIXMiI4IJ666WqW|66 14 29 cVscLclcVcvp
V0J6jj66qLqi7mIXIiI4j666J6qW|69 14 23 VcvpEM_-FV-c|-622 14 20 VMjZ5CzP3Bvp|-750 14 20 EU_Vajxj8OXP
V0J6jj6qTYq7Z4qKqHrJq6j6|75 14 31 9Ixq3ZrjajUj|-751 14 21 TBIB3BxqBTqP|-787 14 15 LBIaCKaTKTUj
V0J6jj6qYYq57rZiI4q666rJ|34 14 26 CSnXSatlcVsc
V0J6jj6qYYq57rZqI4qJ3r66|48 13 26 CSnXcjqjSa
V0J6jj6qYYq75qiZqI4q666rJ|18 12 16 LRZQCKzq5Qy-
V0J6jj6qYYq77qiZhI4qJ3q6j6|55 12 21 CKtlcTjS5JSI
V0J6jj6qYYq77qiZiI4IW66WqW|28 12 19 cVZQCSscVMnX
V0J6jj6qYYq77qiZiI4q646q6q6|40 14 22 CSZSISzPSItl
V0J6jj6qYYq77qiZiI4q663r66|43 12 19 CKtlcTy-3Avp
V0J6jj6qYYq77qiZqI4Ij3WqJ6|19 14 21 cjqjCKog5JZQ
V0J6jj6qYYq77qiqVI1IW66WjW|30 13 19 CKvp5JzP3APW
V0J6jj6qYYqKMqIGq4Uq66qJ6j|26 13 21 CKqi5Xjp46zq
V0J6jj6qYYqKMqIqUI4q666q6q6|28 13 18 CKzhTMhMFMwp|14 13 17 FNzhThxhCKwp|14 13 19 8GzhThxhCKwp
V0J6jj6qYYqKMqIqVUq646q6q6|25 13 21 3AjdTBdjBcxW|24 13 19 CKjdTczqcqxq|14 13 24 02jdTczqcqxq
V0J6jj6qYYqKMqIqg54q666r66|17 13 19 TMxfMhfhCKvg|16 13 26 ThxhCKvg02wp|10 13 23 TahaLay-CKjp
V0J6jj6qYYqKqV5Zhqj63q6j|-2 12 19 cq-qRYZRISy-
V0J6jj6qYYqKqV5qUqj64q6j6|4 11 14 CKYRLRy-FNxf|-2 11 19 RYZRISy-02wi|-4 11 16 3BYRIXwbXRy-
V0J6jj6qYYqKqiZiUq646q6q6|27 13 26 3AtlcVscVMjd
V0J6jj86qKK8qKMq55qU354q666q6j6|19 14 16 TMhqLajpapwp
V0J6jj86qLKq377q1VZiI4q646q6JJ6|28 14 16 3AZQcjpjBQWo
V0J6jj8rLg7Z4qKqHrEq6JJ6|42 13 15 8GPB3BUaLaga|21 13 20 CKUaLaga5Cqh|16 13 21 02UaLagaCKy-
V0J6jq666l8M7qXqiiV34WJ46q66j|43 13 15 EUzq3BnX42XP
V0J6jq666q8M7qL7rViH5j6T6qJ6|78 12 20 FNvg3Bwp42uw|77 12 21 3Bvp8Ome5Cxo|69 12 14 5Cvg3BgRKRxW
V0J6jq666q8M7qL7riVH5JJ6TqW6|62 11 17 EUnX3Bwn42td|59 11 17 3BnXEUwn42td|50 11 16 8GnX3BtdGOXO
V0J6jq666q8M7qL7sH5H5j6TWj6|47 13 25 3By-EUwiRiri
V0J6jq666q8YqKrZqU5q6TqW6|-75 11 18 3By-FNme42nX|-83 11 22 5Cog3By-42|-85 11 23 5Qy-3BoY42YR
V0J6jq666q8r877r9I1I54WJ66qWW|46 10 16 RHfK3CjUI3KC|13 10 15 cjsj3Bf9019G|7 10 17 3Bf9019Gcjsj
V0J6jq666q8r877r9IV54WJ63r66|42 12 22 3Lwp42xo21vg
V0J6jq66lLrKq5VMIH5HW6666q6q6|43 12 25 cjsjIZzs5Jy-
V0J6jq66lLrKq5ViH5IW6666JWq6|15 13 22 IZzsAIjbGAy-
V0J6jq66lrkq5L55VH5q66666JWq6|61 10 21 5XeXGXuvXoyp|40 10 16 5JwiAIiZSZgq|19 10 22 SbwbAIzsGAy-
V0J6jq66lrkq5L5MIH5HW6663q6j6|22 14 21 cjqjAIy-GAwi
V0J6jq66lrkq5L5iH5GW6666q6j6|23 11 24 AIwnEMgqZjsj|21 11 15 AQXPGAeWZjxj|10 11 19 5CwnAIjcGAgq
V0J6jq66lrkq5L5iH5IW6666GWj6|17 12 21 5JgqZqxqAIy-|16 12 17 AIjbSbwbGAgq|6 12 20 AQjb5Jy-46bS
V0J6jq66q88MqkqiiV34WJ66qJj|41 13 23 3BzqDLtd42vp
V0J6jq66q88MqkqiiVHWJ63r66|31 12 20 DLtd3BwiIZjZ
V0J6jq66qLMqY7qiiVHWJ66rJ|35 13 23 RHzqDLwi3By-
V0J6jq66qLMqY7riHIjEJq6J|48 13 21 3B-j42zPDLpZ
V0J6jq66qLMqY7riV54WJ66rJ|72 13 20 3BnXDLXPIOhZ
V0J6jq66qLMqY7sH5H5j6WWq6|67 12 22 DLzs3By-42gR|48 12 14 FNzs3By-42gR|29 12 22 5Czs3BjUCUwU
V0J6jq66qLMqY7sHI4q1Jq6JW|60 13 15 DTpZSajp3Lme
V0J6jq66qLMqY7sHU5jgWj6|26 13 15 RgngSaj-DT-l
V0J6jq66qLMqY7sVH5j6TqW6|76 14 17 DLtd3BvpFNme
V0J6jq66qLMqksIU5W6gWj6|29 12 19 Saj-DTuv5Q-l|-14 12 15 5Cy-46uv01pZ|-15 12 17 5Qy-46xo3Czx
V0J6jq66qLr87rMIH5HWJ6qJq6|47 13 17 5QxWcjsjRHWP
V0J6jq66qLr87rMIV54WJ66rJ|25 14 19 DTxfRHzq3Ltl
V0J6jq66qLr87rMh554q666q6q6|43 14 21 3BmeRgng42zq
V0J6jq66qLr87rMh5Hq63qJ6j|46 13 20 3JxWcjsjRHWd
V0J6jq66qLrKq8VMIH5HWJ66q6q6|39 14 21 XGnXcjsjIZjb
V0J6jq6qYYqKMqIrH5q6TqW6|-1 14 24 IXveCKjdTcy-
V0J6jq6qYYqKqiZqI4qJ3r66|-14 11 17 cjqjCSy-5CoY|-21 11 17 8GvpCKoY5Cnf|-23 11 21 CKy-5JoY46nf
V0J6jq96qLYqKq1q3q5Uq66qW6W|53 12 17 LVqiVbWbFNzP
V0J6qWM6qKr74qV7qiVj6WqJ6|49 10 18 3Usk6LoY5JSB|40 10 16 B2SI3Uyz|37 10 19 BKoY6CxWDLYR
V0J6qZ6qX8qkr55qHUqJ6q6q6|-37 12 16 QZjZEMwb5EZI|-43 12 24 IZjZQZxZCKzq|-183 12 21 IOZRCKwU5CUb
V0J6qj66qLKq377m1IrI4IWJWjJ6|36 12 20 02YRKRjS6CW8|17 12 23 6CjS3JpZ42vg|8 12 25 3JYRKRjS6CpZ
V0J6qj66qLKqK7qiZiI4q646q6q6|30 15 17 QZiZ5Jzq3Atl
V0J6qj66qLKqK7qiZqI4Ij3WqJ6|24 12 15 cVy-6LjSVqxq|15 12 21 cjqj3Hog6Ly-|10 12 18 cTy-6LoYRYqY
V0J6qj66qLKqXMqIGq4Uq66qJ6j|25 13 23 6Lme5C
V0J6qj66qLKqXMqIqUI4q666q6q6|28 12 15 6LzqFVqhLaha|26 12 16 5JtlTMzh6LhM|21 12 18 02zhTMjS5JSM
V0J6qj66qLKqXmiqVUIW63WqJ6|27 12 16 5Jy-6Cvp3Ajd|12 12 18 6Ly-5JjSVqxq|10 12 18 31y-5JgY6Cnf
V0J6qj66qLKqXqiZiUIW66WqW|30 12 16 cVwb3LbiVjxj|-4 12 18 cjxj6Lzh5Jy-|-4 12 16 cTwbDLzhThxh
V0J6qj66qLKqXqiZiUq646q6q6|34 12 15 5Jzh6Lpz3Azk|20 12 19 3Azq5Jy-cVsk|17 12 18 cTjS5Jpj6Cwb
V0J6qj66qLKqXqiZiUq663r66|36 14 16 5Jy-FNskcl
V0J6qj66qLKqXqiZqUIj3WqJ6|20 12 18 cTy-5JoY6Cvg|19 12 15 cVy-5Jzy6Cog|-3 12 15 cjqj5Jog01mW
V0J6qj66qLKqXqiZqUqH3q6j6|29 13 15 5Jog3AtlcVjd
V0J6qj6qYqT77mVrI4IWJWqJ6|2 13 19 CKxW6CYRKRjS
V0J6qj6qYqT77rZqI4Iq6WqJ6|13 13 16 cVoYCKYRKRvg
V0J6qj6qYqk7MqIrH5q6TqW6|13 13 24 CKy-3HoYQZYR
V0J6qj6qYqk7qV5ZqI4q666rJ|45 15 22 QZYR3RzqCSy-
V0J6qj6qYqk7qiZqI4qH6q6q6|32 15 23 QZiZCKog5Jzq
V0J6qj6qYr5qkZqI4q666rJ|47 11 14 3Rzq42iZcjqj|-17 11 19 3OxpORvgRBjZ|-225 11 15 cjxjISzPSBiZ
V0J6qj6qYr7MqIqUUq66qJq6|27 15 22 CKqi5JzhTMia
V0J6qj6qYr7MqIr54q666rJ|26 13 21 02vgCKzhTMhM|23 13 19 CKzhTcvg5Jtl|22 13 17 8GzhTMvgCKtl
V0J6qj6qYr7qiZiUq666rJ|29 12 16 CKtlcVzq3Ajd
V0J6qj86qKKMq7qV5qU354q666q6j6|19 14 19 6LYRKRy-5Cjd
V0J6qj86qKKqXMq55qE4Uq66qJJW|10 12 18 3HYQHAskKSqa|1 12 18 3AjdTaYRaRgR|-5 12 19 6LYRKRf9019I
V0J6qj86qKKqXMq55qUI4q666q6q6|18 13 16 6LzqFNqhThxh
V0J6qj96s3718sIIqJ66qWJ|48 13 18 BPRS6Cvp3hSa|-39 13 18 SIRa5C-j6Lao|-71 13 20 3APBSB-j6LRT
V0J6r666q8XqK5qVZqU5q6J6qj|15 11 15 LSjSISZS5Qxh|1 11 19 3Bvg42zsFNtl|-12 11 20 3Cvg42zscjsj
V0J6r66qLKqXqV5ZqI4q666rJ|-8 12 19 6Lvg5Xwp46xf|-15 12 17 8GtlcVvg6Lwp|-17 12 19 5Cvg6Lwp46tl
V0J6r66qLMqX7sI5H5j6Wqj|65 13 17 3BzsKly-FVqa
V0J6r66qLMqX7sVH5q6TqW6|62 13 22 FNy-6LnfSaha|60 13 19 6Ly-3BhZSZjZ|60 13 18 3BogKlslBlqa
V0J6r66qLqTK7qVZqI4qJ6r66|52 18 30 SatlcBPI9IjS
V0J6r66qLqTKqi7MqI4Ij6WqJ6|55 14 23 cBPI9IjS3Uyz
V0J6r66qLr75rMqI4qJ6rJ|39 14 17 ISvpSjpj6Lzq
V0J6r66qLr75rMqU5qW6qj|7 12 22 DLpZ3Bvg
V0J6r66qLr77qVZqI4qJ3r66|44 15 23 SajpFVy-5JoY
V0J6r66qLr7qi7MqIqU3r66|49 17 18 cqxqDTy-6LoY
V0J6r66qLr7qi7MqIqW3r6|110 13 18 cK-lKlsl3doY
V0J6r66qLr7qi7qiqU1qWJ6|39 12 18 DTy-3BoY6Lme
V0J6r66sX8rMqI4qJ3r66|34 12 21 cjsj6LjbSIvp
V0J6r66sX8si5qJ3JqW6|32 12 23 6LjbSImeEMnX|31 12 15 3BjbSIvpEMme|17 12 15 3JjbSIvpEMog
V0J6r6qYr74qVZs6rW|64 14 20 ISZSCKoYAIxf
V0J6r6qYr7MqIr54qJ6rJ|3 12 14 IXzhXhohAIvg
V0J6r6qYr7MqIrH5q6Wqj|5 12 21 CKzs6Ly-5CoY
V0J6r6qYr7qV5ZqUq66rW|-13 13 23 CKqi6LwpKSYR
V0J6r6qYr7qiG9qUqJqWj|-4 14 21 CKqi5JbkFVtl
V0J6r6qYr7qiI9qUqJJr6|55 12 15 cjqjFVogCKsk|38 12 21 CKqi5CzqCdyz|26 12 20 6LqiCKzq5Jy-
V0J6r6qYr7qiZqUqHqJq6|1 13 15 6LogCKxW5JjS
V0J6r96qGr7qi7qi4Ij6WqJ6|41 13 14 9IjSBKoY6Cvg
V0J6r96qLqTK5siqW6r6|-3 12 21 3U-jUs_-sl-k
V0JGJ6qJqLqmKqlqVVq66Jj|99997 245 4 QryqIZ
V0JJJ6q66WoL8q7rkVIVW46WJ6|43 11 15 2Bzq42-jMSjS|32 11 16 JC-j2Bzq42y-|30 11 22 2TxWTBzPMSPB
V0JJJ6qOsiq9q1lUqJ66jJW|115 11 18 gmyxmwcEC5EL|106 11 21 DTcTgmwpXpyp|33 11 28 gaogDTcTBRTV
V0JJJqJ6q98r4r5bhr6q6q6|-73 11 14 6LRH8HzqLay-|-101 11 21 6CRH8Hzqday-|-106 11 19 daxqaqzqIZyx
V0JJJqJBsM7rYU5I4q666q6q6|29 12 19 QJtlcLgY2BYR|9 12 20 QHtlcLmW8Ozq|-31 12 23 cLfQCQzqLay-
V0JJJqW6q4brmI7qHr66q6q6|-24 12 17 BIxVEMVSLSZS|-30 12 16 9IxVLDVD4Dwp|-44 12 21 LIwp6LZRIHzq
V0JJJqWq98tIbU4r6q6q6|-61 12 18 BRgR6LzqLay-
V0JJJqWq98tIbhr3r66|8 14 21 day-BJmW6Cqj
V0JJJqWqLqmrIbhr6rJ|6 16 20 daxqaqzqQChb
V0JJJqWqLqmrOqUr1qWW|11 15 18 aqzqQCvgIZqx|-652 15 15 QrhraCve43qC|-709 15 23 6LhQaqzq8Oyx
V0JJWJ6O6qKYXXq1I57q54Iq6664q6JJ6|75 11 12 5Xwe01tl46eX|16 11 15 RYfY2Gy-5Xme|7 11 24 5Jwe2Gtl
V0JJWWB66q78K8q77qiqI5I4g646q66j|26 13 20 29uw5CzP46y-
V0JJWj6qO8Yg77qVqVV4j6Jr66|13 12 18 8GPIHIwnCKYR|9 12 19 2cwnCKvgRZPI|7 12 17 CKy-5CjS2BSB
V0JJWj6qO8Yg7HqKqhIqJJq6j6|6 13 19 2BSBLBPYEMnf
V0JJWj6qO8Yq57tH5q6TqW6|21 14 16 HQy-CSme2TnX
V0JJWo66qLK8g774s5Vq3WqJW6|32 11 15 5Jrb46PI9Iph|17 11 21 5Crb46PI9Iy-|-1 11 15 8Orb5Jvg46PI
V0JJWo66qLK8q77qiqI5I4j646q6q6|35 12 19 5Jwe9Huw46zP
V0JJWo66qLK8q77qiqV354q646q6j6|23 17 17 5Jy-46iaQZgZ
V0JJWo6qYYg77qiqUI4qJ6q6j6|50 12 18 CKy-8GPIAInf|46 12 22 8GPIAIy-2cZQ|44 12 25 2BPIBIZQCSnX
V0JJWo6qYYg77sU554qJ6q6j6|53 15 21 2Bia8GPIBIgR
V0JJWoJqGK8q7rIqHUqWq6j6|33 12 24 AIph9Py-BJme|12 12 24 9IaSLcpZ01gq|-33 12 19 BIaSLBxqQYpZ
V0JJWq666JYbKksVUq66qWj|-15 12 19 2Kqi5JvpEUzP
V0JJWq66qLrOqeqHr66q6JW|61 11 17 Saga2TzhTMwp|14 11 17 5JrbSagaJ5wi|12 11 23 2TaSISwb42bS
V0JJq65J6s7qBq57qiqJ66r6|125 12 19 29xq6L-lUTy-|-98 12 28 5Xwp29pXUsxV|-796 12 15 0192~r12sk5Xwp
V0JJq66J6kKr5bq57qiqJ64r66|64 11 22 Us_-stxo01oa|62 11 20 IRxo08y-5Jrj|57 11 22 01xoUs_-stoa
V0JJq66J6kKr7bi57qiqE64qWJ6|76 15 24 Us_-stYR6CRI
V0JJq6J6q7Oqk74qVr5qW6r66|42 13 15 IAy-CKnf5JoY
V0JJq6O6q7Gqk7qir54qJ6r66|12 13 20 AIoYRYZRIAvg
V0JJqW6qO8qT77qVrI4q6Jr66|-1 13 27 6Ly-RYPY
V0JJqW6qO8qT7qkqhI4q6Jq6j6|7 15 22 6LjS2BSBLBy-
V0JJqb6qYqT77qVrI4q6Jr66|35 13 26 RYy-8GPY6Lvg
V0JJqb6qYqT77qir54qJ6r66|13 17 18 8GPIAIy-6Lvp
V0JJqb6qYqT77sUI4qWq6j6|38 14 22 6LpZCKy-2BZQ
V0JJqb6qYqTKqirHqJ6r66|11 13 18 2ctlcVoYRYy-
V0JJqb6qYqk7qiqIhgJqWj|56 12 20 QZjZCSZI9Iqi|49 12 18 6LqiQZiZEMzq|21 12 20 2TqiCKzhQZjZ
V0JJqj6qLOq3XsHUqWq6j6|-30 13 18 8GPWKMWIMIy-
V0JJqj6qLrB7sH5qW6qJ|5 14 17 R3sk6Lzs5QwU|3 14 22 5XwpR3-j6Lqi|2 14 24 RJsk6LzsFN-j
V0JJqjqYBuUijjW|1 14 23 CSzs6L-j5Cy-|1 14 15 6LzsCS-j5Cy-|-5 14 17 FN-jCSzs6Ly-
V0JJqjqYrBsUqjqW|-5 13 24 RJsk6LzsCSph
V0JJqjqYrBsUrJq6|25 13 19 RJgPJB-jCSPg
V0JJr66q8bqUqV7qHr66q6q6|-15 15 19 5XSIBIxVEMVS
V0JJr6qLKsV5bq3qW6qJ|23 12 13 davg5X-jXgng
V0JJr6qLKsV5bqHqJ6rJ|-24 13 20 dazqIXveXRy-
V0JJr6qLKsVBr4qJ3r66|-22 11 14 aTvg5Xy-Xgng|-36 11 23 aMy-BRvg5JgP|-51 11 21 9Hy-29vgaTgP
V0JJr6qLqTXOqIr4qWr66|1 13 25 Us_-sl-klKph
V0Jgq666qLrKqI7rH5J66jjj|62 15 25 45phEMzs5Ey-
V0Jj6JJ66qLK8X397rGq5I4q666qJW6|39 12 22 46y-LVvpVbib
V0Jj6W666qK978q77qVqh554q666q6j6|25 13 16 FNiaKStl46
V0Jj6W668qKqm77qIqhij6TWj6|36 12 11 2KYRIRxW3BWB
V0Jj6WL6q7M78qKqVqVV4g6GqJW6|8 14 17 29YRLRveJCy-
V0Jj6j66q98K8qKqIqVi4W3J6qJj|14 13 16 46oYKSYRLRvg
V0Jj6j66qG978q77qVqhI4q6Jq6j6|36 13 18 9Iph46iaLBy-
V0Jj6j66qG9qX87rii4WJJr66|37 14 24 9Iph2Gy-46xo|-996 14 19 4CIRJARf3hfo|-1038 14 15 3BIRJCvgBRgR
V0Jj6j66qL978q57s5II4WJ66rJ|14 14 21 JQnXQHgY46wn
V0Jj6j66qL978q57sVI4q646q6q6|24 17 34 JQnXQJwnKSXP
V0Jj6j66qL978q77qV5qU354q666q6j6|16 15 17 46y-RYhY8GZQ
V0Jj6j66qL978q77qiqIG54gJ6qJW6|12 12 19 9Hvp46y-29ZQ|7 12 19 46y-9HvpQZiZ|5 12 18 QZiZ46y-9Hvp
V0Jj6j66qL978q77qiqV354q646q6j6|54 14 16 KSZSISjSJSia
V0Jj6j66qL978qKqI5qIi4W6666rJ|25 12 18 8OXPISwnSjxj
V0Jj6j66qL978qKqIqVII4W6646q6q6|35 13 19 KSgYSaYRIXeX
V0Jj6j66qL978qKqIr5I4g646q66j|17 13 19 46meKSgYRZxo
V0Jj6j66qL9LqIqIXii4W6646q6q6|18 14 19 IXeXajsj46xf
V0Jj6j66qL9LqK7q55qIi4W6646q6q6|19 13 18 RZxoZiri46wn
V0Jj6j66qL9LqXq557q5i4W6146q6JW|55 11 13 Ziri46YQJAzY|52 11 13 46YQZiriJAzY|5 11 20 JAiZIZjZSZzh
V0Jj6j66qLK8q97qIqVII4W6666rJ|17 13 21 QHwn46gYKSYR
V0Jj6j66qLK8q97qIqVi4W6J6rJ|6 13 21 QHwn46zP8GPI
V0Jj6j66qLK8q97qIr5I4j646q6q6|15 14 26 QJXPISjSJSwn
V0Jj6j66qLYg974sHrJq6j6|-39 15 19 46PIRZga3Cy-
V0Jj6j66qLYq9KriH5q6J6qJ|15 12 17 46-j2Tqi3Cjd|10 12 18 2T-j46wU3Hqi|-9 12 21 FNqi46zq2T-j
V0Jj6j66qLYq9KriHIjJJq6|-14 12 15 2Tph02
V0Jj6j66qLYq9KsH55qJ66q6|-7 14 19 3C-j46zq53ia
V0Jj6j66qLYq9KsHIqEJq6J|17 13 17 46meIZiZSZgq
V0Jj6j66qZLqIqIXqi4W6646q6q6|10 15 16 ajsj46xf3CXP|-497 15 21 46jZ8OXO0Ouv|-511 15 19 8OjZ46xfJXzY
V0Jj6j66qZLqIqLUii4W6666q6q6|40 13 26 LaeXJXwpapxW
V0Jj6j69qLYqXGi7qiH5j66GjW6|74 11 18 LBUC3CjpIXpf|59 11 18 46y-2Tme8Ozy|59 11 13 2Ty-46me8Ozy
V0Jj6j6Zl7L7k4qTIqVHqJ6q6j6|16 11 15 LVogCKRbVLy-|15 11 20 LBogCKRi8GmW|8 11 22 46RLELmW2ctl
V0Jj6j6Zl7L7sIq44r63q6j6|18 13 21 46y-8Gwi2KfZ|14 13 25 8Gwi46y-2KfZ|13 13 21 2Ky-46wi8GfZ
V0Jj6j6ZlY7q7qV5qUUq663q6j6|34 14 17 RYqY46y-IOYq
V0Jj6j88qK9qiqi7qHIqJ46q6q6|40 13 23 IRrjajpj46zh|-130 13 18 DTpYBHRI9IYJ|-134 13 21 CRpaJAzhBLgR
V0Jj6jmlY7kqi5qUI4q666q6q6|32 12 22 QZjZBRYRLRzq|5 12 20 BRZQ3OYRLRxR|-41 12 20 CKZRKRYRIORJ
V0Jj6jmlY7kqiIqHijJGWj|53 14 17 BJ-q46y-L4ph
V0Jj6jmlY7kqiqVV4g6JqJj|43 16 20 46zqBRYR3Rvg
V0Jj6jmlY7kqiqh5Vj6TWj|13 11 21 9Hqa01-q46y-|10 11 14 46wb9Htd29xp|8 11 13 CKwi9HsIBIxp
V0Jj6jmlY7kqiqhU5jgWj6|41 13 19 BRYRLRy-RAph
V0Jj6jmlY7s45qHGqW6q66j|33 12 16 46rb3HaSLcxc
V0Jj6jmlY7s45qHr63q6j6|67 15 22 LaZIEgngBIx3
V0Jj6jmlY7sIq44r66q6q6|25 16 22 46zqBJy-8Gwi
V0Jj6q6669l7L7qK7q5qh55Ij64GWj6|-19 12 19 2Buv8OmeFVtd
V0Jj6q666q87Lq9K7q5qh55Ij66GWj|0 12 16 QH-q46gW34y-|-3 12 15 46-q34y-QHnf|-16 12 17 8G-qQ8hZ46y-
V0Jj6q666q8Yq9775r5q5ij6G6qJ|-64 10 16 FVvg3JcU|-73 10 23 3JvgFVcUL6TL|-107 10 18 EMvgMTcU76yz
V0Jj6q666q8Yq97tH5q6TqW6|-78 14 16 FNy-2Tme8OoY
V0Jj6q66WY7LKq7qIqiij4TWj6|43 11 18 2Kqa3Btl46nf|42 11 18 8Oqa2KmW3Btl|41 11 17 46qa2Knf3Btl
V0Jj6q66WgL8q7rkVq5W4jJ6|32 15 22 3Jqi2TzPAIPq
V0Jj6q66q987LqXq53IiH5HW6J6q6j6|25 12 20 IZtlAIy-46uv
V0Jj6q66q9KLqXq5385iH5HI66J6WJj6|24 13 13 AIy-46wpJRaR|6 13 14 8Ouv2KYKZjxj|-4 13 17 ZjxjHZwp2Kux
V0Jj6q66qL7Lq9KqGIqHUIq6WJj6|13 13 18 2KYKDKph8Gme|9 13 24 FNme8Gph2KYK|9 13 21 8Gme2KphFNYK
V0Jj6q66qL7Lq9KqIIqH5qW63q6j|32 13 20 LB-jB5wUDLUi
V0Jj6q66qL7LqXqIqiU5j6TWj6|44 13 20 FNjp2Kqa3Bxq
V0Jj6q66qL9qGXqVqVUjJ6q6j6|8 16 19 SZy-46gZ2cog
V0Jj6q66qL9ql7q5qV1Vj66JqW|50 14 26 RLfo46wn54zq
V0Jj6q66qL9ql7q5qVij36JqJ|25 11 16 46vg2Kzh3C-j|25 11 15 3CXPI1-j46xo|16 11 15 2Kvg46xoRgog
V0Jj6q66qLYq977qiqVHqH3q6j6|56 14 19 46y-54aR3Rpf
V0Jj6q66qLYq97q1q3q5Uq66qW6W|74 16 25 LaqiEUbkFVvp
V0Jj6q66qLYq97rGq51Hq66qW6W|115 14 21 LabiQihi46vp
V0Jj6q66qLYqI7q9r45qg6q66|53 13 20 LR-jRgpg3Jzq|25 13 16 IZmeXO-j46nX|11 13 18 XgRIgpxp46zq
V0Jj6q66qLYqK7q9VqH5HqG6q66j|79 12 26 Xgpg3Cxq2ctl
V0Jj6q66qLqm7q1l3q5I4q666qJ6W|77 11 23 EUbkFVvpapjp|39 11 18 2Bvp3CzPapjp|27 11 26 3CzP2Bvpapyp
V0Jj6q66qLqm87sH554q666q6q6|33 12 20 2KwpQHme
V0Jj6q66qLr87q9VqVHq636qJj|76 12 20 XpxpRCpgCMvp
V0Jj6q66qLr87qiqVHq616qJ6W|80 14 18 RCpgCMtd3Lvp
V0Jj6q66qLrKqV58qhq616qJ6W|36 13 24 IZjSbMSMFMve
V0Jj6q66qZLqKqVrI4q666q6q6|47 11 16 2Kxo3Cme46nf|38 11 18 RYzY3Cxo2ctl|36 11 15 AIYRLRme46xo
V0Jj6q68qLrKqiqE5Hq666qJ6W|90 12 21 CMsk2cvp3Cuv|63 12 25 3JveCMePJCge|59 12 24 DLvp2cnX8Gzq
V0Jj6q69q88rKqiiVHWJ63r66|18 14 16 46y-67tl2Kwi
V0Jj6q69qLr87qiiVHWJ66rJ|21 13 20 RHzq46y-2Kwi
V0Jj6q69qLr87qiqH5Hq666q6q6|4 13 15 RHzqDTy-46mW
V0Jj6q69qLr87riHIjEJq6J|33 13 18 2K-j46zqDTpZ
V0Jj6q69qLr87riV54WJ66rJ|43 13 15 2KzqDTvg3By-
V0Jj6q69qLr87sH5H5j6WWq6|28 13 17 2Kzs46y-8Owp
V0Jj6q69qLr87sV54q663r66|38 14 20 2KvgEUhZUcjS
V0Jj6q69qLr87sVH5j6TqW6|36 12 16 2Ky-8Ovg46wp
V0Jj6q86qZ78qKqVqVV4g6JqJj|7 13 18 46pZ9Hzh29y-
V0Jj6q86r8q95se5qJ66qW|29 13 17 BShPLBzq3Uyz
V0Jj6q86r8qKqM55qU3qW66q6j|27 13 18 RYxq3CqC4ChY
V0Jj6q86r8qKqM55qUqj61q6J|39 11 15 XC-j46qo54wi|15 11 27 3CqC4CmeXgng|-20 11 18 45-j3CmeXgng
V0Jj6qJ6q8Yq9K55rhrJJW|-108 12 22 BRUL3LxVEMgR
V0Jj6qJ6q8Yq9K7q5qh5Vj6TWj|-21 12 22 46qi34-qQHme
V0Jj6qJq98YqXq53IiHUW6Wq6j6|18 12 22 BJph8OgWOXWH
V0Jj6qJq98YqXq5ViH5HW6J6q6q6|119 15 21 LchZIZgRZjxj
V0Jj6qJq98rKq5I5LIHUW6J6q6q6|84 13 25 IZgRZKRH8Htl|0 13 20 SZgRBJwn46RH|-1 13 20 BJgRSZwn46RH
V0Jj6qJq98rKq5VLIH534W6J6q66j|238 17 31 ciriHigRiNsk
V0Jj6qJq98rKq5ViH554W6J66j6j|243 13 24 HiskBJgRiNzs
V0Jj6qJqLYZkq5ViHUW6Wq6q6|26 14 21 OHzYIZjS3CSj
V0Jj6qJqLYZkqGIiHUWjq6j6|30 15 27 OgpgLaYRaLRI
V0Jj6qJqLYZkqiiH5HWW6q6q6|26 15 19 OgngBRjp2KeW
V0Jj6qJqLYq9HqiqHrJq6q6|-18 12 19 ISpZQJZSJSzh
V0Jj6qJqLYq9KGqIqVVq66Jj|262 13 18 Laha3UzsBJ-j
V0Jj6qJqLYq9KqGIqHUqWq6j6|15 13 15 BJtl8Gme2Kph
V0Jj6qJqLYq9KqIIqHqjGq6j|25 12 29 BJphIZ-jZKwi
V0Jj6qJqLYqH7q9Vr4qWq6q6|12 16 21 LRaRSaRIajxj
V0Jj6qJqLYqVq9VqHrJ6j|45 14 27 IS-j3CpZSjsj
V0Jj6qJqLYqXq93IqHUqWq6j6|37 12 23 XgpgLaYD4DxR
V0Jj6qJqLYqXq9ViHUWjq6q6|59 12 23 XgpgLajSISxR
V0Jj6qJqLYqXq9VqH5qg6q66|68 14 18 XgngBRaR3R-j
V0Jj6qJqLYqXqiiIUWW6q6q6|39 11 23 LajSISxR46Ra|10 11 19 FNzhBRjp46y-|0 11 17 8GzhBRjpRapa
V0Jj6qJqLq9h7q5VIIVHW6J666W6j|212 12 27 ICcUNUjUCRxV|199 12 25 46tdDLogBJ_-|188 12 19 DLjdBJdT2TaT
V0Jj6qJqLqmKGqIrIq66Jj|244 14 18 3UvgBJ-jUMzs|-368 14 19 Qryr3UvgBJ-j|-560 14 22 ICvgAIxpDLUi
V0Jj6qJqLr47q5ViV94W6J66j6j|228 16 24 iNscDLtd46og
V0Jj6qJr8q9LqV5qHr66q6q6|-8 12 16 QJZSJSzhBRaR|-140 12 19 QZxZSIZh46wU|-146 12 19 BRZQ2KrbSIbT
V0Jj6qJr8qYq9I5qHr666j|102 14 29 LaZSagxc3C-j
V0Jj6qJr8qYq9VqHUqW6jq6|79 10 18 3CpZSjsjBRaS|30 10 17 SjxjBRgRLRaR|25 10 16 BJpZSjxj2cjb
V0Jj6qJsiq9YqHr666j|108 14 22 agxc3C-jgmyx
V0Jj6qJsiq9q1lr666jJ|111 13 17 3C-jDTcTgmwp
V0Jj6qLMlkqKiGIqHUWjq6j6|5 12 17 FNy-46gRCRYR|3 12 19 46tdIZphAIjZ|2 12 14 BJWO46phFNOG
V0Jj6qLMlkqKqG55qHUqJ6q6j6|66 13 21 SZgP8GPZIZjZ
V0JjWJ66kG97qK7qVqhI4q6Jq6j6|38 12 20 9Iia6Cph46aS
V0Jjj666qKqm77qIrij6TqW6|36 14 19 6Cvg2KgW
V0Jjq6666q8rK7m57qiVj46GqW6|86 10 13 XCve6Ly-TbnX|81 10 16 8OxVEMVq6LsI|75 10 17 XJxVEMVq6Lpf
V0Jjq666qL97q377qVqhI4q6Jq6j6|30 14 17 6Cy-46pZQZiZ
V0Jjq666qL97q377sIV4gWqJW6|32 13 24 6Ly-46oYIOYR
V0Jjq666qLqmKsH5qW6qJ|-5 15 21 6Lme46-j2Tqi
V0Jjq666qLqmKsHIqJJq6|-24 12 13 6Lme46nXQJwn
V0Jjq669qLrKqI7qiH5j66GqW6|43 12 22 6LwU2Ty-46UL
V0Jjq66Zl7XkrIqH5Vq66GWj|20 13 16 6L-q46y-01mW
V0Jjq66Zl7XkrIqHiqHGWj6|26 12 17 CKph01mW8Gtd|22 12 21 CSgR6CqgCRgR|22 12 14 8Gph9Py-29wi
V0Jjq66Zlkri7qiH5j66GqW6|39 13 18 6Ly-46me8Ozy
V0Jjq686qK9qkqV57qHIqJ46q6q6|45 13 24 6Lzq46y-54xf
V0Jjq6JMlKKkqiqhIIjJGWj|17 13 24 6C-qBRYRKRpZ|16 13 18 BRYRKRpZQZiZ|8 13 22 6L-qBRYRLRy-
V0Jjq6JMlKKkrIqH5Vq66GWj|28 13 17 BJwi01-j9PhZ
V0Jjq6JMlkT7KqiqH5HqJ6q6j6|2 13 15 FNPYBJgR6CRC
V0Jjq6JqLqmqk47qV5qW6rJ|30 14 31 YhohIZiZQZha
V0Jjq6mhkuiq6Wqj|37 13 16 9IzsFVoYVdvg|0 13 16 BIx343mW6LWO|-69 13 22 3HI808vp6Lzs
V0Jjq6mlkT7rIqHUqWq6j6|29 13 14 IZy-8GPhZjxj
V0Jjq6mlkkqiqhijgWj|12 13 21 CKqiBRYRKRgR
V0Jjq6mlkkrIqHiqJGWj|25 14 17 CKph6L-qBRaR
V0Jjq6mlksIq4rJ6rJ|18 15 28 6Lvg46zq8Gwi
V0JjqJ669l7XqK7q5IqH5Vj66GWj|19 13 18 6L-q46gRTbkb
V0JjqJ669l7XqK7q5qh55Ij66GWj|-12 13 18 6L-qFVtd8OhZ
V0JjqJ6Ml7XqKqIqh5Vj6TWj|-7 13 15 8O-jFNy-6Cwp
V0JjqJ6Ml7XqKqIqhIIjJGWj|7 13 17 2Kph6CgRFVxf
V0JjqJ6qL7qZKhir4qWq6q6|-1 11 16 6Cog8GWQJQzq|-3 11 14 8GWQJQzY2cph|-8 11 12 2cWQJQogDTtl
V0JjqJ6qLqm77qiqVHqH6q6q6|53 16 19 6Lzq46og8Oy-
V0JjqJ6qLqm7q1rIUq66qjW|82 12 20 2Bwb6LqiIZWx
V0JjqJ6qLqm7sV1Hq66qjW|61 14 15 6CskFNzs2Thx
V0JjqJ6sM78sIUq64qJq6|37 13 20 Scqi3CpfQJtl
V0JjqJ6sM7rYiI4q646q6q6|18 12 21 3CpfQJtlcLgY
V0JjqJ6sM7sVVq663r66|29 14 18 AIy-6CmW46ve|29 14 17 6Cy-46mW54ve|25 14 16 6Ly-46mW54ve
V0JjqJ9qLr77qVqVij6TqW|70 13 18 SarjDT-l6Ly-|44 13 17 6LZSIS-jSjqj|34 13 17 2KZSISvp6L-j
V0JjqJ9qLr77sVH5q6TqW6|67 12 21 6Ly-46nf54wn
V0JjqL6qZqkqV57qiqJ46rJ|44 13 19 AIvg6CYRIRrj
V0JjqW69lkqK7q5qh5Vj6TWj|-19 12 20 BJqi6L-qFVtd
V0JjqW6q8qmK5s5Uq6JrJ|-32 11 14 BRpZSZgZQXvg|-48 11 22 6LpZSZgZQHZR|-58 11 22 QHpZSZgZ6Lzh
V0JjqW6q8qmK7q5r5Vj6TqW|-11 13 20 6LvgBJqiQH-q
V0JjqWMlkqKiGIqHqJjq6j|-8 12 18 6CphIX-j8Oy-|-11 12 25 IZ-j6CphAIjZ|-11 12 22 BJph6C-qIXy-
V0JjqWMlkqKqGIqHUqWq6j6|5 13 18 6CmW46phBJWO
V0JjqWMlkqKqIqh5Vj6WW|7 14 19 6CzsBJuv8O-j
V0JjqWqLqT9Kqir4qWr66|15 13 15 8GPW6Cph46y-
V0JjqWqLqmHqisjrJ|31 12 19 3dShdaxqaqzq
V0JjqWqLqmIt4qJrW|-71 12 18 DLwb3CSL6Lqi|-87 12 18 BRSJ6LvgQJqa|-92 12 24 6Cvg46gWQHtd
V0JjqWqLqmKq5Vr4jWrJ|161 12 17 QXzP6CogXOve
V0JjqWqLqmKqGIqHrJq6j|24 14 25 3dxj6LskdNph
V0JjqWqLqmKqGIr4qWr66|11 15 18 6LvgBJtlFNme
V0JjqWqLqmKqiqHUqWq6q6|4 17 21 BJgW6CzY46WQ
V0Jq6J6J6qKYXXq1I57qHIqJ64q6JJ6|54 13 16 3Bnf5Xwe01eX
V0Jq6JJ66qLK8X357qIr5Iq6666r6|30 13 21 2BPIBImWOXgX
V0Jq6JJ66qLK8XI7rGq5I4q666qJj|20 15 21 5QzP46vp3Cy-
V0Jq6JJ6WlkKL7r53q5Uq146q666W|31 11 21 Rapa2TjpQapa|-10 11 24 5EuxOWbiQapa|-15 11 24 OWux5EbiQapa
V0Jq6JJ6q7LYq77qiqIV4gJ6qJj|14 14 15 2czqCKy-QZjZ
V0Jq6JJ6q7LYqKqhqIVq3J6qJj|7 13 21 IZxZCKzh5Jy-
V0Jq6JJ6q7q8qKqeqIVq3J6qJ6W|13 12 22 CKzq5JoYKSZh|11 12 14 2TzhThZhCKy-|2 12 18 3Ovp2TzhThZh
V0Jq6JJ6qYYX357sVIqJ66r6|18 13 14 CKnXOXgX2BPI
V0Jq6JJ6qYYXI7rGq5Uq66qWj|22 17 25 CKqi5QzP3Cy-
V0Jq6JJ6qYqKI7r83q5I4q666qJj|52 15 22 DLgYCSYRSbzP
V0Jq6JJ6qYqKI7r83q5Uq64qJ6j|40 13 21 aQxoEMqaRapa
V0Jq6JJ6qYqKL7rGq5Uq14qJ66W|28 12 19 EMqaRapa2Tux
V0Jq6JW6kLr75sHIqW6q6j|21 11 23 2K-j3Btl76jZ|20 11 16 RZiZ3ZwiZxux|13 11 17 2T-j5XjZXgng
V0Jq6JW8kGr75siqW6r6|17 12 20 CIvg2K-j3Bgq
V0Jq6W666q78K8q77qiqV354q646q6j6|17 13 24 29y-5CZQHQia
V0Jq6W666qKYqI7siqJ66rJ|29 15 21 IRzP2BPB3By-
V0Jq6W666qKYqK7qIrij6TqW6|26 13 23 01y-5CwU46UL
V0Jq6W666r8gK7siqJ66r66|37 12 21 2BPB3By-5Qnf|-123 12 20 4Cvg01y-2BmW|-510 12 20 LBxR8GR0GPwp
V0Jq6W6Jq78K8q7r5qV354q666r66|18 14 21 BRvp29y-5Cnf
V0Jq6WJ6qEYqXqKrijjq6J|21 12 15 2BIY5JphFN-j|-199 12 33 3BI0AIpZSZ-j|-598 12 23 LBI0BQ0I2BIR
V0Jq6j66qHYqK7qIrIqJ66rJ|29 15 21 9IYRIRzP2BPB
V0Jq6j66qHYqK7tIq6TqW6|32 14 18 9IoY01y-5Cvg
V0Jq6j66qLK8g774s5Vq6Wr66|27 13 22 3Awn5JPI9Irb
V0Jq6j66qLK8g77qV5r54q666r66|23 12 18 2Bvg8GPIBIjS|12 12 18 5Cy-46ZQCQYR|8 12 20 5Jnf46y-ICZQ
V0Jq6j66qLK8q77qV5qUI4q666q6q6|12 16 18 8GZQ5Qme46nX
V0Jq6j66qLK8q77qiGq5I4q666qJj|35 14 19 LVbkEMzPVktk
V0Jq6j66qLK8q77qiq5II4WJ66rJ|34 13 19 9HgY8GYRKRvg
V0Jq6j66qLK8q77qiqIG54jJ6r66|11 13 18 5JwnQZiZ3Ame
V0Jq6j66qLK8q77qiqVI4q646q6q6|24 13 24 9Hzh5Cy-46nf
V0Jq6j66qLK8q77qiqVU5j6TqW6|28 13 14 5JgYQZjZIZxZ
V0Jq6j66qLK8qKqiGqV4q666qJj|5 11 15 3HxoLVbkVktk|2 11 18 LajpEUbkaktk|1 11 17 LVbS3HxoDLSk
V0Jq6j66qLKqK7liqVI43j66qJj|26 12 18 Vktk2Bvp3Hxf|24 12 20 2BvpVktkQZgZ|24 12 25 3HxfVktk2BfH
V0Jq6j66qLTqKqeqUqj6qJ66|30 11 28 IZL3Zoypou3d|25 11 26 ELZR3RgRIXRi|-14 11 22 3LZLELqiRZiZ
V0Jq6j66qLYg77qir54q666r66|21 12 19 5Cvg46y-2cZQ
V0Jq6j66qLYgKTq1qUr66q666J|4 11 14 5CULCLZQLgng|-6 11 20 8GULGPZiICLZ|-27 11 14 2KZW5CPI9IUL
V0Jq6j66qLYgKqhr5qJ66r66|18 13 26 2Bvg5JZj8GPq
V0Jq6j66qLYgKqirHq666r66|24 12 20 5Xwp3CxqLay-|22 12 22 5Jy-46tl2Tvg|13 12 17 3Hvg5Xy-46xf
V0Jq6j66qLYgXsHrJq6j|-8 11 18 5QPI9I-q46y-|-9 11 23 5XPI9I-q46y-|-10 11 21 5Jph46-qIZmW
V0Jq6j66qLYq777eIr5Vj6Tq6J|59 12 20 RZsI9I-j5CjS|52 12 21 5CwURZsI9IUL|40 12 21 FNYRLRvg2KgR
V0Jq6j66qLYq777qiqVH5q46JWq6|86 14 21 5Czs46y-2KmW|79 14 24 2Kzs5Cy-46nf|71 14 17 3AaRLRzs5CjU
V0Jq6j66qLYq77Tq5qUUq66qJ6j|30 12 27 QZjZ3HULELqi|13 12 23 2KqiQYzq5Xy-|12 12 19 2cqiQZiZ3CUi
V0Jq6j66qLYq77qiqUI4q666q6q6|53 16 18 QYzq5Xwp46y-
V0Jq6j66qLYqXqI7qiH5j66GqW6|68 13 19 FNy-5JnXJXjS
V0Jq6j66qLYqXsH5qW6qJ|-22 14 25 5Qqi46zq3A-j
V0Jq6j66qLYqXsHIqJJq6|-15 12 17 2TzP5Q-jSajS
V0Jq6j66qLYqXsV5qJ66|10 13 18 Savg2ThZ5JzP
V0Jq6j66qLqT787rii4WJJr66|55 13 17 2BxoRAPIBIjS
V0Jq6j66qLqkKq8qVH554WJ66q6q6|17 12 21 XRwp5Cuw46ga|10 12 14 XGzq5Cnf46wn|-262 12 29 3OwpXGnXQXeX
V0Jq6j68qLKq375t54q6Jr66|33 12 13 KRpZQYy-8GPI
V0Jq6j68qLqT77qir54q666r66|34 12 23 QYvg8GPICIy-|26 12 16 8GPICIZQ5Qvg|1 12 18 QZjZEMnf5Ewn
V0Jq6j6Wl7L7kqgIqH5HqJ6q6j6|21 13 20 5EgRLBog46y-
V0Jq6j6WlY7i7qiqUqj66q6|42 12 17 5EzP46-q8GPW
V0Jq6j6WlY7k5qiqUUq66qJq6|29 13 23 LRZQRgx3I3ng|-49 13 28 QZRIZgx343jS|-107 13 25 IZjZQZxZ5Eqa
V0Jq6j6WlY7q7qV5qUUq666q6q6|24 15 25 5EYRLRzYRHYP
V0Jq6j6qYYg77qVrI4q6Jr66|27 12 19 CKpZ2BYRKRZQ
V0Jq6j6qYYg77qiqUIqW6q6j|62 12 15 CK-j2BmW8GPI|58 12 18 2B-jCKy-8GPI|46 12 21 3A-jCKy-2Bnf
V0Jq6j6qYYg77qir54qJ6r66|26 12 17 2cy-CKoYRYvp
V0Jq6j6qYYg77sIV4jWr66|18 13 23 CKy-5Jwn46pZ
V0Jq6j6qYYq57sVIqJ66|26 13 27 8OzPCKnX2Bwn
V0Jq6j6qYYq57sVUq66rW|30 14 25 8OwbCKqi5QzP
V0Jq6j6qYYq57t54qJ6rJ|28 14 22 CSnXSajpIXpf
V0Jq6j6qYYq75sUUq6qWq6|24 15 17 LRqiCSzPRgng|-247 15 26 IZjZQZxW9PWZ|-292 15 25 IOqa8GpZCKRK
V0Jq6j6qYYq77qV5r54q666rJ|18 18 27 QZYR3RiZCSvg
V0Jq6j6qYYq77qiGqV4qJ6qJj|44 11 21 LVzPVbib2cZQ|29 11 19 3HvgQYuv2Tzq|24 11 17 EMzqLVbSDLSk
V0Jq6j6qYYq77qiq5IUWJ6rW|40 13 17 EMZQ5EnX46qi
V0Jq6j6qYYq77qiq5i4WW6rJ|41 11 19 QZiZ2czqCKy-|28 11 13 QYnfYfof2Tzh|9 11 23 CKZQ8OoY5QYR
V0Jq6j6qYYq77qiqUI4qJ6q6q6|49 13 22 CKzq8Gy-3AZQ
V0Jq6j6qYYq77qiqVI4q666rJ|35 16 18 CKzq3Ay-5Cnf
V0Jq6j6qYYq77qiqVUq64qJq6|63 15 16 QZgZ2TqiCKzq
V0Jq6j6qYYq77qir54qH6q6q6|23 12 18 3AzPQZiZ2TjS
V0Jq6j6qYYq77qir54qJ3r66|35 14 25 2Ty-CKnf5Jwe
V0Jq6j6qYYq77qirH5q6TqW6|33 18 26 QZjZCSZI9IoY
V0Jq6j6qYYq77sIV4gWqJj|32 12 17 8GpZ3Azq2Ty-
V0Jq6j6qYYq77siH5q6TqW6|51 15 16 CSy-5Cqa2Kvp
V0Jq6j6qYYqIqisW66|38 11 16 LRvg3OwpCSZS|17 11 20 3R-jCSvg5XZS|8 11 25 3OwpOR-jIZxW
V0Jq6j6qYYqIqkr54q666rJ|27 11 13 3OwpORiZIZxW|18 11 16 LRjZ2BZjRLzq|16 11 19 3RiZCSvg5XZS
V0Jq6j6qYYqKqV4r5qJ66rJ|31 15 23 CSZI9IYRIRzP
V0Jq6j6qYYqKqV5qUqj66q6|34 15 28 RYZRIOzYOYxW
V0Jq6j6qYYqKqhrVq6TqW6|24 15 20 CSZI9IoY01y-
V0Jq6j6qYYqKqiqUUq66qJq6|17 12 13 2TqiCKzhThxh
V0Jq6j6qYYqKqirHqH6q6q6|33 14 19 2TogFNjSCKzh
V0Jq6j6qYYs57q3VH5J666Wjj|71 15 24 CSe545xwFNzs
V0Jq6j6qYYs57qiH5j66Jqj|65 12 19 FNzsCSy-2ctl
V0Jq6j86qk8q77qiqVI4q646q6q6|44 12 15 5Jzh46y-KSZS
V0Jq6j8rLg77sIV4jWr66|36 15 18 8GPB2BwnBctl
V0Jq6j8rLq75r7qHr64q6q6|77 13 17 BHqkHRkaRgx3|65 13 20 8GqkBHzqHRka|39 13 26 EMqk5Eka46zq
V0Jq6jJqLK8g7rIqHUqWq6j6|0 13 19 3APIAIxq9Hy-
V0Jq6jJqLK8q7r5qVI4q666rJ|27 13 28 BRvp5JZQJQnX
V0Jq6jJqLK8q7r5qVUq64qJq6|25 14 19 BRqi5JZQJQzq
V0Jq6jJqLYq7Kqir45qJGqW6|68 12 23 LajSISxqBRph|28 12 22 BRaRLRy-2Kzy|14 12 14 FNvgBJph2Ky-
V0Jq6jJqLYq7KsVH5q6TqW6|58 15 21 BRy-5Cqa2KjU
V0Jq6jLqLqk47qIr5qW6qJ|-9 13 17 BJskCRYRIXqa|-9 13 17 9Psk29wp8Ozs|-10 13 21 CRYRIXqa5Cme
V0Jq6jjlY7T7rIqHUqWq6j6|12 17 22 5Ey-IZaSLVzy
V0Jq6jjlY7kqgIqHUqWq6j6|30 12 15 5Ey-46YfBJpZ
V0Jq6jjlY7kqi5qUUq66qJq6|18 15 26 BRYRLRZQ2KjU
V0Jq6jjlY7kqi5r54q666rJ|26 11 18 QZjZ5EzqBRy-|-54 11 20 5EZRIOvg46zh|-56 11 20 BJZRISjSJSvg
V0Jq6jjlY7kqiqVV4j6JrJ|35 14 17 5Ewn46zqBRYR
V0Jq6jjlY7kqiqhI4q6Jq6q6|31 12 19 BRpZQZiZ5Etl|28 12 25 5EpZQZiZBRtl|2 12 20 8GpZQZjZ5Ezq
V0Jq6jjlY7kqiqhU5jjWq6|38 15 24 5EpZBRzsRYxW
V0Jq6jjlY7kqiqhijgWj|14 12 16 5Eph9HwbLVxp|4 12 17 BJ-j5Ey-46pZ|-7 12 19 9H-j29y-5EpZ
V0Jq6jjlY7ri4qUqj6qJq6|16 12 13 5EZIBIx343qa
V0Jq6jjlY7s45qHr66q6q6|12 15 19 5EZfBJzq2Kwi
V0Jq6jqlYg7tI4qWr66|29 14 16 3AoY8GPWCKvg
V0Jq6jqlYq7It4qWrJ|70 16 25 LcogcSjSISpZ
V0Jq6jqlYq7gqIqVqj6qJ|80 13 22 BRvpEMog5Ezq
V0Jq6jqlYq7qi5rHq66rW|21 14 24 QZjZCKZI9Isk
V0Jq6jqlYq7qiIr4q6JrJ|167 15 22 LavgagpgFNtl
V0Jq6jqlYq7qiqIijJJ|52 14 15 EMnXQXeXIX-j
V0Jq6jqlYq7qiqhUq6qWq6|35 16 18 BRYRLRqiEMxf
V0Jq6jqlYq7qiqhijjW|32 16 30 CK-jBRYRKRpZ
V0Jq6jqlYq7qirI4q6JrJ|22 16 24 EMvg5EpZQZiZ
V0Jq6jqlYq7qirU5jjqj|53 15 26 CSphBRYRLRvg
V0Jq6jqlYq7rI5qIqj66|35 11 17 BRaSL6zq2T-j|31 11 20 EMzq5Evg46-j|30 11 15 CK-j5Czq46y-
V0Jq6jqlYq7sVV4jWrJ|31 16 22 CSwn3CoYSaj-
V0Jq6jqlYq7tU5qgqW6|64 14 27 CSqaLaxqaUjU
V0Jq6jqlYs54sW6rW|17 13 15 CSZP5XvgBRYR
V0Jq6jqlYsHrVq6Wqj|39 14 21 3HZfBRzsCSwU
V0Jq6jqlqkIrLiUq6JrJ|53 12 23 ISjScSpZQZgZ|45 12 26 cSjSISpZQZgZ|36 12 19 3OxqOApZQZgZ
V0Jq6q666JYTKktHqJqWj|-3 14 22 3LogEUtl2Tqi
V0Jq6q666q8XqL7sVH5j6TqW6|70 13 19 2Kme3BnXEUwn
V0Jq6q666q8YgK4qV7sW6r66|-16 11 24 2BoYIS|-18 11 22 8GPI9ISI3JIS|-26 11 13 3JoY2Bwb8GPI
V0Jq6q666q8YqI77sIHqH6q6q6|95 11 23 3RhZIZzYZjxj|37 11 18 LRskRLxq5Jzs|-100 11 14 IZjS3RSj2KjZ
V0Jq6q666q8YqK755rhrJJW|-140 14 24 LaxV4CgaRaTL
V0Jq6q666q8YqKKq557qHIqJ46q6q6|23 10 16 ICnX8GxfFVwn|23 10 19 2KYRLRxf8GzY|11 10 17 8GYRIXzYFVy-
V0Jq6q666q8YqKTsUqJqWj|-18 12 24 FNUL3Log2Kqi
V0Jq6q666q8YqKrGqhqJqWj|-46 13 23 5JbJ3Jog2cvp
V0Jq6q666q8YqKt54qJ6rJ|-43 14 22 5Jzq2Ky-3Cvg
V0Jq6q666q8YqKtH5q6Wqj|-57 14 20 2czs3By-42og
V0Jq6q666q8Yqkq357qHIqJ46q6j6|-18 11 17 5Jme3CYmTbib|-24 11 16 IOYq5Crj|-39 11 18 8Gme5Jrjajpj
V0Jq6q666q8r77551q8qHrJJWJ|-123 10 19 4CphagUM34ng|-174 10 18 4B-jagpg34Vc|-320 10 32 EMTM3UgaUVaL
V0Jq6q66Jlkq87q5qVij36JqJ|16 12 13 5Evg46gR3R-q|8 12 18 8Gvg5EgR3R-q|-6 12 19 3JXPICpZ5E-j
V0Jq6q66WYYKk7sI5H5j6TqW6|64 13 19 8OxW2Bvp5Qy-|60 13 17 5CnX8Gy-46wn|60 13 17 2Ty-5JvpSaha
V0Jq6q66WqL8q7krVg5W4jJ6|31 14 22 Vdkt5JtJ3Jqi
V0Jq6q66WqL8q7rkVq5W4gJ6|32 16 27 5JtJ3Jqi2TzP
V0Jq6q66lLrKqiiH5HWJ66q6q6|30 12 20 2cnXcjsjIZzs
V0Jq6q66q88rKqiiVHWJ66rJ|47 12 18 2cwiDTaT3Bvg
V0Jq6q66qGYqXeKrijjq6J|25 13 18 9IWI2BIY5Jph
V0Jq6q66qLYgK7qiqHUqWq6j6|33 12 19 Laxq3JPIJIjS
V0Jq6q66qLYqI7sHUqWq6q6|18 15 28 LRzPRgng5JpZ
V0Jq6q66qLYqI7sVHq66rW|45 12 13 LRvg2cqi5Xwp|11 12 26 3RvgRKqi5Czq|-7 12 21 5XwpXpvp3Rqi
V0Jq6q66qLYqI7sVHqJ6rJ|64 11 17 3Rvg5XwpXgpg|58 11 13 LRzq2Ty-3Bvg|-41 11 18 IZoY5XwpXJzq
V0Jq6q66qLYqIq1tW6qW|147 11 15 LR-j2TzqRXy-|130 11 16 3RmeLa-j2Kvp|103 11 20 3CzqCXWXIXve
V0Jq6q66qLYqK5tIq6TqW|45 12 23 IS-jSjqj3Cwi|-62 12 21 LarjaQjbQavp|-73 12 25 Lc-j2Kwb5Qy-
V0Jq6q66qLYqK7eIrijgq6J|101 13 18 RZmeZhqh2TsI
V0Jq6q66qLYqK7qVq5i4WW6rJ|77 15 25 SajpICoYAIvg
V0Jq6q66qLYqK7qiqVHqH6q6q6|53 17 23 5Qzq46y-54aR
V0Jq6q66qLYqK7sI5Vj6TqW|59 13 14 FN-j8Oy-2Kvp
V0Jq6q66qLYqK7sVH5q6TqW6|66 12 24 2KjUKctlcVoY
V0Jq6q66qLYqKq1q3qhqJqW6W|91 13 14 Laog5QqiEUbk
V0Jq6q66qLYqKq1rIUq66qjW|71 13 19 2Bwb5Qvp3CWo
V0Jq6q66qLYqKqi7iijU6rJ|41 16 25 ICoYAIvgEMYR
V0Jq6q66qLYqKqiqgHqJ6r66|5 12 17 IXy-XhxhFNzy|4 12 20 5Jy-46ogFNzy|-7 12 27 2cog5Jy-46wU
V0Jq6q66qLYqKsV1Hq66qjW|73 14 22 Lavp2TpaTahx
V0Jq6q66qLYqKseH5q6Wq6W|57 10 21 IXhx2TjZTarj|49 10 15 5XogXCwU46zs|47 10 22 5Qzs46y-FNvg
V0Jq6q66qLYqKtH5q6Wqj|76 12 17 2Tzs3BogTly-|76 12 17 2Kog3BwU5Czs|73 12 23 5Czs2Ty-3Bog
V0Jq6q66qLYqXqI7qiH5j6TqW6|72 15 17 5Qy-46wUFNUL
V0Jq6q66qLqTK7qlqHUqRq6JJ6|32 12 20 3JPIJIjSIKSh|5 12 20 agqS5CPI9ISg|0 12 18 DLgaRaqa3Jy-
V0Jq6q66qLqTL7RrUrJq6JJ|103 10 14 5CPI9Iph46Vq|-4 10 24 RgVS5CPI9ISg|-7 10 22 3J-jRgpg2BPI
V0Jq6q66qLqTL7sHUqWq6j6|5 15 27 Rgng5Jy-46pZ
V0Jq6q66qLqTL7si4q6Jr66|75 13 20 SajZ3Uyz2Btd
V0Jq6q66qLqTXsIUjWq6j6|5 15 22 5Jy-46pZSZgZ
V0Jq6q66qLql75sVRq666qJ|174 11 19 FV-jVdkr2czq|145 11 11 DLvgLSwU3Bzq|135 11 20 QK-jDLzq5Q
V0Jq6q66qLr77t44qJq6q6|-174 12 14 Saj-5QphFVtd|-270 12 26 5JpZSajSISZS|-332 12 30 FVpZSajSVdkq
V0Jq6q66qLr7q1l3q5Uq66qW6W|75 10 13 5QqiEUbk2B|70 10 18 2TvpaQWxRZpf|61 10 14 EUbi5QvpQipa
V0Jq6q66qLr7r8qI1Hq64qJJW|77 11 17 2TpaTahP3BP9|71 11 14 aQho8OpfQamW|57 11 23 DTpf8OmWEUsk
V0Jq6q66qLr87q5qVij66J|35 13 17 5Jwn3C-qDTvg
V0Jq6q66qLr87qiqVHq666rJ|74 15 23 5XwpXpxpRCpU
V0Jq6q66qLr87riHIjJJq6|47 12 19 2T-jRgngThzh
V0Jq6q66qLr87riijEJqW|43 12 13 5JnX46-j54vg|34 12 20 3LphEUnX8Gwn|31 12 18 EMvg5EphRgng
V0Jq6q66qLr87sH5Hq66qJq6|55 14 22 2cqi3Bzq42y-
V0Jq6q66qLr87sHI4q6Jq6q6|37 15 21 RXph2TiaTcme
V0Jq6q66qLr87sHIqEJq6J|51 14 18 2Kme3B-j42nX
V0Jq6q66qLr87sHijgWj|29 13 20 2K-jRgngSaj-
V0Jq6q66qLr87sV54q666rJ|56 13 23 EUtlFVvgRgng
V0Jq6q66qLr87sVHqJ3r66|70 13 15 2Ty-3Bvg42gR
V0Jq6q66qLrKq8VqH5Hq666q6q6|23 15 23 IZjZSZgv8Ozq
V0Jq6q66qLrKq8r4554q666q6q6|25 11 20 2TiaTcmeXGnX|-10 11 18 EMmeXRgW3Cxo|-14 11 15 XRwp5Cme46zq
V0Jq6q66qLrKsII4j6Jq6q6|55 11 19 SajZISxoDTof|2 11 20 5JpZ46zq54y-|-12 11 17 3LpZ5Jzq2Ty-
V0Jq6q66r88q7sVg5W6jW|288 15 21 Laxh2Thj3Bqi
V0Jq6q66r8qK8si4qH6q6q6|49 14 24 Sjpj5JoY2Kwp
V0Jq6q66r8qKt54qJ6q6q6|48 15 18 5JoY2KxoLawp
V0Jq6q68J6Yr7X7V57Vq5Gj66WW|19 14 20 CTktTdvgRYzY
V0Jq6q68Jlr7Xi57qiGj66qJ|5 12 23 FVtdCTktTdvg
V0Jq6q68qLqTK5siqW6r6|19 12 15 8GPqIS-jSjqj
V0Jq6q68qLr7qi7qIIGj66qJ|79 13 19 FVtlCTkt5JtJ
V0Jq6q68qLrKqiqVHq663r66|18 15 21 CMwi5Cvg46gR
V0Jq6q68r8qKqV57iijJ46rJ|69 12 18 AIxWFVYRCRvg|29 12 14 FVvgAIYRIRzP|26 12 14 2Txf01vgAIzq
V0Jq6q6qYYqIsUqjqW|26 12 16 LR-jCSqi8GpZ
V0Jq6q6qYYqIsUrJq6|27 12 18 LRzPRgpg3xyx|-25 12 21 IX-jLRmeRgng|-62 12 27 IZ-j2czqcjqj
V0Jq6q6qYYqKqir54qJ6rJ|-18 12 15 2czqCKy-5CoY
V0Jq6q6qYYqKqirH5q6Wqj|9 13 17 2TzsCKy-FNoY
V0Jq6q6qYYqKqirVq6TqW|40 16 26 CSZSIS-jSjqj
V0Jq6q6qYYs57qi54q666rJ|43 12 14 CSiZSZzq5Qtl|21 12 22 ZiwiLcip2Tvg|14 12 22 2TiZIZjZ3Zvg
V0Jq6q6qYYs57qiH5j6Wqj|69 16 21 CSzs5Qy-46wU
V0Jq6q86r8qIqer5qJ66qW|20 12 21 5QZh46-jBHvg
V0Jq6q86r8qK7q5qVij3WqJ|106 12 16 8OXO5JoYRZiZ|76 12 23 5JoYRYzY46vg|75 12 19 AIoY5JYRIRzq
V0Jq6q86r8qKqV5qUqj66q6|16 14 17 5XxqXCqoRYzY
V0Jq6q86r8qKqV5rHq666rJ|8 11 17 5Xwp8OYR46zq|1 11 20 AIvg5Xzh46y-|-2 11 17 8Ome5CzhRYhY
V0Jq6qJ66lY7qK5r5hUqWJWq6|-37 10 21 BRpZLctlcryr|-43 10 25 LcpZBRwU5CUC|-74 10 20 5QcULVpZQZ
V0Jq6qJ6JYYqX557rUrJJW|-70 13 19 L6zlBRpZSZgP
V0Jq6qJ6q8K8qiqIrHqJ6rJ|-122 12 25 KTZRI1zY5Xog|-126 12 22 BRzPKTy-5Czy|-169 12 21 5CTKBRzh46y-
V0Jq6qJ6q8YqUqG57sW6r66|-16 10 16 BRYP2BoYISZS|-43 10 20 3CwbCXvgISZS|-98 10 22 5XogBRYPXJSI
V0Jq6qJ6q8YqUqV7sW3r66|-8 14 24 BRqP2BoY5JSB
V0Jq6qJ6q8YqX5r5hrJJW|-43 15 19 EM-jLcpZBRwU
V0Jq6qJ6q8YqX7q55qUIqJ66q6|14 14 19 5X-qSZiZ3Csk
V0Jq6qJ6q8YqX7q5qh5Vj6WW|-3 12 15 5XwpBJzs46-j
V0Jq6qJ6q8YqX7q5qhijgWj|-11 12 14 EMuv5EnX46XP|-11 12 21 8OmeEMph5EwU|-11 12 17 BJphEMgR5EwU
V0Jq6qJ6q8YqX7q5r5Vj6TqW|-5 14 23 5Xwp46pXIXxp
V0Jq6qJqLYgXqiqHrJq6j|51 14 27 IZ-jZPgPLaxq
V0Jq6qJqLYqVsIqj6|29 13 14 IS-j3CjSCSxZ
V0Jq6qJqLYqXGq5qVqj6qW|28 15 21 BR-jFNUL3LZS
V0Jq6qJqLYqXqIIqHqjJq6|34 15 21 5QzqBJph8O-j
V0Jq6qJqLYqXqIIqVqW66|30 13 21 5QzqBJ-j46vg|24 13 22 8Ovg5Qzq46-j|23 13 25 FN-j5QzqBJvg
V0Jq6qJqLYqXqIqIijJJ|31 15 19 BRYRLRxo5J-j
V0Jq6qJqLYqXqIqhijjW|45 12 17 BRYRLRzs2K-j|18 12 16 5Xzs46phBRYR|3 12 18 5Qzs46phFNqi
V0Jq6qJqLYqXqIr5Hq66rW|35 13 22 BRYRLRme2cqi
V0Jq6qJqLYqXqi5q4rJ6j|141 13 21 BRbSLa-jaUpZ
V0Jq6qJqLYqXqiqHiqJJW|89 15 20 BRaRLRzs2K-j
V0Jq6qJqLYrRs4qJqjW|74 13 15 BRog5QwUFNUL
V0Jq6qJqLYs547qiqJJrJ|75 11 16 IZiZBRph2czq|61 11 16 ISrbSIvgIZiZ|35 11 21 FVph5XwpXpxp
V0Jq6qJqLYuEHqJqjW|76 13 18 BRskIXhx2TjZ
V0Jq6qJqLrKqhr4qWq6q6|-253 13 16 BRakSaj-5Jph
V0Jq6qJqLrKtHqJq6|-387 14 23 5QzP46ogQHpZ|-432 14 17 BRzPFVtd2cPI|-442 14 22 EM-jFVtdBRpZ
V0Jq6qJr8qYsIUq66rW|25 13 15 3CjSCSxZSVZb|23 13 20 Sjqj5Qzh3Cxq|18 13 19 BJqaSjxjEMzY
V0Jq6qLJlkqKqIqhijgWj|5 12 14 5Eph46uv8Onf|0 12 19 BJph5E-jFNy-|-17 12 19 01qi5E-qBJy-
V0Jq6qLqLrKqIqIijJJ|36 14 23 EMph5EzqBRYR
V0Jq6rLq8s55sW6|-18 13 14 CKmeAQZRKRYR|-37 13 25 EMvgBJ-j5Eqa|-38 13 16 BJ-jEMvg5Eqa
V0Jq6rlYqIuj|-10 12 15 ISqaCK-jSjxj|-17 12 21 I1oYCKmeKRYR|-47 12 17 IOqaCKvg5Xwp
V0Jq6rlYs3Isjr6|172 15 18 La-jBRYPCKy-
V0Jq6rlYs55sW6|-12 11 17 CSZR5XwpXpxp|-14 11 20 BRvg2TqiCKme|-20 11 16 CKqiEMzq5E-j
V0Jq6rlYs5qhqjqW|28 14 21 CSskBRYRLRzs
V0Jq6rlYsIrHqJrW|-13 11 16 BRqi2ToYCKme|-20 11 14 CKmeBRvp9HoY|-49 11 19 EMoY5EvgBJZR
V0Jq6rlYsVqHrJq6|26 13 15 BRaRLRzYRgng
V0Jq6rlYu4Urjq6|9 13 14 BRpZCKwUFNUL
V0JqW6666kKKqK7qVqVV4j6Jr66|26 11 25 5JwnDLvg6Cne|8 11 18 KSjS3UrbUsxj|5 11 17 6CweCMpZ3Oxp
V0JqW666JXKXq77qV5r54q666r66|9 14 23 QZjZRYrb6NxW
V0JqW666JXKXqKqV4r5qJ66r66|30 13 26 RYxWCSZj3HWo
V0JqW666JXKXqKqV5rHq666r66|25 10 16 CKYQEUvg6CgW|1 10 16 GOy-CKzy6Cvg|0 10 15 4Dy-CKnfGOwe
V0JqW666q7Kqk7qVrI4q6Jr66|16 13 25 CKnf5JwnDLvg
V0JqW6J6kKr7qV57qHIqJ66q6j|101 13 19 3UxW2ByzGOWf
V0JqW6J6kKr7qV57qiqJ64r66|64 14 21 3UYR5Jxo6Coa
V0JqW6J6qKqKXqV57qHIqJ64q6j6|37 13 22 6LxW2BwpFVrj
V0JqWJ6JXGXq77qir54qJ6r66|15 13 19 9IoYQZiZCKYQ
V0JqWJ6q7Gqk7t54qWr66|12 13 18 9Iy-DLpZQZiZ
V0JqWW6kGr7qi7qiqW4r66|65 14 22 9IoY3UxoUs_-
V0JqWW6kLqTIqi7qiqJ66r6|122 14 17 GPRI3U-qUs_-
V0JqWW6kLr7q3I57qiqJ66r6|53 13 21 2BvgIXWB3BgR
V0JqWW6qIqXrI7qiqJ66r6|117 13 19 3UI929xq6Lrb
V0JqWWqYqKXqiqIqjHqJ|83 13 24 IZwnZIqi6L-j
V0JqWqkLt55sW6|-42 12 20 CSZRIC-j6LjS|-43 12 21 BRaS2TogDLrb|-59 12 17 BJZRI1-jEMoY
V0Jqj666qKr77tIq6TqW6|28 17 24 6LoY01y-5Cvg
V0Jqj66qXqkqi7qiVj6WqW|53 11 15 CSqa5JxVFNVq|43 11 20 6L-jCSqaZiwi|32 11 18 3OxpOAqaZipi
V0JqjJq7Xsi5sW6r6|-59 13 18 6LvgCKxh01nf
V0JqjWq78rIqisW6|-31 13 25 ISvg29-j3LgR
V0Jqjqk8t55sW6|-74 13 16 CKog29-jICvp
V0Jqjr8qVv6|-140 13 22 I1vg8Gqa29-j|-177 13 20 IZqiZT-j29vg|-177 13 24 IOnXO9qiCKwn
V0Jr6666q8XqXqI7qiH5j66GqW6|24 12 16 5Jy-6Cvp46pa
V0Jr6666q8rK7q57qiH5j66GqW6|89 12 18 5XjpXJxVEMVq
V0Jr666WYq7X7sHIVj6TqW6|73 13 20 5Cvg6Lwb46uw|73 13 25 6Lvg5CwbRZga|43 13 20 2Ky-3BhZQYfQ
V0Jr666WYq7q7qI7qiH5j66GqW6|95 12 21 6Ly-5JYQJQzy|89 12 21 5Jy-6LnXIXzy|69 12 18 2Ky-5Jve6LnX
V0Jr666qGqkKqI7qiVj6WqW|42 13 34 9Iqa5Jvp6Ctd|-780 13 12 4CIs3Oyz|-787 13 13 2BI9019j6Ljs
V0Jr666qHr77tIq6Wqj|37 15 25 9Izs6LoY01y-
V0Jr666qLKq377qVrI4q6Jr66|14 13 17 6LpZ2By-8GPI
V0Jr666qLKq377sIV4jWr66|29 13 14 6CjS3AwnDLSI
V0Jr666qLKqK7qiIq5IqJ666|44 13 19 DT-j6Lzq5Jy-
V0Jr666qLKqK7qiqVI4q666rJ|28 15 30 6Lvp5JZQJQnX
V0Jr666qLKqK7qiqVU5j6Wqj|32 13 18 6Lzs5Jy-46vp
V0Jr666qLqT777s5Vq3WqJW|49 10 23 5Jrb3dskdNPI|46 10 13 3Uxj6CtdULdV|42 10 14 DLvgFVia8GPI
V0Jr666qLqVXqI7rHW66rj|-7 14 25 IXph6LskSaha
V0Jr666qLqk75sIIqJ66|41 15 19 ISzP2BxRBPRS
V0Jr666qLqk77qIr5Vj6TqW|55 14 27 RZsI9Iqa5Jvp
V0Jr666qLqk77qiqVHqH6q6q6|71 16 20 6Lsk5Czs2Ky-
V0Jr666qLqk77r5iVq3W6q6|125 13 19 SbibRZ-j5Jsk
V0Jr666qLqk77sVH5q4WWq6|73 15 20 5Cqa6Lzs2Ky-|73 15 23 6Lzs5Cy-3Anf|71 15 25 2Kqa6Lzs5Cy-
V0Jr666qLqk7qiqUUq66qJq6|25 14 25 6LwUQZjZ3HUL
V0Jr666qLqk7qir54q666rJ|27 12 13 QYzq6Lnf9PfY
V0Jr666qLqk7qirH5j6Wqj|34 12 21 3Hqi6LZQ5Qzs
V0Jr666qLqk7sHIVj6Wqj|67 13 21 FNzs6Lwb5Cy-
V0Jr666qLrKeI7q3q45J66jj6W|82 12 17 5eveZhePhqzq|77 12 16 2Be545We3CeC|46 12 19 5Jzs6CeJ3Jve
V0Jr666qLrKqI7q3VH5J666Wjj|75 13 23 6Le545zsEMxf|70 13 23 5eve6Lzs46y-|68 13 17 8OxW5eve2Bzs
V0Jr666qLrKqI7qiH5j66Jqj|75 16 17 FNzs6Ly-2Kvp
V0Jr666qLrKsHqjqW|-24 14 26 6Lqi2TzP5Qph
V0Jr666qLrKsVqW6|-24 14 24 6Lvg5Xqa3Z-j
V0Jr666qLrKsiqJJ|-21 13 15 6Lvg5QzY3C-q
V0Jr666s3778sIIqJ66r6|66 12 19 2BxRBPRS6Cve
V0Jr666s5Xq857qiHW666rW|11 11 30 8Osk5Jzs6Lvp|4 11 13 6Lsk5Jzs46|0 11 13 5Jsk6Lzs8Oy-
V0Jr66Jq8Xg77qir54qJ6r66|1 13 20 8GPqCSoYQZiZ
V0Jr66Jq8Xq77siH5q6TqW6|48 12 15 CSy-2KoY6Cvg
V0Jr66Wlkri7qiH5j66Jqj|47 13 17 5Ezs6Ly-8Ozy
V0Jr66qTqkqi7rVjjqW|60 13 17 9IphCS-j5Jqa
V0Jr66qYqi7sUr6qJ|74 12 21 RZgaDTapCSog
V0Jr66qYqi7sVqj6|20 12 23 CKnX8OXPISxZ
V0Jr66qYqk5tHq6rj|0 14 12 3RvgRJgaJR|-283 14 31 IZjZQZxW2BWZ|-304 14 22 I1xW2BWf9Pqa
V0Jr66qYqk7qV5r5qJ66|34 15 21 QZiZ6LvgEM-j
V0Jr66qYqk7qVrI4q6JrJ|79 14 21 RZphCSsk6Lzs
V0Jr66qYqk7qVrijgqW|61 15 27 RZsI9IphCSqa
V0Jr66qYqk7qi5qHr66q6|49 14 23 QZaRZgRI3xyx
V0Jr66qYqk7qi5qIqj66|46 12 14 RaZRISxWSBvp
V0Jr66qYqk7qiGqVqW6qJ|42 12 17 6L-jLVzPQZjZ
V0Jr66qYqk7qiq5ijW6|32 13 19 QZiZ2T-jCKoY
V0Jr66qYqk7qiqIVq6J6|54 15 18 6L-jQZiZ2czq
V0Jr66qYqk7qiqUIqW6q6|50 14 18 6LzP3HPIHImW
V0Jr66qYqk7qiqVIqJ66|77 13 26 CSzP5J
V0Jr66qYqk7qiqVUq66rW|22 16 30 6Lqi2ctlcjxj
V0Jr66qYqk7qir5qW3r6|35 16 22 QZiZ2T-jCKy-
V0Jr66qYqk7qirH5q6Wqj|36 16 24 QZjZCSZI9IoY
V0Jr66qYqk7r5q5qgWqJ|118 13 27 Ravg6LzP2BPI
V0Jr66qYqk7r5qVHqJ6rJ|52 14 16 6LaRLRskCSvg
V0Jr66qYqk7rGqIHqJqWj|87 13 19 DLqaCSbp2Kzq
V0Jr66qYqk7rIqIHqJJr6|65 12 18 6LskEMzs5Ey-
V0Jr66qYqk7rIqV4qW6r6|49 11 16 CKog5JpZ6Nzh|47 11 16 8Gzq2Ty-CKph|43 11 14 6NogCKpZ5J
V0Jr66qYqk7rIr54qJ6qj|122 12 21 FVphVdlrCSoY
V0Jr66qYqk7rVr5qT6qJ|162 12 20 FVcUCSph6Cqa|160 12 22 CSph6Cvg2K-j|142 12 20 CKph6CwbKSbk
V0Jr66qYqk7sIVq3WqJ|65 13 15 CSzP5JrbDLbS
V0Jr66qYqk7sIhgr6j|61 11 19 3ApZ6LqiQZjZ|55 11 16 RZqi8GskCSph|38 11 15 6Lqi8GpZQZjZ
V0Jr66qYqk7sV5Hq66rW|76 16 17 CSqa6LwURZvp
V0Jr66qYqk7siH5q6Wqj|55 13 21 6LzsCSy-5Cqa
V0Jr66qYqk7siHqHqJq6|78 13 23 CSsk6Lzs5Cqa
V0Jr66qYqk7siVq6TqW|52 14 21 CSqaRasa3Aas
V0Jr66qYqkqi7qi54q666rJ|81 13 23 CSskFNzs5Jy-|79 13 22 6LskCSzsFNy-|79 13 15 FNskCSzs5Jy-
V0Jr66qYqkqi7qiH5j6Wqj|88 13 27 6LzsFNy-CSqi|87 13 16 FNqiCSzs5Jy-|86 13 21 CSzsFNqi5JiZ
V0Jr66qYqkqi7r545jJJqj|90 12 21 6LiZQZphFNzs|84 12 21 CSphFNzs5Jy-|60 12 19 FNzsCSy-6LiZ
V0Jr66qYr5qkr5qJ66|49 13 21 3OwpORiZRZ-j
V0Jr66qYr7qV5sW66|35 14 34 6LvgEM-j5Ewi
V0Jr66qYr7qhrVq6Wqj|33 19 32 CSZI9IoY01zs
V0Jr66qYr7qiqUqj6qJ|31 13 22 CSqiSa-q2Kqb
V0Jr66qYr7qirHq66rW|22 17 17 2TqiCKzhTMvg
V0Jr66qYsV57rHW66rj|29 13 22 IXqiZiriCKpZ
V0Jr66qYsi7q3VHW666qWj|74 14 25 CSsk5eve6Lzs
V0Jr66qYsi7q3q45J66jjj|64 13 22 CSxW2Be545We
V0Jr66qYsi7qiHq666rJ|97 14 23 CSsk5JzsFNme
V0Jr66qYsi7rH5jJJqj|170 15 20 ZhvgCSzsDTnX
V0Jr66uL57r54W66JrJ|31 13 15 Ziri6LweXIzq|13 13 24 CSjS6CzqCISI|7 13 17 XIiZIZwnZjxj
V0Jr6JqLKqKrIqH5qj6q6|46 12 16 BRaRKRsk6Lzs
V0Jr6JqLqkIt4qjr6|-13 13 24 BRqiEUzPUcj-
V0Jr6JqLqkKqIqh5qW6qJ|-17 13 27 6CgR9Psk01zs
V0Jr6JqLqkKqIqhijjW|-11 12 16 6LzsFNphBJqa
V0Jr6JqLqkKqIrI4q6JrJ|44 12 14 Saj-BRYR3Rvg
V0Jr6JqLqkKqVr54qJ6rJ|32 12 21 SaZRajRI9Ixj
V0Jr6JqLqkKsHI4qWq6q6|60 12 16 BRpZQZiZSajS
V0Jr6JqLqkqiKqiqJJ|48 12 18 6Lphah-jBRzh|43 12 20 BRYR3RvgRTph|22 12 17 IXphBRYRahzh
V0Jr6JqLt4sW6rW|7 10 17 6Lvg5Xsk3OZf|6 10 15 BRvg5QZf|1 10 19 5QZfQHvg6Lqa
V0Jr6jlkT7rIr4qWr66|6 14 17 5Ey-CSPYBJph
V0Jr6jlkkqgIr4qWr66|24 12 23 5Ey-CKYP6Cog
V0Jr6jlkkqi5rHq66rW|36 15 22 QZjZ5EZI9Ivg
V0Jr6jlkkqiqhUq6qWq6|27 17 20 5Eqi6LpZQZiZ
V0Jr6jlkkqiqhijjW|18 13 21 6Lzs5Eph46wb
V0Jr6jlkkr55r4qJ6rJ|24 15 22 QZjZ5EZf6Lvg
V0Jr6jlkkrIqH5qj6q6|39 15 19 6LzqBRaRLRqj
V0Jr6jlkkrIqHUqWq6q6|29 14 19 5EzPIZy-CKjZ
V0Jr6jlkkrIqHiqJJW|21 13 17 5EzsCKph6Ctd
V0Jr6jlkkrIqI5qW66|45 13 20 BRrbCSbSIS-j
V0Jr6jlkkrIqIUq6JrJ|17 13 23 BRaR3Rzq6LpZ
V0Jr6jlkkrIr45qJJqj|39 16 17 5EvgCSzs6Cph
V0Jr6jlkktU5qgqW6|23 15 23 5EoYCKqi6CpZ
V0Jr6jlks45sW6rJ|20 13 24 5EZf6Lvg8Gwi
V0Jr6jlks4rVq6Wqj|48 15 17 5EZI9Izs01y-
V0Jr6qLrKrIr4qWrJ|-56 12 14 BJzP2BPG9Gph|-71 12 14 EMpZ5EogQZgZ|-80 12 18 CKvg5Cme6LaS
V0Jr6qlqT7rIsjr6|20 14 21 IZmW8GPqBRph
V0Jr6qlqkqiqhqjqW|27 17 27 6L-jBRYRLRxf
V0Jr6qlqkqirUq6rj|24 14 21 6LqiEMpZQZiZ
V0Jr6qlqkqirijj|24 13 16 CKzsBR-jRZy-|16 13 17 6LzsEMvg5Eph|14 13 18 EMzs5E-jCKqi
V0Jr6qlqkr5r5qW6|18 14 18 BR-j6LoYQZYR
V0Jr6qlqkr5rHqJrW|30 15 29 QZjZCSZPBRxR
V0Jr6qlqkrI5sW6|42 11 19 CK-jBRph6Nsk|41 11 13 CSphSbwb6Czq|40 11 18 EM-j5EogBRaS
V0Jr6qlqkrIqHrJq6|30 15 17 EMzPIZ-j5Ey-
V0Jr6qlqkrIqVqj6|34 15 18 6LrbFVzqBRaS
V0Jr6qlqkrVqhqjr6|41 13 17 BRqiEMzP2BPI
V0Jr6qlqkshUrjq6|48 17 20 BRpZ6Lqi8Gzq
V0Jr6qlqktI4qWrJ|25 13 27 BRpZ6LzP2cy-
V0Jr6qlqktU5qjqj|48 13 16 CSqa6LzsBRaR
V0Jr6qlqktiqgqW|48 13 19 BRoYRZsI9Iph
V0Jr6qlsEtWqj|77 12 16 6LoYCSqiBRYR
V0Jr6qlt4sjrW|43 14 19 6LZI9IskBRzs
V0JrJ66JYr775KqVh5qj6JW|95 11 18 6CwpVcxc2Tck|82 11 22 Vcxc6CwU2Tck|77 11 26 3Jwp6CgPJ3td
V0JrJ66YrV77s4Uq6qWq6|-163 12 17 SajS6LpZahqh|-175 12 22 5JpZSZjZ6Lsk|-237 12 27 GXqaTajS8GpZ
V0JrJ66q8VqKtHqJrW|-63 14 21 6Lsk2czs3Bog
V0JrJ66q8XqK5r3qhqJqWj|-49 13 24 EUbkUcjZISqa
V0JrJ66q8XqK5r5qhqJJr6|12 11 19 2cvg5XmeXgng|-1 11 18 LSbS2cwb6Cqi|-15 11 12 8Gvp6Npf5CSL
V0JrJ66q8XqK5si4qJ6rJ|26 13 18 LSzP8GPI9Iia
V0JrJ66q8r577sIVj6W|13 13 20 3R-jSavg5Xha|-17 13 25 5Xwp3R-jXpxp|-140 13 20 IZzs6Lvg5Xwp
V0JrJ66q8r74qV7sW3r66|-9 12 23 ISZS5Qy-6Cvg
V0JrJ66q8r775ErUrJq6J|-55 13 21 4Cnf8OweIXyw
V0JrJ66q8r775r5hrJJW|88 12 13 FVphVcxc6CwU
V0JrJ66q8r777qVqVHqH6q6q6|92 13 21 6LaR3Rog2KhZ
V0JrJ66q8r777sIH5q6TqW6|60 14 23 6Ly-5Jvg46wU
V0JrJ66q8r7Kq557qiqJ46rJ|29 12 17 6Lme8GYRLRzY
V0JrJ66q8rXq757qHIqJ46q6q6|-19 12 18 6LzY5Jme2BnX
V0JrJ6J6Yr7X7V57qiGj66qJ|229 13 24 VdkSDLYRIXRJ
V0JrJ6Jl7XqKqIqhijgWj|0 13 17 6Cph8Oqi5E-q
V0JrJ6Jlr7Xq57qIIGj66qJ|-11 13 20 6CgYFVtdCTvg
V0JrJ6WqYq7krVg5W6jW|39 17 26 6LvpVdkt5JtJ
V0JrJ6WqYq7krVgj4qJ6|265 16 29 VdkbMbxW2BWb
V0JrJ6lrV7sHqjqW|-144 12 18 DT-jSajS6LpZ
V0JrJ6qL5xJ|66 11 15 6L-j5JvgLcqi|66 11 15 5J-j6LqiLcpZ|38 11 26 2c-jcjqj5Jxq
V0JrJ6qL7r5sHr6qJ|-8 12 18 JSx3I3qa5Q-j|-27 12 22 2KSJ5Jqa3L-j|-47 12 18 2BSJ5J-j6LwU
V0JrJ6qL7r5sIqj6|11 14 19 IS-j6LskSjqj
V0JrJ6qL7r5t4qJrW|-9 13 15 JSx343vgDLwi
V0JrJ6qL7r7qIqhIqJJq6|-5 12 15 6LpZSZiZJRYQ|-11 12 24 EM-j5EpZSZiZ|-24 12 21 5CpZSZiZ6L-j
V0JrJ6qL7r7qIqhijjW|1 13 18 EMzs6Cqi5E-q
V0JrJ6qLKq3Kqi5sW6r6|122 13 22 RaoY2BvgDT-q
V0JrJ6qLqTKqi7qiqW4r66|58 13 16 8GPI9IoYFVwp
V0JrJ6qLr47qisjq6|-52 13 20 DTzP6LPI9IRL|-86 13 22 6LRLELphLTog|-100 13 17 5QogDTph6LRL
V0JrJ6qLr57sVqW6|13 13 22 3RvgRBsk9Hzl
V0JrJ6qLr57tIjj|46 12 18 3R-j2KphRBzs|-127 12 19 IC-j3RvgROzs|-133 12 24 IXqaAIme3Ovg
V0JrJ6qLr75qIsj6|4 13 15 5XwpRYqi3C-j
V0JrJ6qLr75qisW6|-16 13 21 Rax343vgISwb
V0JrJ6qLr75r3sJqW|7 12 14 EUbw3C-jUcjZ
V0JrJ6qLr75r5sJJ|-3 12 13 DL-j2cvgRZga
V0JrJ6qLr75sHr6qJ|21 13 14 RZgvISqi5QiZ
V0JrJ6qLr75siqW6|46 15 17 ISvp5J-jSjpj
V0JrJ6qLr75t4qJrW|-52 12 14 2csk3Bzs42vp
V0JrJ6qLr75t4qjr6|14 13 27 2cskDLpZLSjS
V0JrJ6qLr77iVr5jW6|91 12 23 6LzPSanfFVtl|89 12 14 5JZSISvp6L-j|66 12 18 2TzPSa-q6Lnf
V0JrJ6qLr77q5IqVqW66|97 12 13 Saqi8GmW5Jwe
V0JrJ6qLr77qI5r5qJ66|137 14 22 SZiZ5XvgRY-j
V0JrJ6qLr77qIrijgqW|81 13 22 RZph6L-j5Qme
V0JrJ6qLr77qV5qHr66q6|91 13 31 RaZRIZ-qZqzq
V0JrJ6qLr77qVq5HqJWqJ|112 12 26 SZgP5Q-jQHPZ
V0JrJ6qLr77qVq5ijW6|66 12 18 6L-jSajpICoY
V0JrJ6qLr77qVqUIqW6q6|83 12 13 Sarj6L-l2lsl
V0JrJ6qLr77qVqUUqJqJq6|103 13 16 Saj-FVtdICwU
V0JrJ6qLr77qVqUiq6WW|193 15 31 SZgP5XwpXQog
V0JrJ6qLr77qVqVUq66rW|91 14 15 Sajp5JgYaipj
V0JrJ6qLr77qVqVij6W|90 12 14 SarjDT-l6LwU
V0JrJ6qLr77qVr54qJ6rJ|32 16 18 SajpDToY6Lvg
V0JrJ6qLr77qVrVq6TqW|68 12 18 SZ-j5QogZgvg
V0JrJ6qLr77qi5q4rJ6j|178 13 23 SbzPRaPI9Iga
V0JrJ6qLr77qiqHUqWq6q6|134 13 22 RagaDTagSaj-
V0JrJ6qLr77qiqVHqJ6rJ|43 14 17 6Lvp5Qzq46y-
V0JrJ6qLr77r5r54qJ6qj|198 12 17 2lzlSbpZ5Jxh
V0JrJ6qLr77s5q5Wq3qW|118 12 16 FVtd5QweQeve
V0JrJ6qLr77sHI4qWq6q6|72 10 11 8Gme6CphEMzq|59 10 14 SajZISph6Lha|58 10 15 6LzP5JpZ46PI
V0JrJ6qLr77sI5Hq66rW|96 12 14 DTsk6Lzs5J
V0JrJ6qLr77sI5Vj6W|67 14 19 FN-j6Lzs8Oy-
V0JrJ6qLr77sIijgqW|69 12 20 5CpZSarjDT-l
V0JrJ6qLr77sIqhqW|93 15 21 5JskFNzs6Lph
V0JrJ6qLr77sVHqHqJq6|80 14 21 DTqa6LaR3RhZ
V0JrJ6qLr77sVVq6TqW|72 15 17 2Kog3BnX5J-j
V0JrJ6qLr7q1isW6qW|140 12 16 6LaR3R-j2BWf
V0JrJ6qLr7q1q3sJqW6|76 11 17 6LogLa-j5Qqi|71 11 17 EUbk6Lvg5Xyw|64 11 22 2BqiEUbk5Evg
V0JrJ6qLr7q1rIqj6qj|83 13 14 2B-jFNtl6Lwb
V0JrJ6qLr7qi73q5IqJ66qJ|26 13 19 FVtd5JbJ3JgY
V0JrJ6qLr7qi7qHI5qJ66j|92 11 19 6LjaLagaRaog|66 11 23 5Xwp6LzP46PI|53 11 20 2TzP6LjaLa-j
V0JrJ6qLr7qi7qIgj6qW|120 14 21 FVtdai-l6Lxh
V0JrJ6qLr7qi7qiqU6rJ|35 13 20 DToY6Lzq2Kvg
V0JrJ6qLr7qirHqJ6rJ|9 13 17 5JoYRYzY6Ly-
V0JrJ6qLr7sV1qW6qj|72 13 20 EMwb6L-j8Gvp
V0JrJ6qLr7seHqJqjW|65 15 19 6Log8GskFNzs
V0JrJ6qLr7tHqJrW|69 12 20 6Lsk5Czs46wU
V0JrJ6qLrIqXsj|20 11 14 ISog5QgZ3ZxZ|12 11 17 3Rqi5XogZgng|11 11 18 5Q-j6Cvp2Kpf
V0JrJ6qLrKqI7qi54q666rJ|77 11 15 Ziri6N|67 11 15 8OiZSZzq|66 11 16 FNzqEUiZSZy-
V0JrJ6qLrKqI7qiH5j6Wqj|97 15 23 6Lzs5Qy-46ve
V0JrJ6qLrKqI7qiVj6TqW|77 12 23 8O-j6Ly-5Qqi|74 12 18 5Q-j6Ly-46wU|73 12 20 6L-j5Qme8OwU
V0JrJ6rLq7sVgj6qW|38 17 26 FVtl6LqiLakt
V0JrJ6sX8sIUq66rW|16 14 20 Sjqj5QzqAIy-
V0JrJ6sX8sIqj4qJ|46 13 21 6L-jSMqi5JgY
V0JrJ6sX8siqU6q6|47 13 18 6L-jSjpjAIme
V0JrJ6sXsVVq666rJ|18 12 17 5Qzq6Cy-46zy
V0JrJJq8XqKqir54qJ6rJ|-52 11 12 CSoYSZjZ5Xwp|-71 11 20 2coYCSxf6Cvg|-80 11 18 2TjdTKoYRYvg
V0JrJWl7Xq5tHqJrW|-47 12 21 I1oY1Bvg5EjZ|-60 12 19 ISjSJSqaCKvg|-86 12 19 IXqa6LogXGzG
V0JrJWl7Xri5qUqj6qJ|-34 11 17 5E-jCSZRIZjZ|-47 11 23 DTZRISqa5Ezq|-54 11 15 6L-j5EZRI1tl
V0JrJWlkq7qi5qHr66q6|19 15 24 RaZRISxZ5EZa
V0JrJWlkq7qiGq4r6qJ6|-5 10 16 6Lqi5EzPLVbU|-8 10 17 CSbSISZSAI-j|-12 10 18 5E-j2cqiCSZS
V0JrJq3Xt5sjr6|-49 13 23 9GpZ29xq6Lvg
V0JrJq8Xsi5sW6|-62 12 19 6LvgCK-j5Cme|-67 12 15 CKvg6Lme5Czh|-80 12 19 AI-jEMzh5Ey-
V0JrJq8rXqir5qW6|-23 12 17 CKoY6L-j5CYR|-31 12 18 6LoYAIwpCK-j|-33 12 21 AQoY6L-jCKYR
V0JrJq8rXt54qWrJ|-30 12 13 6LpZAIwpGAoY|-39 12 15 AQpZCKoY6LYR|-39 12 20 CKpZ6LoYAQYR
V0JrJqY7sV5sW6|-38 12 14 EMvg5E-j2cZR|-51 12 20 6LvgEM-j5EZR|-52 12 18 DTvgEMsk5E-j
V0JrJqY7sVqhqjqW|-9 15 24 CSqiEM-j5Ezq
V0JrJqY7si5sW6|-31 12 20 EM-j6LZRI1vg|-35 12 20 6LvgEMzq5E-j|-36 12 23 CSZRICoYEMzh
V0JrJqY7sirHqJrW|-35 15 20 EMZRI1vg5Eqa
V0JrJqYr5uW|16 13 18 3R-jCSvgRJsk
V0JrJqYr5v6|16 13 14 3RvgRK-qIZph
V0JrJqYr7Tq5sjqW|79 12 17 DLUwCSqi2Kog
V0JrJqYr7qV5sW6|0 13 19 CSZSRYx343rb
V0JrJqYr7qVrUq6rj|79 12 20 RZskCSph6Lzs
V0JrJqYr7qi5sW6|110 13 14 RazP2Bvg6L-q
V0JrJqYr7qiGsJqW|23 12 21 DLqiCSbkFVtd
V0JrJqYr7qiIsJJ|29 13 25 2ctlcTqiCK-j
V0JrJqYr7qiirjj|89 13 18 CSZSIS-jScwU
V0JrJqYr7qir5qW6|35 14 26 CS-jSajpDToY
V0JrJqYr7qirHqJrW|4 16 22 2Twb6LqiCKog
V0JrJqYr7qirVq6W|33 13 19 CSZSISzs6L-j|20 13 23 FV-jVdwbdkbk|11 13 19 2T-jCKzs6Ly-
V0JrJqYr7r5r4qWrJ|241 15 33 RajU2Tphahzh
V0JrJqYr7rIqhqjr6|42 12 20 2cpZcjqjCKog
V0JrJqYr7siHqJrW|52 14 24 CSqa6Lvp5Qzq
V0JrJqYr7tVqgqW|73 13 19 CSog5CpZSarj
V0JrJqYsEI7rHq6r6W|124 14 25 2BphCSskDTzs
V0JrJqYsi7qiHq66rW|72 17 28 CSqiZiri6Nvg
V0JrJqYsi7qiVj6W|72 13 21 CS-j5Qzs6Lvp
V0JrJqYsi7rH5jjqj|81 15 24 CSph8Ozs5Qy-
V0JrL6qXr7qVqVij6W|15 13 18 6LzsSa-lJRy-
V0JrL6qXr7qVr54qJ6rJ|1 13 17 SajpDToY6NnX
V0JrL6sX5sIqj6|20 17 21 BS-j3JjSJSxZ
V0JrL6sX5siqW6|53 14 19 BSvp6L-jSjpj
V0JrL6sX5t4qjr6|-52 12 19 AIpZDLvg5Xwp|-52 12 19 DLpZAIwbLSZS|-118 12 26 EUtlBQpZQavg
V0JrL6sX7q5qVqj3r6|116 11 21 6L-j5Jqi46ph|107 11 19 8OXP6Lqi5JoY|62 11 18 6Nqi8OoYRZiZ
V0JrL6sX7qI5r5qJ66|24 15 24 6LYRSZxZ5QZh
V0JrL6sX7qVIqVqW66|85 14 19 SaoYAIvg6Cxf
V0JrL6sX7qVq5ijW6|26 13 21 AIoY6LYRIRvg
V0JrL6sX7qVqE5qj6qj|75 15 20 6LwU5CqiAQZS
V0JrL6sX7qVqUIqW6q6|80 16 23 6L-jSajpBHzq
V0JrL6sX7qVr54qJ6rJ|59 15 30 Sajp5JoYAIYR
V0JrL6sX7qVr5qW3r6|45 13 17 6LoYRY-jSZjZ
V0JrL6sXqV1r5qJ66qW|24 16 24 6LYR5QZhBShP
V0JrL6sXqV5sW66|10 15 24 6L-j5XwpXpvp
V0JrL6sXqi7qiqU6rJ|71 13 22 AIoY5Jvg6Cxf
V0JrLqkt5r4qWrJ|-15 13 16 CSpZ6Lvg5Czq|-21 13 20 6LvgCSpZ5Czq|-46 13 26 AQpZQZjZ6Lvg
V0JrLskqVrUq6rj|1 11 14 CKYRKRsk6Lzs|1 11 24 CSYRSajZ6Lvg|0 11 16 RYqaBQzYQhYh
V0JrLskqirHqJrW|3 12 24 6LwbAQqi3Hvg|-2 12 16 AIoYCKwU5CUC|-3 12 17 CKwbAQqi6Lzq
V0JrLskr5r4qWrJ|74 13 23 RajUCSUaDTak
V0JrW66lkqK5uRqW|76 10 12 BRTMFMph5Evg|73 10 14 5ETMFMphBRtl|67 10 14 3CTMFMvg6Lph
V0JrW6q8Iwj|-104 11 15 BR-j5JzP2KpZ|-152 11 16 3LvgLKxqIZqK|-163 11 23 BK-jKSzP5JpZ
V0JrW6q8Kr5qIsj6|-106 15 21 6L-jBRzP5Jy-
V0JrW6q8Kr5s4rJq6|-61 13 22 KTpZ5XxVEMVq
V0JrW6q8Kr5shqWrJ|-108 13 14 BRpZKTzP6Ly-
V0JrW6q8VwJ|-69 13 16 6Lwb5Qqi46-j|-135 13 21 3L-jLDjUDVwb|-207 13 17 BRLE5E-j3Cog
V0JrW6q8Vwj|28 11 13 6LskBR-j5Jzs|-33 11 21 3LvgLM-j6Lsk|-51 11 17 BRLD4D-jD4pZ
V0JrW6q8rHqV7sW6rJ|-13 15 17 6LzYBRYP2BoY
V0JrW6q8rI7qKrHqJ6rJ|-24 13 15 BJzP6CxqJSjS
V0JrW6q8rI7qVsW6|-14 15 21 Tavg5XwbBRSJ
V0JrW6q8rI7s4rWj|16 12 15 ISpZSDqaTazY|-12 12 15 BJSJ5J-j6LpZ|-56 12 14 8G-jBJpZJSZR
V0JrW6q8rI7shqJrW|-138 12 21 BJSJ5Jvg2KgP
V0JrW6q8rI7shqjr6|-24 13 18 BJSJ5JpZ6Lsk
V0JrW6q8rK1qVsjqW|152 13 20 6L-jBRTURajS
V0JrW6q8rK5Eu6qW|-43 12 16 4CpZIZwU6Lzh|-319 12 24 EMTM4CpZ6LVq
V0JrW6q8rK5s4rJq6|-31 13 32 BRxV4CpZSZwU
V0JrW6q8rK5seqWqW|130 10 11 6L-qBRvg5Cph|92 10 18 5Qph6Lwi3Csc|81 10 16 5C-qBRph6Lsc
V0JrW6q8rK7q3IqHrJq6j|1 12 19 6LaTBJgR2T-q
V0JrW6q8rK7q55r5qJ66|-4 11 16 6Lvg5X-qLarj|-9 11 16 5XwpXpxpBJvg|-15 11 18 EMvgBJzq5EZR
V0JrW6q8rK7q5qh5qW6qJ|21 14 22 6LskBRYRLRzs
V0JrW6q8rK7q5qhIqJJq6|-11 13 18 EMzqBJuv8O-l
V0JrW6q8rK7q5qhijjW|-7 12 14 6Lzs5XgRLRYR
V0JrW6q8rK7q5r5Vj6W|8 16 32 BRYR3R-jSavg
V0JrW6q8rK7q5rijgqW|-11 13 23 6Lvg5Cph46qi
V0JrW6q8rK7qI5r4qJ6rJ|-22 15 26 TajS6LzqBRqP
V0JrWJlkqIt4qjr6|-58 10 17 BJSJ3Jqi2cpZ|-68 10 17 BRpZDLsk5Ezs|-108 10 15 5EpZBJSJAJqa
V0JrWJlkqKqGIqHrJq6j|-8 14 18 5EmWIZphAI-j
V0JrWJlkqKqGIr4qWr66|4 14 17 5Ey-6Cog46pZ
V0JrWJlkqKqI5r5qJ66|-12 12 13 5Xvg6L-qSZiZ
V0JrWJlkqKqV5r4qJ6rJ|2 12 16 SZjZ6Lvg5Ezq
V0JrWJlkqKqiqHUqWq6q6|-1 16 18 5EzYIZmWAIph
V0JrWJlks45sW6rJ|23 13 13 6Lvg5EZI9IwU|14 13 18 5EZI9IzY6L|-17 13 23 BJvg6Lrj5Ewi
V0JrWJlrIGqk5rjjW|-129 13 20 5CxpISqaFNUi|-130 13 21 5XogXCUbBJSJ|-160 13 26 DLSL6LqiFNUb
V0JrWJlrIKqIsW6|-150 12 21 ISvgBJwi5Etd
V0JrWJlrIKr5rjj|-139 15 25 UcwU5CUbDLSL
V0JrWJlrIKriqj6|-59 13 27 5EveIS-jFNjS
V0JrWlriuW|-125 11 20 BR-j6CmeGQsk|-160 11 21 BJ-jGXwU3BSJ|-184 11 22 GX-jBJwU3Bme
V0JrWlrkqIqhqjqW|-2 12 15 5Xxo6L-jXgpg
V0JrWlrkqIr5qW6|-9 11 18 AI-jEMvg5Eqa|-12 11 15 6L-j5Xvp46jS|-13 11 16 EM-jAIvg5Eqa
V0JrWlrkqVqVqj6|0 12 17 SagYAIvgBRYR|-19 12 15 SZgZBRvgAIwb|-56 12 19 BJqa6LzhJRZS
V0JrWlrkqVr5qW6|-15 12 15 SaZR5JzG9GxZ|-27 12 16 SZiZBRvg6LzG|-59 12 21 BJzG9G-q6LoY
V0JrWlrkqir4qWrJ|-49 12 14 GQvg6LpZSZxZ|-86 12 20 6LjS3CpZBJSY|-110 12 23 GXjS3CpZBJSY
V0JrWltI47sJrj|24 11 14 BRYRGXvg6Lsk|12 11 20 6Lvg5Qqi|7 11 20 5Cvg6LqiAQ
V0JrWqLKsV5sW6|-20 13 14 3dzqda-jaTy-
V0JrWqLKsiqHrJq6|13 13 20 BRzP6CaRKRpZ
V0JrWqLKsir4qWrJ|2 16 25 BRaRKRpZ6Lzh
V0JrWqLqTXqisjr6|44 12 17 BRphRaPI9Iha
V0JrWqLr57uW|-31 11 18 ICqaCMwi5Xog|-32 11 15 I1me6Lvg5Cqa|-75 11 20 IZqaAIogZP-j
V0JrWqLrIuW|6 16 22 ISvg6L-jSjqj
V0JrWqLrIv6|57 13 21 ISvgBRpZSMqa
V0JrWqLrKqGIsjr6|37 14 20 6LphIOYfBRaR
V0JrWqLrKqIr5qW6|31 15 21 6Lqa5QtlIZ-j
V0JrWqLrKqIrIqJJ|32 14 27 6LmeEMph5E-j
V0JrWqLrKqIrijj|29 13 26 BRYR3R-jROvg
V0JrWqLrKqVqVqj6|25 15 18 6LwUBRqi5Czq
V0JrWqLrKqVr5qW6|28 13 22 BR-j2cZSISzq
V0JrWqLrKqVrHqJrW|23 13 21 SZjZ5QZI9Isk
V0JrWqLrKqiqHrJq6|7 15 16 EM-j5EzYBJy-
V0JrWqLrKqiqVqj6|39 14 22 BR-j6Lvp5Qzq
V0JrWqLrKsHIqjq6|77 13 18 BRpZSarj6Lja
V0JrWqLrKsHUrjq6|80 13 14 BRqi8Gzq2Kph
V0JrWqLrKsHiqjW|89 16 26 BRzs2Kph3B-j
V0JrWqLrKsVHqJrW|52 17 25 BRqa6LaRLRzq
V0JrWqLrKtIqgqW|53 13 23 BRphFN-j6Ly-
V0JrWqLt47qiqjrJ|31 12 21 IZiZ6LphBRha|28 12 21 6LphIZiZBRha|26 12 22 BRZI9Iph6Lha
V0JrWqLt4sjrW|29 12 19 5Qqi6LZI9Izh|25 12 19 6LskIZxZBRzs|23 12 14 BRwb5JbJ3Jvg
V0JrWqLt57sUrW|36 13 21 DToY6LqiBRvg
V0JrWqLt7qVUq66rW|100 13 19 Zgvg6Lqa5Xzh
V0JrWqLx6|69 14 19 BR-j6Lme2cqi
V0JrWrlkqisgr6|15 12 20 6L-jOIph|7 12 19 BRaR3R-jSavg|6 12 18 OI-j6LvgBRaR
V0JrWsLKqV5qHr66q6|-52 14 19 SZxZQKZhAIrb|-230 14 21 QKZS5XzYXgng|-330 14 19 QGZS5XzYXgng
V0JrWsLKqi5q4rJ6j|-37 12 20 Sb-j6LaSLapZ
V0JrWslqisW6|28 13 14 5Qvg6LwbBJbS
V0JrWslt4qJrW|6 13 16 SjqjBRzh6Ly-|-1 13 18 5XogSjqjXCzh|-7 13 17 BJqa6LvgAIjS
V0Jrjq8r5KuJ|-25 14 18 ISvgAI-jSjqj
V0Jrjq8rVuW|-63 12 17 6L-jBRzP2TjS
V0Jrjq8rXqI5sW6|-1 14 18 TaZRISvgAIwb
V0Jrjq8rXqIVs6W|62 15 14 BRcUCSZSISzs
V0Jrjq8rXqIsj|-1 13 18 CK-j9HoY29qi|-5 13 18 6L-jCKqi9Hme|-5 13 21 9H-jCKoY6Lqi
V0Jrjq8rXqVqVqj6|11 12 14 BJskCSzs6Lvg
V0Jrjq8tIsW6|-12 13 19 6LvgCK-j5Xzh|-31 13 19 CS-j6LzY5Qy-|-37 13 21 CK-j6LzhBJvg
V0Jrjq8tKqH5qj6q6|45 13 18 ahzh6LwUCKrb
V0Jrjq8uh3qj6q6j|38 11 23 6LwUCKrb5C-j|-16 11 21 EMtd5EdVBRwU|-20 11 21 BJxV4BhTCKVD
V0JrjsI87q5sj6|0 12 14 6LvgCKqiEMzq
V0JrjsI87qVsW6|-7 13 20 TavgAIrbSDga
V0JrjsI87qisJJ|38 13 17 SDskEMzs6Lxh
V0JrjsI87s4r6qJ|-48 12 17 6L-jSjqjAIzY|-48 12 19 AI-jSjqj6LzY|-48 12 17 SD-jAIqaTajU
V0JrjsI8qkqHr66q6|9 11 16 AIRI9Iga3Oxp|-8 11 16 6LxZSDgaAIaL|-28 11 18 CKgaKRxR3Cwi
V0Js6LsKq5rVq6W|-126 14 24 5EvgAQZRFNtd|-127 14 22 AQvg5EZRFNtd|-132 14 19 UcvgBRtl5Elc
V0Js6lks5qUr6qJ|-1 13 18 BRwb5Eqi6LzP
V0Js6lrhwj|-59 12 18 CSphFNUjBRsk|-81 12 20 5EqaBRvgFNUj|-99 12 20 BRpZDLUjCSvg
V0JsJYs7irVq6W|7 12 17 VdZRdkrkIS-j|-12 12 19 BR-j2czsCKoY|-32 12 28 6L-jBRog2cjS
V0JsYtisj|-61 14 19 BJpZ6LvgEMwi
V0JsYwIqj|13 13 19 CSphBR-j5Jqa
V0Jt8sVsj|122 13 23 IXpZBRmeXIqi
V0Jt8sisj|22 16 22 CSvg6Lqa5Qzq
V0Jt8t5sj|3 14 20 BR-j2TqiIXzP
V0Jt8tIsj|32 16 22 6LvgBRaRLR-j
V0Jt8tVsj|52 14 21 CSbSIS-jSjqj
V0Jt8v5qj|53 14 21 BRhZCSZSIS-j
V0Jt8vUt6|9 13 15 CSqa6LvgBRaR
V0Jt8viqj|35 14 18 BRpZCSZSISzs
V0Jv8Iuj|-83 12 25 QKpZBJZRKQvg|-84 12 14 BJpZQKZRKQvg|-96 12 19 AI-jBJpZQKzY
V0Jv8rIqHrJq6|-68 16 22 CSpZSZxZAIrb
V0W6Jq666qB79qkM3q5qUUq61qJ66W|17 12 16 1BqiBLmeLaga
V0W6Wo66qKK8qKMq55hE4qj6qJJW|9 12 29 TawpRYfY1Bqi|3 12 29 RYfYTarjaRYW|-37 12 18 TMdMFMskAHzs
V0W6qW66qB7KqI7MqIqE4qj6qJJ|0 15 23 HAqaTagaRawb
V0W6qb66qKKqI7MqI5q14qj66q6J|-6 13 22 RawbA2scTcga|-8 13 23 TawbA2gaRarj|-167 13 20 TMaRKRsk9Hwb
V0W6qb66qKKqI7MqIGe4qj6qJ66|106 12 24 Abf9bZ924Csc
V0W6qm6qoq3XsHUqWq6j6|7 12 24 8GPq1IpZSZjZ
V0WW6j36r8q977sHUqWq6j6|3 16 24 1BpZSZjZ46y-
V0WW6j96r8g974sHrJq6j6|1 12 27 BPgPQryr3Hry|-2 12 23 Qryr3HpZBPmW|-40 12 18 RZSB1BxqQCga
V0WW6j9ZqY7T77q5r5V4W3WqJW6|43 14 17 46PB3By-1IjS|34 14 20 8GPB3By-46tl|29 14 18 3AoYRZiZ46PB
V0WW6j9ZqY7k7qiqVI4q663r66|25 12 20 3Hvp46y-53nf|25 12 16 46vp3Hy-53jS|21 12 18 3Ay-46vp53mW
V0WW6j9ZqY7k7qir54qH3q6j6|18 13 17 3Aog46y-52mW
V0WW6j9ZqY7k7sIV4gTqJW6|45 12 20 1Iy-46ogCSpZ
V0WWm666sMKt4qWrJ|-56 11 23 SazP9IPI1IpZ|-60 11 18 1IzP3HPIHIph|-85 11 29 1BpZSZzq6Ly-
V0WWq666qK9qkM3q5qUUq66qJ6j|22 13 20 3HgWHOUpOAxf
V0WWq69Zqkk7qir54qJ3r66|25 14 17 6Log46y-3Avp
V0WjJ9666kkq775r4qgqW6q66j|74 10 12 9RaQ3AQh1Izq|44 10 18 3AoYKRYRASxo|19 10 20 5CoY3OagKRYR
V0WjJ966q7q8k75q5kqHhJW6q6q6|56 14 27 PXgaLakaCKwi|53 14 22 QYWPGPu090gP|49 14 22 LRgR3RxR9RWP
V0WjJ966q7q8k75r4qHr66q6q6|107 12 22 LagaCKwi9RaQ
V0WjJ966q7r775r4sW6q6q6|104 15 23 CKwi9RaQ3AQh
V0WjW69WXl7k7s35V4jTqJW6|22 14 16 5Eog46y-LapZ
V0WjWrlgrI9r4qJ6r66|-33 12 18 CKy-8GPqAQoY|-46 12 18 EMy-a9nX|-50 12 20 a9oYEMy-5Evg
V0WjZ6Jq7X8q7qi5r54q663r66|16 12 19 QZiZBRy-1IxW|15 12 19 1IvgQZiZBRxW|12 12 16 5Cy-QZjZ1Ivg
V0WjZ6Jq7X8q7r5Gq5I4q666qJj|9 13 18 LVbU5CUC3Czq
V0WjZ6Jq7X8q7r5GqV4qJ3qJW6|5 13 16 5CoYLVb101ZR|1 13 17 1Iy-5CtlBRvp|0 13 19 BRjS1Iog5JxW
V0WjZ6qXlq7gq5qVUq66qWj|6 15 18 CKvpQZgZFNUd
V0WjZ6qXlq7r5Gq5Uq66qWj|16 13 17 LVbwCKskVLzs
V0WjZ6qXlq7r5r54qJ3r66|11 15 19 CKoYQZiZ5Xvp
V0WjZJ6q7X8qIqir54q666rJ|11 13 17 KRzPAIPh5Jy-|-14 13 18 LRzPAIPYHPYq|-18 13 18 3RvgR3zhAQy-
V0WjZJ6q7X8qKqV5qUI4q666q6q6|4 16 18 5JYRKRzh46y-
V0WjZWq7X8sIGqV4qJ6qJj|5 13 19 LVbU5CUC3Czq
V0WjZqkls55rHq66rW|8 13 19 CKqiBRYRKRzh
V0WjZqklsIGqhqJqWj|-1 14 18 LVbpAQqiCKoY
V0WjZqklsIrH5q6Wqj|14 14 21 AQZQHQoYCKvg
V0WjZqksLirHqGqWj|13 12 18 AQqa9avga9zY|6 12 17 EMoY5EqiVLzq|-4 12 23 CKoYVLvg5Cxo
V0WjZrlkrI5r4qJ6rJ|-16 12 16 LazPCKvp|-20 12 21 9azPCKoYAIPW|-50 12 20 AQaSLRve8GZQ
V0WjZrlkth5qgqW6|10 13 15 CKy-5CpZBRog|8 13 15 AQphCKoYPYhY|-1 13 19 8OphCKqaBJy-
V0Wjj3WqY7k7t54qRqWJ6|42 11 15 3Bvg5EqPBIph|17 11 16 1Bph5Ey-B1ia|13 11 16 LBph5EiaBSjS
V0Wjj66qKK8qKMq55qE4Uq66qJJW|5 14 19 3AjdTaqiFVdj
V0Wjj66qKK8qKMq55qUI4q666q6q6|15 13 17 1BjdTcxfRYzY
V0Wjj66qKK8qKqV5ZhI4q666q6q6|10 14 19 1BtlcTjdTaxf
V0Wjj66qKK8qKqV5ZqI4q646q6q6|11 13 15 1Bxf3Azh5Jy-
V0Wjj66qKMqY7qGqhRqUq6JJ6|13 12 17 5Qnf46y-54wn
V0Wjj66qmqK87sH5Vj6TWj|67 12 19 1I-j5Cy-46wp|52 12 15 5CxfRgfgKR-j|50 12 14 FN-j1Iy-5CgR
V0Wjj66qmqK87sHU5jgWj6|62 14 28 1Iy-5Cph46gR
V0Wjj6rLg7Z4qKqHrJq6j6|59 13 21 1IPI9Ixq3Zrj
V0Wjj9WqY7T77sUI4qRq6JJ6|53 16 18 1IpZ8GPIBInf
V0Wjj9WqY7k7qir54qJ3r66|21 13 21 5Evp3Ay-46og
V0Wjj9rLg77q5ri4Wjr66|38 14 18 8GPB3BpZBAvp
V0Wjj9rLg77sUI4qWq6j6|46 14 21 BPgPEMpZ1By-
V0Wjj9rLg77t54qRqWJ6|36 15 20 EMPB3BpZLaog
V0Wjq66qk8qKMq55qUUq66qJq6|6 14 15 RYqi5CzY46y-
V0Wjq66qk8qKMq55r54q666rJ|13 12 18 AQYRKRzP1Iy-|12 12 19 5CxfAQYRKRf9|11 12 20 1Bxf8Ome01vg
V0Wjq66qk8qKMq5rU5jgqW6|11 11 17 5Cxf1Gph46y-|8 11 14 AIYRIRxf5Cf9|4 11 17 5Jy-46xf1Gph
V0Wjq66qk8qKMsIH5q6TqW6|27 14 22 1Ime8OjdTctl
V0Wjq66qk8qKqV5ZqI4q666rJ|3 14 18 5CvgRYzYAQtl
V0Wjq66qk8qmq75qUI4q666q6q6|4 11 20 5CzY46y-AQZQ|3 11 16 AQzY1Iy-8Gxq|-3 11 20 5XzYAQwp46me
V0Wjq66qm8qK7si5qW4r6|148 12 15 8GzqAQph3Ay-|136 12 17 5Jzq1IpZ3Cy-|131 12 16 5CphFVhZSZiZ
V0Wjq66qmqY7qGqhRqWq6JJ|13 12 18 AIph5X-q46y-
V0Wjq66qmqY7sHIqEJq6J|53 13 16 AQ-j1Izq5Cy-
V0Wjq66qmqY7sHU5jjWq6|25 11 22 DLpZ1IZSRgx3|23 11 19 1Izs5CpZCXwp|15 11 15 5JzsAQjU3UgR
V0Wjq66qmqY7sHijgWj|55 12 21 AQph1IsRKRgR
V0Wjq6jqLKkMsIH5q6TqW6|28 12 21 1Iy-CSoYRYxW
V0Wjq6rLqK4qVZs6rW|1 13 17 cTwb1BqiAIzh
V0Wjq6rLqKMq55rHq66rW|6 13 16 CKvgRYqiAQzY
V0Wjq6rLqKMq5rijgqW|26 14 14 AIpZCK-j1By-
V0Wjq6rLqKMqIr54qJ6rJ|12 14 18 CKoYAQvg1IYR
V0Wjq6rLqKMsIH5q6Wqj|41 15 16 1IhZCKwUIXve
V0Wjq6rLqKqVmqI4q6JrJ|7 13 23 RZiZ1IZRcjxj
V0Wjq6rLqKqiZiq5W6j|12 14 17 cTwbCKqi5JbJ
V0Wjq6rLqKqiZqI4qJ6rJ|15 15 20 1BoYCSYRSatl
V0Wjq6rLqKqiZqU5q6Wqj|20 13 22 AQjScToYQZxZ
V0Wjq6rLqKrZqI4Iq6WqW|17 13 18 cjxjCSph1Ivp
V0Wjq6rLqKrZqU5qgqW6|7 13 22 AIy-1BpZCKoY
V0Wjq96s3Rq8r4rJq6JJ|33 12 15 5Cyx46PB1BSb
V0WqJ9qXr7qVVrHWWrW|-10 14 19 PXvp6LpfCKqi|-12 14 23 6LwbCKqiPXzh|-14 14 18 CKWPGPu090xh
V0WqW6qktMr4qTr66|-15 14 22 CKoYajqjEMpZ|-18 14 21 ajqjCKy-EMoY|-18 14 19 BRy-ajqjCKoY
V0WqWqZ7tI5sW6|-36 13 14 GzyzBRvgRaga|-85 13 24 G9zhCKxqBRaS|-124 13 23 AQzG1GxqGAZR
V0WqWsgrZr4qWr66|-19 16 20 AIPqCKpZajqj
V0WqZ6Jq7XqKr5GqV4qJ6qJj|-7 13 16 6LtlBRzP1Bog
V0WqZ6qXr7rIqHUqWq6q6|-17 14 17 1IpZQZjZCKZI
V0WqZ6sX7tU5qgqW6|6 13 18 6Ly-CKph5Cqa
V0WqZJqKrKtH5qgqW6|7 13 18 CKy-6LnfAQoY|-1 13 21 6Ly-CKnfAQwn|-6 13 16 AQoYRYveCKeY
V0WqZWq7XsV5qHr66q6|-26 12 13 5Xzh6LrjAQme|-32 12 17 6LaSLRgR9Rtd|-43 12 18 BRaRKRwb1IzP
V0WqZWq7XsV5qTqj6r6|-22 11 20 AQ-jQZjZ1IZI|-57 11 18 6C-jBRaS9GhG|-59 11 18 BRaS9GhG1Gog
V0WqZWq7XsVGqhqJqWj|-5 14 22 6LqiAQzq5Ctl
V0WqZWq7XsiqHUqWq6q6|-15 12 20 5Xxq1ImeXQph
V0WqZWq7rVqIsj6|-17 12 21 1I-j5XwpXpxp|-27 12 26 5Xwp3CvgXgpg|-42 12 26 BJ-j1IwU3BSJ
V0WqZWq7rXr5q4Iqj6j|68 11 12 Sb-jbipZ6Lzh|48 11 23 3dskdC-jSajZ|41 11 17 5CbSCdyqDLSL
V0WqZWqkq7rIqVIqJ66|2 12 16 AQ-j8GmWPXgX|0 12 16 8GnXGO-jOXzP|-2 12 21 6L-j8GnXGOzP
V0WqZWs5XsiqJJ|-56 14 26 6L-j5Jzq|-62 14 22 8G-jSajZ6Lnf|-69 14 24 5J-j6LpZSZjZ
V0WqZjkrIKshqJrW|50 12 16 6LvgAIwULR
V0WqZjkris4rJq6|-228 11 14 CSxV4CVq34qS|-231 11 22 6L-jCKTK1IzP|-284 11 21 6NxVND-jCKTK
V0WqZqks3q5sjqW|5 12 17 FNUb6LqiCK-j|0 12 15 6LqiCK-j5Czh|-5 12 17 EMoY5Evg6Ltd
V0WqZqkt5rUq6rj|5 13 21 CKpZ6Lvg5Xqi|4 13 19 6LpZCKvg5Xqi|-1 13 22 AQqiCKvg6LpZ
V0WqZqktIGsJqW|2 16 24 6LqiBJoYEMvg
V0WqZqktIIsJJ|53 13 21 6LqiAQ-jQZiZ|52 13 21 CK-jAQqi1Iog|42 13 24 EM-jCKqiAQog
V0WqZqktIrHqJrW|2 14 17 CKwb6LqiAQog
V0WqZqktVqHrJq6|-15 14 29 CKpZ5Xzh6Lrj
V0WqZqktiqVqj6|90 12 22 CSvgSb-jbipZ
V0WqZqkvh5qjqj|1 13 16 BRzs6Ly-CKnf
V0WqZsgrVsjr6|-31 15 20 9a-jAIPqEMpZ
V0WqZskqVrIqJJ|3 12 26 PXgX8GveCSXP
V0WqZskr5IsJJ|50 14 14 PYvgCKzY6Lph
V0WqZskrIGsJqW|-12 14 19 CK-j6Lqi8GmW
V0WqZskrIqVqj6|-11 13 20 CKqi8G-jAQmW
V0WqZskrIqeqjqj|-5 13 15 8GmWPXqaBRaR
V0WqZskrIrHqJrW|-17 14 19 8GmWCKvp6LWP
V0WqZskrVqVqj6|-4 13 14 CK-jAQog1IhZ
V0WqZskrVr5qW6|23 13 18 8GpZBRvgCKaR
V0WqZsktV4qWrJ|-11 14 24 8GpZCKoYPYzY
V0WqZskth5qjqj|4 13 19 CKzsAQph5Cqa
V0WqZuV5sWJ|0 13 21 8GvgCSpZBR
V0WqZukIr54qJ6rJ|-7 14 20 6Lme8OzhAQeX
V0WqZukqVi4WjrJ|-8 14 22 8OpZ6LzqCKy-
V0WqZukqiV4jWrJ|1 13 20 AQme8OeXOXu0
V0Wqj666qZqK7r73h4r6qJ6j|69 10 20 1Iqi6LzP02gW|33 10 25 8Gqi6Lzq5Cy-|-3 10 24 5CgP1Gqi6Lzq
V0Wqj66qKKqXMq55qE4qj6qJJ|2 15 23 3A-j6LskFNzs
V0Wqj6sX7Msh5qgqW6|36 10 14 1IpZCK|2 10 18 CKoY1IYRKRpZ|0 10 16 6Ly-1IpZCKoY
V0Wqj6sXZ4qKqHrJq6q6|49 14 21 6LzP1IPI9Ixq
V0Wqj6skMqIr5qJ66|34 14 19 CKxf3Avg|28 14 18 1IzhThxhCK-j|26 14 22 6LzhTMxf3Awp
V0Wqj6skMqIrHq66rW|26 15 20 CKqi1IzhTMhq
V0Wqj9Wqkk7t54qTr66|21 14 21 5EpZ6Ly-46og
V0Wr66qkqXMq55qUqj6qJ|6 13 19 6LYRKRwbAQ-j
V0Wr66qkqXMqiqV4qW6r6|52 12 17 5CzqAQy-1IjS|46 12 18 6Lnf5CwnFNzq|42 12 16 AQnf1Iwn
V0Wr66qmqX5sHr6qJ|-39 12 22 RZgPAQqi8GPe|-45 12 23 6Cqi1IrbCTzh|-48 12 20 1I-j8GmeRZga
V0Wr66qmqX5t4qJrW|-80 12 19 6Cwb1BtdFNvp|-88 12 22 1IwbDLqiLSjS|-95 12 20 1Bvg5XwpAIme
V0Wr66qmsK57qiUW66rJ|43 12 16 5JxoKlsl6Lvg|37 12 18 Klsl1Bxo3dwp|35 12 17 6LlbKczqcqbq
V0Wr66qmsK57qiqJ46q6|39 13 17 5XxW1ImeXpwp
V0Wr66sX59q5sj6|-34 12 22 6C-j1IYR3RxR
V0Wr6jqkkMqiqV4qW6r6|40 12 20 6LnfCKwn5Czh|38 12 23 CKnf6Lwn5Cvg|36 12 20 8GpZCKzhAQy-
V0Wr6jrkkqUuj|49 14 19 VcpZ6LogAQsk
V0Wr6r9qXqV5sW6|-17 14 16 6LvgAQYR|-22 14 21 AQZQ1GYRKR-j|-27 14 18 AIYRIRvg6L-j
V0Wr6r9qXt54qWrJ|-7 12 16 EMpZ5EoYRYxo|-10 12 18 AIzq6LpZKcoY|-11 12 19 6LzqAIpZKcoY
V0Wr6sk49q5sjrj|47 16 23 DLxWAISjRZqi
V0Wr6sk49qIsjrW|20 12 14 CKoY1BxfBSZS|19 12 17 1BwbBSbSFV|8 12 20 DLSj1ImeCSqi
V0Wr6sk49r5sjqj|85 15 16 T2cUDLULCLSj
V0Wr6sk4ZisjrW|4 12 20 DLscLScVSZxZ
V0Wr6sk4ZqVsjqj|-11 11 16 DLcVLSph1Izl|-16 11 26 VMtdCKpZ5JdV|-131 11 23 3JpZDLSYRYcV
V0Wr6sk4ZrVqjrj|29 12 21 1BscBScVAIpZ
V0Wr6sk4rMuj|20 14 26 cTpZDLSj1IoY
V0Wr6skMq55sW6|5 15 24 CKvg6L-j1BYQ
V0Wr6skMqIr5qW6|14 13 19 CK-j6Lzh1By-|12 13 18 6LzhTMoYAI-j|11 13 17 AIzhTM-jCKoY
V0Wr6skMqiqVqj6|49 15 19 CK-j5Cnf6Nwe
V0Wr6skMsV4qWrJ|12 11 18 6LoYCKpZ1Bxf|12 11 17 CKoY1BpZAIxf|3 11 18 1BjdTKnf6Ltl
V0Wr6skMsh5qjqj|25 12 22 AQzs1IpZCKy-
V0Wr6skTq5Zs6qW|41 13 13 DLUd1ItlcV-j
V0Wr6skqVmqUq6rj|19 14 17 RZph1ItlcBsk
V0Wr6skqiZhr6qJ|-5 13 24 6LrjcTscTMtd|-12 13 24 cTrj6LscTMtd|-13 13 21 CKrjcVqaRaga
V0Wr6skqiZqUqJrW|1 13 13 CKoYcjsjRYqi|0 13 14 6LtlcjqjCKwi|-10 13 24 AIoY6Lxf3HjS
V0Wr6skqirhjrW|-783 14 19 8Gsk1IzsFVvg|-793 14 19 3Jvg1IqaCKaR|-805 14 17 FNrb1Iqi3Jvp
V0Wr6skrI9qiqW6|59 13 22 1Izs6L-jCKog|59 13 20 CKzs1Iph6Ctl|58 13 19 6LphCKtlcVzs
V0Wr6skrZqI4qWrJ|23 13 23 1IzPCStlcjxj
V0Wr6sktHIqWqj|-746 13 18 1IpZCKzs6Cy-|-753 13 19 CKqi1IpZ6Lzs|-756 13 20 6Lzs1BpZCKoY
V0Wr6t49q57qEr6r6W|15 12 18 T2qiDLSjCSiZ
V0Wr6t4qI7Zrjrj|15 11 20 cTxfT2qiDLfW|15 11 16 c2qiAQzq3Arb|13 11 24 FVScVcsk3Jzs
V0Wr6tMq75rHq66rW|4 13 19 CKvg6LqiAQzY|3 13 22 8Gvg6Lqi9PjS|1 13 21 6LqiCKzYAQy-
V0Wr6uV7ZRhq6r6W|53 12 23 1If9cB9fCSph
V0Wr96sT7tIqjqW|-36 11 15 BIRI1I|-46 11 17 1IphDTog6LRs|-143 11 16 32Rs1Iph
V0Wr9skqV5sW6|-4 11 13 CKYRKRvg5X-j|-19 11 19 RYqa9PmWAInf|-20 11 18 AI-j6LvgRYqa
V0Wr9skqVrUq6rj|-14 12 15 CKvg6LYRKRpZ|-15 12 17 RYqi6LzYCKnf|-24 12 20 AIqi6LvgCKpZ
V0eWq66r8qXsIqj6qj|14 15 20 43-j1BskL4jU
V0jJ6W666qB7Yq977giqH5qe6q6JJ|13 11 21 46Wf1BgWHAaR|10 11 18 RaWf1Bha2GgW|4 11 15 1BaRIR-jRZga
V0jJ6j6Bqk8q97qVqIi4WJ66rJ|18 12 22 46nXQJvp53wn
V0jJ6jmbl7kr5Ge5Uq66qW6W|29 12 20 BJqi2KfH8Hme|25 12 15 46qiBJveFNzq|22 12 16 1Iqi46zqBJy-
V0jJ6q666JoLq9775KqVh5ij6G6Jj|-55 10 12 1IcUL6TLELsR|-88 10 15 QXwp1IcUL6gP|-140 10 25 Vclc7_s_1I_s
V0jJ6q66r8qE7riIqJW6q6J|-26 14 20 LRwp1IywDLxy
V0jJ6q66sY7riIqJT6q666|-17 13 14 1I-qDLyw4Dxy|-22 13 15 DLyw1I-qFVxy|-23 13 17 2Kyw1Bxy42-q
V0jJ6q68qXOq9KqiqH5H5q66GWj6|-22 13 18 1IgPQHwULMUi
V0jJ6q6Bq8Mr7riHIgJJq6j|40 14 19 1I-q2KmKCKy-
V0jJ6q6Bq8Mr7riigJHr66|51 12 16 1Iy-2KnX42vg|39 12 20 2KpZKmumSavg|36 12 21 Saxo1IvgDTy-
V0jJ6q6BqZLqK7qVqIV4gJ6qJj|121 12 14 SajpAIoY1Gtl|53 12 16 SZxZ2ctlcjsj|29 12 21 1BZSBSjSJSnS
V0jJ6q6BqZLqKqiqg34qJ6qJW6|20 13 19 Lcxqciri1Bvg|14 13 23 AQZQJQxq46y-|-11 13 20 2cy-46zyAItl
V0jJ6qJr8q9KqGIbUrEq6JJ|-17 12 23 BJ-jdVtl2c_-
V0jJ6qJr8q9KqGIbiqj1qWJ|-17 12 22 Lc-jdrqrQryq|-33 12 21 dc-j1IvgBJwi|-34 12 19 1I-jdVtlBJvp
V0jJ6qLrBq9Khir4qWq6q6|-10 12 21 BJzqCMphFN|-20 12 23 9Hzq46phFNy-|-31 12 20 QHWH8HpZBJzq
V0jJ6qLrBq9KqiqHU5qJGWj6|-28 13 19 BJph1IgPQHwU
V0jJ6qOr8q9KqGIqHUqWq6j6|-8 12 20 1Iy-46phIOwU|-11 12 19 BJy-8OpZSZjZ|-11 12 21 46y-1IphIOwU
V0jJq666qBXqM5uj1qW|0 12 19 8Gvp6LpYH8wi
V0jJq666qKBqkqi7qHIqR6q666|51 12 19 1BrjDTscJCcT|41 12 23 6Ngq46oYNTqg|40 12 15 JCmW6Ngq46
V0jJq66ZqkOI7t54qH6q6q6|33 12 17 OQoY6LmeQAYR
V0jJqJ6qXOq947qir4qWq6q6|-105 15 21 L3nXQHmWAIRH
V0jJqJ6qXOq9KqiqHU5qJGWj6|-31 12 19 6Cph1IgW8OwU
V0jJqWrBq9KqiqHUqWq6q6|-12 15 24 6CgWBJog1Izq
V0jJqWrBq9KqiqIUq6JrJ|-40 11 16 1Izq8GpZSZwU|-72 11 21 BRaR6CpZSZwU|-81 11 23 QHpZSZgZ1IZR
V0jJqWrBq9KsiIqJGqW|-31 13 20 6CoYAI-qBRvg
V0jJqWsMKqGIbs1qWJ|-17 13 17 BJ-jdVtl2cph
V0jJqWsMKqibUq4q6q6q6|28 12 21 BJskdcxc2cgR
V0jJqbsMKqGIqHrJq6j|-9 13 18 6L-jBJy-46tl
V0jJqbsMKqGIr4qWr66|-21 14 18 6Ly-BJogQHmW
V0jWj6BsKr47gIqWRq666W|10 14 16 9Hyw29rjEMtd
V0jWj6rLbI7sVUq66rW|20 16 16 OQwbEMqi5Ezq
V0jWj6rLqB7rGq5Uq66qWj|12 12 16 EMqi5Ezq1Ivp|4 12 20 1IqiQHxfLBbk|1 12 18 CKqiEMvp5Ezh
V0jWj6rLqB7sVI4q666rJ|28 13 17 2TvpQAjZTMgY
V0jWq66r8qO7t45jjqj|35 10 19 1IvgROphSaha|30 10 22 ROvg1IphSaha|6 10 19 SavgROjZFVZf
V0jWq66sXBqisW1qWW|58 14 19 Ravg1IqaSaga
V0jWq66sb7t1qWq6J|74 12 13 SajfRfmf1IzP|68 12 22 RQog1Izh2K-q|66 12 20 RKzPAIPq5Jjl
V0jWq66soqkqHr61q6JW|67 12 13 5Xwp1IqPXQyw
V0jWq6B6qlqU7q37sj1qWJ6|65 10 17 2KYhKRy-1Izy|0 10 17 1BwbBSqS2By-|-1 10 22 1ISI9IqC5Cvp
V0jWq6BsksIUjRq6JW|24 12 21 1Iqi2BzqDTpZ
V0jWq6BuU7qIqWRq6JW|5 12 18 AQZf1IskISqP
V0jWqJsoqlqVqj1qWW|62 14 16 BRhaRavg1Iqa
V0jWqOr8qVqXrHqJ6rJ|105 11 25 1IzqISjZEMy-|102 11 20 BJxZ1BvgJSZi|39 11 25 LczqcSy-Sjqj
V0jWqOr8qXqiqHUqWq6q6|-37 13 25 EMmW5EzY46y-
V0jWqOshqlseqWW|85 15 25 CSphBRhaRarb
V0jqW6sBI7uhqJ|15 11 15 6LmeOQnXQgum|-16 11 19 1IogOQqa6LaR|-21 11 24 EMogOQqa6Lpf
V0jqW6sXBsUqjqW|-1 13 22 RJ-j1Iqi6LpZ|-8 13 18 R3-j1Iqi6LzP|-12 13 22 RB-j1Iqi6LzP
V0jqWBsV7t5qW6|-23 11 22 CKnX9HmWHQzP|-31 11 20 6LnX8OogCK-j|-38 11 23 EMoYRYxo6L-j
V0jqWJqKrKqV5bgqj6r6|-89 15 17 BJ-jd3y-1BoY
V0jqWOqKrKqiqHUqWq6q6|-56 13 21 6LpZBRjSLaga
V0jqWqbr7rIr4qWrJ|-4 12 17 1IvgCKsk5Czs|-29 12 19 CKpZQZxZHAoY|-46 12 18 BJvg6LpZQZxZ
V0jqWsOKrIr4qWrJ|-17 12 18 1Ive8GogCKzq|-25 12 20 BJvg6LaSJSjS|-26 12 17 CKzq1Iy-6Lvg
V0jqb6sV7t5qW6|14 12 17 CKnX8OogOXgX|0 12 19 6LmeAQnXQAwn|0 12 17 AQme6LnXQAwn
V0jqbskrIr4qWrJ|-14 12 16 1Ivg6LgRLRaR|-14 12 17 CKpZQZjZ8Gsk|-18 12 18 BJvg6LpZQZjZ
V0jqj6qbr7sHUq6qWq6|5 11 17 1IskIZzs6L|4 11 17 6LpZSZxZJHqi|-9 11 18 AQxf1Iqa6LzY
V0jqj6qoqksHUqWq6q6|-24 15 17 1IzP8GPIKIy-
V0jqj6qoqkt4qTr66|-24 10 16 1IpZSZjZIZxZ|-30 10 14 5Jvg6LpZSajU|-37 10 17 6Ly-1IpZSazy
V0jqj6sb7sHqjqW|-3 14 20 RJ-j1IskIZzs
V0jqj6sb7sHrJq6|-14 13 19 RJpZ1IgPJCZR
V0jqj6sb7t4qWrJ|-14 13 24 2cvgRKtlcjxj
V0jqjBsX5siqW6|-24 11 13 CSvg|-65 11 16 AI-j1BxZEMSK|-113 11 18 1BxRAIRJBSJC
V0jqjBsX7qV5sW6|116 15 16 Ravg6LwU1IZR
V0jqjqoqkqV5sW6|-48 10 15 RY-j6Lve|-53 10 16 AIvg6L-jEMYR|-59 10 13 6LvgAI-jEMYR
V0jqjqoqkqiIsJJ|47 13 19 AQqi1I-j2czq
V0jqjqoqkqirHqJrW|-39 11 17 6LoYRYvgJGwb|-43 11 15 AIoY6LvgEMsk|-47 11 18 AQoYQZYRJXvp
V0jqjqoqkrIqIqjJ|51 14 18 1Isk6LzsCSvg
V0jqjqoqkrIqVqj6|31 12 14 EMpZAQZQJQxZ
V0jqjqoqkrIr5qW6|98 13 18 FV-jVdjd7dkd
V0jqoskqirHqJrW|-39 12 20 CKoY6Lvg5Cwb|-41 12 17 6LoYCKvg5Cwb|-56 12 17 AIwbCKqi5Jbk
V0jr66qoqX5s4rJq6|-120 11 23 LTzhTK-jBRjU|-126 11 18 6CpZCTZSLSzq|-133 11 20 1IgRLJxV43zY
V0jr66siqkOqVqJ66|116 12 27 bkxq5CyxBR-j|80 12 21 dCxq1IyxBRvg|-82 12 16 dLpZLCyrBRzh
V0jr6JqkqIrbqVqW6|-178 14 20 d3qa5EpZ1I-q
V0jr6rBqVuW|-86 12 21 LS-jSJvpJHqi|-180 12 23 LKvg5XwpKSme|-188 12 17 LT-jBJvgJSqa
V0jr6rBqXqIqhqjqW|-59 11 16 L3sk6Lzs5X-j|-59 11 19 AIme6CqiBRpZ|-63 11 19 9H-j29qaAQsk
V0jr6rBqXqIrIqJJ|-26 10 11 LC-j6LzqEM|-37 10 12 BJ-j|-40 10 15 AIvg5X-j
V0jr6rBqXqiqHiqJJW|-25 14 18 5Q-j6CzsBJph
V0jr6rBqXqiqHrJq6|-18 13 26 5Q-j6CpZSZaS
V0jr6rBqXqiqIqjJ|-5 13 14 LMph1I-j5CnX|-14 13 20 BJphLM-j5Cve|-23 13 21 6C-jBRpZSZjZ
V0jr6rBqXqir4qWrJ|-32 14 29 5Qog1InXQHXP
V0jr6rBqXsHUrjq6|-72 11 17 1IqaBJzq2cgR|-84 11 22 AQqa1IzYBJgR|-86 11 26 AIpZSZwULJxZ
V0jr6skGq5sjqW|-886 13 23 SaUbDLxw43yx|-934 13 20 SZxwFNUp1Itd|-961 13 17 5XogX5qaFNZS
V0jr6skOirUq6rj|-72 11 15 UCvg1IskSajd|-112 11 18 UVvg6Lqa5Xtl|-131 11 15 ULvg1IqiL3pZ
V0jr6skOq5qVqj6|-26 12 14 UCZS1I-jISgY|-48 12 21 UTsk6LzlTVZS|-49 12 23 UVZS1IskIS-l
V0jr6skOq5r5qW6|-52 12 23 BJvgUCia6L-j|-56 12 16 SZiZU3-j6Lzh|-72 12 14 SaoYAIvgUCrj
V0jr6skOqIr4qWrJ|-102 14 20 UMvg1Izq5Jy-
V0jr6skqIqBiqW6|-29 13 21 5XvpXQpaQXwp|-32 13 20 5QskdCvg6Lzs|-34 13 19 d3-j1ImeEMqi
V0jr6skqVoq5qW6|-46 11 23 SaoY6LvgAIwp|-55 11 17 SZiZBR-jd3zh|-56 11 20 BJvgdCia6L-j
V0jr6skqVoqHqJrW|-177 14 22 dCjS1ISjBRog|-233 14 23 d3ZS1IwbBRqi|-245 14 18 dVZSDLSL6Lwb
V0jr6skqibUrJq6|-31 14 25 5QskdL-j6Czs
V0jr6skqibiqj6|-21 12 13 5QskdL-jFNzs|-42 12 23 1I-jd3zqBRaR|-43 12 14 d3rbSbwbBR-j
V0jr6skqibqHqWrJ|-19 13 14 dazqaTvgSajd
V0jr6skrbUUrjq6|-106 12 18 dCqa6LpZBJwi|-136 12 23 dVgR1Gqa6LRL|-145 12 16 dLqa1IgRLJzY
V0jr6skrbVUq6rj|-48 10 16 dCqa6LzYLay-|-70 10 18 dVphBRqaRaha|-113 10 22 dLqaBJpZLMzq
V0jrB6sX5qIsj6|-102 10 17 1IZRIZ-jZTvg|-108 10 18 SZzq9H-j2GjZ|-117 10 17 BJ-j2Tzq6Ly-
V0jrBsiuW|-65 11 22 CS-jSJxJ5Jvg|-94 11 18 1IvgISqaAIxq|-131 11 17 CKvg5X-j1Iwb
V0jrBskqIqhqjqW|-37 12 21 BJqaEMpZ5EgR|-40 12 20 6LskEMzs5Eqa|-41 12 20 1Gqa6L-jBJzq
V0jrBskqIrIqJJ|11 11 14 EMskAI|7 11 18 6LvgEMzq5Eia|2 11 16 AIvgEMia5E-j
V0jrBskqIsj|-3 12 15 EMsk6Lvg5Eph|-5 12 18 6LvgEMskBJph|-7 12 16 DTvg6LskEMph
V0jrBskqiqHrJq6|-40 12 22 6L-j1IpZSZjZ
V0qJ6J6Wr8X79Kqii34qJjq6j|27 11 16 BJ-j46phAIy-|25 11 12 46phAI-jBJtl|12 11 17 1I-jIZy-BJjZ
V0qJ6JW6qXLXkiIqiU5JJ6WWq6|44 12 21 46zs3CxoSajZ|43 12 16 2Knf3BzsKly-|42 12 17 3Czs46xoSajZ
V0qJ6JjWqLK7kiIqiiJJ6TWj|30 12 17 1GqaBJnf46xo|26 12 17 46qaBJnf1Gxo|23 12 19 BJnfSa-l46y-
V0qJ6W666qKYq957grHrJq6j|-8 12 22 3Hxq46WfIRgR
V0qJ6W666qKYq957qGqhrJq6j|58 12 22 IRYP45gWQJPq
V0qJ6W666qKYq977giqH5qj6q6j|-12 13 17 3Hxp46Wf1BaR
V0qJ6W666qKYq977hisgq6j|-15 12 15 LaWQaQpZSZxZ|-16 12 19 QCph3OogRaha|-18 12 19 QJphRahaLa-j
V0qJ6W6JqKYq9KgiqHrJq6j|-8 16 31 BRaR46-jSapZ
V0qJ6W6JqKYq9KqGIqHrJq6j|47 12 20 BRaRIRYf46ph
V0qJ6W6JqKYq9KqiqHrGq6j|-15 13 25 BRgWQCph3Oog
V0qJ6W6mXl7kgq5qVUq64qJ6j|0 12 20 46qiBJmW1IUd|-6 12 18 BJqaQZgZ46zh|-10 12 19 QZgZ29UdBJqi
V0qJ6W6mXl7kr5Gq5I4q666qJj|-3 14 21 46zqBRy-29zy|-6 14 18 1Itl46zqBRy-|-9 14 18 BJtl46zq2Gy-
V0qJ6WJ6q7M78qKqV5qUI4q666q6q6|13 14 16 46zq29y-1Bnf
V0qJ6WJ6q7M78qKqV5qg54q666r66|18 15 21 RYhY1Bvg29xq|15 15 19 46nfAQy-1Iwn|14 15 15 AQy-46nf1Iwn
V0qJ6WJ6q7M78qKqV5r54q663r66|16 14 22 29y-46nf3Cwn|13 14 19 1By-29nf46wn|12 14 16 46nf29wnRYfY
V0qJ6WWr8g9KqiqHrJq6j|-6 14 21 AIPqBRgWQJph
V0qJ6WWr8k9Kqiq34rJq6j|21 12 15 8Ome46phAI-j
V0qJ6WWr8q9Kh7Vq3rWq6j|-34 14 21 QJ-j1Iy-46zy
V0qJ6WWsMKh7YETrWq6JJ|23 13 30 Qryqr-ca-Z_z
V0qJ6WWsMKh7Yq3qHq6q6j6|-88 13 28 QCfRaQxVEMVS
V0qJ6WZsT7h7YrUq6q6j6|-85 10 20 aQxVEMVSDLSi|-171 10 25 1IRaBRajFVph|-248 10 22 arlrAIRfBRy-
V0qJ6j66q977LqXq53IiH5HW6J6q6j6|15 13 16 46tlFNYm54sc
V0qJ6j66qIYg9KsHrJq6j|18 13 22 46I929-j8GPq
V0qJ6j66qK7LqXq93IqH5HqJ6q6j6|67 13 20 JRaRIRYP45hZ
V0qJ6j66qK9LqIqi7q14IqJ66q6J|21 12 21 46wp54uw1BRI
V0qJ6j66qKYZX7qiiH5VJT6JW6|58 11 16 46-j1BnXOAzs|55 11 14 FNzs46-j54y-|43 11 15 RZgqOpxp3HpX
V0qJ6j66qKYq55qTqhXqJ6q6j6|-91 13 19 js_-IRgR2KwU
V0qJ6j66qKYq977qiq34rEq6JJ|98 12 20 2c-jRZgx8Ome
V0qJ6j66qKYqI4q9357qHr66q6j6|-1 14 20 IRYf1Iy-FNrj
V0qJ6j66qZ78q77qVqVV4g6JqJj|34 13 21 1Izq46YRKRpZ
V0qJ6j66qZ78q77sIV4gTqJW6|22 13 21 1IpZQZiZ9HoY|19 13 20 46y-1IpZQZiZ|11 13 21 8GoY1IYRKRpZ
V0qJ6j66qZLq774qVqUr63q6j6|41 13 21 QZxZ1ISI9Iwb
V0qJ6j66qk8q97qVrI4q666rJ|40 15 22 46me8Ovg3CYR
V0qJ6j66qk8q97s5i4WW6rJ|28 14 23 46oY1InXQHwn
V0qJ6j66qk8q97t54qJ3r66|56 12 14 3CmeKSnXQJvp
V0qJ6j66r8g977sHUqWq6j6|11 13 17 2BPB1BpZSZjZ
V0qJ6j66r8q957sHr66q6|38 13 25 46wiQiri3Hxp
V0qJ6j66r8qK4q9I7q34r66q6j6|-1 14 26 FNy-1Irj46ja
V0qJ6j69qKYqI7sH5Hq66qJq6|62 13 22 IRjSRZxW1ISI
V0qJ6j69qKYqIqeqUUq66qJJW|33 13 17 IRZh1Iqi46zq|-23 13 21 46qaIRaR54wi|-84 13 19 LRgRIRZECLEN
V0qJ6j69qKYqKTi1r54q666qJ6W|16 12 17 1Gvg46YRGXuw
V0qJ6j69qKYqKqV573q4IqJ66q66|26 11 16 46bk1BYRLRgR|15 11 16 8GYRIR-q9PbU|6 11 18 FNYRIR-q46bk
V0qJ6j69r8q77sHq5q6TqW6|98 10 17 FNy-46vgRZgP|92 10 19 46wU1Iy-FNUL|71 10 21 1IvgRZgWQYsI
V0qJ6j69r8qK4sH5qW6qJq6|59 14 20 RZxW1IgaLaha
V0qJ6j69r8qUeXqU5qW6qJJW|81 11 13 1IgaLaha|-69 11 24 45gaLaha1Gqi|-111 11 26 LBWZCLrb46sk
V0qJ6j6Zq7L7T75r5qHr66q6j|-23 12 17 2BmW46-jBPWP|-41 12 22 1BmW8GPq46-j|-73 12 22 LBPq8GmWBL-j
V0qJ6j6Zq7L7k5r5qHUqJ6q6q6|-8 13 18 46mWCKzYKRgR
V0qJ6j6ZqY7T57t54qJ6r66|32 10 16 2BmW3APB1BnX|7 10 17 1Iy-8GPI9Iwp|2 10 22 1BnX8GPq9HQH
V0qJ6j6ZqY7T77sIV4gWqJW6|29 15 24 2BmW46y-BcPq
V0qJ6j6ZqY7i7t54qJ3r66|33 11 16 3OogOQy-1Bvp|30 11 19 46y-LavgEgng|14 11 16 LaoYRYx343y-
V0qJ6j6ZqY7k5r7qHGqR6q666|131 11 19 46tdFViNCKRJ|118 11 18 1BiNENpN8Gyw|112 11 16 8G-q9Pqk1Bka
V0qJ6j6ZqY7k7qVqVV4g6JqJj|65 13 21 RZiZLVsk1Izs
V0qJ6j6ZqY7k7qiqVU5j6TqW6|20 13 16 QZgZ46vgLay-|18 13 18 46y-QZgZ1Ivg|11 13 16 8Oy-46mWQZgZ
V0qJ6j6ZqY7k7rIqIH5q6J3qW6|63 11 15 1Iy-46xy9H|53 11 16 46y-1ImW2cqi|43 11 15 3Hy-46xy1ImW
V0qJ6j6ZqY7k7sIV4gTqJW6|26 14 21 46y-1IjS3ASI
V0qJ6j6ZqY7kqi5qIhg6JqJj|61 13 23 LVsk1Izs46y-
V0qJ6j6ZqY7q7sHq5q6TqW6|36 11 19 46vgCKqa1Iy-|33 11 22 1IvgCKy-46qa|30 11 18 2Kvg1Iy-46fQ
V0qJ6j6Zqkkq8V5qIh5T6JJjj|50 11 21 2czs1Iy-46ve|50 11 20 1Izs2cy-46ve|36 11 17 46ph1IzsQZy-
V0qJ6jJqKYZkqi5VH5q6W66j|51 14 20 Sbwb46bJ54aS
V0qJ6jJqKYZkqiiH5q6T6q66|43 13 25 BRskFNzs46tl
V0qJ6jJqKYq9KqGIqH5qj6q6j|80 13 15 BRaRIRYfFNxj
V0qJ6jJqKYq9KqGIqHrEq6JJ|97 13 24 9PYf8OmeBRph
V0qJ6jJqKYq9qiKq44qjqWq6|-3 16 21 QCphahqaBRYR
V0qJ6jJqKYqXq93IqHUqWq6j6|67 13 25 46y-BRYf8OmW
V0qJ6jJqKYqXq9ViHiJjJW|61 11 14 XOzsBRnXOHaR|52 11 19 XgpgBRaRIR-q|32 11 18 XQ-jBRaRIRgW
V0qJ6jJqKYqXqIqh5qW1qJ66|53 14 21 BRYRIR-j1Iqi
V0qJ6jMqKYqXqIqh5Hq66qJq6|48 12 21 BRqi3AYRIRgP
V0qJ6jMqKYs5Kq445qW6qJq6|-6 13 19 BRYRahxhLRgR|-7 13 19 ahqaBRaRIRYR|-68 13 21 8OhaOWfZ46qi
V0qJ6jmqY7isiUq66rW|21 10 12 46qi8Ovp3A|9 10 19 3AnX8OwnLaxo|4 10 15 8Owi1GiZ3Ave
V0qJ6jmqY7k5r5qHr66q6|-20 13 17 BJzP2BmWBPWP
V0qJ6jmqY7k5t54qJ6rJ|51 11 16 9Pog29zP9Ry-|22 11 20 BJmW46vgCKzY|20 11 13 CKoY46vgBJzq
V0qJ6jmqY7kqiqhijgWj|16 12 20 1Iph46wbFNqa
V0qJ6jmqY7kr5Gq5Uq66qWj|32 13 19 3HxfBJqi2KfH
V0qJ6jmqY7kr5qVI4q666rJ|34 13 17 BRZQLazP2BPq
V0qJ6jmqY7kr5r54qJ3r66|29 13 15 BRZQ46y-Lavg
V0qJ6jmqY7ksiU5jgqW6|15 13 17 46pZQZgZBRvg|15 13 16 BRpZQZgZ1Ivg|12 13 18 9HjSBRmW29pZ
V0qJ6jmqY7s45qHr66q6q6|20 16 17 46Zf1Izq8Gwi
V0qJ6q666JqLq9775KqVq5ij6G6qJ|-87 12 21 3Jvg1IcUL6TL
V0qJ6q666qiq9775uWJ|-149 13 19 46pZSZxj5Lzl
V0qJ6q666qlq9775r5q5ij6J6|-58 12 23 1Izs3JvgFVwU
V0qJ6q66Erm75qlsj6qJ|11 10 17 3dskQryxdcEc|-2 10 18 75-jQryxrHxy|-160 10 22 Qryq75phr-_-
V0qJ6q66WkLKq7qIqiU5j6TWj6|31 15 19 8OmW2Knf1Gjp
V0qJ6q66q8Mr7riigJJr6|46 15 20 3C-q2KnX1Ivg
V0qJ6q66q8Mr7riijJGr6|56 15 17 1Iph3UskUCnX
V0qJ6q66q9KLqXq53IiHUW6Wq6j6|17 14 19 1ItlIZphAIwi
V0qJ6q66qXLZkq5ViHUW6Wq6q6|24 14 18 OHph8OgWOXeX
V0qJ6q66qXLZkqGIiHUWjq6j6|12 13 16 46nXOHphAIy-
V0qJ6q66qXLq9IhXrHIj6WJq6|-31 11 15 3CWQJQzYFNy-|-45 11 20 LRzY2Ky-3Bog|-72 11 17 LBwUDLSLBLWQ
V0qJ6q66qXLq9KqGI5q4rJ6jj|131 13 30 LcbTFVxjcrpZ
V0qJ6q66qXLq9KqGIqH5qj6q6j|21 13 17 AI-j9PYf8OmW
V0qJ6q66qXLq9KqGIqVHqJ6r66|19 12 15 46y-AIwU2ctl|17 12 18 AIYf46tl54y-|10 12 19 FNme46tl54vg
V0qJ6q66qXLqXq93IqHUqWq6j6|21 16 24 AIy-46pZSZxZ
V0qJ6q66qXLqXq9VqH5HqJ6q6q6|23 15 20 JRaRLRwp1Izq
V0qJ6q66qXLqXq9Vr4qUq6q6|54 12 14 JRjSRaqk1BSY
V0qJ6q66qXLqXqIqiU5j6WWq6|49 12 15 8OmW2KYQFNQJ
V0qJ6q66qXLqXqIqiij6TWj|41 14 16 8OmW46xo54-j
V0qJ6q66qXqZqHX5LqUIj6WJq6|-45 12 17 cLaSLRzY2Ky-
V0qJ6q66qZ78qKqV5r54q666rJ|10 17 20 9HzhRYhY46nf
V0qJ6q66qZ78qKqiqg54qJ6r66|20 13 20 1By-KSZSBSjS
V0qJ6q66qZ78qKsIV4gWqJj|22 15 19 AQzq1IpZQZiZ
V0qJ6q66qZLqK4qV5sW6rJ|21 13 19 Lavpapwp46xj
V0qJ6q66qZLqK4qVqUr66q6q6|47 12 14 46zqAQSjQZjZ
V0qJ6q66qZLqK4qVqgqj6r66|48 16 30 46y-AQog54wb
V0qJ6q66qZLqK4qVsj3r66|40 15 18 46y-AQSj54ZQ
V0qJ6q66qZLqK7qIqVVq36JqJ|103 11 19 AI-jSajZJSne|95 11 21 RZiZSZnZ1IZi|58 11 17 46YRLRvgRgng
V0qJ6q66qZLqK7s5V4gWqJj|116 15 24 3CpZSajpAIoY
V0qJ6q66qZLqKqV5rHq666rJ|17 11 16 AIzqRY|13 11 20 46YQ54zqJ5y-|4 11 19 JXvg46zqRYqY
V0qJ6q66qZLqKqiqgHqJ6r66|21 14 23 3CwiLcxqciri
V0qJ6q66qZqk4qV8sU6q6q6|31 13 15 apwp46zqAQSj
V0qJ6q66qZqk4qVsg6q66j|27 11 17 46zh1ISI9Iy-|25 11 18 1BSB2Bxj46yw|20 11 16 1ISj46zq2Tog
V0qJ6q66qZql7qGqIijJJr6|37 14 18 RHYm3L-q2Tvg
V0qJ6q66r8g957sHrJq6j|22 12 13 AIRI46-j9IPq
V0qJ6q66r8q954ujrJ|-24 11 14 3RSj1IvgRVpZ|-87 11 15 46pZ3RwiQJvg|-111 11 17 LRzY1ISI9IpZ
V0qJ6q66r8q957qGqhrJq6j|21 14 17 AI-jIRYP2BPB
V0qJ6q66r8q957sHUqWq6q6|-15 15 19 SapZQXjp46zq
V0qJ6q66r8q957sHrGq6j|39 15 23 LR-jRgpg3xqx
V0qJ6q66r8q977qiqI5qW46q6|64 13 19 RahaLc-l46zq
V0qJ6q66r8qI4q9I7qHr66q6q6|-4 13 22 LRzY2Ky-Rgng
V0qJ6q66r8qI7q9r45qj6q6|54 11 19 46-qLRwp1IgR|50 11 20 LRwp46gRXpxp|32 11 18 FNzqLRwpRgng
V0qJ6q66r8qI7riI5q66J6q6|17 12 18 3RgYRJzq46qj|5 12 19 LRgYRL-q1IeW|-3 12 22 46gYAIRI1I-q
V0qJ6q66r8qI7riIqJW6q6|-25 15 22 3RxRLRwp2Kyw
V0qJ6q66r8qIqMI7qHr46q6q6|-13 10 18 46zqXgngairi|-25 10 18 Xgng46zqLRpv|-33 10 18 2Tzq46y-Xgng
V0qJ6q66r8qK7q9VqH5qg6q66|93 14 23 Xgpg1IaRLRzq
V0qJ6q66sM57qGlhq4q6q6j6|9 13 21 crlrQryr3drz
V0qJ6q66sM57qGqhrJ4jj6|3 13 19 Qryr3drzdYph|-172 13 26 3dYPAIy-IPgP|-672 13 16 1By-8GphBLxy
V0qJ6q66sM87sHUqTq6j6|38 12 19 RgngSajZQZgZ|37 12 22 46gR3Rph1Iy-|35 12 19 1Iy-46phRgng
V0qJ6q66sY4q9357qHr66q6j6|11 10 11 2KwpXgng1By-|6 10 18 46y-Xgng2KmW|-17 10 15 1Iy-ISYRXgZS
V0qJ6q66sY4q9I7qHr36q66j|18 14 19 XgngDLSc46zY
V0qJ6q69qVs4lqI3HIJ666WJj6|2 14 23 aJy-46xoEMzy|-455 14 21 aryr3Jwi1IiQ|-480 14 21 3JhaJxyx1GWn
V0qJ6q69qXLqXqV5qHUqJ6q6q6|-10 12 15 1Bsk8OzsAImW|-12 12 15 SZjZ46zh54y-|-61 12 19 1IZRI1tl1Bwi
V0qJ6q69r8qKTq47qV5qW6qJj|78 13 22 AQZfahohFNUd
V0qJ6q69r8qKqV573qVqJ66qJ|24 14 17 AIvg46YRLR-q
V0qJ6q69r8qKqhrVq6TqW6|92 13 16 AQZf1IoYRZwU
V0qJ6q6Zq7L7s55qHGqW6q66|-17 11 17 46xpAImWCSZS|-18 11 19 LciUFNUdAQzP|-26 11 18 AI-j9Pme1Bzh
V0qJ6q6Zq7L7s55qHUqJ6q6q6|-8 12 19 46tlAQZQJQx3
V0qJ6q6Zq7L7s5Gq5Uq66qWj|31 14 19 46vpLVbUFNUd
V0qJ6q6Zq7L7s5rH5q6TqW6|-13 13 14 46y-AQZQJQx3
V0qJ6q6ZqY7q7Tq5qVUq66qWj|13 13 19 AQqiLaUb1Izq
V0qJ6q6ZqY7q7qV5qUUq66qJq6|30 14 22 46YRLRqaRgng
V0qJ6q6ZqY7q7qVqVhg6qjj|11 12 20 46qiAQYR8Gzq
V0qJ6q6ZqY7q7qiqVU5j6Wqj|22 12 20 AQZQ8Ozs1Gve|19 12 18 9Hzs46y-29xf|17 12 19 46zsAQy-QZgZ
V0qJ6q6ZqY7q7qir54qJ3r66|29 15 28 AQy-46ZQ3AnX
V0qJ6q6ZqY7q7qirH5q6TqW6|17 12 15 AQogQZgZ46y-|17 12 16 46y-AQogQZgZ|8 12 17 AIy-46mW8Ozy
V0qJ6qJ3s9KqiqHUqW8jj6|130 11 13 45xqr_pZSZgR|0 11 28 4DjSD6xVEMSM|-187 11 28 4CgRCDjSD6xV
V0qJ6qJ6JqLq9K5KqVr5q6G6qJ|-71 11 23 BRph1Ivg3JwU|-73 11 28 1IvgBRph3JwU|-152 11 23 1GphBRvgAIxq
V0qJ6qJ6JrZK557i8r4qJ6Jqj|-74 13 16 SZzhBRjd1Ixq
V0qJ6qJ6JrZV57k8qTHqJ6JqW6|-64 13 21 BRjd1Ixq46ha
V0qJ6qJ6qlq9K55uJJ|-96 14 21 46UL3LxjBJvg
V0qJ6qJ6qlq9K5Gu6r6|7 12 20 45og1IVqBRpZ
V0qJ6qJ6qlq9K5r5sJGqW|-62 13 21 FVtlBRvg1Iph
V0qJ6qJ6qlq9K5sIij6W|-80 13 26 1IscBRzs3Jvg
V0qJ6qJ6qlq9K5shqTr66|-40 11 13 BJpZSZy-46qh|-46 11 15 Sajd1Iph46vg|-54 11 24 3CpZSZogBRy-
V0qJ6qJ6qlqX7m5qhU5jjWq6|33 12 23 XgngBJzs1Ixf|22 12 21 1IgRSaRXIXjZ|17 12 18 SajZ46zs1IZI
V0qJ6qJ6qlqX7m5qhijgWj|34 12 18 46-lXgng1Irj
V0qJ6qJ6s9K551q8sjJq6|-182 16 31 45vgQryqagpg
V0qJ6qJWqLKq7qIqiij6TWj|33 14 20 8OmWBJqa2Knf
V0qJ6qJgq8q9KqiqHrJq6j|770 15 21 1G-jBJy-AIgq
V0qJ6qJgq8qXq9VqHrJq6j|790 15 18 1G-q46y-XCpZ
V0qJ6qJq9lqXh5Viqj6Wq6|50 13 25 46phBRaRLRwp
V0qJ6qJq9lqXq5ViHqJ3Wq66|51 11 17 46-j54zYAIy-|46 11 16 BJ-j46zq1Iy-|34 11 23 8O-jBJzq46y-
V0qJ6qJqZs4U5LiqW666q6q6|30 11 15 cLzh46ZT54TJ|3 11 21 FVtl3dxjcSji|-6 11 23 cSZTJ5rbSIgY
V0qJ6qJr8Zkq5ViHqJ6Wq6|42 13 20 OHwn46-j54zY
V0qJ6qJr8Zkqi5VHqJj6j|90 13 22 BRaRSaph46nX
V0qJ6qJr8ZkqiiH5q6W6q6|49 14 19 AI-jBRnXOAwn
V0qJ6qJr8g9KqiqHrJq6j|141 14 22 AIPW46phBR-j
V0qJ6qJr8gXq9VqHrJq6j|121 16 25 AIPqBRaRIRme
V0qJ6qJr8h9Kqisjq6|190 13 17 46PgBRaRLRga
V0qJ6qJr8hXq9Vsjq6|187 13 25 46ogXQpZSZzh
V0qJ6qJr8q947qisjq6|115 15 17 LRaR46ogBJ-j
V0qJ6qJr8q9HqisjrJ|-42 13 23 LapZQCzhaLtl
V0qJ6qJr8q9Iqisj6|11 14 35 LaxcBRcE3dsk
V0qJ6qJr8q9KGqIqVqj6qJ|48 12 17 BRvpAIxj46UL
V0qJ6qJr8q9KRq5qHrJq6J|900 15 18 LV-jQryrBRgR
V0qJ6qJr8q9Khisjq6|87 14 17 LaWQaQpZSZxZ
V0qJ6qJr8q9KiiqHqJjq6|70 12 22 BRaR46-j54ph
V0qJ6qJr8q9Kq5V5rjW6|223 13 20 QHvgBRaRLRgR
V0qJ6qJr8q9Kq5VqHqWWq6|219 15 18 QX-qBRgRLRuv
V0qJ6qJr8q9KqV5qHr66q6|130 14 22 QZ-qZHqkBJzq
V0qJ6qJr8q9Kqi5q4rJ6j|146 12 20 BRaRLR
V0qJ6qJr8q9Kqi5qIqj66|172 15 19 BRvg1IbSLc-l
V0qJ6qJr8q9Kqi5qhqW6r6|179 12 27 LaxqBRphQryx
V0qJ6qJr8q9Kqi5sR6qJ|232 15 26 SbpZQZ-j1IjZ
V0qJ6qJr8q9KqiEhrJq6J|976 15 18 QryrLcry1I-j
V0qJ6qJr8q9KqiIhrJJW|227 15 29 BRaR2czqcqxq
V0qJ6qJr8q9KqiVUrJWJ|137 14 17 BRaR46zqAI-j
V0qJ6qJr8q9KqiiHqJjq6|75 13 23 BRaR46phLRwp
V0qJ6qJr8q9Kqiq54qWWq6|151 14 15 46wnAI-jLcpZ
V0qJ6qJr8q9KqiqH3r6q6j|78 13 25 46-jBRy-54zy
V0qJ6qJr8q9KqiqH5qj6q6|38 13 15 BRaRLR-j46gR
V0qJ6qJr8q9KqiqHRqWq6J|119 12 23 1IphBRwUIZjx
V0qJ6qJr8q9KqiqHVqW6j|177 15 18 BRphAI-q3Hxp
V0qJ6qJr8q9KqiqHiqJJW|68 12 18 BRaRAIRJ46ph
V0qJ6qJr8q9KqiqHq4q6q6q6|112 13 20 46phBRaRLRlU
V0qJ6qJr8q9KqiqHq5q6WJ|62 12 26 BRaRLR-jRgng
V0qJ6qJr8q9KqiqHrEq6J|109 13 19 46phBRgRLRaR
V0qJ6qJr8q9KqiqHrGq6j|41 16 22 BRaRLR-jRgpg
V0qJ6qJr8q9KqiqHrHq6q6|103 12 19 1IqkFVzqEMph
V0qJ6qJr8q9KqiqVqj1qW|113 11 15 BRwU46vpAI-j|112 11 15 46-jBRvg54wU|102 11 15 1I-jBRwURZsk
V0qJ6qJr8q9KqiqVqj3r6|34 13 17 BRaRLR-j1Iy-
V0qJ6qJr8q9KqirEqJqW|174 12 26 1Izq46phIZqx
V0qJ6qJr8q9Kqishq6|418 17 27 La-lBRphaJog
V0qJ6qJr8q9Kqisj|468 15 25 La-l1IphaLzq
V0qJ6qJr8qH7q9Vsjq6|47 17 31 LRaR46ogXQ-j
V0qJ6qJr8qXRMVqHrJq6J|849 15 17 LVgRAIRXBRXI
V0qJ6qJr8qXh95sjqW|87 14 20 46meXCqiBRYR
V0qJ6qJr8qXh9Vsjq6|102 14 25 LaxcBRcE3LEL
V0qJ6qJr8qXi9VqHqJjq6|72 14 18 46gRLRaRXQog
V0qJ6qJr8qXq5VqH5q6W6q6|-792 14 18 3CXP46-q53gR|-802 14 21 46wU54zqFNUd|-812 14 21 1IXPIC-j46wp
V0qJ6qJr8qXq93IqHrJq6j|61 13 19 AI-jBRaRSajS
V0qJ6qJr8qXq95qh5qW6qJ|48 13 18 46wp54-jAIga
V0qJ6qJr8qXq95r5qW3qW|19 16 31 Xpvp46-j3Cqi
V0qJ6qJr8qXq95sj|110 13 21 AI-jSajZBRYR
V0qJ6qJr8qXq9I5qHr66q6|165 14 27 LameagxcX5ng
V0qJ6qJr8qXq9V5q4rJ6j|64 14 25 BJphSbmeXOwb
V0qJ6qJr8qXq9VEhrJq6J|897 15 19 LcgRXQrjcLph
V0qJ6qJr8qXq9VIhrJJW|170 15 30 BRgRLRaR3Rxj
V0qJ6qJr8qXq9VVUrJWJ|101 14 19 46-qAIqkBRzq
V0qJ6qJr8qXq9Vq54qWWq6|117 12 18 AIzhBR-q1BaR
V0qJ6qJr8qXq9VqH3r6q6j|88 13 22 46-qAIqkBRhq
V0qJ6qJr8qXq9VqH5qj6q6|52 16 23 BRaR46wpXgpg
V0qJ6qJr8qXq9VqHRqWq6J|85 12 14 AIzY46-q54me
V0qJ6qJr8qXq9VqHVqW6j|132 15 27 BRmeXQph46-q
V0qJ6qJr8qXq9VqHiqJJW|48 13 17 AImeXQph46zs
V0qJ6qJr8qXq9VqHq4q6q6q6|132 12 21 BJphJRwpXgpg
V0qJ6qJr8qXq9VqHq5q6WJ|89 15 18 46-qBRaRLRme
V0qJ6qJr8qXq9VqHrEq6J|120 12 22 46-j54meX5
V0qJ6qJr8qXq9VqHrGq6j|48 13 18 46-j54phBRaR
V0qJ6qJr8qXq9VqHrHq6q6|51 14 24 1IqkBRaRLRgR
V0qJ6qJr8qXq9Vshq6|181 15 21 LaogXQpZSZqZ
V0qJ6qJr8qXq9Vsj|152 12 15 XOvg46-jOgpg
V0qJ6qJr8qXqIr5qW1qW6|26 13 14 46-j3Cvg53qi
V0qJ6qJr8qXqiiI5q66J6q6|29 13 15 BRaR3R-j46gY
V0qJ6qJr8qXqiiIqJW6q6|-5 13 24 46wUBJUd8Orj
V0qJ6qJsM4qk5LqUqJ6q6q6|52 13 23 ZhxhQryqrHqy
V0qJ6qJsM57ujq6|114 14 20 46ogBJ-j54ph
V0qJ6qJsMIqlEsJ6qJ|26 12 35 BRcE3dskQryx
V0qJ6qJsMIqlr4qW6r6|349 15 27 arxqr_pZQCwi
V0qJ6qJsMKqGILhUqWq6j6|161 13 19 crYD45xqr_pZ
V0qJ6qJsMKql5qhqR6qJW|179 10 17 BRvg46bS2TpZ|109 10 24 46qaBRaWSajS|65 10 21 QryxBRvg46ga
V0qJ6qJsMqHX5LqUqJ6q6q6|-2 15 19 QXogZgngXJjZ
V0qJ6qJsMqVK5LhUjJ6q6q6|54 13 18 Q5jZ5XwnBJzq
V0qJ6qJsMr45Lhr66q6q6|160 12 23 cryr3LryQZ
V0qJ6qJskq9I8Ehr66q6J|182 15 23 aLcqSasc46wp
V0qJ6qJskq9I8iHqJW6q6|171 12 22 Xgng46ZS54-j|163 12 21 agxcX5ng1Ick|143 12 23 XOxcaLcq46ZS
V0qJ6qJth9K5LiUq666q6q6|19 14 34 ZgngXJjZcLzh
V0qJ6qJth9VLiUj666q6q6|16 14 17 XJjZcLzh46ZT
V0qJ6qLsMHqisjrJ|-123 13 17 BRaRQJSYCRvg
V0qJ6qMr8qVhrIUIJ666WJq6|-4 13 21 LazY46xhBRYR
V0qJ6qMr8qXqiqHUqWq6q6|-13 15 17 BJpZ1BtlAIwi
V0qJ6qMsihGLqIUIJ666WJj6|-2 11 20 46y-67zyDTSL|-62 11 22 AIy-46zyBRSJ|-107 11 21 DTy-1IzyBJSJ
V0qJ6qMsihlqI3HIJ666WJj6|5 13 15 BRSJaJxo9Hy-
V0qJ6qMthiLiUIJ666WJq6|-7 14 20 cNzhBJgYN6y-
V0qJ6qW6qk9qIqIsj6qJ|-68 13 23 BRzh3JTMFMvg
V0qJ6qmqY7qIqVsj6|-45 13 17 L6-jBJzPAIPY|-53 13 27 LRoYRHYQHRzY|-443 13 25 LarjAQjaQZxZ
V0qJ6qmqY7qgq5qVqj6qW|18 12 16 FNUdAQqiBRvp
V0qJ6qmqY7qgq5shqJ6|30 13 17 AQogQZgZ46qi
V0qJ6qmqY7ri5qUqj6qJ|35 15 25 BR-j46YRLRqa
V0qJ6qmqY7ri5rHq66rW|13 14 19 46qiAQZR54vg
V0qJ6qmqY7s55qHr66q6|-10 14 21 BJwi46xp1Bzq
V0qJ6qmqY7s5GqhqJqWj|34 12 18 AQog3HxfBJvp
V0qJ6qmqY7s5qVUq66rW|22 15 18 46sk8OzsOWy-
V0qJ6qmqY7s5r54qJ6rJ|26 15 17 AQZRCKoYKRYR
V0qJ6qmqY7s5rH5q6Wqj|19 18 24 46zsBRy-AQog
V0qJ6qmqY7s5rVq6TqW|19 13 21 BR-j46ogAQZQ
V0qJ6qmqY7uU5qgqW6|19 14 17 BRpZAQog46y-
V0qJWqMKqKs55r4qJ6rJ|-30 12 14 BJoY6Lvg46tl
V0qJi666sMKuj|-84 13 14 29-j1IzP3HPI
V0qJj6JqKqmKgisjr6|3 11 17 6L-jLay-arxq|-14 11 17 BR-qRatl6Lvg|-36 11 19 3HxjBRvg6LgR
V0qJjWs39Kqisjr6|-19 12 20 AIPW6L-jLay-
V0qJjWs3Xq9Vsjr6|-91 10 17 29-q9ay-XJ|-131 10 19 6LogXO-jAIPq|-142 10 18 AIPW6LogXC-j
V0qJq666qK3qkqi7qHIqW6q66|49 12 17 3Jxp1B-q6Crj
V0qJq666qK9qkqiqUUq66qJq6|19 15 26 2TwU3HxpFNUd
V0qJq666qKr57qG9rHqJ6r66|-10 12 18 IRYP2BPB3BjZ|-24 12 25 2cogZHtlcjxj|-47 12 22 6LjZSZxZIRYP
V0qJq666qZqX77s54Iq3Wq66|73 12 15 6CgP46pZQZPJ|60 12 20 6LgP1IPJ3JzP|44 12 22 RZga1IzP6C-q
V0qJq666qkqM5uj6|28 14 23 KRzh6L-j46y-
V0qJq666sM7qX47qV5qW6rJ|42 13 14 Yhoh6Lvg46zq|1 13 20 6LhYRYzY46nf|-7 13 19 QZiZYhoh6Lha
V0qJq666sM7sgqj6r6|28 11 17 FNxq2K|27 11 17 1I-j6Ly-46wU|16 11 13 6L-j46y-54tl
V0qJq669qKr7qi73q4I5qJ66j6|38 11 13 DTjaTa-l6Lzq|8 11 23 6LjaRa-q2Tqk|-8 11 22 3HjaHn-qCXuv
V0qJq66ZqkT77rIqV4qW6qj6|50 14 16 1By-8GPq9PpZ
V0qJq66Zqki7t54qJ6rJ|23 13 18 6Lzq46y-3Ame
V0qJq66Zqkk7qiIqV4qJ66r6|43 12 14 2Tzq6Ly-46vp|43 12 16 6Lzq2Ty-46vp|41 12 19 3Aog6LjS2Tzq
V0qJq66Zqkk7qiqVU5j6Wqj|16 12 21 6LZQ8Ozs1Gy-|8 12 21 3OZQOQwiQOnX|7 12 19 8Ozs6Ly-46ZQ
V0qJq66Zqkk7qir54qJ3r66|19 13 15 6Ly-46ZQ3Ame
V0qJq66Zqkk7qirH5q6TqW6|39 15 23 QZjZCSZf6Cy-
V0qJq66Zqkk7rIqV4qT6qj6|59 13 20 6NpZ46y-1B
V0qJq66Zqkq7qhrVq6TqW6|26 13 23 6LZf46vg1Iy-
V0qJq6JMqKKkqiqhijgWj|25 11 17 6Cph1Iqa46-q|20 11 15 1Iqi6LpZQZiZ|-4 11 21 BJqi1I-q6Cy-
V0qJq6JqKqmKqG55sW6r6|0 16 19 QZ-jBRaRIRYP
V0qJq6JqKqmKqGIEsJqWJ|19 13 24 3LckBRaRIRYR
V0qJq6JqKqmKqGIr4qWr66|30 14 19 BRaRSapZQXwp
V0qJq6JqKrKqG95r4qJ6r66|-8 15 21 BRaRIRYP2BjZ
V0qJq6JsMqk47qiqjrJ|33 15 20 BRphYhoh6Lzq
V0qJq6mqkirIsW6|-5 12 15 3OogOQwiQA-q
V0qJq6mqkkqirijgqW|26 15 18 CKvg6Cqa1Iph
V0qJq6mqkkr55r4qJ6rJ|15 14 18 QZjZ6Lvg46zq
V0qJq6mqkkrIqHUqWq6q6|27 13 22 1IzPIZy-8GPh
V0qJq6mqkktU5qgqW6|38 14 21 BRvg1Iy-9Hzy
V0qJq6mqks45sW6rJ|16 16 30 6Lvg46Zf1Izq
V0qJq6mrikqIsW6|-129 12 15 3Oog6LwiLavp|-144 12 20 1I-q3OvgOQwi|-155 12 19 3AtdUd-jAQwi
V0qJq6mrikriqj6|-116 14 14 1GwU6L-jGQUi
V0qJq6mrk5Tu6qW|-69 13 23 EnvpFNUd6Lqa
V0qJq6mrkgq5qVqj6qW|-120 11 23 3HqiHnvp1I-q|-160 11 19 FNUb3HqiHnvp|-161 11 16 QZgZ3H-j1Iqi
V0qJqJ66qkqKqMKGqhqHqJ6j|87 13 28 EUbk1ImeXOnX
V0qJqJ6WmkkqiqUUq66qJq6|16 13 22 6LgPJXwpXpxp|9 13 24 AIqaRaga3Cxq|-1 13 19 6Cwp46gP2Tqi
V0qJqJ6qXqZ47q5Vr4jWq6q6|-90 12 22 QHmWAIRH8HpZ|-94 12 25 AIXQIRQJ3JpZ|-115 12 24 QZjZSZwn6LnZ
V0qJqJ6qXqZ47qV5r4qJ6q6q6|-127 14 25 SZnXQHmWAIWO
V0qJqJ6qXqZKqGIr4qWr66|29 13 15 6Ly-46phAIYf
V0qJqJ6qXqZKqiqHUqWq6q6|6 12 18 6LzYFNph46me
V0qJqJ6qXqZKqiqIUq6JrJ|4 13 15 QHpZ6LzhSZgZ
V0qJqJ6qXqZKqir4qTr66|29 12 17 6Log46phFNmW
V0qJqJ6qZqg7tIqjqW|-56 11 19 DTRs1Iog6LpZ|-59 11 16 1IRsDTsI9IpZ|-78 11 16 8ORs1IphDTvg
V0qJqJ6qZqk7qVqVUq66rW|156 14 18 Saj-AIqi1Bnf
V0qJqJ6qZqk7qVr5Vj6W|76 12 20 1IoYSZiZJXvg|55 12 17 SaoYAIvg6Lsc|38 12 27 1BoY6LYRLRvg
V0qJqJ6qZqk7r5iqgjq6|158 13 24 SbnE3dskbkzs
V0qJqJ6qZqk7s5Vq3WqJ|90 16 21 6LoYRZiZSZnZ
V0qJqJ6qZqkqiqUqj6qJ|13 13 18 AI-jFNqaRaga
V0qJqJ6qZqkqiqgqj6r6|11 15 17 1Iog3Lvp2Tpz
V0qJqJ6qZqkqirHq66rW|24 13 15 FNvg6LgPJXwp
V0qJqJ6qZqkqirHqJ6rJ|17 14 21 6Lzh46y-2cwU
V0qJqJ6qZqktHt6|-58 13 21 AQpZ6LwU1Iqi
V0qJqJ6sM37qisjr6|-1 10 17 6LvgLRgR2KRg|-66 10 21 FNxV3CVq6Lvg|-68 10 31 8Ovg
V0qJqJ6sM57t4qWrJ|-58 12 24 6LjS3RSj1Izq
V0qJqJ6sM75sHr6qJ|-86 11 15 QX-j1Iwp6Cme|-88 11 17 6CgWQHrb1Bqi|-109 11 22 AI-j6Cqa46zq
V0qJqJ6sM77q5s5Wq3qW|113 12 15 QXoY6CYRCRxf
V0qJqJ6sM77qV5qIqj66|21 13 20 QH-jSZaR3RgZ
V0qJqJ6sM77sIijgqW|46 12 17 1IpZSZnXQHXP|42 12 17 QHpZSamW|35 12 21 SapZQH-l6LmW
V0qJqJ6sX3q9sjr6|109 12 20 6Lqi46-jAQzq|21 12 13 DLSn6Cqi46oY|14 12 19 X5qiAQzP1IPI
V0qJqJ6sX7q9Viq4WjrJ|-6 11 19 RaeXajxj1Iog|-31 11 18 XJpZRaZSJCx3|-50 11 22 XQaR6Lvg46jS
V0qJqJ9sXqV4sW6rW|80 11 18 RYqaCLZP8Gx3|72 11 14 6LYR46vgLRqa|38 11 19 AQZj6LYR3RxR
V0qJqJ9sXqhrVq6Wqj|104 13 22 AQZf6Lzs1Iy-
V0qJqJ9sXqi73q5IqJ66qJ|26 12 17 6LgYAIvg46me
V0qJqJZq7Xs55qHr66q6|-19 15 19 6Lwi46rj1B-q
V0qJqJZq7Xs55r4qJ6rJ|-26 15 22 6LzhAQogQZgZ
V0qJqJZqkq7qiGq4r6qJ6|40 11 19 AQqi6L-j46zq|32 11 18 6LgP1Gqi46zq|0 11 20 8Otl6Lqi46zh
V0qJqJZqkq7rIq5ijW6|60 14 23 FV-jVdjdCSds
V0qJqJZqkq7rIqV4qW6r6|48 14 19 AQpZ6NzP1By-
V0qJqJZqkq7rIr5qW3qW|70 13 17 FVvgRZgaVdar
V0qJqJZs5Xq5sj6|-74 12 17 3Rwi6NvgROzh
V0qJqW6qMr75s4rJq6|-114 11 15 1ImeIZga6LaJ|-175 11 20 JCxV45zY34V4|-176 11 22 6LscFNphJQzs
V0qJqW6qkq9KqGIr4qWr66|-101 14 18 BJpZSZjZ1Iog
V0qJqW6s9K5Eu6qW|-97 12 23 45pZQZ-q1Isc
V0qJqW6s9K5isjW|5 12 28 QXogXOxV45zY
V0qJqW6s9K5qIsj6|-51 13 22 QZxV45-q
V0qJqW6s9K5qisW6|-4 13 14 3Cvg6LbSCSxq
V0qJqW6s9K5r5sJJ|3 14 14 FVvg1IpZQZgR
V0qJqW6s9K5s4rJq6|-42 13 26 BRxV45ph6LwU
V0qJqW6s9K5s5qjJ|-42 13 21 BRpZSZgZQXvg
V0qJqW6s9K5shqWrJ|-39 13 22 1IogBRzP6CpZ
V0qJqW6s9K5uUrJ|1 13 17 1Iqk3dogBRph
V0qJqW6s9KqiqHrJ6j|92 11 13 6L-jBRgR|45 11 19 1I-j6LzYBJtl|4 11 17 3C-j6LzYAIph
V0qJqW6sX5Emsj6qW|-34 13 18 45-j6LVl1IzP|-95 13 20 4C-j6LVl1IzP|-726 13 27 EMTMZryr3L-j
V0qJqWq9Xs5Vs3WqJ|-37 10 18 6LoYBJaSLBpZ|-52 10 19 6CoYBJnE76EL|-86 10 20 KSnS6Lxj1ISL
V0qJqWq9rVsIqj6|-80 13 23 3dskdC-j1IwU
V0qJqWqZr5uW|-30 12 17 JSrbSLqa6Nzq|-189 12 16 JC-j1IvgCXwp|-202 12 16 JQvgQXqa1I
V0qJqWqZr7qIrijj|-1 12 16 6Lzs46vg54-j|-20 12 22 FNzs6L-j46y-|-23 12 20 1Izs6L-j46y-
V0qJqWqZr7qVqVqj6|6 12 15 6LwUFNUL3Lqi|-8 12 25 SagYFNxo6Lvg|-11 12 20 3Csk6LwUFNUL
V0qJqWqZr7qVr5qW6|-9 12 20 SZiZ6Lzh46-q|-12 12 20 1Izq6LmeSZiZ|-15 12 22 6LZSJS-j1IjS
V0qJqWqZr7qir4qWrJ|-18 12 15 1IzY6Ly-46zy|-26 12 16 AQzY1IphJCy-|-61 12 24 6CpZSZxZ46wi
V0qJqWqkqMqVVs6W|102 14 19 QXogXCpZBRaS
V0qJqWqkqMr55sW6|-75 11 19 QHmW8GnX1Iog|-79 11 19 QC-jBRaSAQog|-98 11 18 Q5-jBRaSAQog
V0qJqWrmkqiqIUj6JrJ|143 12 13 BJve6LeYAQxW|134 12 20 1IzP6Cve8GPI|105 12 22 6LjSBRaR46zq
V0qJqWsIKuW|-665 13 19 1GvgGQqa6Lrj|-713 13 17 6Lvg3CqaCQwi|-733 13 19 3CqaCQoY6Lvg
V0qJqWsMHqiqHrJq6q6|-257 12 20 BJSj1IpZQHwi|-258 12 22 1ISjBJpZQHtl|-330 12 23 QZSjZgpg1IwU
V0qJqWsMHxJ|-109 12 28 Qryr3dr-dZqi
V0qJqWsMKq5Vs6W|139 14 24 QXogXOveBRaR
V0qJqWsMKqGIsjr6|47 14 22 6LphAI-jBRaR
V0qJqWsMKqIrIqJJ|-4 12 14 6L-jSapZQCjp|-11 12 16 3C-qQHqkBJzq|-17 12 16 QHvg6L-j3CpZ
V0qJqWsMKqV5sW6|78 14 18 SZzYBJ-j6Log
V0qJqWsMKqVqVqj6|-31 14 17 SZgZQXwp3CpX
V0qJqWsMKqVr5qW6|-22 12 16 SZiZQC-j6Lzh|-44 12 17 QJ-jSZiZ6Lzh|-66 12 19 QXogXJzhSZiZ
V0qJqWsMKqi5sW6|80 13 25 Sb-j1IvgIZgW
V0qJqWsMKqiqHrJq6|16 16 23 6L-jBJzY46ph
V0qJqWsMKqiqIqjJ|37 13 23 BRpZSZgZQXwp
V0qJqWsMKqir4qWrJ|0 15 19 1IvgBJgWQHzP
V0qJqWsMKsHIqjq6|-13 12 17 QH-j1IpZSZiZ|-13 12 21 1I-jBRpZSZiZ|-25 12 22 BRpZSZiZQHgW
V0qJqWsMKsIijj|55 12 16 1IpZSZnXQHXP|28 12 18 QHpZ1IZRICmW|25 12 16 BRpZSZgZQH-j
V0qJqWsMKtIqgqW|42 14 17 BRog1IpZSZnX
V0qJqWsMrKq4u6|20 12 22 QHphahxh6Lvg
V0qJqWskq5VqHqJjq6|-794 15 23 BJzPAIPq6LpZ|-794 15 19 6LXP46nf54|-810 15 23 1IgRICoYCRYR
V0qJqWskq5t6|-668 15 21 6Lph46-j54qi|-697 15 23 3Cme6LphBRsk|-706 15 19 BRpZSZ-j6LjZ
V0qJqWskq93Isjr6|17 14 16 6LogXCpZLaZS
V0qJqWskq95qIqjJ|-2 13 18 XCvg6L-j1IpZ|-26 13 14 XJvg6L-j46sk|-44 13 22 X5vg1IskFNzs
V0qJqWskq95qhqjqW|35 14 15 6L-j1Iph46qa
V0qJqWskq9IqVqj6|-56 12 19 XJqaSZgZJXvg|-130 12 17 XCZSBJ-j1BSJ|-151 12 20 X5ZS6C-j
V0qJqWskq9V5rjW6|272 13 28 Sb-jBRaR3Rvg
V0qJqWskq9VqHrJq6|33 15 21 6L-j46jS54Sh
V0qJqWskq9VqIqW6J|155 13 16 XO-jBJveAQzP
V0qJqWskq9VqIqjJ|-25 13 21 XCpZ6LZSLaxc|-27 13 16 XOpZSZxZ3L-j|-72 13 21 X5-j6LpZBRjS
V0qJqWskq9Vr4qWrJ|-3 13 23 BRmeRaeXajxj
V0qJqWskq9qVijj|-18 13 29 XCpZBJoYDTxo|-32 13 20 XJvg6LpZSZiZ|-38 13 22 X5pZSZiZBR-j
V0qJqWskq9r4Urjq6|22 12 18 BJsk1Izs6Cy-|8 12 19 Xgpg1Iqa6LwU|-8 12 21 1IgRSaRXIXjZ
V0qJqWskqIqHrJqW|-758 13 19 6LphAIwpBRsk|-766 13 23 AQph6Cwp46sk|-783 13 17 1IskBRzsRZph
V0qJqWskqVq4rWqJ|-794 15 19 SaoYAIwb6Lxp|-795 15 20 BRZS1IxpIS-j|-806 15 17 1IZSISeP8GPg
V0qJqWskqihrjq6|-728 14 17 6LphBRaRLR-j|-742 14 21 1IogBRph2Kzq|-761 14 21 BRaR3RpZSZ-j
V0qJqWskrhIqjqW|-763 13 17 3CpZBJZSJSqa|-765 13 15 6LpZSZgZ46sk|-779 13 17 BRpZSZgZ6L-j
V0qJqWskrhiqjq6|-761 12 16 6LpZSZxZ1IZd|-776 12 14 AI-jBJia6Lph|-777 12 16 6CpZSaoYAIwp
V0qJqZ6sX5qIsj6|-47 11 19 SZogBRzhZgvg|-134 11 17 1IZSISvg|-144 11 28 SavgBRxV45sc
V0qJqZ6sX5qisW6|-116 13 42 SbxV45pZ1Iog
V0qJqZsiuW|-98 12 15 1I-jBJwbEUbk|-106 12 24 DLqaLSxVEMVS|-107 12 17 BR-jAQqi1IoY
V0qJqZskqIqhqjqW|11 12 15 6L-j1IpZSZjZ|-5 12 19 DTsk6LzsAI-j|-5 12 18 BJskDTzs6Lph
V0qJqZskqVqVqj6|16 13 15 SagYAIZRBJvg|2 13 19 SZgZ6LwbLVbp|-4 13 19 BJqa6LvpSZgZ
V0qJqZskqVr5qW6|7 12 18 SZiZ6LzhBR-j|-1 12 19 BJvg1B-j6Lzh|-23 12 21 SaoY6L-q46vg
V0qJqZskqir4qWrJ|-9 13 22 6Lvg1IpZSZjZ|-10 13 24 1Ivg6LpZSZjZ|-15 13 22 BJvg6LpZ1Bzh
V0qJr96qkqXq55qHr66q6|-136 12 17 BRaRAIzY6Ltd|-143 12 17 1IwiBJtdUc-q|-149 12 18 BJtdUd-j2cwi
V0qJr96qkqXq55qIqj66|-92 12 19 CSZR6LzhBJgY
V0qJr9qkri5sW6|20 12 18 6L-j46qiBRYR
V0qJr9qks55sW6|-22 14 22 BJ-j6Lvg46wb
V0qJr9qks5qUr6qJ|31 14 20 BRwbAQqi6LgP
V0qJr9qks5qVqj6|21 13 19 6L-j46sk8OmW
V0qJr9qks5r5qW6|24 12 19 BRoY6LYRLR-j
V0qJr9sgq5sjqW|-117 15 19 AQog3H-j1Iqi
V0qJr9skq55sW6|-76 15 22 BRaR3R-q6Ltd
V0qJr9skq5irjj|-44 13 16 UcZRBJqaAI-q
V0qJr9skq5qUr6qJ|-133 12 25 AQZRFNtdUcqa|-139 12 16 FNtdUdqaBJwi|-159 12 22 Ucqa1IwiBJtl
V0qJr9skq5qVqj6|-97 15 18 FNqaCStdUd-j
V0qJr9skqIVs6W|-82 12 15 BRdURaph2Tvg|-88 12 23 UdpZBRaSAQog|-116 12 24 1IdUBRvgRaga
V0qJr9u55Xrj6W|-75 11 16 BRaSAQog1I_d|-92 11 21 1I-jBRaR3Rvg|-124 11 19 FVvgAI_dBJdV
V0qWJ6666kKYkIqi7q14IUW66q6JW|30 12 21 5JRI1IwpFN
V0qWJ666q7q8k75r7qHhq66q6q6|84 14 20 29mWPXgaLaka
V0qWJ6Wiq8qXsiqJJ|-1 11 15 BRme5JnX46-j|-17 11 16 1GmeAQnfBRwn|-24 11 20 AQvg5C-jSajS
V0qWJ6Wkq8irE5sJ66qW|-29 12 18 GPzP1IPIBIZ3
V0qWJ6Wkq8irEr5qJ66qW|-32 13 20 5C-j46ZxBRvg|-32 13 21 BRvg5C-j46Zx|-33 13 20 29-j5CZx46vg
V0qWJ6Wr8grE5sJ66qWJ|-27 11 13 AIPWBRvgLaga|-49 11 20 1IPIBIZ343vg|-80 11 24 1GPG2Gvg5C-q
V0qWJJ66kKYq57qi7q14IqJ66q6J|37 12 17 1BgW01wp5Cme|22 12 23 5C-q1BgW01tl|3 12 24 GOwp1BgWFVyw
V0qWJJ66kKYqKqV57q14IUW66q6JW|25 13 24 9PYR2lslIRwp
V0qWJJ6q7q8q75r7qHr64q6q6|56 13 17 9Pqk29mWPXga
V0qWJJ6q7q8q77sIV4gWqJj|25 14 24 2TjS1BzhBShT
V0qWJW6r8XX7q5qVij3WqJ|106 11 14 1BXP5JoY46YR|70 11 19 5JoY2cxoOXYQ|64 11 16 SaXP5JoY1BYR
V0qWJqJKq87qIqVsj6|-86 14 22 L6vgBJrbJSbS
V0qWJqkq8s55sW6|-4 10 15 CKvgBRYRKRwU|-12 10 21 AI-jBRqiCKvg|-16 10 20 9PvgCKYPGPgP
V0qWJs8XrI5sW6|-15 12 16 CKvg5XwUFNUd|-25 12 20 BJ-jEMvg5Eqa|-36 12 20 AIvgBRYRIRwU
V0qWJs8XrIrUq6rj|-8 12 17 CKvg5XpZ46qi|-25 12 21 9Hsk29zsCKy-|-28 12 18 AIvgBRYRIRpZ
V0qWJs8Xu45qjqj|5 12 20 BRpZAIzsEMy-
V0qWJs8rkqVqj3r6|145 13 14 XeveBJqiCSeP|130 13 25 CKqi9H-jBRzq|122 13 23 1IeX0unuIX-j
V0qWW66WXl7T77s35V4jWqJW6|39 13 17 2BPq5EpZLaoY
V0qWW66qKlq77s35V4jWqJj|30 12 16 29pZCKzq3Ay-
V0qWW6Jqk8k75qVrUq66rW|-5 11 18 PYvgKRgR5Cqa|-7 11 19 29RKDKYP8Gqi|-22 11 20 3OwpOHvgPXgW
V0qWW6jXl7kgq5qVUq66qWj|-10 15 19 5EvpFNUd29qi
V0qWW6jXl7kr5Gq5Uq66qWj|-2 15 21 5Eqi29zqLVbU
V0qWW6qXlq5qisj6|22 14 21 HQsk29-jEMnf
V0qWW6qXlq7gq5qVqj6qW|2 12 19 LaUdEUdkaktk
V0qWW6qXlq7r5Gq5qj6qW|4 12 18 CKqi29-jLVbU
V0qWW6qXlq7r5qVUq66rW|6 15 25 29wUCKqiFNUd
V0qWW6qXlq7r5r54qJ6rJ|-1 14 21 CKoYQZiZ5Czh
V0qWW6rYi7tUq6rj|-90 13 20 CKqiBRmW1Bzq|-91 13 28 EMqi8GmW5EpZ|-94 13 24 8GqiCKnf5CmW
V0qWW6rYk75qVsj6|14 12 15 CK-j29RKDKYP
V0qWW6rYk75rVs6W|-1 13 21 EMcULVqa5E-q
V0qWWJ6q7X8qKqV5r54q666rJ|8 12 17 5XwpXCYRKRzP
V0qWWJrLkIr5sJJ|-78 13 22 LazPAIRI3Hxq
V0qWWWq7X8sIGqhqJqWj|5 14 16 5Ctl2GvpBRog|-3 14 21 29qiAQtl1Iog|-9 14 16 2GqiGzyzBRoY
V0qWWWr8hXqIsjqW|-30 12 19 AIPgBRYRIRpZ|-56 12 19 5CPg46qiBRYR|-68 12 18 29qi1ImeBRYR
V0qWWWr8iXsiqJJ|-25 12 21 8GvgGPzP|-28 12 19 BRpZSame8GPG|-29 12 18 5C-jSajZ46vg
V0qWWq6Xl7uU5qgqW6|-1 16 21 29oYAQy-5Evg
V0qWWqklr3q5sjqW|1 11 16 CKqi29vpAQog|1 11 17 29qiCKvpAQog|-2 11 15 EMvgBRxp5Eyw
V0qWWqkls55sW6|4 15 23 CK-j29vg5Xwp
V0qWWqkls5rUq6rj|1 12 18 AQvgCKqa|1 12 13 29pZCKvg5Xqi|1 12 14 CKpZ29vg5Xqi
V0qWWqklsIrHqJrW|2 15 19 29wUCKqiAQzh
V0qWWrlkrIrHqJrW|-11 12 19 CKqi8GoYPYzY|-18 12 19 8GmW29WPGPu0|-20 12 16 29qaLazPaLy-
V0qWWrlktV4qWrJ|-11 12 19 8GoYPYzYAQpZ|-39 12 18 AIpZBRzh2cvp|-43 12 17 PXmeCKpZ8OeX
V0qWWrlkth5qjqj|10 14 20 29zsAQy-CKph
V0qWj66qIYqXsHrJq6|-7 12 24 1IzP5QPI9I-q
V0qWj66qK7LqXqV5qHUqJ6q6q6|-19 13 18 1BzY5CmW46y-
V0qWj66qKYqI7qVqUr66q6|-1 16 24 SZxZIRwU5CzP
V0qWj66qKYqI7qiqHqjJq6|16 11 16 IRaRLR-j1IzP|4 11 18 5Q-jIRzP2BPB|-26 11 18 5XzY46-q9PYf
V0qWj66qKYqIqeqUr66q6J|-11 16 19 IRwU5CULCLZQ
V0qWj66qKYqIqh7qHqjqWq6|15 12 14 IRph5QhaLaqi|10 12 19 5QZfQHpZahxh|-3 12 21 5CphIRsk46zs
V0qWj66qKYqKTi1rHq66qW6W|58 14 19 RYZYFNUd1Gme
V0qWj66qKYqKqV1qUIqJ66q6J|28 12 19 1GZx2T-jRYx3|24 12 20 2KYRIR-j1IZx|18 12 18 5CYR46-jIRzq
V0qWj66qKYqKqV1qUUq66qJJW|32 11 14 5Cqi46YRIRzq|22 11 15 RYZ343qa9Pwb|18 11 19 2KwURYqi5Cyw
V0qWj66qKYqKqV57q14IqJ66q6J|30 16 23 8GYQ1BgWFVwp
V0qWj66qKYqKqV57qHIUW66q6q6|53 13 23 2lsl5Xxf3Cme
V0qWj66qKYqKqV57qHIqJ36q66|36 11 18 5C-q1Gqb46YR|22 11 14 8GYQ9HgWHQZQ|21 11 13 EMtl5N-q46qb
V0qWj66qKYqXqErijgq6J|75 10 16 1G-j2KYWGQWo|39 10 16 5J-j1Gy-2K|34 10 17 FNYo1GvgGXov
V0qWj66qk8q57s5q4WWrW|36 11 17 5QoY46qi8OYR|28 11 20 8Ovg5QwU1IUd|10 11 20 5CqiCQoY46vp
V0qWj66qk8q77qV5r54q666rJ|18 12 17 QZiZ5XwpXpxp|9 12 18 1Ivg5CZQ46zq|6 12 20 5CZQ46YRKRnX
V0qWj66qk8q77qiGq5Uq66qWj|29 14 17 1IqiLVbSDLSk
V0qWj66qk8q77qiqIV4jJ6rJ|16 14 20 QZiZ5Jzh46y-
V0qWj66qk8q77qiqVI4q666rJ|29 13 24 1Ivp5JZQJQnX
V0qWj66qk8q77qir54qJ3r66|5 14 17 9Hy-29nf1Bwn
V0qWj66qk8q77sIV4gWqJj|27 15 19 5Jzq46y-3AnL
V0qWj66qk8qKqiGqhq66qWj|11 13 28 1IqiLVbkVktk
V0qWj66r8gKqeqUr66q6JJ|-9 15 26 1IwU5CULCLZQ
V0qWj66r8q557uW6|34 12 21 5QzP2BPB1BoY
V0qWj66r8q757tIjgqW|53 12 21 LRvg2K-j1Iy-|-160 12 18 FVqa2c-jVdtl|-168 12 19 1GqaQY-jLay-
V0qWj66r8q777eIrijgq6J|59 12 20 1IphRZsI9IwU
V0qWj66r8q777qIr5Vj6TqW|73 13 26 RZqiFNiZQZ-j
V0qWj66r8q77TqKq4IqjqWj|91 13 16 ahqhFNUd1Izq
V0qWj66r8q77TrUIqj6qJj|92 13 22 1IzqFNUd2Kvp|89 13 19 2Kzq1IveFNUb|89 13 20 FNUd2Kzq1Ive
V0qWj66r8q77qiqUUq66qJq6|21 11 17 1IwU2KqiQYzq|19 11 17 FNsk1IzsQYjS|16 11 14 QYwU5Xjp1Iqi
V0qWj66r8q77qir54q666rJ|23 13 17 1IzPQZiZ5Jvg
V0qWj66r8q7Hq557r5q66JrJ|52 12 21 5JSj1IXP|37 12 25 Ziri5JSjQXme|33 12 22 QXme5JSjZiri
V0qWj66r8q7KqI7qi5Ij66GqW|80 13 15 FNiZQZ-j1Iy-|59 13 21 5CiZQZ-jLBve|59 13 21 5JiZSZxqJC-l
V0qWj66r8qKTq1qUqj6qJ66|27 12 17 1IULELZR3RgR
V0qWj66r8qKTq1qUr66q666|-6 12 21 5CULCLzP1IZQ|-35 12 27 1IULIZL3Zoyp|-41 12 23 2KUL3LZLELgP
V0qWj66r8qKqe5qHqj66q6J|43 12 21 1IzP2BPIBIaR|15 12 17 RaZ343zY1IwU|10 12 14 LazP1IZRagPI
V0qWj66r8qKqh7qH5qW6qJq6|12 13 19 5QZfQXhaLawp|-1 13 25 1IhaRaZI3xyx|-5 13 20 3Hqi5ChaRaxf
V0qWj66r8qXqI7qiH5j66Jqj|82 12 20 FNzs1Iy-5JnX|76 12 18 1IzsFNy-5JnX|68 12 17 5CzsLBvp8O
V0qWj66sK87riVHWJ6rW|65 12 19 1Ivg5CgR3Rsk|36 12 22 DLvg2Ksk5CgR|25 12 17 5JvgRAsk1Izs
V0qWj66sK87rii4WJJrJ|54 12 18 1IzP2BxfRAPY
V0qWj66sKKq8r4554q666q6q6|21 16 21 1ImeXGnf5Czq
V0qWj6Wq7L7k5r5qHr66q6|-22 13 17 5EzP2BmWBPWP
V0qWj6WqY7T77qir54qJ6r66|30 13 19 2BmW5Ey-3APq
V0qWj6WqY7T77rIqV4qW6qj6|59 12 17 2BPB3BjSBAvg|54 12 19 1BPq5EmW9HpZ|35 12 18 1IPI9Iy-5Eph
V0qWj6WqY7i7t54qJ6rJ|33 11 15 5EoY46wpLapg|31 11 15 3OwpOQnXQIve|8 11 17 1IzP5Ey-3OjZ
V0qWj6WqY7k5r7qHGqW6q66|128 13 16 5Exp8GiN46yw
V0qWj6WqY7k5r7qHr64q6q6|76 11 20 5Eqk2czP1BPq|32 11 15 2Tqk1Bwb5Exp|30 11 20 FVqk2czP1BPq
V0qWj6WqY7k7qiqVU5j6Wqj|17 14 19 5EzsQZgZ1Iy-|14 14 21 9Hzs5EmW46y-|14 14 22 QZgZ5Ezs1Iy-
V0qWj6WqY7k7qir54qJ3r66|26 15 18 5Ey-46vp3AmW
V0qWj6WqY7k7s35V4jWqJj|29 14 17 3AzP1By-CSpZ
V0qWj6WqY7k7sIV4gWqJj|50 14 17 5EpZLazh46og
V0qWj6WqY7k7sVU5jgqW6|12 13 17 1IpZQZgZ5Ey-|10 13 20 5EpZQZgZ1Ivg|8 13 15 9HpZ5Ey-46mW
V0qWj6WqY7k7siH5q6TqW6|42 12 19 5Ey-46oYRZve
V0qWj6jVYrKisW6|-72 12 25 1I-jCSZS3xyx|-113 12 23 CSI929ZS3xyx|-189 12 21 VdvgCSIA3AZS
V0qWj6qXYqKr5q5hjWrJ|319 15 21 Raj-2Tvg1Bwn
V0qWj6rLg77t54qWr66|29 14 24 2Bxq3HPB1By-
V0qWj6rLq57qIsjJ|49 16 26 8OogOXgX1Ixf
V0qWj6rLq57qVsj6|48 13 14 RZ-j1IqiCSiZ
V0qWj6rLq57rGsJqW|62 13 19 1I-jCKqi5Qog|62 13 14 CKog5Qqi46vp|36 13 23 EM-j5Esk9HQH
V0qWj6rLq57s5qjW|21 15 23 CKqi5QoY46-j
V0qWj6rLq57t5qW6|25 13 19 CK-j5QoY46me
V0qWj6rLq57uhqJ|90 12 18 CSpf5QfQ3Oog
V0qWj6rLq75r7qHr66q6|77 13 19 1B-qBHqkLRga
V0qWj6rLq75t5qJJ|18 13 17 LR-jEMpZ5Eia
V0qWj6rLq75tHq6rj|15 14 17 LRqi1IpZ2TzY
V0qWj6rLq774siqjrJ|51 12 16 CKogLBSB1Bzq
V0qWj6rLq77Tq5qUr6qJ6|76 14 19 QZULELxZCKqa
V0qWj6rLq77Ts5HqJqWj|65 13 15 1IskFNULCLzs
V0qWj6rLq77Ts5qhqJ6|68 14 20 1IogCSqa2Kzq
V0qWj6rLq77qIIrHjJrW|125 13 23 QZxZ2TqiCKzP
V0qWj6rLq77qIr5Uj6rj|54 14 18 QXgXCKXP5Jqi
V0qWj6rLq77qV5r5qJ66|35 15 23 QZiZ1IvgRYzY
V0qWj6rLq77qV5rHq66rW|52 13 29 QZYR3RxZ1IZR
V0qWj6rLq77qVrI4q6JrJ|76 14 20 RZph1IiZQZsk
V0qWj6rLq77qVrijgqW|82 13 20 RZrbEM-j1Iph
V0qWj6rLq77qi5qHr66q6|74 12 18 LagaRa-qEMZQ
V0qWj6rLq77qiGq5qj6qW|79 13 25 QZgZ3H-jHnvp
V0qWj6rLq77qiGqVqW6qJ|35 12 24 1I-jQZiZ2cog
V0qWj6rLq77qiqUIqW6q6|53 12 16 CK-j1IzP5Jy-|51 12 15 8G-j1IjS3ASI|49 12 18 1I-jCKzP5Jy-
V0qWj6rLq77qiqVIqJ66|30 15 17 3A-jCKvp9Hnf
V0qWj6rLq77qir54qJ6rJ|21 14 22 1IoY2cYRLRZQ
V0qWj6rLq77qirH5q6Wqj|91 13 20 QZzs3OogZgvg
V0qWj6rLq77rIqV4qW6r6|46 13 19 EMzP2BPq1Iy-
V0qWj6rLq77s5i4WjrJ|46 16 17 1IpZQZiZ2czq
V0qWj6rLq77sIV4jWrJ|21 13 18 CKpZLawn1Izh
V0qWj6rLq77sV5Hq66rW|66 13 17 1IhZ2TZQCKnX
V0qWj6rLq77si54qJ6rJ|73 12 17 EMhZ5EzP1Iy-|65 12 21 1IhZEMzq5Ey-|57 12 19 8GhZ1Ivp2Tzh
V0qWj6rLq77siH5q6Wqj|76 11 12 1IzsCSnf5Jy-|49 11 17 EMzs1Iy-5EoY|42 11 20 FNjS3Arb1ISI
V0qWj6rLq77siVq6TqW|43 13 21 1IoYCSxW5CwU
V0qWj6rLq77tH5qgqW6|34 15 26 1IpZQZjZCSZI
V0qWj6rLq7hqKqHrJq6q6|51 17 26 2czqcTqP1IPI
V0qWj6rLq7qV57r54j6JrJ|61 14 26 CSjS5JSj1IXQ
V0qWj6rLq7qi5rHq6JrJ|77 12 24 QZskCSphFNzs
V0qWj6rLqIqesW6qj|55 14 22 1IZWLRqaRHWo|41 14 23 CKqa1IzPKRvg|26 14 21 3RZRLRwp1Ivg
V0qWj6rLqKqV5sW66|35 15 21 1I-j2cYRLRvg
V0qWj6rLqKqirHq66rW|17 13 22 1Ivg2Txf3A
V0qWj6rLs57qiHq666rJ|85 15 24 CSskFNzs1Iy-
V0qWj6rLs57rH5jJJqj|108 12 25 Zhzs1Iy-CSvg|98 12 23 1IzsZhy-CSvg|86 12 23 CSphFNzs1Iy-
V0qWj6sX8t54q6JrJ|30 11 14 1IzPEMy-5EpZ|27 11 19 EMzYRHYP1Iy-|8 11 14 CKnf5Cwn46zq
V0qWjJ6q7YqX7q3I5qIqj66qj|6 12 21 TahaBRaR2cYq
V0qWjJ6q7YqX7q3IqVHqJ6r66|9 11 18 BRaRIRYf8OmW|-15 11 23 TahaBRaRIRYf|-54 11 17 BJy-1GjUJRaR
V0qWjJ6qlq7VqKqVUq666rJ|-25 13 24 BRzP1Iy-5CgZ|-43 13 24 1IzhZgvgBRy-|-82 13 22 5CgZBRzh1IZQ
V0qWjJqKYqIqVKqiqJ66|17 11 17 1GwpIRYRLRvg|10 11 21 5JwpJSpgBJgS|1 11 21 IRYR5XvgXgng
V0qWjJqKYqXq55qIqj66|92 14 17 BRqi5J-jSajZ
V0qWjJqKYqXqGIqHrJq6j|102 13 25 BRaRIRYfRZgq
V0qWjJqKYqXqI5q5qjJ6|43 16 19 SZxZ5CqiBRYR
V0qWjJqKYqXqI5r5qJ66|36 12 17 SZxZ1G-jBRme
V0qWjJqKYqXqIq5q5qJJW|108 13 20 BRpZ5XwpXpxp|84 13 18 FN-jSajZBRYR|72 13 23 5CpZSZiZBR-j
V0qWjJqKYqXqIqIVq6J6|81 14 20 BRYRIRhZSZ-j
V0qWjJqKYqXqIqIq4WJrj|61 14 17 SajZBRYR5QZf
V0qWjJqKYqXqIr5Hq66rW|7 13 16 3Axo5Cqi46zq
V0qWjJqKYqXqIrI4q6JrJ|30 15 25 SajZBRYRIRvg
V0qWjJqKYqXqIrijgqW|52 15 17 BRYRIRpZ5Xwp
V0qWjJqKYqXqV5qHr66q6|-4 13 29 SZxZBR-jRaZ3
V0qWjJqKYqXqi5q4rJ6j|49 13 28 SbxjBRaSLcpZ
V0qWjJqKYqXqiqHUqWq6q6|-1 12 20 BRjSRZzYZgYD
V0qWjJqKYqXqiqHrGq6j|70 13 23 BRphRZgv5Jog
V0qWjJqKYqXqiqHrHq6q6|32 12 27 BRpZLagaRaZS
V0qWjJqKYs51q5qjJ6qj|47 11 14 BRqi5CYRIR-j|40 11 20 5C-j46vg54Zh|40 11 19 1G-j5Cvp
V0qWjJqKYs51rHq66qjW|24 15 20 BRvg5CYRIRqi
V0qWjJqKYs547qHqjqWq6|26 14 24 BRYRIRph5QZf
V0qWjJqKYs547qVqW6rW|23 12 19 ahvgBRYRLRxh|20 12 23 1Gvg5Xwp|15 12 18 BRYRIRvg5Qha
V0qWjJqKYs547qiqJJrJ|32 12 20 BRYRIRph8Gha|21 12 20 8GphBRYRIRzq|18 12 24 5QphBRYRIRha
V0qWjJqk8q5qisj6|23 13 18 5Q-j3Cme46nX
V0qWjJqk8q5tGqWqW|22 13 17 1GiZ5QqiQCzq
V0qWjJqk8q75qVsj6|-2 14 17 9P-jPYvgKRgR
V0qWjJqk8q7r5qVUq66rW|24 15 22 1IqiBRvp5JZQ
V0qWjJqk8q7r5r54qJ6rJ|5 13 17 BRoY5CYRKRZQ
V0qWjJr8q7KqIqIHqJJqW|34 13 17 BRYRLRqaRbpZ|9 13 24 5Cqa1I-jBJzq|7 13 18 1IqaBJzq5C-j
V0qWjJr8q7KqIqIVq6J6|56 17 22 BRYRLR-j1Isk
V0qWjJr8q7KqIqIijJJ|56 13 15 1InfBRYRLRwn
V0qWjJr8q7KqIri3WjqW|76 13 22 BRl232YRLRvg
V0qWjJr8q7KqiqHUqWq6q6|-13 14 17 1IzY5CphBJy-
V0qWjJr8q7r5rHq66rW|19 12 18 BRvg1Isk2czs|17 12 17 QZjZ1Ivg5Xqi|-43 12 27 QYZR5XwpLRpX
V0qWjJr8q7rKq4IqjrW|62 11 18 BRhaLafpaLsk|60 11 16 1IskahohBRzs|47 11 18 ahqh1IzqBRy-
V0qWjjqY7k5sUr6qJ|-17 15 19 BJqa5EmW46-j
V0qWjjqY7kqi5r5qJ66|36 13 18 QZiZBRYRLRvg
V0qWjjqY7kqiqhUq6qWq6|31 13 17 5EpZQZxZBJZx
V0qWjjqY7kqiqhijjW|22 12 20 1Izs5Eph46wi
V0qWjjqY7kr5qIVq6J6|58 16 19 QZiZ1I-jBRzq
V0qWjjqY7kr5qVIqJ66|36 14 20 BRZQ5EzP1Ivp
V0qWjjqY7kr5qVUq66rW|17 16 27 BRsk5Ezs46y-
V0qWjjqY7kr5r54qJ6rJ|38 16 22 5Ezq46y-BRtl
V0qWjjqY7kr5rH5q6Wqj|39 13 18 QZjZBRzs5EZf
V0qWjjqY7ksIi4WjrJ|29 13 16 5EpZ9Hzq46y-
V0qWjjqY7ksVV4jWrJ|33 14 21 5Ewn46zqBRy-
V0qWjjqY7ksVh5Wq6qj|60 12 19 5EwnBRzsRZve
V0qWjjqY7ksiU5jjqj|17 14 16 9Hzs29y-5Ezy
V0qWjjqY7ktU5qgqW6|16 16 19 5Eog9HjSBRpZ
V0qWjqkYs55sW6|8 12 23 BRqi2Tvg1B-j|-6 12 18 CK-jBRqi5Cnf|-12 12 21 9PYPIPqi29-j
V0qWjrYq5v6|26 13 21 CKqi5QoY46-j
V0qWjrYq75uj|3 15 17 CKoY9P-jPYvg
V0qWjrYq7Iuj|-11 13 20 LRvgCK-jBJzP
V0qWjrYq7qVIsJJ|185 12 17 QZxZEMwn5EXP
V0qWjrYq7qirIqJJ|21 13 22 EMnf5Ewn1Izq
V0qWjrYq7qirUq6rj|24 18 24 1IpZQZjZBRZI
V0qWjrYq7qirijj|44 12 25 CSxW1IzsBRph
V0qWjrYq7r5qVqj6|28 18 24 BR-j1IqiCKvp
V0qWjrYq7r5r5qW6|16 16 26 BR-j1IoY2cYR
V0qWjrYq7r5rHqJrW|66 13 22 QZogZgvgEMtl
V0qWjrYq7rVqIqjJ|56 12 16 BRskCKzs5Cvg
V0qWjrYq7rVqhqjr6|57 11 15 EMsk1Iph3Hzs|41 11 25 BRqi8GzqEMnf|39 11 20 1IqiEMnf5Ewn
V0qWjrYq7sIijj|48 16 19 CSpZQZiZSZ-j
V0qWjrYq7sVhjs6|30 14 19 BRqiEMwn5Ezq
V0qWjrYq7siUq6rj|27 16 23 1IpZBRqiCKvp
V0qWjrYq7t5HqJrW|56 14 19 BRoYRZqa1IaS
V0qWjrYq7tI4qWrJ|13 14 25 BRpZ1IoYQZYR
V0qWjrYq7tU5qjqj|37 17 28 1IpZQZjZFVZI
V0qWjrYsHsjrW|90 13 14 BRqiCSZj1Izq
V0qWjrYsKqVUq66rW|56 12 17 Zgvg1IqaCKzh|20 12 22 3OwpZgvg1I|15 12 22 BRgZ1Ivg2Tjd
V0qWjrYu4Uq66qJq6|70 12 22 EMqa5Etl46zY|61 12 18 BRwUCKqaRax3|52 12 26 1IqaEMtlBJzY
V0qWjs8XrIr4qWrJ|-49 11 21 1IpZQZjZEMzq|-83 11 14 8GvgCKpZQZjZ|-85 11 18 EMpZQZxZDLzY
V0qWq666Jrk7557i8r4qJ6Jqj|26 12 19 2Tjd3Brj1Izs
V0qWq666qlqK755uJJ|-62 12 27 LaxVEMTM3UVU
V0qWq666qlqK75r5hrJJW|26 11 29 RZcUZgUL3LxV|4 11 22 FVcULaxj1Iga|-18 11 20 EM-jSajSRZ
V0qWq666qlqU7q37sj6r66|62 15 17 3Cwb1Ixq2KYK
V0qWq666qlqU7qKqVqj66rJ|56 11 24 3CgZ1BzqBSZS|38 11 17 1ISI9IxZ5JZi|28 11 18 1BSjZgvg5JzY
V0qWq666sK7551q8sjJq6|-53 12 25 EMTM3UVUaUvg|-128 12 26 4BphaJ-j34UM|-263 12 19 4CphaJTLCBrb
V0qWq66WqLKkr7qH5hjqJq6|172 15 21 1Iqiahzh2lsl
V0qWq66q8rXs34rJq6j|32 11 18 1Iph3CmW8O-j|24 11 20 8Ome1I-j3Cy-|23 11 23 3C-j1Iy-2ctl
V0qWq66qXLqVsIqj6|14 13 20 JSx343-j1Ivp
V0qWq66qXLqXqi5q4rJ6j|16 14 17 5CphSbwb46zq
V0qWq66qXLqXqiqHUqWq6q6|-7 13 16 1BpZAImW5Czq|-9 13 22 5CpZSZjZ46zh|-10 13 19 EMzY5Ey-1IpZ
V0qWq66qXLqXr5qIHqJJr6|63 12 18 SbwbJRqi|44 12 21 1IqaSbwbJRaS|10 12 18 5CbSJSjS46qa
V0qWq66qi8w6|-77 13 15 2K-jAQnf5Cwn|-142 13 24 DKskKSzs5Q-j|-234 13 24 3CKDCDsk2cvg
V0qWq66qk8qKqV5r5qJ66|17 14 20 5C-j46zqRYqY|15 14 17 AQ-jQZiZ5Xwp|13 14 18 9H-j5Jzq29y-
V0qWq66qk8qKqV5rHq66rW|13 13 19 AQqiQZiZ5Xvp
V0qWq66qk8qKqVrI4q6JrJ|13 13 16 5Cvg46pZ1Bzh
V0qWq66qk8qKqVrijgqW|26 14 18 RZ-j1Iy-5Qqi
V0qWq66qk8qKqiGqhqJqWj|27 12 16 AQog1IqiLVbS
V0qWq66qk8qKqir54qJ6rJ|12 15 17 5Czq46y-9Hnf
V0qWq66qk8qKqirH5q6Wqj|40 12 16 AQzsQZy-5Cnf
V0qWq66qk8qKsIV4jWrJ|19 16 23 AQpZ1IzqQZiZ
V0qWq66qk8qKsIhgr6j|18 12 19 AQqi1Izq5JpZ
V0qWq66qk8qKtH5qgqW6|12 13 15 5Cy-46nf9Pph
V0qWq66r8gI7ujr6|9 11 18 1B-j5JvgSajU|-14 11 19 AIRI1IPI9Iph|-16 11 23 2BPB3BoY5Q-j
V0qWq66r8qH7qisjq6|70 14 21 LRaR3RxjRKzP
V0qWq66r8qI4qksjrJ|47 13 21 3RpZahSh1Ivg
V0qWq66r8qI7qGtJr6|3 13 19 LR-jRHYf1Iy-
V0qWq66r8qI7qIsjJ|50 13 24 5QvgAI-jIRYR
V0qWq66r8qI7qisJJ|16 13 19 AIvgIRaRLR-j
V0qWq66r8qI7riqjJ|25 13 20 3RvgRJ-jAQqa
V0qWq66r8qI7sVqj6|72 14 25 LR-j1Izq2Tvg
V0qWq66r8qI7t4qWrJ|76 14 18 SajS3RSY5Qvg
V0qWq66r8qI7tIjj|28 15 31 3R-jROvg1Iph
V0qWq66r8qI7tUWrj|130 11 15 LRvg5Cph2K|106 11 18 5Cl-LR-j1Iph|101 11 16 FNqaAIvgIRpZ
V0qWq66r8qK3s5qjr6|-39 11 18 1ISnRZ-j5Qqi|-53 11 21 RZqi1IzP2BPI|-54 11 19 AQqi8GSnRZsk
V0qWq66r8qK4qisjrJ|35 14 23 5JpZLavpapwp
V0qWq66r8qK4sVqj3r66|36 12 23 5JhZ46vg54wU
V0qWq66r8qK4sVqjrW|-70 12 17 AQsk5JSj46zs|-70 12 16 FNsk5JSj46zs|-73 12 21 5JSj46sk54zs
V0qWq66r8qK5sIqj6|-61 13 30 Lc-j5Qqi1IzP
V0qWq66r8qK5siqW6|-80 12 20 La-j5CoY2Kvp
V0qWq66r8qK7GqIqVqj6qJ|98 15 23 Ravgahxh3hzh
V0qWq66r8qK7q5qVij6W|127 12 18 8Own1BXP5J-j
V0qWq66r8qK7q5qVqj3r6|104 12 17 1Bqi8OXO5JoY
V0qWq66r8qK7qI5r5qJ66|96 12 19 SZiZ5XwpXpxp
V0qWq66r8qK7qIVr5jW6|315 15 20 Sbkb1I-jRZzs
V0qWq66r8qK7qIqIijJJ|93 14 24 RZphAQzq5Jqj
V0qWq66r8qK7qIqhIqJJq6|206 14 28 RZgWZhmeSanf
V0qWq66r8qK7qIr5Hq66rW|45 13 20 RYjSYhvghqx3
V0qWq66r8qK7qIrijgqW|76 13 21 RZph1I-j5QwU
V0qWq66r8qK7qV5r4qJ6rJ|62 13 18 SZaR5XwpLRpX
V0qWq66r8qK7qVq5ijW6|68 11 19 1IzPSaoY8GPI|65 11 18 SaoYAIxo2Kwp|33 11 19 1BoYRYzY5Jvg
V0qWq66r8qK7qi5qIqj66|151 12 21 SbaSLcwbEUtl
V0qWq66r8qK7qiIr5q6J6|276 14 28 LaphaQvgQKzs|275 14 23 FVzsLaphaQcU|228 14 22 Ravg1Izs2K-q
V0qWq66r8qK7qiqH5qj6q6|74 14 19 RZgqAQsk1Izs
V0qWq66r8qK7qiqVHqJ6rJ|50 13 27 RajS5Qog1BSY
V0qWq66r8qK7qiqVqg6qJ|129 17 22 Ravg2czqcqxq
V0qWq66r8qK7qiqVqh6q6|76 16 22 AQ-j1Isk5Cxq
V0qWq66r8qK7rhI5qW6qJ|110 12 19 FNsk1Ieo2Kzs|108 12 17 5Qeo46skFNzs|98 12 25 1Ieo2KskFNzs
V0qWq66r8qK7s5q5Wq3qW|102 14 20 FVtd5Qph1Iog
V0qWq66r8qK7sVVq6TqW|70 12 17 1I-j2Ky-3BwU
V0qWq66r8qK7t5qhr6|132 12 23 2Kqi8GzqAQph
V0qWq66r8qKTq47qVqjqWj|93 14 21 AQZfahqhFNUb
V0qWq66r8qKUqKqH5qjqJq6|179 13 14 FNUl1ImeEUqi
V0qWq66r8qKqV57qHIqJ66q6|41 13 16 AI-l5JYR2lsl
V0qWq66r8qKqe5qHr66q6J|21 11 16 1IzP2BPIBIaS|5 11 20 2KaRLRzP1I-q|-5 11 18 RaZ343wU2cga
V0qWq66r8qKqh5sWrW|69 12 16 LaskAQZj5Czs|42 12 21 AQZfLask5Czs|14 12 21 RawUFNUL3Lqi
V0qWq66r8qKqh7qVVq6Wqj|92 16 23 AQZfahohFNzs
V0qWq66r8qKqhGsJqWj|73 13 20 LVbwAQZj5Csk|63 13 19 5JbJ3Jqi46vp|55 13 21 8GZj5JbJ3Jog
V0qWq66r8qKqhrVq6Wqj|101 14 23 AQZfQYfZ5Qzs
V0qWq66r8qKqi73q5IqJ66qJ|43 12 14 5CgY46-qRYqg
V0qWq66r8qKqiqUqj6qJ|30 11 20 AQ-j1Ime2Kqi|21 11 13 5XqiAIzh46rj|17 11 21 AI-j2Tme
V0qWq66r8qKqiqgqj6r6|20 13 21 AQ-jQYhq1Iy-
V0qWq66r8qKqirHqJ6rJ|16 12 20 5Jzh46y-2cwU|10 12 18 FNzh5Jvg46y-|8 12 20 1Izh5Jy-46og
V0qWq66r8qUq557sJ6rj|54 11 27 5JxWLBSB2BXP|26 11 13 1BSj5XjZLaqi|17 11 18 AIme8OwnOXSj
V0qWq66r8qUqkqVqj6rJ|53 14 14 5Qvg46ha3xgx
V0qWq66r8qVqkqVqj66|130 14 26 LchZai-jcrxq
V0qWq66r8qXGqKqH5qj6q66|84 12 25 FNUL3Lha5Xxj|83 12 31 5Xha3ZxZSZUL|81 12 24 ahzhFNUd5Xxp
V0qWq66r8qXeKrijgq6J|75 13 22 AIWY1Gph2KYW
V0qWq66r8qXqiqHrJ6j|189 11 13 5QzY46-jLctl|122 11 19 LczPAIPY9PYf|98 11 22 FN-j5QzY1Iph
V0qWq66r8qXqkqH5qg6q66|129 12 18 ahzh5JxqFNtl|126 12 17 2czqcqxqahqS|120 12 21 2ThaLagaTa-j
V0qWq66s3XRLr4rJq6JJ|49 13 24 2BVS5Cyx46PB
V0qWq66sL75sVEqJ66qJ|144 13 19 1IjkDLvgLSwU
V0qWq66sV7ujq6|68 12 21 3RxjRQzh1I-q
V0qWq66sX7ql5qIEqJ66qJ|152 13 15 aQbS1IjkFV-j
V0qWq66sY7RrUrJq6J|47 13 29 1IzP5CVSRXPI
V0qWq66sY7qGqhrJq6j|25 17 18 RHYf1I-j2ctl
V0qWq66sY7qiqHqjJq6|33 14 15 RXphAQ-j5Jzq
V0qWq66sY7riVq6J6|81 14 16 AQ-j1Isk5Czs
V0qWq66sY7riijJJ|52 15 24 AQxo1I-jDTzP
V0qWq66sY7sH5qW6qJ|60 14 25 AQsk1I-j5CgR
V0qWq66sY7sHijjW|21 14 24 2Kzs1I-jRHy-
V0qWq66sY7sV5qJ66|65 12 15 AQ-j1Izq5Jvg
V0qWq66sY7sVHqJ6rJ|72 13 23 1Izq2Ty-3Bog
V0qWq66sY7sVVj6W|81 12 18 1I-j2KvgDLzs
V0qWq66sY7si4q6JrJ|61 13 17 1IvgRXph2Tia
V0qWq66sY7siqEJqW|209 12 18 RXog2TgSTKve
V0qWq66sY7tIjgqW|23 14 16 1Ivg2K-jDTy-
V0qWq66siqV7Ls666|131 12 16 ai-jcrxqr_wi
V0qWq66siqVYqK4qJ66r6|151 11 21 crxqr_wi1Ivg|100 11 28 1IzYcrxqr_wi|41 11 23 5CzYcrxqr_wi
V0qWq66skq8r455qJ66q6|37 13 18 AQ-j1ImeXRxW
V0qWq66uU7qIqWWq6q6|44 13 17 AQZq2cphahxh
V0qWq66ukqIUjRq6JW|14 13 21 3CjZEMskAQwe
V0qWq6JqlqIKq5sjJ|-61 13 18 CKRK1I-j5Qzq
V0qWq6JqlqKVs3qj6JqW|71 11 26 Lawi1IhaRax3|-9 11 26 LcrbCStlSahq|-115 11 18 2crjcVULCKLE
V0qWq6WqY7q5qisW6|13 13 16 5EvpLR-j1I
V0qWq6WqY7q7qV5rHq66rW|16 12 13 5EYR46vgLRqa|3 12 27 AQZQ3OwpOQYR|0 12 24 RYqi5EzYAQy-
V0qWq6WqY7q7qVrijgqW|20 12 13 RZ-jAQnXQXme
V0qWq6WqY7q7qiqVUq66rW|18 15 21 5EskAIzs46y-
V0qWq6WqY7q7rIqV4qW6r6|40 11 17 AQzP1BPq5Ey-|40 11 17 5EpZAQzq46og|26 11 12 2TnX5Ewn46zh
V0qWq6WqY7q7rIqh5qW6qj|46 16 27 5EzsAQy-1Iph
V0qWq6WqY7q7sIhgr6j|36 12 17 AQqi5Ezq46y-
V0qWq6WqY7q7tH5qgqW6|20 15 25 AQog1IpZQZgZ
V0qWq6Wqk8kqi5qHr66q6|-66 12 19 RagaNTog1B-j|-68 12 16 AI-j5Ezh2cy-|-106 12 18 2KaRKRgR3R-j
V0qWq6jqLqIkisW6|-39 12 20 AIRI1I-j2cvg
V0qWq6qkLsIrHqJrW|-16 12 17 EMoY5Evg2Tjp|-19 12 17 CKoYJRvg5Xwp|-21 12 14 JRoYCKvg5Xwp
V0qWq6qkLsiq4rWj|46 12 14 JRqiEMpZ5Ezq|26 12 17 2T-jJRqiCKph|24 12 18 AQqa1I-jEMzq
V0qWq6qkLsiqhqjr6|52 13 16 CSphSbwbJRvg
V0qWq6rLq5r7rHq6rj|165 13 19 1IqiCSzP5QjS
V0qWq6rLqIuW|0 13 14 3RvgROpZCSZS
V0qWq6rLqK4xJ|65 14 20 CKpZAQqi1Ivp
V0qWq6rLqK5uj|-29 16 30 LBpZAQog1I-j
V0qWq6rLqKTq5sjqW|64 12 18 AQqiLaUb1Irj
V0qWq6rLqKTs5qjqW|85 15 20 CSqiFNUd1I-j
V0qWq6rLqKqIrhjs6|87 13 19 CSjS5Xwn46qi
V0qWq6rLqKqV5sW6|41 12 18 RY-j8GmWCSjS
V0qWq6rLqKqVrUq6rj|51 13 23 RZnXCSjS5JxW
V0qWq6rLqKqiGsJqW|40 13 19 AQqi1IvgQZiZ
V0qWq6rLqKqiqUr6qJ|60 15 19 AQqiCKsk9Hzs
V0qWq6rLqKqiqVqj6|32 12 18 2Txf
V0qWq6rLqKqir5qW6|25 15 17 EM-j5EoY46YR
V0qWq6rLqKqirHqJrW|15 17 31 AQqi1IoYQZYR
V0qWq6rLqKr55sW6|303 14 21 Ravg2TphCKwi
V0qWq6rLqKr5qVqj6|161 15 24 RawU2cxp1Ivg
V0qWq6rLqKrIqVqj6|59 12 14 EM-j5Evg46pZ|43 12 14 2T-jCKnf5Czh|41 12 14 8G-jEMzq5Ey-
V0qWq6rLqKrIqhqjr6|47 14 18 AQqiEMzP2BPq
V0qWq6rLqKs5q4WsJ|39 15 22 AQqi1IpZQZiZ
V0qWq6rLqKsIhjs6|33 13 15 EMqi5EwnAQzq
V0qWq6rLqKsVUq6rj|25 13 18 CKpZAQwb1Iqi
V0qWq6rLqKsiHqJrW|50 12 25 AQqiEMzq5EhZ
V0qWq6rLqKsiVq6W|60 16 22 CS-j1Izs5Cnf
V0qWq6rLqKt54qWrJ|20 17 23 AQpZ1IzP2ctl
V0qWq6rLqKtV4qWqj|131 15 20 CSog2TrjFVlr
V0qWq6rLqKtVqgqW|68 14 22 CSph2K-j1IjU
V0qWq6rLr3qKqVqj6qJ|161 12 22 1Ivg2cxpahzh|155 12 17 2cxp1Ivgahzh|125 12 16 ahzh1IvgFNUd
V0qWq6rLri57rHj6rj|60 13 20 CSjS5JxWLBSh
V0qWq6rLs3KqHrJq6j|194 15 25 1I-q2TYP3JPI
V0qWq6rLsXqHVqW6j|188 13 19 CSja5Q-jLcpZ
V0qWq6rLsXqHrEq6J|178 15 21 2cqicTphahij
V0qWq6rLsXqHrHq6q6|151 14 23 2TqkTMtdFVph
V0qWq6rlkqV5sW6|-43 11 15 CSZSRZ-j1Itl|-65 11 23 RY-j8Gvg9PmW|-69 11 20 1I-jCSvgIZjS
V0qWq6rlkqirHqJrW|-53 12 19 N6oYCKvg6LwU|-54 12 15 NToYCKvg5Xwb|-58 12 19 NcoYCKvgcLwb
V0qWq6sk5qV8sW6|-68 11 16 CK-lFNogAQrj|-70 11 19 DLzhAQhaRaZR|-94 11 21 FNrjaUwi
V0qWq8sk5qVsj6|-21 13 17 AQ-j1IogCKzh|-34 13 18 CKogAQzh1Iho|-55 13 19 8GzhAQog1Iho
V0qWqJ6JqLqX557u6J|-67 12 27 La-j5QpZSZzh
V0qWqJ6Js7557i8sW6J|31 12 14 BR-jSZjZ5Qvg
V0qWqJ6Js7557q8Vs6J6|20 12 22 5Q-lBRphaJTL
V0qWqJ6Js7557q8r4qWJqj|-76 12 22 5QpZSZzhBRjd
V0qWqJ6Js7557q8seJq6|-36 13 22 BRphaUqS3CSC
V0qWqJ6Js7557qYr5q6J6|-149 13 14 cryr3UpZUTxj
V0qWqJ6qX8qkq55rHq66rW|-26 13 24 5XwpXpxp46sk
V0qWqJ6qX8qkqIGqVqW6qJ|-25 12 17 9H-j29zqBJoY|-28 12 19 1Izq9H-lICoY|-29 12 19 BJ-jFNtlEUbt
V0qWqJ6qX8qkqIrH5q6Wqj|-22 12 21 9PwU5Cqi8Gvp
V0qWqJ6qlqV7q5sj6|-41 13 20 Lavg1IwpISga
V0qWqJ6qlqV7sVqW6|-126 12 20 LavpBR-j5CoY
V0qWqJ6qlqX5qIsj6|-26 12 20 SZ-j5QogZgvg
V0qWqJ6qlqX5qisW6|24 14 18 SaphBRhaRavg
V0qWqJ6qlqX5r5sJJ|-42 18 36 BRcULaxVEMTM
V0qWqJ6qlqX5rIs6W|122 13 20 BRpZSZ-jAQog
V0qWqJ6qlqX5s4rJq6|8 17 24 BRscRZcUZgUL
V0qWqJ6qlqX5sIqj6|-34 13 20 BRscFVcUL6xj
V0qWqJ6qlqX5shqWrJ|-42 12 14 1IpZSZjZIZxZ
V0qWqJ6qlqX5tIq6W|-20 13 19 BRscEMTMFM
V0qWqJ6qlqX5uTr6|-31 14 17 5Q-jSajU46ph
V0qWqJ6qlqX5uUrJ|-8 13 20 BRpZ5JZSJSqk
V0qWqJ6qlqX7q3IIsJJqW|204 15 21 Tcvg5Q-q1Iph
V0qWqJ6qlqX7q3IqVqj6r6|1 12 27 AI-jBRaRIRYf
V0qWqJ6qlqX7q5qhIqJJq6|-11 12 17 EMpZBJzq5E-j
V0qWqJ6qlqX7q5qhijjW|22 16 22 5X-jXgngBJph
V0qWqJ6qlqX7qV5q4rJ6j|38 14 19 SbaTBRpZ5Jzh
V0qWqJ6qlqX7qVIhrJJW|158 12 18 Tc-q5XmeXOpZ
V0qWqJ6qlqiqKrHqJ6rJ|-27 13 37 AQogBRzP1Iy-
V0qWqJ6rLq75Eu6qW|-88 13 16 ND-j1IpZIZjS|-410 13 21 EMTMFMVS3CSC|-662 13 26 4CpZNDvgEMTM
V0qWqJ6sV7qYqiqU6q6|-131 12 18 BRpaTa-lAIlb|-182 12 20 BJpaTaxR3dzY|-189 12 20 3dskdCrbBR-q
V0qWqJJqY7qKq55r5qJ66|180 13 22 5Xwp3CpXCXxp
V0qWqJgq8qXqisjr6|823 15 23 1G-jBRjSRavg
V0qWqJqk8s55sW6|13 13 17 BRqiAQ-jQZiZ
V0qWqJqk8s5rIqJJ|16 12 15 AQ-jBRpZQZiZ|14 12 22 BRvg5CpZ46-j|14 12 14 5CpZBR-j46vg
V0qWqJqk8s5rijj|26 13 19 BR-jRZqiZiri
V0qWqJqk8sIrHqJrW|9 15 18 BRqi5Jzh46y-
V0qWqJqk8uV4qWrJ|11 14 18 BRpZ5JoY9Hnf|6 14 17 9HoYBRnf5Jwn|5 14 18 AQpZBRzq1Iy-
V0qWqJr8gXqisjr6|157 13 18 AIPhBRvg1B-j
V0qWqJr8q5KuJ|351 15 22 5Qqi1I-j3Cme
V0qWqJr8qUqiqHrJq6q6|-183 11 23 5XzY46SD5DYD|-271 11 21 1ISIBIph5Qzq|-280 11 20 5CpZ46zhAISj
V0qWqJr8qUxJ|-73 13 19 BRpZAQqi5JzP|-94 13 26 AQoYBRYR3RxW|-100 13 23 5CskAQmWBRzs
V0qWqJr8qVqXsj6|86 14 19 3C-j1IzqISy-
V0qWqJr8qVr7sW6|164 11 19 LRxjRXja1I-j|148 11 23 La-j5CzPAIPq|100 11 26 L6-jEUtlBRSJ
V0qWqJr8qVuW|-94 13 18 LcqacSrbBRxR
V0qWqJr8qVv6|-18 12 25 Lc-jBJpZJStl|-103 12 23 LVskBJqaEMSJ|-115 12 17 La-jFNskaUzs
V0qWqJr8qXGs5qjqW|88 12 14 BRqaRavgahzh
V0qWqJr8qXRq5sjqW|895 14 17 LVpZSZzqZhqh
V0qWqJr8qXeIsjr6|71 13 18 1IqiBRYRLRme
V0qWqJr8qXiIsJJ|168 15 28 1IphBRYRLRsk
V0qWqJr8qXiirjj|162 16 26 LaxqBRphaLqS
V0qWqJr8qXq55sW6|220 14 18 5Xwn1ImeXO-j
V0qWqJr8qXq5Vs6W|281 16 28 5XogXOphBRxo
V0qWqJr8qXqGIsjr6|208 14 23 LavgagpgAIxq
V0qWqJr8qXqI5sW6|120 16 27 SZxZ1IZxBR-j
V0qWqJr8qXqIIsJJ|170 15 25 Lavgagng1I-j
V0qWqJr8qXqIVs6W|199 17 23 SbvgBRpZRYwb
V0qWqJr8qXqIirjj|230 13 29 Lcqi3dxj1Gjs
V0qWqJr8qXqIq5rWq6|101 14 23 AIqiBRpZSZiZ
V0qWqJr8qXqIqHrJqW|129 13 18 BRYR3Rev2K
V0qWqJr8qXqIqIqjJ|42 14 20 AIpZSZ-j5CjZ
V0qWqJr8qXqIqRr6r6|85 15 22 BRYR3Rfo2Kvg
V0qWqJr8qXqIqVqj6|96 12 17 BRYRLRwn1Ime
V0qWqJr8qXqIrUq6rj|44 13 21 SajZ1IqiIZiZ
V0qWqJr8qXqIrVq6W|161 16 22 BRYRLRvg5CgR
V0qWqJr8qXqIs4Wrj|131 15 15 BRYRLRme2Kvg
V0qWqJr8qXqIs5Wq6|60 15 17 1IphBRYRLR-j
V0qWqJr8qXqIser6|75 14 20 AIskBRphFNzs
V0qWqJr8qXqV5sW6|86 14 21 SZaS3C-jBJxZ
V0qWqJr8qXqVqVqj6|22 14 19 SawUBRqiAIvp
V0qWqJr8qXqVr5qW6|18 15 22 SaoYAIZR5Jwp
V0qWqJr8qXqVrIqJ16qJ|174 12 13 BJZSJSvg1Iwp|52 12 21 5XwpXpvp46ZS|36 12 23 BRZSLBjb1I-j
V0qWqJr8qXqi5sW6|185 13 29 LaxjBRphaQbS
V0qWqJr8qXqiEsJqW|917 14 19 LctlBR-jcLjS
V0qWqJr8qXqiIsJJ|298 16 27 BRtlLaphaQzs
V0qWqJr8qXqiVs6W|215 13 25 LaxqBRvg1Iga
V0qWqJr8qXqihrjq6|197 14 21 1Iph5eneBRwn
V0qWqJr8qXqiiqjj|131 13 17 LaxqBRphaLqS
V0qWqJr8qXqiq5qjW|243 14 25 LavgagpgBRxp
V0qWqJr8qXqiqIqjJ|111 16 33 La-j5QpZSZzh
V0qWqJr8qXqiqTr6r6|89 12 19 BRaR5Qvg46xj
V0qWqJr8qXqiqVqj6|50 17 21 BR-jRajS5Qog
V0qWqJr8qXqir1qWqW|127 14 24 1IvgIZjxBRph
V0qWqJr8qXqir5qW6|158 16 35 LaxqaLpZBJZS
V0qWqJr8qXqirIqJJ|168 13 23 LazsBR-q5Qy-
V0qWqJr8qXqirUq6rJ|217 16 23 LavgagpgBRxV
V0qWqJr8qXqirVq6W|152 13 23 LaxqBRphaQqS
V0qWqJr8qXqiseqW|99 16 19 5QphBRwiQC-j
V0qWqJr8qXqisgr6|138 15 27 La-j1Iy-5CpZ
V0qWqJr8qXqishrJ|148 14 23 LapZSZqZ5Qwi
V0qWqJr8qXr5q4rWj|170 13 20 SbpZ5XwbLaxh
V0qWqJr8qXr5qVqj6|185 14 22 SbibBR-j5JjS
V0qWqJr8qXrhVqjqJ|112 12 19 BR-j1Isk5Qzs|110 12 22 1IqiBR-j5Xog|96 12 19 5Q-j1IqiBRzq
V0qWqJr8qXrhqUrJq6|164 14 16 BRog2TeoAQph
V0qWqJr8qXsH5qjqJ|63 13 14 BR-jRZgaLaha
V0qWqJr8qXsHIqjq6|86 13 18 BRphAQhZSZiZ
V0qWqJr8qXsHUrjq6|96 13 16 Saj-BRph1IwU
V0qWqJr8qXsVHqJrW|35 11 17 1IoYBRYRLRsk|20 11 17 AIsk3Azl5Cy-|7 11 16 3CoYBRYRLRqa
V0qWqJr8qXt5HqJr6|125 15 20 BRlr2Kqi8Gzq
V0qWqJr8qXtIqgqW|59 13 15 BRph1I-jFNy-
V0qWqJr8r4qKqHsWq6|169 16 21 BRphFNUl1Iqi
V0qWqJr8s547sJrj|63 13 17 1IZIBIpZahqh
V0qWqJr8s557qiqJ66|9 13 23 AIZR5Jwp46-q
V0qWqJr8s5IsJ6|-2 11 13 Lame1I-j5Csk|-86 11 17 AIvg5XxoBRYR|-110 11 34 1Irj5QqiBJ-q
V0qWqJr8s5Xq4qjWj|255 11 17 BRpZ5XwbRY-j|153 11 14 5X-lBRYRXgpg|147 11 20 Lc-j5Cxo1IgR
V0qWqJr8s5XrHWWr6|290 13 19 BRlbRYpZYhbh
V0qWqJr8sH7qVqjrW|54 15 21 AQZfahqhBRzq
V0qWqJr8sIKq4r6Jj|162 11 23 5XwbLabpXgng|139 11 23 BRwb5XqiLa-q|104 11 16 1Iwb5XbU46qi
V0qWqJr8sIsW6|18 13 15 BRvgAQ-j1IwU
V0qWqJr8sK5qTqj6r6|115 13 15 BRaSLa-j5Xvp
V0qWqJr8sVqHqj66q6|91 13 18 5XzhBRaSRZme|82 13 25 1IzY5Q-jBJy-|48 13 19 BJ-j5CzY46y-
V0qWqJr8sXqHsW|99 10 16 1Ime|96 10 17 BRph1Iqi2c-q|64 10 16 AQphBRwUairi
V0qWqJr8uT4qJ6qJj|101 11 21 1IzqBRy-2KoY|100 11 22 BRoY5XvgXgng|97 11 20 EMvg5EzY1Iy-
V0qWqJrTq7qVsjqW|-106 15 20 ENZS5EvgESxp|-510 15 26 AQNwQZog1IgZ|-578 15 22 BRNwSZ-j5Xwp
V0qWqJrYq7qIqhqjqW|-38 11 16 5XgR8ORXOXpZ|-41 11 16 BJ-jDTpZNDqa|-41 11 19 1Iqi5XgR46me
V0qWqJrYq7qV5sW6|-94 12 20 BJ-j1Btl5Cvg|-106 12 18 1IwNENZRICRJ|-121 12 22 BRZSNczqcSaR
V0qWqJrYq7qVqVqj6|-53 13 14 BRwNENqi1Ivp|-61 13 19 BJwNENqi5E-q|-63 13 22 1IZRICqaCMsk
V0qWqJrYq7qVr5qW6|-30 11 13 SZiZNTZR5Q-j|-36 11 17 BJvgNT-jSZiZ|-48 11 18 1IZRICiaCMwi
V0qWqJsLIt1qW6qJ|148 13 24 1IjrQKpZKZog
V0qWqJsV7sHrJq6|-706 13 21 5QphBJ-jEM|-729 13 15 AQ-l5CzqBJqP|-781 13 19 5XxcX5ca3Cph
V0qWqJsV7sVqW6|-717 13 15 AIhZ5Xwp|-752 13 19 5Qvg46qiBJhZ|-765 13 16 5Cvg46qi54-q
V0qWqJshqlsjrJ|64 13 22 3CxqCSphBRvg
V0qWqJsiqlsW6|94 13 26 5Q-lBRvp46pa
V0qWqJsir38s6qW|-80 12 17 1I-jBJSJ3Lxw|-108 12 18 EUbk1ItdBR-j|-144 12 18 BJSJ5JbJAJ-j
V0qWqJsirLqUqJrW|-16 12 18 5Qqi1IzqISvg
V0qWqJskRq5qHrJq6J|-728 15 18 1IzYEMVjDLtd|-750 15 19 BJVxDTaT2TpZ|-788 15 19 3LgRLJRiJLtd
V0qWqJskqGLqHrJq6j|213 13 22 agpgAIxq3C-j
V0qWqJskqGqir66q6j|207 12 19 AIxq3CmWBRYm|173 12 20 BJrbSawi|163 12 16 1Irb3dskdCxq
V0qWqJskqIIsJ6|-755 15 17 8OwpOWvgWenf|-760 15 25 5QqiBJvg46td|-764 15 19 3dxo1Ivg5X-j
V0qWqJskqV8qTqj6r6|88 12 17 BRZS5Qha3dxq|-81 12 21 aUZRSatdahdU|-112 12 19 aLZSLR-jRXhq
V0qWqJskqVqVqWJ6q6|143 12 18 1Izq5CZSIS-j|131 12 24 BJxjEMzY3Cuv|109 12 19 SaxVBRrj5Cja
V0qWqJskqhsjq6|-363 13 23 1IakBRzP5JpZ
V0qWqJskqiEhrJq6J|-725 14 22 1IgREMog5Ecx|-752 14 24 8GckBJph1Iwp|-760 14 17 FVcx5Q-jAImW
V0qWqJskqisj6|240 14 32 3dyqdaqr5QpZ
V0qWqJskql5q4rJ6j|269 15 23 3dskak-jdVtk
V0qWqJskql5qeqW6qJ|168 14 25 BRphaQbS5Cjr
V0qWqJskql5qhqW6r6|195 15 31 5QxqBRvg46bS
V0qWqJskql5sR6qJ|221 15 22 3dskakqS5C-j
V0qWqJskqlqHUqWq6q6|167 16 23 agpg1IzYFNy-
V0qWqJskqlr5qR6qJ|184 13 23 aLpZBJZSJSqS
V0qWqJsksIUjWq6q6|187 14 20 1Iuv5CzPSajZ|163 14 26 BJtd5CpZ46ZS|162 14 23 Saxq3CjZBRrj
V0qWqJsksIUqJ6q6q6|159 12 15 3CmWBJnXFN
V0qWqL6sX5Eu6qW|-249 13 28 EMTMCM-j3CpZ|-925 13 20 CMTM3Lzh5QMF
V0qWqLsiuW|-86 12 19 CM-jFNvg5Xxp|-93 12 19 1IqaCMwiBJrb|-127 12 17 CI-jBRwb2Kqi
V0qWqLskqIrUq6rj|13 11 14 1IpZSZjZIZxZ|-28 11 20 BJvg1IqiEMpZ|-29 11 18 CIvg5XgRXJtd
V0qWqLskqVqVqj6|-5 12 19 BRZS1IrbCTxh|-10 12 20 CMtdMdqadMZS|-12 12 15 SZgZBRvgAIqi
V0qWqLskqVr5qW6|-20 12 19 EMZS1I-j5EzY|-21 12 15 BJzq1B|-23 12 17 SZiZEMzhBR-j
V0qWqLskqir4qWrJ|5 11 20 BRjSDLShRahb|-38 11 19 1IpZSZjZEMvg|-60 11 22 BJvgAQzYFNph
V0qWqW6qk3qKqI5sW6qJ|-71 16 18 5NaTBRTMFMzP
V0qWqWqlqkq5rUq6rj|-25 13 18 CKvg5XskXgng|-29 13 26 BJpZEMsk5Ezs|-34 13 17 EMpZ5EskBJzs
V0qWqWqlqkqIGsJqW|-22 12 15 9H-j29qiLVbU|-22 12 17 CKqi9Hzq5CoY|-28 12 16 BJqi1B-jFNtl
V0qWqWqlqkqIrHqJrW|-22 15 20 CKwb5CoY9Htl
V0qWqWqlqkr5r5qW6|90 15 25 CScULaldBRph
V0qWqWqlqksh5qjqj|-18 15 18 AQoYBJphCSzs
V0qWqWqlqkshIqjqW|2 12 22 AQqiCKzq9Hy-|1 12 17 CKpZAQqi9HoY|-13 12 13 1IpZCKwb5JbJ
V0qWqWqlsXqH5qj6q6|52 11 17 ahzhBRwUCKrb|5 11 21 BRhaRZzY1IgR|1 11 19 CSha5XzYXgng
V0qWqWqlt5q3qj6JqW|107 12 23 BRcULahaRax3
V0qWqWqluGHqJ6r66|40 12 27 EMtdBRdVMVjU|39 12 19 1IoYBJ|14 12 21 CKjUBRxq1Iy-
V0qWqjqY7qIuj|-13 14 20 LVpZBJrb5Nxj
V0qWqjqY7qgq5sjqW|14 15 19 5EogBRvpFNUd
V0qWqjqY7r5uj|104 14 26 LVqaBRaR3Rvg
V0qWqjqY7rVrhjs6|42 12 17 5EoY46qiBJvg
V0qWqjqY7ri5sW6|20 17 22 5E-j46skAQZR
V0qWqjqY7riq5rWq6|52 13 21 AQskBRYR3R-j|38 13 20 5Esk46-jAIzs|32 13 17 CSvg5Eph46-j
V0qWqjqY7s55sW6|110 15 23 LazhaL-j5EoY
V0qWqjqY7s5Vs6W|153 14 22 LcqaBRzqcNaR
V0qWqjqY7s5qVqj6|18 13 18 5E-jBRsk46zs
V0qWqjqY7s5r5qW6|21 14 19 BRoY5EYR46-j
V0qWqjqY7s5rVq6W|18 17 21 5EzsBR-jAQog
V0qWqjqY7sVqVqj6|51 13 20 AQ-j5EpZQZiZ|46 13 26 BR-j5EpZAQzh|46 13 18 5E-jBRpZAQzh
V0qWqjqY7uI4qWrJ|27 16 31 5EzqAQpZ46y-
V0qWqjqY7uU5qjqj|22 15 26 AQog5EpZ46ZQ
V0qWqjqYr3q5sjqW|-197 13 20 5EvgAQqiQZiZ|-199 13 17 LaUbAQrj3Oog|-242 13 22 BRULCLqi2K-q
V0qWqjqk8ri5sW6|-53 15 22 BRvgRaga5E-j
V0qWqjqk8riqUr6qJ|-55 12 18 BRqaRaga5Eog|-70 12 18 AIqaBR-j5Ewb|-80 12 18 DT-jBRtdAIdV
V0qWqjqk8s5qHrJq6|-52 11 20 DTpZTaga5EaU|-59 11 16 AIpZBRwbRaga|-94 11 21 5EpZAIwbBJtl
V0qWqjqkqIYisj6|-11 11 20 BJrb5NvgNbwb|-71 11 21 1IrbCK-j9Hvg|-76 11 21 AIzqVEogBJ-j
V0qWr6qLKrirHqJrW|-1 12 18 BRwb2TqiCKoY|-2 12 17 CKoYBRvgAQqi|-8 12 16 8GoYCKsk5Czs
V0qWr6qLrKV5sW6|-43 12 20 BRvgAQYRLRqa|-46 12 17 CKvgBRwUAQYR|-48 12 19 AIvgBR-j8GYQ
V0qWsYrVsj|76 15 25 CSqiBRpZ1Bvp
V0qWsYrisj|105 16 20 CSwnBRme1Bqi
V0qWsYs5sj|28 14 25 CSvg5XqiXgng
V0qWsYsVsj|154 16 28 LapZBR-j2Tjd
V0qWsYsisj|53 17 30 EMqiBR-jAQzP
V0qWsYt5sj|149 16 24 LcqaBRzqcNaR
V0qWsYtIsj|114 15 23 CSoYAIqiBRpZ
V0qWsYtUt6|114 15 20 CSphBR-j1Iqi
V0qWsYtVqj|57 16 29 CSoYAQvgBRYR
V0qWsYtiqj|54 15 28 CSwn1IqiBRzP
V0qWsYu4sW|49 15 21 BRpZAQqi1IzP
V0qWsYu5qj|39 15 23 AQpZCKskBRzs
V0qWsYuIqj|57 14 23 BR-jAQsk1Izs
V0qWsYuVqj|23 16 26 CSpZSZiZBRvg
V0qWsYuiqj|134 17 27 CS-lBRlr1Iqi
V0qWsYv5qj|48 16 23 CSoYAIzsBRYR
V0qWsYvHsW|109 14 23 CSoYBRYRLRvg
V0qWsYvIqj|64 15 24 CSoYAIqiBRpZ
V0qWt8risj|-36 12 15 EMoYAQ
V0qWt8s5sj|-49 12 22 BRaR3RvgROpZ|-57 12 21 AIvgBRpZEMwb|-57 12 23 AQ-j1IvgCKpZ
V0qWu8qi5sW6|-103 14 18 RH-jEMmW8Ovg|-135 14 27 RLaSLR-jBJoY|-186 14 21 RXvgAItdXGdV
V0qWv8i5sW6|-128 14 20 EMzqAIvgVLtd|-178 14 26 VLaSL6-jBRoY|-672 14 19 AQxVQZzYEMVS
V0qWw55Ls66|-103 12 25 BJ-jCSvg1Btl|-130 12 22 BRaR3RvgRO-j|-163 12 21 cLaSL6-jCKzh
V0qWw58r5qJJ|-43 12 20 aLqaBRaSLBjb|-79 12 18 aJqaCKzh9H-q|-512 12 25 aQZQCSxRBJQJ
V0qWw58sW6|130 13 18 BR-jEMoY5EYR|130 13 19 EMoYBR-j5EYR|118 13 22 aLzqEM-j9Hy-
V0qWwLqHrJq6|155 14 21 agngCSpZSa-q
V0qWxiqWWq6|168 12 23 1IzqCSpZ5CZS|154 12 18 CSpZ1IzP8GPW|146 12 22 BJpZ1BzhEM-j
V0qWxir66q6|159 13 18 1IrbEM-j5Ezh
V0r666qK77t55r4qJ6rJ|-104 14 20 IQZQHQwb29zY
V0r66WirkuJ|-17 15 16 6LqiBRme5JpZ
V0r66Wkr5XqVsW6|-28 16 25 SZxZ6Lqi5C-j
V0r66Wkr5rEsW6qj|-39 13 25 6Lqi5C-j46Zx
V0r66qX7tI5sW6|-58 13 16 BJ-jEMvg29zY
V0r66qXr5uW|-72 14 25 29vg6L-jGPu0|-91 14 22 CKqi29-j6LpZ|-99 14 24 6L-jCKsk29PG
V0r66qXr7rI5sW6|-22 12 15 29vpCKmWAQWP|-35 12 18 CKwi29vp6Lrj|-61 12 20 BRaR6L-jLRmW
V0r6J66kKr7qV57q14IqJ66q6J|31 14 23 6LYQ1BgW01wp
V0r6J66rkI77q5r5qW66|40 11 17 OXgX1Iwp5Cqi|32 11 21 6LqiOXgX9HzP|4 11 19 1IXPI8-jSajZ
V0r6J6q7rK5r7qHr66q6|56 15 20 6L-q9Pqk29ga
V0r6JqKrKrIr4qWrJ|1 14 22 BJpZQZjZ6Lvg|-4 14 18 1IpZQZjZ6LZI|-8 14 21 CKskBJpZQZjZ
V0r6JsKKrIr4qWrJ|-47 11 22 1IzPEMy-5Evg|-54 11 14 BJzP2BmWEMtl|-94 11 21 6LaSLRvgCKzP
V0r6W6rkkqI75qVqW63r6|139 13 21 1B-j5Xvp6Cme|137 13 21 5Jqc1B-j6Lcl|135 13 18 5Xvp1B-jXJy-
V0r6Wq7rXqiqVqj6|15 12 18 2T-jCKwU6Lqi|3 12 15 6L-j2TjdTvuv|-1 12 15 1Iwb6Lqi2Tvp
V0r6Wq7rXqirHqJrW|-2 12 22 6LwbLVbpVLqi|-6 12 17 CKwbAQog|-14 12 16 AIwb2cqiCKvp
V0r6Ws7XqiGsJqW|-7 13 17 6Lqi2T-jCKzh|-12 13 19 2TqiCKoYTvxv|-15 13 19 AIqi2ToY3Hxp
V0r6Ws7XqiqIqjJ|20 14 14 2c-j6LqiAIzh
V0r6Ws7XsIhjs6|6 12 24 OWfW1BoYRYxo|1 12 17 2cwnCKqi6Ltl|1 12 14 6Lqi2cwnCKtl
V0r6Ws7Xt54qWrJ|-12 12 26 6LoYCKvg5CpZ|-12 12 14 2ctlcjxjCKpZ|-13 12 19 CKpZ6LzhAQoY
V0r6jW7kXri5qTqj6r6|-50 11 13 BRaSAQogQZgZ|-74 11 18 1I-jBRaSIXhq|-77 11 20 9PwiBRvp
V0r6jkriuW|-86 12 17 BR-j1Iwb6Cqi|-86 12 19 1I-jBRwb2ctl|-113 12 18 BJ-j2Kvg1ISJ
V0r6jkrkqIrijj|-7 12 14 9Pzs1IphPYhY|-8 12 19 6LzsBRYRLRvg|-8 12 17 1Izs9PphPYhY
V0r6jkrkqVqVqj6|3 11 18 SagYAIwbBRqi|-3 11 13 1IZRICskDTgY|-5 11 18 SZgZBRvg2Kwb
V0r6jkrkqVr5qW6|-1 12 15 SZiZ6L-jBRzh|-15 12 16 1IZRICoYEMmW|-17 12 19 BJoY6LvgAIia
V0r6jkrkqir4qWrJ|0 11 22 1Ivg6LpZ5XwU|-19 11 18 BJpZSZjZ6Lvg|-39 11 21 6LjSLapZ5Czh
V0r6jqkrkV55sJ66|24 13 17 BRaSAQwi6N
V0r6jqkrkV5qTqj6r6|-53 12 16 BRaSAQog3H-j|-82 12 20 5CxcEMcqBRaS|-89 12 19 6L-j5CaSLRy-
V0r6jrkiuW|-122 12 21 BR-jFNtl5Xvp|-128 12 21 DL-jLSjS6Lwb|-128 12 20 1I-jDLwbEUbk
V0r6jrkkqIqhqjqW|10 13 19 6L-j1ImeBRYR|6 13 15 1Isk5X-j6Lzs|1 13 20 5XmeXgngBJqa
V0r6jrkkqVqVqj6|6 12 22 SagY5Xvg3Cwb|-6 12 17 BJqa6LxoEMZS|-6 12 22 SZgZ6LwU
V0r6jrkkqVr5qW6|-4 13 17 SZiZBRvg6Lzh|-7 13 19 BJvg1Bzh6L-q|-11 13 22 SaoY6LvgAI-q
V0r6jrkkqir4qWrJ|-10 12 19 1Ivg6LzP5Xy-|-25 12 23 6LpZLajSBRzh|-32 12 16 BJzq6Lvg5CpZ
V0r6qJKqKqIqVqUr66q6|-99 11 18 BJrbJRwiFVzh|-106 11 18 5ErbCKwiBJsc|-108 11 17 BRwiFVtl2T-j
V0r6qJKqKs55sW6|-35 15 21 BJrb1B-jAQog
V0r6qW7qXri5sW6|-47 12 18 CKzhBRaSAQog
V0r6qWr7qXi5sW6|-107 12 21 AIvgBR-jRaga|-109 12 19 EMvgAIzh5E-j|-126 12 18 BJ-jAItl1BjU
V0r6qksisj|41 13 24 CSqa6LphBRaR
V0r6qktisj|-6 14 21 AQ-jBJpZQZjZ
V0r6skqisj|43 12 18 CSqa6Lvg5X-j
V0r6skr5sj|137 15 18 OXme6LwnXeve
V0r6skrisj|-23 14 23 CS-j1IzP6Ly-
V0r6skt5qj|31 13 15 CSwn1IoY
V0r6ukV5sW6|-46 12 20 CKzhBRaSAQog
V0r6ukir4qWrJ|-49 12 19 BJpZ6LvgEMzY|-50 12 15 CKzqBRaSAQog|-56 12 20 EMpZBJoY5Evg
V0r6v7sgr6|134 15 29 BJmeXeveCSqi
V0rJ6qXr7rIr4qWrJ|-13 13 19 29vgCKpZQZjZ|-13 13 21 CKpZQZjZ29vg|-24 13 20 8Gvg29pZQZjZ
V0rJ6sT7rIsjr6|-126 13 16 29phCK-j5CoY|-130 13 19 6LphCK-j5Cy-|-135 13 19 CK-j29ph5CoY
V0rJ6sV7uj|-87 11 20 8GqiCSpZQZiZ|-98 11 22 6L-jBRqi1BpZ|-98 11 23 BR-j8GqiCKmW
V0rJ6sX7rIr4qWrJ|-26 12 27 29zP9avga9pZ|-32 12 18 8GoY29YP6LaS|-67 12 19 3Oog29pZQZjZ
V0rJJqKrKqV5sW6|-23 12 21 RYqa2G-jCKzq|-29 12 24 CKvg6LYRKRwU|-49 12 17 AIYRIRwU6Lqi
V0rJJqKrKqirHqJrW|-15 13 23 2GoYGYjSYGvg|-23 13 23 CKoY6LYRKRvg|-24 13 15 6LoYCKYRKRvg
V0rJJsKIuW|-72 12 25 3R-j6Lsk29zs|-75 12 22 6L-j3RskRImW|-95 12 23 8GmWPX-j6Lph
V0rJJsKKqi5sW6|-75 13 18 8GaR6L-jLRzh|-85 13 19 RazPAIPWCK-q|-131 13 20 2GvgRaga1B-j
V0rJJsKKqirHqJrW|-30 12 11 6LwbCKqi8GmW|-30 12 21 CKwb6Lqi8GmW|-37 12 20 8GmWPXoYXgvg
V0rJW6krX5Eu6qW|-250 11 20 4CVqCD-j5Jqa|-784 11 32 EMTM6LMELVE7~q
V0rJWq7XsV5sW6|-20 12 15 29vg5Xzh6LwU|-59 12 22 BRaSAQog3Btd|-60 12 18 5Cvg29xc45zh
V0rJWq7XsVrHqJrW|5 14 19 6Lwb5Cqi46og
V0rJWq7XsiqHrJq6|-22 13 18 AQ-j29pZQZjZ
V0rJWq7rVuW|-111 13 19 1I-j29vgDLwb|-119 13 23 DLSL6Lsk29-j|-120 13 24 29-j1IvgDLwb
V0rJWq7rXqI5sW6|41 14 21 SZxZ1IZx6L-j
V0rJWq7rXqIqVqj6|37 14 23 29vg6Lwn1Iqi
V0rJWq7rXqIqhqjqW|2 12 19 6Lsk29-j5Xzs|-12 12 18 29ph6L-j1Iqa|-30 12 16 1Isk5XgRXJzs
V0rJWq7rXqVqVqj6|-7 12 14 SagY6Lme2Gqi|-13 12 22 3CZS1I-jISwb|-17 12 26 SZgZ6Lvg5XwU
V0rJWq7rXqVr5qW6|-25 14 16 SZiZ6L-j5Czh
V0rJWq7rXqir4qWrJ|-61 12 21 1IzY6Ly-5JpZ|-97 12 20 5Jog1IpZ29zh|-97 12 18 3CzY1Iy-29zy
V0rJWq7tH7qVqjrW|-30 11 17 6LhaLarjaQvg|-31 11 15 BRhaRawb5JbJ|-75 11 18 AQZTEMTiahxh
V0rJWs3Xqisjr6|-147 11 20 6LphAIPW1G-j|-164 11 25 AIPW6Lvg1G|-190 11 25 29phAIPW1GWf
V0rJWs3Xsiqjr6|-94 13 15 29-jSajZ3Uy-
V0rJWs3rXqHIqjq6j|-148 12 19 3UPzBRph6Lha|-161 12 24 6L-qAIPWBRph|-167 12 18 29-q3Uy-6Lph
V0rJWs4Xw6|-26 12 19 BRsk1Izs01Pg|-41 12 22 6LpZSZxZ1IZb|-43 12 26 AIPgBRqa6LaR
V0rJWs5XuJ|-26 14 23 6Lqi8G-jSajZ
V0rJWs7VuW|-162 12 20 1I-jBRmWPXsk|-197 12 20 8GmW6CWP29qa|-197 12 19 6C-j8Gtd29qa
V0rJWs7XqVqVqj6|-13 14 23 SawbBRqiAIrj
V0rJWs7XqiqIqjJ|-53 13 18 8G-jBRjSRapZ
V0rJWsiq7r5qj6|-187 11 20 BJSJ5JgX6Lme|-194 11 21 1I-j8Owb5Qvp|-194 11 19 8O-j1Iwb5Qqi
V0rJjkrkqIqUr6qJ|-43 11 15 29-l6L|-55 11 21 BRwUFNUdEUdk|-56 11 17 6LqaTarjBRwU
V0rJjkrkqIrHqJrW|-26 13 17 CKsk6Lzs29y-
V0rJqJrIqKtW|-67 12 16 8GqiGPzPCS-j|-79 12 23 29-j8GqiCKvg|-86 12 22 CKpZ8Gqa29vg
V0rJqksVsj|17 15 21 6LpZ29ogAQwb
V0rJqksisj|25 15 20 CSwn5XnS6L-j
V0rJqkt5sj|-1 17 21 CK-j29skAQzs
V0rJqktVsj|-16 14 22 29vgCK-j6LaS
V0rJqktisj|50 15 24 29-jCKqi5CoY
V0rJqku5sj|86 13 26 BRtlFVoYVczs
V0rJqkuIsj|17 14 24 CSqa6L-jLajS
V0rJqkuUt6|58 16 23 CSpZSZeP8GPZ
V0rJqkuVqj|12 13 18 6LpZCKoY5Cwb
V0rJqkuiqj|13 17 25 29wn6L-jAQoY
V0rJqkv4sW|13 16 20 BRpZ6Lwb8Gqi
V0rJqkv5qj|4 15 20 6LpZCKwb29qi
V0rJqkvIqj|17 15 21 BRsk29zsCK-j
V0rJqkvVqj|9 19 22 6L-jCKoYBRnf
V0rJqkvht6|-1 17 19 6LpZCKwbBRqi
V0rJqkviqj|77 16 21 CSqa1IzY5Qvg
V0rJqkw5qj|16 16 21 29-jBRzsCKnf
V0rJqkwHsW|39 16 17 CSqaBRpZRalU
V0rJqkwIqj|22 16 27 CSqa29-j6Lvg
V0rJskqisj|54 12 13 8OXO6Lwn0Ong
V0rJskr5sj|41 13 18 PYqaCKzY6Lxq
V0rJskrIsj|-17 16 21 6L-j29qi8GoY
V0rJskrVsj|-41 16 25 29zP9a-jCKpZ
V0rJskrisj|21 13 21 29qi8G-jAQoY
V0rJskt4sW|7 13 19 PXgvCSqi1Ime
V0rJskt5qj|-8 15 20 CKqi8G-j6Lzq
V0rJsktVqj|-18 14 19 8G-jAQnf6LpZ
V0rJsktht6|-15 16 17 6LpZCKwU29qi
V0rJskuHsW|20 14 24 6LpZBRog2lsl
V0rW666s77KqVq4rJrW|68 14 19 Tavg2Kwb1Irj
V0rW666s77r7q44r6qJq6|79 12 18 2Kwb1Iqi6LbU
V0rW66qIrKuJ|-19 16 19 1Ivg6Lph5Xqa
V0rW66qIrKuj|-20 13 28 1IzY5Qph6L-j
V0rW66qK5r7uJ|40 13 19 5Jvg6Csk46zs
V0rW66qK7r7qIqh5qW6qJ|33 13 22 JRhZSZxZ6Lwb
V0rW66qKr57etJr6|52 13 19 6Lvg9PWo5CRJ
V0rW66qKr57qVsW6|34 14 16 SZxZIRvg6Lqa
V0rW66qKr57qVsj6|-11 12 18 SZ-j3RxZ
V0rW66qKr57qisJJ|7 14 21 6LvgIRaRLRzP
V0rW66qKr57t4q6rj|12 13 21 SajZ6LvgIRph
V0rW66qKr57ueqW|-46 11 18 IRqS2KzP1I-j|-56 11 27 5JpZIRZSJA-j|-58 11 21 6CqSIRpZ1ISi
V0rW66qKr57uhrJ|29 13 17 6LpZ5Jsk46zs
V0rW66qKr5qesW6qj|18 12 19 IRqa6LaR3RZi
V0rW66qKr5qh7sJrj|9 14 25 IRph6Lvg5QZf
V0rW66qKr7qV1qUqj6qJJ|30 13 19 6Lqi1GZx2T-j
V0rW66qKr7qV1r5qJ66qW|31 12 20 6L-j1GYRGXve|29 12 19 1GwpRYZ343zY|21 12 22 2KYRIRzP1I-q
V0rW66qKr7qV1rHq66qjW|19 14 24 6LvgRYZ343wb
V0rW66qKr7qV57q1VqJ66qW|48 13 16 6Lvg5C-l2lsl
V0rW66qKr7qi73q4IqW6q66|44 13 17 5CrjDTsc6LcU
V0rW66qKr7qiqUqj6qJ|14 12 15 5JqaRaga2TaJ
V0rW66qiqKuj|-83 13 21 2Kqi1Inf6L-j|-140 13 27 DTqi2Knf1Iwn|-161 13 23 DL-j1Iqi2Kvg
V0rW66qkqI7r5sW6|29 13 20 5QaR6LzP2BPB
V0rW66qkqI7tHqJrW|26 14 20 5QoY6Lqi46me
V0rW66qkqK5tHq6rj|12 13 14 KRpZ6Lvg1IwU|-24 13 15 3RvgRBpZ6Lqa|-86 13 16 6LRK2Kvg1Inf
V0rW66qkqK7qVrU5jjqj|38 13 18 RZqi6LphFNzs
V0rW66qkqK7qir54qJ6rJ|8 12 15 6Lzq1Iy-5JZQ|4 12 23 1IzqQZiZ5Jqh|-1 12 19 3AoYRYvpQZjZ
V0rW66qkqXqe5qHr66q6J|33 13 14 1IzP8GPI9I-j|2 13 22 6LaR1IzPKRwU|-23 13 20 6CaR1IzPCRgR
V0rW66sI77q5sjJ|26 13 16 8OogOXgX6Lqi
V0rW66sI77qIsj6|61 13 22 RZqi1I-j5QiZ
V0rW66sI77qisW6|35 13 26 6LzP1IaR3R-j
V0rW66sI77r5sJJ|155 15 19 Sbwb5Q-j6Lqi
V0rW66sI77sHr6qJ|58 13 16 6LwU2K-j1Iqi
V0rW66sI77t4qJrW|51 13 16 SajZ5QZfQHvg
V0rW66sK74tIqjqj|-74 12 23 6Lph5JSj46zs|-76 12 18 5JSj6Lph46zs|-109 12 20 EMog5EpZQZgZ
V0rW66sK75siqW6|-72 12 19 1Irb5C-j6NoY
V0rW66sK77q5qVij6W|85 13 20 6Lwn3A-jSajS
V0rW66sK77qIrijgqW|85 12 27 RZqi6LphFN-q
V0rW66sK77qVrVq6TqW|129 15 24 QZog1IgZIZqi
V0rW66sK77qirIqJGqW|64 13 18 Ravg1IgaDTag
V0rW66sK77s5Vq3WqJ|89 13 19 5Jvg6CgP46PJ
V0rW66sK77s5igjq6|152 13 16 1IqaRZzP6C-q
V0rW66sK77sVVq6TqW|52 13 24 1I-j6Ly-5Cqa
V0rW66sK77t554qJ6qj|137 13 17 FVph1IoYRZzs
V0rW66sK7qiqUqj6qJ|35 13 20 QZxZ6Lqa1IzP
V0rW66sK7qir5qJ66|23 14 19 6L-j1IzqQZjZ
V0rW66sK7qirHq66rW|22 16 27 1Ivg6LwUQZjZ
V0rW66sK7r7q4IqjrW|59 16 28 ahqh1Ivg6Lzq
V0rW66sK7sHIqW6rW|86 13 18 5Cwb1IqiEUbk
V0rW66sK7sHIqj6rJ|64 14 20 FNzq1Iy-5Jqj|63 14 22 6Lzq1Iy-5Jqj|62 14 21 1Izq6LwUFNUd
V0rW66sKKqI7r5IjJGqW|77 13 24 5JphFNiZSZ-j|72 13 16 6Lph5CiZSZwU|70 13 26 FNiZQZ-jSaxq
V0rW66sKKqX4qi4qWq6q6|25 11 17 DTak1IzP5JiZ|9 11 19 6LzP2BaL3LPB|2 11 23 1IzY5Cph6Ly-
V0rW66sKKqhsjrJ|55 11 16 8GmWDTag2Kve|55 11 17 DTag1IzYIOxV|53 11 24 1IzYDTakIOYP
V0rW66sXqe5sJ66qW|27 12 17 6LaR3R-j1IZR|11 12 17 RaZ343vg2B-q|10 12 19 1IZR3RaRIXve
V0rW66sXqeqUqj6qJJ|38 15 21 6Lqa1IzP2BPI
V0rW6Jq7r5Kq5sjJ|-142 13 23 6LvgIRYRLR-j|-148 13 29 IRYR6LzP2BPY|-191 13 21 EM-j6Lvg5EpZ
V0rW6Jqkq77qVrU5jjqj|22 14 18 RYqi2KnfYfmf
V0rW6Jqkq77qirH5q6Wqj|39 13 22 QZjZCSZf2Kzs
V0rW6Jqkq77r5r45qJJqj|72 12 16 Rajd6NvgNDph
V0rW6JqkqKqhrVq6Wqj|30 11 13 CSZf8OqaOWfp|-16 11 20 1GZfCSzs2Ky-|-31 11 23 FVxhCShM4CZT
V0rW6WqkT77t54qWr66|32 15 17 2BPB3BpZ5Evp
V0rW6Wqkk5r7qHr66q6|68 13 29 6L-q5Eqk2czP
V0rW6Wqkk7qVrI4q6JrJ|44 14 19 RZiZQZph6Lsk
V0rW6Wqkk7qir54qJ6rJ|29 14 20 6LZQ5EzP2BoY
V0rW6Wqkk7qirH5q6Wqj|56 13 19 QZogZgvgCKqa
V0rW6Wqkk7r5r4qWrJ|92 13 14 RajU2TzYCKph
V0rW6Wqkk7rIqIHqJJr6|56 17 19 6Lsk5Ezs46y-
V0rW6Wqkk7rIqV4qW6r6|50 14 20 5EpZ2TzP1BjS
V0rW6Wqkk7rIqh5qW6qj|65 13 17 5Ezs1Iph6Ly-
V0rW6Wqkk7sIV4jWrJ|53 14 30 5EpZQZiZ1Iog
V0rW6Wqkk7t54qTr66|35 14 21 6LpZ5Eog46vp
V0rW6Wqkk7tH5qgqW6|43 13 16 5EpZQZjZCSZf
V0rW6Wqkkqi5rHq6JrJ|47 14 21 QZnX6LwnCSjS
V0rW6Wqkri7qiHq666rJ|60 12 15 1Isk6Lzs5Ey-
V0rW6jVs7u6|-97 10 16 1I-j3Avg2ctl|-132 10 17 CSI929-j1Ivg|-157 10 15 3AI929vg1IpZ
V0rW6jrX7ksH5qgqW6|34 11 16 1IphCSvg6LwU|13 11 16 6Lph1IwbEMy-|-4 11 18 CKoYRZqi1IiZ
V0rW6qXr7qir5qW6|16 12 16 2ToYCKvg6L-j|13 12 15 6LoY2T-jCKvg|2 12 15 CK-j6LoY1Bzq
V0rW6qXr7qirHqJrW|9 12 15 2Twb3Hxw6Lqi|7 12 13 6Log1BskEMmW|-1 12 16 2coYCKxf3Hvg
V0rW6qkqXrIr4qWrJ|4 13 26 1IpZQZjZ6LzP|2 13 21 6Lvg1IpZQZjZ|-9 13 22 8GpZQZjZ6Lvg
V0rW6rgX7qisjqW|823 15 19 6NqiEMogQYxW
V0rW6sG77t5qjr6|30 14 21 1BoYCKYRKR-j
V0rW6sG7r75qHrJq6j|45 12 21 2BPB3Bgq1Iph|38 12 19 1Bgq3OmW8GPB|6 12 23 1IPI9IgqZhoh
V0rW6sX4qk5sjq6|87 12 26 1IzYCKRb8Gph
V0rW6sX5qXsj6|47 14 24 6LvgCKqaKRaR
V0rW6sX5uW|-1 12 18 3RvgRJ-j1Iqi
V0rW6sX5v6|-15 12 17 3R-j2czq1Iph|-21 12 17 6LzP1BoY8GPB|-30 12 20 8Gvg6LpZLRZQ
V0rW6sX74xJ|96 14 24 DLSjCSph6Cqa
V0rW6sX7Tq5sjqW|181 15 22 QZ-jDLUpCSog
V0rW6sX7Uwj|138 16 24 CSph5CUj1Iqa
V0rW6sX7q5Vs6W|115 15 26 QZ-j6LwbEMjZ
V0rW6sX7q5s4WsJ|71 14 23 1Iph6LskCSzs
V0rW6sX7qIIsJJ|128 14 23 QZxZ2TqiCKzP
V0rW6sX7qIrhjs6|112 16 20 QXmeCKsk1Izs
V0rW6sX7qV5sW6|52 15 24 QZxZ6LYR1IZW
V0rW6sX7qVrIqJJ|80 15 32 RZphCSskFN-j
V0rW6sX7qhvW|809 16 18 QZqiZiri1Iog
V0rW6sX7qiGsJqW|84 15 24 QZb101xZCK-j
V0rW6sX7qiIsJJ|172 14 25 QZ-j1IqiZiwi
V0rW6sX7qiVs6W|247 16 21 QZ-j2cjScTxZ
V0rW6sX7qiirjj|120 14 16 QZ-j6Lsk3Oog
V0rW6sX7qiq4rWqJ|139 13 29 QZ-j6LskFVtl
V0rW6sX7qiq5qjW|87 14 26 QZ-j6LskFVtd
V0rW6sX7qiqIqjJ|155 13 20 QZ-j6Lwn3AnZ
V0rW6sX7qiqUr6qJ|56 17 25 QZxZCKqa1IzP
V0rW6sX7qiqeqjqj|110 13 18 QZ-j6Lsk2czs
V0rW6sX7qir3qWqW|95 12 19 QZiZ1IrbDLZr
V0rW6sX7qirHqJrW|65 18 29 QZogZgvg6Lqa
V0rW6sX7qirIqJJ|202 15 24 QZxZ1IZr6Lqa
V0rW6sX7qirVq6W|71 14 25 QZ-j3OogZgvg
V0rW6sX7qirhjrW|244 16 24 QZogZgvgRZga
V0rW6sX7qirijj|114 15 21 QZ-j6Lsk3Oog
V0rW6sX7qiseqj|178 16 28 QZ-j6LskFVzs
V0rW6sX7qisgqW|185 16 28 QZ-j1IogZgpg
V0rW6sX7qishqJ|209 13 23 QZpfCSrb6LbS
V0rW6sX7r5IsJJ|170 14 17 6Lrj1IphCSvg
V0rW6sX7r5qHrJq6|44 14 27 RZzP2BPB3Bgq
V0rW6sX7r5qVqj6|25 15 18 CK-j1Iog3Ask
V0rW6sX7r5r4qWrJ|65 14 16 RajU2Tvg6LzP
V0rW6sX7r5sj|134 15 17 Raph6Lwi2Tha
V0rW6sX7rIqVqj6|56 12 18 8G-j1Izq2Tjd
V0rW6sX7rIqhqjr6|50 15 22 EMqi6Lzq5EpZ
V0rW6sX7rIr5qW6|116 12 14 FV-jVdkd1Izs
V0rW6sX7rVqUr6qj|200 15 21 2cjScKoY1BSB
V0rW6sX7rVsgqW|150 12 24 1ItlFVcUCSph
V0rW6sX7rhuW|162 14 25 CSsk5CphCdkd
V0rW6sX7riqHrJqW|120 14 19 1Iph6LskFNzs
V0rW6sX7s4q4rjq6|71 16 24 1IskCSph5Czs
V0rW6sX7s5q4WsJ|57 16 27 1IpZQZjZ6LZI
V0rW6sX7sIVq6W|67 13 22 CSwn5Jvg6LgP
V0rW6sX7sIhjs6|56 15 26 1Iwn3ApZQZjZ
V0rW6sX7sIqgr6|62 15 19 1I-j3ApZQZjZ
V0rW6sX7sUUrjq6|59 15 21 6Lqi8GpZCKnf
V0rW6sX7sV5qW6|80 13 19 CSqa6LwURZzq
V0rW6sX7sVUq6rj|24 15 18 CKpZ6LwbQZgZ
V0rW6sX7siHqJrW|56 13 18 6Lvp1IskCSzs
V0rW6sX7tHIqjqW|67 16 25 1IpZQZjZCSZI
V0rW6sX7tVqgqW|49 15 25 1IphCS-j5Cy-
V0rW6sX7|127 14 25 1IphCSqa6LaR
V0rW6sXHqI7sWrj|142 13 22 3ASj6Lsk1Izs
V0rW6sXHqksjrJ|94 13 24 1BzP8GPB2BSB
V0rW6sXhqKsjrJ|66 13 25 CSUaDTag2KzP
V0rW6sXqV57rHj6rj|61 15 24 QXmeXeqi1IiZ
V0rW6sXqVKrH5Wq6qj|13 14 16 QXmeXeogZgvg
V0rW6sXqi5sWJ|97 16 22 QZ-j1IphCSsk
V0rW6sXqi7qiHq66rW|86 16 24 1IskFNzsCSqi
V0rW6sXqk5rHq66rW|55 11 18 QZxZ3ZjZCSZP|23 11 19 6Lqi2KveQZxZ|6 11 22 8Gqi9PmW29WP
V0rW6sXqkrI4q6JrJ|7 14 22 6LzYCKy-8GYq
V0rW6sXr57sW4rJ|92 11 20 QZqZCSZP1Ix3|90 11 16 EMZR5Eqk6L|87 11 18 6LvgEMZR5Eqk
V0rW6sXr74r4rjq6|48 15 18 CSqiDTak1IzP
V0rW6sXr75shq6|74 14 17 6LphCSskQYzs
V0rW6sXrHsjq6|1 14 19 1IzP3Axq2T-j
V0rW6sXrIsW6|-13 12 13 3xyx6Lrj1Iwi|-54 12 22 3Avg1IgRA3zP|-69 12 17 3OwpOAvg1IgR
V0rW6sXrKqH5qj6q6|32 13 21 ahxh3hzh6LgP
V0rW6sXrKqV3qW6qJ|61 13 18 ahzhEMiQ
V0rW6skqV1sW6qj|66 12 15 6LYR1IZWLR-j|42 12 18 CKqi1IZx5J-j|6 12 23 1IZR3RYRIXyx
V0rW6skqV7rHq66rW|77 12 19 CSjSRYxW2BSB
V0rW6skqeqUr6qJJ|31 13 23 CKqa1IzP8GPI
V0rW6skqisW6|22 14 23 2Txf1I-j6Lvg
V0rW6skqisj6|24 12 14 1IzP2T-jCKoY|13 12 13 6L-j2ctlcjxj|6 12 19 8G-j1Izq2ToY
V0rW6skqkqVUq66rW|62 15 23 Zgvg6LwUCKqa
V0rW6sksUUq66qJq6|70 13 20 6LwUCKqa5CaR|41 13 22 CKqaRax343jU|-31 13 25 1BxR8GqaCKRZ
V0rW6uK57q5q4W66rj|42 14 33 CKqiZiri6LpZ
V0rW6uV7q3q4W66qjj|72 15 20 1IskCSxW5eve
V0rW6uV7q7i4W66JrJ|37 12 18 1IiZIZweCKe5|24 12 17 Ziri1IweEMpZ|-1 12 20 2ciZ1IZRIZve
V0rW6uV7q7q45J66jqj|87 13 17 emum1IzsCSy-
V0rWJ6qXqKVshqWrJ|-178 13 14 KTpZ6LvgQZjZ
V0rWJqKrIuW|-90 11 12 BRqa1BaRBSRI|-103 11 17 3OvgOS-jSAqa|-145 11 16 6C-jCMskBJSJ
V0rWJqKrKqI5sW6|32 16 25 SZxZBRqi6L-j
V0rWJqKrKqIrUq6rj|20 15 19 SajZ6LphBRYR
V0rWJqKrKqV5sW6|-14 13 19 SZxZBRvg6L-j
V0rWJqKrKqVqVqj6|31 12 18 SawbBRqi5CgY|20 12 16 SZgZBRvg6Lme|-30 12 24 BJqa6LvpEMZS
V0rWJqKrKqVr5qW6|6 12 27 SaZR6Lvg5J-q|1 12 22 SZiZBR-j5Jzh|-10 12 22 BJZS3OwpOSvg
V0rWJqKrKqi5sW6|87 14 17 SbxqBRpZRaqa
V0rWJqKrKqir4qWrJ|-10 11 18 6LjSBJSjLaxq|-19 11 16 BJpZ6LZSLavp|-39 11 22 BRjS3CpZ1Bzq
V0rWJqKsi1sW6qj|27 15 23 BRqi6Lvg5J-j
V0rWJqKsi47sJrj|18 13 14 6LphBRYR5Qha
V0rWJqKsi7rHq66rW|23 12 14 5XwpXpvpIQqi
V0rWJqkqKrIqVqj6|32 13 14 BRxq6LaR5JRK
V0rWJqkqKrIr4qWrJ|-6 13 14 1Ivg6LzP3API
V0rWJsK5r7qIqj6|-6 11 12 DTtdBJ-l1Blb|-28 11 18 3CwbBJxW1Bve|-36 11 19 FNwb6LRJLV-l
V0rWJsKHxJ|-84 13 15 6Lqi5Cnf46zq|-90 13 21 BRqa5JpZ6CzP|-109 13 21 BJSj6LskJRzs
V0rWJsKIuW|-116 12 20 BRSJ5Jvg6LwU|-140 12 18 1I-jBRSJ5JwU|-171 12 19 BJwbJRqa6C-j
V0rWJsKIv6|-16 11 22 1I-jBRqiEUzP|-16 11 28 BR-j1IqiEUzP|-22 11 19 BJ-j1IqaEUzP
V0rWJsKKqGIsjr6|-42 12 19 BJvg2Kph6L-q|-47 12 22 6Lvg1I-j5CjU|-53 12 23 1Ivg6Lph8GmW
V0rWJsKKqIqhqjqW|5 13 19 6Lqa1IphBJzq
V0rWJsKKqIr5qW6|1 14 22 BRYR3RvgRBsk
V0rWJsKKqIrijj|48 11 16 6LxW1IzsBRph|25 11 17 BRYR3R-j1Iph|2 11 18 6Cqa1IvgIZph
V0rWJsKKqV5sW6|99 14 16 QZ-j6Log1IgZ
V0rWJsKKqVqVqj6|15 15 27 SZ-j6LgZBRvg
V0rWJsKKqVr5qW6|4 13 20 SZiZQZ-j5Xvp
V0rWJsKKqiqIqjJ|44 13 19 6L-j1IzPLay-
V0rWJsKKqirIqJJ|25 13 22 6LvgBRaRLRzs
V0rWJsKUqXvJ|218 15 21 BRTk6LqiFVtl
V0rWJsKr5sW6|17 14 22 QZ-j1IjZ6Lqi
V0rWJsKr7qVUq66rW|24 13 17 1IgZBRvg6Lsk
V0rWJsKr7r54qJ6rJ|63 13 16 Ziwi6LoYBJvg
V0rWJsKrKq4u6|65 16 20 BRphahqh1Izq
V0rWJskqVsW6|16 14 23 SZ-j1IjZ5QZf
V0rWJskqVsj6|1 15 21 SZ-j5Xvp6Lzq
V0rWJuK47vJ|33 12 22 5QqiBRphYhoh
V0rWJuXrHq66rW|11 12 14 5Xvp6LmeXpxp|7 12 17 5QjZ6Lvg46Zf|6 12 16 1IjZ6Lvg5Xqi
V0rWJuXrHqJ6rJ|-1 12 17 5Czq1IjZ6Lvg|-2 12 21 5Xvp6Lzh46y-|-3 12 20 6LjZ5Czq46y-
V0rWWqkq7q1q5sjqW|-136 15 33 EMVQ1I-jCSQY
V0rWWs7VuW|-112 12 17 6LzqBJqV4BpZ|-148 12 15 BJxV4BpZQZ-j|-189 12 22 3Ozq6LqV43-l
V0rWWs7XqI5sW6|-41 12 13 TaZREMvg6L-l|-92 12 20 QZaT6L-jCSTK|-113 12 16 CKaT6LzqKT-j
V0rWWs7XsV4qWrJ|-19 14 19 6LskCKoY9Hnf|-20 14 21 CKpZ6LoY9Hzq|-32 14 21 EMpZ5EZQ3Ovp
V0rWjqkkqiqhqjqW|25 13 21 1I-j6LpZQZjZ|15 13 20 5Esk6Lzs1Iph|14 13 19 6Lsk5Ezs46ph
V0rWjqkkqirijj|21 12 20 1Ivg6Lzs8Gph
V0rWjqkkrIVs6W|52 14 22 6Lvg1IzqBRaR
V0rWjqkkrIr4qWrJ|17 18 25 5EpZQZjZ6Lvg
V0rWjqkksiUq6rj|17 17 17 BRpZ6LwULaUb
V0rWjqkktU5qjqj|35 13 16 5EzsBRpZQZjZ
V0rWjrkiuW|-7 11 16 FNqaNUpZ5EZR|-36 11 21 BRqaRavgFNga|-40 11 23 1Iqa5EvgFN-j
V0rWjrkkq55sW6|-113 12 18 QZxZ6LwU1IZh|-140 12 15 BRaR3RvgRZxq|-153 12 14 5EZQFNog3Atd
V0rWq6qkXrIr4qWrJ|-18 12 18 CKvg1IpZQZjZ|-19 12 14 BJpZQZjZ6Lvg|-27 12 18 1IzPEUy-5Ezy
V0rWq6rXq7q5r4qWrJ|-33 12 23 EMog1IpZBRaR|-37 12 19 CKogBRaRKRzP|-41 12 20 1IzPEMy-5Etl
V0rWqksisj|12 15 16 BR-j6Lqi2Tvg
V0rWqkvUt6|13 12 18 BRpZ2TvpCK|12 12 16 6LoYBRqi2TYR|-10 12 17 FNqaBRaRIRjS
V0rWskqIsj|54 14 22 1Iqa6LvgBRaR
V0rWskqVsj|92 15 26 QXmeCKqa6LaS
V0rWskr5sj|67 17 23 QZ-j6LogZgvg
V0rWskrVsj|52 16 25 BR-jEMqi6LzP
V0rWskrisj|141 15 26 BRzs1ItlFVcU
V0rWsks5sj|96 16 29 BRph6Lsk1Izs
V0rWsksHt6|73 18 25 BRskCSzs1Iph
V0rWsksIqj|52 15 27 1IqiCSoY6Lvg
V0rWsksVqj|64 16 26 BR-j1Iwn3ApZ
V0rWskshsW|44 16 28 BRqaRZzP1Bgq
V0rWsksiqj|28 15 23 BR-j1IpZ6LZQ
V0rWskt5qj|35 15 19 BRqa6LaSLcrb
V0rWsktIqj|21 18 25 1IpZBR-j2czq
V0rWsktUt6|20 15 24 BRqi6LpZ1IzP
V0rWsktVqj|78 15 19 1Iqa6LvgBRaR
V0rWsktiqj|36 18 30 BR-j1IpZ6Lzs
V0rWsku4sW|108 14 19 BRsk1IzsCSph
V0rWsku5qj|55 15 24 6LqiCSpZQZiZ
V0rWugIsjr6|-238 14 17 1I-jCKxq6Lvg|-244 14 25 CKvg6Lxq8GYf|-248 14 23 6LaS3AxqBRYf
V0rWv1sjqj|86 12 16 1IZW6LqaBRaR
V0rWv7qVqj6|81 11 13 ZgvgEMqa1I-j|16 11 20 CSgZSZ-j5QjZ|4 11 19 3OnXOH-jZgvg
V0rWv7r5qW6|117 14 19 Ziwi6LoYCKzq
V0rWv7rHqJrW|69 13 23 6LogZgvg1Iqa
V0rj66qIrKuj|-14 12 17 5J-j6Lsk46vg|-46 12 19 AQvg5J-j1Iqi|-55 12 19 3J-j6LpZ2Kqi
V0rj66qKr57qKrHqJ6rJ|36 13 21 JSjS6Log2KgZ
V0rj66qKr77q3Ir4qWr66|170 12 34 TajS3UpZUsxV
V0rj66qkqK5sIqj6|17 13 21 LSqa6LwURax3
V0rj66qkqK5t4qJrW|-65 11 17 1ISL6Lsk5Qzs|-67 11 15 LSjS5JSjAIsk|-73 11 16 AIwb1Bqi3Hvp
V0rj66qkqK5tIq6W|34 14 21 LSzs6LoYRZ-j
V0rj66qkqK7qVrVq6TqW|-1 11 16 AIZSLSoY6L-j|-22 11 20 SZxZ2K-jAQZW|-24 11 26 SaoYAIxWLTYR
V0rj66qkqK7qiq5qgWqJ|88 13 19 Ravg1IzP6Cga
V0rj66qkqKqkGqhqJqWj|102 13 17 EUbkAQqiUcjd
V0rj66qkqKqkrHqJrW|125 12 24 AQqiZiwi1Izq|52 12 22 5XwpXQnXQHmW|49 12 16 LTwU6LUL3LxZ
V0rj66sI77q3tJr6|-104 14 16 6LpZ1B-l5Jy-
V0rj66sI77s4qjqW|-66 12 16 6LpZSawU5Jqi|-66 12 24 5JpZ6LwU46qi|-73 12 20 AI-jSajSIRxW
V0rj66sI77s4rJq6|-88 10 14 6LpZSazY1B-l|-92 10 24 1B-j6LpZSajU|-100 10 15 8Gxq5JrbSaph
V0rj66sK75Eu6qW|-100 11 15 4Cnf6LweCBzP|-236 11 26 4BVDBIvg9H-j|-450 11 17 EMTM6LMELVE7~q
V0rj66sK77q5rijgqW|38 13 21 RZph1Ime8O-j
V0rj66sU7qKsj6rJ|59 15 19 6LzY3Cxq2Ky-
V0rj66sX7q57qiVj6TqW|52 11 16 8Ome1I-j5Qqi|52 11 17 1Ime8O-j5Qqi|45 11 21 6L-j1Iy-5Qqi
V0rj66sX7s4rJq6|51 10 18 1IzP2B-j5Jph|45 10 18 8GrbSaph6Lha|44 10 19 6LzP2Bxq5JpZ
V0rj6Jqkq77qIrijgqW|53 14 15 RZph1I-j5Ey-
V0rj6Js77Hs5qjrW|-65 13 22 1IqaFNaR3Rvg
V0rj6Js77Iq5sjJ|-33 13 22 5EZS1I-jISvg
V0rj6WirkuJ|-9 11 15 5J-j2cqa3Cvg|-53 11 22 AQ-j5Jqa1IzP|-59 11 19 3J-j1IpZ6Lqa
V0rj6Wrk7I7siqW6|206 14 20 6Cog1IpZCMZS
V0rj6Wrk7VsiqW6|212 14 22 1Iph6L-j2TwU|201 14 24 6Lph1IwU5Cqa|187 14 21 7VpZSZqi6LiZ
V0rj6qXr5uW|-6 11 14 JSx343vg5Jwp|-17 11 18 1ISJ5Jvg3CgR|-46 11 24 2TqaTaxqJRvg
V0rj6qXr7qIqhqjqW|-11 13 18 6L-j5Csk1Izs
V0rj6qXr7qV5sW6|-4 14 19 6LvgSZxZ1IZx
V0rj6qXr7qVqVqj6|10 12 18 6LZSJSx343-j
V0rj6qXr7qVr5qW6|3 13 15 1B-jAIoYSajp
V0rj6qXr7qi5sW6|84 13 19 Sbxj5Cjb6LpZ
V0rj6qXr7qir4qWrJ|-10 13 18 6Lvg5CpZSZjZ
V0rj6qXr7r5qVqj6|85 13 17 SbibJRpZ6L-j
V0rj6qXse5sW6qW|3 11 15 6Lvg1IzP5C-q|0 11 14 1IzP6Lvg5C-q|-29 11 16 DTvg1IZWTawi
V0rj6qXsk5qIqj66|51 13 22 6Lzh1I-qJRaR
V0rj6qkqX5uj|39 11 12 AQ-j1IzP6Cy-|37 11 21 RZ-j1IzP2Bph|11 11 20 2BpZAQog1I-j
V0rj6qkqXqir5qW6|11 14 18 6L-jAQzq5CZQ|10 14 18 AQ-j6Lzq5CZQ|10 14 24 9H-j6LoY5Jzh
V0rj6qkqXqirHqJrW|10 15 20 6Lqi5JoY9Hzq
V0rj6qkqXt54qWrJ|12 13 19 5JoY6LpZ9Hnf|10 13 19 6LpZ5JoY9Hnf|10 13 21 AQpZ6LzqQZiZ
V0rj6s4KqksjqJ|365 16 24 AQqi8GPeZiwi
V0rj6sV7uJ|13 14 22 6LvgLRsk5Czs
V0rj6sV7uj|-9 15 25 6LzP1Bvg8GPB
V0rj6sX4qkqiqjrJ|160 13 21 6CrbCTskDLSc
V0rj6sX4qkr5qjr6|132 12 18 2KpZDLSc1Icr
V0rj6sX4xJ|-79 16 23 5JSjAQsk6Lzs
V0rj6sX5uW|-60 15 20 1I-jDLSL6Lsk
V0rj6sX5v6|1 13 23 1I-j2cskDLpZ
V0rj6sX7irHqJr6|120 13 19 6LqiRZgm5J
V0rj6sX7irijj|86 13 17 5JpZ1IZSISvp|86 13 16 1IpZ5JZSISvp|85 13 24 6LpZ1IzPSaoY
V0rj6sX7q5qVqj6|115 14 22 8Own1BXP5J-j
V0rj6sX7q5rVq6W|204 13 24 5Xwn3Crb1B-j
V0rj6sX7q5sgr6|113 14 24 1Bme6Lqi8OXP
V0rj6sX7qIqVqj6|133 13 18 RZskDTqi6L-j
V0rj6sX7qIr5qW6|161 13 20 RY-j1Iqa6Lvg
V0rj6sX7qIrIqJJ|67 14 19 RZ-j1Iph5Qzq
V0rj6sX7qV5sW6|150 12 17 Ra-q1IZS3xyx
V0rj6sX7qVqUr6qJ|54 17 24 SawbAIqi6Lrj
V0rj6sX7qiIsJJ|294 13 25 6LtlLaphaQvg
V0rj6sX7qiiqjj|127 13 23 Ravg6Lphahzh
V0rj6sX7qiqHrJq6|75 15 19 RZgq6LqkFVtd
V0rj6sX7qiqVqj6|49 15 27 6L-jRajS5Qog
V0rj6sX7qirVq6W|135 14 25 Ravg6L-q1Iqk
V0rj6sX7r5q5qjW|279 16 22 SbxW1IphEUtd
V0rj6sX7r5qIqjJ|114 14 21 1I-j5JjSISbS
V0rj6sX7r5qVqj6|193 12 16 Sbib6LpZ5Jzq
V0rj6sX7r5r5qW6|250 15 28 SbpZbktk6Lvg
V0rj6sX7rIr5qW6|207 14 19 FVcV1Iph6L-j
V0rj6sX7rIsgqW|217 15 17 1Itl2KphFVcV
V0rj6sX7rVVqjq6|132 13 20 6LpZ1BwU5JZS|132 13 21 1BpZ6LwU5JZS|119 13 24 5JpZ1BZSBSwb
V0rj6sX7rVqHrJqW|167 14 24 SajZAQZf8OmW
V0rj6sX7rg5qjr6|183 14 20 5eve6Log46sk
V0rj6sX7rhIqjqW|104 15 21 6Lsk1Ieo5JpZ
V0rj6sX7riHqJr6|94 13 21 RZgv1IphDTog
V0rj6sX7riijj|73 14 21 5JpZSaoYAIwp
V0rj6sX7s5Vq6W|93 12 18 5Jwn3CpZSaoY
V0rj6sX7s5ijj|190 14 18 8Gqi1Ivg6LpZ
V0rj6sX7s5qgr6|94 15 21 5Jph3Cvp
V0rj6sX7sH5qjqJ|76 15 21 RZgv5JskFNzs
V0rj6sX7sHVqjj|150 14 19 6Lqa5QgRLRaR
V0rj6sX7sIUq6rj|100 14 24 SajZAQZo2Kph
V0rj6sX7sIq4Wrj|130 11 15 1Isk2Trj5Qlr|127 11 15 6LpZ1Isk2TZS|100 11 16 2lsl5Jph6Lzs
V0rj6sX7sV5qW6|87 13 18 5J-j6Lzq46tl
V0rj6sX7sVVq6W|63 14 24 2K-j1Izs3Bog
V0rj6sX7sVqhqJ|82 13 19 DTqa6Log1IaR
V0rj6sX7si4qWrJ|109 12 25 SajZAQZf6Lph
V0rj6sX7si5qW6|159 13 18 5Jvg6LpZ1BzP|157 13 21 6LpZ5Jvg1B-l|146 13 17 6Cog1IpZCTzh
V0rj6sX7siVq6W|89 12 24 1IpZ5JZS|79 12 21 5JpZ1IoYSZiZ|72 12 20 6LpZ1B-j5JoY
V0rj6sX7t45qjqj|104 14 17 Sajd2KphDTog
V0rj6sX7tI4qWqj|120 13 20 FVog1IpZVdZS
V0rj6sX7tIqgqW|60 16 28 1IphDTme6LnX
V0rj6sXTq7rHqJqWj|93 14 23 DLUwAQogZgvg
V0rj6sXqIH7s6s6|242 14 17 5XoYAQmeXOZf
V0rj6sXqV57sJ6|35 13 25 RYqi2K-q6Lqb
V0rj6sXqe5sW6qW|46 11 18 6CaR1IzP3RZR|44 11 13 6LaR3RZRLRme|24 11 18 1IZR3RaRIXve
V0rj6sXqeqUr6qJJ|16 13 27 6Lqa1IzP2BPI
V0rj6sXqerHqJqjW|74 12 17 6Lsk1IZh5Qzs|68 12 21 1IZW6Log5QwU|51 12 23 AQZS6Cqa1IzP
V0rj6sXqh7qVqjrW|78 17 22 AQZf6LhaLask
V0rj6sXqhsjrW|68 15 26 6Lwb5JbJ3Jqi
V0rj6sXqi73q4r6qJ6|53 12 16 6LqiAIgvEMtl
V0rj6sXqi7qiqT6qJ|40 12 19 AIoY6Lvg5Crj
V0rj6sXqkqVUq66rW|92 12 22 Zgvg6LwU5CUL
V0rj6sXqkrH5q6Wqj|155 12 14 AQogZgvgRZga
V0rj6sXr7UqVqjqj|105 12 20 DTds6LogAQpZ
V0rj6sXr7q4u6|93 13 26 8OmW1Iph6Lwb
V0rj6sXrIsW6|187 13 26 6Lzq5J-j46jS|185 13 21 5J-j6LjSAQzP|135 13 23 6N-j5CpZ46zh
V0rj6sXseqjqj|97 13 16 1Ghx6L-jGQvp
V0rj6siqI7sWW|142 12 21 1I-jFVveEUqi|136 12 22 6C-j1IphCMsk|132 12 19 FV-j1Iph6Nwb
V0rj6skRT75sjqWJ|22 13 19 3Lph1IwULMVM
V0rj6skRq7qHrJq6J|189 15 19 6LzPAIVS5CPq
V0rj6skqG75qVqj6r6|-19 12 14 5J-q6Cy-46rb|-25 12 16 1Iog5J-q6LgZ|-26 12 19 6L-q5Jy-46mW
V0rj6skqGKqHrJq6j|140 13 21 6Lph5X-qahYh
V0rj6skqI75qVqW66|138 14 14 8Ozq1Bve5Jwp
V0rj6skqI7r54q6JrJ|64 11 12 1Iph6LiZSZzq|52 11 15 Zipi3xyx1Ixy|33 11 17 6CjS1ISICIme
V0rj6skqIsW6|89 12 22 2Tvg6Lwn1I-j|80 12 21 1Iwn2Tvg6L-j|76 12 20 6Lqi2T-j1Iwn
V0rj6skqKqV4qW6qW|161 15 26 Yfxf6L-j5Jsk
V0rj6skqX5shq6|88 12 19 FV-jDLtd6Cqk|76 12 15 6LphAQ-j1Isk|70 12 20 1I-j5C
V0rj6skqXqiqj|95 15 22 2K-j1Iog3Bsk|95 15 20 1I-j2Kog3Bsk|89 15 20 6L-j1IqaZiwi
V0rj6skqXr5qj|73 12 14 1I-j5JzY2cph|72 12 19 5JiZSZ-jAQzP|67 12 18 AQzY3Uxj6LYP
V0rj6skqXrHt6|179 15 26 Saj-6Lsk5Qzs
V0rj6skqhsjq6|53 13 19 1IzYDTag6L-j
V0rj6skqisW6|44 11 14 3xyx2Kwi|14 11 15 1B-j6LzY5Xwp|14 11 17 5J-q2Kvg6Lqk
V0rj6skqkqH5qj6q6|75 13 20 ahzh1Ixq5J-j
V0rj6skqkqHVqW6j|172 13 25 6Lja5Q-j46zP
V0rj6skqkqVqg6qJ|124 12 18 6Lvgahzh1Ixq
V0rj6sksH3qj6q6j|71 11 19 1I-j5Jxq2By-|68 11 25 5J-jFNxq1IhP|36 11 19 6Lxq1I-j5JwU
V0rj6uK57qiqJ66|38 14 21 2K-l6LlbKcrj
V0rjJ6qXqKtHt6|-88 14 22 1IpZCSqi2KzP
V0rjJqkqKqir5qW6|-49 14 17 CKoYLTzh6L-j|-49 14 21 AIoYLTzhCK-j|-49 14 22 LToYCKzh6L-j
V0rjJqkqKqirHqJrW|-52 12 18 1IqiCSoYSZjZ
V0rjJsIKuW|-114 15 27 AIoY6L-jIRYR
V0rjJsKKqIIsJJ|14 14 20 CK-jAQqi6LoY
V0rjJsKKqIrHqJrW|-43 11 17 CKwbAQqi6Lzq|-43 11 16 6LwbCKqiAQzq|-59 11 26 AQoYQZqiCSYR
V0rjJsKKqiiqjj|11 15 20 6L-jAQqiCKsk|9 15 21 AQqiCK-j6Lsk|6 15 21 CKqi5C-jAQ
V0rjWq7Xs55sW6|-15 13 20 5Evg6L-j46mW
V0rjWq7Xs5qUr6qJ|-19 13 17 5Eqa6Lzq46wi|-21 13 19 6Lqa5Ezq46wi|-25 13 23 JRqaRaga5E-j
V0rjWq7rXq5rVq6W|-71 12 18 5EwUAQog3HUw|-77 12 16 FNqa5EtdUc-q|-102 12 23 Uctl5Elc2crj
V0rjWqkq7qV5sW6|23 10 13 RY-j|-5 10 20 5EYR6L-j46tl|-6 10 18 AQZQ6L-j1Iqi
V0rjWqkq7qirHqJrW|16 11 19 6LwbAQog1Ivp|5 11 19 5EwbAQog6Lqi|-1 11 19 AQoYQZxZ6LYR
V0rjWqkq7rIq5qjW|53 15 26 AQ-j6Lqi1IpZ
V0rjWqkq7rIqVqj6|49 14 17 AQ-j1IzP2Bvg|47 14 22 6L-j5EpZAQzh|46 14 19 5EpZAQzh2ThT
V0rjWqkq7rIr5qW6|106 13 18 FV-jVdkd2Tzs
V0rjWs7Tq5sjqW|-189 12 16 AIog2T-j1B|-192 12 20 AQqi5Evg1I-q|-208 12 22 5EvgAQqi1I-q
V0rjWs7Uwj|-45 13 21 CSph1Iog3Csk
V0rjWs7VuW|-13 13 17 FNpZAQZQ1Iqa
V0rjWs7Xq5IsJJ|1 11 18 AQbU1IZQ2Tvg|-8 11 16 UcoYAIvgFVYR|-12 11 18 Ubwb5NxpNbpb
V0rjWs7XqI5sW6|68 12 16 UbaRCS-j5Evg
V0rjWs7XqIr4qWrJ|0 12 12 5EjUFNUD4Dxj
V0rjjqkkqV5sW6|-2 12 18 CKqiAQYRKR-j|-12 12 20 RY-jCKqiAQzY|-17 12 17 AIqi6Lvg1B-j
V0rjjqkkqirHqJrW|0 12 21 6LogCK|-4 12 24 CKwb5Jqi6LjS|-7 12 15 2ToYCKYRKRxf
V0rjjqkkrIqVqj6|40 13 20 2TnfCKwn6L-j|39 13 22 6L-j2TzP1BPh|34 13 18 8G-j2TzhThoh
V0rjjqkkrIqhqjr6|42 13 20 2TqiCKnf6Lvg
V0rjjriku6|-69 13 20 3RvgRSzq2cpZ
V0rjjrkkV5sW6|-24 14 15 CK-jAQYRKRvg
V0rjjrkkirHqJrW|-22 12 16 6LoYAIvg2TYR|-22 12 18 AIoY6Lvg2TYR|-27 12 23 2ToYCKYRKRxf
V0rjjrkksH5qjqj|39 13 23 AQzs1IphCSvg
V0rjjrkrhqVqjqj|-7 12 19 1IphCSdj2Kog|-8 12 17 CSph1Idj2Ktd|-44 12 20 AQdj1IphCSzs
V0rjqksVsj|-8 15 16 AQvgEMqi5EpZ
V0rjqkt5sj|-2 16 22 6LvgAQ-jCKpZ
V0rjqkvHt6|-1 11 14 CSvg6LqaEMtl|-5 11 14 AQqi6LpZEMog|-20 11 18 6LpZCKoYJRvg
V0rjqkvVqj|4 13 16 AQogJR-j6Lzs
V0rjsVHqXqEr6r6W|39 10 22 6NskDLzsLSs9|26 10 17 CKqi6CfWCInX|-199 10 16 2Kf9KR9P1Bqi
V0rjsk4eIsjr6W|-111 12 13 AIYR3RpZ9PWx|-173 12 31 1BYR8GpZ9PWf|-184 12 28 2BSB3BWB1BYR
V0rjsk4qIqRr6r6W|24 13 18 DLfWAISjRZqi
V0rjsk5qVsj6|-55 11 16 AQZQCK-j5Qzh|-58 11 17 2TwiCKvpAQzP|-78 11 16 CKogAQ-j1Izq
V0rjskq5sj|91 16 25 CSqi1IpZ6LzP
V0rjskqIsj|114 14 23 CSwn1Bme8OXP
V0rjskr5sj|128 15 18 Ravg6LpZ2Trj
V0rjskrVsj|258 17 31 2coY1IzsCKxW
V0rjskrisj|131 15 23 CSog6LpZ1Bsk
V0rjsks4t6|108 17 29 CSog6Lph1Ieo
V0rjsks5qj|70 17 20 CSqi6LpZ1IzP
V0rjsksIqj|90 15 26 CSqi5JpZ6Lwn
V0rjsksUsW|105 17 25 RZgvCSph2K-j
V0rjsksVqj|47 13 23 CSpZSawbEUbk
V0rjskt5qj|46 15 16 CSpZ1IZSISvp
V0rjsktIqj|145 16 25 CSqi5Jvg6LpZ
V0rjsktVqj|64 16 21 CSph1Izs6L-j
V0rjskthsW|125 15 27 CSogAQqaRaph
V0rjsktiqj|82 15 29 CSqi5JpZSaoY
V0rjt4qI7qEVqJJqWW|37 16 18 DLfWAISjCSph
V0rjteq7sjqW|321 15 22 6LVx1IzP2Bvg
V0rjuT75sjr6|-19 12 17 CSph1Ime5Jvp
V0rjuV7Is6W|146 15 24 CSbS1I-j6Csk
V0rjuV7q4rJqW|92 13 16 CSphAQsk1Izs
V0rjuV7qiqW6|77 15 27 AQ-j1Isk6Lzs
V0rjuV7rHq6rj|70 14 23 1IphCSsk5Czs
V0rjuXqHrJqW|72 13 25 CSeY1Inf2Kwn
V0rjuXqVqj6|131 14 24 YfxfCSqa5JzY
V0rjuXrIqJJ|22 11 21 CSzY5JpZ1IZR|15 11 22 1IzYCSvg6Lme|14 11 21 1BzYCSpZ5Jvg
V0rjuk5r4qWrJ|-21 10 12 CSjS3CSjCaxq|-22 10 14 8GzYCKYf|-24 10 12 AQzY8GphCKmW
V0rjukr54qWrJ|-25 12 16 Ziri6LpZAQog|-39 12 20 AQiZQZzP1Iy-|-60 12 17 1IzPZiri6LpZ
V0rjuk|76 16 19 CSqi1IzY5JiZ
V0rjv7qHrJq6|135 15 23 6LpZ2Trj1IzP
V0rjv7qVqj6|145 13 21 6LwU2czqcq-q
V0rjv7r5qW6|180 12 22 CSxq1IjaIZqh
V0s666qkqK7qVseqW|70 13 28 1IaTBRTM2TpZ
V0s66Js75KqVsJJ|87 13 14 BRvg1Iph3Jwp
V0s66qXr7qIGsJqW|-19 12 20 6Lqi9Hme29-j|-20 12 18 9H-j6Lqi5CzY|-26 12 17 BJqi5CzY
V0s66qXr7qIrHqJrW|-23 14 24 6LskAQzsQZjZ
V0s66qkqVv6|61 12 21 LSvg6LpZSZxZ
V0s66qkqXqIrIqJJ|-39 12 18 BJpZLTvgEMZS|-43 12 18 LTpZBJ-l6Lvg|-48 12 17 AIvgBJzqLT-l
V0s66qkqXqV5sW6|-44 12 16 BRaR3R-j1IZS|-67 12 14 SZxZ1IZiLTaT|-122 12 17 BJzY1IZRICrb
V0s66qkqXqVqVqj6|17 11 16 BRZSLSqa6LaR|-25 11 17 3CvpSaqiLT-l|-36 11 17 1IZRICqaBJzP
V0s66qkqXqVrVq6W|10 14 16 BRzsAIZSLS-j
V0s66qkqXqi5sW6|4 12 17 BRaR3RvgRQ-j|-32 12 19 5QzY1IvgBJbT|-36 12 22 1Ivg5QzYBJbT
V0s66qkqXqir4qWrJ|-65 14 26 BRaR3RvgRKzq
V0s66sV7qKsj6|73 14 22 BJSJ5J-j1Izq
V0s66sV7uJ|-148 12 24 1I-jBJwbFNqi
V0s66sV7uj|-30 13 19 BJSJ5J-j6LpZ
V0s66sX5uW|-38 15 20 6Lsc1IvgEMcU
V0s66sX7Eq5sjqW|80 13 22 EMVq1IaTBRTM
V0s66sX7q3Isjr6|14 12 19 6LphAI-jTaha
V0s66sX7q55sW6|18 15 19 SZxZ1IZx6Lvg
V0s66sX7q5IsJJ|36 14 16 6LaT5QvgBJ-j
V0s66sX7q5qhqjqW|-6 13 19 6Lqi1ImeEMtd
V0s66sX7q5r5qW6|23 12 20 6Lvg1IqiBRhZ
V0s66sX7q5rIqJJ|4 12 17 6Lvg5XgRLRYR|-1 12 15 1IpZ6LZSISvg|-11 12 16 BJpZEMZS
V0s66sX7qI5sW6|-30 12 26 SZaT6L-j5QjZ
V0s66sX7qIqVqj6|11 12 18 BJZSJSx343-j|-21 12 18 SawbAIqiBRtd|-25 12 18 1IZSIS-jSDsk
V0s66sX7qIr5qW6|-13 13 15 BJnf1Iwn6LZS
V0s66sX7qIsj|48 15 23 SZ-jBRjZAQZj
V0s66sX7qV5sW6|102 14 23 SbaT3dskbkxq
V0s66sX7qVIsJJ|257 15 22 TavgBRphahxh
V0s66sX7qVqHrJq6|22 13 22 6LzY
V0s66sX7qVqVqj6|12 10 13 BJoY6Lvg5Czq|-12 10 16 1IaT3Lvg5Xsc|-12 10 19 BRaR3Rrb1Ivg
V0s66sX7qVr1qWqW|86 13 22 1IaTFVjk3LkM
V0s66sX7qVr4qWrJ|11 13 21 TajS6LScBRcL
V0s66sX7qVr5qW6|144 13 22 5QzYQ-_-3dyz
V0s66sXqkqHVqW6j|91 12 18 5Qja6L-jBRaR
V0s66siqKsj6|-10 13 17 6LzqBRqV4BVD
V0s66siqksW6|154 16 25 3dskbkxq5Cyx
V0s66skEq57sW6qJ|182 13 20 EMVqTaqa5Cab
V0s66skq375sW6r6|38 13 22 1IaT6L-qBRYh
V0s66skq3I7sW6qj|223 13 27 3dyzTaxqAIqa
V0s66skq51sW6qj|33 12 23 1IZx6Lvg5Xwp|30 12 26 6Lvg1IZx5Xwp|-13 12 20 3LZx5Xvp9Hme
V0s66skq57rHq66rW|38 14 17 5XvpAQmeXpwp
V0s66skqK5qIqj66|19 12 15 3CgZTavg6LwU
V0s66skqKrHqJrW|53 12 22 BRxZ6LwU5Cqi
V0s66skqV7sR6qJ|129 12 15 1IaT5CqV45og|87 12 22 5CphTahaCdyx|77 12 22 6Lvg1I-j5Cph
V0s6JqkqIuW|-109 12 22 5E-j1IwU6Cvg|-126 12 26 1I-j5EwU6Cvg|-131 12 24 DLSL6L-jBRvg
V0s6JqkqIv6|-50 12 22 1I-jBJSJ5Jvg
V0s6JqkqKqIqhqjqW|13 16 19 5E-j6CskBRYR
V0s6JqkqKqIrijj|1 13 15 1Ivg5EzsBJph|-4 13 18 BJvg5Eph1Iuv|-4 13 20 5Evg1IzsBJph
V0s6JqkqKqV5sW6|-46 12 23 SZxZ6LwU5Cvg|-54 12 23 5EZS1I-jISjS|-55 12 18 1IZRI1vgBJwi
V0s6JqkqKqVqVqj6|-5 12 19 SagYAIwbBRqi|-7 12 22 1IZRICgY5Evg|-8 12 18 3CZS1I-jISjS
V0s6JqkqKqVr5qW6|2 13 19 SaoYAIrj6Lvg|-13 13 18 SZiZBJ-j5Ezh|-15 13 15 5EZSESiaSE-j
V0s6JsIKu6|-151 15 24 1Iqa5EvgIStd
V0s6JsKKi5sW6|-85 11 21 FNtd5EZS1IdU|-89 11 15 BJZR1Bqa5Cvg|-104 11 21 5C-jBJZSUcSJ
V0s6JsKKq55sW6|-139 11 21 SZxZ3LZY1Ivg|-168 11 19 BJZSFNtdUcwb|-187 11 23 5E-jFNjSBJSY
V0s6JsKKq5qVqj6|-45 13 26 BRZS1IqaISxR
V0s6JsKKq5r5qW6|-74 10 14 BRZS1Ivg2KzP|-76 10 17 BJvg1I-qFVZR|-85 10 18 5EtdUdvgSZiZ
V0s6JsKKq5sj|-70 11 20 FNZS1ItdUcqa|-83 11 19 BJvgFNtd5EZS|-89 11 21 BRZS1IqaISxR
V0s6Wqkq5uW|-63 11 16 1I-jBJSJ5Jvg|-88 11 19 BJSJ5Jvg3CgR|-110 11 21 BRrb6C-jAQvg
V0s6Wqkq7qIrIqJJ|16 13 19 6LmeAQvgBRYR|10 13 21 1Ime6LnXBRYR|3 13 15 AQnf6Lvg5Cwn
V0s6Wqkq7qIrijj|11 12 19 6Lzs5Qvg46qi|8 12 19 5Qvg6LzsAIqi|7 12 19 AI-jSajZBRYR
V0s6Wqkq7qVqVqj6|15 12 17 SagYAIwb6Lqi|14 12 21 SZgZBRwbAQqi|6 12 15 BJZSJSx343-j
V0s6Wqkq7qir4qWrJ|-10 12 18 1IpZSZjZ6LZI|-14 12 18 6LpZSZaSLaxZ|-41 12 24 BJpZSZjZ6Lvg
V0s6Ws5Xtj|-130 14 20 1I-jBRSJ5Jvg|-134 14 22 BRvg5X-j6CwU|-148 14 23 BJ-j1IwU3BSJ
V0s6Ws5XuJ|2 12 16 BJ-jJSqa6LzY
V0s6Ws7XVqhqjqW|-9 11 15 6LqiBRpZ2c|-11 11 23 1I-j6LpZSZjZ|-35 11 19 5XgR8OmeXCqi
V0s6Ws7XVr5qW6|-3 12 18 6L-j1IwU5Xvp|-8 12 19 1Ivg6LwU5Xuw|-14 12 29 6C-j1IqaCMvg
V0s6Ws7XiqVqj6|3 11 20 SagYAIZRIRYR|-16 11 17 SZgZBRvg5C-j|-17 11 16 3CtdBJskEMzs
V0s6Ws7Xir5qW6|-12 13 18 SaoY6LvgAIZR|-40 13 18 BJvg1B-jAIzh|-46 13 26 SZiZBR-j1Izq
V0s6Ws7Xq5r4qWrJ|-35 11 21 6LpZLazhBRjS|-59 11 23 1IzY6LphBRaR|-77 11 17 BJpZSZjZEMvg
V0s6qksVsj|7 13 21 BRqi5Czq6Lvp|6 13 19 6LqiBR-jAQzq|6 13 20 AQqi6L-jBRzq
V0s6qksisj|17 16 24 BRaRKRpZ6L-j
V0s6shqkvJ|139 13 22 BRrj5JpZ6Cja
V0s6skisj|91 17 23 BRqi1IpZ6LZS
V0s6skq5sj|166 17 28 5Xwn1I-j3Cqi
V0s6skqIr5Hq66rW|-32 11 16 1Isk6Lzs5Xvp|-38 11 13 5XvpBJmeXpwp|-44 11 15 BJvg5ChZSZjZ
V0s6skqiqHUqWq6q6|-89 12 14 1IpZSZjZ5XZI|-115 12 18 BJpZSZjZ5Cwi|-172 12 22 6LjS5XScXgpg
V0s6skr5sj|180 17 30 Sb-jBRpZ5Jqi
V0s6skrIsj|208 16 27 BRtlFVcV6Lph
V0s6skrVsj|121 16 26 BRog5JpZ1BwU
V0s6skrht6|102 15 23 6LphBRog1Ieo
V0s6skriqj|71 16 26 BRqiAIpZSaoY
V0s6sks5qj|88 14 26 BRqi6LpZ5Jwe
V0s6skt5qj|148 16 19 BRqi1IvgRZga
V0s6sktIqj|62 15 20 BRph1Izs6L-j
V0s6sktUsW|127 17 25 BRogAQpZQZgZ
V0s6sktVqj|71 16 26 BRqi5JpZSaoY
V0s6uI57sJ6|-10 12 14 AIvgBRwb6Lqi|-17 12 19 6LmeAIvg5CwU|-29 12 19 5XwpXpvp6Lqi
V0s6uIKqHqjqW|-32 12 18 6LmeEMxo5Ega|-49 12 17 DTqi6L-qAIph|-62 12 17 AIgaBRYRIRak
V0s6uIKqiqJJ|-10 11 18 6L-qAIvgBR|-28 11 19 AIvg6Lphahzh|-34 11 15 1GvgGQphahzh
V0s6uXqVqj6|99 13 20 Zgvg6Lqa5X-q
V0s6uiqKqj66|182 13 14 gnwn5XvgXgng
V0s6ukqI5qW6|-2 12 17 ahqaBRaR3Rxh|-5 12 20 DTgY6LvgAI-l|-5 12 18 6LhaLavpapwp
V0s6uk|103 13 16 BRph6LhaLa-j
V0s6wHqj6qJ|72 15 17 5Q-j6LqaBJzh
V0s6wgqW6qJ|109 14 17 6L-jBRoY5Xvg
V0sJ6sV7uj|-146 11 17 BRqaFVphCKzs|-182 11 22 1IqaFVzqUctl|-207 11 21 FVpZBRwU2T-j
V0sJ6sX3q5sjqW|-383 14 22 BRqi2KogKD-j|-412 14 25 5EqiAQvgBRZQ|-430 14 18 BJqi2KvgKDxj
V0sJqksIsj|-52 13 21 LTskCKzs6LoY
V0sJqksVsj|-68 14 26 CSvg1IzY8GgR
V0sJqksisj|19 12 19 BRpZ1I-j2cvg
V0sJskisj|9 15 20 CSwn6LmeBJqi
V0sJskqIsj|-24 15 24 6LoY9Hsk29-j
V0sJskqVsj|44 17 26 Tavg6Lphahzh
V0sJskqisj|24 14 18 EMqi5EoYAQzq
V0sJskr5sj|110 13 18 TctlBRpZ6Lvg
V0sJsksht6|-23 16 20 CKoY9HskAQvg
V0sJsktHsW|3 13 20 CSqi6LoYEMpZ
V0sJsktIqj|22 14 18 CSoY6LqiBRYR
V0sJuXqHrJq6|36 13 19 1Iphahzh6LwU
V0sJuXqVqj6|40 16 23 ahzh6L-jEMy-
V0sJuXr5qW6|90 13 21 CSvg5XzYAIY6
V0sJuXshrJ|129 14 16 6LoYCKphahqb
V0sJwGqj6r6|51 13 19 6LwUCKoY5C-j
V0sJwKHqJ6rJ|40 13 20 hoxo6LzhCKjU
V0sW6qkqVv6|-176 13 24 1IpZBRvgCSqa|-176 13 26 5EvgBRpZ1IUN|-183 13 19 BRpZ1I-j5Eog
V0sW6qkqXq55sW6|-115 13 22 5EvgBRaRAItd
V0sW6qkqXq5irjj|-112 12 15 UcqaBRaR6Lvg|-126 12 18 UdqaBJvg5Ewi|-173 12 23 5EdUBR-j2cog
V0sW6qkqXqIqHrJq6|-124 12 14 AQtdUd-qBJpZ
V0sWqkqIqVsj6|-37 12 17 BJrb5E-j6Nvg|-57 12 27 5EzYBJxqAQZQ|-88 12 18 6NvgBJwb1IzP
V0sWqkqIt4qWrJ|-33 12 14 BJpZJSjS5Evg
V0sWqkrIsj|43 14 18 BR-j5EpZ6Lsk
V0sWqkrVsj|62 18 29 5EpZCSZSESog
V0sWqkrisj|16 14 24 AQsk5Ezs6Lvg
V0sWqksIsj|19 15 19 AQ-j5EpZQZjZ
V0sWqksVsj|53 16 29 6LqiBR-jAQzq
V0sWqksisj|135 16 30 BRtlFVcUCSpZ
V0sWqkt5sj|43 14 23 6LpZ5EogAQ-j
V0sWqktHt6|54 15 23 AQ-j1Iqa6LaS
V0sWqktIqj|46 17 23 6LpZ5E-jBRsk
V0sWqktVqj|60 16 30 5EpZAQogBRqi
V0sWqkthsW|26 15 19 BRpZ5EwbAQqi
V0sWqktiqj|18 14 17 5EpZ6LwUAQqi
V0sWqku5qj|46 17 29 BRqaRaha3xyx
V0sWqkuIqj|26 16 26 5EpZ6LoY46-j
V0sWqkuUt6|16 14 22 AQog6LpZBRsk
V0sWqkuVqj|81 15 26 AQvgBRpZ6Lqi
V0sWqkuiqj|19 18 27 BRpZ5E-j6Lzs
V0sWqkv4sW|62 14 20 AQskBRph1Izs
V0sWqkv5qj|39 15 23 BR-jAQog1IpZ
V0sWskq5sj|-138 15 23 FNtdUcqaAIzh
V0sWskqIsj|-99 14 27 5Evg1ItdUdxc
V0sWskqVsj|43 12 21 UbpZ5NskbkwN
V0sWskqisj|55 12 17 BRpZ2cwU1Ivg
V0sjqkrisj|-9 14 16 BRqi6LoYCK-j
V0sjqks5sj|-12 12 17 AQvgBJrb
V0sjqksisj|65 13 20 CSoY1Ime6Lvg
V0sjsk5sj|19 15 17 BRpZ2TwbAQ-j
V0sjskVsj|-2 12 15 CSvg6L-j1Iqa
V0sjskisj|-29 14 21 BRoYAI-j6Lvg
V0sjskq5sj|-44 14 18 AIvgBRpZRaga
V0sjskqIsj|40 15 18 BRqi2Tnf6Lwn
V0sjskqVsj|258 15 23 VczsBRpZ1IoY
V0xi5sW6|-85 12 25 AIzhBRaSIQZQ|-91 12 26 CKvgBRzh1I-j|-103 12 18 BJvgCSwi6LZS
V4jWq66r8qO4qV7sW6rJ|70 11 14 ahSh1IvgROzq|-32 11 25 2KzYROogKYSY|-65 11 16 ROxpOHSYHKzq
V4qJ6j66qKYq95qT57qHUqJ6q6j6|3 16 22 QXjSIRYf8Oy-
V4qJ6q66r8q95qi7qHUqJ6q6q6|-13 14 19 QXjSLRzYRgYD
V4qWq6rLsI7qHr66q6|152 12 20 2TwiCKtlFVzY|126 12 18 EM-q5Ewb1Bqk|113 12 18 ahzh1I-jIXy-
V4rj6sXqi7sW|121 11 14 AQvgQZxZ6LwU|98 11 13 2KwbAQqi8G-q|95 11 17 5JoYRYvg2Tqi
V4s6uV7qIqj6|37 14 27 BRwb6Lqi5CgY
V4s6uV7qiqW6|42 13 18 BRoYAIvg6L-q
V5rW6sXqi75r4q6JrJ|119 15 20 1IphCSzq6Ltl
V5rjuV75sJJ|142 13 17 CSph8Ozq6L-j
V5s6uX5sW6|117 14 22 Ziwi6L-jBRoY
V6JJr66q8bqUqV75sJ66r6|-42 13 29 BRzP8GPI9Iy-
V6rj6sXr75sj|217 14 22 1IvgFVph
]=]
 Vision.extraCount=6548
 -- Compact, lossless board signature. No truncated hash and no move history
 -- assumptions. Sorted rows let us read just one line without parsing a book
 -- into thousands of live tables. See tools/pack_book.py for the encoder.
 local alphabet="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
 local digit,squares,initial={},{},start()
 for i=1,64 do digit[i-1]=alphabet:sub(i,i);squares[digit[i-1]]=sq(S[i]) end
 local function encoded(b)
  local mask=(not b[-25] and ((not b[-28] and 1 or 0)+(not b[-21] and 2 or 0)) or 0)
    +(not b[-95] and ((not b[-98] and 4 or 0)+(not b[-91] and 8 or 0)) or 0)
  local out={digit[mask*2+(b.s==1 and 1 or 0)],digit[epKey(b)%10]}
  local skip=0
  for i=1,64 do
   local q=S[i]
   if b[q]==initial[q] then skip=skip+1
   else
    while skip>=4 do
     local blocks=math.min(12,F(skip/4))
     out[#out+1]=digit[51+blocks];skip=skip-4*blocks
    end
    out[#out+1]=digit[13*skip+6+b[q]]
    skip=0
   end
  end
  return table.concat(out).."|"
 end
 local function lookup(b)
  if b.ply and b.ply>50 or b.half and b.half>12 then return end
  local code=encoded(b)
  local left,right=3,#extra
  while left<=right do
   local mid=F((left+right)*.5)
   while mid>left and extra:byte(mid-1)~=10 do mid=mid-1 end
   local prefix=extra:sub(mid,mid+#code-1)
   if prefix==code then
    local last=extra:find("\n",mid,true)
    local options={}
    for row in extra:sub(mid+#code,last-1):gmatch("[^|]+") do
     local cp,d,peak,line=row:match("^(%-?%d+) (%d+) (%d+) (.+)$")
     if not line then return end
     local pv,j={},1
     while j<=#line do
      local u=squares[line:sub(j,j)]..squares[line:sub(j+1,j+1)]
      if line:sub(j+2,j+2)=="~" then u=u..line:sub(j+3,j+3);j=j+2 end
      pv[#pv+1]=u;j=j+2
     end
     options[#options+1]={pv,tonumber(cp),tonumber(d),tonumber(peak)}
    end
    if #options>0 then return {position=b,engine="19",options=options} end
    return
   elseif prefix<code then left=extra:find("\n",mid,true)+1
   else right=mid-1 end
  end
 end
 function Vision.reviewed(b,seen,style,legacy)
  if b.assumed or b.limited or (b.half or 0)>12 then return end
  local k=key(b)
  local r=index[k]
  if not r or r.engine~="19" then r=lookup(b) or r end
  if not r or (not legacy and r.engine~="19") or r.position.s~=b.s or not same(b,r.position) or seen and (seen[k] or 0)>1 then return end
  local opts=r.options
  -- Vary the repertoire only on true ties at the same depth.
  local offset=(b.s==-1 and style or 0)%#opts
  if opts[1][2]~=opts[1+offset][2] or opts[1][3]~=opts[1+offset][3] then offset=0 end
  local candidates,first,chosen={},nil,nil
  for i=1,#opts do
   local v=opts[1+(offset+i-1)%#opts]
   local m=notation(b,v[1][1])
   if m and (not seen or (seen[key(play(b,m))] or 0)<2) then
    candidates[#candidates+1]={u=v[1][1],v=v[2],d=v[3],peak=v[4],line=v[1]}
    if not first then chosen=v;first=m end
   end
  end
  if not first then return end
  return first,{score=chosen[2],bookDepth=chosen[3],bookPeak=chosen[4],bookEngine=r.engine,depth=0,peak=0,nps=0,nodes=0,cuts=0,elapsed=0,
   pv={table.unpack(chosen[1])},candidates=candidates}
 end
end

-- Stateless board-space geometry. One emitter drives both Roblox Frames
-- and the offline renderer. Coordinates refer to cell centres in the overlay.
Coach.arrowNames={"Ход","Ход + ответ","Три хода","Связки","Скрыты"}
function Coach.draw(grid,board,move,r,mode,option,emit)
 if not grid or not move or not board or mode==5 or grid.textOnly and not grid.ruler then return end
 local d=grid.d
 if not d or d<9 then return end
 local atan2=math.atan2 or math.atan
 local function point(i)
  if grid.s==-1 then i=119-i end
  return grid.x+(i%10-1)*d,grid.y+(9-F(i/10))*d
 end
 local function center(i)
  local x,y=point(i)
  return {x,y}
 end
 local function plate(id,i,size,color,alpha,stroke,z,radius)
  local x,y=point(i)
  emit(id,"rect",x,y,d*size,d*size,0,color,alpha,z,radius*d,stroke)
 end
 local function stroke(id,a,b,w,color,alpha,z,role)
  local dx,dy=b[1]-a[1],b[2]-a[2]
  local distance=math.sqrt(dx*dx+dy*dy)
  if distance<.05 then return end
  emit(id,"rect",(a[1]+b[1])*.5,(a[2]+b[2])*.5,distance+w,w,
   math.deg(atan2(dy,dx)),color,alpha,z,w*.5,nil,nil,role)
 end
 local function mix(a,b,t)
  return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t}
 end
 local function dashed(id,a,b,w,color,alpha,z)
  local length=math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2)
  local n=math.min(15,math.max(2,F(length/(d*.37)+.5)))
  for k=0,n-1 do
   stroke(id..k,mix(a,b,(k+.05)/n),mix(a,b,(k+.58)/n),w,color,alpha,z)
  end
 end
 local function badge(id,i,txt,color,small)
  if d<27 or not txt then return end
  local x,y=point(i)
  local size=math.max(12,math.min(30,d*(small and .30 or .36)))
  local offset=math.min(.33*d,.48*d-size/2)
  emit(id,"text",x+offset,y-offset,size,size,0,color,0,3,size*.5,1.3,txt)
 end
 local function arrow(id,b,m,color,main,ghost,tag,lane)
  local a,t=center(m[1]),center(m[2])
  local dx,dy=t[1]-a[1],t[2]-a[2]
  local len=math.sqrt(dx*dx+dy*dy)
  if len<.1 then return end
  -- For c7-c5 and c7-c6, for instance, give the secondary shaft
  -- a parallel lane. Square highlights and labels remain anchored.
  if lane and lane~=0 then
   local x,y=-lane*d*dy/len,lane*d*dx/len
   a,t={a[1]+x,a[2]+y},{t[1]+x,t[2]+y}
  end
  local width=math.max(main and 2.5 or 1.65,math.min(main and 14 or 8,d*(main and .117 or .064)))
  local border=math.max(1.7,width*.49)
  local bend
  if A(b[m[1]])==2 and math.min(A(dx),A(dy))>.5*d then
   bend=A(dx)>A(dy) and {t[1],a[2]} or {a[1],t[2]}
  end
  local first,last=bend or t,bend or a
  local initial=math.sqrt((first[1]-a[1])^2+(first[2]-a[2])^2)
  local final=math.sqrt((t[1]-last[1])^2+(t[2]-last[2])^2)
  local start=mix(a,first,math.min(.32,.23*d/initial))
  local ux,uy=(t[1]-last[1])/final,(t[2]-last[2])/final
  local tip={t[1]-.12*d*ux,t[2]-.12*d*uy}
  local size=d*(main and .245 or .18)
  local function wing(s) return {tip[1]-size*(ux+.74*s*uy),tip[2]-size*(uy-.74*s*ux)} end
  local w1,w2=wing(1),wing(-1)
  if main then
   plate("origin",m[1],.79,color,.91,math.max(1.2,d*.024),2,.15)
   plate("target",m[2],.87,color,.78,math.max(1.6,d*.037),2,.15)
   plate("halo",m[2],.96,color,.90,nil,1,.20)
   -- The high-contrast casing stays visible on both light and dark skins.
   for layer=1,2 do
    local shadow=layer==1
    local ink=shadow and "ink" or color
    local w=width+(shadow and border or 0)
    local prefix=id..layer
    local alpha,z=shadow and .28 or .045,shadow and 2 or 3
    if bend then stroke(prefix.."leg",start,bend,w,ink,alpha,z) end
    stroke(prefix.."shaft",bend or start,tip,w,ink,alpha,z,"DogmaArrow")
    stroke(prefix.."left",tip,w1,w,ink,alpha,z,"DogmaArrow")
    stroke(prefix.."right",tip,w2,w,ink,alpha,z,"DogmaArrow")
   end
   stroke("facet",mix(tip,w1,.59),mix(tip,w2,.59),width*.91,color,0,3)
   local offset=width*.18
   local p,q=mix(bend or start,tip,.05),mix(bend or start,tip,.72)
   stroke("light",{p[1]+uy*offset,p[2]-ux*offset},{q[1]+uy*offset,q[2]-ux*offset},
    math.max(1,width*.18),"light",.56,3)
  else
   local line=ghost and dashed or stroke
   if bend then line(id.."leg",start,bend,width,color,.29,1) end
   line(id.."shaft",bend or start,tip,width,color,.29,1)
   stroke(id.."a",tip,w1,width,color,.17,1)
   stroke(id.."b",tip,w2,width,color,.17,1)
   plate(id.."ring",m[2],.76,color,.91,math.max(1,d*.022),1,.13)
  end
  badge(id.."tag",m[2],tag,color,not main)
 end
 local list=r and (r.compared or r.candidates) or {}
 local line=r and r.pv
 local main=move
 if option and option>1 and list[option] then
  main=notation(board,list[option].u) or move
  line=list[option].line
 else option=1 end
 local best=option==1
 local grade=best and r and r.grade
 local color=not best and (option==2 and "blue" or "violet") or
  grade=="brilliant" and "diamond" or (grade=="sacrifice" or grade=="great") and "gold"
  or grade=="book" and "aqua" or "mint"
 local tag=main[3] and (" PNBRQ"):sub(main[3]+1,main[3]+1) or not best and tostring(option)
   or grade=="brilliant" and "!!" or grade=="sacrifice" and "!" or best and r and r.score==99999 and "#"
   or grade=="great" and "!" or nil
 if mode==2 and line and line[1]==uci(main) and line[2] then
  local child=play(board,main)
  local reply=notation(child,line[2])
  if reply then arrow("reply",child,reply,"coral",false,true,nil) end
 elseif mode==3 then
  local paths={}
  local function occupy(m)
   local dir=step[m[1]][m[2]]
   if not dir then return 0 end
   local key=m[1]*32+dir
   local prior=paths[key] or 0
   paths[key]=prior+1
   return prior==0 and 0 or prior==1 and .18 or -.18
  end
  occupy(main)
  for i=1,math.min(3,#list) do
   local x=list[i]
   if i~=option and x.v and x.d>0 then
    local m=notation(board,x.u)
    if m then arrow("alt"..i,board,m,({"mint","blue","violet"})[i],false,false,m[2]~=main[2] and tostring(i) or nil,occupy(m)) end
   end
  end
  if not tag then tag=tostring(option) end
 elseif mode==4 then
  local motif=best and r and r.motifs or Coach.tactics(board,main)
  local pin=motif.pin or Coach.pins(board,board.s,true)[1] or Coach.pins(board,-board.s,true)[1]
  if pin then
   dashed("pin",center(pin.from),center(pin.anchor),math.max(1.8,.062*d),"gold",.13,1)
   plate("pinned",pin.victim,.68,"gold",.89,math.max(1.7,d*.037),2,.34)
  end
 end
 arrow("main",board,main,color,true,false,tag)
end

local function layout(w,h,g,mini,rx,ry)
 local scale=math.max(.78,math.min(1.28,math.min(w,h)/420))
 local bw,bh=mini and 206 or 270,mini and 50 or 386
 scale=math.min(scale,(w-16)/bw,(h-16)/bh)
 if g and (not g.textOnly or g.ruler) and not mini then
  local side=math.max(w-g.x-7.5*g.d,g.x-.5*g.d)-16
  if side>=bw*.8 then scale=math.min(scale,side/bw) end
 end
 local pw,ph=bw*scale,bh*scale
 local x,y=w-pw-10,(h-ph)/2
 if g and (not g.textOnly or g.ruler) then
  local right=g.x+7.5*g.d
  local below=g.y+7.5*g.d
  if w-right>=pw+16 then x=right+(w-right-pw)/2
  elseif g.x-g.d*.5>pw+16 then x=(g.x-g.d*.5-pw)/2
  elseif h-below>ph+16 then y=below+(h-below-ph)/2;x=(w-pw)/2
  elseif g.y-g.d*.5>ph+16 then y=(g.y-g.d*.5-ph)/2;x=(w-pw)/2
  elseif not mini then return layout(w,h,g,true,rx,ry) end
 end
 if rx then x=rx*w;y=ry*h end
 return math.max(6,math.min(w-pw-6,x)),math.max(6,math.min(h-ph-6,y)),bw,bh,scale,mini
end
-- Offline self-play: bounded residual evaluation, no external training data.
local function selfplay(options)
 local o=options or {}; local weights={table.unpack(o.weights or trainedWeights)}; local games=0; local accepted=0
 local seed=o.seed or 12345
 local function random() seed=(seed*48271)%2147483647; return seed/2147483647 end
 local function match(w,bw,noise,depth)
  local b=start(); local seen={}; local samples={}; local result; local half=0; local contexts={cache(),cache()}
  contexts[1].learnWeights=w; contexts[2].learnWeights=bw
  for ply=1,(o.maxPlies or 160) do
   local l=moves(b); local k=key(b); seen[k]=(seen[k] or 0)+1
   if #l==0 then result=hit(b,king(b),-b.s) and -b.s or 0; break end
   if dead(b) or seen[k]>=3 then result=0; break end
   local ctx=contexts[b.s==1 and 1 or 2]; metrics(ctx); ctx.collect=true; ctx.seen=seen
   local deadline=os.clock()+(o.seconds or .04)
   local v,m
   for d=1,depth do
    local score,move=search(b,d,-200000,200000,0,function() return os.clock()<deadline end,nil,ctx)
    if not move then break end
    v,m=score,move
    ctx.completedScores=ctx.rootScores
   end
   if not m then return nil,samples end
   if v and A(v)<90000 then samples[#samples+1]={x=learningFeatures(b),v=v*b.s} end
   if v and random()<noise then
    local pool={m}; for _,row in ipairs(ctx.completedScores or {}) do
     if row.flag==0 and row.v>=v-45 and uci(row.m)~=uci(m) then pool[#pool+1]=row.m end
    end
    m=pool[1+F(random()*#pool)]
   end
   if A(b[m[1]])==1 or b[m[2]]~=0 then half=0 else half=half+1 end
   b=play(b,m)
   if half>=100 then result=0;break end
  end
  return result,samples
 end
 for g=1,(o.games or 4) do
  local depth=math.min(o.maxDepth or 4,2+F(g/8)); local noise=math.max(.02,.2*.95^(g-1))
  local result,samples=match(weights,weights,noise,depth)
  if result~=nil then
   games=games+1; local candidate={table.unpack(weights)}
   for _,row in ipairs(samples) do
    local target=math.max(-1,math.min(1,row.v/600))*.7+result*.3
    local prediction=math.max(-1,math.min(1,row.v/600))
    for j=1,4 do candidate[j]=math.max(-35,math.min(35,candidate[j]+.8*(target-prediction)*row.x[j])) end
   end
   local score,finished=0,0
   for pair=1,3 do
    local a=match(candidate,weights,.03,depth); local z=match(weights,candidate,.03,depth)
    if a~=nil and z~=nil then score=score+a-z;finished=finished+2 end
   end
   if finished==6 and score>=2 then weights=candidate;accepted=accepted+1 end
  end
 end
 return weights,games,accepted
end

-- Local analysis in a standard Lua interpreter (Linux / Termux).
-- No process is started by the game UI. The optional CLI uses a private FIFO
-- for a persistent UCI session. Only the fixed executable "stockfish" is used.
local function localEngine()
 if not (io and io.popen and os and os.execute) then return nil,"Нужен обычный Lua с io.popen" end
 local init=io.popen([[command -v stockfish >/dev/null || exit 1
 d=$(mktemp -d) || exit 1
 mkfifo "$d/in" && echo "$d" || rmdir "$d"]],"r")
 if not init then return nil,"Не удалось открыть процесс" end
 local dir=init:read("*l")
 init:close()
 if not dir then return nil,"Нужны stockfish, mktemp и mkfifo в PATH" end
 local file=dir.."/in"
 local quoted="'"..file:gsub("'","'\\''").."'"
 local response=assert(io.popen("exec stockfish <"..quoted,"r"))
 local command=assert(io.open(file,"w"))
 os.remove(file);os.remove(dir)
 command:setvbuf("line")
 local function send(s) assert(command:write(s,"\n"));command:flush() end
 local low,high,limitStrength,engineName
 local function wait(token)
  for line in response:lines() do
   engineName=line:match("^id name (Stockfish.*)") or engineName
   if line:match("^option name UCI_Elo ") then
    local x,y=line:match("min (%d+) max (%d+)");low,high=tonumber(x),tonumber(y)
   end
   if line:match("^option name UCI_LimitStrength ") then limitStrength=true end
   if line==token then return true end
  end
  error("Stockfish завершился до "..token)
 end
 send("uci");wait("uciok")
 send("setoption name Threads value 1")
 send("setoption name Hash value 128")
 send("setoption name Move Overhead value 1")
 send("isready");wait("readyok")
 local engine={name=engineName}
 function engine.close()
  if command then
   pcall(send,"quit");command:close();response:close();command=nil
  end
 end
 function engine.strength(elo)
  if not limitStrength or not low or not high or elo<low or elo>high or elo~=F(elo) then
   return nil,"UCI_Elo outside supported range or option unavailable"
  end
  send("setoption name UCI_LimitStrength value true")
  send("setoption name UCI_Elo value "..elo)
  send("isready");wait("readyok");return true
 end
 function engine.analyze(raw,ms,depth,reset)
  if type(raw)~="string" or raw:find("[\r\n%z]") then return nil,"Неверная строка" end
  local base,seq=raw:match("^(.-)%s+moves%s+(.+)$")
  base=base or raw
  base=base:match("^%s*(.-)%s*$")
  if base:match("^%S+%s+[wb]%s+%S+%s+%S+$") then base=base.." 0 1" end
  local b=base=="startpos" and start() or fen(base)
  if not Vision.valid(b) then return nil,"Проверьте FEN" end
  if base~="startpos" then
   for i,c in pairs({[21]="Q",[28]="K",[91]="q",[98]="k"}) do
    local s=i<30 and 1 or -1
    if not b[-i] and (b[i]~=4*s or b[s==1 and 25 or 95]~=6*s) then return nil,"Недопустимая рокировка "..c end
   end
   if not base:match("^%S+%s+[wb]%s+%S+%s+%S+%s+%d+%s+%d+$") then return nil,"Проверьте поля FEN" end
   base=base:gsub("%s+"," ")
  end
  local position=base=="startpos" and base or "fen "..base
  if seq then
   for word in seq:gmatch("%S+") do
    local m=notation(b,word)
    if not m or uci(m)~=word then return nil,"Нелегальный ход "..word end
    b=play(b,m)
   end
   position=position.." moves "..seq:gsub("%s+"," ")
  end
  if not moves(b,true,true).any then return nil,hit(b,king(b),-b.s) and "Мат" or "Пат" end
  if dead(b) then return nil,"Недостаточно материала" end
  if reset then send("ucinewgame");send("isready");wait("readyok") end
  send("position "..position)
  local limit=(depth and ("depth "..math.min(96,math.max(1,F(depth))).." ") or "").."movetime "..math.min(30000,math.max(10,F(ms or 795)))
  send("go "..limit)
  local exact={}
  local r={depth=0,peak=0,nodes=0,elapsed=0,pv={},source=engineName or "Stockfish NNUE"}
  for line in response:lines() do
   if line:match("^info depth ") and line:find(" pv ") then
    local d=tonumber(line:match("depth (%d+)"))
    local score=tonumber(line:match("score cp (%-?%d+)"))
    local mate=tonumber(line:match("score mate (%-?%d+)"))
    if mate then score=(mate>0 and 1 or -1)*(100000-2*A(mate)+(mate>0 and 1 or 0)) end
    if d and score and not line:find("bound") then
     r={source=engineName or "Stockfish NNUE"}
     r.depth=d;r.peak=tonumber(line:match("seldepth (%d+)")) or d
     r.score=score;r.nodes=tonumber(line:match("nodes (%d+)")) or 0
     r.elapsed=(tonumber(line:match("time (%d+)")) or 0)/1000
     r.pv={}
     for u in line:match(" pv (.*)"):gmatch("%S+") do r.pv[#r.pv+1]=u end
     if r.pv[1] then exact[r.pv[1]]=r end
    end
   elseif line:match("^bestmove ") then
    local u=line:match("^bestmove (%S+)")
    local m=notation(b,u)
    if not m or uci(m)~=u then return nil,"Некорректный ответ UCI" end
    r=exact[u] or r
    if r.pv[1]~=u then r.pv={u};r.score=nil;r.depth=0;r.peak=0 end
    local c=b
    for i,word in ipairs(r.pv) do
     local a=notation(c,word)
     if not a or uci(a)~=word then return nil,"Ошибка варианта на полуходе "..i end
     c=play(c,a)
    end
    return m,r
   end
  end
  return nil,"Нет ответа UCI"
 end
 return engine
end
-- Optional local adapter. The game and a separate, user-started POSIX
-- interpreter can share two small files. No network, dynamic code or shell
-- input from positions. By default the game runs only the Lua search.

do
 local letters="PNBRQK"
 function Bridge.fen(b)
  local out={}
  for rank=9,2,-1 do
   local n=0
   for f=1,8 do
    local x=b[rank*10+f]
    if x==0 then n=n+1 else
     if n>0 then out[#out+1]=tostring(n);n=0 end
     local c=letters:sub(A(x),A(x))
     out[#out+1]=x>0 and c or c:lower()
    end
   end
   if n>0 then out[#out+1]=tostring(n) end
   if rank>2 then out[#out+1]="/" end
  end
  local rights=""
  for _,v in ipairs({{25,28,1,"K"},{25,21,1,"Q"},{95,98,-1,"k"},{95,91,-1,"q"}}) do
   if not b[-v[1]] and not b[-v[2]] and b[v[1]]==6*v[3] and b[v[2]]==4*v[3] then rights=rights..v[4] end
  end
  return table.concat(out)..(b.s==1 and " w " or " b ")..(rights=="" and "-" or rights).." "..(b.e~=0 and sq(b.e) or "-").." "..(b.half or 0).." "..(F((b.ply or 0)/2)+1)
 end
 local sequence=0
 function Bridge.issue(b,ms,write)
  if type(write)~="function" then return end
  sequence=sequence+1
  local id=string.format("%d-%.0f-%d",os.time(),os.clock()*1e6,sequence)
  local head=id.."\t"..Bridge.fen(b).."\t"
  local raw=head..math.min(3000,math.max(15,F(ms))).."\n"
  local ok,res=pcall(write,Bridge.request,raw)
  if ok and res~=false then return head end
 end
 function Bridge.parse(head,b,raw)
  if type(raw)~="string" or #raw>4096 or raw:sub(1,#head)~=head then return end
  local line=raw:sub(#head+1)
  local d,peak,nodes,ms,score,pv=line:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%-?%d+)\t([a-h1-8qrbn ]+)\n$")
  if not d then return end
  d,peak,nodes,ms,score=tonumber(d),tonumber(peak),tonumber(nodes),tonumber(ms),tonumber(score)
  if d>256 or peak>512 or nodes>1e10 or ms>32000 or A(score)>100000 then return end
  local pos,main,first=b,{},nil
  for u in pv:gmatch("%S+") do
   if #main>=128 or not u:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then return end
   local m=notation(pos,u)
   if not m or uci(m)~=u then return end
   first=first or m;main[#main+1]=u;pos=play(pos,m)
  end
  if not first then return end
  return first,{source="Stockfish",unscored=d==0,depth=d,peak=peak,nodes=nodes,elapsed=ms/1000,
   nps=F(nodes*1000/math.max(ms,1)),score=score,pv=main,cuts=0,hits=0,pawnHits=0,
   candidates={{u=main[1],v=d>0 and score or nil,d=d,line=main}}}
 end
 -- Loopback only. No remote code, game identifiers or player data.
 -- Time in ms for one refinement. The first recommendation stays visible.
 function Bridge.budget(board,count,clock,touch,bookDepth)
  if count<=1 or clock and clock<=2.5 then return 0 end
  local units,pawns,targets=0,0,0
  for _,i in ipairs(S) do
   local p=A(board[i])
   if p>0 then units=units+1 end
   if p==1 then pawns=pawns+1 end
   if p>=2 and p<=5 and hit(board,i,board[i]>0 and -1 or 1) then targets=targets+1 end
  end
  local inCheck=hit(board,king(board),-board.s)
  local base=900+math.min(count,48)*10+math.min(targets,4)*90
  if inCheck then base=base+230 end
  if units<=12 and pawns>0 then base=base+360 end
  if board.prevTake then base=base+110 end
  if clock and clock>90 then base=base*1.35 end
  if touch then base=base*.80 end
  if clock then base=math.min(base,(clock-.65)*55) end
  if bookDepth and base<550 then return 0 end
  return base>=210 and F(math.min(2800,base)) or 0
 end
 function Bridge.accept(board,m,report,seen)
  if not report or not report.score or report.depth<1 then return false end
  local child=play(board,m)
  if report.score>0 and ((child.half or 0)>=100 or seen and (seen[key(child)] or 0)>=2) then
   return hit(child,king(child),-child.s) and not moves(child,true,true,true).any
  end
  return true
 end
 function Bridge.readBoard(board)
  return Bridge.fen(board)
 end
 function Bridge.makeMove(board,token,reply)
  if type(reply)~="table" or reply.id~=token or reply.engine~="Stockfish 19"
   or reply.fen~=Bridge.readBoard(board) or type(reply.pv)~="string" or #reply.pv>1200
   or type(reply.bestmove)~="string" or reply.pv:match("^%S+")~=reply.bestmove then return end
  for _,field in ipairs({"depth","seldepth","nodes","ms","score"}) do
   local n=reply[field]
   if type(n)~="number" or A(n)>1e10 or n~=F(n) or (field~="score" and n<0) then return end
  end
  if reply.depth<1 then return end
  local head=token.."\t"..reply.fen.."\t"
  local raw=head..string.format("%d\t%d\t%d\t%d\t%d\t%s\n",reply.depth,reply.seldepth,reply.nodes,reply.ms,reply.score,reply.pv)
  local move,report=Bridge.parse(head,board,raw)
  if move and uci(move)==reply.bestmove then
   report.source="Stockfish 19"
   return move,report,play(board,move)
  end
 end
 function Bridge.http(board,ms,deadline)
  if (Bridge.retryAt or 0)>os.clock() or (Bridge.active or 0)>=2 then return end
  sequence=sequence+1
  local token=string.format("%.0f-%d",os.clock()*1e6,sequence)
  local job={token=token}
  Bridge.latest=job
  Bridge.active=(Bridge.active or 0)+1
  task.spawn(function()
   local ok,m,r=pcall(function()
    local http=game:GetService("HttpService")
    local body=http:JSONEncode({id=token,fen=Bridge.readBoard(board),moves=Bridge.history[board],movetime=F(ms)})
    local opts={Url=Bridge.endpoint,Method="POST",
     Headers={["Content-Type"]="application/json"},Body=body}
    local send=type(request)=="function" and request or type(http_request)=="function" and http_request
    local response
    if send then response=send(opts) else response=http:RequestAsync(opts) end
    if not response or tonumber(response.StatusCode)~=200 or type(response.Body)~="string" or #response.Body>4096 then return end
    if os.clock()>deadline then return end
    return Bridge.makeMove(board,token,http:JSONDecode(response.Body))
   end)
   Bridge.active=Bridge.active-1
   job.done=true
   if Bridge.latest~=job then return end
   if ok and m and os.clock()<=deadline then
    job.move,job.report=m,r;Bridge.retryAt=0;Bridge.failures=0
   else
    Bridge.failures=math.min(5,(Bridge.failures or 0)+1)
    Bridge.retryAt=os.clock()+.5*2^Bridge.failures
   end
  end)
  return job
 end
 function Bridge.poll(head,b,read)
  if not head or type(read)~="function" then return end
  local ok,raw=pcall(read,Bridge.response)
  if ok then return Bridge.parse(head,b,raw) end
 end
 function Bridge.serve(dir)
  dir=(dir or ".").."/"
  local test=assert(io.open(dir..Bridge.response..".tmp","w"))
  test:close();os.remove(dir..Bridge.response..".tmp")
  local engine,why=localEngine();assert(engine,why)
  if engine.name~="Stockfish 19" then engine.close();error("Для файлового моста нужен Stockfish 19") end
  local last
  local function step()
   local file=io.open(dir..Bridge.request,"r")
   if not file then return end
   local raw=file:read(1024);file:close()
   if not raw or last==raw then return end
   local id,position,ms=raw:match("^(%d+%-%d+%-%d+)\t([^\n\t\r]+)\t(%d+)\n$")
   if not id then return end
   last=raw
   local stamp=tonumber(id:match("^%d+"))
   if A(os.time()-stamp)>3 or #position>160 or not fen(position) then return end
   local m,r=engine.analyze(position,math.min(3000,tonumber(ms)))
   if not m then return end
   local data=table.concat({id,position,r.depth,r.peak,r.nodes,F(r.elapsed*1000+.5),r.score or 0,table.concat(r.pv," ")},"\t").."\n"
   local path=dir..Bridge.response
   local out=assert(io.open(path..".tmp","w"));assert(out:write(data));out:close()
   assert(os.rename(path..".tmp",path))
  end
  print("DOGMA 13.0 ready • "..(engine.name or "Stockfish"));io.flush()
  local function run()
   while true do
    step()
    local ok=os.execute("sleep 0.025")
    if not ok then error("sleep 0.025 unavailable") end
   end
  end
  local ok,err=pcall(run);engine.close()
  if not ok then error(err) end
 end
end
if not game and arg and arg[1]=="--bridge" then return Bridge.serve(arg[2]) end

local function cli(args)
 local deep=args[1]=="--deep"
 local limit=deep and 10000 or tonumber(args[2]) or 795
 local e,err=localEngine()
 assert(e,err)
 local function once(raw)
  local m,r=e.analyze(raw,limit,deep and 41 or nil,args[1]=="--bench")
  if not m then print("error\t"..r);return end
  print(table.concat({uci(m),r.score or "?",r.depth,r.peak,r.nodes,r.elapsed,r.source,table.concat(r.pv," ")},"\t"))
 end
 local function main()
  local pos=table.concat(args," ",deep and 2 or 3)
  if pos~="" then once(pos);return end
  print("ready");io.flush()
  for raw in io.lines() do
   if raw=="quit" then break end
   once(raw);io.flush()
  end
 end
 local ok,msg=pcall(main);e.close()
 if not ok then error(msg) end
end
if not game and arg and (arg[1]=="--ultra" or arg[1]=="--deep" or arg[1]=="--bench") then return cli(arg) end

-- Offline entry point with the same mode, clock budget and guard as the UI.
function Bridge.refine(board,ctx,r,seconds,allow,tick)
  local boardKey,level=key(board),3
  ctx.ready=nil;ctx.cancelled=false;ctx.budget=seconds;ctx.guardWindow=.045;ctx.pause=allow
  if r.depth>=2 then ctx.ready={k=boardKey,half=board.half or 0,level=level,u=r.pv[1],d=r.depth,v=r.score,pv=r.pv} end
  local last,previous
  local function track(depth,move)
   previous,last=last,uci(move)
  end
  local move,why,deep=plan(board,level,ctx,tick,track)
  if not move or not deep then return end
  -- Keep the first hint on conflicting iterations. Never hide a verified win.
  if deep.score<=99000 then
   if deep.depth<=r.depth then return end
   if uci(move)~=r.pv[1] and (last~=uci(move) or previous~=last) then return end
  end
  deep.nodes=deep.nodes+r.nodes;deep.elapsed=deep.elapsed+r.elapsed
  deep.nps=F(deep.nodes/math.max(.001,deep.elapsed));deep.peak=math.max(r.peak,deep.peak)
  return move,why,deep
end
local function bestMove(board,level,clock,cap,context)
 if not Vision.valid(board) then return nil,"Недопустимая позиция" end
 level=level or 3
 if not modes[level] then return nil,"Неизвестный режим" end
 local cfg=modes[level]
 local now=clock or os.clock
 local startTime=now()
 local ctx=context or cache()
 ctx.cancelled=false;ctx.quick=false
 if ctx.maxDepth~=nil and (type(ctx.maxDepth)~="number" or ctx.maxDepth<1 or ctx.maxDepth>64 or ctx.maxDepth~=F(ctx.maxDepth)) then
  return nil,"Допустимая глубина от 1 до 64 полуходов"
 end
 ctx.target=ctx.maxDepth or cfg.depth
 if not ctx.skipBook and not ctx.maxDepth and not dead(board) and (board.half or 0)<100 then
  local m,report=Vision.reviewed(board,ctx.profile and ctx.profile.seen,ctx.repertoire,level==1)
  if m then
   m=Coach.personalBook(board,m,report,ctx.profile)
   Coach.describe(board,m,report,ctx,#moves(board))
   report.latency=now()-startTime;return m,"Книга",report
  end
 end
 local budget=math.max(.001,math.min(level==3 and 30 or cfg.limit,cap or cfg.limit))
 local reserve=math.min(.04,budget*.14)
 ctx.profile=ctx.profile or tracker();ctx.bot=-board.s
 ctx.budget=budget;ctx.guardWindow=math.min(.040,reserve)
 ctx.pause=function() return now()-startTime<budget end
 local stop=startTime+budget-reserve
 local function tick() return now()<stop end
 local move,label,r=plan(board,level,ctx,tick,function()end)
 if r then r.latency=now()-startTime end
 return move,label,r
end
-- Portable, dependency-free analysis. The module API remains available via dofile.
if not game and arg and (arg[1]=="--lua" or arg[1]=="--auto" or arg[1]=="--depth" or arg[1]=="--explain") then
 local at=arg[1]=="--depth" and 3 or 2
 local target=at==3 and tonumber(arg[2]) or nil
 if at==3 and (not target or target<1 or target>64 or target~=F(target)) then print("error\tГлубина от 1 до 64 полуходов");return end
 local cap=math.min(30000,math.max(10,tonumber(arg[at]) or 600))*.001
 local native
 if arg[1]=="--auto" and package and package.config:sub(1,1)=="/" then
  local ok,e=pcall(localEngine)
  if ok and e then
   if e.name=="Stockfish 19" then native=e else e.close() end
  end
 end
 learnBook()
 local function once(raw)
  local base,seq=raw:match("^(.-)%s+moves%s+(.+)$")
  base=base or raw
  local board=base=="startpos" and start() or fen(base)
  if not Vision.valid(board) then print("error\tПроверьте FEN");return end
  local ctx=cache()
  ctx.profile=tracker()
  ctx.maxDepth=target
  ctx.profile.seen[key(board)]=1
  if seq then
   local count=0
   for _ in seq:gmatch("%S+") do count=count+1 end
   local mine=count%2==0 and board.s or -board.s
   ctx.profile.lastObserved=key(board)
   for u in seq:gmatch("%S+") do
    local m=notation(board,u)
    if not m then print("error\tНелегальный ход "..u);return end
    local child=play(board,m)
    if board.s==mine then Coach.observeSelf(ctx.profile,board,m);Adapt.record(ctx.profile,board,child)
    else observe(ctx.profile,board,m) end
    board=child
   end
  end
  if native and (board.half or 0)<100 and ctx.profile.seen[key(board)]<3 then
   local ok,m,r=pcall(native.analyze,raw,F(cap*1000+.5))
   if ok and m and Bridge.accept(board,m,r,ctx.profile.seen) then
    print(table.concat({uci(m),r.score,r.depth,r.peak,r.nodes,r.elapsed,r.source,table.concat(r.pv," ")},"\t"))
    return
   elseif not ok then
    pcall(native.close);native=nil
   end
  end
  local m,why,r=bestMove(board,3,nil,cap,ctx)
  if not m then print("error\t"..why);return end
  local src=r.bookDepth and ("book SF "..r.bookEngine.." d"..r.bookDepth) or "Lua"
  print(table.concat({uci(m),r.score or "?",r.depth,r.peak,r.nodes,string.format("%.4f",r.latency),src,table.concat(r.pv," ")},"\t"))
  if arg[1]=="--explain" then
   local depth=r.bookDepth and ("SF "..r.bookEngine.." · "..Coach.depthLabel(r.bookDepth)) or r.matePlies and ("матовая линия · "..r.matePlies.." пх") or Coach.depthLabel(r.depth).." · пик "..r.peak
   print(r.title.." · "..(r.motifs.name or why).." · "..depth)
   if r.acceptance then print("Принятие жертвы "..r.acceptance.." · "..r.offered.." сп") end
   for i,x in ipairs(r.candidates) do if i>1 then print(i,x.u,x.v and scoreText(x.v) or "без точной оценки",x.d) end end
  end
 end
 if arg[at+1] then once(table.concat(arg," ",at+1))
 else
  print("ready");io.flush()
  for raw in io.lines() do
   if raw=="quit" then break end
   once(raw);io.flush()
  end
 end
 if native then native.close() end
 return
end

local function review(rows,depth,limit,alive)
 local issues={}
 depth=math.max(2,math.min(8,depth or 3))
 for i=#rows,1,-1 do
  if alive and not alive() then return issues,false end
  local row=rows[i]
  local b=row.board
  local actual=notation(b,row.played)
  if actual then
   local ctx=cache();ctx.audit=true
   local function tick() return ctx.nodes<(limit or 2500) and (not alive or alive()) end
   local value,m=search(b,depth,-200000,200000,0,tick,nil,ctx)
   if value and m and uci(m)~=row.played then
    local c=play(b,actual)
    local after,reply=search(c,depth-1,-200000,200000,0,tick,nil,ctx)
    if after then
     local delta=value+after
     if delta>=75 then
      local cause=A(after)>99000 and "мат" or reply and c[reply[2]]~=0 and "взятие" or "ухудшение"
      issues[#issues+1]={fen=Bridge.fen(b),ply=(b.ply or 0)+1,played=row.played,alternative=uci(m),
       loss=delta,reply=reply and uci(reply),cause=cause,lostLead=value>=70 and after>=0}
     end
    end
   end
  end
 end
 table.sort(issues,function(a,b)return a.loss>b.loss end)
 return issues,true
end
if not game then return {version="13.0",coach=Coach,layout=layout,compare=compareLines,style=style,confidence=Adapt.confidence,predict=Adapt.predict,record=Adapt.record,replayModel=replayModel,proofTwo=proofTwo,review=review,book=book,major=majorProbe,nnue=NN,hit=hit,dead=dead,king=king,bridge=Bridge,vision=Vision,recover=recover,read=read,same=same,best=bestMove,quietGift=quietGift,residual=residual,native=localEngine,plan=plan,eval=eval,learnBook=learnBook,forcing=forcing,tracker=tracker,observe=observe,notation=notation,exchange=exchange,selfplay=selfplay,start=start,moves=moves,search=search,cache=cache,fen=fen,play=play,uci=uci,metrics=metrics,repetition=repetition,key=key,prepare=prepare,apply=apply,undo=undo,boardHash=boardHash} end
local function bootDogma()
local pg=game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local input=game:GetService("UserInputService")
for _,name in ipairs({"догма"}) do
 local old=pg:FindFirstChild(name)
 if old and old:IsA("ScreenGui") then old:Destroy() end
end
local off,rgb=UDim2.fromOffset,Color3.fromRGB
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local function round(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r)}) end
local gui=new("ScreenGui",pg,{Name="догма",ResetOnSpawn=false,DisplayOrder=990,IgnoreGuiInset=true})
local panel=new("Frame",gui,{Name="DogmaPanel",BackgroundColor3=rgb(18,21,31),BorderSizePixel=0,Active=true,ZIndex=4})
round(panel,19)
new("UIStroke",panel,{Color=rgb(69,77,97),Thickness=1,Transparency=.15})
local scale=new("UIScale",panel,{Scale=1})
local mint,dim,white=rgb(139,245,206),rgb(165,178,202),rgb(241,245,252)
local accents={rgb(138,205,255),mint,rgb(203,174,255)}
local function block(parent,x,y,w,h,color,r,z)
 local o=new("Frame",parent,{Position=off(x,y),Size=off(w,h),BackgroundColor3=color,BorderSizePixel=0,ZIndex=z or 5})
 if r>0 then round(o,r) end
 return o
end
local function text(x,y,w,h,t,size,button)
 local o=new(button and "TextButton" or "TextLabel",panel,{
  Size=off(w,h),Position=off(x,y),BackgroundColor3=rgb(35,41,57),BorderSizePixel=0,
  BackgroundTransparency=button and 0 or 1,Text=t,TextSize=size,Font=Enum.Font.GothamMedium,
  TextColor3=white,TextWrapped=true,ZIndex=7})
 if button then round(o,10) end
 return o
end
local logo=block(panel,14,14,25,24,rgb(18,21,31),0)
local bars={}
for i,height in ipairs({13,20,13}) do bars[i]=block(logo,1+(i-1)*8,21-height,6,height,mint,3,6) end
local title=text(43,5,125,40,"догма",21)
title.Font=Enum.Font.GothamBold
title.TextXAlignment=Enum.TextXAlignment.Left
title.Active=true
local version=text(122,8,53,36,"13.0",11,true)
local useSF="http"
local marks={mode=1,at=1,targets={0,4,6,8,10,12,16,24,32,41,64}}
local g,b,forced,rx,ry,mini,expanded,compact
local id,epoch,speed=0,0,3
version.TextColor3=dim
local fold=text(181,8,36,36,"−",22,true)
local close=text(222,8,36,36,"×",21,true)
close.TextColor3=dim
local card=block(panel,12,53,246,94,rgb(28,33,47),14)
local hint=text(14,72,242,46,"Поиск доски",22)
hint.Name="Recommendation"
hint.Font=Enum.Font.GothamBold
local info=text(14,56,242,22,"",12)
info.TextColor3=dim
local detail=text(14,117,242,22,"",12)
detail.TextColor3=dim
local rail=block(panel,24,141,222,3,rgb(51,58,77),2,6)
local meter=block(rail,0,0,0,3,mint,2,7)
local depthControl=text(12,249,121,36,"Глубина · Авто",12,true)
local arrowControl=text(138,249,120,36,"Стрелки · Ход",12,true)
depthControl.Name="DepthControl";arrowControl.Name="ArrowControl"
depthControl.TextColor3=mint;arrowControl.TextColor3=rgb(134,219,255)
local choices={}
local offset={12,85,188}
local widths={69,99,70}
for i,model in ipairs(modes) do
 choices[i]=text(offset[i],293,widths[i],38,model.name,13,true)
end
local flip=text(165,339,93,35,"Разворот",12,true)
local turnButton=text(12,339,68,35,"Ход",13,true)
local restore=text(86,339,73,35,"FEN",13,true)
restore.Name="FenControl"
local trend=text(11,293,145,40,"Наблюдаю",12)
trend.Visible=false
trend.TextColor3=dim
local stats=text(10,149,250,27,"",12)
stats.TextColor3=dim
local summary=text(10,174,250,28,"",13)
local back=text(12,206,36,35,"‹",22,true)
local view=text(53,206,164,35,"Анализ",13,true)
local forward=text(222,206,36,35,"›",22,true)
back.Name="PreviousAnalysis";view.Name="SelectAnalysis";forward.Name="NextAnalysis"
local current,page,pages,loading=nil,1,1,false
local function resetView()
 current=nil;page=1;pages=1;loading=false
 view.Text="Анализ";summary.Text="";stats.Text=""
end
-- Describe a concrete objective visible in the current searched line.
-- Replace the previous plan on each confirmed position change.
local function objective(board,r)
 local side=board.s
 if not r.score then return "Уточняю оценку" end
 if r.score>99000 then return "Матовая атака" end
 if r.score< -99000 then return "Защита от мата" end
 if hit(board,king(board),-side) then return "Устранить шах" end
 local c=board
 local plan
 for i=1,math.min(7,#r.pv) do
  local m=notation(c,r.pv[i]);if not m then break end
  local p,q=A(c[m[1]]),A(c[m[2]])
  local z=play(c,m)
  if c.s==side then
   if m[3] then return "Превращение пешки" end
   if p==6 and A(m[1]-m[2])==2 then return "Укрыть короля" end
   if q==5 then return "Размен или выигрыш ферзя" end
   if p==1 and advance[side*m[2]]>=6 then return "Продвинуть пешку "..sq(m[2]) end
   if p==4 and advance[side*m[2]]==7 then return "Ладья на "..sq(m[2]) end
   if not plan and hit(z,king(z),side) then plan="Атака на короля" end
   if not plan and (p==2 or p==3) and advance[side*m[1]]==1 then plan="Развитие фигур" end
   if not plan and q>1 and r.score>150 then plan="Упрощение позиции" end
   if not plan and p==6 and phase(c)=="Эндшпиль" then plan="Активизация короля" end
  end
  c=z
 end
 return plan or "Вариант "..(r.pv[1] or "…")
end
local function showPage()
 local r=current
 if not r then return end
 summary.TextSize=13
 if page==1 then
  view.Text="Прогноз  ›"
  stats.Text=Coach.depthLabel(r.depth).."   ·   пик "..r.peak
  if r.bookDepth then stats.Text="Книга SF "..r.bookEngine.." · "..Coach.depthLabel(r.bookDepth)
  elseif r.depth==0 and r.matePlies then stats.Text=(r.tablebase and "Таблица" or "Матовая линия").." · "..r.matePlies.." пх"
  elseif r.depth==0 and r.tablebase then stats.Text="Точное окончание" end
  local motif=r.motifs and r.motifs.name
  if r.acceptance and r.grade=="brilliant" then summary.Text="Жертва · "..r.acceptance..(r.pv[3] and r.pv[2]==r.acceptance and " → "..r.pv[3] or "")
  elseif motif and motif~="Шах" then summary.Text=motif..(r.pv[2] and "  ·  "..r.pv[2] or "")
  elseif r.pv[2] then summary.Text="Ответ  "..r.pv[2]..(r.pv[3] and "   →   "..r.pv[3] or "")
  else summary.Text=(r.motifs and r.motifs.name) or r.plan or ("Узлов "..r.nodes) end
 elseif page==2 then
  local idx=r.option or 1
  local list=r.compared or r.candidates
  local x=list[idx] or list[1]
  view.Text=(x.rating or "Вариант").." "..idx.." / "..#list.."  ›"
  stats.Text=x.u.."  ·  "..(x.v and scoreText(x.v) or "без оценки").."  ·  "..x.d.." пх"
  if r.compared then stats.Text=stats.Text.." · Lua" end
  summary.TextSize=12
  if x.line and #x.line>1 then summary.Text=table.concat(x.line,"  ",1,math.min(4,#x.line))
  elseif r.comparing then summary.Text="Сравниваю ответы…"
  else summary.Text=idx==1 and "Основной ход" or "Запасной ход" end
 elseif page==3 then
  view.Text="План и темп  ›"
  stats.Text=r.plan or "Проверка позиции"
  summary.TextSize=11
  summary.Text=(r.tempo or "Наблюдаю").." · "..(r.style or "Наблюдаю")
  if r.adaptation then summary.Text=summary.Text.."\n"..r.adaptation end
 else
  local index=(page-4)*5+1
  local last=math.min(index+4,#r.forecast)
  view.Text="Прогноз  "..index.."–"..last.." / "..#r.forecast
  stats.Text=r.branch and ("Узкий поиск "..r.branch.."  ·  далее прогноз") or "Возможная линия  ·  расчёт до "..#r.pv
  summary.Text=table.concat(r.forecast,"  ",index,last)
 end
 if marks.selectCard then marks.selectCard(r) end
 if marks.refresh then marks.refresh() end
end
-- Build each primitive once. Redraw only on a move, resize or mode change.
do
 local colors={ink=rgb(10,25,32),light=rgb(231,255,255),mint=rgb(77,237,173),
  aqua=rgb(91,235,216),diamond=rgb(47,225,249),gold=rgb(255,199,83),
  blue=rgb(112,184,255),violet=rgb(194,152,255),coral=rgb(255,120,105)}
 local pool={}
 local function draw(id,shape,x,y,w,h,angle,color,alpha,z,radius,edge,caption,name)
  local row=pool[id]
  if not row then
   local obj=new(shape=="text" and "TextLabel" or "Frame",gui,{
    Name=name or "Dogma_"..id,AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,
    Active=false,Visible=false})
   row={object=obj,round=new("UICorner",obj,{CornerRadius=UDim.new(0,0)})}
   if edge then row.outline=new("UIStroke",obj,{Thickness=1,Transparency=.08}) end
   if shape=="text" then
    obj.Font=Enum.Font.GothamBold;obj.TextColor3=colors.ink
    if Enum.ApplyStrokeMode then row.outline.ApplyStrokeMode=Enum.ApplyStrokeMode.Border end
   end
   pool[id]=row;marks[#marks+1]=obj
  end
  local o=row.object
  o.Position=off(x,y);o.Size=off(w,h);o.Rotation=angle;o.ZIndex=z
  o.BackgroundColor3=colors[color];o.BackgroundTransparency=alpha
  row.round.CornerRadius=UDim.new(0,math.max(1,F(radius+.5)))
  if row.outline then
   row.outline.Color=shape=="text" and colors.ink or colors[color]
   row.outline.Thickness=edge or 1
  end
  if caption then o.Text=caption;o.TextSize=math.max(9,F(.62*h)) end
  o.Visible=true
 end
 function marks.hide()
  marks.active=false
  for _,o in ipairs(marks) do o.Visible=false end
 end
 function marks.paint(grid,m,r)
  marks.hide()
  if marks.mode==5 or not b or not grid or grid.textOnly and not grid.ruler then return end
  Coach.draw(grid,b,m,r,marks.mode,page==2 and r and r.option or 1,draw)
  marks.active=true
 end
end
local function theme()
 local tint=accents[speed]
 for i,o in ipairs(choices) do
  o.TextColor3=i==speed and rgb(17,21,31) or dim
  o.BackgroundColor3=i==speed and tint or rgb(35,41,57)
 end
 for _,o in ipairs(bars) do o.BackgroundColor3=tint end
 hint.TextColor3=tint;meter.BackgroundColor3=tint;view.TextColor3=tint
end
theme()
local function fit()
 local z=gui.AbsoluteSize
 if z.X<30 or z.Y<30 then return end
 local x,y,w,h,s,small=layout(z.X,z.Y,g,mini==true,rx,ry)
 if expanded and not mini then x,y,w,h,s,small=layout(z.X,z.Y,nil,false,rx,ry) end
 compact=small
 panel.Position=off(x,y);panel.Size=off(w,h);scale.Scale=s
 for _,o in ipairs({version,close,card,hint,info,detail,flip,restore,turnButton,rail,stats,summary,view,forward,back,depthControl,arrowControl,choices[1],choices[2],choices[3]}) do o.Visible=not small end
 title.Position=off(45,5);title.Size=off(small and 117 or 78,40)
 title.TextSize=small and 14 or 21
 title.Text=small and hint.Text or "догма"
 title.TextColor3=small and accents[speed] or white
 fold.Position=off(small and 163 or 181,small and 7 or 8)
 fold.Text=small and "+" or "−"
end
local function status(t)
 hint.Text=t
 hint.TextSize=t:find("→",1,true) and 31 or #t>22 and 16 or 21
 if compact then title.Text=t end
end
-- Keep the headline, piece arrow and variation number synchronized.
-- Leaving the variation page restores the original recommendation.
function marks.selectCard(r)
 if not r.headline then return end
 local option=page==2 and r.option or 1
 local candidate=option>1 and (r.compared or r.candidates)[option]
 if candidate then
  local u=candidate.u
  status((b and b.assumed and "? " or "")..u:sub(1,2).." → "..u:sub(3))
  detail.Text="Вариант "..option.." · "..(candidate.rating or "Проверка")
  detail.TextColor3=option==2 and rgb(112,184,255) or rgb(194,152,255)
  hint.TextColor3=detail.TextColor3
 else
  status(r.headline);detail.Text=r.primaryDetail
  detail.TextColor3=r.primaryColor;hint.TextColor3=accents[speed]
 end
end
local deferredResult
local function clear(t,keep)
 deferredResult=nil
 turnButton.Text="Ход"
 resetView()
 id=id+1
 hint.TextColor3=accents[speed];detail.TextColor3=dim
 if not keep then marks.hide() end
 status(t);info.Text="";detail.Text="";meter.Size=off(0,3)
end
local drag,down,x0,y0
local mouse=Enum.UserInputType.MouseButton1
title.InputBegan:Connect(function(o)
 if o.UserInputType==mouse or o.UserInputType==Enum.UserInputType.Touch then
  drag=o;down=o.Position
  x0=panel.Position.X.Offset;y0=panel.Position.Y.Offset
 end
end)
local changed=input.InputChanged:Connect(function(o)
 if drag and (o==drag or drag.UserInputType==mouse and o.UserInputType==Enum.UserInputType.MouseMovement) then
  local z=gui.AbsoluteSize
  rx=(x0+o.Position.X-down.X)/math.max(1,z.X)
  ry=(y0+o.Position.Y-down.Y)/math.max(1,z.Y)
  fit()
 end
end)
local ended=input.InputEnded:Connect(function(o) if o==drag then drag=nil end end)
gui.Destroying:Connect(function()
 id=id+1;epoch=epoch+1
 changed:Disconnect();ended:Disconnect()
end)
fold.Activated:Connect(function() mini=not compact;expanded=not mini;fit() end)
close.Activated:Connect(function() if dirty>0 then experienceSave() end;gui:Destroy() end)
local analysisCache=cache()
local playerModel=tracker()
local repertoire=0
local lastKey,lastMode,lastMove,lastLabel,lastReport,lastHalf
function marks.refresh()
 if current and g and b and lastKey==key(b) and lastMove and current==lastReport then
  marks.paint(g,lastMove,current)
 elseif not current and marks.mode==5 then marks.hide() end
end
function marks.needsComparison(r)
 if not r or r.compared or r.comparing or r.tablebase or A(r.score)>99000 or r.grade=="forced" then return false end
 local list=r.candidates
 if #list<3 then return true end
 for i=1,3 do
  local x=list[i]
  if not x.v or x.d<=0 or x.d~=list[1].d then return true end
 end
 return false
end
local function comparePage(r)
 if not marks.needsComparison(r) then return end
 r.comparing=true
 local board,token=b,id
 task.spawn(function()
  local begin=os.clock()
  local slice=begin
  local function alive()
   if os.clock()-slice>.0023 then task.wait();slice=os.clock() end
   return id==token and gui.Parent~=nil and r==current and (page==2 or marks.mode==3) and os.clock()-begin<1.6
  end
  local batch=compareLines(board,r,alive,playerModel)
  r.comparing=false
  if r==current and id==token and (page==2 or marks.mode==3) then
   if batch then
    local selected=r.candidates[r.option or 1]
    r.compared=batch;r.option=1
    if selected then
     for i,x in ipairs(batch) do if x.u==selected.u then r.option=i;break end end
    end
   end
   showPage()
  end
 end)
end
arrowControl.Activated:Connect(function()
 marks.mode=marks.mode%#Coach.arrowNames+1
 arrowControl.Text="Стрелки · "..Coach.arrowNames[marks.mode]
 arrowControl.TextColor3=marks.mode==5 and dim or rgb(134,219,255)
 marks.refresh()
 if marks.mode==3 then comparePage(current) end
end)
local function navigate(dir,skip)
 local r=current
 if not r or loading then return end
 if not r.forecast and (skip or page==3 and dir>0 or page==1 and dir<0) then
  local token=id
  local board,level=b,speed
  loading=true;view.Text="Строю прогноз…"
  task.spawn(function()
   local begin=os.clock()
   local slice=begin
   local function allow()
    if os.clock()-slice>.003 then task.wait();slice=os.clock() end
    return gui.Parent~=nil and token==id and current==r and os.clock()-begin<2.2
   end
   local probe
   if level==3 and A(r.score)<99000 then
    probe=explore(board,r,function()return os.clock()-begin<1.0 and allow() end,playerModel)
   end
   if id~=token or not gui.Parent or current~=r then return end
   local line=forecast(board,probe and {pv=probe.line} or r,level,{profile=playerModel,bot=-(g.player or g.s)},allow)
   if probe then r.branch=math.min(#line,#probe.line) end
   if id~=token or not gui.Parent or current~=r then return end
   r.forecast=line;loading=false
   pages=3+math.ceil(#line/5)
   page=pages>3 and (dir<0 and pages or 4) or 1
   showPage()
  end)
  return
 end
 if skip and pages>3 then page=4 else page=(page-1+dir)%pages+1 end
 showPage()
 if page==2 then comparePage(r) end
end
back.Activated:Connect(function() navigate(-1,false) end)
forward.Activated:Connect(function() navigate(1,false) end)
view.Activated:Connect(function()
 if page==2 and current then
  local r=current
  r.option=(r.option or 1)%#(r.compared or r.candidates)+1
  showPage()
 else navigate(1,page==1) end
end)

local confirm,prepared,firstSeen,recheckHint
local turnObservedAt
local clockReadings={}
local function remaining(side)
 local c=clockReadings[side]
 if c and os.clock()-c.at<.5 then return math.max(0,c.seconds-(os.clock()-c.at)) end
end
local played={}
local function finishGame()
 if #played==0 then return end
 local token=id
 local data=played;played={}
 task.spawn(function()
  local slice=os.clock()
  local function alive()
   if os.clock()-slice>.0025 then task.wait();slice=os.clock() end
   return token==id and gui.Parent~=nil
  end
  local ok,issues,finished=pcall(review,data,2,1000,alive)
  if not ok or not finished or not alive() or #issues==0 then return end
  local issue=issues[1]
  stats.Text="Разбор · "..issue.played.." → "..issue.alternative
  summary.Text="Полуход "..issue.ply.." · "..issue.cause
  if type(writefile)=="function" then
   local out={}
   for i,x in ipairs(issues) do
    out[i]=table.concat({x.fen,x.played,x.alternative,x.loss,x.reply or "-",x.cause},"\t")
   end
   pcall(writefile,"dogma12-last-review.tsv",table.concat(out,"\n"))
  end
 end)
end
local function newGame()
 if #played>0 or playerModel.n>0 then repertoire=(repertoire+1)%6 end
 played={}
 if dirty>0 then experienceSave() end
 playerModel=tracker();analysisCache=cache()
 prepared=nil;lastKey=nil;turnObservedAt=nil;trend.Text="Наблюдаю"
end
local function think(fresh)
 recheckHint=false
 local keep=g and b and not g.textOnly and lastKey==key(b) and lastMove and
  (g.both or b.assumed or b.s==(g.player or g.s)) and marks.active
 clear("Расчёт…",keep)
 if keep then marks.paint(g,lastMove,lastReport) end
 local token,board,grid,level=id,b,g,speed
 if not Vision.valid(board) or not fresh and not confirm(grid,board) then
  status("Сверяю позицию");recheckHint=true;return
 end
 if board.assumed then
  turnButton.Text="Сменить"
 end
 local cfg=modes[level]
 local l=moves(board)
 if not l.any then status(hit(board,king(board),-board.s) and "Мат" or "Пат");finishGame();return end
 if (board.half or 0)>=100 or (playerModel.seen[key(board)] or 0)>=3 then status("Ничья");detail.Text="50 ходов или повторение";finishGame();return end
 if dead(board) then status("Ничья");detail.Text="Недостаточно материала";finishGame();return end
 local number=board.ply and ("  ·  "..(F(board.ply/2)+1)) or ""
 detail.TextColor3=dim
 info.Text=(grid.fixed and "Ручной FEN" or phase(board)..number).."  ·  "..(board.s==1 and "Белые" or "Чёрные")..((board.assumed or grid.guessed) and " ?" or "")
 local function desc(t)
  detail.Text=(board.limited and "Без истории · " or grid.manual and "Вручную · " or grid.textOnly and "Журнал · " or "")..t
 end
 local label=style(playerModel)
 trend.Text=label..(playerModel.n>0 and "  ·  "..playerModel.n or "")
 -- Each computation keeps its counters, ranks and path separate from cancelled jobs.
 local ctx=cache()
 for _,k in ipairs({"tt","evalCache","qcache","pass","captures","refute","ring","pawns","history","kill","kill2","reply","continuation","continuationKeys","correction","slot","count"}) do ctx[k]=analysisCache[k] end
 analysisCache=ctx
 ctx.bot=-(grid.player or grid.s);ctx.profile=playerModel;ctx.seen=playerModel.seen
 ctx.maxDepth=marks.depth
 local settings=Coach.settings(board,playerModel,level,remaining(grid.player or board.s),input.TouchEnabled,ctx.maxDepth,#l)
 ctx.settings=settings;ctx.target=settings.depth;ctx.skipBook=settings.manual
 local function refineBudget(bookDepth)
  local clock=remaining(board.s)
  local ms=Bridge.budget(board,#l,clock,input.TouchEnabled,bookDepth)
  if ms==0 then return 0 end
  return F(math.min(2800,ms*settings.refine,clock and math.max(0,clock-.65)*55 or 2800))
 end
 local function valid()
  return token==id and gui.Parent~=nil and g==grid and b==board and level==speed
 end
 local function ponder(parent,live)
  task.spawn(function()
   if not live then task.wait() end
   if not valid() then return end
   local board=parent
   local maxTime=live and settings.warm or math.min(.7,settings.warm)
   if maxTime<.02 then return end
   ctx.rank=nil;ctx.collect=false;ctx.quick=false;ctx.pause=nil
   ctx.seen=playerModel.seen
   local begin=os.clock()
   local slice=begin
   local quantum=(live and .0035 or .0018)*(input.TouchEnabled and .7 or 1)
   local function tick()
    if os.clock()-slice>quantum then
     local frame=task.wait()
     if frame and frame>.04 then quantum=math.max(.0008,quantum*.8) end
     slice=os.clock()
    end
    return valid() and not loading and not (current and current.comparing) and os.clock()-begin<maxTime
   end
   -- Spend spare frames on a likely reply, with the expected history.
   local previous=prepared
   local pick=previous and previous.parent==key(board) and previous.reply or book[key(board)]
   if not pick then
    for d=1,2 do
     local v,u=search(board,d,-200000,200000,0,tick,nil,ctx)
     if not v or not u then break end
     pick=uci(u)
    end
   end
   local u=pick and notation(board,pick)
   local ranking,likelihood={},{}
   if playerModel.n>=2 then
    for _,q in ipairs(Adapt.predict(playerModel,board)) do likelihood[q.u]=q.p end
   end
   local position=prepare(board)
   local function likely(candidate)
    local id=uci(candidate)
    if ranking[id] then return ranking[id] end
    local child=play(board,candidate)
    local v=-eval(child,ctx)+prior(playerModel,board,candidate,true)+230*(likelihood[id] or 0)*Adapt.confidence(playerModel)
    if board[candidate[2]]~=0 then
     local gain=exchange(position,candidate)
     v=v+math.min(0,gain-V[A(board[candidate[2]])])*.85
    elseif hit(child,candidate[2],child.s) and not hit(child,candidate[2],-child.s) then
     v=v-V[A(child[candidate[2]])]*.85
    end
    if hit(child,king(child),-child.s) then v=v+22 end
    ranking[id]=v
    return v
   end
   if u and playerModel.n>=3 then
    local best=-200000
    for _,candidate in ipairs(moves(board)) do
     if not tick() then break end
     local value=likely(candidate)
     if uci(candidate)==pick then value=value+60 end
     if value>best then best=value;u=candidate end
    end
    pick=uci(u)
   end
   if u and valid() then
    if level==3 and playerModel.n>=3 then
     local alternatives={}
     for _,candidate in ipairs(moves(board)) do
      if not tick() then break end
      if uci(candidate)~=pick then alternatives[#alternatives+1]={m=candidate,v=likely(candidate)} end
     end
     table.sort(alternatives,function(a,b) return a.v>b.v end)
     local warmUntil=os.clock()+maxTime*.20
     local function warmTick() return os.clock()<warmUntil and tick() end
     for i=1,math.min(2,#alternatives) do
      if not warmTick() then break end
      search(play(board,alternatives[i].m),2,-200000,200000,0,warmTick,nil,ctx)
     end
    end
    local nextBoard=play(board,u)
    local k=key(nextBoard)
    local seen={}
    for id,n in pairs(ctx.seen) do seen[id]=n end
    if not live then seen[key(board)]=(seen[key(board)] or 0)+1 end
    seen[k]=(seen[k] or 0)+1
    ctx.seen=seen
    if seen[k]==1 and (ctx.maxDepth or not Vision.reviewed(nextBoard,seen,repertoire,level==1)) then
     local depth=previous and previous.k==k and previous.level==level and previous.d or 0
     local warm={}
     for d=depth+1,settings.depth do
      local v,m=search(nextBoard,d,-200000,200000,0,tick,nil,ctx)
      if not v or not m or not valid() then break end
      if d>=2 then
       for _,x in ipairs(ctx.rootScores) do
        if x.flag==0 then warm[uci(x.m)]={u=uci(x.m),v=x.v,d=d} end
       end
       local exact={}
       for _,x in pairs(warm) do exact[#exact+1]=x end
       prepared={parent=key(board),reply=pick,k=k,half=nextBoard.half or 0,d=d,u=uci(m),v=v,level=level,pv=principal(nextBoard,m,d,ctx),pool=exact}
       if live then stats.Text="Прогноз "..pick.."  ·  глубина "..d end
      end
     end
    end
   end
   if live and valid() then desc(label) end
  end)
 end
 if not board.assumed and board.s~=(grid.player or grid.s) and not grid.both then
  if dirty>=8 then experienceSave() end
  status("Ход соперника");desc(label)
  ponder(board,true)
  return
 end
 local boardKey=key(board)
 ctx.ready=prepared;prepared=nil
 local function show(m,t,early)
  local u=uci(m)
  status((board.assumed and "? " or "")..(early and "≈ " or "")..u:sub(1,2).." → "..u:sub(3))
  if current then
   detail.TextColor3=current.grade=="brilliant" and rgb(76,225,247) or current.grade=="sacrifice" and rgb(255,194,88) or dim
   if current.unscored then desc("SF · оценка не завершена")
   elseif t=="Таблица KPK" or t=="Таблица KQK" or t=="Таблица KRK" then
    desc(t.."  ·  "..(current.score==0 and "Ничья" or current.score>0 and "Выигрыш" or "Проигрыш"))
   elseif A(current.score)>99000 then
    desc((current.grade=="brilliant" and "Бриллиантовый !! · " or "")..scoreText(current.score))
   else
    desc((current.title or t).." · "..scoreText(current.score).." · "..string.format("%.2f",current.latency or current.elapsed).." с")
   end
   current.headline=hint.Text;current.primaryDetail=detail.Text;current.primaryColor=detail.TextColor3
   pages=3+(current.forecast and math.ceil(#current.forecast/5) or 0)
   showPage()
  else desc(t) end
  meter.Size=off(222,3)
  if grid.textOnly and not grid.ruler then return end
  if not current then marks.paint(grid,m) end
 end
 local function publish(m,t,r,refined)
  if not valid() then return end
  if not m or not r or not notation(board,uci(m)) then
   if not current then
    clear("Повторная проверка",keep);recheckHint=true
   end
   return
  end
  if confirm and not confirm(grid,board) then
   if not valid() then return end
   -- Keep finished analysis through a short redraw. Only the same live
   -- job may republish it, after the next matching sample.
   deferredResult=function()
    if valid() then publish(m,t,r,refined) end
   end
   return
  end
  if not valid() then return end
  if lastReport~=r then r.latency=os.clock()-(firstSeen or os.clock()) end
  Coach.describe(board,m,r,ctx,#l)
  r.tempo=settings.tempo
  local own=playerModel.self
  local rate=own and own.compared>0 and ("Совпадения "..own.matched.."/"..own.compared) or "Изучаю выбор"
  r.adaptation=rate..(playerModel.trials>0 and (" · топ-3 "..playerModel.hits.."/"..playerModel.trials) or " · мало данных")
  r.plan=objective(board,r);r.style=label;r.sensor=grid.source or (grid.textOnly and "Текст" or "Доска")
  version.Text=ctx.maxDepth and "Lua" or r.bookDepth and "Книга" or r.source=="Stockfish 19" and "SF19" or r.source=="Stockfish" and "SF" or useSF=="http" and "Lua · A" or useSF=="file" and "Lua · F" or "Lua"
  version.TextColor3=r.source=="Stockfish 19" and mint or dim
  if current and current~=r then
   -- Keep navigation consistent if a second analysis replaces the first.
   page=1;loading=false
  end
  current=r;lastReport=r
  if r.pv[2] then prepared={parent=key(play(board,m)),reply=r.pv[2]} end
  lastKey,lastMode,lastMove,lastLabel,lastHalf=boardKey,level,m,t,board.half or 0
  show(m,t)
  if marks.mode==3 then comparePage(r) end
  if level~=3 or A(r.score)>=99000 or ctx.maxDepth and r.depth>=ctx.maxDepth then return end
  if not refined and useSF and not ctx.maxDepth and #l>1 and not t:find("Таблица",1,true) then
   local budget=refineBudget(r.bookDepth)
   if budget>0 and (useSF=="file" or (Bridge.retryAt or 0)<=os.clock()) then
    local mode=useSF
    task.spawn(function()
     task.wait()
     local function live()
      return valid() and current==r and useSF==mode and (remaining(board.s) or 99)>.45
     end
     if not live() then return end
     local endAt=os.clock()+budget*.001+.38
     local link
     if mode=="http" then link=Bridge.http(board,budget,endAt)
     else link=Bridge.issue(board,budget,writefile) end
     local pick,deep
     while link and live() and os.clock()<endAt do
      if mode=="http" then
       if link.done then pick,deep=link.move,link.report;break end
      else
       pick,deep=Bridge.poll(link,board,readfile)
       if pick then break end
      end
      task.wait(.025)
     end
     if not live() then return end
     local usable=pick and not deep.unscored and Bridge.accept(board,pick,deep,ctx.seen)
     if usable and (deep.depth>(r.bookDepth or r.depth) or deep.score>99000)
      and not loading and page==1 then
      deep.refined=true
      publish(pick,deep.source=="Stockfish 19" and "SF19" or "SF",deep,true)
     elseif not r.source and not r.bookDepth and not loading and page==1 then
      -- A timeout still leaves a legal Lua result on screen.
      if live() then publish(m,t,r,"local") end
     elseif not board.assumed and not grid.both then ponder(play(board,m),false) end
    end)
    return
   end
  end
  if (not refined or refined=="local") and not r.source and not r.bookDepth and not t:find("Таблица",1,true)
   and (remaining(board.s) or 99)>3 and #l>1 then
   -- Keep the first hint visible while deepening on spare frames. One final
   -- replacement at most, with the same position, side and live search token.
   task.spawn(function()
    task.wait()
    if not valid() or current~=r then return end
    local startAt=os.clock()
    local slice=startAt
    local seconds=math.max(.20,refineBudget()*.001)
    local function live()
     return valid() and current==r and page==1 and not loading and (remaining(board.s) or 99)>1.5
    end
    local function allow()
     if os.clock()-slice>.005 then task.wait();slice=os.clock() end
     return live() and os.clock()-startAt<seconds
    end
    local function tick() return allow() and os.clock()-startAt<seconds-.055 end
    local ok,move,why,deep=pcall(Bridge.refine,board,ctx,r,seconds,allow,tick)
    if not live() then return end
    if ok and move and deep and (deep.depth>r.depth or deep.score>99000) and confirm(grid,board) and live() then
     deep.refined=true
     publish(move,"Уточнено",deep,true)
    elseif not grid.both and not board.assumed then ponder(play(board,m),false) end
   end)
  elseif not board.assumed and not grid.both then ponder(play(board,m),false) end
 end
 if lastKey==boardKey and lastHalf==(board.half or 0) and level==lastMode and lastMove and notation(board,uci(lastMove)) then
  publish(lastMove,lastLabel,lastReport,lastReport.refined);return
 end
 -- Use an exact position match in every mode.
 do
  local m,report
  if not ctx.maxDepth then m,report=Vision.reviewed(board,ctx.seen,repertoire,level==1) end
  if m then
   m=Coach.personalBook(board,m,report,playerModel)
   publish(m,"Книга",report);return
  end
 end
 fresh=false
 task.spawn(function()
  local function runSearch()
  local begin=os.clock()
  local slice,draw=begin,begin
  local elapsed=math.max(0,begin-(firstSeen or begin))
  -- Debouncing and recognition must not consume the whole search window.
  local total=clockBudget(math.max(settings.initial*.75,settings.initial-math.min(.055,elapsed)),remaining(board.s))
  local limit=math.max(.003,total-math.min(.040,total*.14))
  ctx.budget=total;ctx.guardWindow=math.min(.040,total*.14)
  local sliceLimit=({.0025,.005,.009})[level]*(input.TouchEnabled and .75 or 1)
  local deadline=begin+total
  local ms=math.max(15,math.min(190,F((total-.065)*1000)))
  local link
  if useSF and not ctx.maxDepth and level==3 and total>.115 then
   if useSF=="http" then link=Bridge.http(board,ms,deadline-.008)
   else link=Bridge.issue(board,ms,writefile) end
  end
  local engineMove,engineReport,nextPoll=nil,nil,begin+.045
  local function poll()
   if link and not engineMove and os.clock()>=nextPoll then
    nextPoll=os.clock()+.015
    if type(link)=="table" then
     engineMove,engineReport=link.move,link.report
     if link.done and not engineMove then link=nil end
    else engineMove,engineReport=Bridge.poll(link,board,readfile) end
    if engineMove and (engineReport.unscored or not Bridge.accept(board,engineMove,engineReport,ctx.seen)) then
     engineMove=nil;link=nil
    end
   end
   return engineMove~=nil
  end
  local function pause()
   local elapsed=task.wait()
   if elapsed and elapsed>.045 then sliceLimit=math.max(.0014,sliceLimit*.82) end
   slice=os.clock()
   if not valid() then ctx.cancelled=true end
  end
  ctx.pause=function()
   local now=os.clock()
   if now>=deadline then return false end
   if now-slice>sliceLimit then
    if deadline-now<.020 then return false end
    pause()
   end
   return valid() and os.clock()<deadline
  end
  local function tick()
   if not valid() or poll() then ctx.cancelled=true;return false end
   local now=os.clock()
   if now-begin>=limit or (remaining(board.s) or 999)<=.12 then return false end
   if now-slice>sliceLimit then
    if limit-(now-begin)<.018 then return false end
    if now-draw>.05 then meter.Size=off(F(217*math.min(1,(now-begin)/limit)),3);draw=now end
    pause();now=slice
   end
   return valid() and now-begin<limit
  end
  -- Display one complete search iteration while deeper work continues.
  -- Validate the position again and reject immediate mate or stalemate.
  local shown,previousPick=false,nil
  local function preview(m,d)
   if shown or not valid() or not m or d<2 or not notation(board,uci(m)) then return end
   -- An early queen sortie can lose a tempo or run into a forcing reply.
   -- Wait for deeper confirmation, except when the move is forced.
   if A(board[m[1]])==5 and #l>1 and d<4 then return end
   local child=play(board,m)
   if (ctx.seen[key(child)] or 0)>=2 or forcing(child,1,neverStop) then return end
   if not moves(child,true,true).any and not hit(child,king(child),-child.s) then return end
   if confirm(grid,board) and valid() then
    shown=true
    show(m,"Уточняю · глубина "..d,true)
   end
  end
  local ready=ctx.ready
  if level~=3 and not link and ready and ready.k==boardKey and ready.level==level and ready.half==(board.half or 0) and ready.u and ready.d then
   preview(notation(board,ready.u),ready.d)
  end
  local function progress(d,m,v)
   if valid() then
    if level~=3 and not link and not shown and m and v and v> -99000 then
     local pick=uci(m)
     if d>=3 or previousPick==pick then preview(m,d) end
     previousPick=pick
    end
    desc("Расчёт · "..d.." / "..settings.depth.." пх")
    stats.Text="Узлов "..ctx.nodes.."   ·   Пик "..ctx.peak
   end
  end
  desc(remaining(board.s) and string.format("Часы %.1f с · тактика",remaining(board.s)) or "Часы не найдены · тактика")
  local m,t,r=plan(board,level,ctx,tick,progress)
  if link and not (r and r.score>99000) then
   while link and valid() and os.clock()-begin<limit-.017 and not poll() do task.wait() end
   if valid() and os.clock()<deadline then nextPoll=0;poll() end
   if engineMove then m,t,r=engineMove,engineReport.source=="Stockfish 19" and "SF19" or "SF",engineReport
   elseif r then t="Lua · без SF" end
  end
  if valid() then publish(m,t,r) end
  end
  local ok,err=pcall(runSearch)
  if not ok and valid() then
   warn("ДОГМА 13 · "..tostring(err))
   analysisCache=cache();prepared=nil;lastKey=nil
   clear("Повторный расчёт",current~=nil or keep)
   local retry=id
   task.delay(.15,function()
    if gui.Parent and retry==id and b==board and g==grid then firstSeen=os.clock();think() end
   end)
  end
 end)
end
depthControl.Activated:Connect(function()
 marks.at=marks.at%#marks.targets+1
 local n=marks.targets[marks.at]
 marks.depth=n~=0 and n or nil
 depthControl.Text=marks.depth and ("Lua · до "..n.." пх") or "Глубина · Авто"
 lastKey=nil;prepared=nil;analysisCache=cache()
 if g and b then firstSeen=os.clock();think() end
end)
version.Activated:Connect(function()
 if marks.depth then
  marks.depth=nil;marks.at=1;depthControl.Text="Глубина · Авто"
 elseif useSF=="http" then useSF=false
 elseif not useSF and type(writefile)=="function" and type(readfile)=="function" then useSF="file"
 else useSF="http";Bridge.retryAt=0 end
 lastKey=nil
 version.Text=useSF=="http" and "Авто" or useSF=="file" and "Файл" or "Lua"
 version.TextColor3=useSF and mint or dim
 if useSF then speed=3;theme() end
 if g and b then firstSeen=os.clock();think() end
end)
local function rejoin()
 epoch=epoch+1;g=nil
 clear("Поиск доски");fit()
end
flip.Activated:Connect(function()
 forced=-(g and g.s or forced or 1)
 b=nil;newGame();rejoin()
end)
for i,o in ipairs(choices) do
 local level=i
 o.Activated:Connect(function()
  if speed==level then return end
  speed=level;firstSeen=os.clock();theme()
  if g and b and info.Text~="" then think() end
 end)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
 -- Keep the current analysis while the viewport is animating. The
 -- scanner will validate a relocated grid or start a fresh acquisition.
 rx,ry=nil,nil;expanded=false
 if marks.cancelOnResize then marks.cancelOnResize() end
 fit()
end)
fit()
-- Retain piece identities across moves and viewport changes. Only store
-- asset signatures learned from a fully matched position, never GUI text.
local known={}
local skinFile="dogma12-pieces.txt"
if type(readfile)=="function" then
 local ok,v=pcall(readfile,skinFile)
 if ok and type(v)=="string" and #v<65536 then
  for line in v:gmatch("[^\n]+") do
   local p,k=line:match("^([%-]?%d)\t(.+)$")
   p=tonumber(p)
   if p and p~=0 and A(p)<=6 and #k<300 then known[k]=p end
  end
 end
end
local function rememberSkin(map)
 if not map then return end
 local changed=false
 for k,p in pairs(map) do
  if type(k)=="string" and #k<300 and not k:find("[\n\r\t]") and known[k]~=p then known[k]=p;changed=true end
 end
 if changed and type(writefile)=="function" then
  local t={}
  for k,p in pairs(known) do
   if #t>=160 then break end
   t[#t+1]=p.."\t"..k
  end
  pcall(writefile,skinFile,table.concat(t,"\n"))
 end
end
local items={}
local sensor={static={},events={}}
function sensor.forget(o)
 sensor.static[o]=nil
 local e=sensor.events[o]
 if e then e:Disconnect();sensor.events[o]=nil end
end
local function register(o)
 if not o:IsDescendantOf(gui) then
  if o:IsA("ImageLabel") or o:IsA("ImageButton") then items[o]=1
  elseif o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then items[o]=2
  elseif o:IsA("Frame") or o:IsA("CanvasGroup") or o:IsA("ViewportFrame") or o:IsA("ScrollingFrame") then items[o]=3 end
 end
end
local add=pg.DescendantAdded:Connect(register)
local remove=pg.DescendantRemoving:Connect(function(o) items[o]=nil;sensor.forget(o) end)
for _,o in ipairs(pg:GetDescendants()) do register(o) end
gui.Destroying:Connect(function()
 add:Disconnect();remove:Disconnect()
 for o in pairs(sensor.events) do sensor.forget(o) end
end)
local lastJournal,lastBoard,historyMemo=nil,nil,{}
local function readJournal(labels)
 local parts={}
 for _,o in ipairs(labels) do
  -- Clocks are unrelated to the move record. Do not replay an entire
  -- game on every timer tick or on subpixel UI animation.
  if not o.raw:match("^%s*%d+:%d+") then
   parts[#parts+1]=o.raw.."@"..F(o.x*.25)..","..F(o.y*.25)
  end
 end
 table.sort(parts)
 local stamp=(labels.uci or "").."|"..table.concat(parts,"|")
 if stamp~=lastJournal then lastBoard=recover(labels,nil,historyMemo);lastJournal=stamp end
 return Vision.logFrame(sensor,g,b,lastBoard,os.clock())
end
-- Only query Roblox's own catalog for public image names. No game position,
-- player data, screenshots or game history is sent to the catalog.
local skins={templates={},names={},seen={},attempts={},busy=0,probes=0,window=0,nextIndex=0}
function skins.key(o)
 return o.Image.."|"..tostring(o.ImageRectOffset).."|"..tostring(o.ImageRectSize).."|"..tostring(o.ImageColor3)
end
function skins.id(o)
 return tonumber(o.Image:match("^rbxassetid://(%d+)$") or o.Image:match("[?&]id=(%d+)"))
end
function skins.refresh(cache)
 if os.clock()<skins.nextIndex then return end
 skins.nextIndex=os.clock()+1.25
 local index={}
 -- A hidden piece chooser or board preview may carry the missing names.
 -- It is a dictionary only. Its coordinates never enter the live position.
 for o,k in pairs(items) do
  if k==1 and o.Parent and o.Image~="" then
   local p=Vision.identity(o,pg,cache)
   if p then
    local id=skins.key(o)
    if index[id]==nil then index[id]=p elseif index[id]~=p then index[id]=false end
   end
  end
 end
 skins.templates=index
end
function skins.request(list,rects)
 local now=os.clock()
 if now>=skins.window then skins.window=now+60;skins.probes=0 end
 if skins.busy>=4 or skins.probes>=36 then return end
 for _,o in ipairs(list) do
  if not o.p and o.asset and not known[o.key] and (skins.seen[o.asset] or 0)<=now then
   for _,grid in ipairs(rects) do
    local d=grid.d
    local x,y=(o.x-grid.x)/d,(o.y-grid.y)/d
    if o.w>=.34*d and o.w<=1.33*d and x>=-.26 and x<=7.26 and y>=-.26 and y<=7.26
     and A(x-F(x+.5))<.26 and A(y-F(y+.5))<.26 then
     local id=o.asset
     skins.seen[id]=math.huge;skins.busy=skins.busy+1;skins.probes=skins.probes+1
     task.spawn(function()
      local ok,result=pcall(function()
       return game:GetService("MarketplaceService"):GetProductInfoAsync(id,Enum.InfoType.Asset)
      end)
      if ok and type(result)=="table" and type(result.Name)=="string" then
       skins.names[id]=result.Name
      else
       local tries=(skins.attempts[id] or 0)+1
       skins.attempts[id]=tries
       if tries<3 then skins.seen[id]=os.clock()+2^tries end
      end
      skins.busy=skins.busy-1
     end)
     if skins.busy>=4 or skins.probes>=36 then return end
     break
    end
   end
  end
 end
end
function skins.model(o)
 local model=o:FindFirstChildOfClass("WorldModel") or o
 return model:FindFirstChildOfClass("Model") or model:FindFirstChildOfClass("MeshPart") or model:FindFirstChildOfClass("Part")
end
function skins.board(o,labels)
 local function attr(a,b,c) return o:GetAttribute(a) or o:GetAttribute(b) or o:GetAttribute(c) end
 labels.player=Vision.side(attr("PlayerColor","LocalColor","MyColor")) or labels.player
 labels.turn=Vision.side(attr("SideToMove","Turn","CurrentTurn")) or labels.turn
 labels.orientation=Vision.side(attr("Orientation","BottomSide","BoardOrientation")) or labels.orientation
 local white=o:GetAttribute("WhiteToMove")
 if type(white)=="boolean" then labels.turn=white and 1 or -1 end
 local flip=o:GetAttribute("Flipped")
 if type(flip)=="boolean" then labels.orientation=flip and -1 or 1 end
 local last=attr("LastMove","LastMoveUCI","lastMove")
 if type(last)=="string" then
  local a,b=last:lower():match("^([a-h][1-8])[%s%-x]*([a-h][1-8])[qrbn]?$")
  if a then labels.lastPair={square(a),square(b)} end
 end
 Vision.history(labels,attr("FEN","Fen","fen"))
 Vision.history(labels,attr("MoveHistory","PGN","Moves"))
end
local lastClocks,running,clockAt={},nil,0
local function scan()
 local list,labels,rects,tiles={},{},{},{}
 local clocks,now,groups={},os.clock(),{}
 local visibility,metadata={},{}
 local function visible(o)
  if o==pg then return true end
  if not o then return false end
  if visibility[o]~=nil then return visibility[o] end
  local ok=not (o:IsA("GuiObject") and not o.Visible or o:IsA("ScreenGui") and not o.Enabled or o:IsA("CanvasGroup") and (o.GroupTransparency or 0)>=.99) and visible(o.Parent)
  visibility[o]=ok
  return ok
 end
 local function put(k,x,y,w,p,z,piece,object)
  if p then k=k.."#"..p end
  list[#list+1]={key=k,x=x,y=y,w=w,p=p,z=z,piece=piece,object=object}
 end
 for o,kind in pairs(items) do
  if o.Parent and visible(o) then
   local z=o.AbsoluteSize
   local v=o.AbsolutePosition+z*.5-gui.AbsolutePosition
   local path=o.Name;local parent=o.Parent
   local named,kindHint,sideHint
   local tag=o.Name:lower()
   if kind==1 or kind==2 and #o.Text<=12 or kind==3 and (o:IsA("ViewportFrame") or tag:find("piece",1,true)
    or Vision.name(tag) or o:GetAttribute("PieceType") or o:GetAttribute("Piece") or o:GetAttribute("Figure") or o:GetAttribute("pieceType")
    or o:GetAttribute("ChessPiece") or o:GetAttribute("PieceName") or o:GetAttribute("PieceColor")
    or o:GetAttribute("FenPiece") or o:GetAttribute("FENPiece") or o:GetAttribute("PieceFEN") or o:GetAttribute("piece") or o:GetAttribute("pieceColor")) then
    named,kindHint,sideHint=Vision.identity(o,pg,metadata,sensor)
   end
   if kind==2 then
    for j=1,3 do
     if not parent or parent==pg then break end
     path=path.." "..parent.Name;parent=parent.Parent
    end
   end
   local lastTag=tag:find("lastmove",1,true) or tag:find("last_move",1,true)
   if lastTag and z.X>8 and z.Y>8 and (kind~=1 or o.ImageTransparency<.95) then
    labels.lastMove=labels.lastMove or {}
    labels.lastMove[#labels.lastMove+1]={x=v.X,y=v.Y}
   end
   if (not g or g.textOnly or g.direct or sensor.rescan or g.priority==16) and z.X>=9 and z.X<=240 and A(z.X-z.Y)<.08*z.X and (kind==3 or kind==1 or o:IsA("TextButton")) then
    local container=o.Parent
    if container and container.Parent and container:IsA("GuiObject") and
     (container.AbsoluteSize.X>6*z.X and container.AbsoluteSize.Y<1.6*z.Y or
      container.AbsoluteSize.Y>6*z.Y and container.AbsoluteSize.X<1.6*z.X) then
     container=container.Parent
    end
    local row=groups[container] or {};groups[container]=row
    if #row<192 then
     local id=Vision.tileName(tag)
     if not id and kind==3 then id=Vision.tileName(o:GetAttribute("ChessSquare") or o:GetAttribute("Square")) end
     row[#row+1]={x=v.X,y=v.Y,name=id}
    end
   end
   local file,rank=tag:match("^([a-h])([1-8])$")
   if file and (rank=="1" or rank=="8") and (file=="a" or file=="h") and A(z.X-z.Y)<.12*z.X then
    tiles[file..rank]={x=v.X,y=v.Y}
   end
   if z.X>=80 and (kind==3 or kind==1) then
    local board=tag:find("board",1,true) or tag:find("chess",1,true) or tag=="grid" or tag=="доска" or tag=="Доска" or tag=="ДОСКА"
    local data=o:GetAttribute("MoveHistory") or o:GetAttribute("FEN") or o:GetAttribute("Fen") or o:GetAttribute("fen") or o:GetAttribute("PGN")
    board=board or data or o:GetAttribute("SideToMove")
    if board and (data or z.Y>=80) then skins.board(o,labels) end
    if A(z.X-z.Y)<.055*z.X and (board or z.X>=140) then
     local d=(z.X+z.Y)/16
     rects[#rects+1]={x=v.X-3.5*d,y=v.Y-3.5*d,d=d,priority=board and 11 or 2}
    end
   end
   if kind==1 and o.Image~="" and o.ImageTransparency<.95 and z.X>6 and z.Y>6 then
    local decor=tag:find("highlight",1,true) or tag:find("shadow",1,true) or tag:find("marker",1,true) or tag:find("legalmove",1,true) or tag:find("lastmove",1,true) or tag=="dot" or tag=="glow" or tag:find("selection",1,true) or tag:find("overlay",1,true) or tag:find("outline",1,true)
     or tag:find("last_move",1,true) or tag:find("indicator",1,true)
    if named or not decor then
     local k=skins.key(o)
     local asset=skins.id(o)
     local template=skins.templates[k]
     if template and (not kindHint or A(template)==kindHint) and (not sideHint or template*sideHint>0) then named=named or template end
     if not named and asset and skins.names[asset] then named=Vision.asset(skins.names[asset],kindHint,sideHint) end
     if not named and not asset then named=Vision.asset(o.Image:match("([^/]+)$"),kindHint,sideHint) end
     put(k,v.X,v.Y,math.max(z.X,z.Y),named,o.ZIndex,tag:find("piece",1,true),o)
     local item=list[#list]
     item.asset=asset;item.kindHint=kindHint
     if kindHint and not named and o.ImageColor3 then
      local color=o.ImageColor3
      local hi=math.max(color.R,color.G,color.B)
      local lo=math.min(color.R,color.G,color.B)
      if hi-lo<.15 then item.tint=lo>.8 and 1 or hi<.34 and -1 or nil end
     end
    end
   elseif kind==2 and o.Text~="" and o.TextTransparency<.95 then
    local t=o.Text:gsub("<.->",""):gsub("️",""):match("^%s*(.-)%s*$")
    local symbol=named or Vision.name(t)
    if symbol and (named or #t<=3 or tag:find("piece",1,true)) and not t:match("^[a-h][1-8]$") then
     put("glyph"..symbol,v.X,v.Y,math.min(z.X,z.Y),symbol,o.ZIndex,true,o)
    else
     if t:match("^[Ff][Ee][Nn][%s:]") or t:match("^position%s+") or t:match("^startpos%s+moves%s+") then
      Vision.history(labels,t)
     else
      labels[#labels+1]={x=v.X,y=v.Y,t=t:lower(),raw=t}
     end
     local name=path:lower():gsub("[_%- ]","")
     if name:find("movehistory",1,true) or name:find("movelist",1,true) or name:find("notation",1,true) then
      local first=clean(t):match("^([^,%s;]+)")
      if first and (first:match("^[KQRBN]?[a-h]?[1-8]?x?[a-h][1-8]=?[QRBN]?$") or first:match("^[a-h][1-8][a-h][1-8][qrbn]?$") or first=="O-O" or first=="O-O-O") then
       labels.moves=labels.moves or {}
       labels.moves[#labels.moves+1]={t=t,x=v.X,y=v.Y}
      end
     end
     local side=clockSide(path);local seconds=clockSeconds(t)
     if side and seconds then
      if clocks[side]~=nil and clocks[side]~=seconds then clocks[side]=false else clocks[side]=seconds end
     end
    end
   elseif kind==3 and o:IsA("ViewportFrame") then
    local model=skins.model(o)
    if model or named then
     local id=model and model.Name or ""
     local p=model and Vision.identity(model,pg,metadata)
     put("viewport"..id,v.X,v.Y,z.X,p or named,o.ZIndex,true,o)
    end
   elseif kind==3 and named and z.X>8 and z.Y>8 and A(z.X-z.Y)<.35*z.X then
    put("frame"..named,v.X,v.Y,math.max(z.X,z.Y),named,o.ZIndex,true,o)
   end
  end
 end
 clockReadings={}
 for side,seconds in pairs(clocks) do
  if seconds then
   clockReadings[side]={seconds=seconds,at=now}
   local before=lastClocks[side]
   if before and before>seconds and before-seconds<4 then running=side;clockAt=now end
  end
 end
 lastClocks=clocks
 if now-clockAt<1.3 and clocks[running] then labels.running=running end
 if tiles.a1 and tiles.h8 and tiles.a8 and tiles.h1 then
  local a,z=tiles.a1,tiles.h8
  local d=A(z.x-a.x)/7
  if d>=10 and A(A(z.y-a.y)-7*d)<.24*d and (z.x-a.x)*(z.y-a.y)<0 and
    A(tiles.h1.y-a.y)<.2*d and A(tiles.a8.x-a.x)<.2*d then
   labels.orientation=z.x>a.x and 1 or -1
   rects[#rects+1]={x=math.min(a.x,z.x),y=math.min(a.y,z.y),d=d,priority=16}
  end
 end
 Vision.tiles(groups,rects)
 local fromCells
 for _,rect in ipairs(rects) do
  if rect.named then
   if fromCells and rect.s~=fromCells then fromCells=nil;break end
   fromCells=rect.s
  end
 end
 labels.orientation=labels.orientation or fromCells
 -- Use tint only when BOTH king sprites confirm two different shades.
 -- Most assets are already coloured and have identical white multipliers.
 local light,dark=0,0
 for _,o in ipairs(list) do
  if o.kindHint==6 and o.tint then
   if o.tint==1 then light=light+1 else dark=dark+1 end
  end
 end
 if light==1 and dark==1 then
  for _,o in ipairs(list) do
   if o.kindHint and o.tint and not o.p then
    o.p=o.kindHint*o.tint;o.key=o.key.."#"..o.p
   end
  end
 end
 local filtered=list
 table.sort(rects,function(a,z) return a.priority>z.priority or a.priority==z.priority and a.d>z.d end)
 while #rects>16 do rects[#rects]=nil end
 Vision.settle(sensor,g,b,labels,now)
 return filtered,labels,rects,metadata
end

local function breathe()
 local now=os.clock()
 if not sensor.slice or now-sensor.slice>.004 then task.wait();sensor.slice=os.clock() end
end
-- Build the book in spare frames. Do not block first acquisition on it.
task.delay(.06,function()
 local slice=os.clock()
 learnBook(function()
  if gui.Parent and os.clock()-slice>.003 then task.wait();slice=os.clock() end
 end)
end)
local prev,paused,serial,pending=nil,false,-1,nil
local needsRefresh,missing,anchor,probeAt=false,nil,nil,0
local manual=nil
local function readLive(grid,images,labels,rects)
 if grid.manual then return manual end
 if grid.textOnly then
  if grid.ruler then
   local ok=false
   for _,r in ipairs(rulers(labels,forced)) do
    if r.s==grid.s and A(r.d-grid.d)<.03*grid.d and A(r.x-grid.x)<.22*grid.d and A(r.y-grid.y)<.22*grid.d then ok=true;break end
   end
   if not ok then return end
  end
  return readJournal(labels)
 end
 local record=readJournal(labels)
 -- Some themes use a common atlas for both armies. A highlight remaining
 -- on the departure square must not stand in for the missing sprite.
 -- Require a legal transition and a persistent difference. A single
 -- lost image during a redraw cannot on its own establish a capture.
 if grid.direct and grid.allowed and record and same(record,grid.reference) then
  local visible={}
  for _,o in ipairs(images) do
   if o.p or grid.allowed[o.key] or grid.map[o.key] then visible[#visible+1]=o end
  end
  local actual=Vision.snapshot(grid,visible,labels)
  if actual and not same(record,actual) and Vision.link(grid.reference,actual) then
   if not grid.candidate or not same(grid.candidate,actual) then
    grid.candidate=actual;grid.candidateAt=os.clock()
   elseif os.clock()-grid.candidateAt>.12 then return actual end
  else grid.candidate=nil end
 else grid.candidate=nil end
 if grid.direct and record and (record.ply or 0)>=(grid.reference.ply or 0) then
  local frame=Vision.direct(labels,rects,images,record,forced,grid)
  if frame then
   if frame.s~=grid.s then
    grid.flipAt=grid.flipAt or os.clock()
    if os.clock()-grid.flipAt>=.15 then grid.moved=true end
    return
   end
   grid.flipAt=nil
   if A(frame.d-grid.d)>.12 or A(frame.x-grid.x)>.8 or A(frame.y-grid.y)>.8 then
    grid.x,grid.y,grid.d=frame.x,frame.y,frame.d
    anchor={x=grid.x,y=grid.y,d=grid.d,priority=10}
    if current and lastMove and lastKey==key(record) then marks.paint(grid,lastMove,current) end
    fit()
   end
   return record
  end
 end
 local view=Vision.snapshot(grid,images,labels,record)
 -- A move can arrive in the log before the animation on the board ends.
 -- Never publish the old move during that transition.
 if record and view and grid.reference and same(view,grid.reference) and not same(record,view)
  and record.ply and grid.reference.ply and record.ply>grid.reference.ply then return end
 return view
end
confirm=function(grid,board)
 if grid.fixed then return grid==g and board==manual and not marks.calibrating end
 local images,labels,rects=scan()
 local pos=readLive(grid,images,labels,rects)
 local matches=same(board,pos) and (not pos.s or key(board)==key(pos) and (board.half or 0)==(pos.half or 0))
 if matches and not grid.textOnly and labels.turn and labels.turn~=board.s and not board.assumed then matches=false end
 needsRefresh=not matches
 return matches
end
local function commit(grid,pos,one,two)
 if not Vision.valid(pos) then clear("Проверьте позицию");return end
 if same(pos,start()) and (not pos.ply or pos.ply==0) and not one and not two then newGame()
 elseif b and one then
  -- A cold join can initially assume the wrong mover. Replay with the actual side.
  if b.assumed and b[one[1]]*b.s<0 then
   b=prepare(b);b.s=-b.s;b.e=0;b.assumed=nil
  end
  local mine=grid.player or grid.s
  if b.s==mine then
   Coach.observeSelf(playerModel,b,one,turnObservedAt and os.clock()-turnObservedAt,lastKey==key(b) and lastReport or nil)
   played[#played+1]={board=b,played=uci(one)}
  elseif two then
   local mineBoard=play(b,one)
   Coach.observeSelf(playerModel,mineBoard,two)
   played[#played+1]={board=mineBoard,played=uci(two)}
  end
  if #played>180 then table.remove(played,1) end
  local mid=two and play(b,one) or pos
  if b.s~=mine then observe(playerModel,b,one,not two and turnObservedAt and os.clock()-turnObservedAt or nil)
  else Adapt.record(playerModel,b,mid) end
  if two then
   if mid.s~=mine then observe(playerModel,mid,two) else Adapt.record(playerModel,mid,pos) end
  end
 elseif b and pos.ply and b.ply and pos.ply<b.ply then newGame() end
 needsRefresh=false
 if b and key(pos)~=key(b) then lastKey=nil end
 sensor.lost=nil
 if not pos.limited and not pos.assumed then
  if (pos.ply or 0)==0 and key(pos)==key(start()) then Bridge.history[pos]=""
  elseif not Bridge.history[pos] and one and b and Bridge.history[b] and (pos.ply or 0)<=500 then
   local h=Bridge.history[b]
   local check=play(b,one)
   if two then check=play(check,two) end
   if Bridge.fen(check)==Bridge.fen(pos) then
    Bridge.history[pos]=h..(#h>0 and " " or "")..uci(one)..(two and " "..uci(two) or "")
   end
  end
 end
 g,b=grid,pos
 g.reference=pos
 if not g.textOnly then anchor={x=g.x,y=g.y,d=g.d,priority=10};manual=nil end
 turnObservedAt=os.clock()
 if not g.textOnly and not g.direct and not pos.limited and not g.guessed then
  rememberSkin(g.map)
 end
 paused=false;prev=nil;pending=nil;missing=nil
 fit();think(grid.direct)
end
-- Explicit recovery controls remain usable with hidden coordinates and
-- themes whose graphic assets have no semantic names.
local inputBox=new("TextBox",panel,{Position=off(12,53),Size=off(246,90),
 BackgroundColor3=rgb(31,40,52),TextColor3=white,TextSize=13,TextWrapped=true,
 Font=Enum.Font.GothamMedium,PlaceholderText="Вставьте FEN или список 1. e4 e5 …",
 Text="",ClearTextOnFocus=false,Visible=false,ZIndex=12})
round(inputBox,10)
local function entry(x,w,t)
 local o=text(x,148,w,42,t,13,true);o.ZIndex=13;o.Visible=false;return o
end
local accept=entry(12,90,"Применить")
local fromStart=entry(106,60,"Старт")
local cancel=entry(170,88,"Автопоиск")
accept.Name="ApplyFen";cancel.Name="AutoBoard";inputBox.Name="PositionInput"
marks.setup=entry(12,246,"Привязать к доске")
marks.setup.Position=off(12,201);marks.setup.Name="SetCorners"
local function editing(on)
 inputBox.Visible=on;accept.Visible=on;cancel.Visible=on;fromStart.Visible=on;marks.setup.Visible=on
 if on then inputBox:CaptureFocus() else inputBox:ReleaseFocus() end
end
restore.Activated:Connect(function()
 if inputBox.Visible then editing(false) else editing(true) end
end)
cancel.Activated:Connect(function()
 editing(false);marks.fixed=nil;manual=nil;b=nil;forced=nil;anchor=nil;newGame();rejoin()
end)
fromStart.Activated:Connect(function()
 editing(false);manual=start();b=nil;newGame();rejoin()
end)
do
 local function parse(fallback)
  local raw=inputBox.Text:gsub("^%s+",""):gsub("%s+$","")
  if raw=="" and fallback and Vision.valid(b) then return b,{} end
  local labels={}
  Vision.history(labels,raw)
  local pos=recover(labels)
  if Vision.valid(pos) then return pos,labels end
  inputBox.Text="";inputBox.PlaceholderText="Проверьте FEN или список ходов"
 end
 local function install(pos,labels)
  editing(false);manual=pos;b=nil;newGame()
  local rebuilt=replayModel(labels,pos,forced or marks.fixed and marks.fixed.s or pos.s)
  if rebuilt then playerModel=rebuilt end
  rejoin()
 end
 accept.Activated:Connect(function()
  local pos,labels=parse(false)
  if pos then install(pos,labels) end
 end)
 -- The full-screen button only exists to receive two explicit user taps.
 -- It is invisible during analysis and never forwards a tap to the game.
 local shade=new("TextButton",gui,{Name="CornerCapture",Visible=false,Active=true,Text="",
  AutoButtonColor=false,BackgroundTransparency=.84,BackgroundColor3=rgb(10,18,29),BorderSizePixel=0,ZIndex=20})
 local note=new("TextLabel",shade,{Name="CornerNote",BackgroundColor3=rgb(22,31,45),BackgroundTransparency=.04,
  TextColor3=white,TextSize=14,TextWrapped=true,Font=Enum.Font.GothamMedium,BorderSizePixel=0,ZIndex=21})
 round(note,12)
 local stop=new("TextButton",shade,{Name="CancelCorners",Size=off(104,36),Text="Отмена",TextColor3=white,
  BackgroundColor3=rgb(49,62,81),TextSize=14,Font=Enum.Font.GothamMedium,BorderSizePixel=0,ZIndex=22})
 round(stop,10)
 local spot=new("Frame",shade,{Name="CornerMark",Visible=false,BackgroundColor3=mint,
  BorderSizePixel=0,Size=off(12,12),AnchorPoint=Vector2.new(.5,.5),ZIndex=21})
 round(spot,6)
 local first="1 из 2 · Нажмите центр верхней левой клетки"
 local function finish()
  shade.Visible=false;spot.Visible=false;panel.Visible=true;marks.calibrating=nil
 end
 marks.setup.Activated:Connect(function()
  local pos,labels=parse(true)
  if not pos then return end
  local z=gui.AbsoluteSize
  local width=math.min(328,z.X-20)
  editing(false)
  marks.calibrating={pos=pos,labels=labels,side=forced or g and g.s or 1}
  epoch=epoch+1;clear("Привязка FEN");panel.Visible=false
  shade.Size=off(z.X,z.Y)
  note.Size=off(width,56);note.Position=off((z.X-width)/2,z.Y/2-48)
  stop.Position=off(z.X/2-52,z.Y/2+14)
  note.Text=first;shade.Visible=true
 end)
 stop.Activated:Connect(function()
  if marks.calibrating then finish();rejoin() end
 end)
 shade.Activated:Connect(function(action)
  local t=marks.calibrating
  if not t or not action or not action.Position then return end
  local x,y=action.Position.X-shade.AbsolutePosition.X,action.Position.Y-shade.AbsolutePosition.Y
  if not t.x then
   t.x,t.y=x,y;spot.Position=off(x,y);spot.Visible=true
   note.Text="2 из 2 · Нажмите центр нижней правой клетки"
   return
  end
  local z=gui.AbsoluteSize
  local grid=Vision.calibrate(t.x,t.y,x,y,z.X,z.Y,t.side)
  if not grid then
   spot.Visible=false;t.x,t.y=nil,nil
   note.Text="Нужна квадратная доска. Начните с верхней левой клетки"
   return
  end
  finish();marks.fixed=grid;install(t.pos,t.labels)
 end)
 function marks.cancelOnResize()
  if marks.calibrating or marks.fixed then
   finish();marks.fixed=nil;rejoin()
  end
 end
end
turnButton.Activated:Connect(function()
 if not g or not b then rejoin();return end
 if not b.assumed and not g.both and b.s~=(g.player or g.s) then
  g.both=true
 else
  local h=b.s==1 and b.wk or b.bk
  if hit(b,h or king(b),-b.s) then detail.Text="Король под шахом";return end
  local c=prepare(b);c.s=-b.s;c.e=0;c.limited=true;c.assumed=nil
  b=c;g.reference=c;g.both=true
  if g.textOnly then g.manual=true;manual=b end
 end
 newGame();firstSeen=os.clock();think()
end)
local function cycle()
 if marks.calibrating then return end
 if serial~=epoch then
  serial=epoch;prev=nil;pending=nil;paused=false;missing=nil;needsRefresh=false
 end
 if manual and marks.fixed then
  if not g or g~=marks.fixed then
   local grid=marks.fixed
   grid.s=forced or grid.s;grid.player=grid.s
   firstSeen=os.clock();commit(grid,manual)
  elseif recheckHint then think() end
  return
 end
 sensor.slice=os.clock()
 sensor.rescan=missing~=nil or needsRefresh
 local list,labels,rects,metadata=scan()
 local now=os.clock()
 if not g then
  if anchor then table.insert(rects,1,anchor) end
  local grid,pos,reason
  if manual then
   local f={{raw="",t="",x=0,y=0}}
   grid,pos=Vision.find(list,f,forced,manual,known,breathe,rects)
   if not grid or not same(pos,manual) or grid.textOnly then
    grid={x=0,y=0,d=0,s=forced or manual.s,textOnly=true,both=true,manual=true,source="Вручную"}
   end
   pos=manual;grid.both=true;grid.player=labels.player or grid.s
  else
   pos=readJournal(labels)
   grid=Vision.direct(labels,rects,list,pos,forced)
   if not grid then
    grid,pos,reason=find(list,labels,forced,b,known,breathe,rects)
    if not grid and next(known) then
     -- Learned textures can be reused by an unrelated theme.
     grid,pos,reason=find(list,labels,forced,b,{},breathe,rects)
    end
   end
  end
  if not gui.Parent or serial~=epoch then return end
  if grid and pos then
   if grid.direct or not manual and not grid.textOnly and not grid.guessed and grid.priority and grid.priority>=11 and not pos.assumed and grid.source~="Расстановка" and (not pos.ply or pos.ply==0) then
    if not b and grid.direct and (pos.ply or 0)>0 and Bridge.history[pos] then
     local rebuilt=replayModel(labels,pos,grid.player or grid.s,breathe)
     if not gui.Parent or serial~=epoch then return end
     if rebuilt then playerModel=rebuilt end
    end
    firstSeen=now;commit(grid,pos);return
   end
   if pending and pending.view==grid.s and pending.mode==grid.textOnly and key(pending)==key(pos) and same(pending,pos) and pending.assumed==pos.assumed then
    if not b or playerModel.n==0 then
     local rebuilt=replayModel(labels,pos,grid.player or grid.s,breathe)
     if rebuilt then playerModel=rebuilt end
    end
    if gui.Parent and serial==epoch then commit(grid,pos) end
   else
    pending=prepare(pos);pending.assumed=pos.assumed;pending.view=grid.s;pending.mode=grid.textOnly;firstSeen=now;status("Сверяю позицию")
   end
  else
   if #list>0 then
    skins.refresh(metadata)
    skins.request(list,rects)
   end
   sensor.lost=sensor.lost or now
   pending=nil;status(skins.busy>0 and "Уточняю фигуры" or reason or "Проверка экрана")
   info.Text="Сеток "..#rects.." · объектов "..#list
   detail.Text=skins.busy>0 and "Загрузка названий Roblox" or #list==0 and "Жду фигуры или ходы" or "Автопоиск активен"
   if now-sensor.lost>2 then
    local n=0
    for _,o in ipairs(list) do if o.p or known[o.key] then n=n+1 end end
    detail.Text=(#rects==0 and "Нет сетки" or "Опознано "..n.." из "..#list).." · можно ввести FEN"
   end
  end
  return
 end
 if not g.textOnly and (labels.orientation and not forced and labels.orientation~=g.s or labels.player and g.player~=labels.player) then
  rejoin();return
 end
 local h,unchanged=Vision.relocate(g,b,list,labels,rects)
 if h then
  g.x,g.y,g.d,g.normalWidth=h.x,h.y,h.d,h.normalWidth
  anchor={x=g.x,y=g.y,d=g.d,priority=10}
  if unchanged and current and lastMove and lastKey==key(b) then marks.paint(g,lastMove,current) end
  fit()
 end
 local r=readLive(g,list,labels,rects)
 if g.moved then rejoin();return end
 if g.textOnly and now>=probeAt and (#list>=2 or not g.manual) then
  probeAt=now+.65
  local grid,pos=find(list,labels,forced,b,known,breathe,rects)
  if not gui.Parent or serial~=epoch then return end
  if grid and grid.textOnly and not g.manual and (grid.ruler~=g.ruler or grid.ruler and grid.s~=g.s) then
   if g.rulerProbe==grid.s and g.rulerMode==grid.ruler then rejoin();return end
   g.rulerProbe,g.rulerMode=grid.s,grid.ruler
  else
   g.rulerProbe,g.rulerMode=nil,nil
  end
  if grid and not grid.textOnly and (same(pos,b) or not g.manual or Vision.link(b,pos)) then
   grid.both=g.both;firstSeen=now
   if same(pos,b) then commit(grid,b) else manual=nil;g=nil;pending=pos;clear("Сверяю позицию") end
   return
  end
 end
 if same(b,r) and (not r.s or key(b)==key(r) and (b.half or 0)==(r.half or 0)) then
  prev=nil;missing=nil
  if b.assumed or b.limited and labels.turn and labels.turn~=b.s then
   local side=Vision.turn(labels,g.s) or Vision.recent(g,labels,b)
   if side then
    b.assumed=nil
    if side~=b.s then
     local c=prepare(b);c.s=side;c.e=0;c.limited=true
     if Vision.valid(c) then b=c;g.reference=c;lastKey=nil end
    end
    firstSeen=now;needsRefresh=true
   end
  end
  if labels.turn and labels.turn~=b.s and not g.textOnly then
   if not paused then clear("Смена хода");paused=true end
   return
  end
  if deferredResult and not paused then
   local deliver=deferredResult;deferredResult=nil;needsRefresh=false;deliver()
  elseif paused or needsRefresh or recheckHint then paused=false;needsRefresh=false;think()
  elseif current and marks.mode~=5 and not marks.active and (not g.textOnly or g.ruler) then marks.refresh() end
  return
 end
 local log=not g.manual and readJournal(labels)
 local changed=log and not same(log,b) and (log.ply or 0)>=(b.ply or 0)
 local directMove=g.direct and r and log and same(r,log) and (not same(b,r) or key(b)~=key(log) or (b.half or 0)~=(log.half or 0))
 if not missing then missing=now end
 if not prev or not same(prev,r) then firstSeen=now end
 -- Do not erase a good hint on a single missing image, transient tween
 -- or a short redraw. A new legal position or turn takes precedence.
 local count=0
 if r then for _,i in ipairs(S) do if b[i]~=(r[i] or 0) then count=count+1 end end end
 local possible,pm,pn
 if not changed and count>=2 and count<=4 and r then
  local before,after=0,0
  for _,i in ipairs(S) do
   if b[i]~=0 then before=before+1 end
   if (r[i] or 0)~=0 then after=after+1 end
  end
  if before-after>=0 and before-after<=2 and before-after<count then possible,pm,pn=Vision.link(b,r) end
 end
 local definite=changed or labels.turn and labels.turn~=b.s or possible or directMove
 if not paused and (definite or now-missing>.65) then
  paused=true;clear("Обновление позиции")
 end
 if r and (directMove or possible and not g.textOnly and not b.assumed or same(prev,r) and (not g.textOnly or key(prev)==key(r))) then
  local c,one,two
  if g.textOnly then
   c=r
   local linked,m1,m2=Vision.link(b,r)
   if linked and linked.s==r.s and m1 then
    one,two=m1,m2
   elseif not same(b,r) then
    local rebuilt=replayModel(labels,r,g.player or g.s,breathe)
    if not gui.Parent or serial~=epoch then return end
    if rebuilt then newGame();playerModel=rebuilt end
   end
  else
   if possible then c,one,two=possible,pm,pn else c,one,two=Vision.link(b,r) end
   if directMove and (not c or c.s~=log.s or key(c)~=key(log) or (c.half or 0)~=(log.half or 0)) then c=log;one=nil;two=nil end
   if not c and same(start(),r) then c=start() end
  end
  if c and Vision.valid(c) then Vision.track(g,c,list);commit(g,c,one,two);return end
 end
 prev=r
 if now-missing>(definite and .24 or .75) then
  if not paused then clear("Восстановление") end
  g=nil;pending=nil;prev=nil;missing=nil;paused=false
  status("Восстановление")
 end
end
local faultAt,hasRun=0,false
while gui.Parent do
 if hasRun then task.wait((prev or pending or missing or g) and .012 or .055) end
 hasRun=true
 if not gui.Parent then break end
 if not gui.Enabled then gui.Enabled=true end
 local ok,err=pcall(cycle)
 if not ok and gui.Parent then
  if os.clock()>faultAt then warn("ДОГМА 13 · "..tostring(err));faultAt=os.clock()+4 end
  epoch=epoch+1;g=nil;pending=nil;prev=nil;missing=nil
  clear("Повторный поиск");detail.Text="Ожидаю стабильную доску"
  task.wait(.12)
 end
end
end
bootDogma()

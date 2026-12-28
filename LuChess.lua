-- LuChess 1.4 | Local bot training for Roblox / Luau
-- Board reader and search based on your Dogma 12.5. Optional Stockfish 19 via local companion on 127.0.0.1 only.
-- Run as a client script. Start a bot game on a 2D board or open the built-in trainer.
-- Neural move policy 36 -> 24 -> 12 -> 1. Final decision by legal chess search.
local A, F = math.abs, math.floor local N = { 21, 19, 12, 8, -21, -19, -12, -8 } local D = { 11, 9, -11, -9, 10, -10, 1, -1 }
local V = { 100, 325, 340, 510, 950, 0 } local S = {} for r = 2, 9 do for f = 1, 8 do S[#S + 1] = 10 * r + f end end
local function start()
	local b = { s = 1, e = 0 } for _, i in ipairs(S) do b[i] = 0 end
	for i, p in ipairs({ 4, 2, 3, 5, 6, 3, 2, 4 }) do b[20 + i], b[30 + i], b[80 + i], b[90 + i] = p, 1, -1, -p end
	return b
end
local function sq(i) return string.char(96 + i % 10) .. (F(i / 10) - 1) end
local function uci(m) return sq(m[1]) .. sq(m[2]) .. (m[3] and (" pnbrq"):sub(m[3] + 1, m[3] + 1) or "") end
local rays, leaps, near = {}, {}, {}
for _, i in ipairs(S) do
	local rr, nn, kk = {}, {}, {}
	for _, d in ipairs(D) do
		local j = i + d local row = {} while j >= 21 and j <= 98 and j % 10 >= 1 and j % 10 <= 8 do row[#row + 1] = j j = j + d end rr[#rr + 1] = row
		if row[1] then kk[#kk + 1] = row[1] end
	end
	for _, d in ipairs(N) do local j = i + d if j >= 21 and j <= 98 and j % 10 >= 1 and j % 10 <= 8 then nn[#nn + 1] = j end end
	rays[i] = rr leaps[i] = nn near[i] = kk
end
local function hit(b, i, s)
	if b[i - 10 * s + 1] == s or b[i - 10 * s - 1] == s then return true end local knight = s * 2 if
		b[i + 21] == knight or b[i - 21] == knight or b[i + 19] == knight or b[i - 19] == knight or b[i + 12] == knight or b[i - 12] == knight
		or b[i + 8] == knight or b[i - 8] == knight
	then
		return true
	end
	local king, queen, slider = 6 * s, 5 * s, 3 * s local j, p j = i + 11 p = b[j]
	if p == king then return true end while p == 0 do j = j + 11 p = b[j] end if p == queen or p == slider then return true end
	j = i + 9 p = b[j] if p == king then return true end while p == 0 do j = j + 9 p = b[j] end
	if p == queen or p == slider then return true end j = i - 11 p = b[j] if p == king then return true end
	while p == 0 do j = j - 11 p = b[j] end if p == queen or p == slider then return true end j = i - 9 p = b[j]
	if p == king then return true end while p == 0 do j = j - 9 p = b[j] end if p == queen or p == slider then return true end
	slider = 4 * s j = i + 10 p = b[j] if p == king then return true end while p == 0 do j = j + 10 p = b[j] end
	if p == queen or p == slider then return true end j = i - 10 p = b[j] if p == king then return true end
	while p == 0 do j = j - 10 p = b[j] end if p == queen or p == slider then return true end j = i + 1 p = b[j]
	if p == king then return true end while p == 0 do j = j + 1 p = b[j] end if p == queen or p == slider then return true end
	j = i - 1 p = b[j] if p == king then return true end while p == 0 do j = j - 1 p = b[j] end if p == queen or p == slider then return true end
	return false
end
local function king(b)
	if b.s == 1 and b.wk then return b.wk end if b.s == -1 and b.bk then return b.bk end
	for _, i in ipairs(S) do if b[i] == 6 * b.s then return i end end
end
local function play(b, m)
	local c = table.clone and table.clone(b) or {} if not table.clone then for k, v in pairs(b) do c[k] = v end end
	c.bb64=nil c.a3=nil c.a4=nil c.units = nil c.index = nil c.nn = nil c.acc1 = nil c.acc2 = nil c.hash = nil c.base = nil c.phase = nil c.rooks = nil
	c.queens = nil c.ply = (b.ply or 0) + 1 local i, j, s = m[1], m[2], b.s c.s, c.e, c[i], c[j] = -s, 0, 0, m[3] and m[3] * s or b[i]
	if i == 25 or i == 95 or i == 21 or i == 28 or i == 91 or i == 98 then c[-i] = true end
	if j == 21 or j == 28 or j == 91 or j == 98 then c[-j] = true end
	c.prevPiece = A(b[i]) c.prevTo = j c.prevTake = b[j] ~= 0 or (b[i] == s and j == b.e)
	c.half = (c.prevTake or b[i] == s) and 0 or (b.half or 0) + 1
	if b[i] == 6 then
		c.wk = j
	elseif b[i] == -6 then c.bk = j end
	if b[i] == s then
		if j == b.e then c[j - 10 * s] = 0 end if A(i - j) == 20 then c.e = i + 10 * s end
	elseif b[i] == 6 * s and A(i - j) == 2 then c[j > i and i + 3 or i - 4] = 0 c[(i + j) / 2] = 4 * s end
	return c
end
local center = {} for _, i in ipairs(S) do center[i] = 7 - A(i % 10 - 4.5) - A(F(i / 10) - 5.5) end
local aligned, step, knightTo = {}, {}, {}
for _, h in ipairs(S) do
	local line, dir, jump = {}, {}, {} for _, q in ipairs(leaps[h]) do jump[q] = true end
	for k, row in ipairs(rays[h]) do for _, q in ipairs(row) do dir[q] = D[k] end end step[h], knightTo[h] = dir, jump
	for _, i in ipairs(S) do local f, r = A(i % 10 - h % 10), A(F(i / 10) - F(h / 10)) line[i] = f == r or f == 0 or r == 0 end aligned[h] = line
end
local function pinned(b, h, i, s)
	local d = step[h][i] if not d then return false end local j = h + d
	while b[j] == 0 do j = j + d end if j ~= i then return false end j = j + d while b[j] == 0 do j = j + d end
	return b[j] == -5 * s or b[j] == -((A(d) == 1 or A(d) == 10) and 4 or 3) * s
end
local function fork(b, s, p, j)
	if p == 1 then local a = j + 10 * s return (b[a - 1] or 0) * s <= -2 and (b[a + 1] or 0) * s <= -2 end if p ~= 2 then return false end
	local count, check = 0, false
	for _, k in ipairs(leaps[j]) do
		local victim = -b[k] * s
		if victim == 6 then
			check = true
		elseif victim >= 4 then
			count = count + 1
		elseif victim >= 2 then count = count + 0.5 end
	end
	return count >= 2 or check and count > 0
end
local function evasion(b, h, s)
	local targets = {} for _, j in ipairs(leaps[h]) do if b[j] == -2 * s then targets[j] = true return targets end end
	for j = h + 10 * s - 1, h + 10 * s + 1, 2 do if b[j] == -s then targets[j] = true return targets end end for k = 1, 8 do
		local d = D[k] local j = h + d while b[j] == 0 do j = j + d end
		if b[j] == -5 * s or b[j] == -s * (k <= 4 and 3 or 4) then for q = h + d, j, d do targets[q] = true end return targets end
	end
end
local function packMove(m) return m[1]+128*m[2]+16384*(m[3] or 0) end
local function unpackMove(id) local p=F(id/16384) return {id%128,F(id/128)%128,p>0 and p or nil} end
local function moves(b, tactical, one, inCheck, knownMove, checksOnly, forks, pool)
	local l, s, h = pool and pool.list or {}, b.s, king(b)
	if pool then if not l then l={} end pool.list=l l.any=nil if table.clear then table.clear(l) else for z=#l,1,-1 do l[z]=nil end end end if knownMove then l.any = true end local safe, discovered, unknown
	local targets = inCheck and evasion(b, h, s) local enemy = checksOnly and (s == 1 and b.bk or b.wk)
	local function add(i, j, p, double)
		local x, y = b[i], b[j] local ep = x == s and j == b.e local capture = y ~= 0 or ep
		if targets and i ~= h and not ep and not targets[j] then return end
		if l.any and (one or tactical and not capture and not p and not double) then return end
		if enemy and not discovered and not p and not ep then
			local pc = x * s
			if pc == 1 then
				if A(j + 10 * s - enemy) ~= 1 then return end
			elseif pc == 2 then
				if not knightTo[enemy][j] then return end
			elseif pc == 6 then
				if A(i - j) ~= 2 then return end
			else
				local d = step[enemy][j] if not d then return end local straight = A(d) == 1 or A(d) == 10
				if pc == 3 and straight or pc == 4 and not straight then return end
			end
		end
		if unknown then safe = i ~= h and (not aligned[h][i] or not pinned(b, h, i, s)) unknown = false end local ok
		if safe and not ep then
			ok = true
		elseif x == s * 6 and A(i - j) == 2 then
			local rook, mid = j > i and i + 3 or i - 4, (i + j) / 2 b[i], b[rook], b[mid], b[j] = 0, 0, s * 4, x ok = not hit(b, j, -s)
			b[i], b[rook], b[mid], b[j] = x, s * 4, 0, 0
		else
			b[i], b[j] = 0, x if ep then b[j - 10 * s] = 0 end ok = not hit(b, i == h and j or h, -s) b[i], b[j] = x, y if ep then b[j - 10 * s] = -s end
		end
		if not ok then return end l.any = true if one or tactical and not capture and not p and not double then return end
		local weight = capture and 10000 + 10 * (V[A(y)] or 100) - V[A(x)] or 0 if double then weight = weight + 7000 end
		if p then weight = weight + 12000 + V[p] end if x == s * 6 and A(j - i) == 2 then weight = weight + 75 end
		if A(x) < 5 then weight = weight + (center[j] - center[i]) * (A(x) == 2 and 9 or 5) end
		if A(x) > 1 and (b[j + 10 * s - 1] == -s or b[j + 10 * s + 1] == -s) then weight = weight - (capture and 5 * V[A(x)] or 110) end
		if A(x) == 3 and (i < 30 or i > 90) then weight = weight + 16 end
		if A(x) == 1 then
			if i % 10 == 4 or i % 10 == 5 then weight = weight + 9 end
			if not p and ((s == 1 and j > 80) or (s == -1 and j < 40)) then weight = weight + 1900 end
		end
		local index = #l + 1 local u = pool and pool[index]
		if u then u[1], u[2], u[3], u.w, u.y = i, j, p, weight, nil else u = { i, j, p, w = weight } if pool then pool[index] = u end end
		u.id=i+128*j+16384*(p or 0) u.threat=nil l[index] = u
	end
	local squares = b.units and b.units[s] or S for ix = 1, #squares do
		local i = squares[ix] if one and l.any then break end local p = b[i] * s
		if p > 0 then unknown = inCheck == false safe = false discovered = enemy and aligned[enemy][i] end
		if p == 1 then
			local a = i + 10 * s local promote = a < 30 or a > 90 local urgent = tactical and forks and (s == 1 and a >= 81 or s == -1 and a <= 38)
			if b[a] == 0 and (not tactical or not l.any or promote or forks) then
				if promote then for t = 5, 2, -1 do add(i, a, t) end else add(i, a, nil, urgent or forks and fork(b, s, 1, a)) end
				if F(i / 10) == (s == 1 and 3 or 8) and b[a + 10 * s] == 0 then add(i, a + 10 * s, nil, forks and fork(b, s, 1, a + 10 * s)) end
			end
			for j = a - 1, a + 1, 2 do if b[j] and (b[j] * s < 0 or j == b.e) then if promote then for t = 5, 2, -1 do add(i, j, t) end else add(i, j) end end end
		elseif p > 1 then
			if p == 2 or p == 6 then
				local jumps = p == 2 and leaps[i] or near[i] for k = 1, #jumps do
					local j = jumps[k]
					if b[j] * s < 0 then
						add(i, j)
					elseif b[j] == 0 then local double = forks and p == 2 and fork(b, s, 2, j) if not tactical or not l.any or double then add(i, j, nil, double) end end
					if one and l.any then return l end
				end
			else
				local rr = rays[i] for k = p == 4 and 5 or 1, p == 3 and 4 or 8 do
					local row = rr[k] for n = 1, #row do
						local j = row[n] if b[j] ~= 0 then if b[j] * s < 0 then add(i, j) end break end if not tactical or not l.any then add(i, j) end
						if one and l.any then return l end
					end
				end
			end
			if p == 6 and (not tactical or not l.any) and i == (s == 1 and 25 or 95) and not b[-i] and not hit(b, i, -s) then
				for t = -1, 1, 2 do
					local r = t == 1 and i + 3 or i - 4 if
						b[r] == 4 * s and not b[-r] and b[i + t] == 0 and b[i + 2 * t] == 0 and (t == 1 or b[i - 3] == 0) and not hit(b, i + t, -s)
					then
						add(i, i + 2 * t)
					end
				end
			end
		end
	end
	return l
end
local pst, files, advance = {}, {}, {} for p = -6, 6 do
	if p ~= 0 then
		local t, s = {}, p > 0 and 1 or -1 pst[p] = t
		for _, i in ipairs(S) do
			local r, f = s == 1 and F(i / 10) - 1 or 10 - F(i / 10), i % 10 local z = center[i] local v = V[A(p)]
			if A(p) == 1 then
				files[s * i] = s * f advance[s * i] = r
				v = v + z * 3 + r * 2 + ((f == 4 or f == 5) and r >= 4 and 16 or 0) - ((f == 4 or f == 5) and r == 2 and 14 or 0)
			elseif A(p) == 2 then
				v = v + z * 10 - ((f == 1 or f == 8) and 10 or 0)
			elseif A(p) == 3 then
				v = v + z * 5 - (r == 1 and 9 or 0)
			elseif A(p) == 4 then
				v = v + (r == 7 and 22 or 0)
			elseif A(p) == 5 then v = v + z end
			t[i] = s * v
		end
	end
end
local bits = {} for i = 31, 88 do if i % 10 > 0 and i % 10 < 9 then bits[i] = 2 ^ ((F(i / 10) - 3) * 8 + i % 10 - 1) end end
local function material(b, x, i, d)
	if x == 0 or A(x) == 6 then return end b.base = b.base + d * pst[x][i]
	if x == 1 then
		b.white = b.white + d * bits[i]
	elseif x == -1 then
		b.black = b.black + d * bits[i]
	else
		b.phase = b.phase + d * V[A(x)] if A(x) == 5 then b.queens[i] = d == 1 and x / 5 or nil end
		if x == 3 then
			b.wb = b.wb + d
		elseif x == -3 then
			b.bb = b.bb + d
		elseif A(x) == 4 then if d == 1 then b.rooks[i] = x / 4 else b.rooks[i] = nil end end
	end
end
local hashMod = 4503599627370496 local pieceHash, stateHash = {}, {} do
	local seed = 19349663
	local function random26() seed = (seed * 48271) % 2147483647 return seed % 67108864 end
	local function random52() return random26() * 67108864 + random26() end
	for p = -6, 6 do pieceHash[p] = {} for _, i in ipairs(S) do pieceHash[p][i] = p == 0 and 0 or random52() end end
	for i = 1, 3200 do stateHash[i] = random52() end
end
local function boardHash(b) local h = 0 for _, i in ipairs(S) do h = (h + pieceHash[b[i]][i]) % hashMod end return h end
local net1, net2 = {}, {} do
	local data = {
		0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
		0,0,0,0,0,0,0,0,0,0,0,0,-260,33,-143,-37,-127,-79,-240,-49,-73,-212,-24,-20,-170,-74,9,-27,79,-479,-182,-80,-347,52,-151,-216,
		-86,103,-212,-13,-167,-12,-170,-122,104,50,-119,-72,-125,22,107,3,-627,-133,-163,-60,-224,-195,57,-185,-222,-100,-148,-30,-77,-70,-282,-45,-126,-135,-134,-7,
		-84,92,-61,-155,-431,-126,-326,-127,-36,-79,-111,-209,-183,-99,59,-216,-192,-235,-237,-56,-10,36,20,-61,-153,-147,53,-164,-116,115,-261,119,-169,-107,-142,-26,
		-240,-79,34,-224,94,-188,-242,52,-70,-9,-97,-194,-72,-288,-107,-109,83,-97,-245,-171,-140,-77,-317,-149,-224,-177,-85,-110,-153,-271,-57,-316,-135,214,55,-149,
		-39,-70,-29,-113,-116,-161,-138,-98,-91,-71,115,-80,-139,-235,7,-16,103,-61,8,-216,-33,-20,48,-202,-120,-326,21,122,-62,21,-106,-560,61,29,-42,-341,
		-181,-264,238,-52,-71,-149,79,-305,48,-140,136,-85,212,-336,235,-210,-181,-2,-18,-366,-53,27,68,8,-52,-148,9,-207,66,172,-231,-260,-247,-295,74,-157,
		-101,-301,-76,-238,-90,39,-394,-318,-152,-55,-225,-113,-48,-580,10,-331,-63,-151,-61,-187,-188,-83,-88,9,-97,-264,-102,43,-263,-186,-24,-395,131,-78,-56,125,
		3,-150,-198,-122,-287,-133,-244,-77,-48,-216,42,-218,-182,-334,-43,-233,-103,83,-264,-374,-70,-195,-463,-135,-372,-212,-188,-306,-138,-181,-163,-256,-34,-52,-128,-1,
		-603,-521,-152,-173,-358,-273,-111,-82,-40,-74,-22,17,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
		0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,-5,-187,6,17,-163,-53,110,-165,-293,-372,-248,99,
		-44,-213,-127,51,-136,187,-119,75,109,-124,-46,151,-46,-178,-9,-16,-182,52,47,-3,-46,-63,-56,56,113,-184,-149,-329,-270,212,102,-14,58,30,-54,8,
		-36,-212,-88,82,-19,216,-133,-31,15,-78,172,34,37,-80,-79,-189,-20,168,30,-46,-98,-195,-205,-108,40,-228,-54,-368,68,-51,-26,14,100,-200,73,130,
		5,-109,-47,-133,-92,72,301,-173,-5,175,-214,44,150,34,43,-261,-287,-152,202,-203,-12,-410,79,182,99,49,126,-287,-110,-28,2,-138,-192,40,28,78,
		62,-98,-185,138,19,70,157,-150,-142,-123,-258,210,257,-214,23,-127,-230,78,218,-70,-119,-56,-275,141,113,-35,19,-58,-24,-38,-137,-43,-34,-228,35,-53,
		9,-78,-58,-249,159,-108,-55,-174,15,-141,155,-38,88,40,-33,-258,75,15,180,-18,81,46,-253,-83,-59,88,-40,-33,60,-32,-7,-150,52,-12,39,-44,
		-38,-171,2,82,69,-107,128,-70,-86,-99,47,-4,-35,66,85,-135,-186,-20,223,-64,-20,-98,2,-25,5,-199,281,44,-295,109,230,-120,246,139,-183,-22,
		23,-189,122,130,22,-64,263,-20,201,-101,-204,-79,88,-127,-34,-10,-96,65,196,78,149,2,70,13,-405,47,10,156,162,-42,183,-187,243,3,50,234,
		-293,-7,-36,-79,110,39,65,49,70,-76,105,-54,159,-3,37,88,-47,42,-49,-61,-96,40,106,-21,-89,-114,-38,-96,-74,36,-256,-158,-144,-186,-240,-100,
		347,-34,0,-203,-5,53,-289,48,-131,-86,94,-34,-162,-151,-241,-101,-1,-88,-183,33,-39,80,12,-48,-27,-217,-64,91,42,-81,60,111,73,29,59,-4,
		-407,165,-203,-100,-86,-199,-157,-266,-126,-135,20,-63,-114,9,-18,-44,-70,-57,-287,-138,-176,-103,-75,-88,-123,-57,-45,-104,11,-1,-204,-249,-80,-103,-236,-44,
		-21,-154,42,-46,-167,-33,-295,-58,-297,-142,-262,-149,17,214,-93,-14,31,-128,-109,-308,58,-33,43,17,317,-186,54,-420,-102,187,203,-138,-199,38,191,73,
		-144,-231,-34,39,-113,116,227,76,226,-198,-76,-228,115,0,7,18,23,18,525,154,163,265,-73,275,288,-211,321,-39,-135,41,432,6,147,-217,80,24,
		195,-72,45,206,-218,185,146,-99,128,-188,-172,226,193,121,35,-256,-72,114,303,-302,94,-294,-145,163,399,-156,151,-39,-355,184,199,31,215,-37,286,262,
		228,-156,-38,-35,145,52,298,-149,220,-100,-405,82,30,5,130,98,93,218,205,20,92,-74,-51,69,214,9,240,-93,-123,-19,203,188,-13,59,-58,-39,
		214,-73,177,-37,74,101,225,-326,154,32,156,293,218,-235,59,-22,-99,132,134,-7,-83,109,27,89,60,29,284,-292,-128,155,137,-39,-2,-53,-74,-6,
		81,-118,23,-62,3,109,200,-197,7,24,85,33,-68,74,-42,-33,-30,16,107,-157,260,-22,147,192,-14,-192,81,15,-125,201,73,75,233,-199,6,47,
		270,-281,-52,-84,6,134,23,10,156,148,-144,316,1,-20,145,178,209,65,57,20,116,4,-148,-99,378,-100,-41,-297,49,22,122,-265,-20,208,-110,-142,
		-156,177,15,-69,45,-107,318,-210,184,36,75,-80,-311,77,-30,110,94,-46,34,-57,60,53,-39,-50,53,-96,46,-34,55,47,-359,-12,-142,200,53,-178,
		65,30,170,91,120,94,245,-314,276,97,-66,90,-79,-27,-51,-33,-2,82,-20,-131,177,-101,1,104,137,11,155,-105,287,-56,37,64,-158,163,-91,-152,
		-358,-193,-96,-152,18,64,80,103,125,-81,-86,-33,57,-180,59,31,-22,46,-131,-49,26,0,-101,93,35,97,-62,92,67,110,-286,-172,-53,-139,-4,12,
		-240,-206,-10,115,55,-29,-253,-197,-64,-174,-42,-105,-257,-142,3,-35,-17,17,-233,-35,-94,29,-180,-135,-212,48,-70,-163,-109,-44,-262,-80,-165,-80,-208,-76,
		-210,126,-217,-284,124,-43,-287,119,-124,35,164,-176,-235,197,-64,-116,8,-147,-63,-29,-56,-32,15,-43,-177,-48,-34,114,-73,154,-166,-17,-40,-51,-57,-143,
		-344,47,-263,18,338,-198,-42,-169,-112,-15,-195,92,-277,97,-219,-201,-101,-117,-159,-27,-110,-34,1,-239,-223,38,-149,-15,278,-221,-334,-39,16,194,127,-187,
		-157,161,-93,78,79,168,-127,72,-175,-187,156,-36,37,-19,5,50,-180,82,-285,-156,55,-114,-68,-116,-70,-44,-95,-48,-144,-100,135,-19,15,-211,-252,59,
		-141,-7,-160,49,106,-147,-284,156,-156,133,61,-124,-164,-113,-85,-14,-40,225,-308,-152,-72,-18,-175,-100,12,118,152,66,29,88,-91,-208,-18,51,-219,139,
		66,-46,-73,93,130,-8,-113,103,-18,-53,-157,-115,-52,-18,10,146,161,-39,-239,77,23,55,67,139,-345,-50,55,8,16,-14,-110,-37,53,-74,-173,87,
		-126,-184,84,-154,-86,163,-133,-24,152,-32,14,103,-54,67,-34,82,26,-21,-248,100,-16,33,39,-120,-70,24,92,-125,-120,50,-287,49,-74,-24,38,48,
		-158,90,-48,43,-27,-102,-49,35,-86,-52,129,109,-73,37,-133,-296,-93,-73,37,-94,-22,94,-146,166,-33,60,-32,-13,-335,79,193,42,-3,150,-101,-13,
		-111,-8,-21,-9,-84,-113,180,-163,207,154,-26,10,-124,39,111,-128,-1,46,-9,-36,-17,-4,-45,-93,272,290,102,-31,170,150,44,29,-111,29,-76,-20,
		-177,-101,19,71,65,-114,-55,-117,-113,128,225,-337,-78,-86,82,76,-135,-41,-163,67,118,62,-102,-128,-61,-109,-44,-78,-153,-115,-154,-120,103,-52,-72,29,
		-213,-2,53,180,-53,-113,-21,-70,48,187,-60,-21,-47,214,-136,157,-3,-106,-23,25,191,96,69,-4,16,49,41,257,39,-120,18,250,-155,-152,-166,-85,
		173,-92,132,261,1,68,77,91,23,138,19,-20,121,184,-12,73,46,-30,24,174,-71,199,-89,-82,-274,-180,-87,-218,-149,58,-295,-281,-158,169,-63,-8,
		-230,-302,65,-24,-183,-150,-39,-122,-163,49,-122,-91,-130,-73,-135,51,11,32,-119,125,-31,-271,70,-21,-152,-156,-139,-73,-122,-11,-53,-130,22,-78,-25,48,
		-95,87,-65,60,-109,-45,-123,-63,36,-80,-55,-102,75,48,-75,74,16,-169,-75,-109,-34,6,-78,98,-137,226,76,53,-174,-105,14,80,44,-160,66,-17,
		-134,-54,-83,4,150,-70,158,-88,-36,27,41,-54,-343,-28,-75,-138,364,18,-43,-58,-156,115,-63,-44,1,-126,-139,-97,-293,-198,-187,215,-230,106,150,-112,
		-161,-220,-17,-37,-57,72,-177,123,-155,132,-86,-89,-15,-225,59,219,45,144,-44,-56,-22,-2,65,-118,-179,80,-95,78,-74,-88,-322,37,-45,-67,104,87,
		-97,-98,-174,118,-270,-64,-262,222,-180,-175,130,5,-263,-47,-64,-187,-53,14,-283,61,30,20,-50,-98,39,-109,-81,88,-101,59,-237,102,-91,167,139,7,
		-136,41,-87,35,38,-59,-196,-199,-235,111,135,92,-213,-34,36,-134,97,-76,-62,-16,-98,-60,146,-91,30,183,-39,52,-33,-95,48,-184,194,-55,180,92,
		-141,-19,-203,-111,-44,22,-215,200,-99,44,16,-170,-131,-184,-48,-137,-42,-62,14,204,146,-91,-63,-20,122,3,-75,-136,-290,-41,-16,56,72,9,-170,6,
		-10,-156,16,-34,-96,-51,101,171,69,206,62,-44,42,245,17,86,73,-10,-131,-62,-264,26,8,-56,45,326,7,-61,-26,-79,10,147,-45,-260,111,83,
		117,195,-130,148,-174,-19,121,-28,4,-25,-74,-1,-107,-133,-45,-219,-71,-129,41,-106,99,-45,59,-53,41,22,-27,181,-119,26,30,49,-115,63,-18,-69,
		-401,-166,-168,-102,-53,-18,-272,43,-167,46,-59,-74,180,84,-20,1,19,-44,1,-66,24,-76,45,18,-139,-145,16,-57,-122,32,-113,-82,-4,-51,-85,-14,
		-218,-115,-11,-18,-131,-7,-132,-61,-172,-50,79,-105,34,172,18,323,24,173,227,-315,243,133,-7,399,210,-106,298,152,-43,140,-296,35,50,-20,52,-13,
		259,-148,169,-300,-247,18,-50,154,-95,-243,-20,-10,192,119,265,44,-384,212,290,-378,-223,317,298,49,-168,-112,89,-7,71,-39,68,93,-88,-82,-19,-40,
		-53,32,132,95,8,3,-179,-32,-316,82,290,-179,-46,-20,-149,34,26,-287,-214,266,-177,83,-177,-38,24,-87,-195,117,360,96,-95,114,-82,30,152,178,
		130,132,17,22,-92,-55,-31,71,113,-189,96,-23,-95,61,-106,-119,-235,-86,-269,-116,-102,227,13,-11,145,-101,-91,-358,-22,55,-62,-55,18,-66,168,-118,
		-275,-40,6,12,184,-20,122,50,158,-189,-84,64,118,94,12,69,124,4,104,-51,-35,66,-117,-24,11,28,35,38,269,-41,5,112,9,-91,-105,26,
		-22,23,-66,87,-15,-30,41,-44,-62,-186,-46,-119,-9,-5,-4,-9,-75,-122,-118,-120,-64,-101,-22,-109,43,29,-74,35,38,10,12,-136,41,-58,-96,-7,
		88,36,120,195,-15,23,-29,32,43,-129,56,44,-66,-51,-72,-108,-92,26,26,91,5,52,70,-35,8,67,-31,-17,-37,-27,-123,-29,6,22,-28,2,
		-18,-141,8,-151,-9,-33,-108,-52,2,-47,-65,0,1,29,20,30,-22,1,76,84,22,48,21,0,-23,50,-17,-14,-217,10,15,-72,42,-1,40,-3,
		47,192,0,113,105,5,11,3,0,11,-8,-48,-33,-32,0,-38,0,0,7,101,2,13,13,0,5,-11,0,-46,-88,-27,-27,17,33,-2,1,35,
		0,61,0,32,0,0,-8,12,47,0,49,0,50,39,0,-16,1,2,56,70,0,39,61,0,-1,1,0,-1,0,0,-142,-238,0,-9,-43,0,
		-37,-78,0,-49,0,-41,0,12,0,13,0,0,0,89,0,-10,0,0,0,-21,0,-5,0,0,-1,-82,0,0,-1,0,0,0,0,0,0,0,
	}
	for p = -6, 6 do
		net1[p] = {} net2[p] = {}
		for _, i in ipairs(S) do
			local r = F(i / 10) - 2 local j = ((A(p) - 1) * 64 + (p > 0 and r or 7 - r) * 8 + i % 10 - 1) * 6 local s = p > 0 and 1 or -1
			net1[p][i] = p == 0 and 0 or s * (data[j + 1] + 65536 * data[j + 2] + 4294967296 * data[j + 3])
			net2[p][i] = p == 0 and 0 or s * (data[j + 4] + 65536 * data[j + 5] + 4294967296 * data[j + 6])
		end
	end
end
local function unit(x, b) local a, c = x + b, b - x return (a < 0 and 0 or a > 1 and 1 or a) - (c < 0 and 0 or c > 1 and 1 or c) end
local function residual(b)
	local q = math.min(1, b.phase / 6300) local x, y = b.acc1 + 140739635871744, b.acc2 + 140739635871744 local z = 0
	if b.phase < 1750 then
		z = z + 80.115913 * unit((x % 65536 - 32768) / 1024, -0.2750481 + q * 0.7368256)
		z = z + 127.160736 * unit((F(x / 65536) % 65536 - 32768) / 1024, 0.3194700 + q * -1.0739839)
		z = z + 83.643295 * unit((F(x / 4294967296) - 32768) / 1024, -0.6748459 + q * 0.5407244)
		z = z + 111.269234 * unit((y % 65536 - 32768) / 1024, -0.2690572 + q * -0.4289946)
		z = z + 132.851166 * unit((F(y / 65536) % 65536 - 32768) / 1024, -0.3267511 + q * -0.7002041)
		z = z + 87.276291 * unit((F(y / 4294967296) - 32768) / 1024, -0.6859649 + q * 0.3718528)
		return math.max(-160, math.min(160, z))
	end
	z = z + 46.115913 * unit((x % 65536 - 32768) / 1024, -0.2750481 + q * 0.7368256)
	z = z + 54.160736 * unit((F(x / 65536) % 65536 - 32768) / 1024, 0.3194700 + q * -1.0739839)
	z = z + 61.643295 * unit((F(x / 4294967296) - 32768) / 1024, -0.6748459 + q * 0.5407244)
	z = z + 129.269234 * unit((y % 65536 - 32768) / 1024, -0.2690572 + q * -0.4289946)
	z = z + 54.851166 * unit((F(y / 65536) % 65536 - 32768) / 1024, -0.3267511 + q * -0.7002041)
	z = z + 20.276291 * unit((F(y / 4294967296) - 32768) / 1024, -0.6859649 + q * 0.3718528)
	return math.max(-160, math.min(160, z))
end
-- LC12: signed piece-square accumulator, 4 threat features, paired clipped activations.
local Brain={useExperience=true,baseWeights={0,0,0,0,0,0},budget=.00165,games=0,samples=0,delta={0,0,0,0,0,0},contempt=0} do
local weights={
27,-4,-7,-41,0,-5,-8,5,6,-16,-14,-7,11,9,-20,-17,11,24,0,-10,17,-5,11,24,10,1,11,-10,-3,-9,-3,-7,-3,-6,1,1,5,22,-24,20,-4,-19,-3,1,16,-16,3,2,
-225,-82,-136,-104,-203,-88,98,-95,-78,-96,36,-140,-77,-42,-164,-178,34,-216,-4,85,-107,-70,-13,-118,104,95,-52,27,69,-212,-136,-128,9,-206,-39,55,20,-65,-8,161,42,-93,-74,37,-67,-56,-13,-227,
-97,-182,-239,-115,104,-153,-180,-158,-38,-74,-164,-44,-50,-66,115,-129,-390,-18,32,2,-26,-2,-108,-206,-192,-94,-195,32,-176,0,-108,60,88,24,-79,-164,-34,-88,-47,-54,27,53,-189,-187,-226,-85,-14,-1,
-189,-38,-108,-91,-271,-98,-162,-229,-247,-243,-203,-41,-104,-36,-121,-97,-136,106,-171,-38,-172,-118,-77,-40,-117,-191,-44,-105,-40,-92,-131,-61,-80,-104,-153,-67,-85,181,7,-149,-53,-281,-67,-71,-83,-176,-159,-67,
-50,-200,-48,-88,-90,1,-159,52,-51,-47,-156,-134,-67,-43,-107,-22,-310,42,-209,-104,-82,-208,-182,-11,-137,-198,-5,-196,-151,-160,-275,-322,-15,-198,81,182,48,-32,12,-13,-1,-47,-102,27,-106,85,-93,-63,
-54,-100,-91,-172,-243,-45,-108,-99,-81,-71,-218,-147,43,121,-20,177,-23,27,-194,2,-122,-119,6,-175,-8,-12,36,-5,-3,-24,47,-94,18,113,171,122,-181,-204,110,-193,113,-84,-198,-110,-251,-54,-209,-104,
-407,-389,-393,-307,-351,-334,-198,-272,-269,-114,-350,-316,-307,-301,-221,-223,-208,-199,-410,-410,-135,-361,-275,-283,-92,-144,-172,-76,-176,-292,-38,70,-64,7,-86,-131,-182,-239,-349,-227,-405,-369,-213,-140,-191,-297,-137,-259,
-3,20,-5,25,-18,9,-20,7,24,-25,-13,4,-3,-21,18,1,20,5,-18,-7,21,-21,-7,9,16,13,-23,32,-3,0,0,-4,-15,-5,20,-21,-37,8,5,11,27,-11,3,8,19,16,-13,-21,
-312,-386,-364,-263,-289,-410,-21,-55,87,-137,-96,196,-161,-36,-105,-42,-16,-101,-128,-24,14,-25,-6,-107,-7,-21,-117,74,-57,-171,68,161,305,-111,302,283,23,-17,34,26,36,27,-85,-173,-145,-213,50,-183,
0,-31,-258,44,-97,-21,-34,53,61,59,-29,-74,41,-42,194,-21,-73,8,66,-43,88,-52,-66,-30,41,-23,38,-108,82,23,20,252,145,96,-136,222,-33,94,19,55,-80,48,-76,-55,49,-276,-75,40,
-38,96,53,42,18,-37,237,83,169,45,33,52,75,-46,27,-53,209,97,223,246,149,169,201,67,-38,-7,26,19,141,1,-15,-27,83,11,60,138,150,230,254,160,237,76,-205,-82,-16,-147,23,-72,
13,-184,-86,-139,74,-81,-56,45,40,-8,100,284,134,319,179,243,99,175,26,-49,36,-139,16,147,88,147,28,36,33,-21,-73,-126,119,-148,148,95,-196,6,51,0,-50,19,0,-8,-232,-45,25,37,
-95,-32,-18,-14,27,5,46,8,146,109,-25,-81,117,49,80,95,-136,175,-67,104,109,22,32,146,-1,-99,108,-19,172,61,156,157,129,78,268,97,30,40,85,-2,265,50,24,159,73,161,114,-28,
-165,-97,0,52,61,-60,67,45,64,-11,230,113,-185,-16,-83,-190,42,-60,-181,-132,19,-135,189,-19,140,167,111,187,192,122,59,80,8,97,-11,-25,-45,-131,-60,5,15,49,109,42,184,192,-92,224,
-124,-47,-194,-210,-62,-42,56,-32,30,54,-52,-13,-12,-75,34,216,215,210,-31,68,123,-27,60,-20,269,153,188,248,165,29,-152,11,-35,-32,-63,-90,98,83,15,22,125,-92,410,410,405,410,410,410,
240,96,135,75,325,198,-134,-158,-91,-245,-89,-102,-34,-166,-169,-166,-290,-221,-238,-79,85,-126,-9,125,263,235,331,212,229,308,-260,-200,-290,-161,-343,-236,-228,-249,-338,-246,-318,-281,38,-22,-37,-90,-255,-91,
179,-54,356,49,406,405,-62,56,97,194,182,41,75,-72,89,-80,40,183,-107,-64,-74,58,-73,1,59,52,105,65,259,215,42,-46,99,-60,87,117,69,97,267,247,37,310,-164,-157,-63,-123,-393,-343,
104,8,67,103,363,-36,51,60,192,-88,246,218,-27,89,73,130,97,25,-58,-34,112,-2,43,123,87,132,101,145,167,227,298,146,173,272,128,163,90,40,197,89,207,207,34,-26,207,25,253,73,
-63,36,59,4,33,240,38,68,264,-53,165,231,190,38,270,156,252,131,99,-41,194,102,137,96,111,48,119,39,-75,116,92,117,144,131,247,186,73,180,195,184,287,2,6,-147,91,-66,63,108,
1,-47,-142,-100,-107,128,-59,-137,-2,5,76,-34,76,48,247,88,17,135,201,141,110,173,260,215,72,158,225,165,329,97,76,40,195,63,202,101,33,85,213,-124,156,208,-89,4,127,59,237,147,
78,22,186,-12,70,84,98,51,210,72,155,112,198,106,188,-49,409,265,101,29,82,118,19,144,55,20,275,10,122,60,3,-76,175,59,-18,115,15,-147,116,-3,62,173,73,-12,103,-3,26,63,
48,52,169,-64,263,95,8,124,121,226,223,18,-118,-67,30,-215,-18,65,-7,54,-29,9,135,-19,-133,-239,-189,-238,-352,-97,165,129,12,-2,97,98,31,-26,100,-82,5,-64,95,37,147,62,101,184,
155,90,33,174,-142,71,-78,77,121,110,20,109,130,160,61,201,-154,-18,-233,-235,-62,-238,-152,-131,160,206,125,271,-95,-195,104,102,242,120,165,161,140,5,-44,79,-15,104,-104,-94,-163,-53,51,-206,
-63,-12,-76,-190,-79,73,122,225,199,238,62,15,-31,-114,-260,8,-245,-153,-86,-67,-63,-77,-223,-76,31,9,-26,-57,61,81,-393,-359,-410,-388,-410,-410,-258,-133,-2,-221,28,-14,24,46,312,33,271,225,
-4,-109,-131,-218,-98,41,-184,-14,-116,-41,-136,-153,-87,-6,-90,-61,-130,2,42,-52,-56,41,-114,-59,-140,-122,-33,-81,-99,-88,-31,-15,-31,-1,-59,-223,37,-74,47,-95,-95,-39,-181,-120,-114,-206,-18,-82,
-76,-257,-164,-46,-232,-388,62,20,-74,80,103,84,38,-52,46,48,84,161,67,1,-6,-12,-160,106,-31,-36,64,-128,17,-184,37,99,126,176,14,-11,-87,-120,-90,-10,-86,-156,-134,-181,-165,-164,-57,-158,
154,119,-2,116,18,-16,-196,-66,-196,-182,-240,-112,-69,-87,-199,-122,-177,-54,100,-124,-59,-91,-12,-39,76,25,-104,-80,-203,-53,28,98,107,10,177,113,128,22,-71,114,37,268,-173,-56,254,-85,181,0,
-82,-102,-170,-41,-144,-190,97,13,83,94,100,82,-157,-130,-349,-187,-333,-302,-130,-18,-69,-249,-70,-148,-72,99,-123,-205,-25,-245,-100,-244,-83,-295,-74,-66,-17,-181,-156,-143,-163,62,-198,-149,-263,-301,-318,-352,
-85,44,131,-77,-18,122,-105,-113,-160,-294,-98,-36,-119,-145,-156,-93,-150,-102,0,-4,-108,-15,-177,-41,-50,-17,-59,53,11,-8,-66,-53,-89,-83,-203,-53,-15,64,-58,179,42,-16,-31,-79,136,-136,72,127,
-82,-34,1,-103,31,-34,-181,-125,-80,-155,-195,-73,-257,-68,-82,62,74,-22,-161,-221,-298,-9,-277,-195,58,21,-217,19,-35,-226,-19,-44,-43,-125,105,-47,-15,0,10,-67,-21,-147,21,36,66,-33,67,-6,
-212,-230,-75,-227,-109,-72,58,53,268,236,49,-12,-253,-107,-17,-256,-98,-92,-62,-149,-229,-86,-200,-166,62,87,34,-28,-19,-88,-68,-101,-126,-52,-86,-123,-75,-21,5,34,137,139,-48,-158,-175,-122,-123,-248,
17,-49,57,33,-46,-103,-148,-280,-329,-330,-393,-304,91,79,195,155,16,-34,-98,-130,-157,-212,-129,-112,25,66,-11,-41,81,-164,-219,-267,-409,-269,-410,-365,-171,-226,-287,-85,-245,-249,-118,-51,-96,-36,-62,-163,
-158,0,-92,-55,-61,-182,-95,-117,-190,6,-16,-168,-178,39,20,15,-149,-103,-252,-185,-119,-189,-218,-101,-84,-31,-107,-53,-125,-410,-85,-117,-377,-317,-266,-217,0,-23,-5,-153,-224,-176,-142,-252,-93,-179,-22,-32,
-283,-310,-357,-387,-404,-285,-158,-2,-54,7,-62,-142,-223,-206,-140,-61,-168,-94,-233,-190,-124,-111,-14,-146,-25,-144,-148,-216,-81,-70,-225,-296,-259,-97,-196,-208,-9,-198,-160,-190,-151,-410,-95,-185,-323,-93,-258,-184,
67,102,-223,-194,-242,-170,-77,-133,-82,-32,-149,-162,-106,-4,18,-31,-39,-105,-101,-88,-159,-36,-46,-145,41,206,-118,-27,-48,-71,-21,-166,-101,23,-55,-81,-147,-29,-185,-47,-249,-120,-122,-52,-131,48,25,106,
-342,-183,-321,-232,-304,-410,136,6,-1,93,-121,67,-73,-231,-205,-197,-327,-220,-138,-25,-201,2,-92,-134,90,35,-149,-64,-20,-155,-106,-36,-190,55,-44,-237,18,-181,-105,-77,-39,-118,233,59,-42,98,-95,-46,
-46,83,-151,-97,30,8,-272,-132,-314,-159,-211,-211,-119,-15,21,-17,-15,6,77,-136,-264,-16,-39,-84,-118,-121,-186,23,-401,-325,-80,-225,-126,-154,-270,-293,-180,-165,-88,-78,-130,-280,129,-145,-3,223,-180,-66,
-122,-24,-155,-77,10,-17,-352,-409,-273,-391,-334,-186,-290,-166,-190,-271,-182,-253,-194,-153,-78,-59,-141,-128,-76,17,-8,-129,33,-121,-301,-356,-375,-306,-339,-410,-81,-82,172,-93,66,19,99,-7,-7,-3,-162,53,
135,-41,-117,74,-61,3,-181,-156,-256,-128,-251,-334,-87,124,-171,-16,-303,24,-329,-388,-187,-359,-220,-130,1,-3,-62,51,-73,0,263,145,93,108,165,71,-106,-127,-126,-179,-192,-80,-138,-101,-136,-20,-191,-78,
44,-64,-187,-88,33,-69,-118,-79,-32,-83,-17,-79,98,-53,61,130,123,139,-410,-410,-410,-408,-410,-410,190,249,232,225,309,161,56,-28,-176,-145,-22,-39,-137,-219,-180,-72,-172,-169,46,42,78,66,56,-123,
-143,-75,5,-80,167,-89,89,73,158,104,85,173,-18,10,198,-19,270,51,-124,-10,-11,-176,17,19,-120,-52,-22,-81,68,131,25,-79,-43,51,43,-84,98,73,67,164,8,27,117,113,-12,62,20,16,
86,32,23,-41,158,4,-126,6,302,41,199,-256,-88,-56,-53,-32,-267,-174,68,-80,-39,-23,-45,-135,60,97,-83,-40,-202,105,-111,-21,-127,-56,107,-119,72,17,0,-131,-66,83,16,-3,2,58,131,148,
-121,-246,-269,-313,-269,-204,-110,-103,-39,-17,-77,-67,99,-54,48,32,-24,118,60,13,-131,8,-109,60,-112,-158,-32,-201,-82,3,-25,46,-57,36,69,-120,77,56,-6,-35,48,-206,160,147,63,81,-35,130,
-73,-122,-220,-176,-172,-258,21,84,153,48,-35,145,-141,-108,51,104,-199,-203,-109,-148,-169,-102,-235,-175,-106,-126,-151,-102,-234,-100,23,-77,-282,57,-110,-213,141,86,29,175,33,-25,137,280,277,248,223,212,
-255,-243,-261,-268,-399,-382,-201,-184,-210,-142,-180,-201,-50,-50,-194,-21,-147,-67,-222,-229,-359,-111,-360,-211,30,8,-71,26,61,11,-133,-53,-67,-60,-78,-120,4,-1,-206,7,-33,-124,-338,-324,-410,-360,-369,-403,
-151,-136,-175,-93,-178,-190,74,-3,-136,42,-148,-168,-13,-22,-10,-20,-34,17,126,115,-24,47,74,7,-274,-333,-316,-339,-410,-336,147,123,37,87,150,90,-4,-19,38,20,-26,25,-187,-191,14,-204,-196,-106,
-48,-138,-216,-46,-165,-183,410,410,410,410,410,410,243,244,307,236,274,295,-68,-62,-32,-88,25,78,-12,-32,-39,-47,2,6,-7,2,-36,28,1,-5,8,-4,-11,13,1,-10,11,7,6,-4,17,-14,
13,24,-14,4,-28,1,181,212,264,213,274,256,160,279,315,203,236,267,-22,9,-5,-24,-3,-8,-17,-6,13,-15,-6,-22,-7,21,8,-11,-9,19,-2,-8,18,-6,-11,7,-20,-6,-11,3,-1,29,
}
local biases,phaseW,head={-0.0727709,0.1177728,0.270658,-0.07816452,0.2716729,0.1796283},{-0.2874914,-0.4265517,0.292175,-0.3584796,0.2666871,0.3123413},{46.49324,46.30195,44.78374,47.16123,45.58632,45.66782}
local pressure={{-0.05988776,-0.08893014,-0.05592823,-0.09591833,-0.06979082,-0.02712454},{-0.2966886,-0.250312,-0.4559441,-0.3229709,-0.3562639,-0.4465295},{-0.1675066,-0.1585909,-0.1511609,-0.1248935,-0.1257678,-0.1100923},{-0.2241342,-0.4630233,-0.4783753,-0.2466059,-0.434259,-0.3459078}}

local lo,hi,mask,half,forward,back={},{},{},{},{},{}
for _,i in ipairs(S) do local k=(F(i/10)-2)*8+i%10-1 mask[i]=2^(k%32) half[i]=k<32 and 0 or 1 end
for p=-6,6 do
	lo[p]={} hi[p]={}
	for _,i in ipairs(S) do
	local s=p>0 and 1 or -1 local r=F(i/10)-2 local j=((A(p)-1)*64+(p>0 and r or 7-r)*8+i%10-1)*6
	lo[p][i]=p==0 and 0 or s*(weights[j+1]+65536*weights[j+2]+4294967296*weights[j+3])
	hi[p][i]=p==0 and 0 or s*(weights[j+4]+65536*weights[j+5]+4294967296*weights[j+6]) end
end
-- Each pair of 32-bit lanes represents 64 squares. Pawn diagonals stay separate so overlapping attacks survive removal.
local function piece(b,p,i,sign)
	if p==0 then return end b.a3=b.a3+lo[p][i]*sign b.a4=b.a4+hi[p][i]*sign local bb=b.bb64 local j=2*(p+6)+half[i]+1 bb[j]=bb[j]+sign*mask[i]
	if p==1 or p==-1 then
	local offset=p==1 and 27 or 31 local a=i+10*p-1 if mask[a] then local h=offset+half[a] bb[h]=bb[h]+sign*mask[a] end
	a=a+2 if mask[a] then local h=offset+2+half[a] bb[h]=bb[h]+sign*mask[a] end
	end
end
function Brain.init(b) b.a3,b.a4,b.bb64=0,0,{} for i=1,34 do b.bb64[i]=0 end for _,i in ipairs(S) do if b[i]~=0 then piece(b,b[i],i,1) end end end
function Brain.change(b,m,d)
	local i,j,x,y=m[1],m[2],m.x,m.y local s=x>0 and 1 or -1 piece(b,x,i,-d) piece(b,m[3] and s*m[3] or x,j,d) if y~=0 then piece(b,y,j,-d)
	elseif A(x)==1 and j==m.ep then piece(b,-s,j-10*s,-d)
	elseif A(x)==6 and A(j-i)==2 then piece(b,4*s,j>i and i+3 or i-4,-d) piece(b,4*s,(i+j)/2,d) end
end
local band=bit32 and bit32.band
function Brain.pawn(b,i,s)
	if not band or not b.bb64 then return b[i-10*s-1]==s or b[i-10*s+1]==s end local k=(s==1 and 27 or 31)+half[i]
	return band(b.bb64[k],mask[i])~=0 or band(b.bb64[k+2],mask[i])~=0
end
local function danger(b,k,s)
	local v=0
	for _,i in ipairs(near[k]) do if b[i]==0 and (Brain.pawn(b,i,-s) or hit(b,i,-s)) then v=v+2 end if b[i]==s then v=v-1 end if b[i+10*s]==-s then v=v+3 end end
	return v
end
function Brain.score(b,params,out)
	if b.phase<1200 then return 0 end local t1,t2,t3,t4=0,0,0,0
	for s=-1,1,2 do
	for _,i in ipairs(b.units[s]) do
	local p=A(b[i])
	if p>1 and p<6 and hit(b,i,-s) then
	local defended=hit(b,i,s) if p<4 then if defended then t1=t1+s else t2=t2+s end elseif defended then t3=t3+s else t4=t4+s end end end end
	local q=math.min(1,b.phase/6300) local total=0 local value=b.a3+140739635871744
	for j=1,6 do
	if j==4 then value=b.a4+140739635871744 end
	local x=(value%65536-32768)/1024+pressure[1][j]*t1+pressure[2][j]*t2+pressure[3][j]*t3+pressure[4][j]*t4 value=F(value/65536)
	local z=unit(x,biases[j]+q*phaseW[j]) if out then out[j]=z end total=total+z*(head[j]+params[j]) end
	if b.phase>3500 then total=total+.65*(danger(b,b.bk,-1)-danger(b,b.wk,1)) end
	return math.max(-85,math.min(85,total))
end
end
local function wipe(t) if table.clear then table.clear(t) else for k in pairs(t) do t[k]=nil end end return t end

local function prepare(src)
	local b = {
		units = { [1] = {}, [-1] = {} }, index = {}, acc1 = 0, acc2 = 0, base = 0, white = 0, black = 0, wb = 0, bb = 0, phase = 0, rooks = {},
		queens = {},
	}
	for k, v in pairs(src) do
		if
			type(k) == "number" or k == "s" or k == "e" or k == "ply" or k == "half" or k == "limited"
			or k == "assumed" or k == "prevTo" or k == "prevTake" or k == "prevPiece"
		then
			b[k] = v
		end
	end
	for _, i in ipairs(S) do
		local p = b[i]
		if p ~= 0 then b.acc1 = b.acc1 + net1[p][i] b.acc2 = b.acc2 + net2[p][i] local u = b.units[p > 0 and 1 or -1] u[#u + 1] = i b.index[i] = #u end
		if p == 6 then
			b.wk = i
		elseif p == -6 then
			b.bk = i
		elseif p ~= 0 then material(b, p, i, 1) end
	end
	b.hash = boardHash(b) Brain.init(b)
	return b
end
local function pawnData(b, ctx)
	local hash = (b.white % 2039 + 37 * (b.black % 2029)) % 2048 local data = ctx and ctx.pawns[hash]
	if data and data.w == b.white and data.b == b.black then ctx.pawnHits = ctx.pawnHits + 1 return data end local count,front,list
	if ctx then
	count=data and wipe(data.count) or {} ctx.front=ctx.front or {} ctx.pl=ctx.pl or {} front=wipe(ctx.front) list=wipe(ctx.pl)
	else count,front,list={},{},{} end for i = 31, 88 do
		local x = b[i]
		if x == 1 or x == -1 then
			local f = files[x * i] count[f] = (count[f] or 0) + 1 if x == 1 then front[f] = front[f] or i else front[f] = i end list[#list + 1] = i
		end
	end
	local structure, pass, passed = 0, 0, data and wipe(data.passed) or {} local weak = ctx and wipe(ctx.weak) or {}
	for _, i in ipairs(list) do
		local x = b[i] local f, r = files[x * i], advance[x * i] local l, right = f - x, f + x
		local v = -(count[f] - 1) * 16 local supported = b[i - 10 * x - 1] == x or b[i - 10 * x + 1] == x
		if not count[l] and not count[right] then
			v = v - 14
		elseif supported then
			v = v + 10
		elseif b[i - 1] == x or b[i + 1] == x then v = v + 4 end
		if not supported then
			local stop = i + 10 * x local behind = (b[stop + 10 * x - 1] == -x or b[stop + 10 * x + 1] == -x) if behind then v = v - 9 end
			if behind or not count[l] and not count[right] then
				local wing = i % 10 <= 4 and x or 2 * x if not weak[wing] and weak[i % 10 <= 4 and 2 * x or x] then v = v - 12 end weak[wing] = true
			end
		end
		local a, c, d = front[-l], front[-f], front[-right]
		if not (a and (a - i) * x >= 9 or c and (c - i) * x >= 9 or d and (d - i) * x >= 9) then
			passed[#passed + 1] = i local extra = (r - 1) ^ 2 pass = pass + extra * x if supported then v = v + r * 2 end
			if r >= 6 then v = v + (r - 5) * 12 end
		end
		structure = structure + x * v
	end
	data=data or {} data.w,data.b,data.count,data.structure,data.pass,data.passed=b.white,b.black,count,structure,pass,passed
	if ctx then ctx.pawns[hash] = data end
	return data
end
local function royal(b, i, s, eg)
	local f = i % 10 if eg == 1 then return center[i] * 10 end local v = -center[i] * 8
	if eg < 0.8 then for _, q in ipairs(near[i]) do if b[q] == -s or b[q] == -2 * s then v = v - 18 end end end
	local rank = s == 1 and F(i / 10) - 1 or 10 - F(i / 10)
	if rank >= 3 then
		local cover = 0 for _, j in ipairs(near[i]) do if b[j] == s then cover = cover + 1 end end
		v = v - 14 * (rank - 2) - math.max(0, 3 - cover) * 14
	end
	if (s == 1 and i < 30 or s == -1 and i > 90) and (f <= 3 or f >= 7) then
		v = v + 24 for j = i + 10 * s - 1, i + 10 * s + 1 do
			if b[j] == s then
				v = v + 9
			elseif b[j] and b[j + 10 * s] ~= s then
				v = v - 24
			elseif b[j] then v = v - 3 end
			if b[j + 10 * s] == -s then v = v - 14 end if b[j] == -s then v = v - 22 end if b[j + 10 * s] == -s * 2 then v = v - 20 end
			if b[j] == -s * 4 or b[j] == -s * 5 then v = v - 38 end
		end
	end
	return v + (center[i] * 10 - v) * eg
end
local distance = {}
for _, i in ipairs(S) do local d = {} for _, j in ipairs(S) do d[j] = math.max(A(i % 10 - j % 10), A(F(i / 10) - F(j / 10))) end distance[i] = d end
local function race(b, pawns)
	local delta = 0
	for _, i in ipairs(pawns.passed) do
		local s = b[i] local us, them = b.wk, b.bk if s < 0 then us, them = them, us end
		local endSq = (s == 1 and 90 or 20) + i % 10 local left = distance[i][endSq] local push = i + s * 10
		local adv = 7 - left local bonus = (distance[them][push] - distance[us][push]) * adv * 2
		if b[push] ~= 0 then
			bonus = bonus - adv * 6
		else
			local free = true for j = push, endSq, 10 * s do if b[j] ~= 0 then free = false break end end
			if free then
				local tempos = math.min(5, left) + (s == b.s and 0 or 1)
				if b.phase == 0 and distance[them][endSq] > tempos then
					bonus = bonus + 280 + adv * 21
				elseif left <= 3 then bonus = bonus + adv * 6 end
			end
		end
		for j = i - 10 * s, (s == 1 and 21 or 98), -10 * s do if b[j] ~= 0 then if A(b[j]) == 4 then bonus = bonus + (b[j] == 4 * s and 22 or -25) end break end end
		delta = delta + s * bonus
	end
	return delta
end
local function cover(b, k, s)
	local v = 0 for j = k + 10 * s - 1, k + 10 * s + 1 do
		if b[j] then if j == k + 10 * s and b[j] ~= s then v = v - 26 end if b[j] == s then v = v + 11 elseif b[j + 10 * s] ~= s then v = v - 20 end end
	end
	return v
end
local kpkRows, kpkIndex =
	(table.concat({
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
	})), (table.concat({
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
	if b.phase ~= 0 then return end local pawn for i = 31, 88 do if b[i] == 1 or b[i] == -1 then if pawn then return end pawn = i end end
	if not pawn then return 0 end local s = b[pawn] local reflect = pawn % 10 >= 5
	local function cell(i) local r = F(i / 10) - 2 local f = i % 10 - 1 return (s == 1 and r or 7 - r) * 8 + (reflect and 7 - f or f) end
	local p = cell(pawn) local x = cell(s == 1 and b.wk or b.bk) local y = cell(s == 1 and b.bk or b.wk)
	local index = (((F(p / 8) - 1) * 4 + p % 8) * 2 + (s == b.s and 0 or 1)) * 512 + x * 8 + F(y / 8)
	local i, j = string.byte(kpkIndex, index * 2 + 1, index * 2 + 2)
	local d = string.byte(kpkRows, ((i - 35) * 56 + j - 35) * 8 + y % 8 + 1) - 48 if d == 0 then return 0 end
	return (826 - d) * s * b.s
end
local majorProbe do
	local data = table.concat({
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
	function majorProbe(b, n)
		if b.white ~= 0 or b.black ~= 0 or (b.phase ~= 510 and b.phase ~= 950) then return end
		local q = b.phase == 950 local p, s = next(q and b.queens or b.rooks) if not p then return end
		local a = s == 1 and b.wk or b.bk local z = s == 1 and b.bk or b.wk
		if not q and not b[-a] and not b[-p] and a == (s == 1 and 25 or 95) and (p == a + 3 or p == a - 4) then return end
		local fx, fy = a % 10 > 4, a >= 60 local x, y = a % 10 - 1, F(a / 10) - 2 if fx then x = 7 - x end
		if fy then y = 7 - y end local swap = x > y if swap then x, y = y, x end
		local function code(i) local f, r = i % 10 - 1, F(i / 10) - 2 if fx then f = 7 - f end if fy then r = 7 - r end return swap and f * 8 + r or r * 8 + f end
		local index = (((q and 10 or 0) + y * (y + 1) / 2 + x) * 64 + code(p)) * 128 + 2 * code(z) + (s == b.s and 1 or 2)
		local d = data:byte(index) - 49 if d < 0 or d > 0 and (b.half or 0) + d > 100 then return 0 end
		return s * b.s * (100000 - n - d)
	end
end
local centralSquares = { 44, 45, 54, 55, 64, 65, 74, 75 }
local function evaluateRaw(b, ctx)
	if b.phase == 0 then local solved = kpk(b) if solved then return solved end end
	local pawns = pawnData(b, ctx) local eg = math.min(1, math.max(0, (4100 - b.phase) / 2500))
	local val = b.base + pawns.structure + pawns.pass * (2 + 3.5 * eg)
	if #pawns.passed > 0 then
		if eg > 0.15 then val = val + race(b, pawns) * eg end
		for _, q in ipairs(pawns.passed) do
			local s = b[q] local rank = advance[s * q]
			if rank >= 5 and b[q + 10 * s] == 0 then
				local bonus = (rank - 4) ^ 2 * 13 if b[q - 10 * s - 1] == s or b[q - 10 * s + 1] == s then bonus = bonus + 18 end val = val + bonus * s
			end
		end
	end
	if b.wb >= 2 then val = val + 32 end if b.bb >= 2 then val = val - 32 end
	for i, s in pairs(b.rooks) do
		local f = s * (i % 10)
		if not pawns.count[f] then val = val + s * (pawns.count[-f] and 15 or 28) if A(i % 10 - (s == 1 and b.bk or b.wk) % 10) <= 1 then val = val + s * 13 end end
	end
	for q, s in pairs(b.queens) do
		local h = s == 1 and b.bk or b.wk local d = distance[h][q]
		if d <= 4 then
			local danger = (5 - d) * 7 local front = h - 10 * s if b[front] ~= -s then danger = danger + 8 end
			if d <= 3 then
				for target = front - 1, front + 1 do
					if b[target] and step[q][target] then
						local dir = step[q][target] local j = q + dir while j ~= target and b[j] == 0 do j = j + dir end
						if j == target and b[target] * s <= 0 then danger = danger + 9 end
					end
				end
			end
			val = val + s * danger
		end
	end
	val = val + royal(b, b.wk, 1, eg) - royal(b, b.bk, -1, eg)
	if b.phase >= 1750 then
		if b.wk < 30 and (b.wk <= 23 or b.wk >= 27) then val = val + cover(b, b.wk, 1) end
		if b.bk > 90 and (b.bk <= 93 or b.bk >= 97) then val = val - cover(b, b.bk, -1) end
	end
	for _, i in ipairs(centralSquares) do
		local p = b[i] if p == 1 or p == -1 then val = val + p * (8 + advance[p * i] * 2) * (1 - eg * 0.5) end
		if p == 2 or p == -2 then
			local side = p > 0 and 1 or -1 if
				(b[i - 10 * side - 1] == side or b[i - 10 * side + 1] == side) and b[i + 10 * side - 1] ~= -side and b[i + 10 * side + 1] ~= -side
			then
				val = val + side * 14
			end
		end
	end
	for i, side in pairs(b.rooks) do
		if eg > 0.25 then
			for _, q in ipairs(pawns.passed) do
				if i % 10 == q % 10 and (q - i) * b[q] > 0 then
					local j = i + 10 * b[q] while b[j] == 0 do j = j + 10 * b[q] end if j == q then val = val + side * eg * (side == b[q] and 18 or 23) end
				end
			end
		end
		if advance[side * i] == 7 then val = val + side * (14 + 12 * eg) end
	end
	if eg > 0.6 and A(val) > 300 then
		local dist = distance[b.wk][b.bk] local loser = val > 0 and b.bk or b.wk
		val = val + (val > 0 and 1 or -1) * (math.max(A(loser % 10 - 4.5), A(F(loser / 10) - 5.5)) - 0.5) * 12 * eg
		val = val + (val > 0 and 1 or -1) * (7 - dist) * 5
	end
	if b[34] == 1 and b[44] == 3 or b[35] == 1 and b[45] == 3 then val = val - 24 end
	if b[84] == -1 and b[74] == -3 or b[85] == -1 and b[75] == -3 then val = val + 24 end
	if b.phase > 4500 then
		if b[25] == 6 and b[-25] then val = val - 24 end if b[95] == -6 and b[-95] then val = val + 24 end if b[23] == 3 then val = val - 9 end
		if b[26] == 3 then val = val - 9 end if b[93] == -3 then val = val + 9 end if b[96] == -3 then val = val + 9 end
		if b[22] == 2 then val = val - 10 end if b[27] == 2 then val = val - 10 end if b[92] == -2 then val = val + 10 end
		if b[97] == -2 then val = val + 10 end
	end
	if b.phase > 0 and b.acc1 then val = val + residual(b) * math.min(1, b.phase / 1700) end
	return F(val * b.s + 0.5) + (b.phase >= 1750 and 25 or b.phase > 1500 and 9 or 0)
end
local function evaluate(b, ctx,beta,cheap)
	if not ctx then return evaluateRaw(b,ctx)+b.s*Brain.score(b,Brain.useExperience and Brain.delta or Brain.baseWeights) end
	local k = b.hash or boardHash(b) local rights = (b[-25] and 1 or 0) + (b[-95] and 2 or 0)
	local slot = (k % 8192 + rights * 257 + (b.s == 1 and 0 or 4096)) % 8192 local row = ctx.evalCache[slot]
	if row and row.k == k and row.s == b.s and row.rights == rights then return row.v end local v = evaluateRaw(b, ctx)
	if b.phase>=1200 then
	if cheap and beta and v<beta-85 then return v+85 end if beta and v-85>=beta then ctx.lazy=(ctx.lazy or 0)+1 return v-85 end
	v=F(v+b.s*Brain.score(b,ctx.learnWeights)+.5) end
	row = row or {} row.k, row.s, row.v, row.rights = k, b.s, v, rights ctx.evalCache[slot] = row
	return v
end
local function eval(b, ctx) return evaluate(b.base and b or prepare(b), ctx) end
local positionKey
local function tracker()
	return {
		weights = {}, memory = {}, trials = 0, lift = 0, hits = 0, conditional = {}, seen = {}, n = 0, takes = 0, checks = 0, early = 0, kind = {},
		file = {}, events = {}, available = {}, masses = {}, reply = {}, routes = {}, timing = {}, samples = 0, lastPiece = 0, windows = 0,
		success = 0, expected = 0, weight = 0,
	}
end
local function features(b, u, full)
	local i, j = u[1], u[2] local p = A(b[i]) local takes = b[j] ~= 0 or p == 1 and j == b.e
	local attacking = (b.s == 1 and j >= 60 or b.s == -1 and j <= 59) local f = {
		takes = takes, recapture = takes and b.prevTake and b.prevTo == j, castle = p == 6 and A(j - i) == 2, advance = attacking,
		center = center[j] >= 5, kingside = j % 10 >= 6, queenside = j % 10 <= 3, earlyQueen = p == 5 and (b.ply or 0) < 16, pawn = p == 1,
	}
	local rank = b.s == 1 and F(j / 10) - 1 or 10 - F(j / 10)
	f.develop = (p == 2 or p == 3) and (b.s == 1 and i < 30 or b.s == -1 and i > 90) f.passedPush = p == 1 and rank >= 6
	f.retreat = (j - i) * b.s < 0 f.trade = takes and A(b[j]) == p f.kingMove = p == 6 and not f.castle
	if full then
		local c = play(b, u) f.checks = hit(c, king(c), -c.s) f.escape = hit(b, i, -b.s) and not hit(c, j, -b.s)
		f.risk = p ~= 6 and hit(c, j, -b.s) and not hit(c, j, b.s) and (V[A(b[j])] or 0) < V[p] if p == 1 then f.fork = fork(b, b.s, p, j) end
		if p == 2 then
			local important = 0 for _, d in ipairs(N) do local x = c[j + d] if x and x * b.s <= -4 then important = important + 1 end end
			f.fork = important >= 2
		end
	end
	return f
end
local function bias(t, name)
	local weight = t.masses[name] or 0 if weight < 1.6 then return 0 end
	return ((t.events[name] or 0) - (t.available[name] or 0)) / (weight + 2)
end
local function pattern(t)
	if t.windows < 6 then return 0.38 end local lift = (t.success - t.expected) / math.max(1, t.weight)
	return math.max(0.06, math.min(1, 0.24 + 2.5 * lift))
end
local function routeKey(b, u)
	local stage = (b.ply or 0) < 20 and 1 or (b.ply or 0) < 60 and 2 or 3
	return stage * 1000000 + A(b[u[1]]) * 10000 + u[1] * 100 + u[2]
end
local function replyType(b) return (b.prevPiece or 0) * 100 + (b.prevTake and 10 or 0) + (hit(b, king(b), -b.s) and 1 or 0) end
local function learned(t, b, f)
	local row = t.conditional[replyType(b)] if not row or row.n < 1.6 then return 0 end local sum = 0
	for name, z in pairs(row) do if name ~= "n" and f[name] then sum = sum + z end end
	return math.max(-24, math.min(24, sum * 30 / (row.n + 2)))
end
local function prior(t, b, u, full, observed)
	if t.n < 3 then return 0 end local f = observed or features(b, u, full) local p, j = A(b[u[1]]), u[2] % 10
	local v = (16 * (t.kind[p] or 0) + 12 * (t.file[j] or 0)) / t.early
	for name, yes in pairs(f) do if yes then v = v + 55 * bias(t, name) end end
	if full then v = v + learned(t, b, f) end local response = t.reply[(b.prevPiece or 0) * 10 + p] or 0
	local stage = ((b.ply or 0) < 20 and 1 or 2)
	local contextual = t.context and t.context[tostring(stage) .. ":" .. p .. ":" .. j] or 0 v = v + math.min(24, contextual * 8)
	local rk = routeKey(b, u) local route = t.routes[rk] or 0 local timing = t.timing[rk]
	local urgency = timing and timing.n >= 2 and math.max(0, 8 - timing.mean * 2) or 0
	return F(pattern(t) * (v + math.min(12, response * 4) + math.min(30, route * 10) + urgency) + 0.5)
end
local Adapt = {} do
	local function vector(b, m, f)
		local p = A(b[m[1]]) local x = { p, 10 + m[2] % 10, 20 + 10 * (b.prevPiece or 0) + p }
		if f.takes then x[#x + 1] = 101 x[#x + 1] = 110 + A(b[m[2]]) end if f.checks then x[#x + 1] = 102 end if f.recapture then x[#x + 1] = 103 end
		if f.escape then x[#x + 1] = 104 end if f.risk then x[#x + 1] = 105 end if f.retreat then x[#x + 1] = 106 end
		if f.center then x[#x + 1] = 107 end if f.develop then x[#x + 1] = 108 end if f.castle then x[#x + 1] = 109 end
		if f.fork then x[#x + 1] = 117 end if f.trade then x[#x + 1] = 118 end if f.passedPush then x[#x + 1] = 119 end
		if f.advance then x[#x + 1] = 120 end x[#x + 1] = 200 + p * 100 + m[2]
		return x
	end
	local function distribution(t, b, options)
		local out, total, base = {}, 0, 0 local known = t.memory[positionKey(b)]
		for i, m in ipairs(options) do
			local f = features(b, m, true) local x = vector(b, m, f) local p = A(b[m[1]]) local v = (f.takes and 1.15 or 0)
				+ (f.recapture and 1.25 or 0) + (f.escape and 1.15 or 0) + (f.checks and 1.05 or 0)
				+ (f.castle and 1.4 or 0) + (f.develop and 0.55 or 0) + (f.fork and 1.1 or 0)
				+ (f.risk and -2.6 or 0) + (f.center and 0.25 or 0) + (m[3] == 5 and 3 or 0) + (f.takes and math.min(1.7, (V[A(b[m[2]])] or 0) / 350) or 0)
			local raw = math.exp(v) local word = uci(m) for _, j in ipairs(x) do v = v + (t.weights[j] or 0) end if known == word then v = v + 1.6 end
			local z = math.exp(math.max(-10, math.min(10, v))) out[i] = { m = m, u = word, x = x, f = f, p = z, base = raw } total = total + z
			base = base + raw
		end
		for _, q in ipairs(out) do q.p = q.p / total q.base = q.base / base end
		table.sort(out, function(x, y) return x.p > y.p or x.p == y.p and x.u < y.u end)
		return out
	end
	function Adapt.predict(t, b) return distribution(t, b, moves(b)) end
	function Adapt.learn(t, b, m, options)
		local out = distribution(t, b, options) local word = uci(m) local chosen, rank
		for i, q in ipairs(out) do if q.u == word then chosen = q rank = i break end end if not chosen then return end
		if #out > 1 then
			if #out > 3 then t.trials = t.trials + 1 if rank <= 3 then t.hits = t.hits + 1 end t.lift = 0.87 * t.lift + 0.13 * math.log(chosen.p / chosen.base) end
			local eta = t.trials <= 12 and 0.29 or 0.19 for id, v in pairs(t.weights) do t.weights[id] = v * 0.968 end
			for _, q in ipairs(out) do
				local diff = eta * ((q == chosen and 1 or 0) - q.p)
				for _, id in ipairs(q.x) do t.weights[id] = math.max(-1.6, math.min(1.6, (t.weights[id] or 0) + diff)) end
			end
			t.memory[positionKey(b)] = word
		end
		return out, chosen.f
	end
	function Adapt.record(t, b, c)
		local k = positionKey(b) if t.lastObserved ~= k then t.seen[k] = (t.seen[k] or 0) + 1 end
		local h = positionKey(c) t.seen[h] = (t.seen[h] or 0) + 1 t.lastObserved = h
	end
	function Adapt.confidence(t) return math.min(1, t.trials / 7) * math.max(0.08, math.min(1, 0.52 + t.lift * 1.6)) end
end
local function observe(t, b, m, seconds)
	local options = moves(b) local choices, picked = Adapt.learn(t, b, m, options) if not choices then return false end
	Adapt.record(t, b, play(b, m)) local available = {} local chosen = prior(t, b, m, true, picked) local better, ties = 0, 0
	for _, candidate in ipairs(choices) do
		local u, desc = candidate.m, candidate.f for name, yes in pairs(desc) do if yes then available[name] = (available[name] or 0) + 1 end end
		if t.n >= 3 then local v = prior(t, b, u, true, desc) if v > chosen then better = better + 1 elseif v == chosen then ties = ties + 1 end end
	end
	local count = #options
	if count > 1 then
		local tag = replyType(b) local row = t.conditional[tag] or { n = 0 } row.n = row.n * 0.90 + 1
		for k, v in pairs(row) do if k ~= "n" then row[k] = v * 0.90 end end
		for k, num in pairs(available) do if num < count then row[k] = (row[k] or 0) + (picked[k] and 1 or 0) - num / count end end
		t.conditional[tag] = row
	end
	if count > 3 and t.n >= 3 then
		t.windows = t.windows + 1 t.weight = t.weight * 0.90 + 1
		t.success = t.success * 0.90 + math.min(1, math.max(0, 3 - better) / math.max(1, ties)) t.expected = t.expected * 0.90 + 3 / count
	end
	local p, f = A(b[m[1]]), m[2] % 10 t.context = t.context or {}
	for k, v in pairs(t.context) do t.context[k] = v * 0.94 if t.context[k] < 0.02 then t.context[k] = nil end end
	local stage = (b.ply or 0) < 20 and 1 or 2 local ck = tostring(stage) .. ":" .. p .. ":" .. f t.context[ck] = (t.context[ck] or 0) + 1
	for k, v in pairs(t.routes) do t.routes[k] = v * 0.94 if t.routes[k] < 0.03 then t.routes[k] = nil t.timing[k] = nil end end
	local rk = routeKey(b, m) t.routes[rk] = (t.routes[rk] or 0) + 1
	if type(seconds) == "number" and seconds >= 0 and seconds < 3600 then
		local z = t.timing[rk] or { n = 0, mean = 0 } z.n = z.n + 1 z.mean = z.mean + (seconds - z.mean) / z.n
		t.timing[rk] = z t.samples = t.samples + 1
	end
	t.n = t.n + 1 t.early = t.early * 0.89 + 1 t.takes = t.takes * 0.89 + (picked.takes and 1 or 0)
	t.checks = t.checks * 0.89 + (picked.checks and 1 or 0)
	for _, tab in ipairs({ t.kind, t.file, t.reply, t.events, t.available, t.masses }) do for k, v in pairs(tab) do tab[k] = v * 0.89 end end
	for name, num in pairs(available) do
		if num < count then
			t.events[name] = (t.events[name] or 0) + (picked[name] and 1 or 0) t.available[name] = (t.available[name] or 0) + num / count
			t.masses[name] = (t.masses[name] or 0) + 1
		end
	end
	t.kind[p] = (t.kind[p] or 0) + 1 t.file[f] = (t.file[f] or 0) + 1 local k = (b.prevPiece or 0) * 10 + p t.reply[k] = (t.reply[k] or 0) + 1
end
local function style(t)
	if t.n < 3 then return "Наблюдаю", 0 end if t.windows >= 8 and pattern(t) < 0.19 then return "Мало закономерностей", 1 end
	if t.checks / t.early >= 0.2 or bias(t, "checks") > 0.20 then return "Частые шахи", 2 end
	if bias(t, "fork") > 0.18 then return "Вилки конём", 2 end if bias(t, "recapture") > 0.26 then return "Ответные взятия", 1 end
	if t.takes / t.early >= 0.38 then return "Частые взятия", 1 end if bias(t, "risk") > 0.2 then return "Игра с риском", 1 end
	if t.n >= 6 and bias(t, "advance") > 0.18 and bias(t, "checks") > 0.04 then return "Агрессивная игра", 2 end
	if t.n >= 6 and bias(t, "retreat") > 0.2 and bias(t, "takes") < 0 then return "Пассивная игра", 0 end
	if bias(t, "escape") > 0.26 then return "Оборона", 0 end if bias(t, "kingside") > 0.2 then return "Королевский фланг", 1 end
	if bias(t, "queenside") > 0.2 then return "Ферзевый фланг", 1 end if (t.kind[1] or 0) / t.early > 0.6 then return "Игра пешками", 0 end
	return "Смешанная игра", 0
end
local function epKey(b)
	local j = b.e if j == 0 then return 0 end local s = b.s local y = j - 10 * s for i = y - 1, y + 1, 2 do
		if b[i] == s then local h = king(b) b[i], b[y], b[j] = 0, 0, s local legal = not hit(b, h, -s) b[i], b[y], b[j] = s, -s, 0 if legal then return j end end
	end
	return 0
end
local HASHMOD = 4503599627370496
local function fastKey(b)
	local ep = b.e == 0 and 0 or epKey(b)
	local rights = (b[-25] and 3 or (b[-21] and 1 or 0) + (b[-28] and 2 or 0)) + (b[-95] and 12 or (b[-91] and 4 or 0) + (b[-98] and 8 or 0))
	if b.phase == 0 then rights = 0 end
	return ((b.hash or boardHash(b)) + stateHash[1 + rights + 16 * ep + 1600 * (b.s == 1 and 1 or 0)]) % HASHMOD
end
local function key(b)
	if b.phase ~= nil then return fastKey(b) end for _, i in ipairs(S) do local p = A(b[i]) if p > 1 and p < 6 then return fastKey(b) end end
	return fastKey(prepare(b))
end
local function phase(b)
	local material, minor, home = 0, 0, 0
	for _, i in ipairs(S) do
		local p = A(b[i]) if p > 1 then material = material + V[p] end if p == 2 or p == 3 then minor = minor + 1 end
		if (i < 30 and b[i] > 0 or i > 90 and b[i] < 0) and (p == 2 or p == 3) then home = home + 1 end
	end
	if material <= 2600 then return "Эндшпиль" end if (b.ply or 0) < 22 and home >= 3 and minor >= 6 then return "Дебют" end
	return "Миттельшпиль"
end
local function dead(b)
	local minors, color, knights = 0, nil, 0
	for _, i in ipairs(S) do
		local p = A(b[i]) if p == 1 or p == 4 or p == 5 then return false end if p == 2 then knights = knights + 1 minors = minors + 1 end
		if p == 3 then local c = (i % 10 + F(i / 10)) % 2 if color and color ~= c then return false end color = c minors = minors + 1 end
	end
	return minors <= 1 or knights == 0
end
local MAX_PLY = 96
local function cache()
	return {
		captures = {}, refute = {}, pass = 0, prob = 0, multi = 0, iid = 0, buffers = {}, singular = 0, learnWeights = Brain.useExperience and Brain.delta or Brain.baseWeights,prevent={},draw=0, tt = {},
		evalCache = {}, tendency = {}, qcache = {}, ring = {}, slot = 1, count = 0, kill = {}, kill2 = {}, history = {}, continuation = {},
		continuationKeys = {}, correction = {}, reply = {}, pawns = {}, weak={}, pawnHits = 0, hits = 0, nodes = 0, peak = 0, cuts = 0, pruned = 0,
		reduced = 0, path = {}, previous = {}, repeatCount = 0, rootScores = {},
	}
end
local function remember(ctx,k,half,depth,value,id,flag)
	local entry=ctx.tt[k]
	if not ctx.tt[k] then
		local index = ctx.slot local expired = ctx.ring[index]
		if expired then
			local j = index % 24000 + 1 local x, y = ctx.tt[expired], ctx.tt[ctx.ring[j]] if
				x and y and x.depth + (x.flag == 0 and 2 or 0) - math.min(8, ctx.pass - x.age)
					> y.depth + (y.flag == 0 and 2 or 0) - math.min(8, ctx.pass - y.age)
			then
				ctx.ring[j], expired = expired, ctx.ring[j]
			end
		end
		if expired then entry=ctx.tt[expired] ctx.tt[expired] = nil else ctx.count = ctx.count + 1 end ctx.ring[index] = k ctx.slot = index % 24000 + 1
	end
	entry=entry or {} entry.age,entry.half,entry.depth,entry.v,entry.id,entry.flag=ctx.pass,half,depth,value,id,flag ctx.tt[k]=entry
end
local function metrics(ctx)
	ctx.prob = 0 ctx.multi = 0 ctx.iid = 0 ctx.auditNodes = 0 ctx.risk = 0 ctx.refutation = nil
	ctx.pass = (ctx.pass or 0) + 1 ctx.singular = 0 ctx.nodes = 0 ctx.peak = 0 ctx.cuts = 0 ctx.pruned = 0
	ctx.reduced = 0 ctx.hits = 0 ctx.pawnHits = 0 ctx.repeatCount = 0 ctx.tendency = {} ctx.rootScores = {} ctx.path = {} ctx.previous = {}
end
local function shift(b, x, i, j)
	if A(x) == 6 then return end b.base = b.base + pst[x][j] - pst[x][i]
	if x == 1 then
		b.white = b.white - bits[i] + bits[j]
	elseif x == -1 then
		b.black = b.black - bits[i] + bits[j]
	elseif A(x) == 4 then
		b.rooks[i] = nil b.rooks[j] = x / 4
	elseif A(x) == 5 then b.queens[i] = nil b.queens[j] = x / 5 end
end
local function apply(b, m)
	local i, j, s = m[1], m[2], b.s local x = b[i] m.prev, m.take, m.piece = b.prevTo, b.prevTake, b.prevPiece
	m.half = b.half b.half = (x == s or b[j] ~= 0) and 0 or (b.half or 0) + 1 m.ply = b.ply
	b.ply = (b.ply or 0) + 1 b.prevTo = j b.prevTake = b[j] ~= 0 or x == s and j == b.e
	b.prevPiece = A(x) m.x, m.y, m.ep, m.left, m.right = x, b[j], b.e, b[-i], b[-j] m.hash = b.hash if b.bb64 then Brain.change(b,m,1) end
	if b.units then
		local index = b.index
		if b.prevTake then
			local q = m.y ~= 0 and j or j - 10 * s local other = b.units[-s] local last = other[#other]
			m.removed = index[q] other[m.removed] = last index[last] = m.removed other[#other] = nil index[q] = nil
		end
		local own = b.units[s] local slot = index[i] own[slot] = j index[j], index[i] = slot, nil
		if x == s * 6 and A(i - j) == 2 then local a, z = j > i and i + 3 or i - 4, (i + j) / 2 own[index[a]] = z index[z], index[a] = index[a], nil end
	end
	if b.hash then
		m.a1, m.a2 = b.acc1, b.acc2 local t = m[3] and s * m[3] or x b.acc1 = b.acc1 + net1[t][j] - net1[x][i] - net1[m.y][j]
		b.acc2 = b.acc2 + net2[t][j] - net2[x][i] - net2[m.y][j]
		if x == s and j == m.ep then
			b.acc1 = b.acc1 - net1[-s][j - 10 * s] b.acc2 = b.acc2 - net2[-s][j - 10 * s]
		elseif x == 6 * s and A(i - j) == 2 then
			local r, k = j > i and i + 3 or i - 4, (i + j) / 2 b.acc1 = b.acc1 + net1[4 * s][k] - net1[4 * s][r]
			b.acc2 = b.acc2 + net2[4 * s][k] - net2[4 * s][r]
		end
		local delta = pieceHash[m[3] and s * m[3] or x][j] - pieceHash[x][i] local h = (b.hash + delta) % hashMod
		if m.y ~= 0 then h = (h - pieceHash[m.y][j]) % hashMod end if x == s and j == m.ep then h = (h - pieceHash[-s][j - 10 * s]) % hashMod end
		if x == 6 * s and A(i - j) == 2 then h = (h - pieceHash[4 * s][j > i and i + 3 or i - 4] + pieceHash[4 * s][(i + j) / 2]) % hashMod end
		b.hash = h
	end
	if b.base then
		if b[j] ~= 0 then
			material(b, b[j], j, -1)
		elseif x == s and j == m.ep then material(b, -s, j - 10 * s, -1) end
		if m[3] then
			material(b, x, i, -1) material(b, s * m[3], j, 1)
		elseif x == 6 * s and A(i - j) == 2 then shift(b, 4 * s, j > i and i + 3 or i - 4, (i + j) / 2) else shift(b, x, i, j) end
	end
	b.e = 0 b[i] = 0 b[j] = m[3] and s * m[3] or x if i == 25 or i == 95 or i == 21 or i == 28 or i == 91 or i == 98 then b[-i] = true end
	if j == 21 or j == 28 or j == 91 or j == 98 then b[-j] = true end
	if x == s then
		if j == m.ep then b[j - 10 * s] = 0 end if A(i - j) == 20 then b.e = i + 10 * s end
	elseif x == 6 * s then if s == 1 then b.wk = j else b.bk = j end if A(i - j) == 2 then b[j > i and i + 3 or i - 4] = 0 b[(i + j) / 2] = 4 * s end end
	b.s = -s
end
local function undo(b, m)
	if b.bb64 then Brain.change(b,m,-1) end local i, j, s = m[1], m[2], -b.s
	if b.units then
		local index = b.index local own = b.units[s] own[index[j]] = i index[i], index[j] = index[j], nil
		if b.prevTake then
			local q = m.y ~= 0 and j or j - 10 * s local other = b.units[-s] local slot = m.removed local last = other[slot]
			if last then other[#other + 1] = last index[last] = #other end other[slot] = q index[q] = slot
		elseif m.x == s * 6 and A(i - j) == 2 then local a, z = j > i and i + 3 or i - 4, (i + j) / 2 own[index[z]] = a index[a], index[z] = index[z], nil end
	end
	b.half = m.half b.hash = m.hash b.acc1 = m.a1 b.acc2 = m.a2
	if b.base then
		if m[3] then
			material(b, s * m[3], j, -1) material(b, m.x, i, 1)
		elseif m.x == 6 * s and A(i - j) == 2 then shift(b, 4 * s, (i + j) / 2, j > i and i + 3 or i - 4) else shift(b, m.x, j, i) end
		if m.y ~= 0 then
			material(b, m.y, j, 1)
		elseif m.x == s and j == m.ep then material(b, -s, j - 10 * s, 1) end
	end
	b.prevTo = m.prev b.prevTake = m.take b.prevPiece = m.piece b.ply = m.ply b.s = s b.e = m.ep b[i] = m.x b[j] = m.y b[-i] = m.left
	b[-j] = m.right
	if m.x == s and j == m.ep then
		b[j - 10 * s] = -s
	elseif m.x == 6 * s then if s == 1 then b.wk = i else b.bk = i end if A(i - j) == 2 then b[j > i and i + 3 or i - 4] = s * 4 b[(i + j) / 2] = 0 end end
end
local function hasEasy(b, s, h)
	local line = aligned[h] local off = 10 * s local first = s == 1 and 31 or 81
	for i = first, first + 7 do if b[i] == s and not line[i] and b[i + off] == 0 then return true end end
	return false
end
local function anyMove(b, h) return hasEasy(b, b.s, h) or moves(b, true, true, false).any end
positionKey = key
local function repetition(ctx, b, n, k)
	if n == 0 then return false end local played = ctx.seen and ctx.seen[k] or 0 if played >= 2 then return true end
	for ply = n - 2, 0, -2 do
		if ctx.path[ply] == k then if ply ~= 0 or not ctx.seen or not ctx.seen[k] then played = played + 1 end if played >= 2 then return true end end
	end
	return false
end
-- Non-yielding SEE. A search cannot switch coroutines between clearing and restoring the board.
local gains,removedSquares,removedPieces={},{},{}
local function exchange(b, m)
	local i, j, s = m[1], m[2], b.s local x, y = b[i], b[j] if A(x) == 6 then return V[A(y)] or 0 end local ep = x == s and j == b.e
	if y == 0 and not ep and not m[3] then return 0 end
	local take = ep and 100 or V[A(y)] or 0 local gain,removed,pieces=wipe(gains),wipe(removedSquares),wipe(removedPieces) gain[1],removed[1],pieces[1]=take+(m[3] and V[m[3]]-100 or 0),i,x
	if ep then b[j - 10 * s] = 0 end
	b[i] = 0 local occupant = m[3] and s * m[3] or x b[j] = occupant local side = -s for n = 2, 16 do
		local best, cost = nil, 10001
		local function offer(q)
			local p = b[q]
			if p and p * side > 0 then
				local v = A(p) == 6 and 10000 or V[A(p)]
				if v < cost then
					local k = (side == 1 and b.wk or b.bk)
					if not k then for _, sqIndex in ipairs(S) do if b[sqIndex] == 6 * side then k = sqIndex break end end end
					if k and v < 10000 then local tmp = b[j] b[q], b[j] = 0, p local bad = hit(b, k, -side) b[q], b[j] = p, tmp if bad then return end end
					best, cost = q, v
				end
			end
		end
		for q = j - 10 * side - 1, j - 10 * side + 1, 2 do if b[q] == side then offer(q) end end
		for _, q in ipairs(leaps[j]) do if b[q] == 2 * side then offer(q) end end
		for k = 1, 8 do
			local q = j + D[k] local p = b[q] if p == 6 * side then offer(q) end while p == 0 do q = q + D[k] p = b[q] end
			if p == 5 * side or p == side * (k <= 4 and 3 or 4) then offer(q) end
		end
		if not best then break end
		if cost == 10000 then
			local kingPiece = b[best] b[best] = 0 local saved = b[j] b[j] = kingPiece local unsafe = hit(b, j, -side) b[j] = saved
			b[best] = kingPiece if not unsafe then gain[n] = V[A(occupant)] - gain[n - 1] end break
		end
		gain[n] = V[A(occupant)] - gain[n - 1] occupant = b[best] removed[#removed + 1] = best pieces[#pieces + 1] = occupant
		b[best] = 0 if occupant == side and (j > 90 or j < 30) then gain[n] = gain[n] + V[5] - 100 occupant = side * 5 end
		b[j] = occupant side = -side
	end
	b[j] = y if ep then b[j - 10 * s] = -s end
	for n = #removed, 1, -1 do b[removed[n]] = pieces[n] end for n = #gain, 2, -1 do gain[n - 1] = -math.max(-gain[n - 1], gain[n]) end
	return gain[1]
end
local function direct(b, i, j, p, h)
	if p == 2 then return knightTo[h][j] end if p == 1 then return A(j + 10 * b.s - h) == 1 end if p == 6 then return false end
	local dir = step[h][j] if not dir then return false end local straight = A(dir) == 1 or A(dir) == 10
	if p == 3 and straight or p == 4 and not straight then return false end local z = h + dir
	while z ~= j do if z ~= i and b[z] ~= 0 then return false end z = z + dir end
	return true
end
local function order(u, v) return u.w > v.w end
local function captureKey(x, j, y) return (x + 6) * 1000 + j * 10 + A(y) end
local function corrIndex(b) return ((b.white % 8191) * 13 + (b.black % 8179) * 37 + b.wk * 41 + b.bk * 11) % 8192 * b.s end
-- Move policy inputs use the same side-relative coordinates as the training data.
local function policyInput(b, m)
	local i, j, s = m[1], m[2], b.s local t, y = A(b[i]), A(b[j])
	local function flag(x) return x and 1 or 0 end
	local h = s == 1 and b.bk or b.wk local k = s == 1 and b.wk or b.bk local see = exchange(b, m)
	local a = hit(b, i, -s) local f = hit(b, i, s) local check = hit(b, k, -s)
	local delta = (pst[b[i]][j] - pst[b[i]][i]) * s local orig = b[i] local ep = t == 1 and j == b.e if ep then b[j - 10 * s] = 0 end
	b[i], b[j] = 0, s * (m[3] or t) local danger = hit(b, j, -s) local support = hit(b, j, s)
	local gives = hit(b, h, s) local pawn = b[j + 10 * s - 1] == -s or b[j + 10 * s + 1] == -s local threats, free, top = 0, 0, 0
	local function threat(q)
		if b[q] and b[q] * s < 0 and A(b[q]) ~= 6 then
			local v = V[A(b[q])] threats = threats + 1 if v > top then top = v end if v > V[t] + 30 or not hit(b, q, -s) then free = free + 1 end
		end
	end
	local p = m[3] or t
	if p == 1 then
		threat(j + 10 * s + 1) threat(j + 10 * s - 1)
	elseif p == 2 or p == 6 then
		for _, q in ipairs(p == 2 and leaps[j] or near[j]) do threat(q) end
	else
		for n = p == 4 and 5 or 1, p == 3 and 4 or 8 do local q = j + D[n] while b[q] == 0 do q = q + D[n] end threat(q) end
	end
	b[i], b[j] = orig, -s * y if ep then b[j - 10 * s] = -s end
	return {
		flag(t == 1), flag(t == 2), flag(t == 3), flag(t == 4), flag(t == 5), flag(t == 6), flag(y > 0 or ep), flag(m[3]),
		flag(t == 6 and A(j - i) == 2), flag(check), flag(gives), V[t] / 500, (V[y] or 0) / 500, see / 300, flag(see > 0), flag(see < 0), flag(a),
		flag(f), flag(danger), flag(support), flag(pawn), threats, free, top / 500, b.phase / 7000, delta / 60, center[i] / 6, center[j] / 6,
		(s == 1 and F(i / 10) - 1 or 10 - F(i / 10)) / 8, (s == 1 and F(j / 10) - 1 or 10 - F(j / 10)) / 8, distance[h][i] / 7, distance[h][j] / 7,
		distance[k][j] / 7, distance[i][j] / 7, A(j % 10 - 4.5) / 4, flag(t == 1 and A(i - j) == 20),
	}
end
local w1, b1, w2, b2, w3 =
	{
		{ 0.086592, 0.1994977, 0.1962727, -0.04240627, -0.3228191, -0.01499547, 0.02314601, -0.3795264, -0.1803999, 0.1826562, -0.3931813, -0.2812227, 0.1929744, 0.419416, -0.3423742, -0.07910383, 0.02055344, -0.1225581, 0.046042, 0.07038528, 0.4422353, 0.06979293, -0.01329251, 0.5677966, -0.3317287, 0.1874724, 0.2444446, 0.07359403, 0.2732681, 0.1650054, 0.02805974, 0.3594801, -0.2831889, -0.1982964, -0.1559308, -0.2685393 },
		{ -0.2290987, -0.316718, -0.5273365, 0.4782416, 0.05608412, -0.2550899, 0.1158757, -0.1812411, -0.2865199, -0.2001096, -0.1454108, -0.2030902, -0.2270554, 0.1297058, -0.1120539, 0.3213011, -0.2525056, -0.218343, -0.02959391, -0.4911552, -0.3495992, -0.3283754, -0.1115465, 0.1066219, 0.1248101, -0.1972596, -0.1245137, -0.292621, -0.2707223, -0.6728702, -0.288743, 0.01466092, 0.6233692, -0.569276, 0.3684924, 0.1635827 },
		{ 0.2542943, -0.1425813, 0.06809845, -0.3990921, 0.02232049, 0.09136062, -0.2231354, -0.3962717, 0.4450354, -0.4732621, 0.654426, 0.4795123, -0.1921552, 0.6261812, 0.3582243, -0.5248247, 0.5294493, 0.07045701, 0.3619873, -0.0765596, -0.08639883, -0.1726658, 0.1933297, 0.2235227, -0.3367307, 0.2107291, -0.1812878, 0.2988125, 0.08946753, 0.8511985, -0.1196577, -0.137339, -0.08253775, -0.1807551, 0.2075299, -0.1670884 },
		{ 0.6579753, -0.06768826, -0.3586188, 0.2758796, -0.2824623, -0.2599283, -0.5399783, 0.5751027, -0.5540072, -0.7799764, -0.6978194, -0.3111883, -0.4733165, -0.05797574, 0.09688629, 0.04820334, 0.2629563, 0.003889767, -0.02651718, -0.1489319, -0.5692209, -0.3315099, -0.6798231, -0.4677823, 0.5499121, -0.9187188, -0.02773111, 0.13646, -0.7160086, -0.5503799, 0.25647, -0.2495231, -0.2613434, -0.07213982, 0.4069624, -0.2761689 },
		{ 0.184751, 0.09842758, -0.7423009, -0.3018022, -0.7279129, 0.2290352, 0.07638402, 0.5335055, -0.2032872, 0.9827266, 0.2355251, -0.3905385, -0.186091, -0.268649, 0.1032387, -0.0692412, -0.2297765, -0.5811989, 0.2512251, 0.4369257, -0.2600999, -0.1942954, -0.5646108, -0.3884037, -0.09710649, -0.06496989, 0.41166, 0.09696734, 0.08018401, 0.1564633, -0.1054964, -0.4588777, 0.2811544, -0.2034768, -0.3843156, 0.2153558 },
		{ -0.1166934, -0.2173653, 0.2805915, 0.05288677, -0.1961028, 0.506664, 0.7782953, 0.9640867, -0.3096965, -0.1649776, -0.09762286, -0.002123554, 0.7541505, -0.3964439, 0.1783904, 0.4489744, -0.2390698, 0.3913109, -0.9010581, 0.6096563, -0.4292245, 0.05945727, 0.07954547, -0.02957374, -0.1051463, 0.3271263, 0.1307253, 0.1093852, 0.5142735, 0.1748643, -0.04495893, -0.01342662, 0.4173308, 0.1898169, 0.2992984, 0.03111461 },
		{ 0.7711298, -0.1199714, 0.2309903, 0.01221766, -0.1659966, -0.3470573, -0.04349067, -0.3462392, 0.03048273, -0.05108532, 0.3190123, 0.2567187, -0.08322325, 0.3906041, 0.3842325, -0.1923998, -0.01913345, 0.01016861, -0.6134571, -0.04160469, 0.1692898, 0.02466937, -0.08147939, -0.09725555, -0.3045271, -0.09877509, -0.4545716, 0.8829978, 0.2965653, 0.1291104, 0.3485084, -0.4711253, 0.3009787, -0.06125656, 0.529946, 0.1843327 },
		{ 0.4281603, 0.3765141, 0.2230068, -1.216652, -0.5492225, -0.1229869, 0.07109147, 0.2672396, -0.5415092, -0.02396267, 0.197178, -0.4146787, -0.08868983, -0.4828278, -0.377383, 0.6143939, -0.008081491, -0.09356677, -0.5021843, 0.1454012, -0.1657632, 0.09602503, 0.005193028, -0.5134923, 0.6891613, -0.9644248, -0.7693447, 0.3489926, -0.2299461, -0.134228, 0.2511325, -0.249135, -0.1530796, 0.6016243, -0.5569009, 0.08597627 },
		{ -0.7478647, 0.2171989, -0.07617805, 0.06042248, 0.08559617, -0.3734819, -0.1796153, -0.09229384, -0.003637418, -0.1885117, 0.1995329, 0.4466246, -0.1816514, -0.3579889, -0.2076929, 0.1842943, 0.1971356, 0.2190354, 0.4596413, -0.3520054, 0.3791449, 0.03655925, -0.09706474, -0.07549731, 0.1334243, -0.2684582, 0.4217227, 0.2625124, 0.3732579, 0.0212228, -0.4300402, -0.4169681, 0.4936139, 0.2018412, -0.1197457, -0.7631283 },
		{ 0.3668424, 0.01832647, -0.2391925, -0.2327274, -0.2630091, -0.1776688, -0.09675631, 0.7647047, 0.00847128, 0.136059, -0.131205, -0.3790172, -0.1335541, -0.01662767, -0.04258781, -0.02000193, 0.6568242, 0.3728299, -0.2365545, 0.1663497, 0.2969791, 0.06906098, -0.1029365, 0.1237943, -0.3049036, 0.2507239, 0.08013142, 0.3461274, -0.9571611, -0.1835346, 0.02040557, 0.1869295, -0.1237069, 0.3667369, 0.1636797, -0.07328085 },
		{ -0.7583224, 0.2201888, 0.4003469, 0.3319661, 0.5669172, 0.03393301, -0.2109399, -0.4655857, 0.6495537, -0.800958, 0.1874697, -0.0371546, -0.1981358, -0.07277364, -0.6070531, -0.147848, 0.7599005, -0.2946351, -0.5866162, 0.1563567, -0.5269395, 0.02642461, 0.1875405, 0.242909, 0.1484053, 0.2807044, -0.1844735, 0.007549501, 0.03215253, -0.08945963, -0.01830207, -0.2839329, -0.02619142, 0.2421369, 0.1287161, -0.4049661 },
		{ -0.5530166, -0.1000254, 0.1558543, 0.1902042, 0.1740644, 0.1278118, -0.3654757, 1.086588, -0.1438889, -0.391041, -0.6409556, 0.3780374, -0.7509332, 0.04504116, 0.112378, -0.2209504, -0.2191936, -0.1471208, -0.244893, 0.2248437, 0.8460371, 0.1093492, -0.06711417, -0.6440547, 0.1773124, -0.5337226, -0.1269954, 0.2457342, -0.2604054, 0.0893358, -0.2261348, 0.8498423, -0.05844045, -0.3061641, -0.1119739, -0.3983092 },
		{ 0.2334227, 0.05204728, -0.1116337, 0.001735467, -0.4786303, -0.1698498, 0.453244, 0.7132235, -0.5642859, -0.1646836, 0.586665, -0.2918106, -0.430325, 0.3983538, 0.3347841, -0.4570737, -0.5312017, 0.3433498, -0.4135437, 0.1545303, -0.1457621, 0.1820812, 0.1062366, 0.1587209, 0.8600843, 0.6086993, 0.3466766, -0.6078641, -0.7519943, -1.00021, 0.08727922, 0.2229742, -0.1509431, 0.04094212, -0.4861064, 0.1103986 },
		{ -1.179481, 0.03792762, 0.1861689, -0.1241863, -0.06763954, -0.3783386, -0.2916912, 0.7910245, -0.2156998, 0.01844279, -0.8781218, -0.004359131, -1.132787, -0.2471723, 0.4043289, 0.09346949, 0.6916868, 0.3599193, -0.04779612, 0.02269652, -0.08424731, -0.1801185, 0.07625997, -0.05347848, -0.6627522, -0.5022259, -0.09441209, -0.3134225, 0.3766244, 0.6230022, -0.1291235, -0.01298797, 0.2168159, 0.5599256, -0.3632827, 0.2374661 },
		{ -0.5225096, -0.6955009, 0.07258414, 0.2443253, -0.07492781, -0.6673955, -0.6761202, -0.2995325, 0.1184581, 0.2201244, -0.765934, 0.2148037, -0.1290874, 0.1674247, -0.8789493, 0.1090287, 0.03553244, 0.03244904, 0.8572327, -0.5889256, 0.2868334, 0.008393283, 0.1777519, -0.1970792, 0.4522846, 0.104106, -0.05544423, -0.2103464, 0.1534063, 0.1388722, 0.1903561, -0.1298486, -0.0667941, -0.2026602, -0.1951232, 0.3529754 },
		{ -0.2040301, -0.2447778, 0.3051657, 0.2665783, 0.2547978, 0.2273034, 0.6541643, 0.3420704, 0.5765113, 0.141721, -0.3399542, 0.260514, 0.5485448, 0.1673888, 0.3545096, 0.11471, 0.5088749, -0.1347094, -0.599919, -0.3803151, 0.3829933, 0.1341973, -0.0120845, -0.4261524, -0.1685338, -0.00316231, -0.4978623, -0.05801368, -0.1707089, -0.2705613, 0.3512698, 0.2462573, -0.1725727, 0.2182654, -0.3219249, -0.1916661 },
		{ -0.7355725, 0.148322, 0.04557354, -0.1870441, 0.1873206, -0.7450966, -0.09013768, -0.3211628, 0.118461, -0.760115, -0.1132854, 0.003645351, 0.02837101, 0.1583949, 0.324629, 0.03032208, -0.8055364, 0.2947463, -0.7112145, -0.7810636, -0.3099712, -0.7872002, -0.5684782, -0.7222999, 0.6277303, 0.3383058, 0.1791285, -0.8531105, -0.2939412, -0.1675713, 0.1116273, -0.2273081, -0.4808444, 0.2626337, 0.2714851, -0.1914418 },
		{ -0.1876834, 0.423272, 0.05367729, 0.04446467, 0.5828875, 0.4804197, 0.2137593, 0.2043932, 0.2401512, 0.5463683, -0.4787247, 0.1454394, -0.477793, -0.09769489, 0.0416221, -0.2720225, -0.8884801, 0.1258722, -0.4755359, 0.1492215, 0.08947723, -0.03972451, -0.1295309, -0.005070593, 0.3658342, 0.7785411, 0.1712103, -0.4962943, -0.07418367, -0.2282863, 0.2865779, 0.3600218, -0.03326271, -0.01334375, -0.1354779, -0.005693044 },
		{ 0.01969718, 0.06504043, -0.08497795, 0.1414391, -0.1642753, -0.2215571, 0.8243411, -0.2474225, 0.4504426, 0.2677206, 0.2013455, 0.3198674, 0.4935939, 0.3084559, 0.4373676, 0.3938217, 0.1847828, -0.2006474, -0.165638, 0.8341471, -0.6762178, -0.06450353, -0.1019504, -0.03534107, 0.09582676, 0.1397645, -0.07044905, -0.1375696, 0.1807044, 0.01549008, 0.2575628, 0.3391192, -0.243898, 0.05795311, -0.3089812, 0.1774699 },
		{ -0.5039033, 0.02617785, 0.3883301, 0.2163271, 0.262835, -0.1233466, -0.467052, 1.153057, -0.1800791, -0.3234775, -0.0552277, -0.06557613, -0.6774463, -0.4114431, 0.3008004, 0.1896159, -0.516286, -0.1462714, 0.4744734, -0.003893976, -0.2701368, 0.03136948, -0.07528097, 0.3103309, 0.2286931, 0.1817834, -0.2065184, 0.5245861, -0.1958814, 0.07082573, 0.4120916, 0.2153349, 0.09531545, -0.07020739, 0.2594873, 0.2716405 },
		{ 0.5015604, -0.02856385, -0.1052148, -0.1338044, 0.1985502, -0.200081, 0.2492781, 0.2387559, -0.3093971, -0.4590491, -0.4939463, 0.6577197, -0.6040813, -0.2762555, 0.138035, 0.1532847, -0.4214978, 0.0287347, 0.1583158, -0.110811, -0.8536437, -0.2543964, -0.3225044, -0.5074314, -0.2031493, -0.3895044, -0.2516699, -0.7124109, -0.3626706, 0.1297344, -0.3631442, 0.2852676, -0.1574372, 0.1532164, 1.07969, 0.1162395 },
		{ -0.1012399, -0.08232883, 0.01619303, -0.08859155, -0.268796, 0.2187095, 0.01235808, -0.3484149, 0.14982, 0.02575427, 0.1488412, -0.4509201, -0.1788244, -0.1094986, -0.09522832, -0.213921, 0.07108782, -0.3884392, 0.04514199, 0.1247636, 0.4733528, -0.3869538, 0.0183235, -0.05751967, -0.2959237, 0.1824617, -0.1697676, 0.1331456, 0.03650194, -0.1118113, -0.3866789, -0.2632596, -0.5282023, -0.1142919, -0.3679382, -0.4041556 },
		{ -0.005098924, -0.6202776, 0.3633728, 0.1919377, 0.3025509, -0.1596836, 0.09587292, 0.1927159, -0.4027252, -0.5582464, -0.6701796, 0.09077633, -0.3682899, -0.550226, 0.1078948, -0.3336792, -1.015853, -0.4681423, -0.656205, 0.6489702, -0.1226375, -0.01125618, -0.1731435, -0.2635091, 0.3696973, -0.4393097, -0.2709843, 0.6593634, -0.1082297, 0.3196169, -0.157959, -0.3240338, -0.003458063, -0.304795, 0.2408686, 0.005198835 },
		{ -0.7316105, 0.2333975, 0.1002826, -0.2151733, 0.2607028, 0.09731968, 0.7579328, -0.8171778, 0.460164, -0.2256459, -0.07774483, 0.06025956, 0.5145904, -0.03198075, 0.1344887, 0.6460334, 0.2496497, -0.2041737, 0.1144401, 0.4732618, -0.7797698, -0.3505997, -0.4131746, -0.3974961, -0.1599774, 0.5181612, 0.1507515, -0.1642165, -0.6929611, 0.6226873, -0.003466733, -0.2473866, -0.06884386, -0.5760893, 0.5124552, 0.4593158 },
	}, { -0.02160493, 0.01261432, 0.08864798, 0.1682838, 0.05497055, -0.03917972, 0.1390158, 0.1162353, -0.06324966, 0.01166639, 0.1473396, 0.1079428, -0.01750453, -0.1108603, 0.06341624, 0.2565398, -0.1290357, 0.04584033, 0.003113328, 0.1307364, 0.1049064, -0.1362794, 0.1156626, -0.1619699 }, {
		{ -0.2544583, -0.3877586, 0.1126441, 0.4794338, 0.3504059, 0.1870316, -0.4112749, 0.4624582, 0.5460839, 0.3664658, -0.06964212, 0.8210913, 0.2607103, 0.5108097, -0.2681202, -0.2532688, 0.08150902, -0.04196878, -0.1051665, 0.1709755, 0.6282972, 0.7753854, 0.03013575, -0.1829793 },
		{ -0.3663038, 0.06136187, 0.4175578, -0.1692471, 0.05929699, -1.092743, -0.4279462, -0.4241074, 0.4330499, -0.1172727, -0.144844, 0.3361095, -0.03898235, -0.154965, 0.8918586, -0.8085286, 0.0911116, -0.06272228, -0.6735435, 0.2512284, -0.02887448, 0.008888237, -0.4015155, -0.6154866 },
		{ -0.1635305, -0.3432712, 0.164598, 0.05762242, -0.5755025, -0.3631697, -0.09139107, -0.2311087, -0.06003749, 0.0506511, 0.4265641, -0.419227, 0.763969, -0.1841429, 0.05139313, 0.2440207, 0.4850376, 0.02302394, -0.06533194, 0.2393211, -0.3814503, -0.001262585, 0.007427259, 0.4936049 },
		{ -0.02451512, 0.3611064, 0.005396935, 0.0533309, -0.03998371, -0.04673272, -0.3587202, -0.136649, 0.1393265, -0.3979378, 0.3638952, 0.1455865, 0.3572725, 0.1872751, 0.6952451, -0.1220497, 0.1808819, 0.2993164, 0.6849791, -0.02904671, -0.8112273, 0.2122277, -0.1587564, 0.251919 },
		{ 0.494466, 0.5765092, 0.275654, -0.2783601, 0.3201064, 0.1754459, -0.5675586, -0.1154979, 0.2306748, 0.1678814, -0.1693987, 0.5648338, 0.5751786, 0.8734915, -0.2998341, 0.3860494, 0.02450657, -0.1427709, -0.1578632, 0.1415719, 0.3142447, 0.3832846, 0.1884499, -0.336736 },
		{ 0.4597839, 0.03840149, 0.3403553, -0.3544987, 0.1550653, 0.0883237, 0.348299, 0.03049328, 0.5825384, -0.8186411, 0.2216479, 0.3352156, -0.05540812, -0.453337, -0.1390897, 0.3808184, -1.275302, -0.6745012, 0.1862699, -0.7912261, 0.6978927, 0.2426977, 0.0847711, -0.2934266 },
		{ -0.3137616, -0.09868985, 0.358945, -0.6190549, -0.2604352, -0.06622894, 0.2486088, -0.7643471, -0.3768142, -0.1761737, 0.09442868, -0.2510071, 0.6690361, -0.3037166, 0.2322154, -0.1811279, 0.5100792, 0.409852, 0.2726514, 0.2484329, -0.354848, 0.1040209, -0.1003244, -0.05670137 },
		{ -0.9520217, -0.06144578, -0.1273187, 0.7439653, 0.2931874, 0.6302517, 0.01563624, 0.5281087, 0.662711, -0.1256, -0.6338778, 0.07093071, -0.6386515, 0.2159743, 0.05930291, -0.2520474, -0.6082482, -0.2588107, 0.09926994, 0.1835102, 0.3903732, -0.2518644, 0.4241636, -0.3052374 },
		{ -0.2324099, 0.3365351, -0.1694838, 0.4888387, 0.1112646, -0.4452423, 0.5556329, 0.2473268, 0.1118274, 0.269921, -0.06659498, 0.3675581, -0.3196304, 0.2150601, 0.5414841, -0.1213208, -0.5297537, -0.371713, -0.41392, 0.3391493, -0.2752859, 0.3983518, 0.4276169, 0.05800527 },
		{ 0.07220162, 0.637994, 0.04189891, 0.7726601, 0.3282683, -0.9356041, -0.4537268, 0.7146197, 0.1818819, -0.06562551, -0.06114579, 0.2840059, -0.5605738, -0.2264419, -0.1367904, 0.1197438, -0.2458605, -1.010022, 0.1470537, -0.4850413, 0.4149266, -0.6790548, -1.260354, 0.0159263 },
		{ 0.03316333, -0.06575592, 0.04551867, 0.4969008, -0.1859527, -0.2007765, -0.5590519, 0.6116632, 0.2922597, -0.5485782, -0.1190415, 0.3763548, -0.1217413, 0.07130597, 0.4387076, -0.614987, -1.31434, 0.2074721, -0.02452294, 0.4146165, 0.3144131, 0.1202152, 0.6294165, -0.5594642 },
		{ 0.2595717, -0.6460088, -0.7406774, 0.2079024, -0.2094775, -0.2536533, -0.4735017, 0.7372961, 0.3259297, -0.3030284, -0.3850499, 0.4405954, 0.3389236, -0.1748579, -0.33601, -0.4391841, -0.5533642, 0.2444888, -0.1380585, 0.001423426, 0.4137304, -0.2712403, 0.1240208, -0.4163082 },
	}, { 0.01373179, -0.1218739, 0.3876701, 0.2764857, -0.1662152, 0.1146682, 0.3952782, -0.1410494, -0.01352, 0.1766176, 0.09054412, 0.2026878 }, { -0.4755621, -1.487464, 0.7195859, 0.3543717, -0.2190621, 1.055458, 0.3964672, -0.4422347, -0.9084187, 0.9752564, -0.592923, -1.148823 }
local function neuralRank(board, legal)
	local b = prepare(board) local a, logits = {}, {} local first, maximum = nil, -math.huge
	for _, m in ipairs(legal) do
		local x = policyInput(b, m)
		for i = 1, 24 do local row, z = w1[i], b1[i] for j = 1, 36 do z = z + x[j] * row[j] end a[i] = math.max(z, 0) end local score = 0
		for i = 1, 12 do local row, z = w2[i], b2[i] for j = 1, 24 do z = z + a[j] * row[j] end score = score + w3[i] * math.max(0, z) end
		logits[m[1] * 1000 + m[2] * 10 + (m[3] or 0)] = score if score > maximum then first, maximum = m, score end
	end
	return first, logits
end
local function search(b, d, a, beta, n, tick, pv, ctx, nullBranch, exclude)
	if not tick() then return nil end ctx = ctx or cache()
	if n > 0 then a = math.max(a, n - 100000) beta = math.min(beta, 99999 - n) if a >= beta then return a end end
	if n == 0 then b = prepare(b) d = math.min(d, MAX_PLY) ctx.rootScores = {} end ctx.nodes = ctx.nodes + 1
	if n > ctx.peak then ctx.peak = n end local half = b.half or 0
	if half >= 100 and not nullBranch then
		ctx.repeatCount = ctx.repeatCount + 1 if hit(b, king(b), -b.s) and not moves(b, true, true, true).any then return n - 100000 end
		return 0
	end
	local alpha, cycle = a, ctx.repeatCount local requested = d local k, old ctx.path[n] = nil
	if d >= -2 or not b.prevTake and half >= 4 then
		k = fastKey(b)
		if n > 0 and (half >= 4 or ctx.seen and ctx.seen[k]) and not nullBranch and repetition(ctx, b, n, k) then ctx.repeatCount = cycle + 1 return ctx.draw*b.s end
		ctx.path[n] = k old = not exclude and ctx.tt[k]
		if old and (ctx.pass - old.age > 8 or half ~= old.half and math.max(half, old.half or 0) + d >= 86) then old = nil end if
			old and d > 0 and not nullBranch and not (n == 0 and (ctx.seen or ctx.collect)) and old.depth >= d
			and (old.flag == 0 or old.flag == 1 and old.v >= beta or old.flag == -1 and old.v <= a)
		then
			ctx.hits = ctx.hits + 1
			return old.v, n==0 and unpackMove(old.id) or nil
		end
	end
	local h = king(b) local check = hit(b, h, -b.s)
	if not old and d>=6 and n>=2 and not check and beta==a+1 and not ctx.audit and not nullBranch and not exclude and not ctx.testing and b.phase>2200 then
	d=d-1 requested=d ctx.iir=(ctx.iir or 0)+1
	end
	if b.phase < 1400 and b.white == 0 and b.black == 0 and dead(b) then return ctx.draw*b.s end
	if n > 0 and b.phase <= 950 and b.white == 0 and b.black == 0 then local v = majorProbe(b, n) if v then return v end end
	if b.phase == 0 and n > 0 and half < 80 then local solved = kpk(b) if solved then return solved end end
	if n >= MAX_PLY then if not moves(b, true, true, check).any then return check and n - 100000 or 0 end return evaluate(b, ctx) end
	local quiet = d <= 0 and not check
	if quiet and not ctx.quick and d >= -2 and not nullBranch then
		k = k or fastKey(b) local q = ctx.qcache[k % 8192] if
			q and q.k == k and q.age == ctx.pass
			and (half < 86 and q.half < 86 or half == q.half) and q.d == d and (d ~= 0 or q.narrow == (beta == a + 1 and A(beta) < 8000 and n > 0))
			and q.to == (b.prevTake and b.prevTo or 0) and q.root == (n == 1) and (q.f == 0 or q.f > 0 and q.v >= beta or q.f < 0 and q.v <= a)
		then
			ctx.hits = ctx.hits + 1
			return q.v
		end
	end
	local narrow = beta == a + 1 and A(beta) < 8000 and not check and n > 0 local static
	if narrow and not ctx.audit and not exclude and d >= 1 and b.phase > 1600 then
		static = evaluate(b, ctx) if d >= 2 then static = static + F(ctx.correction[corrIndex(b)] or 0) end
		if d <= 5 and static >= beta + 67 * d and hasEasy(b, b.s, h) then ctx.pruned = ctx.pruned + 1 return static end
		if d >= 3 and half < 85 and not nullBranch and static >= beta + 6 and b.phase >= 3000 and hasEasy(b, b.s, h) then
			local strong = false for _, i in ipairs(b.units[b.s]) do local p = b[i] * b.s if p > 1 and p < 6 then strong = true break end end
			if strong then
				local ep, pt, pk, pp = b.e, b.prevTo, b.prevTake, b.prevPiece b.s = -b.s b.e = 0 b.prevTo = nil b.prevTake = false b.prevPiece = nil
				ctx.previous[n + 1] = nil
				local v = search(b, d - 3 - F(d / 5) - math.min(2, F((static - beta) / 185)), -beta, 1 - beta, n + 1, tick, nil, ctx, true)
				b.s = -b.s b.e = ep b.prevTo = pt b.prevTake = pk b.prevPiece = pp if not v then return nil end
				if -v >= beta and A(v) < 90000 then
					local verified = beta
					if d >= 7 or b.phase < 3600 then verified = search(b, math.max(1, d - 4), beta - 1, beta, n, tick, nil, ctx, true) if not verified then return nil end end
					if verified >= beta then ctx.pruned = ctx.pruned + 1 return beta end
				end
			end
		end
	end
	if static and not ctx.audit and d <= 2 and static + 215 * d < a and b.phase > 2600 and not nullBranch then
		local q = search(b, 0, a, beta, n, tick, nil, ctx, false) if not q then return nil end
		if q <= a then ctx.pruned = ctx.pruned + 1 return q end
	end
	local best, m = -200000, nil
	if quiet then
		if narrow and d < 0 and b.phase >= 2900 and b.base * b.s > beta + 540 and hasEasy(b, b.s, h) then ctx.pruned = ctx.pruned + 1 return beta end
		best = evaluate(b, ctx,beta,narrow and d<=0)
		if best >= beta or d <= -7 or (ctx.quick and d <= -2 and not b.prevTake) then return anyMove(b, h) and best or 0 end a = math.max(a, best)
	end
	if not old and not narrow and n > 0 and d >= 5 and not check and not nullBranch and not exclude and not ctx.testing and not ctx.seedSearch then
		ctx.seedSearch = true ctx.iid = ctx.iid + 1 local seed = search(b, d - 2, a, beta, n, tick, nil, ctx, false) ctx.seedSearch = nil
		if not seed then return nil end old = ctx.tt[k]
	end
	local singular,negative if
		old and old.id and n > 0 and n <= 6 and d >= 6 and b.phase >= 1000 and not nullBranch and not ctx.testing and old.flag >= 0
		and old.depth >= d - 2 and A(old.v) < 8000 and half < 80
	then
		local bound = old.v - 8 * d ctx.testing = true
		local alt = search(b, F((d - 1) / 2), bound - 1, bound, n, tick, nil, ctx, false, old.id) ctx.testing = nil if not alt then return nil end
		if alt<bound then singular=old.id ctx.singular=ctx.singular+1 elseif narrow and alt>=beta and old.v>=beta then negative=old.id end
	end
	local pool if n > 0 then pool = ctx.buffers[n] or {} ctx.buffers[n] = pool end
	local l = moves(b, quiet, false, check, quiet and hasEasy(b, b.s, h), false, quiet and d == 0 and n == 1, pool)
	if exclude then for i, u in ipairs(l) do if u.id==exclude then table.remove(l, i) break end end if #l == 0 then return a end end
	if not singular and check and d >= 1 and #l == 1 and n > 0 and n <= 6 then d = d + 1 end
	if not l.any then return check and n - 100000 or ctx.draw*b.s end
	if quiet and d == 0 and (ctx.audit or (not narrow and n<=2 and not ctx.quick)) and n <= 6 and b.phase > 1500 and best + 280 >= a then
		local enemy = b.s == 1 and b.bk or b.wk
		if ctx.audit or enemy >= 41 and enemy <= 78 or b[enemy - 10 * b.s] ~= -b.s then
			for _, u in ipairs(moves(b, false, false, false, false, true)) do
				if b[u[2]] == 0 and not u[3] and not (b[u[1]] == b.s and u[2] == b.e) then
					apply(b, u) local checking = hit(b, enemy, -b.s) undo(b, u)
					if checking then
						local dup = false for _, t in ipairs(l) do if u[1] == t[1] and u[2] == t[2] then dup = true break end end
						if not dup then u.w = u.w + 2500 l[#l + 1] = u end
					end
				end
			end
		end
	end
	if #l == 0 then return best end
	if quiet and d <= -2 and b.prevTake then
		local recapture = false for _, u in ipairs(l) do if u[2] == b.prevTo or u[3] or A(b[u[2]]) >= 4 then recapture = true break end end
		if not recapture and ctx.quick then return best end
	end
	if not check and (d <= -7 or ctx.quick and d <= -5) then return evaluate(b, ctx) end local pvId
	if pv then for _, u in ipairs(l) do if uci(u) == pv then pvId = u.id break end end end
	local previous = ctx.previous[n] local counter = previous and ctx.reply[previous] local ref = k and ctx.refute[k % 4096]
	if ref and (ref.k ~= k or ctx.pass - ref.age > 4) then ref = nil end
	for _, u in ipairs(l) do
		local i, j = u[1], u[2] local code = i * 100 + j if n==0 and ctx.parallel then u.w=u.w+(ctx.parallel[u.id] or 0) end
		if n == 0 and ctx.policy then
			local prediction = ctx.policy[i * 1000 + j * 10 + (u[3] or 0)]
			if prediction then u.w = u.w + math.max(-1800, math.min(3500, prediction * 410)) end
		end
		if b[j] ~= 0 then u.w = u.w + (ctx.captures[captureKey(b[i], j, b[j])] or 0) end if ref and ref.move == code then u.w = u.w + 1300 end
		if quiet then
			if b.prevTake and j == b.prevTo then u.w = u.w + 1200 end
		else
			if not quiet and b[j] == 0 and not u[3] and A(b[i]) ~= 6 then u.w = u.w + (pst[b[i]][j] - pst[b[i]][i]) * b.s end
			if n<=3 and b[j]~=0 then
				if b.prevTake and j==b.prevTo then u.w=u.w+1100 end
				if V[A(b[i])]>V[A(b[j])] then local ex=exchange(b,u) if ex<0 then u.w=u.w-13000+ex end end
			end
			if n <= 3 and b.s == ctx.bot and ctx.profile and ctx.profile.n >= 3 and d >= 2 then
				local id = routeKey(b, u) * 100 + (b.prevPiece or 0) local cheap = ctx.tendency[id]
				if not cheap then
					local p = A(b[i]) local t = ctx.profile cheap = F(
						pattern(t)
							* (
								120 * (t.kind[p] or 0) / math.max(1, t.early) + 80 * (t.file[j % 10] or 0) / math.max(1, t.early)
								+ 28 * (t.reply[(b.prevPiece or 0) * 10 + p] or 0) + 28 * (t.routes[routeKey(b, u)] or 0)
							)
					) ctx.tendency[id] = cheap
				end
				u.w = u.w + math.min(240, cheap)
				if n <= 1 and k then
					local t = ctx.profile local w = t.weights local p = A(b[i])
					local signal = (w[p] or 0) + (w[10 + j % 10] or 0) + (w[200 + p * 100 + j] or 0) + (w[20 + 10 * (b.prevPiece or 0) + p] or 0)
					if b[j] ~= 0 then signal = signal + (w[101] or 0) + (w[110 + A(b[j])] or 0) end
					if b.prevTake and j == b.prevTo then signal = signal + (w[103] or 0) end if center[j] >= 5 then signal = signal + (w[107] or 0) end
					if (j - i) * b.s < 0 then signal = signal + (w[106] or 0) end
					if direct(b, i, j, p, b.s == 1 and b.bk or b.wk) then signal = signal + (w[102] or 0) end
					if t.memory[k] and t.memory[k] == uci(u) then signal = signal + 2 end
					u.w = u.w + math.min(1800, math.max(0, signal) * 700 * Adapt.confidence(t))
				end
			end
			if (n == 0 and d == 1 and A(b[i]) >= 2 and A(b[i]) <= 5 or n == 1 and A(b[i]) == 5) and hit(b, i, -b.s) then
				if not hit(b, j, -b.s) then u.w = u.w + 2300 + V[A(b[i])] end
			end
			if n == 0 and ctx.rank then local rank = ctx.rank[uci(u)] if rank then u.w = rank + math.min(80, u.w * 0.002) end end
			if n <= 1 and A(b[i]) == 1 and A(j - i) == 20 and (i % 10 == 4 or i % 10 == 5) then u.w = u.w + 25 end
			if old and old.id==u.id and not (n==0 and pv) or pvId == u.id then
				u.w = 100000
			elseif u.w < 10000 then
				u.w = u.w
					+ (ctx.kill[n] == code and 5000 or ctx.kill2[n] == code and 4200 or counter == code and 3400 or 0)
					+ math.min(2800, ctx.history[b.s * code] or 0)
					+ (
						previous
							and (ctx.continuationKeys[((previous * 10000 + code) * b.s) % 8192] == (previous * 10000 + code) * b.s and ctx.continuation[((previous * 10000 + code) * b.s) % 8192] or 0)
						or 0
					)
			end
			if d > 0 and n <= 2 and b[i] * b.s <= 2 and fork(b, b.s, A(b[i]), j) then u.w = u.w + 6500 end
			if d > 0 and n <= 2 and direct(b, i, j, A(b[i]), b.s == 1 and b.bk or b.wk) then u.w = u.w + 1450 end
			if d>=2 and n<=5 and b[j]==0 and not u[3] and A(b[i])>=2 and A(b[i])<=5 and hit(b,i,-b.s) and not hit(b,j,-b.s) then
				local id=(b[i]+6)*100+j u.threat=id u.w=u.w+130+(ctx.prevent[id] or 0)
			end
			if previous and previous % 100 == j and b[j] ~= 0 then u.w = u.w + 175 end
		end
	end
	local selective = static
		and narrow and not nullBranch and not exclude and not ctx.testing and d >= 5 and half < 74 and b.phase >= 3200 and A(beta) < 4000 and #l >= 6
		and not ctx.audit
	local lazy = #l > 4 and narrow and not selective if #l > 1 and not lazy then table.sort(l, order) end
	if selective then
		local hits = 0 local threshold = beta + 165 local probe = static >= beta - 180 and (not old or old.flag ~= -1 or old.depth < d - 3)
		local multi = d >= 7 and static >= beta - 40 and (not old or old.flag == 1)
		if probe or multi then
			for idx = 1, math.min(6, #l) do
				local u = l[idx] local i, j = u[1], u[2] local cap = probe and (b[j]~=0 or u[3]==5) and exchange(b, u) >= math.max(40, threshold - static)
				if cap or (multi and not u[3]) then
					ctx.previous[n + 1] = 100 * i + j apply(b, u) local checking = hit(b, king(b), -b.s) local v = 200000
					if cap and not checking then
						v = search(b, 0, -threshold, 1 - threshold, n + 1, tick, nil, ctx, false)
						if v and -v >= threshold then v = search(b, d - 4, -threshold, 1 - threshold, n + 1, tick, nil, ctx, false) end
						if v and -v >= threshold and A(v) < 8000 then undo(b, u) ctx.prob = ctx.prob + 1 return beta end
					end
					if v and multi then v = search(b, d - 4, -beta, 1 - beta, n + 1, tick, nil, ctx, false) if v and -v >= beta and A(v) < 8000 then hits = hits + 1 end end
					undo(b, u) if not v then return nil end if hits >= 3 then ctx.multi = ctx.multi + 1 return beta end
				end
			end
		end
	end
	local first, second, third = -200000, -200000, -200000
	for idx, u in ipairs(l) do
		if lazy then local bestIndex = idx for j = idx + 1, #l do if l[j].w > u.w then u = l[j] bestIndex = j end end l[bestIndex], l[idx] = l[idx], u end
		local code = u[1] * 100 + u[2] local recapture=b.prevTake and u[2]==b.prevTo and b[u[2]]~=0
		local skip = not recapture and not ctx.audit and quiet and d <= 0 and b.phase > 1800 and not u[3] and b[u[2]] ~= 0 and best + V[A(b[u[2]])] + 180 < a
		if quiet and not recapture and not ctx.audit and not skip and not u[3] and b[u[2]] ~= 0 then
			local i, j = u[1], u[2] if V[A(b[i])] > V[A(b[j])] and (n > 1 or d < 0) and exchange(b, u) < -110 then skip = true end
		end
		local from, to = u[1], u[2] local pc = A(b[from]) local epCapture = pc == 1 and to == b.e if
			narrow and d <= 3 and static and idx > 2 and not u[3] and b[to] == 0 and not epCapture and not ctx.audit
			and u.w < 1600 and (pc ~= 1 or (to >= 41 and to <= 78 and to ~= b.e))
			and (static + 100 * d <= a or idx > 3 * d and static + 22 * d <= a or idx > 4 + 2 * d * d and static < beta + 36 * d)
		then
			skip = true
		end
		local enemy = b.s == 1 and b.bk or b.wk local test = skip or d >= 2 and not check and b[to] == 0 and not u[3] and u.w < 3300
		local possible = test and (aligned[enemy][from] or pc == 6 or pc == 1 and to == b.e or direct(b, from, to, pc, enemy))
		if narrow and static and d<=2 and not check and not ctx.audit and not recapture and not u[3] and idx>3 and b[to]~=0 and b.phase>2300 and static+V[A(b[to])]+150*d<a and exchange(b,u)<0 then
			skip=true possible=true
		end
		if skip and not possible then
			ctx.pruned = ctx.pruned + 1
		else
			ctx.previous[n + 1] = code apply(b, u) local v local givesCheck = possible and hit(b, enemy, -b.s)
			if skip and not givesCheck then
				ctx.pruned = ctx.pruned + 1 undo(b, u)
			else
				local ext = singular==u.id and 1 or (negative==u.id and not check and -1 or 0)
				if n<=4 and d==1 and not narrow and not nullBranch and not ctx.quick and
					(recapture and A(u.y)>=3 or pc==1 and not u[3] and (u.x==1 and to>80 or u.x==-1 and to<40)) then ext=1 end
				local reduce = not ctx.audit
					and ext == 0 and (d >= 3 or d == 2 and idx > 5 and (narrow or n==0)) and idx > (n == 0 and 5 or narrow and 2 or 4)
					and not check and u.y == 0 and not u[3] and not epCapture
					and u.w < 3200 and not givesCheck and (pc ~= 1 or to ~= u.ep and to >= 41 and to <= 78 and (idx > 5 or narrow))
				if reduce then
					ctx.reduced = ctx.reduced + 1 local cut = math.min(
						d > 2 and d - 1 or d, 2 + (narrow and idx >= 7 and d >= 4 and 1 or 0) + (idx >= 13 and d >= 5 and 1 or 0) + (idx >= 18 and d >= 6 and 1 or 0)
					) if
						n == 0 and idx<=7 and d>2 or u.w > 1600 and n>0 or (ctx.history[-b.s * code] or 0) > 350
						or ( ctx.profile and ctx.bot and b.s == -ctx.bot and ctx.profile.n >= 3 and u.w > 300 and ctx.profile.checks / math.max(1, ctx.profile.early) > 0.18 )
					then
						cut = math.max(1, cut - 1)
					end
					local quality = ctx.history[-b.s * code] or 0 if narrow and quality < -250 and idx >= 8 and d >= 4 then cut = math.min(d - 1, cut + 1) end
					if n==0 and idx>=10 and d>=4 then cut=math.max(cut,3) end if quality > 800 or (ref and ref.move == code) then cut = math.max(1, cut - 1) end
					v = search(b, d - cut, -a - 1, -a, n + 1, tick, nil, ctx, nullBranch) if not v then undo(b, u) return nil end
					if -v>a then if d>=5 and cut>=2 and -v>a+100 and n<=5 and not nullBranch and not ctx.testing then ext=1 end v=nil end
				end
				local oldAlpha = a
				if n == 0 and d == 1 and ctx.collect and not ctx.fastRoot then
					oldAlpha = third v = search(b, 0, -200000, -third, 1, tick, nil, ctx) if not v then undo(b, u) return nil end local x = -v
					if x > first then
						first, second, third = x, first, second
					elseif x > second then
						second, third = x, second
					elseif x > third then third = x end
				end
				if not v and idx > 1 and d >= 1 and beta > a + 1 and not (n==0 and d==1 and ctx.collect and not ctx.fastRoot) then
					v = search(b, d - 1 + ext, -a - 1, -a, n + 1, tick, nil, ctx, nullBranch) if not v then undo(b, u) return nil end
					if -v > a and -v < beta then v = search(b, d - 1 + ext, -beta, -a, n + 1, tick, nil, ctx, nullBranch) end
				elseif not v then v = search(b, d - 1 + ext, -beta, -a, n + 1, tick, nil, ctx, nullBranch) end
				undo(b, u) if not v then return nil end
				if n == 0 then ctx.rootScores[#ctx.rootScores + 1] = { m = u, v = -v, flag = -v <= oldAlpha and -1 or -v >= beta and 1 or 0 } end
				if -v > best then best, m = -v, u end a = math.max(a, best) if best >= 99999 - n then break end
				if a >= beta then
					ctx.cuts = ctx.cuts + 1
					if k and d >= 2 and not nullBranch and not exclude then ctx.refute[k % 4096] = { k = k, age = ctx.pass, move = code } end
					if d > 0 and u.y ~= 0 then
						local id = captureKey(u.x, u[2], u.y) local prev = ctx.captures[id] or 0 local reward = math.min(175, 6 * d * d + 8)
						ctx.captures[id] = prev + reward * (1 - prev / 850) for j = 1, idx - 1 do
							local q = l[j]
							if q.y and q.y ~= 0 then local qid = captureKey(q.x, q[2], q.y) local bad = ctx.captures[qid] or 0 ctx.captures[qid] = bad - reward * 0.4 * (1 + bad / 650) end
						end
					end
					if d > 0 and u.y == 0 and not u[3] then
						if u.threat then ctx.prevent[u.threat]=math.min(900,(ctx.prevent[u.threat] or 0)+10*d*d) end
						for z=1,idx-1 do local id=l[z].threat if id then ctx.prevent[id]=math.max(-320,(ctx.prevent[id] or 0)-3*d*d) end end
						if ctx.kill[n] ~= code then ctx.kill2[n] = ctx.kill[n] ctx.kill[n] = code end
						if previous then ctx.reply[previous] = code end local id = b.s * code local value = ctx.history[id] or 0
						local reward = math.min(400, 4 * d * d + 6) ctx.history[id] = value + reward * (1 - value / 3000) for t = 1, idx - 1 do
							local q = l[t]
							if q.y == 0 and not q[3] then
								local key = b.s * (100 * q[1] + q[2]) local prev = ctx.history[key] or 0 ctx.history[key] = prev - reward * 0.4 * (1 + prev / 1800)
							end
						end
						if previous then
							local ci = (previous * 10000 + code) * b.s local slot = ci % 8192
							local cv = ctx.continuationKeys[slot] == ci and ctx.continuation[slot] or 0 ctx.continuationKeys[slot] = ci
							ctx.continuation[slot] = cv + math.min(100, d * d) * (1 - cv / 800)
						end
					end
					break
				end
			end
		end
	end
	if
		static and d >= 2 and m and m.y == 0 and not m[3] and not nullBranch and not exclude and A(best) < 3000 and ctx.repeatCount == cycle
		and ((best >= beta and best > static) or (best <= alpha and best < static))
	then
		local ci = corrIndex(b)
		ctx.correction[ci] = math.max(-36, math.min(36, (ctx.correction[ci] or 0) * 0.96 + math.max(-120, math.min(120, best - static)) * 0.05))
	end
	if k and quiet and not ctx.quick and not nullBranch and A(best) < 99000 and ctx.repeatCount == cycle then
		local slot = k % 8192 local row = ctx.qcache[slot] or {} row.age = ctx.pass
		row.half, row.k, row.v, row.d, row.narrow = half, k, best, d, narrow
		row.to, row.root, row.f = b.prevTake and b.prevTo or 0, n == 1, best <= alpha and -1 or best >= beta and 1 or 0 ctx.qcache[slot] = row
	end
	if
		k and not exclude and d > 0 and not ctx.quick and not nullBranch and m
		and A(best) < 99000 and ctx.repeatCount == cycle and (not old or old.depth <= requested)
	then
		remember(ctx,k,half,requested,best,m.id or packMove(m),best<=alpha and -1 or best>=beta and 1 or 0)
	end
	return best, m
end
local piece = { P = 1, N = 2, B = 3, R = 4, Q = 5, K = 6 }
local function square(s) if not s or not s:match("^[a-h][1-8]$") then return nil end return (tonumber(s:sub(2)) + 1) * 10 + s:byte() - 96 end
local function fen(t)
	local rows, side, rights, ep, half, full = t:match("^%s*([%a1-8/]+)%s+([wb])%s+([KQkq%-]+)%s+([a-h36%-]+)%s*(%d*)%s*(%d*)%s*$")
	if not rows or rows:find("//", 1, true) or rows:sub(1, 1) == "/" or rows:sub(-1) == "/" then return end
	if (half == "") ~= (full == "") or full ~= "" and (tonumber(full) < 1 or tonumber(full) > 1000000 or tonumber(half) > 1000000) then return end
	if rights ~= "-" and (rights:find("-", 1, true) or #rights > 4 or rights:find("(.).*%1")) then return end
	local b = { s = side == "w" and 1 or -1, e = 0, half = tonumber(half) or 0 } local r, wk, bk = 9, 0, 0
	if full ~= "" then b.ply = 2 * (tonumber(full) - 1) + (side == "b" and 1 or 0) end
	for row in rows:gmatch("[^/]+") do
		local f = 1
		for c in row:gmatch(".") do
			local p = piece[c:upper()]
			if p then
				if p == 1 and (r == 9 or r == 2) then return end b[10 * r + f] = c == c:upper() and p or -p
				if c == "K" then
					wk = wk + 1
				elseif c == "k" then bk = bk + 1 end
				f = f + 1
			elseif tonumber(c) then for _ = 1, tonumber(c) do b[10 * r + f] = 0 f = f + 1 end else return end
		end
		if f ~= 9 then return end r = r - 1
	end
	if r ~= 1 or wk ~= 1 or bk ~= 1 then return end
	for i, c in pairs({ [21] = "Q", [28] = "K", [91] = "q", [98] = "k" }) do if not rights:find(c, 1, true) then b[-i] = true end end
	if ep ~= "-" then b.e = square(ep) if not b.e or F(b.e / 10) ~= (b.s == 1 and 7 or 4) or b[b.e] ~= 0 or b[b.e - b.s * 10] ~= -b.s then return end end
	for _, i in ipairs(S) do if b[i] == -6 * b.s and hit(b, i, b.s) then return end end
	return b
end
local function clean(t)
	return (
		t:gsub("<.->", "")
			:gsub(" ", " ") :gsub(" ", " ") :gsub("​", "") :gsub("️", "") :gsub("♘", "N") :gsub("♞", "N") :gsub("♗", "B") :gsub("♝", "B") :gsub("♖", "R")
			:gsub("♜", "R") :gsub("♕", "Q") :gsub("♛", "Q") :gsub("♔", "K") :gsub("♚", "K") :gsub("♙", "")
			:gsub("♟", "") :gsub("0%-0", "O-O") :gsub("O%-O%-0", "O-O-O") :gsub("[+#!?]", "") :gsub("–", "-") :gsub("×", "x")
	)
end
local function notation(b, t)
	t = clean(t) local castle = t == "O-O" or t == "O-O-O" local direct = t:match("^[a-h][1-8][a-h][1-8][qrbn]?$")
	local p, file, rank, capture, dest, prom = t:match("^([KQRBN]?)([a-h]?)([1-8]?)(x?)([a-h][1-8])=?([QRBN]?)$")
	if not p and not castle and not direct then return end local found
	for _, m in ipairs(moves(b)) do
		local i, j = m[1], m[2] local yes = false
		if castle then
			yes = b[i] == 6 * b.s and j - i == (t == "O-O" and 2 or -2)
		elseif direct then
			yes = uci(m) == t
		else
			local takes = b[j] ~= 0 or (b[i] == b.s and j == b.e) yes = A(b[i]) == (piece[p] or 1)
				and square(dest) == j and piece[prom] == m[3] and (file == "" or i % 10 == file:byte() - 96)
				and (rank == "" or F(i / 10) == tonumber(rank) + 1) and (capture == "x") == takes
		end
		if yes then if found then return end found = m end
	end
	return found
end
local lines = {
	"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8", "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3", "e2e4e7e5g1f3d7d6d2d4e5d4f3d4g8f6b1c3f8e7",
	"e2e4e7e5g1f3b8c6d2d4e5d4f3d4f8c5c1e3d8f6", "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6", "e2e4e7e5f1c4g8f6d2d3f8c5g1f3b8c6", "e2e4e7e5b1c3g8f6f1c4b8c6d2d3", "e2e4e7e5f2f4e5f4g1f3g7g5h2h4g5g4f3e5",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8", "e2e4c7c5c2c3g8f6e4e5f6d5d2d4c5d4g1f3",
	"e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7", "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3d8b6", "e2e4e7e6d2d4d7d5e4d5e6d5f1d3g8f6", "e2e4c7c6d2d4d7d5e4e5c8f5g1f3e7e6f1e2c6c5", "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6",
	"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6", "e2e4d7d6d2d4g8f6b1c3g7g6g1f3f8g7f1e2e8g8", "e2e4g7g6d2d4f8g7b1c3d7d6g1f3", "e2e4g8f6e4e5f6d5d2d4d7d6g1f3", "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3",
	"d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5", "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5", "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2", "d2d4d7d5g1f3g8f6c2c4e7e6b1c3f8e7", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5",
	"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5", "d2d4g8f6c2c4g7g6b1c3d7d5c4d5f6d5e2e4d5c3b2c3f8g7", "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6", "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1", "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5",
	"c2c4c7c5g1f3b8c6b1c3g8f6g2g3g7g6", "g1f3d7d5g2g3g8f6f1g2e7e6e1g1f8e7", "g1f3g8f6c2c4g7g6b1c3f8g7e2e4d7d6", "b2b3e7e5c1b2b8c6e2e3g8f6", "f2f4d7d5g1f3g8f6e2e3g7g6",
	"e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4d1d4d8d4f3d4", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5a4b3d7d5d4e5c8e6", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5e4d5f6d5f3e5c6e5e1e5c7c6", "e2e4e7e5g1f3b8c6f1b5f7f5b1c3f5e4c3e4d7d5f3e5d5e4e5c6d8g5", "e2e4e7e5g1f3b8c6f1b5f8c5c2c3g8f6e1g1e8g8d2d4c5b6",
	"e2e4e7e5g1f3b8c6f1b5d7d6d2d4c8d7b1c3g8f6e1g1f8e7", "e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4e5d4e1g1d7d6", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4c1d2b4d2b1d2d7d5", "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4", "e2e4e7e5g1f3b8c6f1c4g8f6d2d4e5d4e1g1f6e4f1e1d7d5c4d5d8d5b1c3",
	"e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8d2d3d7d6c1g5", "e2e4e7e5g1f3b8c6b1c3g8f6d2d4e5d4f3d4f8b4d4c6b7c6f1d3d7d5", "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5d8e7d1e2f6d5", "e2e4e7e5g1f3b8c6d2d4e5d4c2c3d7d5e4d5d8d5c3d4f8b4b1c3", "e2e4e7e5g1f3g8f6d2d4f6e4f1d3d7d5f3e5b8d7e1g1f8d6",
	"e2e4e7e5g1f3d7d6d2d4g8f6b1c3b8d7f1c4f8e7e1g1e8g8", "e2e4e7e5g1f3f7f5f3e5d8f6d2d4d7d6e5c4f5e4b1c3", "e2e4e7e5g1f3f7f6f3e5f6e5d1h5e8e7h5e5e7f7f1c4d7d5c4d5", "e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7", "e2e4e7e5d1f3b8c6f1c4g8f6d2d3c6d4f3d1d7d5",
	"e2e4e7e5f1c4f8c5d1h5d8e7g1f3b8c6e1g1g8f6", "e2e4e7e5b1c3b8c6f2f4e5f4g1f3g7g5d2d4g5g4c1f4", "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4d1f3b8c6", "e2e4e7e5f2f4d7d5e4d5e5e4d2d3g8f6d3e4f6e4g1f3", "e2e4e7e5d2d4e5d4d1d4b8c6d4e3g8f6b1c3f8b4c1d2e8g8",
	"e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7f1e1e7e5b5c6d7c6", "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7e1g1b8c6c2c3g8f6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6f1e2f8e7e1g1e8g8f2f4b8c6", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3e8g8",
	"e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6f1d3f8c5d4b3c5e7", "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6f2f4e7e6", "e2e4c7c5b1c3d7d6f2f4g7g6g1f3f8g7f1c4b8c6d2d3", "e2e4c7c5d2d4c5d4c2c3d4c3b1c3b8c6g1f3d7d6f1c4e7e6", "e2e4c7c5c2c3d7d5e4d5d8d5d2d4g8f6g1f3c8g4f1e2",
	"e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c2c4b8c6c1e3", "e2e4e7e6d2d4d7d5b1d2c7c5e4d5e6d5g1f3b8c6f1b5f8d6", "e2e4e7e6d2d4d7d5b1c3g8f6c1g5f8e7e4e5f6d7g5e7d8e7f2f4", "e2e4e7e6d2d4d7d5b1c3d5e4c3e4b8d7g1f3g8f6e4f6d7f6", "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3e7e6g1f3f8b4",
	"e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4", "e2e4c7c6d2d4d7d5e4e5c6c5d4c5e7e6c1e3b8d7f1b5", "e2e4d7d5e4d5g8f6d2d4f6d5g1f3g7g6f1e2f8g7e1g1", "e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6f3e5", "e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1d3b8a6",
	"e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6e5d6c7d6b1c3", "e2e4b8c6d2d4d7d5e4e5c8f5c2c3e7e6f1d3f5d3d1d3", "e2e4b7b6d2d4c8b7f1d3e7e6g1f3g8f6d1e2", "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8f1d3", "d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1c2a7a6",
	"d2d4d7d5c2c4c7c6g1f3g8f6b1c3e7e6e2e3b8d7f1d3d5c4d3c4b7b5", "d2d4d7d5c2c4c7c6c4d5c6d5b1c3g8f6c1f4b8c6e2e3c8f5", "d2d4d7d5c2c4d5c4e2e4e7e5g1f3e5d4f1c4b8c6e1g1", "d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3c8e6f1g2", "d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6c2c3d8b6d1b3",
	"d2d4g8f6g1f3g7g6c1f4f8g7e2e3e8g8f1e2d7d6e1g1", "d2d4g8f6c1g5f6e4g5f4c7c5d4d5d8b6f4c1e7e6", "d2d4g8f6c2c4e7e6g1f3b7b6g2g3c8a6b2b3f8b4c1d2b4e7", "d2d4g8f6c2c4e7e6g1f3f8b4c1d2d8e7g2g3b8c6f1g2", "d2d4g8f6c2c4e7e6b1c3f8b4d1c2e8g8a2a3b4c3c2c3b7b6",
	"d2d4g8f6c2c4e7e6b1c3f8b4f2f3d7d5a2a3b4c3b2c3e8g8", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6f2f3e8g8c1e3e7e5d4d5", "d2d4g8f6c2c4g7g6g1f3f8g7g2g3e8g8f1g2d7d6e1g1b8d7", "d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5a6c8a6b1c3d7d6", "d2d4g8f6c2c4e7e5d4e5f6g4c1f4b8c6g1f3f8b4b1d2",
	"d2d4e7e6c2c4d7d5b1c3c7c5c4d5e6d5g1f3b8c6g2g3", "d2d4c7c5d4d5g8f6b1c3d7d6e2e4g7g6g1f3f8g7", "d2d4d7d6e2e4g8f6b1c3e7e5g1f3b8d7f1c4f8e7", "c2c4g8f6b1c3e7e5g1f3b8c6g2g3f8b4f1g2e8g8", "c2c4e7e6b1c3d7d5d2d4g8f6g1f3f8e7c1g5e8g8",
	"c2c4c7c6d2d4d7d5g1f3g8f6e2e3c8f5b1c3e7e6", "g1f3d7d5c2c4d5d4g2g3b8c6f1g2e7e5d2d3g8f6", "g1f3c7c5c2c4b8c6b1c3g8f6g2g3d7d5c4d5f6d5", "g2g3d7d5f1g2e7e5d2d3b8c6g1f3g8f6e1g1f8e7", "b2b4e7e5c1b2f8b4b2e5g8f6g1f3e8g8",
	"f2f4e7e5f4e5d7d6e5d6f8d6g1f3g7g5d2d4", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5e4d5f6d5f3e5c6e5e1e5c7c6", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3b7b5a4b3f8c5c2c3d7d6e1g1e8g8", "e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4d1d4d8d4f3d4", "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6b5c6d7c6d4e5d6f5d1d8e8d8",
	"e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5c2c3e8g8e1g1d7d6f1e1", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4b5f6e4c3d4c5b6", "e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4d7d6e1g1a5b6", "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4", "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8d2d3d7d6c1g5b4c3b2c3d8e7",
	"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5d8e7d1e2f6d5c2c4c8a6", "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8e7e1g1b8c6c2c4c6b4", "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4g1f3f8e7d2d4e8g8", "e2e4e7e5g1f3f7f5f3e5d8f6d2d4d7d6e5c4f5e4b1c3", "e2e4e7e5f1c4b8c6d1h5g7g6h5f3g8f6g1e2f8g7d2d3e8g8",
	"e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7d2d3d7d6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7e1c1b8d7", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2b7b5", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8d1d2b8c6f1c4c8d7e1c1", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5c3d5f8e7",
	"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3e8g8f1e2", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7c1e3a7a6d1d2g8f6e1c1f8b4", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6f1d3f8c5d4b3c5a7d1e2b8c6", "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3f8g7h2h3g8f6b1c3e8g8", "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7e1g1b8c6c2c3g8f6f1e1",
	"e2e4c7c5c2c3d7d5e4d5d8d5d2d4g8f6g1f3c8g4f1e2e7e6", "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6f2f4e7e6g1f3g8e7", "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8c7g4g7h8g8", "e2e4e7e6d2d4d7d5b1c3g8f6c1g5f8e7e4e5f6d7g5e7d8e7f2f4e8g8g1f3c7c5", "e2e4e7e6d2d4d7d5b1d2c7c5e4d5d8d5g1f3c5d4f1c4d5d6e1g1g8f6",
	"e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3d8b6a2a3g8h6b2b4c5d4", "e2e4c7c6d2d4d7d5e4e5c8f5g1f3e7e6f1e2c6c5e1g1b8c6c1e3c5d4", "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6h2h4h7h6g1f3b8d7h4h5g6h7f1d3h7d3", "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3e7e6g1f3f8b4c4d5f6d5", "e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1d3b8a6e1g1c7c5",
	"e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6f1c4c8f5", "e2e4g8f6e4e5f6d5d2d4d7d6g1f3c8g4f1e2e7e6e1g1f8e7", "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1c7c6f1d3d5c4d3c4f6d5", "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8f1d3b8d7d1c2f8e8", "d2d4d7d5c2c4c7c6g1f3g8f6b1c3e7e6e2e3b8d7f1d3d5c4d3c4b7b5c4d3a7a6",
	"d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5e2e3e7e6f1c4f8b4e1g1e8g8", "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1a7a6d1e2b7b5", "d2d4d7d5c1f4c7c5e2e3b8c6c2c3d8b6d1b3c5c4b3c2c8f5c2c1", "d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8e7f1g2e8g8e1g1d5c4d1c2a7a6a2a4c8d7", "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5g1f3c7c5e1g1b8c6a2a3b4c3b2c3",
	"d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8c6d4d5c6e7f3e1f6d7", "d2d4g8f6c2c4g7g6b1c3d7d5c4d5f6d5e2e4d5c3b2c3f8g7f1c4c7c5g1e2b8c6", "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6g1f3f8g7f1e2e8g8", "d2d4g8f6g1f3g7g6c1f4f8g7e2e3d7d6h2h3e8g8f1e2c7c5e1g1b8c6", "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1e8g8c2c4d7d6b1c3d8e8",
	"c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2d5b6e1g1f8e7", "c2c4c7c5b1c3g8f6g1f3b8c6g2g3g7g6f1g2f8g7e1g1e8g8d2d4c5d4f3d4", "g1f3g8f6c2c4e7e6g2g3d7d5f1g2f8e7e1g1e8g8d2d4d5c4", "g1f3d7d5g2g3g8f6f1g2c7c6e1g1c8f5d2d3e7e6b1d2f8e7", "b2b3d7d5c1b2g8f6e2e3c8f5g1f3e7e6c2c4c7c6",
	"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3f8c5d2d3d7d6e1g1e8g8", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3d7d6f3g5c8e6g5e6f7e6b3e6c6d4", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8c5c2c3b7b5a4c2d7d5e4d5d8d5", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1b7b5a4b3c8b7d2d3f8c5a2a4d7d6", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6c4b3c5a7h2h3h7h6b1d2f8e8",
	"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4b5f6e4c3d4c5b6b1c3e8g8", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5e5f6d5c4f6g7h8g8c3d4c5b4b1c3g8g7e1g1c8h3", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4c1d2b4d2b1d2d7d5e4d5f6d5", "e2e4e7e5g1f3b8c6f1c4f8c5d2d3d7d6c2c3g8f6e1g1e8g8f1e1a7a6", "e2e4e7e5g1f3b8c6f1c4g8f6d2d4e5d4e4e5d7d5c4b5f6e4f3d4c8d7",
	"e2e4e7e5g1f3b8c6b1c3g8f6d2d4e5d4f3d4f8b4d4c6b7c6f1d3d7d5", "e2e4e7e5g1f3g8f6d2d4f6e4f1d3d7d5f3e5b8d7e1g1d7e5d4e5", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e5f1b5c8d7b5d7d8d7d4f5d6d5c1g5d5d4", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e5d4e2f8e7c1g5e8g8g5f6e7f6c3d5", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3b8c6c1g5e7e6d1d2a7a6e1c1c8d7",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f1e2e7e5d4b3f8e7e1g1e8g8c1e3c8e6", "e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c2c4b8c6c1e3g8f6b1c3e8g8", "e2e4e7e6d2d4d7d5e4d5e6d5f1d3f8d6g1f3g8f6e1g1e8g8c1g5c7c6", "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4e8g8f1d3b8c6", "e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4d1b3d8d7",
	"e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g2g4f5g6g1e2c6c5h2h4h7h5", "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8f5c1d2e7e6", "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5h4b7b6c4d5f6d5", "d2d4d7d5c2c4e7e6b1c3g8f6g1f3f8e7c1f4e8g8e2e3c7c5d4c5e7c5", "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2e7e6g1f3f8d6f4g3e8g8",
	"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8g1f3d7d5f1d3c7c5e1g1d5c4d3c4", "d2d4g8f6c2c4e7e6b1c3f8b4d1c2d7d5c4d5e6d5c1g5h7h6g5h4c7c5", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8a6f1e1c7c6", "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2c8e6e1g1f8e7d2d4e5d4f3d4", "c2c4e7e5b1c3g8f6g2g3d7d5c4d5f6d5f1g2d5b6g1f3b8c6e1g1f8e7",
	"g1f3d7d5g2g3g8f6f1g2e7e6e1g1f8e7d2d4e8g8c2c4d5c4d1c2a7a6", "g1f3g8f6g2g3d7d5f1g2g7g6e1g1f8g7d2d3e8g8b1d2c7c5e2e4b8c6", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6c4b3c5a7b1d2h7h6d2f1f8e8f1g3c8e6", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8f1e1a7a6b1d2c5a7c4b3h7h6d2f1f8e8f1g3", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8f1e1a7a5b1d2c8e6c4b5d8b8",
	"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4f3e5f8d6", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8h2h3c6a5b3c2c7c5d2d4d8c7", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3d7d6c2c3e8g8d2d4c8g4c1e3e5d4c3d4", "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4e4d6b5c6d7c6d4e5d6f5d1d8e8d8b1c3d8e8", "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7f1d3d5c4d3c4c7c5e1g1a7a6d1e2b7b5",
	"d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1c7c6f1d3d5c4d3c4f6d5g5e7d8e7e1g1d5c3c1c3e6e5", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5e1g1b8c6d4d5c6e7f3e1f6d7c1e3f7f5f2f3f5f4", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4e5d6e5d1d8f8d8c1g5d8e8c3d5f6d5", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2b7b5e1c1f8e7c1b1e8g8", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6f2f3b8d7d1d2f8e7e1c1e8g8g2g4b7b5g4g5f6h5",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1g5e7e6f2f4f8e7d1f3d8c7e1c1b8d7f1d3", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3f8g7f2f3e8g8d1d2b8c6f1c4c8d7e1c1a8c8", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5c3d5f8e7", "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8c7g4g7h8g8g7h7c5d4", "e2e4c7c6d2d4d7d5e4d5c6d5f1d3b8c6c2c3g8f6c1f4c8g4d1b3d8d7b1d2e7e6g1f3f8d6",
	"d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5g1f3c7c5e1g1b8c6a2a3b4c3b2c3d5c4d3c4d8c7", "e2e4e7e5g1f3b8c6f1c4c6d4f3d4e5d4e1g1d7d6c2c3d4c3b1c3g8f6d2d4f8e7", "d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6a2a3g8e7b2b4e7g6c1b2g6e5f3e5c6e5d1d4",
}
local punish = {
	"e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5f6d5g5f7e8f7d1f3f7e6b1c3c6b4e1g1c7c6d2d4", "e2e4e7e5g1f3g8f6f3e5f6e4d1e2d8e7e2e4d7d6d2d4d6e5d4e5b8c6b1c3", "e2e4e7e5g1f3d7d6f1c4c8g4b1c3g7g6f3e5g4d1c4f7e8e7c3d5",
}
local transposed = {
	"e2e4b8c6g1f3e7e5", "e2e4e7e5f1b5b8c6g1f3", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1d7d6a4b3b7b5", "e2e4e7e5g1f3b8c6c2c3f8c5f1c4", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3d7d6d2d3g8f6",
	"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3e8g8e1g1d7d6", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6f1e1e8g8", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1e8g8c2c3d7d6", "e2e4d7d6g1f3e7e5", "e2e4e7e5d2d4d7d6g1f3",
	"e2e4e7e5d2d4b8c6g1f3", "e2e4e7e5f1c4f8c5d2d3g8f6", "e2e4e7e5f1c4g8f6d2d3b8c6g1f3f8c5", "b1c3e7e5e2e4", "e2e4g8f6b1c3e7e5",
	"e2e4e7e5b1c3b8c6f1c4g8f6", "e2e4e7e5f2f4e5f4h2h4g7g5g1f3", "e2e4c7c5d2d4d7d6g1f3", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4a7a6b1c3g8f6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6d4b3e7e5c1e3",
	"e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3d7d6d4b5e7e5", "e2e4e7e6g1f3c7c5", "e2e4c7c5d2d4e7e6g1f3", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4d8c7b1c3b8c6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g7g6b1c3g8f6",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6f2f3f8g7c1e3", "c2c3c7c5e2e4", "e2e4e7e6b1c3d7d5d2d4", "e2e4e7e6e4e5d7d5d2d4", "e2e4e7e6d2d4d7d5e4e5c7c5g1f3b8c6c2c3",
	"e2e4e7e6d2d4d7d5e4e5c7c5c2c3d8b6g1f3b8c6", "d2d4c7c6e2e4", "e2e4c7c6e4e5d7d5d2d4", "e2e4c7c6d2d4d7d5e4e5c8f5f1e2e7e6g1f3", "e2e4c7c6b1c3d7d5d2d4",
	"e2e4d7d5e4d5d8d5b1c3d5a5g1f3g8f6d2d4", "e2e4d7d5e4d5d8d5b1c3d5a5d2d4c7c6g1f3g8f6", "e2e4d7d6b1c3g8f6d2d4", "e2e4d7d6d2d4g7g6b1c3g8f6", "e2e4d7d6d2d4g8f6b1c3g7g6f1e2f8g7g1f3",
	"d2d4g7g6e2e4", "e2e4g7g6b1c3f8g7d2d4", "e2e4g8f6e4e5f6d5g1f3d7d6d2d4", "d2d4g8f6c1f4d7d5", "d2d4g7g6c2c4g8f6",
	"d2d4g8f6c2c4g7g6b1c3d7d6e2e4f8g7", "d2d4g8f6c2c4g7g6b1c3f8g7g1f3d7d6e2e4", "d2d4g8f6c2c4c7c5b1c3e7e6d4d5", "g2g3f7f5d2d4", "d2d4f7f5g2g3g7g6f1g2g8f6",
	"d2d4f7f5g2g3g8f6g1f3g7g6f1g2", "c2c4e7e5b1c3b8c6g1f3g8f6", "c2c4e7e5b1c3g8f6g2g3b8c6g1f3", "c2c4c7c5b1c3b8c6g1f3", "c2c4c7c5g1f3g8f6b1c3b8c6",
	"c2c4c7c5g1f3b8c6g2g3g8f6b1c3", "c2c4c7c5g1f3b8c6b1c3g7g6g2g3g8f6", "g1f3d7d5g2g3e7e6f1g2g8f6", "g1f3g7g6c2c4g8f6", "b2b3b8c6c1b2e7e5",
	"b2b3e7e5e2e3b8c6c1b2", "f2f4g8f6g1f3d7d5", "f2f4d7d5e2e3g8f6g1f3", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1e8g8a4b3b7b5", "e2e4e7e5g1f3b8c6d2d4d7d6f1b5",
	"e2e4e7e5g1f3b8c6f1b5d7d6b1c3c8d7d2d4", "e2e4e7e5g1f3b8c6f1b5d7d6d2d4c8d7e1g1g8f6b1c3", "e2e4e7e5g1f3b8c6b1c3f8b4f1b5g8f6", "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4d2d3e8g8e1g1", "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1d7d6d2d3e8g8",
	"e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6d1e2d8e7e4e5", "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6e4e5f6d5d1e2d8e7", "e2e4f7f6g1f3e7e5", "e2e4b8c6d1h5e7e5", "e2e4e7e5d1h5b8c6h5f3g7g6f1c4",
	"e2e4b8c6d1f3e7e5", "e2e4e7e5d1f3g8f6f1c4b8c6", "e2e4b8c6b1c3e7e5", "e2e4e7e5b1c3b8c6f2f4e5f4d2d4g7g5g1f3", "e2e4e7e5d2d4e5d4d1d4g8f6d4e3b8c6",
	"e2e4e7e5d2d4e5d4d1d4b8c6d4e3g8f6c1d2f8b4b1c3", "e2e4c7c5f1b5b8c6g1f3", "e2e4c7c5g1f3g7g6f1b5b8c6", "e2e4c7c5g1f3b8c6f1b5g7g6e1g1e7e5f1e1f8g7", "e2e4c7c5g1f3d7d6f1b5c8d7b5d7d8d7c2c3b8c6e1g1",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6c1g5a7a6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4e7e6b1c3g8f6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3e7e6f1e2f8e7f2f4e8g8e1g1", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3f8g7c2c4", "b1c3c7c5e2e4",
	"e2e4c7c5g2g3b8c6b1c3", "e2e4c7c5b1c3g7g6g2g3b8c6", "e2e4c7c5b1c3b8c6g2g3g7g6d2d3f8g7f1g2", "e2e4c7c5b1c3b8c6g2g3g7g6f1g2d7d6d2d3f8g7", "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7f2f4d7d6d2d3",
	"e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3e7e6f2f4d7d6", "e2e4c7c5f2f4d7d6b1c3", "e2e4c7c5b1c3g7g6f2f4d7d6", "e2e4c7c5b1c3d7d6f2f4g7g6f1c4f8g7g1f3", "e2e4c7c5b1c3d7d6f2f4g7g6g1f3b8c6f1c4f8g7",
	"e2e4c7c5d2d4c5d4c2c3d4c3b1c3d7d6g1f3b8c6", "e2e4c7c5d2d4c5d4c2c3d4c3b1c3b8c6f1c4d7d6g1f3", "e2e4c7c5c2c3d7d5e4d5d8d5g1f3g8f6d2d4", "e2e4g7g6g1f3c7c5", "e2e4c7c5g1f3g7g6d2d4c5d4f3d4f8g7c1e3b8c6c2c4",
	"e2e4e7e6d2d4g8f6b1c3d7d5", "e2e4c7c6d2d4d7d5e4d5c6d5c2c4e7e6b1c3g8f6", "e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3e7e6b1c3", "e2e4c7c6d2d4d7d5e4d5c6d5c2c3b8c6f1d3", "e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6c2c3b8c6",
	"e2e4d7d5e4d5g8f6d2d4f6d5f1e2g7g6g1f3", "e2e4d7d5e4d5d8d5d2d4d5d6b1c3", "e2e4d7d5e4d5d8d5b1c3d5d6g1f3g8f6d2d4", "e2e4d7d5e4d5d8d5b1c3d5d6d2d4c7c6g1f3g8f6", "e2e4g8f6e4e5f6d5d2d4d5b6c2c4d7d6",
	"d2d4b8c6e2e4", "d2d4b7b6e2e4", "e2e4b7b6d2d4e7e6f1d3c8b7", "d2d4d7d5c2c4c7c6g1f3g8f6b1c3b8d7e2e3e7e6", "d2d4d7d5c2c4c7c6c4d5c6d5c1f4g8f6b1c3",
	"d2d4d7d5c2c4c7c6c4d5c6d5b1c3b8c6c1f4g8f6", "d2d4d7d5c2c4e7e5d4e5d5d4g2g3b8c6g1f3", "d2d4g7g6g1f3g8f6", "d2d4g8f6c1f4g7g6g1f3", "d2d4g8f6g1f3g7g6c1f4f8g7e2e3d7d6f1e2e8g8",
	"d2d4g8f6c1g5f6e4g5f4c7c5f4c1d8b6d4d5", "d2d4g8f6g1f3e7e6c2c4", "d2d4g8f6c2c4b7b6g1f3e7e6", "d2d4g8f6c2c4e7e6g2g3b7b6g1f3", "d2d4g8f6c2c4e7e6g1f3b7b6b2b3c8a6g2g3",
	"d2d4g8f6c2c4e7e6g1f3f8b4c1d2b8c6g2g3d8e7", "d2d4g8f6c2c4g7g6b1c3f8g7f2f3d7d6e2e4", "d2d4g8f6c2c4g7g6g2g3f8g7g1f3", "d2d4g8f6c2c4g7g6g1f3f8g7g2g3d7d6f1g2e8g8", "d2d4g8f6c2c4e7e5d4e5f6g4g1f3b8c6c1f4",
	"d2d4c7c5d4d5d7d6b1c3g8f6", "d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6", "d2d4c7c5d4d5g8f6b1c3d7d6g1f3g7g6e2e4", "d2d4d7d6b1c3g8f6e2e4", "d2d4d7d6e2e4e7e5b1c3g8f6",
	"d2d4d7d6e2e4g8f6b1c3b8d7g1f3e7e5", "d2d4d7d6e2e4g8f6b1c3e7e5f1c4b8d7g1f3", "c2c4g8f6b1c3b8c6g1f3e7e5", "c2c4c7c6d2d4d7d5g1f3c8f5e2e3g8f6", "g1f3d7d5c2c4d5d4g2g3b8c6d2d3e7e5f1g2",
	"g2g3e7e5f1g2d7d5", "g2g3d7d5d2d3e7e5f1g2", "g2g3d7d5f1g2b8c6d2d3e7e5", "g2g3d7d5f1g2e7e5g1f3b8c6d2d3", "g2g3d7d5f1g2e7e5d2d3g8f6g1f3b8c6",
	"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3f8c5a4b3b7b5", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6d2d3b7b5a4b3f8c5e1g1d7d6c2c3", "e2e4e7e5g1f3b8c6f1b5f8c5d2d3g8f6", "e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5e1g1e8g8c2c3", "e2e4e7e5g1f3b8c6f1b5g8f6d2d3f8c5c2c3d7d6e1g1e8g8",
	"e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5e1g1d7d6d2d4", "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3d6d5", "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7", "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8e7c2c4b8c6e1g1", "e2e4e7e5b1c3g8f6f2f4d7d5f4e5f6e4d2d4f8e7g1f3",
	"e2e4b8c6f1c4e7e5", "e2e4e7e5f1c4b8c6d1h5g7g6h5f3g8f6d2d3f8g7g1e2", "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6b5a3a7a6c1g5", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6c1e3d8c7b1c3", "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3a7a6c1e3d8c7",
	"e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3d8c7c1e3g8f6d1d2a7a6", "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7d2d3", "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3g8f6h2h3f8g7", "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6d2d3f8g7b1c3g8f6h2h3", "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6a2a3d8b6g1f3",
	"e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3g8h6a2a3d8b6", "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6g1f3h7h6h2h4", "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6h2h4b8d7g1f3h7h6", "e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6f1c4c7c6g1f3", "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3b8d7f1d3e8g8",
	"d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3e8g8d1c2b8d7f1d3", "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4a7a6e1g1c7c5", "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5d1e2a7a6e1g1", "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2b8c6e1g1e7e5", "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5g7g6e2e4d7d6",
	"d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6e2e4", "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6f1e2f8g7g1f3", "d2d4g8f6g1f3g7g6c1f4d7d6e2e3f8g7", "d2d4g8f6g1f3g7g6c1f4f8g7h2h3d7d6e2e3", "d2d4g8f6g1f3g7g6c1f4f8g7e2e3e8g8h2h3d7d6",
	"d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7c2c4e8g8e1g1", "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1d7d6c2c4e8g8", "c2c4c7c5b1c3g8f6g2g3b8c6g1f3", "c2c4c7c5b1c3g8f6g1f3g7g6g2g3b8c6", "g1f3e7e6c2c4g8f6",
	"g1f3g8f6g2g3e7e6c2c4", "g1f3d7d5g2g3c7c6f1g2g8f6", "g1f3d7d5g2g3g8f6f1g2c8f5e1g1c7c6", "g1f3d7d5g2g3g8f6f1g2c7c6d2d3c8f5e1g1", "b2b3g8f6c1b2d7d5",
	"b2b3d7d5e2e3g8f6c1b2", "b2b3d7d5c1b2c8f5e2e3g8f6", "b2b3d7d5c1b2g8f6g1f3c8f5e2e3", "b2b3d7d5c1b2g8f6e2e3c8f5c2c4e7e6g1f3", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3f8c5a4b3b7b5",
	"e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3b7b5a4b3f8c5e1g1d7d6d2d3", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4b3b7b5", "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1b7b5a4b3f8c5d2d3c8b7", "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8c4b3a7a6f1e1", "e2e4e7e5g1f3b8c6f1c4f8c5d2d3d7d6e1g1g8f6c2c3",
	"e2e4c7c5g1f3d7d6d2d4c5d4f3d4b8c6b1c3g8f6", "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3b8c6c1g5a7a6d1d2e7e6", "e2e4e7e6d2d4d7d5e4d5e6d5g1f3f8d6f1d3", "e2e4e7e6d2d4d7d5e4d5e6d5f1d3g8f6g1f3f8d6", "e2e4e7e6d2d4d7d5e4d5e6d5f1d3f8d6g1f3g8f6c1g5e8g8e1g1",
	"e2e4c7c6d2d4d7d5e4e5c8f5b1c3f5g6g2g4e7e6", "e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1e2f5g6g2g4", "e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g2g4f5g6h2h4c6c5g1e2", "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6f1c4c7c6g1f3", "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c8f5f1c4c7c6",
	"e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6c1d2c8f5f1c4", "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6g1f3e7e6b1d2", "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2e7e6f4g3f8d6g1f3", "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2f8e7e1g1c8e6", "c2c4e7e5g2g3g8f6b1c3",
	"g1f3d7d5g2g3g8f6f1g2e7e6d2d4f8e7e1g1", "g2g3g8f6g1f3", "g1f3g8f6g2g3g7g6f1g2d7d5", "g1f3g8f6g2g3d7d5f1g2g7g6d2d3f8g7e1g1", "g1f3g8f6g2g3d7d5f1g2g7g6e1g1f8g7d2d3c7c5b1d2e8g8",
	"e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1e8g8b1d2a7a6f1e1", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6f1e1e8g8c2c3", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a5f1e1e8g8", "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3e8g8b1d2a7a5f1e1", "d2d4d7d5c2c4e7e5d4e5d5d4a2a3b8c6g1f3",
}
local book, alternatives, bookList, orderingOnly = {}, {}, {}, {}
local function learnBook(yieldFn)
	local root = { b = start() } local all = {} for _, v in ipairs(lines) do all[#all + 1] = v end
	for _, v in ipairs(punish) do all[#all + 1] = v end local original = #all for _, v in ipairs(transposed) do all[#all + 1] = v end
	for idx, line in ipairs(all) do
		local node = root
		for u in line:gmatch("....") do
			if not node[u] then
				local b = node.b local k = key(b) local m = { square(u:sub(1, 2)), square(u:sub(3)) }
				if idx <= #lines or idx > original or b.s == 1 and (b.ply or 0) >= 4 then
					if idx > original and not book[k] then orderingOnly[k] = true end
					book[k] = book[k] or u alternatives[k] = alternatives[k] or {} bookList[k] = bookList[k] or {}
					if not alternatives[k][u] then bookList[k][#bookList[k] + 1] = u end alternatives[k][u] = true
				end
				node[u] = { b = play(b, m) }
			end
			node = node[u]
		end
		if yieldFn then yieldFn() end
	end
	return true
end
local function journal(labels)
	local rows, words = {}, {}
	for _, o in ipairs(labels) do
		local t = clean(o.raw or o.t):match("^%s*(.-)%s*$")
		if t:match("^%d+%.") then
			t = t:gsub("(%d+%.)", " %1 ") local row
			for u in t:gmatch("%S+") do
				local no = tonumber(u:match("^(%d+)%.$"))
				if no and no <= 500 then
					row = { x = o.x, y = o.y, parts = {} } rows[no] = row
				elseif row and #row.parts < 2 then table.insert(row.parts, u) end
			end
		elseif t:match("^[KQRBN]?[a-h]?[1-8]?x?[a-h][1-8]=?[QRBN]?$") or t == "O-O" or t == "O-O-O" or t:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then
			words[#words + 1] = { v = t, x = o.x, y = o.y }
		end
	end
	if not rows[1] then
		for _, o in ipairs(labels) do
			local no = tonumber(o.t:match("^(%d+)$"))
			if no and no <= 500 then
				for _, w in ipairs(words) do
					if w.x > o.x and w.x - o.x < 300 and A(w.y - o.y) < 7 then if not rows[no] or rows[no].x < o.x then rows[no] = { x = o.x, y = o.y, parts = {} } end end
				end
			end
		end
	end
	local out = {} for i = 1, 500 do
		local r = rows[i] if not r then break end
		if #r.parts < 2 then
			local a = {} for _, w in ipairs(words) do if w.x > r.x and w.x - r.x < 340 and A(w.y - r.y) <= 11 then a[#a + 1] = w end end
			table.sort(a, function(x, y) if x.x ~= y.x then return x.x < y.x end return x.v < y.v end) local last
			for _, w in ipairs(a) do
				if #r.parts == 2 then break end
				if not (last and last.v == w.v and A(last.x - w.x) < 4) and r.parts[1] ~= w.v then r.parts[#r.parts + 1] = w.v end last = w
			end
		end
		for _, u in ipairs(r.parts) do out[#out + 1] = u end if #r.parts < 2 then break end
	end
	return out
end
local function recover(labels, yieldFn, memo)
	for _, o in ipairs(labels) do local t = o.raw or o.t if t:find("/", 1, true) then local b = fen(t) if b then return b, "FEN" end end end
	local a = journal(labels)
	if #a == 0 and labels.moves then
		local m = labels.moves table.sort(m, function(i, j) if i.y ~= j.y then return i.y < j.y end return i.x < j.x end) local left = 1
		while left <= #m do
			local right = left while right < #m and m[right + 1].y - m[left].y < 6 do right = right + 1 end
			local row = {} for j = left, right do row[#row + 1] = m[j] end table.sort(row, function(i, j) return i.x < j.x end)
			for _, w in ipairs(row) do for v in w.t:gmatch("[^,%s;]+") do if #a >= 500 then return end a[#a + 1] = v end end left = right + 1
		end
	end
	if labels.uci then
		local t = {}
		for v in labels.uci:gmatch("[^,%s;]+") do if #t >= 500 or not v:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then t = {} break end t[#t + 1] = v end
		if #t > 0 then a = t end
	end
	if #a == 0 then return end local b = start() local states = {} local shared = memo and memo.words
	for j, t in ipairs(a) do
		if shared and shared[j] == t then
			b = memo.states[j]
		else
			shared = nil local m = notation(b, t) if not m then return end b = play(b, m) if yieldFn and j % 10 == 0 then yieldFn() end
		end
		states[j] = b
	end
	if memo then memo.words = a memo.states = states end
	return b, "Журнал"
end
local function replayModel(labels, pos, side, yieldFn)
	local words = journal(labels) if #words < 1 or #words > 320 then return end local model, board = tracker(), start()
	for step, word in ipairs(words) do
		if yieldFn and step % 6 == 0 then yieldFn() end local m = notation(board, word) if not m then return end
		local child = play(board, m) if board.s ~= side then observe(model, board, m) else Adapt.record(model, board, child) end board = child
	end
	if key(board) == key(pos) then return model end
end
local function forcing(b, depth, tick, priority, path, seen)
	if not tick() then return nil end local checks = {} path = path or {} local node = key(b) if path[node] then return nil end
	path[node] = true local list = moves(b, false, false, hit(b, king(b), -b.s), false, true)
	for _, m in ipairs(list) do
		local s = b.s apply(b, m) local checked = hit(b, king(b), s)
		if checked then
			local replies = moves(b, false, false, true) if not replies.any then undo(b, m) path[node] = nil return m, 1, { uci(m) } end
			if depth > 1 and b.half < 100 and not (seen and (seen[key(b)] or 0) >= 2) then
				local rank = #replies if priority and m[1] == priority[1] and m[2] == priority[2] then rank = -1 end
				checks[#checks + 1] = { m = m, replies = replies, rank = rank }
			end
		end
		undo(b, m)
	end
	table.sort(checks, function(a, z) return a.rank < z.rank end)
	for _, line in ipairs(checks) do
		local win, max, proof = true, 0, {} apply(b, line.m)
		for _, u in ipairs(line.replies) do
			apply(b, u) local nextMove, length, tail
			if b.half < 100 and (not seen or (seen[key(b)] or 0) < 2) then nextMove, length, tail = forcing(b, depth - 1, tick, nil, path, seen) end
			undo(b, u) if not nextMove then win = false break end
			if length > max then max = length proof = { uci(line.m), uci(u) } for _, step in ipairs(tail) do proof[#proof + 1] = step end end
		end
		undo(b, line.m) if win then path[node] = nil return line.m, max + 1, proof end if not tick() then break end
	end
	path[node] = nil
end
local function proofTwo(b, list, tick, seen)
	local function drawn() return b.half >= 100 or seen and (seen[fastKey(b)] or 0) >= 2 end
	local checks, answers = {}, {}
	local function mateOne()
		local s = b.s
		for _, u in ipairs(moves(b, false, false, hit(b, king(b), -s), false, true, false, checks)) do
			apply(b, u) local mate = hit(b, king(b), s) and not moves(b, false, true, true).any undo(b, u) if mate then return u end
		end
	end
	local function prove(m)
		if drawn() then return end
		local h = king(b) local replies = moves(b, false, false, hit(b, h, -b.s), false, false, false, answers) local first = 1
		for j, u in ipairs(replies) do if u[2] == m[2] then first = j break end if u[1] == h then first = j end end if #replies == 0 then return end
		replies[first], replies[1] = replies[1], replies[first] local line
		for _, u in ipairs(replies) do
			if not tick() then return end apply(b, u) local win = not drawn() and mateOne()
			undo(b, u) if not win then return end if not line then line = { uci(m), uci(u), uci(win) } end
		end
		return line
	end
	for _, m in ipairs(list) do if not tick() then break end apply(b, m) local line = prove(m) undo(b, m) if line then return m, line end end
end
local function quietGift(b, list, tick, seen)
	local side = b.s local target = side == 1 and b.bk or b.wk local exits = 0
	for _, j in ipairs(near[target]) do if b[j] * side >= 0 and not hit(b, j, side) then exits = exits + 1 end end if exits > 2 then return end
	for p = 5, 3, -1 do
		for _, m in ipairs(list) do
			if not tick() then return end local to = m[2]
			if b[m[1]] == side * p and b[to] == 0 and hit(b, to, -side) then
				apply(b, m) local proof
				if b.half < 100 and not hit(b, target, side) and not (seen and (seen[key(b)] or 0) >= 2) then
					local replies = moves(b, false, false, false) local take for i, r in ipairs(replies) do if r[2] == to then take = i break end end
					if take then
						replies[1], replies[take] = replies[take], replies[1]
						for i, r in ipairs(replies) do
							if not tick() then proof = nil break end apply(b, r) local mate
							if b.half < 100 and (not seen or (seen[key(b)] or 0) < 2) then mate = forcing(b, 1, tick) end undo(b, r)
							if not mate then proof = nil break end if i == 1 then proof = { uci(m), uci(r), uci(mate) } end
						end
					end
				end
				undo(b, m) if proof then return m, proof end
			end
		end
	end
end
local modes = {
	{ name = "Лёгкое", limit = 0.125, depth = 16, probe = 1, warm = 0.18, forecast = 6 },
	{ name = "Углубление", limit = 0.210, depth = 32, probe = 3, warm = 0.8, forecast = 16 },
	{ name = "Ультра", limit = 0.290, depth = 64, probe = 5, warm = 4.5, forecast = 35 },
}
local function clockSeconds(raw)
	local t = tostring(raw):match("^%s*(.-)%s*$") local h, m, sec = t:match("^(%d+):(%d%d):(%d%d%.?%d*)$")
	if h then h, m, sec = tonumber(h), tonumber(m), tonumber(sec) if m < 60 and sec < 60 then return h * 3600 + m * 60 + sec end return end
	m, sec = t:match("^(%d+):(%d%d%.?%d*)$") if m then m, sec = tonumber(m), tonumber(sec) if sec < 60 then return m * 60 + sec end return end
	if t:match("^%d+%.%d+$") then return tonumber(t) end
end
local function clockBudget(cap, remaining) if remaining == nil then return cap end return math.min(cap, math.max(0.006, (remaining - 0.12) * 0.18)) end
local function clockSide(name)
	local t = name:lower() if not (t:find("clock", 1, true) or t:find("timer", 1, true) or t:find("timeleft", 1, true)) then return end
	local w = t:find("white", 1, true) local b = t:find("black", 1, true)
	if w and not b then
		return 1
	elseif b and not w then return -1 end
end
local function neverStop() return true end
local function guard(board, list, pick, score, seen, depth, ctx)
	local started = os.clock() local window = ctx and ctx.guardWindow or (ctx and ctx.pause and 0.030 or 0.024)
	local function more()
		if os.clock() - started >= window then return false end if ctx and ctx.pause and not ctx.pause() then return false end
		return os.clock() - started < window
	end
	local function exposed(c)
		local s = board.s local h = king(c) local shield = 0 for i = h + 10 * s - 1, h + 10 * s + 1 do if c[i] == s then shield = shield + 1 end end
		if s == 1 and h >= 41 or s == -1 and h <= 78 then return true end if shield >= 2 then return false end
		for _, i in ipairs(S) do if c[i] == -5 * s then return true end end
		return false
	end
	if score > 99000 then return pick, score end local killer
	local function threat(m, d)
		local c = play(board, m) if seen and (seen[key(c)] or 0) >= 2 then return 0, "draw" end if dead(c) then return 0, "draw" end
		if not moves(c, true, true).any then if hit(c, king(c), -c.s) then return 99999, "win" end return 0, "draw" end
		if c.half >= 100 then return 0, "draw" end
		local mate, len = forcing(c, 1, neverStop) if mate then killer = killer or mate return -99998, "mate" end
		if depth < 6 or killer then local saved = c.s c.s = -saved local open = exposed(c) c.s = saved if open or killer then d = 3 end end
		if d > 1 then
			local complete = true
			local function allow() if not more() then complete = false return false end return true end
			mate, len = forcing(c, d, allow, killer)
			if not mate and not complete then mate, len = forcing(c, 1, neverStop) if not mate and killer then return -100001, "unknown" end end
		end
		if mate then killer = killer or mate return -100000 + len * 2, "mate" end
	end
	local d = depth < 4 and 2 or 1 local v, why = threat(pick, d)
	if not why and ctx and more() then
		local function loss(m, inspect)
			local c = prepare(play(board, m)) local paid = (V[A(board[m[2]])] or 0) + (m[3] and V[m[3]] - 100 or 0)
			if board[m[1]] == board.s and m[2] == board.e then paid = 100 end local worst, reply = 0, nil local check = hit(c, king(c), -c.s)
			for _, r in ipairs(moves(c, not check, false, check, false, false, inspect)) do
				local target = c[r[2]] local cost = 0
				if target ~= 0 or r[3] or c[r[1]] == c.s and r[2] == c.e then
					cost = exchange(c, r) - paid
				elseif inspect and fork(c, c.s, A(c[r[1]]), r[2]) then cost = 160 - paid end
				if cost > worst then worst, reply = cost, r end
			end
			if inspect and worst < 145 then
				for _, q in ipairs(c.units[-c.s]) do
					local pc = A(c[q])
					if pc >= 2 and pc <= 5 and hit(c, q, c.s) and not hit(c, q, -c.s) then worst = math.max(worst, (pc == 5 and 250 or 150) - paid) end
				end
			end
			return worst, c, reply
		end
		local cost, c, reply = loss(pick, true) ctx.risk = cost
		if (cost >= 145 or ctx.partialDepth and cost > 55 or depth <= 2 and ctx.cautious) and more() then
			local audit = cache() audit.seen = seen audit.audit = true
			local function verify(z, d, alpha, beta, preferred)
				local before = audit.nodes local value, response = search(z, d, alpha, beta, 0, more, preferred, audit)
				ctx.auditNodes = ctx.auditNodes + audit.nodes - before
				return value, response
			end
			local dep = ctx.cautious and 2 or 1 local bound, response = verify(c, dep, -200000, 200000, reply and uci(reply))
			if bound and response then ctx.refutation = uci(response) end
			if bound and -bound < score - (depth >= 5 and 140 or 75) and cost >= 115 then
				local best = -bound local alt, tried = nil, 0
				for _, row in ipairs(ctx.finished or {}) do
					if not more() or tried >= 3 then break end local m = row.m
					if uci(m) ~= uci(pick) then
						local risk, z = loss(m, false)
						if risk < 100 and z.half < 100 and (not seen or (seen[key(z)] or 0) < 2) and more() then
							tried = tried + 1 local x = verify(z, dep, -200000, 200000)
							if x and -x > best + 65 and -x > score - 120 and not forcing(z, 1, neverStop) then alt, best = m, -x end
						end
					end
				end
				if alt then ctx.refutation = nil return alt, best, true end
			end
		end
	end
	if not why or why == "win" then return pick, v or score end if why == "draw" then return pick, 0 end local options = {}
	for _, m in ipairs(list) do
		if uci(m) ~= uci(pick) then
			local c = prepare(play(board, m)) local value = -eval(c)
			if hit(c, m[2], c.s) then
				if not hit(c, m[2], -c.s) then
					value = value - V[A(c[m[2]])]
				else
					local loss = 0
					for _, cap in ipairs(moves(c, true, false, hit(c, king(c), -c.s), true)) do if cap[2] == m[2] then loss = math.max(loss, exchange(c, cap)) end end
					value = value - loss
				end
			end
			local bonus = 0
			if killer then
				if m[2] == killer[1] then bonus = bonus + 160 end if hit(c, king(c), -c.s) then bonus = bonus + 82 end
				if A(board[m[1]]) == 6 then bonus = bonus + 50 end if hit(c, killer[2], -c.s) then bonus = bonus + 84 end
				if m[2] == killer[2] then bonus = bonus + 50 end if A(board[m[1]]) == 6 and not hit(c, m[2], c.s) then bonus = bonus + 75 end
			end
			options[#options + 1] = { m = m, w = value + bonus, base = value }
		end
	end
	table.sort(options, order) local selected, best = pick, v
	if why == "mate" and v == -99998 then
		for _, opt in ipairs(options) do
			if ctx and ctx.cancelled then break end local c = play(board, opt.m)
			if not forcing(c, 1, neverStop) then selected, best = opt.m, opt.base - 240 break end
			if not more() and (ctx and ctx.cancelled or opt == options[5]) then break end
		end
	end
	local startTime = os.clock() local tested = 0
	for _, opt in ipairs(options) do
		if not more() or ctx and ctx.cancelled then break end local c = play(board, opt.m) local limit = d
		if os.clock() - startTime > 0.015 then limit = 1 end local danger, kind = threat(opt.m, limit)
		if kind == "win" then return opt.m, 99999, true end
		if not kind then
			local replies = cache() replies.seen = seen local bound = search(c, 0, -200000, 200000, 0, more, nil, replies)
			if bound and -bound > best then selected, best = opt.m, -bound end tested = tested + 1
		elseif danger > best then selected, best = opt.m, danger end
		if tested >= 4 or (tested >= 1 and not more()) or (ctx and ctx.cancelled) then break end
	end
	return selected, best, selected ~= pick
end
local function scoreText(v)
	if not v then return "—" end if A(v) > 99000 then return (v > 0 and "Мат в " or "Мат против вас в ") .. math.ceil((100000 - A(v)) / 2) end
	return (string.format("%+.2f", v / 100):gsub("%.", ","))
end
local function principal(board, m, d, ctx)
	local out, visited = { uci(m) }, { [key(board)] = true } local pos = play(board, m) for i = 2, math.min(64, d) do
		local k = key(pos) local node = ctx.tt[k] if visited[k] or not node or node.flag ~= 0 or node.depth < d - i + 1 then break end
		visited[k] = true local legal = notation(pos, uci(unpackMove(node.id))) if not legal then break end
		out[i] = uci(legal) pos = play(pos, legal)
	end
	return out
end
local experience = {}
-- Keep a verified improvement over a refuted PV on timeout. Never report a partial depth as completed.
function Brain.refine(ctx,choice)
	if not choice or not ctx.rootScores or #ctx.rootScores<2 then return end local incumbent,best
	for _,row in ipairs(ctx.rootScores) do
	if row.flag==0 then if uci(row.m)==uci(choice) then incumbent=row.v end if not best or row.v>best.v then best=row end end end
	if incumbent and best and best.v>incumbent+12 then return best.m,best.v end
end
local function plan(board, speed, ctx, tick, progress)
	local cfg = modes[speed] local list = ctx.legal or moves(board)
	if not list.any then return nil, hit(board, king(board), -board.s) and "Мат" or "Пат" end
	if (board.half or 0) >= 100 or dead(board) or ctx.profile and (ctx.profile.seen[key(board)] or 0) >= 3 then return nil, "Ничья" end
	metrics(ctx) ctx.seen = ctx.profile and ctx.profile.seen or nil ctx.finished = nil ctx.cautious = speed == 3
	ctx.rank = nil ctx.collect = true ctx.fastRoot = true ctx.firstPass = nil ctx.partialDepth = nil ctx.completedScores = nil
	local begin = os.clock() local k = key(board) local opening = book[k]
	if ctx.noBook then opening = nil end local first = opening and not orderingOnly[k] and notation(board, opening)
	local choice, score, depth, stable = nil, nil, 0, 0 local hint = experience[k]
	local last = opening or (hint and notation(board, hint.u) and hint.u) or ctx.neuralFirst local candidates, pv = {}, {} local pool = {}
	local function record(u, v, d) local z = pool[u] if not z or z.d <= d then pool[u] = { u = u, v = v, d = d } end end
	local function shortlist(u, v, d, why)
		pool[u] = nil local options = {} for _, x in pairs(pool) do if x.v and x.v > -99000 then options[#options + 1] = x end end
		table.sort(options, function(x, y) if x.d ~= y.d then return x.d > y.d end if x.v ~= y.v then return x.v > y.v end return x.u < y.u end)
		candidates = { { u = u, v = v, d = d } }
		if why == "Книга" then
			for _, w in ipairs(bookList[k] or {}) do if w ~= u and #candidates < 3 and notation(board, w) then candidates[#candidates + 1] = { u = w, d = 0 } end end
		elseif A(v) < 99000 then
			for _, x in ipairs(options) do if #candidates == 3 then break end candidates[#candidates + 1] = x end
			for _, x in ipairs(ctx.firstPass or {}) do
				if #candidates == 3 then break end local q = uci(x.m) if q ~= u and not pool[q] then candidates[#candidates + 1] = { u = q, d = 0 } end
			end
		end
	end
	local seed = 0
	local function finish(m, why, v, line)
		if not ctx.cancelled and why ~= "Таблица KQK" and why ~= "Таблица KRK" then
			local final, scoreNow, adjusted = guard(board, list, m, v, ctx.seen, depth, ctx)
			if adjusted then why = "Защита" line = nil depth = 0 ctx.partialDepth = nil end m, v = final, scoreNow
		end
		if not ctx.cancelled and not ctx.partialDepth and depth >= 3 and m and A(v) < 99000 then
			local old = experience[k]
			if not old or depth > old.d or depth == old.d and old.u ~= uci(m) then experience[k] = { u = uci(m), d = depth } end
		end
		shortlist(uci(m), v, depth, why) local elapsed = math.max(0.0001, os.clock() - begin) ctx.collect = false ctx.rank = nil ctx.fastRoot = false
		return m,
			why,
			{
				prob = ctx.prob, multi = ctx.multi, iid = ctx.iid, auditNodes = ctx.auditNodes, risk = ctx.risk, refutation = ctx.refutation,
				singular = ctx.singular, partialDepth = ctx.partialDepth, seed = seed, score = v, depth = depth, peak = math.max(ctx.peak, depth),
				nodes = ctx.nodes, nps = F(ctx.nodes / elapsed), cuts = ctx.cuts, pruned = ctx.pruned, hits = ctx.hits, pawnHits = ctx.pawnHits,
				candidates = candidates, pv = line or { uci(m) }, elapsed = elapsed,
			}
	end
	local function budgetProbe() return os.clock() - begin < math.min(speed == 3 and 0.016 or 0.005, (ctx.budget or cfg.limit) * 0.048) and tick() end
	local work = prepare(board)
	if majorProbe(work, 0) ~= nil then
		local best, pick = -200000
		for _, u in ipairs(list) do
			local c = prepare(play(board, u)) local v = -(majorProbe(c, 1) or 0) if ctx.seen and (ctx.seen[key(c)] or 0) >= 2 then v = 0 end
			if v > best then best, pick = v, u end
		end
		return finish(pick, work.phase == 950 and "Таблица KQK" or "Таблица KRK", best, { uci(pick) })
	end
	local ready = ctx.ready if
		ready and ready.half == (board.half or 0) and (board.half or 0) < 75
		and ready.k == k and ready.level == speed and ready.d >= 2
		and (not ctx.seen or (ctx.seen[k] or 0) <= 1)
	then
		local m = notation(board, ready.u)
		if m then
			for _, x in ipairs(ready.pool or {}) do record(x.u, x.v, x.d) end
			seed = ready.d depth = seed choice = m last = ready.u score = ready.v pv = ready.pv
		end
	end
	if seed == 0 and first and speed == 1 and (board.ply or 0) < 6 and not (ctx.seen and ctx.seen[k] and ctx.seen[k] > 1) then
		local function bookTick() return os.clock() - begin < 0.024 and tick() end
		ctx.quick = true local v = search(play(board, first), 1, -200000, 200000, 0, bookTick, nil, ctx) ctx.quick = false ctx.rootScores = {}
		if v and v < 65 then
			local line = { opening } local reply = book[key(play(board, first))] if reply then line[2] = reply end
			return finish(first, "Книга", v and -v or -eval(play(board, first)), line)
		end
	end
	if not first or (board.ply or 0) > 3 then
		for d = 1, cfg.probe do
			local mate, length, line = forcing(work, d, budgetProbe, nil, nil, ctx.seen)
			if mate then ctx.peak = math.max(ctx.peak, length * 2 - 1) local v = 100000 - (length * 2 - 1) return finish(mate, scoreText(v), v, line) end
			if d == 1 and #work.units[1] + #work.units[-1] <= 12 and work.phase >= 850 then
				local untilTime = begin + math.min(0.025, (ctx.budget or cfg.limit) * 0.22)
				local function proveTick() return os.clock() < untilTime and tick() end
				local win, proof = proofTwo(work, list, proveTick, ctx.seen)
				if win then ctx.peak = math.max(ctx.peak, 3) return finish(win, scoreText(99997), 99997, proof) end
			end
			if d == 2 and speed == 3 and budgetProbe() then
				local gift, proof = quietGift(work, list, budgetProbe, ctx.seen)
				if gift then ctx.peak = math.max(ctx.peak, 3) return finish(gift, "Жертва · мат в 2", 99997, proof) end
			end
			if not budgetProbe() then break end
		end
	end
	local exact if (board.half or 0) < 80 then exact = kpk(work) end
	if exact ~= nil then
		local best, chosen = -200000, nil
		for _, u in ipairs(list) do
			local c = prepare(play(board, u)) local v = kpk(c)
			if v then
				v = -v
			elseif u[3] then
				v = 0
				if u[3] >= 4 then
					local replies = moves(c)
					if #replies > 0 or hit(c, king(c), -c.s) then v = 826 for _, a in ipairs(replies) do if a[2] == u[2] then v = 0 end end end
				end
			else
				v = 0
			end
			if ctx.seen and (ctx.seen[key(c)] or 0) >= 2 then v = 0 end record(uci(u), v, 0) if v > best then best, chosen = v, u end
		end
		return finish(chosen, "Таблица KPK", best, { uci(chosen) })
	end
	local _, pressure = style(ctx.profile or tracker()) local hard = hit(board, king(board), -board.s) or pressure > 0
	local minDepth = speed == 1 and 2 or speed == 2 and 4 or 6 local lastTime, volatility = 0, 30
	for d = seed + 1, ctx.maxDepth or cfg.depth do
		if not tick() then break end local before = os.clock() local low, hi = -200000, 200000
		if d >= 5 and score and A(score) < 8000 then
			local margin = math.min(155, F(28 + volatility * 0.9) + (work.phase < 2000 and 28 or 0) + (stable == 0 and 14 or 0))
			low = score - margin hi = score + margin
		end
		ctx.quick = d == 1 local v, m = search(board, d, low, hi, 0, tick, last, ctx) ctx.quick = false
		if v and (v <= low or v >= hi) then
			local margin = 96
			while v and ((v <= low and low > -200000) or (v >= hi and hi < 200000)) do
				if v <= low then low = math.max(-200000, v - margin) else hi = math.min(200000, v + margin) end
				margin = margin * 3 v, m = search(board, d, low, hi, 0, tick, last, ctx)
			end
		end
		if not v or not m then
	if not ctx.cancelled and choice then
	local nextMove,nextScore=Brain.refine(ctx,choice) if nextMove then choice,score,pv=nextMove,nextScore,{uci(nextMove)} ctx.partialDepth=d end end break end
	local now = uci(m)
		if #ctx.rootScores > 0 then
			table.sort(ctx.rootScores, function(x, y) return x.v > y.v or x.v == y.v and x.flag == 0 and y.flag ~= 0 end)
			if d == 1 then ctx.firstPass = ctx.rootScores end ctx.finished = ctx.rootScores ctx.rank = ctx.rank or {}
			for rank, item in ipairs(ctx.rootScores) do
				local u = uci(item.m)
				if item.flag == 0 then record(u, item.v, d) ctx.rank[u] = 3000 + math.max(-2000, math.min(2000, (item.v - v) * 3)) + (rank <= 3 and 650 or 0) end
			end
		end
		if d >= 2 and A(v) < 8000 and speed == 3 then
			local merit = -1000000
			for _, row in ipairs(ctx.rootScores) do
				if row.flag == 0 and row.v == v then
					local move = row.m local c = play(board, move) local styleScore = -eval(c, ctx) * 0.10
					if hit(c, king(c), -c.s) then styleScore = styleScore + 3 end
					if ctx.profile and ctx.profile.n >= 4 then
						local f = features(board, move, true) if f.castle then styleScore = styleScore + 6 end
						if f.trade then styleScore = styleScore + (v > 55 and 8 or v < -55 and -8 or 0) end if f.risk then styleScore = styleScore - 6 end
						local reply = ctx.tt[key(c)]
						if reply and reply.id then styleScore = styleScore - math.min(8, prior(ctx.profile, c, unpackMove(reply.id), true) * 0.2) end
					end
					if last == uci(move) then styleScore = styleScore + 1 end if styleScore > merit then merit = styleScore m = move now = uci(m) end
				end
			end
		end
		if last == now and score and A(v - score) <= 30 then stable = stable + 1 else stable = 0 end
		if score then volatility = volatility * 0.55 + 0.45 * math.min(240, A(score - v)) end choice, score, depth, last = m, v, d, now
		pv = principal(board, m, d, ctx) progress(d, choice, score) if A(v) > 99000 then return finish(m, scoreText(v), v, pv) end
		if speed == 1 and first and (board.ply or 0) < 6 and d >= (speed == 2 and 2 or 1) then
			if now == opening or speed == 3 and alternatives[k] and alternatives[k][now] then return finish(m, "Книга", v, pv) end
			local other = search(play(board, first), d - 1, -200000, 200000, 0, tick, nil, ctx) ctx.rootScores = {}
			if other and -other >= v - (speed == 3 and 26 or 55) then return finish(first, "Книга", -other, principal(board, first, d, ctx)) end
			first = nil
		end
		local spent = os.clock() - begin local iteration = os.clock() - before if
			d >= minDepth and stable >= 2 and spent > (ctx.budget or cfg.limit) * 0.63
			and spent + math.min(iteration * 1.5, iteration * iteration / math.max(lastTime, 0.001)) > (ctx.budget or cfg.limit) and not hard
		then
			break
		end
		lastTime = iteration
	end
	if ctx.cancelled then return end
	if choice then return finish(choice, #list == 1 and "Единственный" or seed > 0 and "Предрасчёт" or "Поиск", score, pv) end
	local best = -200000 local examined = {}
	for _, item in ipairs(ctx.rootScores) do
		if item.flag == 0 and notation(board, uci(item.m)) then examined[uci(item.m)] = item.v if item.v > best then choice, best = item.m, item.v end end
	end
	local partial = choice ~= nil
	for _, u in ipairs(list) do
		if choice and ctx.pause and not ctx.pause() then break end local c = play(board, u) local v = -eval(c)
		if not moves(c, true, true).any then v = hit(c, king(c), -c.s) and 99999 or 0 end
		if not examined[uci(u)] and v < 99000 then
			local cost = V[A(c[u[2]])]
			if cost > 0 and hit(c, u[2], c.s) then
				if not hit(c, u[2], -c.s) then
					v = v - cost
				elseif c[u[2] + 10 * board.s - 1] == c.s or c[u[2] + 10 * board.s + 1] == c.s then v = v - math.max(0, cost - 100) end
			end
			if partial then v = v - 35 end
			if v > best then
				for _, cap in ipairs(moves(c, true, false, hit(c, king(c), -c.s))) do
					local gain = exchange(c, cap) if gain > 0 then v = math.min(v, -eval(c, ctx) - gain) end
				end
			end
		end
		if not examined[uci(u)] and v > best then best = v choice = u end
	end
	return finish(choice, partial and "Быстрая оценка" or "Статика", best)
end
local function cell(x, y, s) local i = 91 + x - 10 * y return s == 1 and i or 119 - i end
local function read(g, list, map)
	local r = {}
	for _, o in ipairs(list) do
		local x, y = (o.x - g.x) / g.d, (o.y - g.y) / g.d local a, b = F(x + 0.5), F(y + 0.5)
		if a >= 0 and a < 8 and b >= 0 and b < 8 and A(x - a) < 0.36 and A(y - b) < 0.36 and o.w > g.d * 0.26 and o.w < g.d * 1.40 then
			local p = map and map[o.key] or nil if not map then p = o.key end
			if p then local i = cell(a, b, g.s) if r[i] and r[i] ~= p then return nil end r[i] = p end
		end
	end
	return r
end
local function same(b, r)
	if not r or not b then return false end for _, i in ipairs(S) do if (b[i] or 0) ~= (r[i] or 0) then return false end end
	return true
end
local function sync(b, r)
	local l = moves(b) for _, m in ipairs(l) do local c = play(b, m) if same(c, r) then return c, m end end
	for _, m in ipairs(l) do
		if (r[m[1]] or 0) * b.s <= 0 then local c = play(b, m) for _, u in ipairs(moves(c)) do local z = play(c, u) if same(z, r) then return z, m, u end end end
	end
end
local function bind(g, list, pos, known)
	local visible = read(g, list) if not visible then return end local map = {}
	if known then for k, v in pairs(known) do map[k] = v end end
	for _, i in ipairs(S) do
		local k, p = visible[i], pos[i]
		if k then
			if p == 0 or map[k] and map[k] ~= p then return end map[k] = p
		elseif p ~= 0 then return end
	end
	g.map = map
	return true
end
local function rulers(labels, forced)
	local axes = {}
	for _, o in ipairs(labels) do
		if o.t == "a" or o.t == "h" or o.t == "1" or o.t == "8" then axes[o.t] = axes[o.t] or {} if #axes[o.t] < 24 then table.insert(axes[o.t], o) end end
	end
	local grids = {}
	for _, a in ipairs(axes.a or {}) do
		for _, h in ipairs(axes.h or {}) do
			local d = A(a.x - h.x) / 7
			if d >= 10 and A(a.y - h.y) < 0.22 * d then
				local orient = a.x < h.x and 1 or -1 local left = math.min(a.x, h.x)
				for _, top in ipairs(axes[orient == 1 and "8" or "1"] or {}) do
					if A(top.x - left) < d * 1.1 and A(a.y - top.y - 7 * d) < d * 1.1 then
						for _, last in ipairs(axes[orient == 1 and "1" or "8"] or {}) do
							if A(last.x - top.x) < 0.22 * d and A(last.y - top.y - 7 * d) < 0.3 * d then
								grids[#grids + 1] = { x = (left + top.x) / 2, y = (a.y - 7 * d + top.y) / 2, d = d, s = forced or orient }
							end
						end
					end
				end
			end
		end
	end
	table.sort(grids, function(x, y) return x.d > y.d end)
	return grids
end
local function refine(g, list)
	local dx, dy, n = 0, 0, 0
	for _, o in ipairs(list) do
		local x, y = (o.x - g.x) / g.d, (o.y - g.y) / g.d local u, v = F(x + 0.5), F(y + 0.5)
		if u >= 0 and u <= 7 and v >= 0 and v <= 7 and o.w > g.d * 0.26 and o.w < g.d * 1.40 and A(x - u) < 0.45 and A(y - v) < 0.45 then
			dx = dx + x - u dy = dy + y - v n = n + 1
		end
	end
	if n >= 2 then g.x = g.x + g.d * dx / n g.y = g.y + g.d * dy / n end
end
local function infer(list, pos, forced, grids)
	if not pos or #list > 240 then return end local count = 0 for _, i in ipairs(S) do if pos[i] ~= 0 then count = count + 1 end end
	for s = -1, 1, 2 do
		if not forced or forced == s then
			local x1, x2, y1, y2 = 8, -1, 8, -1 for x = 0, 7 do
				for y = 0, 7 do if pos[cell(x, y, s)] ~= 0 then x1 = math.min(x1, x) x2 = math.max(x2, x) y1 = math.min(y1, y) y2 = math.max(y2, y) end end
			end
			if x2 > x1 and y2 > y1 then
				local leftY, rightY
				for y = 0, 7 do if not leftY and pos[cell(x1, y, s)] ~= 0 then leftY = y end if pos[cell(x2, y, s)] ~= 0 then rightY = y end end
				local tries = 0
				for _, a in ipairs(list) do
					for _, b in ipairs(list) do
						local d = (b.x - a.x) / (x2 - x1) if
							d >= 10 and a.w > 0.38 * d and a.w < 1.25 * d
							and b.w > 0.38 * d and b.w < 1.25 * d and A(b.y - a.y - (rightY - leftY) * d) < 0.20 * d
						then
							local g = { x = a.x - x1 * d, y = a.y - leftY * d, d = d, s = s } tries = tries + 1
							if bind(g, list, pos) then
								local good = forced ~= nil if not good then local opp = { x = g.x, y = g.y, d = g.d, s = -s } good = not bind(opp, list, pos) end
								if good then grids[#grids + 1] = g break end
							end
							if tries > 200 then break end
						end
					end
					if tries > 200 or #grids > 0 then break end
				end
			end
		end
	end
end
local Vision = {} do
	local function axis(points, field)
		local values = {} for i, q in ipairs(points) do values[i] = q[field] end table.sort(values)
		local bands = {} local n, sum, last = 0, 0 for i = 1, #values + 1 do
			local x = values[i] if last and (not x or x - last > 2.5) then if n >= 3 then bands[#bands + 1] = sum / n end n, sum = 0, 0 end
			if x then n = n + 1 sum = sum + x last = x end
		end
		local best, cost
		for i = 1, #bands - 7 do
			local step = (bands[i + 7] - bands[i]) / 7 local e = 0 for j = 1, 6 do e = e + A(bands[i + j] - bands[i] - j * step) end
			if step >= 10 and e < 0.45 * step and (not cost or cost > e) then best, cost = i, e end
		end
		if best then return bands[best], bands[best + 7] end
	end
	function Vision.tiles(groups, rects)
		for _, row in pairs(groups) do
			if #row >= 40 and #row <= 96 then
				local x, y, X, Y = 1e8, 1e8, -1e8, -1e8
				for _, p in ipairs(row) do x = math.min(x, p.x) y = math.min(y, p.y) X = math.max(X, p.x) Y = math.max(Y, p.y) end
				local left, right = axis(row, "x") local top, bottom = axis(row, "y")
				if left and top then x, X, y, Y = left, right, top, bottom end local d = (X - x + Y - y) / 14
				if d >= 10 and A(X - x - Y + y) < 0.24 * d then
					local seen, files, ranks, n, nx, ny = {}, {}, {}, 0, 0, 0
					for _, p in ipairs(row) do
						local a, b = (p.x - x) / d, (p.y - y) / d local i, j = F(a + 0.5), F(b + 0.5)
						if i >= 0 and i < 8 and j >= 0 and j < 8 and A(a - i) < 0.13 and A(b - j) < 0.13 and not seen[8 * i + j] then
							seen[8 * i + j] = true n = n + 1 if not files[i] then files[i] = true nx = nx + 1 end if not ranks[j] then ranks[j] = true ny = ny + 1 end
						end
					end
					if (n >= 48 or n >= 40 and left and top) and nx == 8 and ny == 8 then rects[#rects + 1] = { x = x, y = y, d = d, priority = 15 } end
				end
			end
		end
	end
	local russian = { ["пешка"] = 1, ["конь"] = 2, ["слон"] = 3, ["ладья"] = 4, ["ферзь"] = 5, ["королева"] = 5, ["король"] = 6, }
	local upperRus = { ["Б"] = "б", ["Ч"] = "ч", ["К"] = "к", ["Л"] = "л", ["Ф"] = "ф", ["П"] = "п", ["С"] = "с", ["Х"] = "х", ["Ё"] = "е", }
	local function norm(raw)
		local t = tostring(raw or ""):lower() if t:find("[\128-\255]") then t = t:gsub("[\208\209][\128-\191]", upperRus):gsub("ё", "е") end
		return t:gsub("[%s%p%d]", "")
	end
	function Vision.side(raw)
		if raw == 1 or raw == -1 then return raw end if raw == nil then return end local t = norm(raw)
		if t == "white" or t == "w" or t == "light" or t:find("^бел") then return 1 end
		if t == "black" or t == "b" or t == "dark" or t:find("^черн") then return -1 end
	end
	local glyph = { ["♙"] = 1, ["♘"] = 2, ["♗"] = 3, ["♖"] = 4, ["♕"] = 5, ["♔"] = 6, ["♟"] = -1, ["♞"] = -2, ["♝"] = -3, ["♜"] = -4, ["♛"] = -5, ["♚"] = -6, }
	local names = { pawn = 1, knight = 2, horse = 2, bishop = 3, rook = 4, castle = 4, queen = 5, king = 6 }
	local short = { p = 1, n = 2, b = 3, r = 4, q = 5, k = 6 }
	local function parts(raw, allowShort)
		if not raw then return end if type(raw)=="string" then raw=raw:gsub("️",""):gsub("︎",""):match("^%s*(.-)%s*$") end
	if glyph[raw] then return A(glyph[raw]), glyph[raw] > 0 and 1 or -1 end
		local t = norm(raw):gsub("chess", ""):gsub("pieces?", ""):gsub("image", ""):gsub("sprite", ""):gsub("icon", ""):gsub("png$", "")
		t=t:gsub("^light","white"):gsub("^dark","black"):gsub("light$","white"):gsub("dark$","black"):gsub("label$",""):gsub("button$","")
	if t == "" then return end
	local w = t:find("white", 1, true) or t:find("бел", 1, true) local b = t:find("black", 1, true) or t:find("черн", 1, true)
		if w and b then return end local c = w and 1 or b and -1 local z = t:gsub("white", ""):gsub("black", "")
		if c and short[z] then return short[z], c end
		if #t == 2 and short[t:sub(2)] and (t:sub(1, 1) == "w" or t:sub(1, 1) == "b") then return short[t:sub(2)], t:sub(1, 1) == "w" and 1 or -1 end
		for k, v in pairs(names) do
			if t == "w" .. k or t == k .. "w" then return v, 1 end if t == "b" .. k or t == k .. "b" then return v, -1 end
			if z == k or c and t:find(k, 1, true) then return v, c end
		end
		for k, v in pairs(russian) do if t:find(k, 1, true) then return v, c end end if allowShort and short[t] then return short[t], c end
		return nil, c
	end
	function Vision.name(raw) local p, c = parts(raw) if p and c then return p * c end end
	local function property(o, keys) for _, k in ipairs(keys) do local v = o:GetAttribute(k) if v ~= nil then return v end end end
	local types = { "PieceType", "Piece", "pieceType", "piece", "PieceName", "ChessPiece", "Figure", "Kind", "Type", "Symbol", "ChessType", "UnitType", "figure", "pieceName" }
	local colors = { "PieceColor", "Side", "pieceColor", "side", "Color", "Colour", "Team", "color", "PieceColour", "TeamColor", "ChessColor", "PlayerSide" }
	local function inspect(o)
		local raw = property(o, types) local p, c = parts(raw, true) local side = Vision.side(property(o, colors))
		local flag = o:GetAttribute("IsWhite") if flag==nil then flag=o:GetAttribute("isWhite") end
		if type(flag) == "boolean" then side = flag and 1 or -1 end local n, s = parts(o.Name)
		if not p and side and (o:IsA("TextLabel") or o:IsA("TextButton")) then p = short[o.Text:lower()] end
		if not p and side and not o.Name:match("^[a-hA-H][1-8]$") then n = n or short[o.Name:lower()] end
		return { p = p or n, c = side or c or s, explicit = raw ~= nil, name = o.Name }
	end
	function Vision.identity(o, root, cache, sensor)
		local node = o local p, c
		for j = 1, 5 do
			if not node or node == root or node:IsA("ScreenGui") then break end local tag = node.Name:lower()
			if j > 1 and (tag:find("board", 1, true) or tag == "grid") then break end local meta = cache[node]
			if not meta then
				if sensor and sensor.static[node] and sensor.static[node].name == node.Name then
					meta = sensor.static[node]
				else
					meta = inspect(node)
					if sensor and node.AttributeChanged and not node:IsA("TextLabel") and not node:IsA("TextButton") then
						local item = node
						if not sensor.events[item] then sensor.events[item] = item.AttributeChanged:Connect(function() sensor.static[item] = nil sensor.dirty=true end) end
						sensor.static[item] = meta
					end
				end
				cache[node] = meta
			end
			p = p or meta.p c = c or meta.c if p and c then return p * c, p, c end node = node.Parent
		end
		return nil, p, c
	end
	function Vision.asset(raw, p, c)
		local kind, side = parts(raw) if p and kind and p ~= kind or c and side and c ~= side then return end kind = kind or p side = side or c
		if kind and side then return kind * side end
	end
	function Vision.valid(b)
		if not b or b.s ~= 1 and b.s ~= -1 then return false end
		local kings, counts, pawns = {}, { [1] = 0, [-1] = 0 }, { [1] = 0, [-1] = 0 } local pieces = {}
		for _, i in ipairs(S) do
			local p = b[i] if type(p) ~= "number" or A(p) > 6 or p ~= F(p) then return false end
			if p ~= 0 then
				local s = p > 0 and 1 or -1 counts[s] = counts[s] + 1 pieces[p] = (pieces[p] or 0) + 1
				if A(p) == 6 then if kings[s] then return false end kings[s] = i end
				if A(p) == 1 then if i < 30 or i > 90 then return false end pawns[s] = pawns[s] + 1 end
			end
		end
		for s = -1, 1, 2 do
			local extra = math.max(0, (pieces[5 * s] or 0) - 1) for p = 2, 4 do extra = extra + math.max(0, (pieces[p * s] or 0) - 2) end
			if not kings[s] or counts[s] > 16 or pawns[s] + extra > 8 then return false end
		end
		return not hit(b, kings[-b.s], b.s)
	end
	local function sample(g, list, map, expected)
		local counts, points = {}, {}
		for _, o in ipairs(list) do
			if o.w > g.d * 0.26 and o.w < g.d * 1.40 and not o.decor then
				local x, y = (o.x - g.x) / g.d, (o.y - g.y) / g.d local a, b = F(x + 0.5), F(y + 0.5)
				if a >= 0 and a < 8 and b >= 0 and b < 8 then
					local i = cell(a, b, g.s) local p = o.p or map[o.key] local miss = math.max(A(x - a), A(y - b))
					if miss > 0.29 then
						if p or o.piece then return nil end
					else
						local k = o.key local t = counts[k] if not t then t = { n = 0, light = 0, wide = 0 } counts[k] = t end
						if not t[i] then t[i] = true t.n = t.n + 1 if (a + b) % 2 == 0 then t.light = t.light + 1 end if o.w >= 0.94 * g.d then t.wide = t.wide + 1 end end
						local row = points[i] or {} points[i] = row row[#row + 1] = o
					end
				end
			end
		end
		for i, row in pairs(points) do
			for j = #row, 1, -1 do
				local o = row[j] local t = counts[o.key]
				if not o.p and (t.n >= 48 or t.n >= 28 and t.wide >= 28 and (t.light == 0 or t.light == t.n)) then table.remove(row, j) end
			end
			if #row == 0 then points[i] = nil end
		end
		local function anonymous(o) return not (o.p or map[o.key] or o.piece or o.kindHint) end
		local total, identified, expectedCount = 0, 0, 0 local overlap, needed = {}, {}
		for i, row in pairs(points) do
			total = total + 1 local verified = false
			for _, o in ipairs(row) do if o.p or map[o.key] then verified = true end if #row > 1 then overlap[o.key] = true end end
			if verified then identified = identified + 1 end
		end
		if expected then
			for _, i in ipairs(S) do if expected[i] ~= 0 then expectedCount = expectedCount + 1 if not points[i] then expected = nil break end end end
			if total - expectedCount > 8 then expected = nil end
		end
		local ignore, extra, skip = {}, 0, {}
		for i, row in pairs(points) do
			local possible = true for _, o in ipairs(row) do if not anonymous(o) then possible = false break end end
			if possible then
				if expected and expected[i] == 0 or identified == 32 and total <= 40 then
					skip[i] = true for _, o in ipairs(row) do if counts[o.key].n <= 4 and overlap[o.key] then ignore[o.key] = true end end
				elseif total > 32 and #row == 1 then
					local o = row[1] if counts[o.key].n == 2 and overlap[o.key] and o.w >= 0.90 * g.d then needed[o.key] = i extra = extra + 1 end
				end
			end
		end
		if extra > 0 and total - extra == 32 then for k, i in pairs(needed) do ignore[k] = true skip[i] = true end end local out = {}
		for i, row in pairs(points) do
			local winner, weight
			for _, o in ipairs(row) do
				local t = counts[o.key]
				if not skip[i] and not (ignore[o.key] and #row > 1 and anonymous(o)) then
					local w = (o.p and 500 or map[o.key] and 300 or o.piece and 200 or t.n > 1 and 100 or 0) + math.min(30, o.z or 0)
					if #row > 1 and o.w < 0.95 * g.d then w = w + 32 end if winner and winner.p and o.p and o.p ~= winner.p then return nil end
					if not winner or w > weight or w == weight and o.key < winner.key then winner, weight = o, w end
				end
			end
			if winner then out[#out + 1] = winner end
		end
		if #out > 32 or g.normalWidth then
			local widths = {} for _, o in ipairs(out) do widths[#widths + 1] = o.w end table.sort(widths)
			local typical = g.normalWidth or widths[math.ceil(#out / 2)] local clean = {}
			for _, o in ipairs(out) do if o.p or o.piece or map[o.key] or o.w >= typical * 0.8 then clean[#clean + 1] = o end end
			if g.normalWidth or #clean == 32 then if not g.normalWidth and #out > 32 then g.normalWidth = typical end out = clean end
		end
		return out
	end
	local function compatible(pos, obs)
		for _, i in ipairs(S) do
			local p, v = pos[i], obs[i] if (p ~= 0) ~= (v ~= nil) then return false end
			if type(v) == "table" then
				if not v[p] then return false end
			elseif v and v ~= 0 and p ~= v then return false end
		end
		return true
	end
	local function observeCells(g, items, map)
		local obs = {}
		for _, o in ipairs(items) do
			local x, y = F((o.x - g.x) / g.d + 0.5), F((o.y - g.y) / g.d + 0.5) local i = cell(x, y, g.s)
			local instance = g.instances and g.instances[o.object]
			local tracked = instance and instance.i ~= i and instance.key == o.key and instance.p or nil
			obs[i] = o.p or tracked or map[o.key] or (g.allowed and g.allowed[o.key]) or 0
		end
		return obs
	end
	local function marksFor(g, labels)
		if not labels then return end
		if labels.lastPair and labels.lastPair[1] ~= labels.lastPair[2] then return { [labels.lastPair[1]] = true, [labels.lastPair[2]] = true } end
		if not labels.lastMove then return end local t, n = {}, 0
		for _, o in ipairs(labels.lastMove) do
			local x, y = (o.x - g.x) / g.d, (o.y - g.y) / g.d local a, b = F(x + 0.5), F(y + 0.5)
			if a >= 0 and a <= 7 and b >= 0 and b <= 7 and A(x - a) < 0.28 and A(y - b) < 0.28 then
				local i = cell(a, b, g.s) if not t[i] then t[i] = true n = n + 1 end
			end
		end
		if n == 2 then return t end
	end
	local function reconcile(base, obs, signal, marks)
		if compatible(base, obs) then return base end local answer, ambiguous, marked, markedConflict
		local function check(c, move)
			if (not signal or signal == c.s) and compatible(c, obs) then
				if answer and not same(answer, c) then ambiguous = true end
				if marks and marks[move[1]] and marks[move[2]] then if marked and not same(marked, c) then markedConflict = true end marked = c end
				answer = c
			end
		end
		local lost = 0 for _, i in ipairs(S) do if base[i] ~= 0 and not obs[i] then lost = lost + 1 end end if lost == 0 or lost > 5 then return end
		local first = moves(base) for _, u in ipairs(first) do if not obs[u[1]] and obs[u[2]] then check(play(base, u), u) end end
		if answer then if not ambiguous then return answer elseif not markedConflict then return marked end return end if lost < 2 then return end
		for _, u in ipairs(first) do
			local v0 = obs[u[1]]
			if not v0 or type(v0) == "table" or v0 * base.s <= 0 then
				local child = play(base, u)
				for _, v in ipairs(moves(child)) do
					if not obs[v[1]] and obs[v[2]] then check(play(child, v), v) if ambiguous and (not marks or markedConflict) then return end end
				end
			end
		end
		if not ambiguous then return answer end if not markedConflict then return marked end
	end
	local function pattern(g, items, base, signal, strict)
		if #items < 2 or #items > 32 or not base then return end
		local obs = observeCells(g, items, {}) local pos if strict then if compatible(base, obs) then pos = base end else pos = reconcile(base, obs, signal) end
		if not pos or not Vision.valid(pos) then return end local learned, shared, allowed = {}, {}, {}
		for _, o in ipairs(items) do
			local i = cell(F((o.x - g.x) / g.d + 0.5), F((o.y - g.y) / g.d + 0.5), g.s) local k = o.key allowed[k] = allowed[k] or {}
			allowed[k][pos[i]] = true if learned[k] and learned[k] ~= pos[i] then shared[k] = true end learned[k] = pos[i]
		end
		for k in pairs(shared) do learned[k] = nil end g.map = learned g.shape = true g.reference = pos g.allowed = allowed
		return pos
	end
	function Vision.track(g, pos, images)
		if g.textOnly or not images then return end local t = {}
		for _, o in ipairs(images) do
			if o.object then
				local x, y = F((o.x - g.x) / g.d + 0.5), F((o.y - g.y) / g.d + 0.5)
				if x >= 0 and x < 8 and y >= 0 and y < 8 then local i = cell(x, y, g.s) if pos[i] and pos[i] ~= 0 then t[o.object] = { key = o.key, i = i, p = pos[i] } end end
			end
		end
		g.instances = t
	end
	function Vision.stable(g, list)
		if not g.map then return false end for _, o in ipairs(list) do if not g.shape and not g.map[o.key] then return false end end
		return true
	end
	function Vision.turn(labels, view)
		local found = labels.turn
		for _, o in ipairs(labels) do
			local t = norm(o.raw or o.t):gsub("Х", "х"):gsub("В", "в"):gsub("Т", "т"):gsub("Б", "б"):gsub("Ч", "ч"):gsub("ё", "е")
			t = t:gsub("’", ""):gsub("['%s!%.,:%-]", "")
			local s
			if
				t == "yourturn"
				or t == "yourmove"
				or t == "вашход"
				or t == "твойход"
				or t == "вашаочередь"
				or t == "ходите"
			then
				s = labels.player or view
			elseif
				t == "opponentsturn"
				or t == "opponentturn"
				or t == "ходсоперника"
				or t == "ходбота"
				or t == "ходпротивника"
				or t == "opponentsmove"
			then
				s = -(labels.player or view)
			elseif t == "whitetomove" or t == "whitesturn" or t == "whiteturn" or t == "ходбелых" or t == "белыеходят" then
				s = 1
			elseif t == "blacktomove" or t == "blacksturn" or t == "blackturn" or t == "ходчерных" or t == "черныеходят" then s = -1 end
			if s then if found and found ~= s then return nil end found = s end
		end
		return found or labels.running
	end
	function Vision.map(list, old)
		local map = {}
		for k, v in pairs(old or {}) do map[k] = v end
		for _, o in ipairs(list) do if o.p then map[o.key] = o.p end end
		return map
	end
	function Vision.snapshot(g, list, labels, expected)
		if not g or g.textOnly or not g.map then return end
		local items = sample(g, list, g.map, expected)
		if not items or #items < 2 then return end
		local obs = observeCells(g, items, g.map) local unknown = false
		for _, v in pairs(obs) do if v == 0 then unknown = true break end end
		if expected and (unknown or g.shape) and compatible(expected, obs) then return expected end
		if unknown or g.shape then
			if not g.reference then return end
			local signal = labels and Vision.turn(labels, g.s) local c = reconcile(g.reference, obs, signal, marksFor(g, labels))
			if c then return c end
			return
		end
		return obs
	end
	function Vision.link(b, r)
		if not b or not r then return end
		if same(b, r) then return b end
		local count = 0
		for _, i in ipairs(S) do if b[i] ~= (r[i] or 0) then count = count + 1 end end
		if count < 2 or count > 8 then return end
		local z, m, n = sync(b, r) if z then z.assumed = nil return z, m, n end
		if b.assumed then
			local other = prepare(b) other.s = -b.s other.e = 0
			if not hit(other, other.s == 1 and other.bk or other.wk, other.s) then
				local c, first, second = sync(other, r) if c then c.assumed = nil return c, first, second end
			end
		end
	end
	function Vision.recent(g, labels, b)
		local marked = marksFor(g, labels)
		if not marked then return end
		local src, dst
		for i in pairs(marked) do if b[i] == 0 then src = i else dst = i end end
		if not src or not dst then return end
		local p = b[dst] local side = p > 0 and 1 or -1 local dy = F(dst / 10) - F(src / 10)
		local dx = dst % 10 - src % 10 local a, z = A(dx), A(dy) local k = A(p)
		if k == 1 then
			if dy == side * 2 and dx == 0 and F(src / 10) == (side == 1 and 3 or 8) and b[src + 10 * side] == 0 then return -side, src + 10 * side end
			if dy == side and a <= 1 then return -side end
		elseif k == 2 then
			if a * z == 2 then return -side end
		elseif k == 6 then
			if a <= 1 and z <= 1 or z == 0 and a == 2 and src % 10 == 5 then return -side end
		elseif k == 3 and a == z or k == 4 and a * z == 0 or k == 5 and (a == z or a * z == 0) then
			local step = (dx == 0 and 0 or dx / a) + (dy == 0 and 0 or dy / z) * 10
			for i = src + step, dst - step, step do if b[i] ~= 0 then return end end
			return -side
		end
	end
	local function decode(g, list, labels, map)
		local a = read(g, list, map)
		if not a then return end
		local b = { e = 0, limited = true, [-25] = true, [-95] = true }
		local wk, bk
		local n1, n2, p1, p2, orient = 0, 0, 0, 0, 0
		for _, i in ipairs(S) do
			local p = a[i] or 0 b[i] = p
			if p ~= 0 then
				if p == 6 then if wk then return end wk = i end
				if p == -6 then if bk then return end bk = i end
				if A(p) == 1 and (i < 30 or i > 90) then return end
				if p > 0 then n1 = n1 + 1 else n2 = n2 + 1 end
				if p == 1 then
					p1 = p1 + 1
				elseif p == -1 then p2 = p2 + 1 end
				local weight = A(p) == 6 and 3 or A(p) == 1 and 2 or 1 orient = orient + (p > 0 and 1 or -1) * (5.5 - F(i / 10)) * weight
			end
		end
		if not wk or not bk or n1 > 16 or n2 > 16 or p1 > 8 or p2 > 8 then return end
		local white, black = hit(b, wk, -1), hit(b, bk, 1)
		if white and black then return end
		local signal = Vision.turn(labels, g.s) local checked = white and 1 or black and -1
		if checked and signal and signal ~= checked then return end
		local last, ep = Vision.recent(g, labels, b) b.s = checked or signal or last or labels.player or g.s
		if ep and last == b.s then b.e = ep end
		b.assumed = not checked and not signal and not last or nil g.map = map
		return b, n1 + n2, orient
	end
	function Vision.direct(labels, rects, list, record, forced, old)
		if not record or not Vision.valid(record) then return end
		if labels.turn and labels.turn ~= record.s then return end
		local side = forced or labels.orientation
		local frame
		local candidates = rulers(labels, side)
		if #candidates == 0 then
			for _, h in ipairs(rects or {}) do
				if h.d >= 12 and (h.priority or 0) >= 8 then
					for k = 1, -1, -2 do if not side or side == k then candidates[#candidates + 1] = { s = k, x = h.x, y = h.y, d = h.d } end end
				end
			end
		end
		for _, q in ipairs(candidates) do
			local files, ranks = {}, {}
			for _, o in ipairs(labels) do
				if o.t:match("^[a-h]$") then
					local f = o.t:byte() - 97
					if q.s < 0 then f = 7 - f end
					if A((o.x - q.x) / q.d - f) < 0.65 and A((o.y - q.y) / q.d - 7) < 0.68 then files[f] = true end
				elseif o.t:match("^[1-8]$") then
					local r = q.s == 1 and 8 - tonumber(o.t) or tonumber(o.t) - 1
					if A((o.y - q.y) / q.d - r) < 0.65 and A((o.x - q.x) / q.d) < 0.68 then ranks[r] = true end
				end
			end
			local nf, nr = 0, 0
			for _ in pairs(files) do nf = nf + 1 end
			for _ in pairs(ranks) do nr = nr + 1 end
			if nf >= 5 and nr >= 5 then frame = q break end
		end
		if not frame and side then
			local candidate
			for _, h in ipairs(rects or {}) do
				if (h.priority or 0) >= 11 then
					if
						candidate
						and (A(candidate.x - h.x) > 0.20 * h.d or A(candidate.y - h.y) > 0.20 * h.d or A(candidate.d - h.d) > 0.04 * h.d)
					then
						return
					end
					candidate = candidate or h
				end
			end
			if candidate then frame = { s = side, x = candidate.x, y = candidate.y, d = candidate.d } end
		end
		if not frame then return end
		for _, h in ipairs(rects or {}) do
			if A(frame.d - h.d) < 0.025 * frame.d and A(frame.x - h.x) < 0.17 * frame.d and A(frame.y - h.y) < 0.17 * frame.d then
				frame.x, frame.y, frame.d = h.x, h.y, h.d
				break
			end
		end
		local map = old and old.map or {}
		for _, o in ipairs(list) do
			local p = o.p or map[o.key]
			if p and o.w > frame.d * 0.32 and o.w < frame.d * 1.35 then
				local x, y = (o.x - frame.x) / frame.d, (o.y - frame.y) / frame.d local u, v = F(x + 0.5), F(y + 0.5)
				if u >= 0 and u <= 7 and v >= 0 and v <= 7 and A(x - u) < 0.24 and A(y - v) < 0.24 and record[cell(u, v, frame.s)] ~= p then return end
			end
		end
		frame.direct = true frame.source = "Журнал" frame.player = labels.player or frame.s frame.reference = record frame.map = map
		if not old then
			local items = sample(frame, list, {}, record)
			if items and #items >= 2 then if not bind(frame, items, record, {}) then pattern(frame, items, record, nil, true) end Vision.track(frame, record, items) end
		end
		return frame
	end
	local function chooseView(labels, forced)
		if forced then return forced end
		for _, x in ipairs(labels) do
			if x.t:match("^[a-h]$") then
				for _, y in ipairs(labels) do
					if y.t:match("^[a-h]$") and A(x.t:byte() - y.t:byte()) >= 3 and A(x.y - y.y) < 8 and A(x.x - y.x) > 36 then
						return (x.t:byte() - y.t:byte()) * (x.x - y.x) > 0 and 1 or -1
					end
				end
			end
		end
	end
	local function lattice(list, add)
		if #list < 4 or #list > 64 then return end
		local xmin, xmax, ymin, ymax = 1e6, -1e6, 1e6, -1e6 local widths = {}
		for i, o in ipairs(list) do xmin = math.min(xmin, o.x) xmax = math.max(xmax, o.x) ymin = math.min(ymin, o.y) ymax = math.max(ymax, o.y) widths[i] = o.w end
		table.sort(widths)
		local width = widths[math.ceil(#widths / 2)] local span = math.max(xmax - xmin, ymax - ymin) for n = 7, 4, -1 do
			local d = span / n
			if d >= 10 and width >= 0.34 * d and width <= 1.28 * d then
				local valid = true
				for _, o in ipairs(list) do
					local x, y = (o.x - xmin) / d, (o.y - ymin) / d
					if A(x - F(x + 0.5)) > 0.16 or A(y - F(y + 0.5)) > 0.16 then valid = false break end
				end
				local dx, dy = 7 - F((xmax - xmin) / d + 0.5), 7 - F((ymax - ymin) / d + 0.5)
				if valid and dx == 0 and dy == 0 then add(xmin, ymin, d, 5) end
			end
		end
	end
	-- Fit ranks independently of unrelated icons and cropped margins.
local function rankGrid(list,add,pause)
	if #list<8 or #list>400 then return end
	local byY={}
	for _,o in ipairs(list) do if not o.decor and o.w>=5 then byY[#byY+1]=o end end
	table.sort(byY,function(a,b)return a.y<b.y end)
	local i=1
	while i<=#byY do
	local first=byY[i] local row={}
	repeat row[#row+1]=byY[i] i=i+1 until not byY[i] or byY[i].y-first.y>math.max(2,first.w*.19)
	if #row>=6 and #row<=60 then
	table.sort(row,function(a,b)return a.x<b.x end)
	for a=1,#row-5 do
	local left=row[a]
	for b=a+5,math.min(#row,a+12) do
		local d=(row[b].x-left.x)/7
		if d>=10 and left.w>=d*.29 and left.w<=d*1.35 then
		local count,last,y=0,-1,0
		for j=a,b do
		local o=row[j] local x=(o.x-left.x)/d local f=F(x+.5) if f~=last and A(x-f)<.13 and o.w>.28*d and o.w<1.38*d then count=count+1 last=f y=y+o.y end end
		if count>=6 then
		local n=0 local top=1e9 local bottom=-1e9
		for _,o in ipairs(byY) do
		local x=(o.x-left.x)/d local v=(o.y-y/count)/d
		if x>-.18 and x<7.18 and A(x-F(x+.5))<.17 and A(v-F(v+.5))<.17 and A(v)<7.2 and o.w>.28*d and o.w<d*1.38 then
			top=math.min(top,F(v+.5)) bottom=math.max(bottom,F(v+.5)) n=n+1
		end
		end
		if bottom-top==7 and n>=12 then add(left.x,y/count+top*d,d,9) return end
		end
		end
	end
	end
	if pause then pause() end
	end
	end
end
function Vision.find(list, labels, forced, prior, known, yieldFn, hints)
		local pos, source = recover(labels, yieldFn) local map = Vision.map(list, known) local typed = {}
		for _, o in ipairs(list) do if map[o.key] then typed[#typed + 1] = o end end
		local view = chooseView(labels, forced or labels.orientation) local grids, used = {}, {}
		local function add(x, y, d, priority, s)
			if not d or d < 10 or #grids > 94 then return end
			for side = 1, -1, -2 do
				if (not view or view == side) and (not s or s == side) then
					local id = F(x + 0.5) .. "/" .. F(y + 0.5) .. "/" .. F(d * 4) .. "/" .. side
					if not used[id] then used[id] = true grids[#grids + 1] = { x = x, y = y, d = d, s = side, priority = priority } end
				end
			end
		end
		for _, g in ipairs(rulers(labels, view)) do add(g.x, g.y, g.d, 12, g.s) end
		for _, g in ipairs(hints or {}) do add(g.x, g.y, g.d, g.priority or 8, g.s) end
		lattice(typed, add)
		if #typed < 8 then lattice(list, add) end
	if #grids==0 or (not hints or #hints==0) and #list>32 then rankGrid(#typed>=12 and typed or list,add,yieldFn) end
		local groups = {}
		for _, o in ipairs(list) do local t = groups[o.key] or {} groups[o.key] = t if #t < 32 then t[#t + 1] = o end end
		for _, t in pairs(groups) do
			if #t >= 8 and #t < 32 then
				table.sort(t, function(a, b) return a.x < b.x end)
				local done = {}
				for _, o in ipairs(t) do
					local row = {}
					for _, q in ipairs(t) do if A(q.y - o.y) < o.w * 0.20 then row[#row + 1] = q end end
					if #row == 8 and not done[row[1]] then
						done[row[1]] = true local d = (row[8].x - row[1].x) / 7
						add(row[1].x, o.y - d, d, 4)
						add(row[1].x, o.y - 6 * d, d, 4)
					end
				end
			end
		end
		if (#grids == 0 or grids[1].priority < 8) and (pos or prior) then
			local tmp = {} for side = 1, -1, -2 do
				if not view or view == side then
					infer(#typed >= 2 and typed or list, pos or prior, side, tmp)
					for _, g in ipairs(tmp) do add(g.x, g.y, g.d, 3, g.s) end
					tmp = {}
				end
			end
		end
		table.sort(grids, function(a, b)
			if a.priority ~= b.priority then return a.priority > b.priority end
			if a.d ~= b.d then return a.d > b.d end
			return a.s > b.s
		end)
		local best, chosen, label, quality = nil, nil, nil, -1e6
		local function offer(g, b, why, q)
			if not Vision.valid(b) or not Vision.stable(g, g.items) then return end
			g.reference = b
			Vision.track(g, b, g.items)
			g.player = labels.player or g.s g.source = why q = q + g.priority + (g.s == 1 and 0.001 or 0)
			if q > quality then best, chosen, label, quality = g, b, why, q end
		end
		local initial = start()
		local function consider(g, list)
			g.items = list local r = read(g, list, map)
			local function match(p)
				if not p then return false end
				if r and same(p, r) and #typed >= 2 then g.map = map return Vision.stable(g, list) end
				return bind(g, list, p, map)
			end
			if match(pos) then
				offer(g, pos, source, 10000)
			elseif match(initial) then
				offer(g, initial, "Старт", 9900)
			elseif match(prior) then
				offer(g, prior, "Доска", 9800)
			else
				local c = prior and r and Vision.link(prior, r)
				if c and #typed >= 2 then g.map = map end
				if c and Vision.stable(g, list) then
					offer(g, c, "Синхронизация", 9700)
				else
					local signal = Vision.turn(labels, g.s) local exact = pos and pattern(g, list, pos, signal, true)
					if exact then offer(g, exact, source, 9950) return end
					local linked = prior and pattern(g, list, prior, signal, false)
					if linked then offer(g, linked, "По ходам", 9650) return end
					if #list == 32 and not prior and not pos then
						local base = pattern(g, list, initial, signal, false)
						if base then offer(g, base, "Расстановка", 9600) return end
					elseif #list == 32 and pattern(g, list, initial, signal, true) then offer(g, initial, "Старт", 9600) return end
					local b, n, orientation = decode(g, list, labels, map)
					if b and (n == #typed or g.priority >= 8 or n >= #typed - 2 and n >= 8) then
						local raw = read(g, list) local unknown = false
						if prior then
							local delta, flipped = 0, 0
							for _, i in ipairs(S) do if prior[i] ~= b[i] then delta = delta + 1 end if prior[i] ~= b[119 - i] then flipped = flipped + 1 end end
							if delta == 1 or flipped == 1 then unknown = true end
						end
						if raw then for _, k in pairs(raw) do if not map[k] then unknown = true break end end end
						if not unknown and (not raw or not pos or not same(b, pos) or b.s == pos.s) then
							offer(g, b, "Без истории", n * 100 + math.min(30, math.max(-30, orientation)))
						end
					end
				end
			end
		end
		local most = 0
		for index, g in ipairs(grids) do
			if yieldFn and index % 12 == 0 then yieldFn() end
			local fixed = g.priority >= 14 or g.priority == 11
			if g.priority == 12 then
				for _, h in ipairs(hints or {}) do
					if (h.priority or 0) >= 11 and A(g.d - h.d) < 0.03 * g.d and A(g.x - h.x) < 0.22 * g.d and A(g.y - h.y) < 0.22 * g.d then
						g.x, g.y, g.d = h.x, h.y, h.d fixed = true
						break
					end
				end
			end
			if not fixed then refine(g, #typed >= 2 and typed or list) end
			local items = sample(g, list, map, pos) if items then most = math.max(most, #items) if #items >= 2 then consider(g, items) end end
			g.items = nil
	if best==g and quality>=9900 and items and #items==32 and (view or #typed>=30) and (fixed or g.priority>=5) then break end
	end
	if best then if not view then best.guessed = true best.both = not labels.player end return best, chosen, label end
		if pos and Vision.valid(pos) and #typed == 0 and most <= 6 and view and source == "Журнал" and (pos.ply or 0) >= 1 then
			for _, grid in ipairs(grids) do
				if grid.priority == 12 and grid.s == view then
					grid.textOnly = true grid.ruler = true grid.player = labels.player or view grid.map = {} grid.source = "Журнал и координаты"
					return grid, pos, grid.source
				end
			end
		end
		if pos and Vision.valid(pos) and not (#typed >= 2 and #grids > 0 or most > 6 and #grids > 0) then
			local g = { x = 0, y = 0, d = 0, s = view or labels.player or pos.s, player = labels.player or view } g.textOnly = true
			g.both = not view g.map = known or {}
			return g, pos, source
		end
		return nil, nil, #grids == 0 and "Поиск доски" or most == 0 and "Жду фигуры" or "Жду позицию"
	end
end
local find = Vision.find
do
	local index = {} local records = {
		{ "", { "e2e4", "e7e5", "g1f3" }, 40, 14 }, { "e2e4", { "e7e5", "g1f3", "b8c6" }, -30, 14 }, { "e2e4d7d5", { "e4d5", "g8f6", "d2d4" }, 64, 16 }, { "e2e4d7d5e4d5", { "g8f6", "d2d4", "f6d5" }, -69, 16 }, { "e2e4d7d5e4d5d8d5", { "b1c3", "d5d8", "d2d4" }, 73, 16 },
		{ "e2e4d7d5e4d5d8d5b1c3", { "d5d8", "d2d4", "g7g6" }, -84, 16 }, { "e2e4d7d5e4d5d8d5b1c3d5a5", { "d2d4", "g8f6", "c1d2" }, 70, 16 }, { "e2e4d7d5e4d5d8d5b1c3d5a5d2d4", { "g8f6", "c1d2", "a5b6" }, -85, 16 }, { "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6", { "g1f3", "c8f5", "f3e5" }, 72, 16 }, { "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3", { "g7g6", "f1c4", "f8g7" }, -75, 16 },
		{ "e2e4d7d5e4d5g8f6", { "f1b5", "c8d7", "b5c4" }, 64, 16 }, { "e2e4d7d5e4d5g8f6d2d4", { "f6d5", "g1f3", "c8f5" }, -60, 16 }, { "e2e4d7d5e4d5g8f6d2d4f6d5", { "c2c4", "d5f6", "g1f3" }, 71, 16 }, { "e2e4e7e5", { "g1f3", "b8c6", "f1b5" }, 33, 14 }, { "d2d4", { "d7d5", "c2c4", "e7e6" }, -20, 14 },
		{ "e2e4e7e5g1f3", { "b8c6", "b1c3", "g8f6" }, -41, 14 }, { "e2e4e7e5g1f3b8c6", { "f1b5", "a7a6", "b5a4" }, 39, 14 }, { "e2e4c7c5", { "g1f3", "d7d6", "d2d4" }, 44, 14 }, { "e2e4c7c5g1f3", { "d7d6", "b1c3", "e7e5" }, -29, 14 }, { "d2d4g8f6", { "c2c4", "e7e6", "b1c3" }, 26, 14 },
		{ "d2d4g8f6c2c4", { "e7e6", "b1c3", "d7d5" }, -33, 14 }, { "d2d4d7d5", { "c2c4", "e7e6", "g1f3" }, 24, 14 }, { "d2d4d7d5c2c4", { "e7e6", "b1c3", "g8f6" }, -34, 14 }, { "e2e4c7c5g1f3d7d6", { "d2d4", "c5d4", "f3d4" }, 38, 14 }, { "e2e4e7e6", { "d2d4", "d7d5", "b1c3" }, 45, 14 },
		{ "e2e4c7c6", { "g1f3", "d7d6", "d2d4" }, 62, 14 }, { "e2e4e7e6d2d4", { "d7d5", "b1c3", "g8f6" }, -39, 14 }, { "e2e4c7c6d2d4", { "d7d6", "g1f3", "b8d7" }, -64, 14 }, { "e2e4c7c6d2d4d7d5", { "e4e5", "c6c5", "g1f3" }, 43, 14 }, { "c2c4", { "e7e5", "d2d3", "g8f6" }, -9, 14 },
		{ "e2e4e7e6d2d4d7d5", { "b1c3", "g8f6", "c1g5" }, 47, 14 }, { "g1f3", { "d7d5", "d2d4", "g8f6" }, -27, 14 }, { "d2d4g8f6c2c4g7g6", { "g1f3", "f8g7", "b1c3" }, 34, 14 }, { "e2e4c7c5g1f3b8c6", { "d2d4", "c5d4", "f3d4" }, 41, 14 }, { "d2d4g8f6c2c4e7e6", { "g1f3", "d7d5", "c4d5" }, 17, 14 },
		{ "d2d4d7d5c2c4e7e6", { "b1c3", "f8e7", "g1f3" }, 29, 14 }, { "e2e4c7c5b1c3", { "e7e6", "g1f3", "b8c6" }, -40, 14 }, { "g1f3d7d5", { "e2e3", "e7e6", "d2d4" }, 18, 14 }, { "b2b3", { "e7e5", "c1b2", "b8c6" }, 25, 14 }, { "e2e4e7e5g1f3g8f6", { "d2d4", "f6e4", "f3e5" }, 58, 14 },
		{ "e2e4c7c5g1f3e7e6", { "b1c3", "b8c6", "d2d4" }, 39, 14 }, { "d2d4d7d5c2c4c7c6", { "g1f3", "g8f6", "e2e3" }, 37, 14 }, { "c2c4e7e5", { "d2d3", "g8f6", "g1f3" }, 21, 14 }, { "c2c4c7c5", { "g1f3", "g7g6", "e2e3" }, 20, 14 }, { "g1f3d7d5g2g3", { "g7g6", "f1g2", "g8f6" }, -20, 14 },
		{ "g2g3", { "e7e5", "c2c4", "c7c6" }, -7, 14 }, { "e2e4e7e5b1c3", { "b8c6", "g1f3", "g8f6" }, -25, 14 }, { "e2e4d7d6", { "d2d4", "g8f6", "b1c3" }, 47, 14 }, { "d2d4g8f6c2c4c7c5", { "d4d5", "g7g6", "b1c3" }, 68, 14 }, { "c2c4e7e5b1c3", { "g8f6", "e2e3", "f8b4" }, -4, 14 },
		{ "g1f3g8f6", { "d2d4", "d7d5", "c2c4" }, 29, 14 }, { "d2d4g8f6g1f3", { "d7d5", "c2c4", "e7e6" }, -25, 14 }, { "e2e4e7e5f1c4", { "g8f6", "b1c3", "f8c5" }, 1, 14 }, { "e2e4e7e5g1f3b8c6f1b5", { "a7a6", "b5a4", "g8f6" }, -35, 14 }, { "e2e4e7e5g1f3b8c6f1c4", { "g8f6", "d2d3", "f8c5" }, -29, 14 },
		{ "e2e4c7c5g1f3d7d6d2d4", { "c5d4", "d1d4", "b8c6" }, -6, 14 }, { "e2e4c7c5g1f3d7d6d2d4c5d4", { "f3d4", "g8f6", "b1c3" }, 43, 14 }, { "e2e4c7c5g1f3d7d6d2d4c5d4f3d4", { "g8f6", "b1c3", "a7a6" }, -42, 14 }, { "e2e4e7e5g1f3b8c6f1b5a7a6", { "b5a4", "g8f6", "e1g1" }, 36, 14 }, { "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6", { "b1c3", "b8c6", "c1g5" }, 47, 14 },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3", { "a7a6", "c1g5", "b8d7" }, -39, 14 }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4", { "g8f6", "e1g1", "f8e7" }, -32, 14 }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6", { "d2d3", "d7d6", "c2c3" }, 29, 14 }, { "e2e4e7e5g1f3b8c6f1c4f8c5", { "e1g1", "d7d6", "c2c3" }, 29, 14 }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3", { "g8f6", "d2d3", "d7d6" }, -24, 14 },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6", { "d2d4", "e5d4", "c3d4" }, 16, 14 }, { "e2e4e7e5g1f3b8c6f1c4g8f6", { "b1c3", "f8c5", "d2d3" }, 27, 14 }, { "d2d4g8f6c2c4g7g6b1c3", { "d7d5", "g1f3", "f8g7" }, -32, 14 }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1", { "f8e7", "d2d3", "b7b5" }, -44, 14 }, { "d2d4d7d5c2c4e7e6b1c3", { "g8f6", "c1g5", "f8e7" }, -29, 14 },
		{ "d2d4d7d5c2c4e7e6b1c3g8f6", { "c1g5", "f8e7", "e2e3" }, 30, 14 }, { "d2d4g8f6c2c4g7g6b1c3f8g7", { "e2e4", "d7d6", "f1e2" }, 48, 14 }, { "e2e4c7c6d2d4d7d5e4d5", { "c6d5", "g1f3", "g8f6" }, -29, 14 }, { "e2e4c7c6d2d4d7d5e4d5c6d5", { "c2c4", "g8f6", "b1c3" }, 23, 14 }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3", { "d7d6", "a2a4", "a7a5" }, -18, 14 },
		{ "e2e4c7c5g1f3b8c6d2d4", { "c5d4", "f3d4", "e7e5" }, -35, 14 }, { "e2e4c7c5g1f3b8c6d2d4c5d4", { "f3d4", "e7e5", "d4b5" }, 38, 14 }, { "e2e4c7c5g1f3b8c6d2d4c5d4f3d4", { "g7g6", "c1e3", "f8g7" }, -35, 14 }, { "e2e4c7c5g1f3e7e6d2d4", { "c5d4", "f3d4", "g8f6" }, -32, 14 }, { "e2e4c7c5g1f3e7e6d2d4c5d4", { "f3d4", "a7a6", "f1d3" }, 58, 14 },
		{ "e2e4c7c5g1f3e7e6d2d4c5d4f3d4", { "g8f6", "b1c3", "b8c6" }, -37, 14 }, { "e2e4c7c6d2d4d7d5e4e5", { "c8f5", "g2g4", "f5d7" }, -33, 14 }, { "e2e4e7e5g1f3b8c6d2d4", { "e5d4", "f3d4", "g8f6" }, -27, 14 }, { "e2e4e7e6d2d4d7d5b1c3", { "g8f6", "c1g5", "d5e4" }, -51, 14 }, { "e2e4c7c6d2d4d7d5e4e5c8f5", { "g1f3", "e7e6", "f1e2" }, 37, 14 },
		{ "d2d4g8f6c2c4g7g6b1c3f8g7e2e4", { "e8g8", "f1e2", "d7d6" }, -44, 14 }, { "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6", { "g1f3", "e8g8", "h2h3" }, 49, 14 }, { "d2d4g8f6c2c4e7e6b1c3", { "d7d5", "c1g5", "f8e7" }, -30, 14 }, { "d2d4g8f6c2c4e7e6b1c3f8b4", { "e2e3", "c7c5", "f1d3" }, 23, 14 }, { "e2e4e7e5g1f3b8c6b1c3", { "g8f6", "d2d4", "e5d4" }, -25, 14 },
		{ "e2e4e7e5g1f3b8c6f1c4g8f6d2d3", { "f8c5", "b1c3", "e8g8" }, -22, 14 }, { "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5", { "c2c3", "d7d6", "e1g1" }, 12, 14 }, { "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1", { "d7d6", "a2a4", "a7a6" }, -16, 14 }, { "e2e4e7e5g1f3g8f6f3e5", { "d7d6", "e5f3", "f6e4" }, -40, 14 }, { "e2e4e7e5g1f3b8c6d2d4e5d4", { "f3d4", "g8f6", "d4c6" }, 40, 14 },
		{ "e2e4e7e5g1f3b8c6f1b5g8f6", { "d2d3", "d7d6", "c2c3" }, 22, 14 }, { "e2e4e7e6d2d4d7d5e4e5", { "c7c5", "c2c3", "d8b6" }, -30, 14 }, { "e2e4e7e6d2d4d7d5e4e5c7c5", { "c2c3", "d8b6", "g1f3" }, 42, 14 }, { "e2e4g8f6", { "e4e5", "f6d5", "d2d4" }, 54, 14 }, { "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3", { "e8g8", "c1e3", "e7e5" }, -48, 14 },
		{ "d2d4g8f6c2c4c7c5d4d5", { "d7d6", "b1c3", "g7g6" }, -88, 14 }, { "d2d4f7f5", { "c1g5", "g7g6", "e2e3" }, 50, 14 }, { "d2d4f7f5g2g3", { "g8f6", "c2c4", "e7e6" }, -57, 14 }, { "c2c4e7e5b1c3g8f6", { "g1f3", "b8c6", "a2a3" }, 0, 14 }, { "g1f3d7d5g2g3g8f6", { "d2d4", "g7g6", "c2c4" }, 21, 14 },
		{ "g1f3d7d5g2g3g8f6f1g2", { "c7c5", "e1g1", "b8c6" }, -29, 14 }, { "e2e4e7e5g1f3b8c6b1c3g8f6", { "f1b5", "f8b4", "e1g1" }, 17, 14 }, { "e2e4c7c5g1f3b8c6f1b5", { "e7e6", "b5c6", "b7c6" }, -38, 14 }, { "e2e4c7c5g1f3b8c6f1b5g7g6", { "e1g1", "f8g7", "d2d3" }, 24, 14 }, { "e2e4c7c5b1c3b8c6", { "g1f3", "e7e5", "f1c4" }, 38, 14 },
		{ "e2e4c7c5b1c3b8c6g2g3", { "g7g6", "g1f3", "f8g7" }, 12, 14 }, { "e2e4c7c5b1c3b8c6g2g3g7g6", { "g1f3", "f8g7", "f1g2" }, -8, 14 }, { "e2e4b8c6", { "d2d4", "d7d5", "e4e5" }, 46, 14 }, { "d2d4g8f6g1f3g7g6", { "c2c4", "f8g7", "b1c3" }, 23, 14 }, { "d2d4g8f6g1f3g7g6c1f4", { "f8g7", "b1d2", "c7c5" }, -13, 14 },
		{ "e2e4e7e5g1f3g8f6f3e5d7d6", { "e5f3", "f6e4", "d2d4" }, 42, 14 }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3", { "f6e4", "d2d4", "d6d5" }, -39, 14 }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4", { "d2d4", "d6d5", "f1d3" }, 53, 14 }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4", { "d6d5", "f1d3", "f8d6" }, -43, 14 }, { "e2e4e7e5g1f3b8c6d2d4e5d4f3d4", { "g8f6", "d4c6", "b7c6" }, -36, 14 },
		{ "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6", { "b1c3", "d7d6", "c1g5" }, 49, 14 }, { "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3", { "e7e5", "d4b5", "d7d6" }, -39, 14 }, { "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6", { "b1c3", "d7d6", "c1e3" }, 58, 14 }, { "e2e4e7e6d2d4d7d5e4e5c7c5c2c3", { "b8c6", "g1f3", "c8d7" }, -34, 14 }, { "e2e4e7e6d2d4d7d5e4d5", { "e6d5", "f1d3", "f8d6" }, -15, 14 },
		{ "e2e4e7e6d2d4d7d5e4d5e6d5", { "g1f3", "g8f6", "f1d3" }, 23, 14 }, { "e2e4d7d6d2d4", { "e7e5", "c2c3", "f8e7" }, -48, 14 }, { "e2e4g8f6e4e5", { "f6d5", "g1f3", "d7d6" }, -63, 14 }, { "e2e4g8f6e4e5f6d5", { "g1f3", "d7d6", "c2c4" }, 60, 14 }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5", { "f8e7", "e2e3", "e8g8" }, -30, 14 },
		{ "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7", { "e2e3", "e8g8", "g1f3" }, 24, 14 }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3", { "h7h6", "g5h4", "e8g8" }, -27, 14 }, { "d2d4d7d5c2c4c7c6g1f3", { "g8f6", "b1c3", "d5c4" }, -32, 14 }, { "d2d4d7d5c2c4c7c6g1f3g8f6", { "b1c3", "d5c4", "a2a4" }, 36, 14 }, { "d2d4d7d5c2c4c7c6g1f3g8f6b1c3", { "d5c4", "a2a4", "c8f5" }, -24, 14 },
		{ "d2d4d7d5c2c4d5c4", { "e2e4", "e7e5", "g1f3" }, 36, 14 }, { "d2d4d7d5c1f4", { "c7c5", "d4c5", "e7e6" }, -13, 14 }, { "d2d4g8f6c2c4c7c5d4d5e7e6", { "b1c3", "g7g6", "e2e4" }, 77, 14 }, { "d2d4g8f6c2c4c7c5d4d5e7e6b1c3", { "d7d6", "e2e4", "g7g6" }, -87, 14 }, { "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5", { "c4d5", "d7d6", "e2e4" }, 91, 14 },
		{ "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5", { "d7d6", "g1f3", "g7g6" }, -83, 14 }, { "d2d4f7f5g2g3g8f6", { "c2c4", "e7e6", "g1f3" }, 49, 14 }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4", { "e5d4", "c3d4", "c5b4" }, -20, 14 }, { "e2e4e7e5d2d4", { "e5d4", "g1f3", "f8b4" }, -19, 14 }, { "e2e4c7c5b1c3b8c6g2g3g7g6f1g2", { "d7d6", "d2d3", "f8g7" }, 15, 14 },
		{ "e2e4c7c5d2d4", { "c5d4", "g1f3", "e7e5" }, -23, 14 }, { "e2e4d7d5e4d5d8d5b1c3d5d6", { "g1f3", "g8f6", "d2d4" }, 96, 14 }, { "d2d4g8f6g1f3g7g6c1f4f8g7", { "c2c3", "e8g8", "e2e3" }, 11, 14 }, { "d2d4g8f6c2c4e7e6g1f3", { "d7d5", "b1c3", "c7c5" }, -20, 14 }, { "d2d4d7d6", { "e2e4", "g8f6", "b1c3" }, 48, 14 },
		{ "g2g3d7d5", { "g1f3", "g8f6", "f1g2" }, 16, 14 }, { "b2b3d7d5", { "g1f3", "g8f6", "c1b2" }, 10, 14 }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3", { "f8c5", "d2d3", "c5a7" }, -23, 14 }, { "g1f3g8f6g2g3", { "d7d5", "f1g2", "c7c5" }, -25, 14 }, { "e2e4e7e5b1c3g8f6", { "g1f3", "b8c6", "d2d4" }, 25, 14 },
		{ "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3", { "g8f6", "d4b5", "f8b4" }, -58, 14 }, { "e2e4c7c5c2c3", { "e7e6", "d2d4", "d7d5" }, -40, 14 }, { "e2e4e7e6d2d4d7d5b1c3f8b4", { "e4e5", "c7c5", "a2a3" }, 63, 14 }, { "e2e4e7e6d2d4d7d5b1c3f8b4e4e5", { "c7c5", "d1g4", "e8f8" }, -74, 14 }, { "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5", { "a2a3", "b4c3", "b2c3" }, 53, 14 },
		{ "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3", { "b4c3", "b2c3", "d8c7" }, -63, 14 }, { "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6", { "g1f3", "g8e7", "b1a3" }, 36, 14 }, { "e2e4e7e6d2d4d7d5e4d5e6d5f1d3", { "g8f6", "g1f3", "f8d6" }, -17, 14 }, { "e2e4c7c6d2d4d7d5b1c3", { "d5e4", "c3e4", "g8f6" }, -22, 14 }, { "e2e4c7c6d2d4d7d5b1c3d5e4", { "c3e4", "g8f6", "e4f6" }, 26, 14 },
		{ "e2e4c7c6d2d4d7d5b1c3d5e4c3e4", { "g8f6", "e4f6", "e7f6" }, -16, 14 }, { "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5", { "e4g3", "f5g6", "g1e2" }, 30, 14 }, { "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3", { "f5g6", "g1h3", "e7e6" }, -28, 14 }, { "e2e4d7d6d2d4g8f6", { "b1c3", "e7e5", "g1f3" }, 40, 14 }, { "e2e4d7d6d2d4g8f6b1c3", { "e7e5", "g1f3", "b8c6" }, -58, 14 },
		{ "e2e4d7d6d2d4g8f6b1c3g7g6", { "c1e3", "c7c6", "f1d3" }, 73, 14 }, { "e2e4g8f6e4e5f6d5d2d4", { "d7d6", "c2c4", "d5b6" }, -65, 14 }, { "d2d4d7d5c2c4d5c4g1f3", { "a7a6", "e2e3", "g8f6" }, -26, 14 }, { "d2d4d7d5c2c4d5c4g1f3g8f6", { "e2e3", "c8e6", "b1d2" }, 41, 14 }, { "d2d4d7d5c2c4d5c4g1f3g8f6e2e3", { "a7a6", "f1c4", "e7e6" }, -52, 14 },
		{ "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6", { "f1c4", "c7c5", "e1g1" }, 31, 14 }, { "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4", { "c7c5", "e1g1", "a7a6" }, -34, 14 }, { "d2d4d7d5c1f4g8f6", { "e2e3", "e7e6", "g1f3" }, 16, 14 }, { "d2d4d7d5c1f4g8f6e2e3", { "e7e6", "g1f3", "f8d6" }, -20, 14 }, { "d2d4d7d5c1f4g8f6e2e3c7c5", { "b1c3", "a7a6", "g1f3" }, 11, 14 },
		{ "d2d4d7d5c1f4g8f6e2e3c7c5c2c3", { "b8c6", "b1d2", "c8f5" }, -10, 14 }, { "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6", { "g1f3", "d8b6", "d1c2" }, 10, 14 }, { "d2d4g8f6c2c4e7e6b1c3f8b4e2e3", { "c7c5", "g1f3", "e8g8" }, -17, 14 }, { "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8", { "c1d2", "d7d5", "a2a3" }, 18, 14 }, { "d2d4f7f5g2g3g8f6f1g2", { "e7e6", "c2c4", "f8e7" }, -48, 14 },
		{ "d2d4f7f5g2g3g8f6f1g2g7g6", { "c2c4", "f8g7", "b1c3" }, 64, 14 }, { "d2d4f7f5g2g3g8f6f1g2g7g6g1f3", { "f8g7", "c2c4", "a7a5" }, -61, 14 }, { "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7", { "c2c4", "e8g8", "e1g1" }, 57, 14 }, { "c2c4e7e5b1c3g8f6g1f3", { "b8c6", "g2g3", "d7d5" }, -5, 14 }, { "c2c4e7e5b1c3g8f6g1f3b8c6", { "e2e4", "f8b4", "d2d3" }, 6, 14 },
		{ "c2c4e7e5b1c3g8f6g1f3b8c6g2g3", { "d7d5", "c4d5", "f6d5" }, -13, 14 }, { "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5", { "c4d5", "f6d5", "f1g2" }, 22, 14 }, { "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5", { "f6d5", "f1g2", "d5f6" }, -24, 14 }, { "c2c4c7c5g1f3", { "g7g6", "b1c3", "f8g7" }, -19, 14 }, { "f2f4", { "d7d5", "e2e3", "c7c5" }, 23, 14 },
		{ "e2e4e7e5g1f3b8c6f1c4g8f6f3g5", { "d7d5", "e4d5", "c6a5" }, -22, 14 }, { "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5", { "e4d5", "c6a5", "c4b5" }, 55, 14 }, { "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5", { "c6a5", "c4b5", "c8d7" }, -26, 14 }, { "e2e4e7e5g1f3b8c6b1c3g8f6f1b5", { "f8b4", "e1g1", "e8g8" }, -15, 14 }, { "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4", { "e1g1", "e8g8", "b5c6" }, 16, 14 },
		{ "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6", { "d4c6", "b7c6", "f1d3" }, 28, 14 }, { "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6", { "b7c6", "b1c3", "f8b4" }, -19, 14 }, { "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7", { "g1f3", "e7e6", "e1g1" }, -8, 14 }, { "e2e4c7c5g1f3g7g6", { "c2c3", "d7d5", "e4d5" }, 55, 14 }, { "e2e4c7c6d2d4d7d5e4d5c6d5c2c4", { "g8f6", "b1c3", "e7e6" }, -27, 14 },
		{ "e2e4c7c6d2d4d7d5e4d5c6d5f1d3", { "b8c6", "c2c3", "g8f6" }, -36, 14 }, { "e2e4d7d5e4d5d8d5b1c3d5d6d2d4", { "g8f6", "g1f3", "g7g6" }, -83, 14 }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5", { "e6d5", "c1g5", "c7c6" }, -30, 14 }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5", { "c1g5", "c7c6", "e2e3" }, 29, 14 }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5", { "c7c6", "e2e3", "c8f5" }, -32, 14 },
		{ "d2d4d7d5c2c4e7e5", { "d4e5", "g8e7", "g1f3" }, 61, 14 }, { "d2d4d7d5c2c4e7e5d4e5", { "d5c4", "d1d8", "e8d8" }, -59, 14 }, { "d2d4d7d5c2c4e7e5d4e5d5d4", { "g1f3", "b8c6", "b1d2" }, 74, 14 }, { "d2d4g8f6g1f3g7g6c1f4f8g7e2e3", { "d7d6", "h2h3", "c7c5" }, -6, 14 }, { "d2d4c7c5", { "d4d5", "d7d6", "c2c4" }, 47, 14 },
		{ "d2d4c7c5d4d5", { "d7d6", "g1f3", "g8f6" }, -76, 14 }, { "g2g3d7d5f1g2", { "e7e5", "d2d3", "g8f6" }, 38, 14 }, { "e2e4c7c5g1f3b8c6f1b5g7g6b5c6", { "b7c6", "d2d4", "f8g7" }, -23, 14 }, { "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6", { "h2h3", "f8g7", "d2d3" }, 50, 14 }, { "c2c4c7c5b1c3", { "g7g6", "e2e3", "f8g7" }, -16, 14 },
		{ "b2b3d7d5c1b2", { "e7e6", "g1f3", "g8f6" }, 10, 14 }, { "e2e4c7c6d2d4d7d5e4e5c8f5b1c3", { "e7e6", "g1f3", "c6c5" }, -36, 14 }, { "e2e4e7e5g1f3d7d6", { "d2d4", "e5d4", "f3d4" }, 47, 14 }, { "e2e4e7e5g1f3b8c6f1b5g8f6e1g1", { "f6e4", "f1e1", "e4d6" }, -30, 14 }, { "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4", { "f1e1", "e4d6", "b5a4" }, 38, 14 },
		{ "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4d2d4", { "e4d6", "b5c6", "d7c6" }, -23, 14 }, { "e2e4e7e5f2f4", { "e5f4", "g1f3", "g7g5" }, 64, 14 }, { "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3", { "c8d7", "f1e2", "g8e7" }, -34, 14 }, { "e2e4g7g6", { "d2d4", "d7d6", "g1f3" }, 65, 14 }, { "e2e4g8f6e4e5f6d5d2d4d7d6", { "c2c4", "d5b6", "f2f4" }, 78, 14 },
		{ "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3", { "d7d5", "g1e2", "d5c4" }, -24, 14 }, { "c2c4c7c5g1f3b8c6", { "b1c3", "g7g6", "g2g3" }, 25, 14 }, { "g1f3d7d5g2g3g8f6f1g2e7e6", { "c2c4", "b8c6", "d2d4" }, 42, 14 },
	}
	local positions = { [""] = start() }
	local function build(path)
		if positions[path] then return positions[path] end
		local b = play(build(path:sub(1, -5)), { square(path:sub(-4, -3)), square(path:sub(-2)) }) positions[path] = b
		return b
	end
	for _, row in ipairs(records) do local b = build(row[1]) index[key(b)] = { position = b, options = { { row[2], row[3], row[4] } }, engine = "17.1" } end
	local fresh = {
		{ "e2e4", { { "c7c5", "g1f3" }, -29, 18, 31 }, { { "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5a4" }, -31, 18, 28 }, { { "c7c6", "d2d4", "d7d5", "e4e5", "c6c5", "d4c5" }, -42, 18, 28 }, }, { "", { { "e2e4", "c7c5" }, 31, 19, 30 } }, { "d2d4", { { "g8f6", "c2c4", "e7e6", "b1c3", "f8b4", "g1f3" }, -23, 18, 30 }, { { "d7d5", "c2c4" }, -26, 18, 25 }, { { "e7e6", "e2e4", "d7d5", "b1c3", "g8f6", "c1g5" }, -38, 17, 27 }, },
		{ "c2c4", { { "e7e5", "g2g3", "g8f6", "f1g2", "d7d5", "c4d5" }, -16, 18, 30 }, { { "e7e6", "d2d4", "g8f6", "g1f3", "d7d5", "b1c3" }, -23, 18, 24 }, { { "g8f6", "g1f3" }, -28, 18, 26 }, }, { "g1f3", { { "e7e6", "d2d4", "g8f6", "c2c4", "d7d5", "g2g3" }, -27, 18, 28 }, { { "d7d5", "d2d4", "e7e6", "c2c4", "g8f6", "g2g3" }, -27, 18, 26 }, { { "g8f6" }, -31, 18, 23 }, }, { "b2b3", { { "e7e5", "c1b2" }, 16, 19, 27 }, { { "c7c5", "c1b2", "g8f6", "c2c4", "b8c6", "g1f3" }, 4, 18, 29 }, { { "g8f6", "c1b2", "c7c5", "c2c4", "b8c6", "g1f3" }, 2, 18, 26 }, },
		{ "g2g3", { { "e7e5", "c2c4" }, -19, 19, 28 }, { { "d7d5", "g1f3", "g7g6", "f1g2", "f8g7", "d2d4" }, -19, 18, 26 }, { { "g7g6", "f1g2", "f8g7", "d2d4", "d7d5", "g1f3" }, -19, 18, 22 }, }, { "f2f4", { { "g8f6", "g1f3", "c7c5", "c2c4", "e7e6", "g2g3" }, 23, 18, 22 }, { { "d7d5", "g1f3", "g7g6", "d2d4", "f8g7", "c2c4" }, 23, 18, 27 }, }, { "b1c3", { { "d7d5", "d2d4", "g8f6", "c1f4", "a7a6", "e2e3" }, 2, 19, 25 } },
		{ "c2c3", { { "g8f6", "d2d4" }, -7, 17, 25 } }, { "b2b4", { { "e7e5", "a2a3" }, 33, 17, 28 } }, { "g1h3", { { "e7e5", "d2d4" }, 62, 17, 27 } },
		{ "b1a3", { { "e7e5", "c2c4" }, 69, 17, 28 } }, { "h2h3", { { "e7e5", "e2e4", "g8f6", "b1c3", "f8b4", "a2a3" }, 9, 19, 30 } }, { "f2f3", { { "e7e5", "e2e3" }, 68, 16, 31 } },
		{ "e2e3", { { "d7d5", "d2d4", "e7e6", "g1f3", "g8f6", "f1e2" }, -10, 19, 22 } }, { "d2d3", { { "g8f6", "e2e4" }, 2, 17, 24 } }, { "a2a3", { { "e7e5", "c2c4", "g8f6", "b1c3", "c7c6", "e2e4" }, 4, 19, 29 } },
		{ "h2h4", { { "e7e5", "c2c4" }, 42, 17, 32 } }, { "g2g4", { { "d7d5", "h2h3", "e7e5", "d2d4", "e5d4", "d1d4" }, 129, 17, 25 } }, { "a2a4", { { "e7e5", "e2e4" }, 9, 18, 29 } },
		{ "e2e4e7e5", { { "g1f3", "b8c6" }, 37, 18, 24 } }, { "e2e4e7e5g1f3b8c6", { { "f1b5", "g8f6" }, 29, 18, 25 } }, { "e2e4c7c5", { { "g1f3", "b8c6" }, 33, 17, 26 } },
		{ "d2d4g8f6", { { "c2c4", "e7e6" }, 28, 18, 28 } }, { "d2d4d7d5", { { "c2c4", "e7e6" }, 20, 18, 28 } }, { "e2e4e7e5g1f3", { { "b8c6", "f1b5", "g8f6", "e1g1", "f6e4", "f1e1" }, -22, 18, 30 } },
		{ "e2e4e7e6", { { "d2d4", "d7d5" }, 46, 18, 30 } }, { "e2e4c7c6", { { "d2d4", "d7d5", "e4e5", "c8f5", "c2c4", "e7e6" }, 29, 16, 25 } }, { "e2e4c7c5g1f3d7d6", { { "d2d4", "g8f6" }, 45, 16, 27 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6", { { "b5a4", "g8f6" }, 33, 17, 29 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5", { { "e1g1", "g8f6" }, 7, 16, 21 } }, { "d2d4d7d5c2c4e7e6", { { "b1c3", "g8f6" }, 27, 18, 21 } },
		{ "d2d4g8f6c2c4g7g6", { { "g1f3", "f8g7" }, 31, 18, 27 } }, { "d2d4g8f6c2c4e7e6", { { "g1f3", "d7d5" }, 21, 17, 28 } }, { "c2c4e7e5", { { "g2g3", "g8f6", "f1g2", "d7d5", "c4d5", "f6d5" }, 9, 20, 30 } },
		{ "g1f3d7d5", { { "d2d4", "g8f6", "c2c4", "e7e6", "g2g3", "d5c4" }, 18, 19, 28 } }, { "d2d4d7d5c1f4g8f6", { { "e2e3", "c7c5" }, 7, 18, 24 } }, { "e2e4c7c5g1f3", { { "b8c6", "f1b5", "g7g6", "b5c6", "b7c6", "e1g1" }, -34, 17, 27 } },
		{ "d2d4g8f6c2c4", { { "e7e6", "g2g3" }, -20, 18, 22 } }, { "d2d4d7d5c2c4", { { "d5c4", "g1f3" }, -18, 19, 29 } }, { "e2e4e7e5g1f3b8c6f1c4", { { "g8f6", "d2d3" }, -23, 19, 22 } },
		{ "e2e4e7e5g1f3b8c6f1b5", { { "a7a6", "b5a4" }, -32, 18, 31 } }, { "e2e4e7e6d2d4", { { "d7d5", "b1c3", "g8f6", "e4e5", "f6d7", "f2f4" }, -43, 19, 31 } }, { "e2e4c7c6d2d4", { { "d7d5", "e4e5" }, -31, 16, 30 } },
		{ "e2e4e7e6d2d4d7d5", { { "b1c3", "g8f6" }, 36, 19, 28 } }, { "e2e4c7c6d2d4d7d5", { { "e4e5", "c8f5" }, 31, 15, 31 } }, { "e2e4c7c5g1f3d7d6d2d4", { { "c5d4", "f3d4", "g8f6", "b1c3", "a7a6", "f2f3" }, -44, 18, 28 } },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4", { { "f3d4", "g8f6" }, 26, 16, 31 } }, { "e2e4d7d5", { { "e4d5", "d8d5" }, 74, 18, 28 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4", { { "g8f6", "e1g1" }, -39, 18, 31 } },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4f3d4", { { "g8f6", "b1c3" }, -33, 18, 32 } }, { "e2e4d7d5e4d5", { { "g8f6", "d2d4", "f6d5", "g1f3", "c8f5", "f1d3" }, -59, 19, 40 } }, { "e2e4c7c5b1c3", { { "b8c6", "g1e2" }, -26, 18, 24 } },
		{ "e2e4c7c5g1f3b8c6", { { "f1b5", "g7g6" }, 32, 17, 29 } }, { "d2d4d7d5c2c4e7e6b1c3", { { "g8f6", "c1g5" }, -18, 18, 25 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6", { { "e1g1", "f6e4" }, 31, 17, 33 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c2c3", { { "g8f6", "d2d3", "a7a5", "e1g1", "d7d6", "f1e1" }, -20, 18, 22 } }, { "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6", { { "b1c3", "a7a6" }, 33, 17, 28 } }, { "c2c4e7e5b1c3", { { "g8f6", "g1f3" }, -2, 18, 29 } },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3", { { "a7a6", "f2f3" }, -41, 17, 24 } }, { "e2e4d7d5e4d5d8d5", { { "b1c3", "d5d8" }, 75, 16, 22 } }, { "d2d4g8f6c2c4g7g6b1c3", { { "d7d5", "g1f3" }, -24, 17, 24 } },
		{ "g1f3d7d5g2g3", { { "g7g6", "d2d4" }, -11, 19, 30 } }, { "d2d4g8f6g1f3", { { "d7d5", "c2c4", "d5c4", "e2e3", "e7e6", "f1c4" }, -21, 21, 31 } }, { "e2e4e7e5g1f3b8c6f1c4g8f6", { { "d2d3", "f8c5" }, 21, 22, 26 } },
		{ "e2e4d7d5e4d5d8d5b1c3", { { "d5d8", "d2d4", "g8f6", "g1f3", "g7g6", "f1e2" }, -70, 18, 26 } }, { "d2d4d7d5c1f4", { { "e7e6", "g1f3", "g8f6", "e2e3", "c7c5", "f1e2" }, -9, 18, 20 } }, { "d2d4d7d5g1f3", { { "g8f6", "c2c4" }, -25, 21, 30 } },
		{ "d2d4d7d5c2c4e7e6b1c3g8f6", { { "c4d5", "e6d5" }, 20, 19, 27 } }, { "e2e4e7e5b1c3", { { "b8c6", "g1f3" }, -15, 18, 27 } }, { "e2e4e7e5c2c4", { { "f8c5", "g1f3" }, 28, 17, 30 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6", { { "d2d3", "a7a6" }, 16, 17, 25 } }, { "e2e4e7e5g1f3b8c6d2d4", { { "e5d4", "f1c4" }, -14, 17, 39 } }, { "d2d4g8f6c2c4e7e6b1c3", { { "f8b4", "a2a3" }, -11, 17, 27 } },
		{ "e2e4e7e5f1c4", { { "g8f6", "d2d3" }, 1, 17, 28 } }, { "e2e4e7e5g1f3b8c6b1c3", { { "g8f6", "d2d4" }, -3, 18, 29 } }, { "e2e4e7e5g1f3g8f6", { { "f3e5", "d7d6" }, 40, 18, 36 } },
		{ "e2e4c7c5g1f3e7e6", { { "d2d4", "c5d4" }, 35, 18, 32 } }, { "d2d4d7d5c2c4c7c6", { { "g1f3", "g8f6" }, 31, 17, 25 } }, { "e2e4e7e5d2d4", { { "e5d4", "g1f3" }, 0, 17, 33 } },
		{ "e2e4c7c5d2d4", { { "c5d4", "g1f3" }, -10, 18, 28 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1", { { "a7a6", "a2a4", "e8g8", "f1e1", "c5a7", "h2h3" }, -18, 18, 25 } }, { "e2e4c7c5g1f3b8c6d2d4", { { "c5d4", "f3d4" }, -28, 18, 38 } },
		{ "e2e4c7c5g1f3e7e6d2d4", { { "c5d4", "f3d4" }, -37, 17, 34 } }, { "e2e4c7c5c2c3", { { "g8f6", "e4e5", "f6d5", "d2d4", "c5d4", "c3d4" }, -16, 19, 27 } }, { "e2e4d7d6d2d4", { { "g8f6", "b1c3" }, -39, 17, 26 } },
		{ "d2d4g8f6c2c4g7g6b1c3f8g7", { { "e2e4", "d7d6" }, 58, 17, 30 } }, { "d2d4g8f6c2c4c7c5", { { "d4d5", "b7b5" }, 50, 17, 27 } }, { "d2d4f7f5", { { "c1g5", "g7g6", "b1c3", "f8g7", "g1f3", "d7d5" }, 58, 17, 27 } },
		{ "c2c4e7e5b1c3g8f6", { { "g1f3", "b8c6" }, 4, 17, 28 } }, { "e2e4c7c6d2d4d7d5e4d5", { { "c6d5", "c2c4" }, -14, 19, 21 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1", { { "f6e4", "d2d4", "b7b5", "a4b3", "d7d5", "d4e5" }, -23, 18, 30 } },
		{ "e2e4e7e5f2f4", { { "e5f4", "g1f3" }, 48, 17, 32 } }, { "e2e4c7c5g1f3b8c6d2d4c5d4", { { "f3d4", "e7e6" }, 34, 17, 32 } }, { "e2e4c7c5g1f3e7e6d2d4c5d4", { { "f3d4", "g8f6", "b1c3", "b8c6", "d4c6", "b7c6" }, 37, 18, 27 } },
		{ "e2e4e7e6d2d4d7d5b1c3", { { "g8f6", "e4e5" }, -36, 17, 27 } }, { "e2e4d7d6", { { "d2d4", "g8f6", "b1c3", "e7e5", "g1f3", "b8d7" }, 58, 19, 27 } }, { "d2d4d7d5c1f4g8f6e2e3", { { "c7c5", "d4c5" }, -7, 16, 23 } },
		{ "d2d4f7f5g2g3", { { "e7e6", "c2c4" }, -49, 18, 25 } }, { "c2c4c7c5", { { "g1f3", "g8f6" }, 25, 18, 22 } }, { "g1f3d7d5g2g3g8f6", { { "f1g2", "g7g6", "d2d4", "f8g7", "c2c4", "c7c6" }, 14, 17, 26 } },
		{ "e2e4e7e5d1h5", { { "d7d6", "f1c4" }, 35, 18, 26 } }, { "e2e4c7c6d2d4d7d5e4d5c6d5", { { "c2c4", "g8f6", "b1c3", "g7g6", "c4d5", "f8g7" }, 22, 18, 34 } }, { "e2e4e7e5g1f3g8f6f3e5", { { "d7d6", "e5f3" }, -42, 17, 26 } },
		{ "e2e4c7c5g1f3b8c6d2d4c5d4f3d4", { { "g7g6", "c1e3", "g8f6", "b1c3", "f8g7", "d4b3" }, -22, 17, 28 } }, { "e2e4c7c5g1f3e7e6d2d4c5d4f3d4", { { "a7a6", "c2c4", "g8f6", "b1c3", "f8b4", "f1d3" }, -44, 16, 26 } }, { "e2e4e7e6d2d4d7d5e4e5", { { "c7c5", "c2c3" }, -24, 19, 26 } },
		{ "e2e4c7c6d2d4d7d5e4e5", { { "c8f5", "g1f3" }, -30, 17, 26 } }, { "e2e4d7d5e4d5d8d5b1c3d5a5", { { "d2d4", "c8f5" }, 77, 18, 32 } }, { "e2e4g8f6", { { "e4e5", "f6d5" }, 78, 18, 29 } },
		{ "d2d4d7d5c2c4d5c4", { { "e2e4", "e7e5" }, 26, 18, 28 } }, { "d2d4g8f6c2c4e7e6b1c3f8b4", { { "e2e3", "e8g8" }, 20, 16, 21 } }, { "d2d4g8f6c2c4c7c5d4d5", { { "b7b5", "c4b5", "a7a6", "e2e3", "e7e6", "d5e6" }, -50, 18, 28 } },
		{ "g1f3d7d5g2g3g8f6f1g2", { { "g7g6", "c2c4", "c7c6", "e1g1", "d5c4", "d1c2" }, -20, 20, 23 } }, { "e2e4e7e5d1f3", { { "g8f6", "f1c4", "c7c6", "b1c3", "b7b5", "c4b3" }, 38, 18, 30 } }, { "e2e4c7c5b1c3b8c6", { { "g1f3", "e7e5" }, 24, 19, 18 } },
		{ "d2d4g8f6c1g5", { { "d7d5", "g1f3" }, 2, 17, 23 } }, { "g1f3d7d5c2c4", { { "d5d4", "b2b4" }, 3, 17, 24 } }, { "d2d4g8f6c1f4", { { "e7e6", "e2e3" }, -15, 18, 26 } },
		{ "e2e4e7e5g1f3b8c6f1c4g8f6d2d3", { { "f8c5", "b1c3", "h7h6", "a2a3", "a7a6", "c1e3" }, -11, 18, 24 } }, { "e2e4e7e5g1f3b8c6d2d4e5d4", { { "f3d4", "g8f6" }, 8, 18, 22 } }, { "e2e4e7e5g1f3b8c6f1b5g8f6", { { "e1g1", "f6e4" }, 22, 18, 31 } },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6", { { "c1e3", "f6g4" }, 20, 15, 32 } }, { "e2e4e7e6d2d4d7d5e4e5c7c5", { { "c2c3", "b8c6" }, 28, 17, 28 } }, { "e2e4d7d6d2d4g8f6", { { "b1c3", "e7e5" }, 50, 18, 28 } },
		{ "d2d4d7d5c2c4c7c6g1f3", { { "g8f6", "e2e3" }, -25, 17, 23 } }, { "d2d4g8f6c2c4g7g6b1c3f8g7e2e4", { { "d7d6", "f1e2" }, -53, 18, 22 } }, { "d2d4f7f5g2g3g8f6", { { "f1g2", "d7d5", "g1h3", "e7e6", "e1g1", "f8d6" }, 52, 19, 31 } },
		{ "c2c4e7e5b1c3g8f6g1f3", { { "b8c6", "e2e3" }, -7, 18, 26 } }, { "e2e4c7c5g1f3b8c6f1b5", { { "g7g6", "e1g1", "f8g7", "b5c6", "b7c6", "f1e1" }, -30, 15, 28 } }, { "e2e4c7c5b1c3b8c6g2g3", { { "g7g6", "g1e2", "f8g7", "d2d3", "g8f6", "f1g2" }, 0, 17, 26 } },
		{ "d2d4g8f6g1f3g7g6", { { "c2c4", "f8g7" }, 39, 17, 31 } }, { "d2d4g8f6c2c4e7e6g1f3", { { "d7d5", "g2g3" }, -23, 15, 25 } }, { "e2e4e7e5f1b5", { { "c7c6", "b5e2" }, 29, 15, 28 } },
		{ "e2e4e7e6g1f3", { { "d7d5", "e4d5" }, -13, 17, 23 } }, { "e2e4e7e6b1c3", { { "d7d5", "d2d4" }, -33, 17, 27 } }, { "e2e4e7e6e4e5", { { "c7c5", "g1f3" }, 23, 17, 23 } },
		{ "e2e4c7c6e4e5", { { "d7d6", "e5d6" }, 3, 16, 26 } }, { "e2e4c7c6b1c3", { { "d7d5", "d2d4" }, -22, 17, 23 } }, { "e2e4c7c5f1b5", { { "a7a6", "b5e2", "b8c6", "g1f3", "g8f6", "e4e5" }, 14, 16, 25 } },
		{ "e2e4c7c5g2g3", { { "g7g6", "f1g2" }, 12, 15, 22 } }, { "e2e4c7c5f2f4", { { "e7e6", "g1f3" }, -4, 13, 23 } }, { "c2c4e7e5g2g3", { { "g8f6", "f1g2" }, -13, 16, 27 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3", { { "d7d6", "b2b4" }, -19, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6", { { "e1g1", "a7a6" }, 17, 16, 22 } }, { "e2e4e7e5g1f3g8f6f3e5d7d6", { { "e5f3", "f6e4", "d2d4", "d6d5", "f1d3", "f8d6" }, 43, 17, 22 } },
		{ "e2e4c7c6d2d4d7d5e4e5c8f5", { { "h2h4", "h7h5" }, 26, 14, 22 } }, { "e2e4c7c6d2d4d7d5b1c3", { { "d5e4", "c3e4" }, -18, 17, 24 } }, { "e2e4d7d5e4d5d8d5b1c3d5a5d2d4", { { "c8f5", "g1f3" }, -70, 14, 26 } },
		{ "e2e4d7d6d2d4g8f6b1c3", { { "e7e5", "g1f3" }, -59, 15, 27 } }, { "e2e4g8f6e4e5", { { "f6d5", "g1f3", "d7d6", "c2c4", "d5b6", "e5d6" }, -54, 17, 21 } }, { "d2d4d7d5c2c4d5c4g1f3", { { "a7a6", "e2e3" }, -33, 16, 25 } },
		{ "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6", { { "g1f3", "e8g8" }, 45, 14, 23 } }, { "d2d4g8f6c2c4c7c5d4d5e7e6", { { "b1c3", "g7g6" }, 78, 16, 29 } }, { "c2c4e7e5b1c3g8f6g1f3b8c6", { { "g2g3", "f8b4" }, 9, 16, 26 } },
		{ "g1f3g8f6", { { "c2c4", "c7c5" }, 16, 15, 25 } }, { "e2e4e7e5g1f3b8c6b1c3g8f6", { { "f1b5", "f8d6" }, 11, 15, 20 } }, { "e2e4c7c5g1f3b8c6f1b5g7g6", { { "e1g1", "f8g7" }, 34, 16, 26 } },
		{ "e2e4c7c5b1c3b8c6g2g3g7g6", { { "g1e2", "f8g7" }, -5, 16, 24 } }, { "d2d4g8f6g1f3g7g6c1f4", { { "f8g7", "b1c3", "d7d5", "e2e3", "e8g8", "c3b5" }, -2, 15, 22 } }, { "e2e4e7e5g1h3", { { "d7d5", "d2d3" }, 94, 15, 30 } },
		{ "e2e4e7e5g1e2", { { "g8f6", "b1c3", "d7d5", "e4d5", "f6d5", "g2g3" }, 24, 17, 21 } }, { "e2e4e7e5f1a6", { { "b8a6", "g1f3", "d7d6", "e1g1", "g8e7", "d2d4" }, 766, 15, 16 } }, { "e2e4e7e5f1d3", { { "g8f6", "b1c3" }, 19, 16, 22 } },
		{ "e2e4e7e5f1e2", { { "g8f6", "g1f3" }, 9, 16, 27 } }, { "e2e4e7e5e1e2", { { "g8f6", "b1c3", "f8c5", "e2e1", "d7d5", "e4d5" }, 145, 17, 24 } }, { "e2e4e7e5d1g4", { { "g8f6", "g4e2" }, 96, 15, 23 } },
		{ "e2e4e7e5d1e2", { { "b8c6", "g1f3" }, 37, 15, 23 } }, { "e2e4e7e5b1a3", { { "g8f6", "a3c4" }, 87, 15, 26 } }, { "e2e4e7e5h2h3", { { "g8f6", "b1c3" }, 17, 15, 24 } },
		{ "e2e4e7e5g2g3", { { "d7d5", "e4d5" }, 64, 17, 31 } }, { "e2e4e7e5f2f3", { { "g8f6", "d2d4" }, 79, 14, 23 } }, { "e2e4e7e5d2d3", { { "g8f6", "g1f3", "b8c6", "g2g3", "f8c5", "f1g2" }, 12, 16, 21 } },
		{ "e2e4e7e5c2c3", { { "g8f6", "d2d4" }, 26, 15, 19 } }, { "e2e4e7e5b2b3", { { "g8f6", "b1c3" }, 68, 14, 26 } }, { "e2e4e7e5a2a3", { { "g8f6", "b1c3" }, 7, 15, 19 } },
		{ "e2e4e7e5h2h4", { { "g8f6", "b1c3", "f8c5", "g1f3", "d7d6", "c3a4" }, 46, 16, 27 } }, { "e2e4e7e5g2g4", { { "d7d5", "d2d3", "d5e4", "b1c3", "e4d3", "f1d3" }, 167, 16, 26 } }, { "e2e4e7e5b2b4", { { "f8b4", "g1f3" }, 157, 15, 31 } },
		{ "e2e4e7e5a2a4", { { "g8f6", "b1c3" }, 13, 16, 19 } }, { "e2e4c7c5g1h3", { { "b8c6", "d2d3" }, 37, 15, 17 } }, { "e2e4c7c5g1e2", { { "g8f6", "b1c3" }, -22, 15, 29 } },
		{ "e2e4c7c5f1a6", { { "b8a6", "g1f3", "g7g6", "e1g1", "d7d6", "c2c3" }, 771, 16, 20 } }, { "e2e4c7c5f1c4", { { "e7e6", "g1f3" }, -5, 14, 18 } }, { "e2e4c7c5f1d3", { { "g7g6", "g1f3" }, 7, 15, 23 } },
		{ "e2e4c7c5f1e2", { { "b8c6", "g1f3", "g8f6", "b1c3", "d7d6", "h2h3" }, -10, 16, 21 } }, { "e2e4c7c5e1e2", { { "g8f6", "b1c3", "b8c6", "e2e1", "e7e6", "f1b5" }, 77, 15, 22 } }, { "e2e4c7c5d1h5", { { "d7d6", "f1c4", "g7g6", "h5e2", "a7a6", "a2a4" }, 23, 16, 17 } },
		{ "e2e4c7c5d1g4", { { "g8f6", "g4e2" }, 82, 15, 23 } }, { "e2e4c7c5d1f3", { { "b8c6", "c2c3", "a7a6", "f3e2", "g8f6", "g1f3" }, 54, 15, 26 } }, { "e2e4c7c5d1e2", { { "b8c6", "d2d3", "g7g6", "g2g3", "f8g7", "f1g2" }, 26, 14, 27 } },
		{ "e2e4c7c5b1a3", { { "d7d6", "g2g3" }, 4, 14, 21 } }, { "e2e4c7c5e4e5", { { "b8c6", "g1f3" }, 27, 15, 15 } }, { "e2e4c7c5h2h3", { { "g7g6", "f1c4", "d7d6", "f2f4", "e7e6", "g1f3" }, -13, 15, 25 } },
		{ "e2e4c7c5f2f3", { { "e7e6", "f3f4" }, 33, 15, 20 } }, { "e2e4c7c5d2d3", { { "b8c6", "g2g3", "g7g6", "f1g2", "f8g7", "g1e2" }, -4, 15, 20 } }, { "e2e4c7c5b2b3", { { "b8c6", "f1b5" }, 11, 14, 24 } },
		{ "e2e4c7c5a2a3", { { "g7g6", "g1f3" }, 11, 16, 23 } }, { "e2e4c7c5h2h4", { { "b8c6", "g1f3" }, 22, 15, 23 } }, { "e2e4c7c5g2g4", { { "d7d5", "d2d3" }, 94, 16, 17 } },
		{ "e2e4c7c5c2c4", { { "d7d6", "g1f3" }, 4, 15, 24 } }, { "e2e4c7c5b2b4", { { "c5b4", "a2a3" }, 45, 15, 18 } }, { "e2e4c7c5a2a4", { { "b8c6", "f1b5", "g8f6", "d2d3", "g7g6", "b5c6" }, -4, 16, 20 } },
		{ "d2d4d7d5g1h3", { { "c7c5", "e2e4" }, 60, 15, 21 } }, { "d2d4d7d5e1d2", { { "g8f6", "c2c3", "c7c5", "d2e1", "b8c6", "g1f3" }, 82, 15, 25 } }, { "d2d4d7d5d1d3", { { "c7c5", "e2e3" }, 48, 14, 23 } },
		{ "d2d4d7d5d1d2", { { "g8f6", "g1f3" }, 37, 14, 23 } }, { "d2d4d7d5c1h6", { { "g8h6", "d1d2", "e7e6", "g1f3", "c7c6", "b1c3" }, 809, 17, 21 } }, { "d2d4d7d5c1g5", { { "b8c6", "g1f3" }, 9, 15, 19 } },
		{ "d2d4d7d5c1e3", { { "c7c5", "c2c3" }, 27, 15, 24 } }, { "d2d4d7d5c1d2", { { "c7c5", "e2e3", "e7e6", "g1f3", "g8f6", "c2c4" }, 13, 18, 25 } }, { "d2d4d7d5b1c3", { { "g8f6", "c1f4" }, 3, 16, 22 } },
		{ "d2d4d7d5b1a3", { { "e7e6", "e2e3" }, 34, 15, 20 } }, { "d2d4d7d5b1d2", { { "g8f6", "g1f3" }, 1, 16, 23 } }, { "d2d4d7d5h2h3", { { "c7c5", "e2e3", "g8f6", "g1f3", "b8c6", "a2a3" }, 2, 16, 22 } },
		{ "d2d4d7d5g2g3", { { "c7c5", "g1f3", "g8f6", "f1g2", "c5d4", "e1g1" }, 3, 16, 20 } }, { "d2d4d7d5f2f3", { { "e7e6", "b1c3" }, 53, 14, 25 } }, { "d2d4d7d5e2e3", { { "e7e6", "c2c4", "g8f6", "g1f3", "f8e7", "b1c3" }, -7, 17, 22 } },
		{ "d2d4d7d5c2c3", { { "e7e6", "c1f4" }, -10, 17, 19 } }, { "d2d4d7d5b2b3", { { "c7c5", "e2e3", "c5d4", "e3d4", "b8c6", "g1f3" }, 20, 17, 23 } }, { "d2d4d7d5a2a3", { { "c7c6", "e2e3", "c8f5", "c2c4", "e7e6", "f1d3" }, 6, 15, 22 } },
		{ "d2d4d7d5h2h4", { { "c7c5", "c2c3" }, 42, 16, 24 } }, { "d2d4d7d5g2g4", { { "c8g4", "c2c4" }, 193, 15, 25 } }, { "d2d4d7d5f2f4", { { "g8f6", "g1f3" }, 42, 14, 23 } },
		{ "d2d4d7d5e2e4", { { "d5e4", "b1c3" }, 61, 17, 27 } }, { "d2d4d7d5b2b4", { { "e7e5", "d4e5" }, 77, 17, 27 } }, { "d2d4d7d5a2a4", { { "c8f5", "c1f4", "c7c5", "g1f3", "e7e6", "e2e3" }, 6, 15, 24 } },
		{ "d2d4g8f6g1h3", { { "d7d5", "h3g5" }, 54, 16, 23 } }, { "d2d4g8f6e1d2", { { "c7c5", "e2e3" }, 93, 16, 30 } }, { "d2d4g8f6d1d3", { { "d7d5", "e2e3" }, 31, 13, 28 } },
		{ "d2d4g8f6d1d2", { { "d7d5", "e2e3", "c7c5", "g1f3", "b8c6", "c2c4" }, 35, 17, 24 } }, { "d2d4g8f6c1h6", { { "g7h6", "b1c3", "d7d5", "f2f3", "c7c5", "d4c5" }, 755, 15, 21 } }, { "d2d4g8f6c1e3", { { "e7e6", "g1f3" }, 8, 13, 27 } },
		{ "d2d4g8f6c1d2", { { "c7c5", "d4c5" }, 25, 15, 22 } }, { "d2d4g8f6b1c3", { { "d7d5", "g1f3", "e7e6", "c1g5", "f8b4", "e2e3" }, 6, 15, 19 } }, { "d2d4g8f6b1a3", { { "e7e6", "g1f3" }, 29, 17, 21 } },
		{ "d2d4g8f6b1d2", { { "c7c5", "e2e3" }, 1, 16, 28 } }, { "d2d4g8f6d4d5", { { "e7e6", "d5e6" }, 25, 14, 24 } }, { "d2d4g8f6h2h3", { { "d7d5", "g1f3", "e7e6", "e2e3", "f8d6", "c2c4" }, 4, 17, 21 } },
		{ "d2d4g8f6g2g3", { { "d7d5", "g1f3" }, -13, 16, 22 } }, { "d2d4g8f6f2f3", { { "d7d5", "b1c3" }, 53, 16, 23 } }, { "d2d4g8f6e2e3", { { "e7e6", "g1f3" }, -8, 18, 27 } },
		{ "d2d4g8f6c2c3", { { "d7d5", "g1f3", "e7e6", "c1f4", "f8d6", "e2e3" }, -10, 15, 23 } }, { "d2d4g8f6b2b3", { { "d7d5", "c1a3" }, 10, 16, 22 } }, { "d2d4g8f6a2a3", { { "d7d5", "g1f3", "e7e6", "c1f4", "c7c5", "e2e3" }, 1, 15, 23 } },
		{ "d2d4g8f6h2h4", { { "d7d5", "c2c3" }, 43, 14, 21 } }, { "d2d4g8f6g2g4", { { "f6g4", "e2e4" }, 68, 15, 24 } }, { "d2d4g8f6f2f4", { { "d7d5", "g1f3" }, 47, 17, 25 } },
		{ "d2d4g8f6e2e4", { { "f6e4", "g1f3" }, 64, 17, 22 } }, { "d2d4g8f6b2b4", { { "d7d5", "e2e3" }, 29, 15, 18 } }, { "d2d4g8f6a2a4", { { "e7e6", "g1f3", "c7c5", "e2e3", "d7d5", "b2b3" }, 11, 18, 24 } },
		{ "c2c4e7e5g1h3", { { "g8f6", "b1c3" }, 76, 15, 21 } }, { "c2c4e7e5g1f3", { { "e5e4", "f3d4" }, 4, 15, 26 } }, { "c2c4e7e5d1a4", { { "g8f6", "b1c3" }, 13, 16, 27 } },
		{ "c2c4e7e5d1b3", { { "g8f6", "b1c3" }, 23, 17, 19 } }, { "c2c4e7e5d1c2", { { "g8f6", "b1c3" }, 8, 15, 24 } }, { "c2c4e7e5b1a3", { { "g8f6", "d2d3", "b8c6", "g1f3", "f8b4", "c1d2" }, 63, 14, 19 } },
		{ "c2c4e7e5c4c5", { { "f8c5", "b1c3", "b8c6", "g1f3", "c5b6", "e2e3" }, 231, 16, 24 } }, { "c2c4e7e5h2h3", { { "g8f6", "d2d3" }, 19, 15, 19 } }, { "c2c4e7e5f2f3", { { "d8h4", "g2g3" }, 121, 16, 22 } },
		{ "c2c4e7e5e2e3", { { "g8f6", "b1c3" }, -6, 15, 24 } }, { "c2c4e7e5d2d3", { { "g8f6", "g1f3" }, -5, 14, 29 } }, { "c2c4e7e5b2b3", { { "g8f6", "c1b2" }, 18, 15, 19 } },
		{ "c2c4e7e5a2a3", { { "g8f6", "b1c3" }, 8, 16, 23 } }, { "c2c4e7e5h2h4", { { "g8f6", "d2d3" }, 32, 16, 17 } }, { "c2c4e7e5g2g4", { { "d7d5", "c4d5" }, 106, 15, 27 } },
		{ "c2c4e7e5f2f4", { { "e5f4", "g1f3" }, 99, 16, 27 } }, { "c2c4e7e5d2d4", { { "e5d4", "d1d4" }, 12, 15, 29 } }, { "c2c4e7e5b2b4", { { "f8b4", "c1b2", "d7d6", "g1f3", "g8f6", "e2e3" }, 136, 17, 28 } },
		{ "c2c4e7e5a2a4", { { "g8f6", "g1f3" }, 87, 16, 24 } }, { "g1f3d7d5f3g5", { { "e7e5", "d2d3" }, 108, 16, 25 } }, { "g1f3d7d5f3e5", { { "f7f6", "e5f3", "e7e5", "d2d4", "e5e4", "f3d2" }, 52, 16, 29 } },
		{ "g1f3d7d5f3h4", { { "e7e5", "g2g3" }, 116, 15, 29 } }, { "g1f3d7d5f3d4", { { "e7e5", "d4b3" }, 107, 15, 21 } }, { "g1f3d7d5f3g1", { { "e7e5", "c2c3" }, 100, 15, 22 } },
		{ "g1f3d7d5h1g1", { { "c7c5", "e2e3" }, 68, 16, 27 } }, { "g1f3d7d5b1c3", { { "d5d4", "c3e4", "e7e5", "e2e3", "g8f6", "d2d3" }, 20, 14, 24 } }, { "g1f3d7d5b1a3", { { "c7c5", "e2e3" }, 25, 15, 21 } },
		{ "g1f3d7d5h2h3", { { "g8f6", "d2d4" }, -1, 17, 22 } }, { "g1f3d7d5e2e3", { { "g8f6", "d2d4", "e7e6", "b2b3", "f8e7", "f1e2" }, -13, 16, 25 } }, { "g1f3d7d5d2d3", { { "g8f6", "g2g3" }, 12, 14, 23 } },
		{ "g1f3d7d5c2c3", { { "c7c5", "d2d4" }, -5, 14, 24 } }, { "g1f3d7d5b2b3", { { "c8g4", "e2e3" }, 0, 16, 20 } }, { "g1f3d7d5a2a3", { { "c7c5", "c2c3" }, 13, 15, 19 } },
		{ "g1f3d7d5h2h4", { { "c7c5", "e2e3" }, 42, 16, 23 } }, { "g1f3d7d5g2g4", { { "c8g4", "f1g2" }, 192, 16, 26 } }, { "g1f3d7d5e2e4", { { "d5e4", "f3g5" }, 101, 15, 21 } },
		{ "g1f3d7d5b2b4", { { "g8f6", "c1b2", "e7e5", "f3e5", "f8b4", "e2e3" }, 17, 15, 23 } }, { "g1f3d7d5a2a4", { { "c7c5", "e2e3", "b8c6", "d2d4", "c8g4", "f1e2" }, 20, 17, 26 } }, { "e2e4e7e6g1h3", { { "d7d5", "e4d5" }, 32, 16, 23 } },
		{ "e2e4e7e6g1e2", { { "d7d5", "e4d5" }, 9, 15, 26 } }, { "e2e4e7e6f1a6", { { "b8a6", "g1f3", "d7d5", "e4d5", "e6d5", "e1g1" }, 780, 18, 23 } }, { "e2e4e7e6f1b5", { { "a7a6", "b5e2" }, 16, 17, 22 } },
		{ "e2e4e7e6f1c4", { { "d7d5", "e4d5", "e6d5", "c4e2", "g8f6", "d2d4" }, 27, 19, 29 } }, { "e2e4e7e6f1d3", { { "d7d5", "e4d5" }, 11, 15, 19 } }, { "e2e4e7e6f1e2", { { "d7d5", "e4d5" }, -11, 18, 23 } },
		{ "e2e4e7e6e1e2", { { "d7d5", "d2d3", "b8c6", "e2e1", "g8f6", "b1d2" }, 87, 15, 23 } }, { "e2e4e7e6d1h5", { { "d7d5", "d2d3", "b8c6", "h5e2", "e6e5", "g1f3" }, 60, 16, 17 } }, { "e2e4e7e6d1g4", { { "d7d5", "e4d5" }, 57, 16, 24 } },
		{ "e2e4e7e6d1f3", { { "c7c5", "f3e2" }, 24, 15, 19 } }, { "e2e4e7e6d1e2", { { "c7c5", "g1f3" }, -9, 15, 21 } }, { "e2e4e7e6b1a3", { { "d7d5", "e4d5", "f8a3", "b2a3", "e6d5", "d2d4" }, 32, 17, 23 } },
		{ "e2e4e7e6h2h3", { { "c7c5", "g1f3", "b8c6", "b1c3", "d8b6", "a2a4" }, -19, 17, 23 } }, { "e2e4e7e6g2g3", { { "d7d5", "e4e5", "c7c5", "g1f3", "b8c6", "c2c3" }, 5, 17, 29 } }, { "e2e4e7e6f2f3", { { "c7c5", "b1c3" }, 49, 14, 23 } },
		{ "e2e4e7e6d2d3", { { "d7d5", "b1d2" }, 2, 16, 17 } }, { "e2e4e7e6c2c3", { { "d7d5", "e4e5" }, -12, 16, 30 } }, { "e2e4e7e6b2b3", { { "d7d5", "c1b2" }, 12, 15, 19 } },
		{ "e2e4e7e6a2a3", { { "d7d5", "e4d5" }, 9, 16, 22 } }, { "e2e4e7e6h2h4", { { "d7d5", "e4e5" }, 14, 15, 22 } }, { "e2e4e7e6g2g4", { { "d7d5", "d2d3" }, 84, 15, 20 } },
		{ "e2e4e7e6f2f4", { { "d7d5", "b1c3" }, 16, 16, 26 } }, { "e2e4e7e6c2c4", { { "d7d5", "e4d5" }, 8, 16, 22 } }, { "e2e4e7e6b2b4", { { "f8b4", "c2c3", "b4e7", "d2d4", "d7d5", "e4e5" }, 113, 15, 25 } },
		{ "e2e4e7e6a2a4", { { "d7d5", "e4d5", "e6d5", "d2d4", "g8f6", "g1f3" }, 11, 17, 26 } }, { "e2e4c7c6g1h3", { { "d7d5", "b1c3" }, 52, 17, 22 } }, { "e2e4c7c6g1f3", { { "d7d5", "e4e5" }, -21, 16, 25 } },
		{ "e2e4c7c6g1e2", { { "d7d5", "e4d5", "c6d5", "d2d4", "b8c6", "b1d2" }, -1, 15, 23 } }, { "e2e4c7c6f1a6", { { "b8a6", "g1f3", "d7d5", "e4e5", "c8f5", "f3h4" }, 788, 15, 19 } }, { "e2e4c7c6f1b5", { { "c6b5", "g1f3", "e7e6", "e1g1", "f8e7", "f1e1" }, 715, 16, 23 } },
		{ "e2e4c7c6f1c4", { { "d7d5", "e4d5" }, 39, 17, 19 } }, { "e2e4c7c6f1d3", { { "d7d5", "g1f3" }, 12, 16, 20 } }, { "e2e4c7c6f1e2", { { "d7d5", "e4e5" }, -18, 16, 26 } },
		{ "e2e4c7c6e1e2", { { "d7d5", "e4d5" }, 88, 15, 23 } }, { "e2e4c7c6d1h5", { { "g8f6", "h5e2" }, 59, 16, 23 } }, { "e2e4c7c6d1g4", { { "d7d5", "g4h4" }, 41, 15, 25 } },
		{ "e2e4c7c6d1f3", { { "e7e5", "f3g3" }, 10, 14, 16 } }, { "e2e4c7c6d1e2", { { "c6c5", "f2f4" }, -1, 16, 22 } }, { "e2e4c7c6b1a3", { { "d7d5", "e4e5" }, 9, 15, 23 } },
		{ "e2e4c7c6h2h3", { { "d7d5", "e4e5", "c8f5", "d2d4", "e7e6", "g1f3" }, -13, 16, 23 } }, { "e2e4c7c6g2g3", { { "d7d5", "e4e5" }, 12, 16, 23 } }, { "e2e4c7c6f2f3", { { "d7d5", "d2d4" }, -24, 13, 27 } },
		{ "e2e4c7c6d2d3", { { "d7d5", "f2f4", "d5e4", "d3e4", "d8d1", "e1d1" }, -6, 16, 30 } }, { "e2e4c7c6c2c3", { { "d7d5", "e4e5", "c8f5", "d2d4", "e7e6", "g1f3" }, -30, 17, 22 } }, { "e2e4c7c6b2b3", { { "d7d5", "e4d5", "c6d5", "g1f3", "b8c6", "f1b5" }, 13, 17, 23 } },
		{ "e2e4c7c6a2a3", { { "d7d5", "e4e5" }, -16, 15, 24 } }, { "e2e4c7c6h2h4", { { "d7d5", "e4e5" }, 2, 15, 25 } }, { "e2e4c7c6g2g4", { { "d7d5", "d2d4" }, 54, 16, 23 } },
		{ "e2e4c7c6f2f4", { { "d7d5", "d2d3" }, -1, 17, 24 } }, { "e2e4c7c6c2c4", { { "d7d5", "c4d5", "c6d5", "e4d5", "g8f6", "f1b5" }, -11, 18, 26 } }, { "e2e4c7c6b2b4", { { "e7e5", "d2d4" }, 43, 15, 21 } },
		{ "e2e4c7c6a2a4", { { "d7d5", "b1c3" }, 3, 16, 23 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7", { { "f1e1", "b7b5", "a4b3", "e8g8", "c2c3", "d7d5" }, 34, 16, 25 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1", { { "b7b5", "a4b3", "e8g8", "c2c3", "c6a5", "d2d4" }, -42, 15, 26 } },
		{ "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5", { { "c2c3", "d7d6" }, 21, 15, 17 } }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3", { { "f6e4", "d2d4", "d6d5", "f1d3", "f8d6", "e1g1" }, -37, 16, 27 } }, { "e2e4e7e5g1f3b8c6d2d4e5d4f3d4", { { "g8f6", "d4c6" }, -7, 15, 16 } },
		{ "e2e4e7e6d2d4d7d5b1c3f8b4", { { "e4e5", "c7c5" }, 60, 15, 18 } }, { "e2e4e7e6d2d4d7d5e4e5c7c5c2c3", { { "b8c6", "g1f3", "c8d7", "f1e2", "c5d4", "c3d4" }, -27, 15, 22 } }, { "e2e4e7e6d2d4d7d5e4d5", { { "e6d5", "g1f3", "g8f6", "f1d3", "c7c5", "c2c3" }, -14, 17, 19 } },
		{ "e2e4c7c6d2d4d7d5b1c3d5e4", { { "c3e4", "g8f6", "e4f6", "e7f6", "f1c4", "d8e7" }, 14, 17, 25 } }, { "e2e4g8f6e4e5f6d5", { { "c2c4", "d5b6" }, 62, 15, 25 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5", { { "f8e7", "g1f3" }, -17, 16, 25 } },
		{ "d2d4d7d5c2c4c7c6g1f3g8f6", { { "e2e3", "e7e6", "d1c2", "f8e7", "b1c3", "e8g8" }, 30, 15, 26 } }, { "d2d4d7d5c2c4d5c4g1f3g8f6", { { "e2e3", "a7a6" }, 23, 16, 26 } }, { "d2d4g8f6c2c4c7c5d4d5e7e6b1c3", { { "g7g6", "e2e4", "d7d6", "h2h3", "f8g7", "g1f3" }, -89, 18, 20 } },
		{ "d2d4f7f5g2g3g8f6f1g2", { { "e7e6", "g1h3" }, -46, 15, 21 } }, { "c2c4e7e5b1c3g8f6g1f3b8c6g2g3", { { "f8b4", "f1g2" }, -10, 15, 25 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5b2b4", { { "c5b4", "c2c3" }, 0, 13, 30 } },
		{ "e2e4c7c5g1f3d7d6f1b5", { { "b8d7", "d2d4" }, -24, 15, 26 } }, { "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1", { { "d7d6", "c2c3", "a7a6", "f1e1", "e8g8", "a2a4" }, -17, 18, 23 } }, { "e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6", { { "c2c3", "a7a6", "b1d2", "c5a7", "a2a4", "e8g8" }, 25, 16, 20 } },
		{ "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4", { { "d2d4", "d6d5" }, 39, 15, 22 } }, { "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6", { { "b1c3", "e7e5" }, 24, 15, 21 } }, { "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6", { { "b1c3", "g8f6" }, 40, 15, 21 } },
		{ "e2e4e7e6d2d4d7d5b1c3f8b4e4e5", { { "c7c5", "a2a3" }, -70, 13, 26 } }, { "e2e4e7e6d2d4d7d5e4d5e6d5", { { "g1f3", "g8f6", "f1d3", "c7c5", "e1g1", "c5c4" }, 13, 17, 24 } }, { "e2e4c7c6d2d4d7d5b1c3d5e4c3e4", { { "g8f6", "e4f6", "e7f6", "f1c4", "f8d6", "d1e2" }, -19, 18, 28 } },
		{ "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6", { { "g1f3", "c7c6" }, 85, 15, 25 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7", { { "e2e3", "h7h6" }, 25, 16, 22 } }, { "d2d4d7d5c2c4d5c4g1f3g8f6e2e3", { { "e7e6", "f1c4" }, -18, 16, 23 } },
		{ "d2d4d7d5c1f4g8f6e2e3c7c5", { { "g1f3", "b8c6" }, 9, 15, 19 } }, { "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3", { { "e8g8", "c1f4", "c8g4", "f1e2", "f6h5", "f4g5" }, -43, 14, 22 } }, { "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8", { { "f1e2", "e7e5", "c1e3", "e5d4", "f3d4", "b8c6" }, 60, 15, 17 } },
		{ "d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2", { { "e7e5", "c1e3" }, -55, 16, 24 } }, { "d2d4g8f6c2c4e7e6b1c3f8b4e2e3", { { "e8g8", "f1d3", "d7d5", "c4d5", "e6d5", "g1e2" }, -16, 16, 23 } }, { "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5", { { "c4d5", "d7d6" }, 82, 15, 27 } },
		{ "d2d4f7f5g2g3g8f6f1g2g7g6", { { "g1f3", "f8g7" }, 59, 16, 23 } }, { "c2c4c7c5g1f3", { { "g8f6", "b1c3" }, -26, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5c6", { { "d7c6", "e1g1" }, -2, 16, 17 } },
		{ "e2e4e7e5g1f3b8c6f1c4g8f6f3g5", { { "d7d5", "e4d5" }, -1, 16, 27 } }, { "e2e4c7c5b1c3b8c6g2g3g7g6f1g2", { { "f8g7", "d2d3" }, 4, 16, 20 } }, { "e2e4d7d5e4d5d8d5b1c3d5d6", { { "d2d4", "g8f6" }, 72, 14, 24 } },
		{ "e2e4b8c6", { { "d2d4", "d7d5" }, 52, 16, 24 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5", { { "e6d5", "c1g5" }, -17, 16, 23 } }, { "d2d4d7d5c2c4e7e5", { { "d4e5", "g8e7", "b1c3", "d5d4", "c3b5", "e7c6" }, 68, 16, 25 } },
		{ "d2d4g8f6g1f3g7g6c1f4f8g7", { { "b1d2", "f6h5" }, 8, 15, 16 } }, { "d2d4g8f6c2c4g7g6g1f3", { { "f8g7", "b1c3", "d7d5", "c4d5", "f6d5", "e2e4" }, -34, 17, 25 } }, { "g2g3d7d5", { { "g1f3", "g7g6" }, 15, 15, 22 } },
		{ "b2b3d7d5", { { "c1b2", "c8g4", "g1f3", "g4f3", "g2f3", "e7e6" }, 7, 15, 18 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5d2d3", { { "g8f6", "b1c3" }, -9, 16, 17 } }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4", { { "f8e7", "f1d3" }, -36, 15, 23 } },
		{ "e2e4e7e5g1f3b8c6f1b5g8f6e1g1", { { "f6e4", "f1e1" }, -16, 16, 21 } }, { "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3", { { "e7e5", "d4b5" }, -22, 16, 24 } }, { "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5", { { "a2a3", "b4c3" }, 54, 13, 35 } },
		{ "e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6", { { "g1f3", "c8d7" }, 28, 15, 28 } }, { "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5", { { "f1d3", "f5e4" }, 21, 14, 15 } }, { "e2e4g8f6e4e5f6d5d2d4", { { "d7d6", "c2c4" }, -85, 14, 32 } },
		{ "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3", { { "h7h6", "g5h4", "e8g8", "g1f3", "b7b6", "f1d3" }, -17, 15, 24 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8", { { "g1f3", "h7h6" }, 18, 15, 23 } }, { "d2d4d7d5c2c4c7c6g1f3g8f6b1c3", { { "d5c4", "a2a4" }, -30, 14, 24 } },
		{ "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6", { { "f1c4", "a7a6" }, 23, 15, 28 } }, { "d2d4d7d5c1f4g8f6e2e3c7c5c2c3", { { "b8c6", "b1d2" }, -2, 15, 19 } }, { "d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8", { { "f1d3", "d7d5" }, 15, 17, 15 } },
		{ "d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5", { { "d7d6", "g1f3", "g7g6", "f3d2", "f8g7", "e2e4" }, -72, 16, 24 } }, { "d2d4f7f5g2g3g8f6f1g2g7g6g1f3", { { "f8g7", "c2c4" }, -65, 17, 25 } }, { "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5", { { "c4d5", "f6d5", "f1g2", "d5b6", "d2d3", "f8e7" }, 18, 18, 25 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4", { { "e5d4", "c3d4" }, -6, 15, 23 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4", { { "e4e5", "d7d5" }, -2, 15, 19 } }, { "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5", { { "e4d5", "c6a5" }, 7, 15, 28 } },
		{ "e2e4e7e5g1f3b8c6b1c3g8f6f1b5", { { "c6d4", "f3d4" }, -1, 17, 23 } }, { "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6", { { "d4c6", "b7c6" }, 5, 14, 24 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5", { { "c1g5", "c7c6" }, 14, 17, 24 } },
		{ "d2d4d7d5c2c4e7e6g1f3", { { "g8f6", "g2g3" }, -27, 14, 20 } }, { "d2d4d7d5c2c4e7e5d4e5", { { "g8e7", "b1c3", "c8e6", "g1f3", "b8c6", "g2g3" }, -68, 15, 22 } }, { "d2d4d7d5g1f3g8f6c1f4", { { "c7c5", "e2e3" }, -5, 15, 16 } },
		{ "d2d4c7c5", { { "d4d5", "g8f6" }, 67, 15, 23 } }, { "d2d4d7d6", { { "g1f3", "g8f6" }, 58, 15, 24 } }, { "e2e4c7c5g1f3b8c6f1b5g7g6b5c6", { { "b7c6", "e1g1", "f8g7", "f1e1", "g8f6", "e4e5" }, -45, 15, 33 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3", { { "d7d6", "a4c6" }, -26, 14, 24 } }, { "g1f3g8f6g2g3", { { "g7g6", "f1g2" }, -12, 17, 19 } }, { "e2e4e7e5g1f3b8c6c2c3", { { "d7d5", "d1a4" }, 6, 14, 24 } },
		{ "d2d4g8f6c2c4e7e6g2g3", { { "d7d5", "f1g2" }, -24, 15, 21 } }, { "d2d4g8f6c2c4g7g6g2g3", { { "c7c6", "f1g2", "d7d5", "g1f3", "f8g7", "e1g1" }, -17, 16, 26 } }, { "e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5", { { "f1d3", "b8c6", "e1g1", "f8e7", "f1e1", "c8g4" }, 38, 16, 23 } },
		{ "e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4", { { "f1e1", "e4d6" }, 24, 17, 32 } }, { "e2e4e7e5b1c3g8f6", { { "g1f3", "b8c6", "d2d4", "e5d4", "f3d4", "f8b4" }, 3, 16, 23 } }, { "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3", { { "e7e5", "d4b3" }, -41, 16, 21 } },
		{ "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5", { { "d4b5", "d7d6" }, 22, 13, 31 } }, { "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5", { { "d7d6", "c1g5", "a7a6", "b5a3", "b7b5", "g5f6" }, -29, 16, 28 } }, { "e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3", { { "g8f6", "d4c6", "b7c6", "e4e5", "f6d5", "c3e4" }, -48, 15, 24 } },
		{ "e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6", { { "c1e3", "b8c6" }, 70, 14, 26 } }, { "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3", { { "b4c3", "b2c3" }, -61, 15, 22 } }, { "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3", { { "b2c3", "g8e7" }, 55, 16, 20 } },
		{ "e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3", { { "g8e7", "h2h4" }, -54, 15, 20 } }, { "e2e4e7e6d2d4d7d5e4d5e6d5f1d3", { { "c7c5", "g1f3", "c5c4", "d3e2", "g8f6", "e1g1" }, -14, 17, 21 } }, { "e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3", { { "f5g6", "h2h4" }, -29, 15, 26 } },
		{ "e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3", { { "c7c6", "f1d3" }, -69, 14, 16 } }, { "e2e4d7d6d2d4g8f6b1c3g7g6", { { "f2f4", "f8g7" }, 77, 15, 24 } }, { "d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4", { { "c7c5", "e1g1" }, -30, 16, 21 } },
		{ "d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6", { { "b1d2", "d8b6" }, -2, 16, 22 } }, { "d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7", { { "e1g1", "d7d6" }, 58, 16, 24 } }, { "c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5", { { "f6d5", "f1g2" }, -22, 16, 23 } },
		{ "c2c4c7c5g1f3b8c6", { { "d2d4", "c5d4" }, 26, 16, 29 } }, { "e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5", { { "c6a5", "c4b5" }, -20, 14, 26 } }, { "e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4", { { "e1g1", "e8g8" }, 16, 13, 17 } },
		{ "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6", { { "b7c6", "f1d3" }, -8, 15, 25 } }, { "e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6", { { "b1c3", "f8b4", "f1d3", "d7d5", "e4d5", "e8g8" }, 11, 16, 24 } }, { "e2e4e7e5d1h5b8c6f1c4", { { "g7g6", "h5f3" }, 29, 15, 25 } },
		{ "e2e4e7e5d1h5b8c6f1c4g7g6", { { "h5f3", "g8f6" }, -26, 16, 28 } }, { "e2e4e7e5d1h5b8c6f1c4g7g6h5f3", { { "g8f6", "g1e2", "d7d6", "h2h3", "c6a5", "c4b3" }, 28, 16, 20 } }, { "e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6", { { "g1e2", "f8g7", "b1c3", "e8g8", "d2d3", "c6a5" }, -28, 17, 22 } },
		{ "e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7", { { "c1e3", "g8f6", "f2f3", "e8g8", "b1c3", "d7d6" }, 61, 15, 24 } }, { "e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7", { { "d2d3", "d7d6" }, -2, 15, 24 } }, { "e2e4c7c5g1f3g7g6", { { "c2c3", "d7d6", "d2d4", "g8f6", "f1d3", "f8g7" }, 50, 15, 18 } },
		{ "e2e4c7c6d2d4d7d5e4d5c6d5c2c4", { { "g8f6", "g1f3" }, -19, 15, 28 } }, { "e2e4c7c6d2d4d7d5e4d5c6d5f1d3", { { "g8f6", "h2h3", "b8c6", "g1f3", "c6b4", "e1g1" }, -18, 15, 26 } }, { "e2e4d7d5e4d5g8f6", { { "g1f3", "d8d5" }, 71, 15, 21 } },
		{ "e2e4d7d5e4d5d8d5b1c3d5d6d2d4", { { "g8f6", "g1f3", "c7c6", "h2h3", "c8f5", "f3e5" }, -71, 17, 28 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5", { { "c7c6", "e2e3" }, -26, 14, 17 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7", { { "e2e3", "h7h6", "g5h4", "c7c6", "f1d3", "e8g8" }, 23, 17, 20 } },
		{ "d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3", { { "h7h6", "g5h4" }, -26, 15, 20 } }, { "d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1", { { "d5c4", "f3e5" }, -28, 15, 28 } }, { "d2d4d7d5c2c4e7e5d4e5d5d4", { { "g1f3", "b8c6" }, 55, 14, 31 } },
		{ "d2d4g8f6g1f3g7g6c1f4f8g7e2e3", { { "c7c5", "f1e2" }, -3, 15, 21 } }, { "d2d4c7c5d4d5", { { "g8f6", "b1c3", "g7g6", "e2e4", "d7d6", "h2h3" }, -68, 17, 21 } }, { "g2g3d7d5f1g2", { { "e7e5", "d2d4" }, 32, 16, 25 } },
		{ "e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6", { { "h2h3", "f8g7", "a2a4", "a7a5", "d2d3", "b7b6" }, 42, 15, 25 } }, { "d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3", { { "b8d7", "a1c1" }, -25, 15, 22 } }, { "c2c4c7c5b1c3", { { "g8f6", "g1f3" }, -19, 16, 17 } },
		{ "b2b3d7d5c1b2", { { "c8g4", "g2g3", "b8c6", "d2d4", "e7e6", "f1g2" }, 2, 16, 21 } }, { "e2e4c7c6d2d4d7d5e4e5c8f5b1c3", { { "e7e6", "g1f3" }, -15, 16, 17 } }, { "e2e4e7e5g1f3b8c6f3g5", { { "d8g5", "b1c3", "g5d8", "d2d3", "d7d6", "f2f4" }, 735, 17, 20 } },
		{ "e2e4e7e5g1f3b8c6f3e5", { { "c6e5", "b1c3", "e5g6", "a2a3", "c7c6", "d2d4" }, 384, 16, 26 } }, { "e2e4e7e5g1f3b8c6f3h4", { { "d8h4", "b1c3", "c6d4", "g2g3", "h4d8", "c3d5" }, 737, 18, 22 } }, { "e2e4e7e5g1f3b8c6f3d4", { { "e5d4", "f1c4", "g8f6", "e1g1", "d7d6", "c4b5" }, 723, 17, 18 } },
		{ "e2e4e7e5g1f3b8c6f3g1", { { "g8f6", "b1c3" }, 82, 14, 20 } }, { "e2e4e7e5g1f3b8c6h1g1", { { "f8c5", "b1c3" }, 80, 14, 20 } }, { "e2e4e7e5g1f3b8c6f1a6", { { "b7a6", "b1c3", "d7d6", "d2d4", "a8b8", "a2a3" }, 650, 15, 21 } },
		{ "e2e4e7e5g1f3b8c6f1d3", { { "g8f6", "e1g1" }, 10, 16, 19 } }, { "e2e4e7e5g1f3b8c6f1e2", { { "g8f6", "b1c3" }, 2, 16, 25 } }, { "e2e4e7e5g1f3b8c6e1e2", { { "d7d5", "d2d3" }, 166, 14, 24 } },
		{ "e2e4e7e5g1f3b8c6d1e2", { { "f8c5", "d2d3" }, 35, 15, 18 } }, { "e2e4e7e5g1f3b8c6b1a3", { { "g8f6", "a3c4" }, 67, 16, 26 } }, { "e2e4e7e5g1f3b8c6h2h3", { { "g8f6", "b1c3" }, -10, 14, 22 } },
		{ "e2e4e7e5g1f3b8c6g2g3", { { "g8f6", "d2d3" }, 1, 17, 31 } }, { "e2e4e7e5g1f3b8c6d2d3", { { "g8f6", "f1e2" }, 5, 15, 25 } }, { "e2e4e7e5g1f3b8c6b2b3", { { "f8c5", "f1b5", "g8e7", "c1b2", "e8g8", "e1g1" }, 35, 15, 19 } },
		{ "e2e4e7e5g1f3b8c6a2a3", { { "g8f6", "b1c3" }, -3, 15, 30 } }, { "e2e4e7e5g1f3b8c6h2h4", { { "g8f6", "b1c3" }, 15, 13, 23 } }, { "e2e4e7e5g1f3b8c6g2g4", { { "g8f6", "b1c3" }, 147, 17, 25 } },
		{ "e2e4e7e5g1f3b8c6c2c4", { { "f8c5", "d2d3" }, 26, 13, 20 } }, { "e2e4e7e5g1f3b8c6b2b4", { { "f8b4", "c2c3" }, 138, 15, 25 } }, { "e2e4e7e5g1f3b8c6a2a4", { { "g8f6", "b1c3", "f8b4", "f1b5", "e8g8", "e1g1" }, 3, 16, 24 } },
		{ "d2d4d7d5c2c4e7e6g1h3", { { "c7c5", "d4c5", "d5d4", "a2a3", "a7a5", "e2e3" }, 25, 17, 27 } }, { "d2d4d7d5c2c4e7e6e1d2", { { "f8b4", "b1c3" }, 123, 14, 23 } }, { "d2d4d7d5c2c4e7e6d1a4", { { "c8d7", "a4c2" }, 38, 16, 24 } },
		{ "d2d4d7d5c2c4e7e6d1d3", { { "c7c5", "g1f3" }, 24, 16, 21 } }, { "d2d4d7d5c2c4e7e6d1b3", { { "c7c5", "g1f3" }, 41, 16, 17 } }, { "d2d4d7d5c2c4e7e6d1d2", { { "d5c4", "e2e3" }, 22, 15, 26 } },
		{ "d2d4d7d5c2c4e7e6d1c2", { { "d5c4", "e2e3" }, -7, 16, 23 } }, { "d2d4d7d5c2c4e7e6c1h6", { { "g8h6", "b1c3", "g7g6", "g1f3", "f8g7", "d1c2" }, 804, 18, 21 } }, { "d2d4d7d5c2c4e7e6c1g5", { { "d8g5", "b1c3", "g5d8", "g1f3", "g8f6", "f3e5" }, 780, 18, 19 } },
		{ "d2d4d7d5c2c4e7e6c1f4", { { "d5c4", "e2e3", "b7b5", "a2a4", "c7c6", "a4b5" }, 2, 14, 24 } }, { "d2d4d7d5c2c4e7e6c1e3", { { "d5c4", "d1a4", "b8d7", "g2g3", "a7a6", "a4c4" }, 27, 15, 18 } }, { "d2d4d7d5c2c4e7e6c1d2", { { "g8f6", "e2e3", "c7c5", "g1f3", "c5d4", "e3d4" }, 2, 17, 22 } },
		{ "d2d4d7d5c2c4e7e6b1a3", { { "g8f6", "e2e3" }, 35, 13, 20 } }, { "d2d4d7d5c2c4e7e6b1d2", { { "c7c5", "e2e3" }, 14, 16, 23 } }, { "d2d4d7d5c2c4e7e6c4d5", { { "e6d5", "b1c3", "c7c6", "c1f4", "g8f6", "e2e3" }, -16, 16, 23 } },
		{ "d2d4d7d5c2c4e7e6c4c5", { { "b7b6", "c5b6" }, 42, 15, 23 } }, { "d2d4d7d5c2c4e7e6h2h3", { { "c7c5", "e2e3", "g8f6", "b1c3", "c5d4", "e3d4" }, 0, 16, 19 } }, { "d2d4d7d5c2c4e7e6g2g3", { { "d5c4", "g1f3" }, -2, 15, 27 } },
		{ "d2d4d7d5c2c4e7e6f2f3", { { "c7c5", "c4d5" }, 77, 15, 22 } }, { "d2d4d7d5c2c4e7e6e2e3", { { "g8f6", "g1f3" }, -8, 16, 22 } }, { "d2d4d7d5c2c4e7e6b2b3", { { "c7c5", "e2e3", "c5d4", "e3d4", "b8c6", "g1f3" }, 15, 16, 17 } },
		{ "d2d4d7d5c2c4e7e6a2a3", { { "d5c4", "e2e3", "a7a6", "f1c4", "c7c5", "g1f3" }, -4, 16, 23 } }, { "d2d4d7d5c2c4e7e6h2h4", { { "c7c5", "e2e3" }, 20, 16, 24 } }, { "d2d4d7d5c2c4e7e6g2g4", { { "c7c5", "g1f3" }, 58, 16, 29 } },
		{ "d2d4d7d5c2c4e7e6f2f4", { { "c7c5", "e2e3" }, 48, 14, 19 } }, { "d2d4d7d5c2c4e7e6e2e4", { { "d5e4", "b1c3" }, 80, 15, 27 } }, { "d2d4d7d5c2c4e7e6b2b4", { { "d5c4", "e2e3" }, 233, 16, 26 } },
		{ "d2d4d7d5c2c4e7e6a2a4", { { "c7c5", "e2e3", "c5d4", "e3d4", "f8b4", "c1d2" }, 19, 17, 26 } }, { "e2e4c7c5g1f3d7d6f3g5", { { "g8f6", "b1c3", "e7e6", "g5f3", "b8c6" }, 22, 15, 23 } }, { "e2e4c7c5g1f3d7d6f3e5", { { "d6e5", "f1c4", "g7g6", "e1g1", "b8c6", "c4b5" }, 776, 15, 20 } },
		{ "e2e4c7c5g1f3d7d6f3h4", { { "g8f6", "d2d3" }, 34, 16, 24 } }, { "e2e4c7c5g1f3d7d6f3d4", { { "c5d4", "c2c3", "e7e6", "c3d4", "d6d5", "d2d3" }, 736, 18, 21 } }, { "e2e4c7c5g1f3d7d6f3g1", { { "g8f6", "b1c3" }, 35, 16, 21 } },
		{ "e2e4c7c5g1f3d7d6h1g1", { { "g8f6", "b1c3" }, 28, 14, 23 } }, { "e2e4c7c5g1f3d7d6f1a6", { { "b8a6", "c2c3", "g7g6", "e1g1", "f8g7", "d2d4" }, 767, 17, 21 } }, { "e2e4c7c5g1f3d7d6f1c4", { { "g8f6", "b1c3" }, -18, 15, 23 } },
		{ "e2e4c7c5g1f3d7d6f1d3", { { "g7g6", "e1g1" }, -10, 16, 19 } }, { "e2e4c7c5g1f3d7d6f1e2", { { "g8f6", "b1c3" }, -11, 16, 22 } }, { "e2e4c7c5g1f3d7d6e1e2", { { "g8f6", "b1c3" }, 49, 15, 23 } },
		{ "e2e4c7c5g1f3d7d6d1e2", { { "b8c6", "g2g3", "g7g6", "f1g2", "e7e5", "d2d3" }, 34, 17, 29 } }, { "e2e4c7c5g1f3d7d6b1c3", { { "e7e5", "f1c4", "f8e7", "a2a4", "g8f6", "d2d3" }, -31, 17, 25 } }, { "e2e4c7c5g1f3d7d6b1a3", { { "g8f6", "e4e5" }, 13, 16, 18 } },
		{ "e2e4c7c5g1f3d7d6e4e5", { { "d6e5", "f3e5" }, -1, 14, 23 } }, { "e2e4c7c5g1f3d7d6h2h3", { { "g8f6", "b1c3" }, -10, 16, 25 } }, { "e2e4c7c5g1f3d7d6g2g3", { { "g8f6", "b1c3", "b8c6", "d2d4", "c8g4", "d4d5" }, -1, 17, 24 } },
		{ "e2e4c7c5g1f3d7d6d2d3", { { "e7e5", "g2g3" }, 0, 17, 24 } }, { "e2e4c7c5g1f3d7d6c2c3", { { "g8f6", "f1d3" }, -6, 15, 22 } }, { "e2e4c7c5g1f3d7d6b2b3", { { "g8f6", "e4e5" }, 8, 15, 21 } },
		{ "e2e4c7c5g1f3d7d6a2a3", { { "g8f6", "b1c3", "a7a6", "d2d4", "c5d4", "f3d4" }, -7, 18, 22 } }, { "e2e4c7c5g1f3d7d6h2h4", { { "c8g4", "c2c3" }, -8, 14, 20 } }, { "e2e4c7c5g1f3d7d6g2g4", { { "c8g4", "h2h3", "g4h5", "f1e2", "g8f6", "d2d3" }, 257, 15, 23 } },
		{ "e2e4c7c5g1f3d7d6c2c4", { { "e7e5", "d2d3" }, 0, 17, 22 } }, { "e2e4c7c5g1f3d7d6b2b4", { { "c5b4", "d2d4" }, 17, 16, 26 } }, { "e2e4c7c5g1f3d7d6a2a4", { { "g8f6", "b1c3" }, -12, 15, 20 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6b5a6", { { "a8a6", "b1c3", "g8f6", "d2d4", "d7d6", "c1g5" }, 615, 16, 20 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5c4", { { "g8f6", "d2d3", "f8c5", "e1g1", "e8g8", "c2c3" }, 0, 16, 18 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5d3", { { "f7f5", "b1c3" }, 131, 15, 19 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6b5e2", { { "g8f6", "b1c3" }, 17, 14, 25 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b5f1", { { "d7d5", "d2d3" }, 64, 15, 29 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6f3g5", { { "a6b5", "g5f3", "d7d6", "e1g1", "g8f6", "b1c3" }, 818, 16, 21 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6f3e5", { { "a6b5", "e5f3", "d7d6", "d2d4", "f8e7", "e1g1" }, 641, 15, 24 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6f3h4", { { "a6b5", "h4f3", "f8e7", "e1g1", "d7d6", "h2h3" }, 809, 15, 18 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6f3d4", { { "c6d4", "b5a4", "b7b5", "a4b3", "d4b3", "a2b3" }, 792, 17, 19 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6f3g1", { { "a6b5", "g1f3", "d7d6", "e1g1", "g8e7", "f1e1" }, 804, 16, 23 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6h1g1", { { "a6b5", "b1c3", "b5b4", "c3d5", "d7d6", "g1h1" }, 808, 18, 20 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6h1f1", { { "a6b5", "b1c3", "b5b4", "c3b5", "a8a5", "c2c4" }, 832, 15, 20 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6e1e2", { { "a6b5", "h1e1", "g8f6", "e2f1", "f8e7", "b1c3" }, 782, 16, 25 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6e1f1", { { "a6b5", "b1c3", "b5b4", "c3d5", "d7d6", "f1e1" }, 797, 17, 24 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6d1e2", { { "a6b5", "b1c3", "b5b4", "c3d5", "g8f6", "d2d4" }, 731, 15, 22 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6b1c3", { { "a6b5", "c3b5", "d7d6", "d2d4", "e5d4", "e1g1" }, 661, 15, 20 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b1a3", { { "a6b5", "a3b5", "f8e7", "d2d4", "d7d6", "e1g1" }, 674, 17, 28 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6e1g1", { { "a6b5", "d2d4", "d7d6", "b1c3", "b5b4", "c3d5" }, 689, 16, 29 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6h2h3", { { "a6b5", "b1c3", "b5b4", "c3d5", "d7d6", "e1g1" }, 708, 18, 21 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6g2g3", { { "a6b5", "b1c3", "b5b4", "c3d5", "f8e7", "e1g1" }, 777, 17, 19 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6d2d3", { { "a6b5", "e1g1", "d7d6", "b1c3", "b5b4", "c3d5" }, 736, 16, 22 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6c2c3", { { "a6b5", "d1b3", "f8e7", "d2d4", "d7d6", "b3b5" }, 736, 15, 26 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b2b3", { { "a6b5", "c1b2", "d7d6", "b1c3", "g8f6", "c3b5" }, 692, 16, 22 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6a2a3", { { "a6b5", "b1c3", "d7d6", "c3b5", "f8e7", "e1g1" }, 690, 16, 24 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6h2h4", { { "a6b5", "b1c3", "d7d6", "c3b5", "g8f6", "d2d4" }, 748, 17, 21 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6g2g4", { { "a6b5", "b1c3", "d7d6", "h2h3", "h7h5", "g4g5" }, 823, 15, 21 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6d2d4", { { "a6b5", "d4d5", "c6e7", "f3e5", "e7g6", "e5d3" }, 620, 16, 29 } },
		{ "e2e4e7e5g1f3b8c6f1b5a7a6c2c4", { { "a6b5", "c4b5", "c6d4", "f3d4", "e5d4", "d2d3" }, 661, 16, 24 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6b2b4", { { "a6b5", "e1g1", "f8b4", "d2d4", "d7d6", "c1b2" }, 744, 16, 25 } }, { "e2e4e7e5g1f3b8c6f1b5a7a6a2a4", { { "a6b5", "e1g1", "f8e7", "b1c3", "b5b4", "c3d5" }, 706, 17, 21 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c4f7", { { "e8f7", "f3e5", "c6e5", "d1h5", "f7f8", "h5e5" }, 376, 15, 20 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4e6", { { "d7e6", "e1g1", "a7a5", "c2c3", "d8d3", "f1e1" }, 758, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4a6", { { "b7a6", "c2c3", "d7d6", "d2d4", "c5b6", "e1g1" }, 710, 16, 26 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c4d5", { { "g8e7", "e1g1" }, 7, 14, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4b5", { { "a7a6", "b5a4" }, 16, 14, 19 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4d3", { { "f7f5", "e1g1" }, 88, 14, 19 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5c4b3", { { "g8f6", "d2d3" }, -11, 14, 23 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4e2", { { "g8f6", "b1c3" }, 25, 16, 19 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5c4f1", { { "g8f6", "b1c3" }, 121, 15, 19 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5f3g5", { { "d8g5", "e1g1", "g5h4", "c2c3", "c5b6", "b2b4" }, 696, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5f3e5", { { "c6e5", "c4e2" }, 432, 15, 25 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5f3h4", { { "d8h4", "e1g1", "h4e4", "d2d3", "e4g6", "b1c3" }, 746, 16, 22 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5f3d4", { { "c6d4", "c2c3", "d4e6", "e1g1", "c7c6", "a2a4" }, 694, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5f3g1", { { "d8h4", "d1e2", "c6d4", "g1f3", "d4e2", "f3h4" }, 118, 15, 31 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5h1g1", { { "g8f6", "d2d3" }, 74, 15, 24 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5h1f1", { { "g8f6", "d2d3", "c6a5", "b1c3", "e8g8", "a2a3" }, 83, 15, 24 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5e1e2", { { "g8f6", "d2d3" }, 119, 15, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5e1f1", { { "g8f6", "d2d3", "d7d6", "h2h3", "c6a5", "c4d5" }, 68, 15, 22 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5d1e2", { { "g8f6", "d2d3", "e8g8", "e1g1", "f8e8", "f3g5" }, 8, 16, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5b1c3", { { "g8f6", "d2d3", "h7h6", "h2h3", "a7a6", "c1e3" }, -14, 16, 22 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5b1a3", { { "g8f6", "d2d3" }, 31, 14, 21 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5e1g1", { { "g8f6", "d2d3" }, -24, 17, 19 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5h2h3", { { "g8f6", "d2d3", "d7d6", "a2a4", "h7h6", "c2c3" }, -7, 16, 25 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5g2g3", { { "g8f6", "b1c3", "c6d4", "f3d4", "c5d4", "d2d3" }, 81, 16, 22 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5b2b3", { { "g8f6", "d2d3" }, 42, 15, 19 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5a2a3", { { "g8f6", "b1c3", "d7d6", "d2d3", "a7a6", "h2h3" }, -4, 16, 24 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5h2h4", { { "g8f6", "d2d3", "d7d6", "a2a4", "e8g8", "c2c3" }, 73, 16, 22 } },
		{ "e2e4e7e5g1f3b8c6f1c4f8c5g2g4", { { "g8f6", "d2d3", "f6g4", "h1f1", "d7d6", "h2h3" }, 174, 17, 28 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5d2d4", { { "c6d4", "c1e3" }, 10, 15, 16 } }, { "e2e4e7e5g1f3b8c6f1c4f8c5a2a4", { { "g8f6", "d2d3", "d7d6", "c2c3", "a7a5", "e1g1" }, -12, 16, 27 } },
		{ "d2d4g8f6c2c4e7e6g1h3", { { "d7d5", "c4d5" }, 19, 15, 18 } }, { "d2d4g8f6c2c4e7e6e1d2", { { "f8b4", "d2c2" }, 209, 16, 26 } }, { "d2d4g8f6c2c4e7e6d1a4", { { "c7c5", "e2e3" }, 28, 16, 22 } },
		{ "d2d4g8f6c2c4e7e6d1d3", { { "d7d5", "e2e3", "c7c5", "f1e2", "c5d4", "e3d4" }, 28, 16, 26 } }, { "d2d4g8f6c2c4e7e6d1b3", { { "d7d5", "g1f3" }, 32, 16, 14 } }, { "d2d4g8f6c2c4e7e6d1d2", { { "d7d5", "e2e3" }, 20, 16, 25 } },
		{ "d2d4g8f6c2c4e7e6d1c2", { { "c7c5", "e2e3" }, 10, 16, 25 } }, { "d2d4g8f6c2c4e7e6c1h6", { { "g7h6", "b1c3", "c7c5", "d4d5", "f8g7", "e2e4" }, 731, 19, 22 } }, { "d2d4g8f6c2c4e7e6c1g5", { { "h7h6", "g5h4" }, -1, 14, 26 } },
		{ "d2d4g8f6c2c4e7e6c1f4", { { "f8b4", "b1c3", "d7d5", "e2e3" }, -4, 16, 23 } }, { "d2d4g8f6c2c4e7e6c1e3", { { "d7d5", "c4d5", "f6d5", "e3d2", "c7c5", "d4c5" }, 26, 16, 23 } },
	}
	for _, row in ipairs(fresh) do
		local b = build(row[1]) local options = {} for i = 2, #row do options[#options + 1] = row[i] end
		index[key(b)] = { position = b, options = options, engine = "19" }
	end
	-- Additional verified positions from local SF19. Prefer the original deeper entry on transpositions.
	local more=[=[
a2a3e7e5 c2c4g8e7g1f3b8c6d2d4e5e4f3g5 10 -7 a2a4e7e5 e2e4g8f6g1f3f6e4f3e5d7d5d2d4f8d6f1d3b8c6e5c6b7c6 11 -18 b1a3e7e5 g2g3d7d5d2d3f8b4c1d2b4a3b2a3 11 -58 b1c3d7d5 d2d4g8f6c1f4c7c6e2e3d8b6f1d3b6b2g1e2b2a3e1g1a3a5 12 10 b1c3d7d5d2d4 g8f6c1f4c7c6e2e3c8f5f1d3e7e6d3f5 9 -4 b2b3d7d5c1b2c8g4 d2d4g8f6b1c3g4f5f2f3 12 -5 b2b3d7d5c1b2c8g4g1f3 e7e6e2e3g8f6f1e2g4h5e1g1f8d6c2c4 12 -2 b2b3d7d5c1b2c8g4g2g3 b8c6d2d4d8d7f1g2e8c8h2h3g4h5b1d2f7f6 10 7 b2b3d7d5c1b2c8g4g2g3b8c6 d2d4e7e6f1g2h7h5g1f3g4f3g2f3h5h4e2e4 10 0 b2b3e7e5 c1b2b8c6c2c4g8f6b1c3d7d5c4d5f6d5g1f3d5c3d2c3 10 -8 b2b3e7e5c1b2 b8c6c2c4g8f6g1f3 11 23 b2b4e7e5 c1b2f8b4b2e5g8f6g1f3d7d5e5b2b4a5e2e3e8g8f1e2 12 -35 b2b4e7e5a2a3 d7d5c1b2b8d7e2e3a7a5b4b5g8f6c2c4f8d6d2d4e5d4b2d4 13 29 c2c3g8f6 d2d4e7e6c1f4c7c5e2e3c5d4e3d4d8b6 10 11
c2c4c7c5b1c3g8f6 g1f3e7e6e2e4b8c6d2d4c5d4f3d4f8c5d4b3c5b4f1d3d7d5 11 19 c2c4c7c5g1f3b8c6d2d4 c5d4f3d4g8f6b1c3e7e6g2g3c6a5f1g2a5c4e1g1c4a5 12 -23 c2c4c7c5g1f3b8c6d2d4c5d4 f3d4g8f6b1c3d7d5c4d5f6d5d4c6b7c6c1d2e7e5e2e4 10 32 c2c4c7c5g1f3g8f6 b1c3b8c6d2d4c5d4f3d4e7e6g2g3f8c5d4c6d7c6 10 20 c2c4c7c5g1f3g8f6b1c3 b8c6d2d4c5d4f3d4d8b6e2e3g7g6f1e2 10 -20 c2c4e7e5a2a3g8f6b1c3 d7d5c4d5f6d5g1f3d5c3b2c3f8d6d2d4d8e7e2e4e8g8f1e2 12 6 c2c4e7e5a2a4g8f6 d2d3d7d5c4d5f6d5g1f3b8c6g2g3c8e6f1g2f7f6a4a5d8d7 10 -66 c2c4e7e5a2a4g8f6g1f3 e5e4f3d4b8c6d4c6d7c6d2d4e4d3e2d3c8g4f1e2d8d7e2g4 14 94 c2c4e7e5b1a3g8f6 d2d3d7d5c4d5d8d5c1d2f8a3b2a3 11 -65 c2c4e7e5b1a3g8f6d2d3 f8b4c1d2b4a3b2a3e8g8e2e4d7d6 9 59 c2c4e7e5b1a3g8f6d2d3b8c6 g1f3f8b4c1d2b4a3b2a3d8e7g2g3e5e4d3e4f6e4f1g2e7a3 11 -57 c2c4e7e5b1c3g8f6g1f3b8c6e2e3 f8b4d1c2e8g8f1e2f8e8e1g1e5e4f3e1b4c3c2c3 10 7 c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5 f1g2d5b6e1g1f8e7a2a4a7a5d2d4e5d4c3b5e8g8 11 7 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4 c3d5e8g8 8 24
c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2 e8g8e1g1e5e4f3g5b4c3b2c3f8e8d1c2d7d5c4d5d8d5 10 -13 c2c4e7e5b2b3g8f6 c1b2b8c6g1f3e5e4f3d4f8c5d4c6d7c6e2e3c8g4 12 -19 c2c4e7e5b2b3g8f6c1b2 b8c6a2a3d7d5c4d5f6d5e2e3f8d6b3b4e8g8b4b5c6b8b1c3 11 16 c2c4e7e5b2b4f8b4 g1f3d7d6g2g3c7c5f1g2b8c6e1g1g8e7 12 -138 c2c4e7e5b2b4f8b4c1b2 d7d6e2e3g8f6f1e2c8f5g1f3c7c5 12 132 c2c4e7e5b2b4f8b4c1b2d7d6 e2e3g8f6g1f3e8g8f1e2b4a5e1g1c7c5d2d4 13 -141 c2c4e7e5c4c5f8c5 e2e3b8c6a2a3a7a5g1f3d8e7f1e2 13 -241 c2c4e7e5c4c5f8c5b1c3 d7d5e2e3d5d4c3e4c5b6g1f3g8f6d1c2b8c6f1b5d8d5b5c6 14 254 c2c4e7e5c4c5f8c5b1c3b8c6 g1f3d7d5f3e5c5f2e1f2c6e5d2d4e5g6f2e1c7c6e2e3d8h4 14 -211 c2c4e7e5d1a4g8f6 b1c3b8c6g1f3f8e7e2e3e8g8d2d4e5e4 12 -22 c2c4e7e5d1a4g8f6b1c3 b8c6g1f3h7h6d2d3f8c5e2e3e8g8f1e2d7d5c4d5f6d5 10 14 c2c4e7e5d1b3g8f6 b1c3b8c6e2e3f8c5g1f3e8g8d2d3d7d6b3c2f8e8f1e2a7a5 13 -10 c2c4e7e5d1b3g8f6b1c3 b8c6e2e3g7g6f1e2f8g7g1f3e8g8e1g1f8e8d2d3d7d6c1d2 13 9 c2c4e7e5d1c2g8f6 b1c3d7d5c4d5f6d5g1f3b8c6e2e3d5b4c2b1g7g6a2a3 11 -16
c2c4e7e5d1c2g8f6b1c3 b8c6e2e3d7d5c4d5c6b4c2b1b4d5g1f3d5c3b2c3e5e4f3g5 11 14 c2c4e7e5d2d3g8f6 g1f3b8c6e2e3d7d5c4d5d8d5 11 7 c2c4e7e5d2d3g8f6g1f3 b8c6a2a3d7d5c4d5f6d5e2e3f7f6f1e2 12 6 c2c4e7e5d2d4e5d4 d1d4b8c6d4e3f8e7e3d2g8f6b1c3e8g8e2e3f8e8 11 -16 c2c4e7e5d2d4e5d4d1d4 g8f6c1g5f8e7b1c3d7d6e2e4e8g8 11 11 c2c4e7e5e2e3g8f6 b1c3f8b4g1e2e8g8e2g3f8e8f1e2c7c6d2d4e5d4d1d4d7d5 12 2 c2c4e7e5e2e3g8f6b1c3 f8b4g1e2e8g8a2a3b4c3e2c3d7d5c4d5f6d5d1c2d5c3d2c3 11 3 c2c4e7e5f2f3d8h4 g2g3h4c4b1c3g8f6e2e4c4c5f3f4b8c6f4e5c5e5 11 -95 c2c4e7e5f2f3d8h4g2g3 h4c4b1c3g8f6e2e3c4e6f1h3e6b6g1e2b8c6 13 125 c2c4e7e5f2f4e5f4 g1f3f8e7g2g3f4g3h2g3g8f6 11 -117 c2c4e7e5f2f4e5f4g1f3 f8e7e2e4f4e3d2d4d7d5c1e3g8f6f1d3d5c4d3c4e8g8 11 109 c2c4e7e5g1f3e5e4 f3d4b8c6e2e3g8f6b1c3c6d4e3d4d7d5d2d3f8b4a2a3 11 -14 c2c4e7e5g1f3e5e4f3d4 b8c6e2e3c6d4e3d4d7d5d2d3f8b4b1c3g8f6f1e2e4d3e2d3 15 16 c2c4e7e5g1h3g8f6 b1c3b8c6c3d5f6d5 10 -50
c2c4e7e5g1h3g8f6b1c3 b8c6g2g3d7d5c4d5f6d5f1g2c8e6h3g5d8g5c3d5 9 50 c2c4e7e5g2g3g8f6 f1g2c7c6g1f3e5e4f3d4d7d5c4d5d8d5 11 13 c2c4e7e5g2g4d7d5c4d5 d8d5g1f3c8g4b1c3d5d6d1a4g4d7a4b3b8c6b3b7a8d8f1g2 11 113 c2c4e7e5h2h3g8f6 d2d3d7d5c4d5f6d5e2e4f8b4c1d2b4d2d1d2 10 -19 c2c4e7e5h2h3g8f6d2d3 d7d5c4d5f6d5e2e4f8b4c1d2b4d2d1d2d5e7 10 17 c2c4e7e5h2h4g8f6 b1c3f8b4c3d5f6d5c4d5e8g8g1f3d7d6d1c2 9 -37 c2c4e7e5h2h4g8f6d2d3 c7c6g1f3f6g4e2e3 8 84 d2d3g8f6 c2c4b8c6g1f3e7e5c1g5d7d5c4d5d8d5b1c3d5a5g5f6g7f6 8 -3 d2d3g8f6e2e4 e7e5g2g3b8c6f1g2d7d5e4d5f6d5g1f3f8c5e1g1 13 6 d2d4c7c5d4d5g8f6 b1c3g7g6e2e4d7d6h2h3f8g7g1f3e8g8f1d3e7e6e1g1e6d5 12 71 d2d4c7c5d4d5g8f6b1c3 g7g6e2e4d7d6f1c4f8g7g1f3c8g4h2h3g4f3d1f3b8d7a2a4 13 -74 d2d4c7c5d4d5g8f6b1c3g7g6 e2e4d7d6g1f3f8g7h2h3a7a6a2a4e7e6f1c4e6d5c4d5e8g8 12 77 d2d4d7d5a2a3c7c6 b1c3g8f6g1f3c8f5f3h4e7e6h4f5e6f5e2e3 11 -2 d2d4d7d5a2a3c7c6e2e3 c8f5c2c4e7e6d1b3d8b6b3b6a7b6b1c3b8d7c4d5e6d5 12 5
d2d4d7d5a2a3c7c6e2e3c8f5 c2c4e7e6d1b3d8b6b3b6a7b6f2f3g8f6b1c3f5c2c4d5f6d5 13 3 d2d4d7d5a2a4c8f5 c2c3c7c6g1f3e7e6b1d2h7h6d1b3d8c7a4a5 10 -5 d2d4d7d5a2a4c8f5c1f4 e7e6e2e3f8d6f4d6d8d6c2c3c7c5g1f3g8f6f1b5b8c6e1g1 13 10 d2d4d7d5a2a4c8f5c1f4c7c5 g1f3e7e6e2e3g8f6f1e2f8e7d4c5e7c5 12 -12 d2d4d7d5b1a3e7e6 c2c3b8d7c1f4f8a3b2a3g8f6e2e3c7c5f1d3e8g8a1c1 11 -32 d2d4d7d5b1a3e7e6e2e3 c7c5g1f3g8f6c2c4b8c6f1e2c5d4f3d4 12 39 d2d4d7d5b1c3g8f6 c1f4c8f5e2e3c7c6f1d3e7e6g1f3 12 1 d2d4d7d5b1c3g8f6c1f4 c8f5g1f3c7c6f3h4e7e6e2e3f5g6 13 0 d2d4d7d5b1d2g8f6 g1f3e7e6e2e3f8e7f1e2e8g8e1g1b7b6b2b3c7c5c1b2 11 2 d2d4d7d5b1d2g8f6g1f3 e7e6e2e3b7b6f1d3c8b7e1g1f8e7b2b3e8g8c1b2 10 0 d2d4d7d5b2b3c7c5 e2e3c5d4e3d4b8c6g1f3c8f5f1e2g8f6 11 -9 d2d4d7d5b2b3c7c5e2e3 c5d4e3d4b8c6f1e2g7g6g1f3g8f6e1g1f8g7h2h3 13 19 d2d4d7d5b2b3c7c5e2e3c5d4 e3d4b8c6f1e2g8f6g1f3c8g4e1g1e7e6h2h3g4h5c2c4f8d6 12 -23 d2d4d7d5b2b4e7e5 d4e5f8b4c2c3b4a5g1f3g8e7g2g3e8g8f1g2f8e8e1g1 11 -69
d2d4d7d5b2b4e7e5d4e5 f8b4c1d2d8e7g1f3b8c6d2b4e7b4b1d2b4c3 11 73 d2d4d7d5c1d2c7c5 d4c5g8f6e2e3e7e6b2b4a7a5c2c3b7b6c5b6d8b6 10 -9 d2d4d7d5c1d2c7c5e2e3 c5d4e3d4b8c6f1b5g8f6b1c3 10 16 d2d4d7d5c1d2c7c5e2e3e7e6 c2c4d5c4g1f3g8f6f1c4c5d4e3d4a7a6b1c3b7b5c4b3c8b7 12 -9 d2d4d7d5c1e3c7c5 c2c4g8f6g1f3b8c6b1c3c5d4e3d4d5c4 10 -28 d2d4d7d5c1e3c7c5c2c3 g8f6b1d2b8c6g1f3c8f5d4c5e7e5b2b4f6g4 10 37 d2d4d7d5c1f4e7e6 g1f3f8d6e2e3g8f6b1d2e8g8f1d3c7c5d4c5d6c5e1g1c5d6 12 16 d2d4d7d5c1f4e7e6g1f3 f8d6f4d6c7d6e2e3g8f6f1d3b8c6e1g1 9 -5 d2d4d7d5c1f4e7e6g1f3g8f6 e2e3f8d6b1d2e8g8f1d3b7b6f3e5c8a6 11 12 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2 d8b6g1f3b6b2a1b1b2c3f1b5c5d4e3d4c8f5b1b3 11 0 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6 d1b3c5c4b3c2g7g6b2b3c8f5c2d1f6h5 10 0 d2d4d7d5c1f4g8f6e2e3c7c5d4c5 e7e6b2b4b7b6c5b6d8b6c2c3a7a5b4b5 9 0 d2d4d7d5c1f4g8f6e2e3c7c5g1f3 b8c6f1b5c5d4e3d4c8g4e1g1e7e6h2h3g4h5b1d2f8d6f4d6 11 -6 d2d4d7d5c1g5b8c6g1f3 f7f6g5h4g7g5h4g3h7h5h2h4g5g4 9 13
d2d4d7d5c1h6g8h6 b1c3e7e6d1d2f7f5f2f3 13 -808 d2d4d7d5c1h6g8h6d1d2 h6g4b1c3g4f6e1c1 13 803 d2d4d7d5c1h6g8h6d1d2e7e6 b1c3c7c5d4c5f8c5e1c1e8g8e2e4d5d4c3b5c5b6 13 -837 d2d4d7d5c2c3e7e6 c1f4f8d6f4d6c7d6b1d2g8f6g1f3b8c6e2e3 9 0 d2d4d7d5c2c3e7e6c1f4 g8f6b1d2f8d6e2e3e8g8f1d3c7c5g1f3d6f4e3f4d8b6 13 -8 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4 a2a4c8f5f3e5b8d7e5c4 10 34 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4 c8f5f3h4e7e6e2e3f8b4f1c4e8g8e1g1b8d7h4f5e6f5 12 -21 d2d4d7d5c2c4c7c6g1f3g8f6e2e3 c8f5c4d5c6d5b1c3e7e6d1b3d8b6b3b6a7b6f3e5b8c6 11 -32 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6 f1d3b8d7b1c3f8d6e3e4d5e4c3e4f6e4d3e4e6e5 12 38 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6d1c2 b8d7b2b3f8d6c1b2e8g8f1d3 9 -27 d2d4d7d5c2c4d5c4e2e4 e7e5g1f3f8b4b1c3e5d4f3d4 9 -53 d2d4d7d5c2c4d5c4e2e4e7e5 g1f3f8b4b1c3e5d4f3d4 11 39 d2d4d7d5c2c4d5c4g1f3a7a6e2e3 e7e6f1c4c7c5e1g1g8f6d4c5d8d1f1d1f8c5b1c3 10 -29 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6 f1c4c7c5e1g1e7e6c4b3b7b5 14 27
d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4a7a6 e1g1c7c5a2a4b8c6d1e2c5d4f1d1f8e7e3d4e8g8b1c3c6b4 12 23 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5 b1c3a7a6c4b3b7b5e3e4c5d4f3d4c8b7 11 20 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1 a7a6d1e2b7b5c4d3c5d4a2a4b5a4d3c2f8e7c2a4b8d7 12 -29 d2d4d7d5c2c4e7e5d4e5d5d4g1f3 b8c6g2g3g8e7f1g2e7g6h2h4f8b4c1d2a7a5e1g1 9 -72 d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6 g2g3g8e7e2e3d4e3d1d8c6d8c1e3 10 91 d2d4d7d5c2c4e7e5d4e5g8e7 b1c3c8e6c4d5e7d5e2e4d5c3d1d8e8d8b2c3b8d7 12 70 d2d4d7d5c2c4e7e5d4e5g8e7b1c3 d5d4c3b5e7f5g1f3 9 -23 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6 c4d5e7d5e2e4d5c3d1d8e8d8b2c3b8d7g1f3d8e8f3g5d7e5 13 102 d2d4d7d5c2c4e7e6a2a3d5c4 e2e3b7b5a3a4c7c6a4b5c6b5b2b3g8f6b3c4b5c4f1c4c8b7 10 5 d2d4d7d5c2c4e7e6a2a3d5c4e2e3 b7b5b2b3c7c5g1f3c8b7b3c4b5c4f1c4g8f6e1g1 10 -8 d2d4d7d5c2c4e7e6a2a3d5c4e2e3a7a6 f1c4c7c5g1f3g8f6e1g1b7b5c4e2b8d7d4c5f8c5b2b4 11 15 d2d4d7d5c2c4e7e6a2a4c7c5 e2e3g8f6g1f3f8e7c4d5e6d5d4c5e8g8b2b4f6e4c1b2 12 -8 d2d4d7d5c2c4e7e6a2a4c7c5e2e3 g8f6g1f3f8e7c4d5e6d5d4c5e7c5f1b5b8c6 11 7 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4 e3d4f8b4b1c3g8e7g1f3e8g8c4d5e7d5 13 -16
d2d4d7d5c2c4e7e6b1a3g8f6 e2e3c7c5g1f3b8c6a3c2a7a6b2b3b7b5d4c5f8c5c4b5a6b5 11 -34 d2d4d7d5c2c4e7e6b1a3g8f6e2e3 c7c5g1f3b8c6a3c2f8d6c4d5e6d5d4c5d6c5f1e2 8 25 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7 a1c1h7h6g5h4c7c5d4c5d7c5c4d5e6d5f1d3c5e4e1g1 12 28 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1 h7h6g5h4c7c5d4c5d7c5c4d5e6d5f1d3c8e6f3d4f6e4h4e7 14 -31 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6 g5f6e7f6h2h4b8c6a1c1d5c4f1c4 11 41 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6 g5h4b8d7g1f3e8g8a1c1c7c5c4d5f6d5h4e7d5e7d4c5d7c5 14 26 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4 e8g8g1f3b7b6c4d5f6d5h4e7d5e7f1e2c8b7 13 -17 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4e8g8 g1f3b7b6c4d5f6d5h4e7d8e7c3d5e6d5a1c1c8f5 10 25 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7g1f3 h7h6g5h4f6e4h4e7d8e7c4d5e4c3b2c3e6d5e2e3 10 -19 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6 e2e3h7h6g5h4f8e7f1d3f6e4h4e7d8e7g1e2b8d7d3e4d5e4 14 23 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3 c8f5d1b3d8b6g5f6b6b3a2b3g7f6 9 -21 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6 g5h4e8g8f1d3c7c6h2h3b8d7a1c1 11 39 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4 c7c6f1d3e8g8d1c2f6h5h4e7d8e7g1e2b8d7e1c1 12 -22 d2d4d7d5c2c4e7e6b1d2c7c5 d4c5f8c5e2e3g8f6g1f3e8g8a2a3a7a5c4d5e6d5f1d3 11 -2
d2d4d7d5c2c4e7e6b1d2c7c5e2e3 c5d4e3d4g8f6c4d5f6d5g1f3f8e7f1d3b8c6 14 21 d2d4d7d5c2c4e7e6b2b3c7c5 e2e3c5d4d1d4b8c6d4b2g8f6g1f3f6e4 10 -25 d2d4d7d5c2c4e7e6b2b3c7c5e2e3 c5d4e3d4f8b4c1d2b8c6g1f3g8f6d2b4c6b4f1e2e8g8e1g1 12 16 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4 e3d4d5c4f1c4f8b4c1d2b4d2d1d2g8f6b1c3e8g8g1f3 10 -18 d2d4d7d5c2c4e7e6b2b4d5c4e2e3 b7b5a2a4c7c6c1d2g8f6f1e2a7a6e2f3c8b7g1e2f8e7e3e4 14 223 d2d4d7d5c2c4e7e6c1d2g8f6 e2e3f8e7g1f3e8g8b1c3b7b6c4d5e6d5f1d3c7c5 11 -3 d2d4d7d5c2c4e7e6c1d2g8f6e2e3 f8e7a2a3b8d7g1f3b7b6c4d5 10 4 d2d4d7d5c2c4e7e6c1d2g8f6e2e3c7c5 g1f3a7a6d4c5f8c5c4d5e6d5f1d3b8c6e1g1c8g4 10 -11 d2d4d7d5c2c4e7e6c1e3d5c4 d1a4b8c6a4c4g8h6g1f3h6f5g2g3d8d5c4d5e6d5b1c3f5e3 12 -33 d2d4d7d5c2c4e7e6c1e3d5c4d1a4 b8d7a4c4a7a6g2g3b7b5c4c6 11 28 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7 g2g3g8f6g1f3a7a6a4c4b7b5c4c2c8b7f1g2a8c8 12 -20 d2d4d7d5c2c4e7e6c1f4d5c4 e2e3b7b5a2a4c7c6 9 -21 d2d4d7d5c2c4e7e6c1f4d5c4e2e3 b7b5a2a4c7c6b1c3g8f6a4b5c6b5c3b5f8b4b5c3f6d5d1c2 11 25 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5 b1c3c7c6f1e2g8f6g1f3c8b7 9 -45
d2d4d7d5c2c4e7e6c1g5d8g5 b1c3c7c6g1f3g5e7e2e3g7g6 13 -758 d2d4d7d5c2c4e7e6c1g5d8g5b1c3 g5d8g1f3g8f6g2g3d5c4f1g2f8e7f3e5c7c6e1g1e8g8 14 797 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8 c4d5e6d5g1f3f8d6d1b3c7c6 14 -780 d2d4d7d5c2c4e7e6c1h6g8h6 e2e3g7g6c4d5e6d5f1b5c7c6b5d3f7f5b1c3h6f7 14 -809 d2d4d7d5c2c4e7e6c1h6g8h6b1c3 c7c6c4d5e6d5d1b3a7a6e1c1 14 815 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6 c4d5e6d5d1d2h6g8e1c1g8f6g1f3f8g7 14 -801 d2d4d7d5c2c4e7e6c4c5b7b6 c5b6a7b6b1c3g8f6g1f3f6e4c1d2f8d6e2e3e8g8f1d3e4d2 14 -40 d2d4d7d5c2c4e7e6c4c5b7b6c5b6 a7b6b1c3f8b4c1d2g8f6g1f3e8g8e2e3b8d7 12 54 d2d4d7d5c2c4e7e6c4d5e6d5 b1c3c7c6g1f3g8f6c1f4f8b4e2e3f6e4d1b3 12 15 d2d4d7d5c2c4e7e6c4d5e6d5b1c3 c7c6c1f4g8f6 8 -15 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6 c1f4g8f6e2e3c8f5g1e2b8d7e2g3f5g6f1d3 11 16 d2d4d7d5c2c4e7e6d1a4c8d7 a4c2c7c5d4c5b8a6g1f3g8f6e2e3a8c8f1e2a6c5 11 -44 d2d4d7d5c2c4e7e6d1a4c8d7a4c2 c7c5e2e3b8a6g1f3 10 49 d2d4d7d5c2c4e7e6d1b3c7c5 g1f3c5d4c4d5e6d5f3d4f8c5e2e3b8c6f1b5g8e7e1g1 12 -20
d2d4d7d5c2c4e7e6d1b3c7c5g1f3 b8c6e2e3g8f6d4c5f8c5f1e2e8g8e1g1d8c7b1c3 10 28 d2d4d7d5c2c4e7e6d1c2d5c4 c2c4a7a6g1f3b7b5c4c2c8b7b1d2b8c6 9 4 d2d4d7d5c2c4e7e6d1c2d5c4e2e3 b7b5a2a4a7a6a4b5c8b7b1c3g8f6g1f3a6b5a1a8b7a8c3b5 10 -8 d2d4d7d5c2c4e7e6d1d2d5c4 e2e3b7b5a2a4c7c6a4b5c6b5b2b3a7a5d2c2f8b4c1d2 9 -53 d2d4d7d5c2c4e7e6d1d2d5c4e2e3 b7b5b2b3a7a5b3c4f8b4 8 15 d2d4d7d5c2c4e7e6d1d3c7c5 g1f3g8f6e2e3c5d4e3d4d5c4d3c4a7a6f1e2b7b5 11 -35 d2d4d7d5c2c4e7e6d1d3c7c5g1f3 g8f6e2e3c5d4e3d4d5c4d3c4a7a6f1e2b7b5c4c2c8b7 12 33 d2d4d7d5c2c4e7e6e1d2f8b4 b1c3d5c4d2e1a7a6a2a3b4a5d1a4b8c6e2e3 11 -121 d2d4d7d5c2c4e7e6e1d2f8b4b1c3 d5c4d2e1b7b5 10 147 d2d4d7d5c2c4e7e6e2e3g8f6g1f3 f8e7b1c3e8g8c4d5e6d5f1d3f8e8h2h3b7b6e1g1c8b7b2b3 13 -11 d2d4d7d5c2c4e7e6e2e4d5e4 b1c3f7f5g2g4b8c6c1e3 8 -49 d2d4d7d5c2c4e7e6e2e4d5e4b1c3 b8c6c1e3g8f6g2g3f8e7 11 72 d2d4d7d5c2c4e7e6f2f3c7c5 c4d5e6d5b1c3b8c6e2e3c5d4e3d4f8d6f1d3g8e7 10 -70 d2d4d7d5c2c4e7e6f2f3c7c5c4d5 c5d4e2e4f8c5g1e2g8e7e2d4e6d5d4b3 11 66
d2d4d7d5c2c4e7e6f2f4c7c5 e2e3g8f6g1f3b8c6a2a3c8d7b1c3c5d4 9 -35 d2d4d7d5c2c4e7e6f2f4c7c5e2e3 f8e7b1c3g8f6g1f3e8g8 8 53 d2d4d7d5c2c4e7e6g1f3g8f6 g2g3d5c4d1a4b8c6a4c4c8d7 10 19 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4 d1a4b7b6f1d1c8a6b1c3 10 35 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4f3e5 b8c6g2c6b7c6e5c6d8e8c6e7e8e7d1a4 11 -18 d2d4d7d5c2c4e7e6g1h3c7c5 c4d5e6d5e2e3c5d4e3d4c8h3g2h3b8c6b1c3 11 -30 d2d4d7d5c2c4e7e6g1h3c7c5d4c5 f8c5g2g3g8f6f1g2e8g8c4d5e6d5h3f4d5d4b1d2 11 20 d2d4d7d5c2c4e7e6g1h3c7c5d4c5d5d4 e2e3f8c5e3d4c5d4f1d3g8f6e1g1b8c6b1c3e6e5 10 -31 d2d4d7d5c2c4e7e6g2g3d5c4 f1g2c7c5g1f3b8c6b1a3c5d4a3c4 10 8 d2d4d7d5c2c4e7e6g2g3d5c4g1f3 c7c5d1a4b8c6d4c5f8c5f1g2d8a5a4a5c6a5e1g1 10 7 d2d4d7d5c2c4e7e6g2g4c7c5 f1g2d5c4g1f3g8f6e1g1f6g4b1c3b8c6d4c5d8d1f1d1f8c5 9 -47 d2d4d7d5c2c4e7e6h2h3c7c5 e2e3c5d4e3d4g8f6g1f3f8b4c1d2a7a5c4d5f6d5 13 1 d2d4d7d5c2c4e7e6h2h3c7c5e2e3 g8f6b1c3b8c6g1f3a7a6a2a3 9 -4 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6 g1f3c5d4e3d4f8b4c1d2b4d2b1d2b8c6c4c5d8a5 12 0
d2d4d7d5c2c4e7e6h2h4c7c5 e2e3g8f6g1f3f8e7d4c5e8g8b1c3b8c6a2a3d5c4f1c4d8d1 13 -20 d2d4d7d5c2c4e7e6h2h4c7c5e2e3 b8c6g1f3g8f6b1c3f8d6d4c5d6c5f1e2e8g8e1g1c5b6 12 22 d2d4d7d5d1d2g8f6 e2e3c8f5f1d3e7e6g1f3f8d6c2c4d5c4d3c4 10 -32 d2d4d7d5d1d2g8f6g1f3 c7c5e2e3b8c6f1b5f6e4d2e2g7g6b1d2f8g7d4c5e4c5 9 42 d2d4d7d5d1d3c7c5 d4c5g8f6g1f3e7e6 9 -52 d2d4d7d5d1d3c7c5e2e3 b8c6g1f3g8f6c2c4c5d4e3d4g7g6f1e2f8g7e1g1e8g8b1c3 11 54 d2d4d7d5e1d2g8f6 d2e1g7g6c2c3c7c5g1f3f8g7g2g3e8g8f1g2 9 -68 d2d4d7d5e1d2g8f6c2c3 e7e5d4e5f6g4d2e1f8c5e2e3e8g8g1f3 10 84 d2d4d7d5e1d2g8f6c2c3c7c5 d2e1b8c6g1f3e7e6c1f4c5d4f3d4d8b6d1b3c6d4b3b6d4c2 12 -78 d2d4d7d5e2e3e7e6c2c4g8f6 g1f3f8e7c4d5e6d5f1d3e7d6e1g1e8g8b1c3b8c6 11 8 d2d4d7d5e2e4d5e4 b1c3g8f6f2f3e4f3g1f3c8f5f3e5e7e6 9 -60 d2d4d7d5e2e4d5e4b1c3 g8f6f2f3e4f3g1f3g7g6f1c4f8g7e1g1 10 57 d2d4d7d5f2f3e7e6 b1c3g8f6e2e4c7c5f1b5c8d7b5d7b8d7e4d5 9 -50 d2d4d7d5f2f3e7e6b1c3 c7c5e2e4c5d4d1d4b8c6f1b5c8d7d4f2 11 71
d2d4d7d5f2f4g8f6 g1f3c7c5e2e3b8c6f1b5e7e6b1d2c8d7 10 -45 d2d4d7d5f2f4g8f6g1f3 c8f5e2e3e7e6c2c4c7c6b1c3 12 41 d2d4d7d5g1f3g8f6 c2c4c7c6c4d5c6d5c1f4d8b6 11 24 d2d4d7d5g1f3g8f6c1f4c7c5 e2e3b8c6d4c5e7e6c2c4f8c5b1c3c5b4 11 11 d2d4d7d5g1f3g8f6c1f4c7c5e2e3 b8c6b1d2f6h5d4c5g7g6f1b5f8g7e1g1h5f4e3f4e8g8b5c6 11 -10 d2d4d7d5g1h3c7c5 e2e4d5e4d4d5g8f6b1c3g7g6f1b5c8d7b5d7b8d7h3g5f8g7 11 -41 d2d4d7d5g1h3c7c5e2e4 d5e4d4d5c8h3g2h3f7f5b1c3g7g6f2f3e7e5d5e6d8d1e1d1 13 47 d2d4d7d5g2g3c7c5 f1g2c5d4g1f3g8f6e1g1h7h6d1d4e7e6c2c4b8c6d4d3f8c5 9 -9 d2d4d7d5g2g3c7c5g1f3 c5d4f1g2g8f6e1g1e7e6f3d4e6e5d4b3a7a5c1g5 11 0 d2d4d7d5g2g4c8g4 c2c3e7e6d1b3b8d7c1f4f8d6f4d6c7d6b3b7g8f6b7a6e8g8 13 -216 d2d4d7d5g2g4c8g4c2c4 e7e6f1g2b8c6c4d5e6d5b1c3g8f6g1f3f8e7 10 167 d2d4d7d5h2h3c7c5 e2e3g8f6g1f3e7e6c2c4b8c6b1c3f8d6d4c5d6c5 10 -6 d2d4d7d5h2h3c7c5e2e3 g8f6g1f3e7e6c2c4c5d4e3d4f8b4c1d2b4d2d1d2d5c4f1c4 12 4 d2d4d7d5h2h3c7c5e2e3g8f6 g1f3e7e6f1e2c5d4e3d4f8d6e1g1e8g8c2c3 10 -8
d2d4d7d5h2h4c7c5c2c3 b8c6g1f3g8f6c1f4d8b6d1b3c5c4b3c2g7g6b2b3c4b3 11 29 d2d4d7d6g1f3 g8f6c2c4c8f5b1c3c7c6f3h4f5c8e2e4 9 -54 d2d4d7d6g1f3g8f6 c2c4e7e6b1c3d6d5g2g3d5c4d1a4b8c6a4c4 10 56 d2d4f7f5c1g5 h7h6g5h4g7g5e2e3f8g7h4g3d7d6h2h4g5g4f1d3g8f6g1e2 11 -54 d2d4f7f5c1g5g7g6 b1c3h7h6g5h4f8g7e2e3d7d6g1f3c7c6f1c4d6d5 10 63 d2d4f7f5c1g5g7g6b1c3 f8g7d1d2b8c6e1c1h7h6g5f4d7d6 9 -51 d2d4f7f5g2g3e7e6 f1g2g8f6g1f3f8b4c2c3b4e7c3c4e7b4f3d2 10 62 d2d4f7f5g2g3e7e6c2c4 g8f6f1g2d7d5g1f3c7c6d1b3 12 -52 d2d4f7f5g2g3g8f6f1g2d7d5 c2c4e7e6b1c3c7c6g1f3f8d6c1f4d6f4g3f4d5c4f3e5e8g8 13 41 d2d4f7f5g2g3g8f6f1g2d7d5g1h3 e7e6c2c4f8d6c4d5e6d5c1f4c7c6 12 -36 d2d4f7f5g2g3g8f6f1g2e7e6 g1f3d7d5c2c4f8b4c1d2b4d2d1d2e8g8 10 61 d2d4f7f5g2g3g8f6f1g2e7e6g1h3 d7d5c2c4f8d6e1g1e8g8b1c3c7c6h3f4d5c4e2e4f5e4c3e4 11 -42 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1 b8a6c2c4d7d6b1c3e8g8f1e1c7c6e2e4f5e4c3e4f6e4e1e4 12 -57 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1d7d6 c2c4e8g8b1c3d8e8f1e1a7a5e2e4f6e4f3g5 12 58
d2d4g8f6a2a3d7d5 g1f3e7e6c2c4d5c4d1a4c7c6a4c4b7b5c4c2c8b7e2e4f8e7 11 0 d2d4g8f6a2a3d7d5g1f3 g7g6e2e3f8g7c2c4e8g8c4d5f6d5e3e4d5b6b1c3c7c5d4d5 12 0 d2d4g8f6a2a3d7d5g1f3e7e6 e2e3c7c5f1e2c5d4e3d4f8d6e2d3e8g8 11 5 d2d4g8f6a2a4e7e6 g1f3c7c5e2e3d7d5f1e2f8d6d4c5d6c5c2c4 11 -7 d2d4g8f6a2a4e7e6g1f3 c7c5e2e3b7b6f1d3f8e7c2c3c8b7 11 11 d2d4g8f6a2a4e7e6g1f3c7c5 e2e3b7b6c2c4c8b7b1c3f8e7 11 -6 d2d4g8f6b1a3e7e6 g1f3c7c5e2e3d7d5f1e2c5c4c2c3f8a3 11 -33 d2d4g8f6b1a3e7e6g1f3 c7c5e2e3d7d5f1e2a7a6c2c4 9 33 d2d4g8f6b1c3d7d5 c1f4c8f5e2e3c7c6f1d3e7e6g1f3f8e7d3f5e6f5 12 -3 d2d4g8f6b1c3d7d5g1f3 e7e6c1g5f8e7g5f6e7f6e2e4e8g8f1d3c7c5d4c5f6c3b2c3 11 8 d2d4g8f6b1c3d7d5g1f3e7e6 e2e3f8e7f1d3c7c5b2b3 10 -9 d2d4g8f6b1d2c7c5 e2e3c5d4e3d4b8c6g1f3g7g6f1e2f8g7 12 4 d2d4g8f6b1d2c7c5e2e3 c5d4e3d4g7g6g1f3f8g7f1e2e8g8e1g1d8c7f1e1b8c6h2h3 12 0 d2d4g8f6b2b3d7d5 c1a3c8g4f2f3g4h5g1h3b8c6h3f4e7e5d4e5f8a3b1a3c6e5 13 -10
d2d4g8f6b2b3d7d5c1a3 c8g4h2h3g4h5g1f3b8d7c2c4h5f3g2f3 11 10 d2d4g8f6b2b4d7d5 e2e3c8f5f1d3f5g6c1b2e7e6a2a3 12 -32 d2d4g8f6b2b4d7d5e2e3 c8f5g1f3e7e6a2a3a7a5b4b5c7c5b5c6b8c6c2c4 9 12 d2d4g8f6c1d2c7c5 e2e3c5d4e3d4 10 -2 d2d4g8f6c1d2c7c5d4c5 e7e5d2e3f6g4d1d2b8c6b1c3d8a5a2a3g4e3d2e3f8c5e3d2 12 27 d2d4g8f6c1e3e7e6 g2g3c7c5g1f3d7d5d4c5b8a6 11 -10 d2d4g8f6c1e3e7e6g1f3 f8e7e3f4f6h5f4c1d7d5e2e3h5f6f1e2 8 13 d2d4g8f6c1f4e7e6 e2e3c7c5b1c3c5d4e3d4f8e7a2a3e8g8 11 10 d2d4g8f6c1f4e7e6e2e3 d7d5c2c4c7c5b1c3b8c6g1f3c5d4e3d4 10 -15 d2d4g8f6c1g5d7d5 e2e3c7c5g5f6g7f6d4c5e7e6b2b4a7a5c2c3 12 3 d2d4g8f6c1g5d7d5g1f3 f6e4g5h4f7f6c2c4g7g5h4g3g5g4 10 -1 d2d4g8f6c1h6g7h6 d1d3d7d5d3g3e7e6e2e3c7c5d4c5b8c6f1b5f8c5b5c6b7c6 14 -740 d2d4g8f6c1h6g7h6b1c3 d7d5d1d2b8d7e1c1 14 745 d2d4g8f6c1h6g7h6b1c3d7d5 e2e3f8g7d1d2b8c6e1c1e8g8g1f3c8f5f3e5 14 -742
d2d4g8f6c2c3d7d5g1f3 e7e6g2g3c7c5f1g2c5d4c3d4 12 -2 d2d4g8f6c2c3d7d5g1f3e7e6 c1f4f8d6e2e3d6f4e3f4e8g8b1d2b7b6f1e2c8a6e1g1a6e2 12 12 d2d4g8f6c2c4c7c5d4d5b7b5 g1f3a7a6e2e4f6e4f1d3e4f6e1g1d7d6c4b5 13 57 d2d4g8f6c2c4c7c5d4d5b7b5c4b5 a7a6b5b6e7e6b1c3d8b6e2e4e6d5e4e5f6e4d1d5 13 -57 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6 b5a6e7e6b1c3e6d5c3d5b8a6c1g5c8b7g5f6g7f6e2e4 11 51 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6 e2e4g7g6h2h3f8g7f1d3e8g8g1f3f8e8 12 88 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3 g7g6c1f4f8g7f3d2b8a6h2h3e8g8 10 -68 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6 h2h3f8g7e2e4e8g8f1d3b8d7a2a4f6h5g2g4h5f6c1f4f6e8 10 88 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6 e2e4d7d6c1f4e6d5e4d5f8g7 8 64 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4 d7d6d1a4c8d7a4b3e6d5c4d5d7c8g1f3f8g7f1b5b8d7 10 -61 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6 g1f3e6d5c4d5f8g7f1d3a7a6e1g1e8g8a2a4 12 71 d2d4g8f6c2c4e7e6b1c3f8b4a2a3 b4c3b2c3d7d5c4d5e6d5c1g5h7h6 8 -19 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3 d7d5c4d5e6d5g1e2f8e8e1g1b8c6e2f4 11 -11 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5 c4d5e6d5g1e2f8e8e1g1b4f8d1c2b7b6 13 10
d2d4g8f6c2c4e7e6c1e3d7d5 c4d5f6d5e3d2c7c5d4c5f8c5b1c3e8g8e2e3b7b6c3d5d8d5 14 -14 d2d4g8f6c2c4e7e6c1e3d7d5c4d5 f6d5e3d2c7c5g1f3d8b6b1c3c5d4c3a4b6d6f3d4f8e7e2e4 13 22 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5 e3d2c7c5g1f3c5d4f3d4f8c5e2e3c5d4e3d4 11 -23 d2d4g8f6c2c4e7e6c1f4f8b4 b1d2c7c5a2a3b4d2d1d2c5d4d2d4 9 15 d2d4g8f6c2c4e7e6c1f4f8b4b1c3 c7c5g1f3d7d5e2e3c5d4e3d4e8g8a2a3b4c3b2c3b8c6 10 -2 d2d4g8f6c2c4e7e6c1f4f8b4b1c3d7d5 c4d5f6d5f4d2c7c5c3d5b4d2d1d2d8d5d4c5d5c5 10 13 d2d4g8f6c2c4e7e6c1g5h7h6 g5f6d8f6e2e3c7c5b1c3c5d4e3d4b8c6g1f3 9 8 d2d4g8f6c2c4e7e6c1g5h7h6g5h4 c7c5e2e3c5d4e3d4f8b4b1c3b4c3b2c3 10 -4 d2d4g8f6c2c4e7e6c1h6g7h6 b1c3f8g7e2e4d7d6g1f3b8c6f1e2e8g8e1g1g8h8e2d3 14 -744 d2d4g8f6c2c4e7e6c1h6g7h6b1c3 d7d5g1f3f8g7e2e3e8g8f1d3c7c6 14 737 d2d4g8f6c2c4e7e6c1h6g7h6b1c3c7c5 e2e4c5d4d1d4d7d6e1c1e6e5d4d3f8e7c1b1 15 -717 d2d4g8f6c2c4e7e6d1a4c7c5 e2e3b8c6g1f3d7d5c4d5f6d5d4c5f8c5c1d2c8d7 10 -22 d2d4g8f6c2c4e7e6d1a4c7c5e2e3 c5d4e3d4f8e7b1c3e8g8f1e2d7d5c4d5f6d5 14 18 d2d4g8f6c2c4e7e6d1b3d7d5 g1f3f8e7e2e3e8g8f1e2c7c5e1g1d5c4b3c4c5d4f1d1 14 -15
d2d4g8f6c2c4e7e6d1b3d7d5g1f3 c7c5e2e3b8c6c1d2a7a6d4c5f8c5f1e2e8g8e1g1d8e7d2c3 13 21 d2d4g8f6c2c4e7e6d1c2c7c5 e2e3b8c6g1f3c5d4e3d4f8e7c1e3 12 -4 d2d4g8f6c2c4e7e6d1c2c7c5e2e3 c5d4e3d4f8b4b1c3d7d5g1f3 11 1 d2d4g8f6c2c4e7e6d1d2d7d5 e2e3c7c5g1f3b8c6b1c3c5d4e3d4f8b4a2a3b4c3d2c3e8g8 13 -19 d2d4g8f6c2c4e7e6d1d2d7d5e2e3 f8e7g1f3e8g8f1d3c7c5e1g1d5c4d3c4c5d4 10 25 d2d4g8f6c2c4e7e6d1d3d7d5 g1f3c7c5e2e3c5d4e3d4d5c4d3c4f8e7f1e2e8g8e1g1 13 -23 d2d4g8f6c2c4e7e6d1d3d7d5e2e3 c7c5g1f3c5d4e3d4d5c4d3c4a7a6f1e2f8e7e1g1e8g8c4d3 14 34 d2d4g8f6c2c4e7e6d1d3d7d5e2e3c7c5 g1f3c5d4e3d4d5c4d3c4a7a6f1e2b7b5c4c2f8b4b1c3c8b7 13 -26 d2d4g8f6c2c4e7e6e1d2f8b4 d2c2d7d5a2a3b4e7b1c3c7c5e2e3e8g8g1f3a7a5 11 -165 d2d4g8f6c2c4e7e6e1d2f8b4d2c2 d7d5a2a3b4e7e2e3c7c5b1c3c5d4e3d4e8g8g1f3b8c6 13 180 d2d4g8f6c2c4e7e6g1f3d7d5 b1c3b8d7d1c2f8e7e2e4d5e4c3e4f6e4c2e4 11 20 d2d4g8f6c2c4e7e6g1f3d7d5g2g3 f8b4c1d2a7a5f1g2d5c4e1g1e8g8 8 -22 d2d4g8f6c2c4e7e6g1h3d7d5 e2e3c7c5c4d5f6d5d4c5f8c5f1e2b8c6 10 -24 d2d4g8f6c2c4e7e6g1h3d7d5c4d5 e6d5g2g3f8b4b1c3e8g8a2a3b4a5b2b4 12 16
d2d4g8f6c2c4e7e6g2g3d7d5 f1g2f8e7g1f3b8d7d1c2 10 17 d2d4g8f6c2c4e7e6g2g3d7d5f1g2 d5c4g1f3f8b4b1c3e8g8 8 -12 d2d4g8f6c2c4g7g6b1c3d7d5 c1g5c7c6c4d5c6d5e2e3f8g7f1d3 9 47 d2d4g8f6c2c4g7g6b1c3d7d5g1f3 f8g7c1g5f6e4c4d5e4g5f3g5e7e5g5f3e5d4f3d4e8g8e2e3 11 -24 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6f1e2 e7e5d4e5d6e5d1d8e8d8c1e3b8c6g1f3d8e8 10 -52 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4 b8d7f1e2e7e5d4e5d6e5f4e3c7c6h2h3f8e8 9 -36 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4c8g4 f1e2f6d7h2h4g4f3e2f3b8c6f4e3e7e5d4d5c6d4 10 39 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5 d4d5b8a6c1e3f6g4e3g5f7f6g5h4g8h8f3d2g4h6 10 61 d2d4g8f6c2c4g7g6g1f3f8g7 b1c3d7d5d1a4c8d7a4b3d5c4b3c4d7c6 9 26 d2d4g8f6c2c4g7g6g1f3f8g7b1c3 d7d5c1f4d5c4e2e4f6h5f4e5f7f6 11 -35 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5 c1g5c7c6e2e3f6e4g5h4g7f6h4f6e7f6d1b3 9 41 d2d4g8f6c2c4g7g6g2g3c7c6f1g2 d7d5g1f3f8g7c4d5c6d5c1f4b8c6 12 -18 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5 c4d5c6d5g1f3f8g7b1c3c8f5e1g1 12 28 d2d4g8f6d1d2d7d5 e2e3c7c5g1f3b8c6f1b5e7e6e1g1f8d6c2c4e8g8d4c5 11 -34
d2d4g8f6d1d2d7d5e2e3 c7c5g1f3b8c6f1b5f6e4d2e2c8g4b1d2a8c8d4c5 12 37 d2d4g8f6d1d2d7d5e2e3c7c5 g1f3b8c6f1b5a7a6b5c6b7c6c2c4f6e4 9 -37 d2d4g8f6d1d3d7d5 c2c4c7c5c4d5c5d4d3d4b8c6d4a4f6d5 10 -31 d2d4g8f6d1d3d7d5e2e3 c7c5g1f3b8c6c2c4c5d4e3d4g7g6f1e2f8g7e1g1e8g8b1c3 12 54 d2d4g8f6d4d5e7e6 d5e6f7e6e2e3b8c6f1e2f8d6g1f3 13 -19 d2d4g8f6d4d5e7e6d5e6 f7e6g1f3b8c6c1f4d7d5e2e3f8d6f4d6d8d6b1c3e8g8 11 30 d2d4g8f6e1d2c7c5 e2e3d7d5d2e1b8c6g1f3c8g4f1e2e7e6b1d2 10 -61 d2d4g8f6e1d2c7c5e2e3 b8c6d2e1d7d5g1f3c8g4f1b5d8a5b1c3e7e6b5c6b7c6 9 73 d2d4g8f6e2e3e7e6 g1f3d7d5f1e2c7c5e1g1b8c6a2a3c5d4e3d4f8d6e2d3 12 12 d2d4g8f6e2e4f6e4 f1d3e4f6c2c4g7g6g1f3f8g7e1g1e8g8 12 -71 d2d4g8f6e2e4f6e4g1f3 g7g6f1d3e4f6e1g1f8g7c2c4e8g8b1c3d7d6h2h3e7e6f1e1 14 71 d2d4g8f6f2f3d7d5 b1c3c7c5e2e4e7e6d4c5f8c5e4e5d8b6 11 -43 d2d4g8f6f2f3d7d5b1c3 e7e6e2e4c7c5c1e3c5d4d1d4b8c6f1b5c8d7b5c6b7c6d4d2 12 50 d2d4g8f6f2f4d7d5 g1f3c8f5c2c4e7e6e2e3c7c5b1c3b8c6c4d5e6d5 9 -45
d2d4g8f6f2f4d7d5g1f3 c7c5e2e3b8c6f1b5c5d4e3d4d8b6b1c3 12 41 d2d4g8f6g1f3d7d5 c2c4e7e6b1c3a7a6c4c5b7b6c5b6c7b6c1f4b6b5 9 18 d2d4g8f6g1f3d7d5c2c4d5c4 e2e3c7c5f1c4e7e6e1g1c5d4e3d4f8e7b1c3e8g8 11 37 d2d4g8f6g1f3g7g6c1f4f8g7b1c3 d7d5e2e3f6h5f4g5c7c6f1e2d8b6c3a4b6a5c2c3h7h6 12 -11 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5 e2e3f6h5f4g5c7c6h2h3 10 14 d2d4g8f6g1f3g7g6c1f4f8g7b1d2 d7d6e2e4e8g8f1e2c7c5d4c5f6h5f4e3g7b2c5d6d8d6 12 -16 d2d4g8f6g1f3g7g6c1f4f8g7b1d2f6h5 f4e5f7f6e5g3d7d6g3h4e8g8e2e3d8e8h2h3 9 14 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5 c2c3d8b6b1a3d7d6a3c4b6c6f1d3e8g8e1g1b8d7 10 -1 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5f1e2 d7d6h2h3d8b6b1c3b6b2 9 2 d2d4g8f6g1f3g7g6c2c4 f8g7b1c3d7d5c4d5f6d5e2e4d5c3b2c3c7c5a1b1 14 -32 d2d4g8f6g1f3g7g6c2c4f8g7 b1c3e8g8e2e4d7d6c1e3e7e5d4d5f6g4e3g5f7f6 10 52 d2d4g8f6g1h3d7d5 h3f4c7c5e2e3b8c6f1b5c8f5e1g1e7e6c2c4d5c4b5c6b7c6 12 -55 d2d4g8f6g1h3d7d5h3g5 c7c5e2e3b8c6f1b5d8c7c2c4 12 61 d2d4g8f6g2g3d7d5 g1f3c7c5f1g2c5d4e1g1e7e6f3d4e6e5d4b3a7a5c1g5a5a4 13 3
d2d4g8f6g2g3d7d5g1f3 c7c5d4c5e7e6f1g2f8c5c2c4b8c6e1g1h7h6c4d5e6d5b1c3 14 -5 d2d4g8f6g2g4f6g4 e2e4d7d5h2h3g4f6e4e5f6d7g1f3c7c5e5e6f7e6f3g5c5d4 11 -77 d2d4g8f6g2g4f6g4e2e4 d7d6h2h3g4f6b1c3c7c6c1e3g7g6d1d2f8g7 10 79 d2d4g8f6h2h3d7d5 e2e3e7e6c2c4c7c5g1f3c5d4e3d4f8b4c1d2b4d2d1d2d5c4 14 -2 d2d4g8f6h2h3d7d5g1f3 c7c5e2e3b8c6c2c4c5d4e3d4g7g6c4d5f6d5b1c3f8g7 10 2 d2d4g8f6h2h4d7d5 c1f4c7c5c2c3e7e6e2e3f8d6f1b5b8c6f4d6d8d6g1f3 11 -14 d2d4g8f6h2h4d7d5c2c3 c7c5g1f3b8c6c1f4c5d4f3d4 10 27 e2e3d7d5 c2c4e7e6d2d4f8b4b1c3g8f6c4d5e6d5f1d3e8g8 13 11 e2e3d7d5d2d4e7e6 g1f3c7c5b2b3g8f6f1d3b7b6c1b2c8b7e1g1f8e7b1d2b8c6 13 13 e2e4b8c6d2d4 d7d5e4d5d8d5g1f3c8g4b1c3d5h5 12 -27 e2e4b8c6d2d4d7d5 e4e5c8f5g1f3e7e6c2c3g8e7f3h4 8 63 e2e4c7c5a2a3g7g6 g1f3f8g7b1c3b8c6f1b5c6d4f3d4c5d4c3e2a7a6 10 -3 e2e4c7c5a2a3g7g6g1f3 f8g7f1c4b8c6e1g1d7d6h2h3 12 11 e2e4c7c5a2a4b8c6 f1b5d7d5d1e2g8f6d2d3d8c7b5c6b7c6e4e5 11 3
e2e4c7c5a2a4b8c6f1b5 g7g6g1f3f8g7b1c3a7a6b5c6b7c6e4e5d7d6 9 -6 e2e4c7c5a2a4b8c6f1b5g8f6 d2d3e7e5g1f3d7d6h2h3a7a6 9 9 e2e4c7c5b1a3d7d6 c2c3g8f6g2g3b8c6f1g2e7e5d2d3c8e6 10 -12 e2e4c7c5b1a3d7d6g2g3 b8c6f1g2g7g6g1e2f8g7e1g1h7h5h2h3a8b8a3c4 13 8 e2e4c7c5b1c3b8c6g1e2 g8f6d2d4c5d4e2d4e7e5d4b3f8b4c1g5e8g8 10 -3 e2e4c7c5b1c3b8c6g1f3 g7g6d2d4c5d4f3d4f8g7d4c6b7c6f1c4d7d6e1g1g8h6 12 -16 e2e4c7c5b1c3b8c6g1f3e7e5 f1c4d7d6e1g1f8e7c3d5 9 23 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3 a8b8a2a4d7d6g1e2a7a6c3d5e7e6d5e3g8f6e1g1 12 6 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6 g1e2a8b8a2a4a7a6e1g1b7b5a4b5a6b5c3d5e7e6d5e3g8f6 13 -2 e2e4c7c5b1c3b8c6g2g3g7g6g1e2 f8g7f1g2a8b8a2a4e7e6e1g1d7d6d2d3b7b6 11 13 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7 a2a4d7d6d2d3g8f6f1g2c8d7h2h3e8g8e1g1 11 -1 e2e4c7c5b2b3b8c6 g1f3g7g6c1b2g8f6e4e5f6h5f1b5f8g7b5c6d7c6 10 1 e2e4c7c5b2b3b8c6f1b5 c6d4b1c3d4b5c3b5a7a6b5c3b7b5d2d3e7e6g1f3c8b7 11 22 e2e4c7c5b2b4c5b4 a2a3e7e6a3b4f8b4c2c3b4e7 12 -35
e2e4c7c5b2b4c5b4a2a3 e7e5g1f3b8c6c1b2g8f6 10 39 e2e4c7c5c2c3g8f6 e4e5f6d5d2d4e7e6g1f3c5d4c3d4d7d6f1b5c8d7 10 26 e2e4c7c5c2c3g8f6e4e5 f6d5d2d4c5d4c3d4d7d6 11 -24 e2e4c7c5c2c3g8f6e4e5f6d5 g1f3d7d6d2d4c5d4c3d4d6e5f3e5e7e6f1b5c8d7 11 17 e2e4c7c5c2c4d7d6 g1e2e7e5d2d3b8c6c1e3f8e7b1c3c8e6d1d2 10 0 e2e4c7c5c2c4d7d6g1f3 e7e5b1c3b8c6d2d3g7g6h2h4 9 24 e2e4c7c5d1e2b8c6 g1f3e7e5g2g3f8e7f1g2g8f6d2d3 10 -18 e2e4c7c5d1e2b8c6d2d3 g8f6g2g3d7d5f1g2c6d4e2d1c8g4f2f3g4h5g3g4h5g6 12 32 e2e4c7c5d1e2b8c6d2d3g7g6 g2g3f8g7f1g2g8f6g1f3e7e5e1g1d7d6 10 -37 e2e4c7c5d1f3b8c6 c2c3g8f6f1b5d8b6b1a3c6e5 9 -54 e2e4c7c5d1f3b8c6c2c3 g8f6f1b5e7e5g1e2f8e7d2d3e8g8h2h3d8b6b5c6b6c6 11 61 e2e4c7c5d1f3b8c6c2c3a7a6 g1e2g8f6d2d4c5d4c3d4d7d5 9 -34 e2e4c7c5d1g4g8f6 g4h4b8c6g1f3e7e5f1c4f8e7e1g1d7d6 11 -82 e2e4c7c5d1g4g8f6g4e2 b8c6d2d3g7g6g1f3d7d5g2g3 10 66
e2e4c7c5d1h5d7d6 f1b5b8c6d2d3c8d7h5d1d8a5b1c3 11 -20 e2e4c7c5d1h5d7d6f1c4 g7g6h5e2f8g7c2c3b8c6g1f3g8f6d2d4c5d4f3d4e8g8e1g1 14 30 e2e4c7c5d1h5d7d6f1c4g7g6 h5e2b8c6g1f3f8g7e1g1c8g4c2c3c6e5d2d4e5f3g2f3 11 -36 e2e4c7c5d2d3b8c6 g2g3g8f6c2c4g7g6f1g2d7d6g1e2f8g7e1g1e8g8 13 -8 e2e4c7c5d2d3b8c6g2g3g7g6 f1g2d7d6g1e2f8g7a2a4e7e5b1a3g8e7e1g1e8g8c1g5 13 -3 e2e4c7c5d2d4c5d4 g1f3e7e5c2c3b8c6c3d4e5d4f3d4g8f6b1c3f8b4d4c6d7c6 11 12 e2e4c7c5d2d4c5d4g1f3 e7e5c2c3g8f6c3d4f6e4d4e5d7d5 10 -10 e2e4c7c5e1e2g8f6 b1c3e7e6e2e1b8c6g1f3d7d5e4d5e6d5f1b5 9 -58 e2e4c7c5e1e2g8f6b1c3 e7e6e2e1b8c6g1f3d7d5e4d5e6d5d2d4c5c4 12 68 e2e4c7c5e1e2g8f6b1c3b8c6 e2e1e7e6f1b5c6d4e4e5f6d5c3d5d4b5 11 -69 e2e4c7c5e4e5b8c6 g1f3e7e6f1b5g8e7e1g1a7a6b5c6e7c6d2d3b7b6b1c3 11 -24 e2e4c7c5e4e5b8c6g1f3 d8c7b1a3c6e5a3b5e5f3d1f3c7b8d2d4c5d4 9 47 e2e4c7c5f1a6b8a6 g1f3d7d6e1g1e7e5c2c3f8e7d1a4d8d7a4c4g7g6 14 -772 e2e4c7c5f1a6b8a6g1f3 g7g6d2d4f8g7e1g1d7d6c2c3c5d4c3d4g8f6e4e5f6d5d1b3 14 751
e2e4c7c5f1a6b8a6g1f3g7g6 d2d4f8g7c2c3d7d6e1g1 13 -766 e2e4c7c5f1b5a7a6 b5e2b8c6g1f3g8f6b1c3e7e5d2d3d7d5e4d5f6d5c3d5d8d5 11 -19 e2e4c7c5f1b5a7a6b5e2b8c6 g1f3e7e5e1g1g8f6b1c3d7d6d2d3f8e7c3d5f6d5e4d5c6d4 12 -5 e2e4c7c5f1c4e7e6 g1f3g8f6b1c3d7d5c4b5b8c6b5c6b7c6e4e5f6d7e1g1c8a6 10 4 e2e4c7c5f1c4e7e6g1f3 a7a6c4b3b7b5d2d3c8b7 10 -6 e2e4c7c5f1d3g7g6 g1f3f8g7e1g1g8f6f1e1b8c6d3b5e8g8b5c6b7c6e4e5f6d5 14 -7 e2e4c7c5f1d3g7g6g1f3 f8g7c2c3b8c6d3c2d7d5e4d5d8d5e1g1 11 1 e2e4c7c5f1e2b8c6 g1f3e7e5e2c4g8f6b1c3a7a6e1g1f8e7 10 11 e2e4c7c5f1e2b8c6g1f3 g8f6b1c3e7e5e1g1d7d6e2c4f8e7d2d3e8g8h2h3h7h6c3d5 12 -5 e2e4c7c5f1e2b8c6g1f3g8f6 b1c3e7e6d2d4d7d5e4d5e6d5c1e3c5c4f3e5 10 12 e2e4c7c5f2f3e7e6 g1h3b8c6h3f2a7a6 9 -53 e2e4c7c5f2f3e7e6f3f4 d7d5d2d3b8c6g1f3g8h6c2c3f8e7g2g3e8g8f1g2a8b8 11 37 e2e4c7c5f2f4e7e6 g1f3d7d5f1b5b8d7e4d5e6d5d1e2f8e7e1g1 9 -9 e2e4c7c5f2f4e7e6g1f3 b8c6c2c4g8h6b1c3f8e7d2d4c5d4f3d4 12 4
e2e4c7c5g1e2g8f6 b1c3e7e5e2g3h7h5f1c4h5h4g3f1 11 8 e2e4c7c5g1e2g8f6b1c3 d7d5c3d5f6d5e4d5d8d5d2d4b8c6d4c5d5c5e2c3c5e5c1e3 10 -12 e2e4c7c5g1f3b8c6d2d4c5d4f3d4e7e6 c1f4d7d6 9 65 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6 b1c3f8g7c1e3g8f6d4c6b7c6 11 48 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3 g8f6b1c3f8g7f2f3d7d5e4d5f6d5d4c6g7c3b2c3b7c6 10 -14 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6 b1c3f8g7d4c6b7c6e4e5f6g8f2f4d7d6d1d2g8h6e1c1h6f5 12 30 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3 g8f6b1c3f6g4d1g4c6d4g4d1d4c6d1d2d7d6f1e2d8a5e1g1 10 -43 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6 b1c3c6d4e3d4d7d6 10 51 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6 c1g5a7a6b5a3b7b5g5f6g7f6c3d5f8g7f1d3c6e7d5e7d8e7 10 28 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5 a7a6g5f6g7f6b5a3b7b5c3d5f6f5e4f5c8f5c2c3f5e6a3c2 14 -27 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6 b5a3b7b5g5f6g7f6c3d5f8g7f1d3c6e7d5e7d8e7c2c3 12 32 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6 e1g1f8g7f1e1g8f6e4e5f6d5c2c4d5c7b1c3e8g8d2d4c5d4 14 28 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1 f8g7f1e1e7e5c2c3g8e7d2d4c5d4c3d4e5d4f3d4e8g8c1f4 13 -18 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7 f1e1d8c7c2c3d7d6h2h3g8f6e4e5f6d5e5d6c7d6 11 21
e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3 g8f6d2d3f8g7e1g1f6h5a2a4a7a5f1e1 8 -38 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7 d2d3e7e5a2a4b7b6 9 47 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7a2a4 e7e5d2d3a7a5b1d2d8c7b2b3b7b6d2c4 10 -44 e2e4c7c5g1f3b8c6f1b5g7g6e1g1 f8g7f1e1d7d6h2h3e7e5c2c3g8e7d2d4e5d4 10 -41 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7 a2a4d7d6d2d4c5d4f3d4c8d7c1e3 9 23 e2e4c7c5g1f3d7d6a2a3g8f6 b1c3g7g6d2d4c5d4f3d4f8g7c1e3e8g8f2f3b8c6d1d2d6d5 13 13 e2e4c7c5g1f3d7d6a2a3g8f6b1c3a7a6 d2d4c5d4f3d4c8d7 10 31 e2e4c7c5g1f3d7d6a2a4g8f6 b1c3g7g6d2d4c5d4f3d4a7a6f1c4 12 21 e2e4c7c5g1f3d7d6a2a4g8f6b1c3 a7a6h2h3e7e6d2d4c5d4f3d4f8e7c1e3e8g8 11 -25 e2e4c7c5g1f3d7d6b1a3g8f6 f1b5c8d7d2d3 10 -17 e2e4c7c5g1f3d7d6b1a3g8f6e4e5 d6e5f3e5a7a6f1e2e7e6e2f3d8c7d1e2f8e7a3c4 12 16 e2e4c7c5g1f3d7d6b1c3e7e5 f1c4h7h6h2h3c8e6c3d5g8f6d2d3f6d5e4d5 11 26 e2e4c7c5g1f3d7d6b1c3e7e5f1c4 f8e7d2d3g8f6h2h3b8c6 10 -29 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7 h2h3g8f6d2d3e8g8a2a4b8c6e1g1c8e6 9 29
e2e4c7c5g1f3d7d6b2b3g8f6 b1c3g7g6d2d4c5d4f3d4f8g7c1b2b8c6d1d2 10 -13 e2e4c7c5g1f3d7d6b2b3g8f6e4e5 d6e5c1b2e5e4f3e5a7a6f2f4g7g6f1c4e7e6e1g1 10 84 e2e4c7c5g1f3d7d6b2b4c5b4 d2d4g8f6f1d3g7g6a2a3b4a3h2h3 12 -8 e2e4c7c5g1f3d7d6b2b4c5b4d2d4 g8f6f1d3g7g6a2a3b4a3e4e5d6e5d4e5f6d5e1g1b8c6 11 4 e2e4c7c5g1f3d7d6c2c3g8f6 d1c2d8c7f1c4e7e6e1g1d6d5e4d5e6d5c4b5b8c6d2d4 10 18 e2e4c7c5g1f3d7d6c2c3g8f6f1d3 g7g6d3c2f8g7h2h3e7e5d2d4e5d4c3d4c5d4f3d4b8c6b1c3 11 -24 e2e4c7c5g1f3d7d6c2c4e7e5 b1c3b8c6d2d3g7g6f1e2f8g7c3d5g8e7h2h4h7h6h4h5g6g5 12 0 e2e4c7c5g1f3d7d6c2c4e7e5d2d3 b8c6b1c3g7g6g2g3f8g7f1g2a8b8e1g1 11 1 e2e4c7c5g1f3d7d6d1e2b8c6 g2g3g8f6f1g2g7g6c2c3e7e5d2d3f8g7c1g5 10 -23 e2e4c7c5g1f3d7d6d1e2b8c6g2g3 g7g6d2d3f8g7c2c3g8f6f1g2e8g8e1g1b7b5 12 36 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6 f1g2e7e5e1g1f8g7c2c3g8e7f1d1e8g8b1a3 9 -25 e2e4c7c5g1f3d7d6d2d3e7e5 g2g3g8f6f1g2b8c6b1c3f8e7c3d5f6d5e4d5c6b4f3d2b4a6 12 4 e2e4c7c5g1f3d7d6d2d3e7e5g2g3 g7g6f1g2f8g7a2a4b8c6f3d2c8e6 13 -1 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5 d4b3f8e7f2f3c8e6d1d2b8d7e1c1b7b5c1b1 11 36
e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3 c8e6d1d2f8e7e1c1b8d7f2f3 9 -39 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3f6g4 e3g5h7h6g5h4g7g5h4g3 10 58 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3 e7e5d4b3f8e7c1e3e8g8d1d2c8e6e1c1b7b5c3d5f6d5e4d5 11 -24 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3 b8c6f2f3e7e5d4c6b7c6f1c4f8e7d1d2c8e6c4e6f7e6 10 -73 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3b8c6 f2f3f8g7d1d2d6d5d4c6b7c6e1c1e8g8 10 60 e2e4c7c5g1f3d7d6d2d4g8f6 b1c3c5d4d1d4b8c6f1b5e7e5d4d3f8e7c1g5 11 42 e2e4c7c5g1f3d7d6e1e2g8f6 b1c3c8g4e2e1b8c6f1b5a7a6b5c6b7c6 9 -43 e2e4c7c5g1f3d7d6e1e2g8f6b1c3 a7a6e2e1e7e6g2g3b7b5f1g2c8b7d2d3 12 47 e2e4c7c5g1f3d7d6e4e5d6e5 f3e5a7a6b1c3g8f6f1e2g7g6e1g1f8g7f1e1f6d7e5d7c8d7 10 10 e2e4c7c5g1f3d7d6e4e5d6e5f3e5 a7a6d1f3g8f6b1c3e7e6c3e4 10 1 e2e4c7c5g1f3d7d6f1a6b8a6 c2c3c8d7e1g1g8f6d2d4c5d4 13 -724 e2e4c7c5g1f3d7d6f1a6b8a6c2c3 d8c7d2d4e7e5b1a3c8d7e1g1f8e7d4e5d6e5a3c4f7f6d1d5 13 714 e2e4c7c5g1f3d7d6f1a6b8a6c2c3g7g6 e1g1f8g7d2d4c8d7f1e1a8c8e4e5d6e5d4e5g8h6d1e2e8g8 13 -751 e2e4c7c5g1f3d7d6f1b5b8d7d2d4 c5d4d1d4e7e5d4d3g8f6c2c4a7a6b5d7c8d7e1g1 10 -14
e2e4c7c5g1f3d7d6f1c4g8f6 b1c3e7e6d2d4c5d4f3d4f8e7c1e3e8g8e1g1b8c6 12 14 e2e4c7c5g1f3d7d6f1c4g8f6b1c3 e7e6d2d4c5d4f3d4a7a6a2a4f8e7e1g1e8g8c1e3b8d7 11 -19 e2e4c7c5g1f3d7d6f1d3g7g6 c2c3g8f6e1g1b8c6 12 16 e2e4c7c5g1f3d7d6f1d3g7g6e1g1 g8f6d3b5c8d7b5d7d8d7f1e1b8c6c2c3 11 -4 e2e4c7c5g1f3d7d6f1e2g8f6 b1c3e7e5e2c4f8e7d2d3b8c6 11 16 e2e4c7c5g1f3d7d6f1e2g8f6b1c3 e7e5e2c4f8e7e1g1b8c6d2d3h7h6h2h3e8g8f3d2a7a6 11 -12 e2e4c7c5g1f3d7d6f3d4c5d4 c2c3b8c6f1b5c8d7c3d4 14 -718 e2e4c7c5g1f3d7d6f3d4c5d4c2c3 d6d5d1a4c8d7a4d4d5e4d4e4b8c6f1b5 14 715 e2e4c7c5g1f3d7d6f3d4c5d4c2c3e7e6 c3d4d6d5e4e5b8c6f1b5c8d7 14 -699 e2e4c7c5g1f3d7d6f3e5d6e5 d1h5d8c7b1c3b8c6f1b5g8f6h5g5a7a6b5c6b7c6 14 -764 e2e4c7c5g1f3d7d6f3e5d6e5f1c4 g8f6e1g1e7e6b1c3f8e7f2f4e5f4f1f4b8c6f4f2 13 765 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6 d2d3b8c6e1g1g8f6c1e3f6d7b1c3 13 -749 e2e4c7c5g1f3d7d6f3g1g8f6 b1c3a7a6g1f3e7e6d2d4c5d4f3d4b7b5f1d3c8b7 13 -35 e2e4c7c5g1f3d7d6f3g5g8f6 f1b5c8d7b5d7d8d7d2d3h7h6g5f3e7e6e1g1 10 -20
e2e4c7c5g1f3d7d6f3g5g8f6b1c3 b8c6f2f4e7e6f1e2f8e7e1g1e8g8d2d3d6d5 10 25 e2e4c7c5g1f3d7d6f3g5g8f6b1c3e7e6 g5f3f8e7g2g3d6d5e4d5e6d5d2d4 10 -29 e2e4c7c5g1f3d7d6f3h4g8f6 d2d3g7g6g2g3b7b5c2c3f8g7f1g2e8g8e1g1 13 -29 e2e4c7c5g1f3d7d6f3h4g8f6d2d3 b8c6g2g3d6d5e4d5f6d5f1g2g7g6b1d2f8g7 11 34 e2e4c7c5g1f3d7d6g2g3g8f6 b1c3e7e5d2d3b8c6f1g2f8e7h2h3 10 1 e2e4c7c5g1f3d7d6g2g3g8f6b1c3 b8c6d2d4c8g4d4d5c6d4f1g2g7g6h2h3g4f3g2f3d4f3d1f3 13 -8 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6 d2d4c5d4f3d4g7g6f2f3c6d4d1d4f8g7c1e3e8g8d4d2c8e6 12 3 e2e4c7c5g1f3d7d6g2g4c8g4 f1e2g8f6d2d4g4f3e2f3c5d4d1d4b8c6 10 -236 e2e4c7c5g1f3d7d6g2g4c8g4h2h3 g4h5c2c3g8f6d2d3g7g6c1e3f8g7b1d2e8g8f1e2b8c6f3h2 13 258 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5 d2d4c5d4f1e2b8c6f3d4h5e2d4e2g8f6b1c3g7g6c1e3f8g7 14 -261 e2e4c7c5g1f3d7d6h1g1g8f6 b1c3b8c6g1h1c8d7d2d4c5d4 13 -8 e2e4c7c5g1f3d7d6h1g1g8f6b1c3 g7g6d2d4c5d4d1d4 11 51 e2e4c7c5g1f3d7d6h2h3g8f6 b1c3a7a6d2d4c5d4f3d4e7e6a2a4f8e7c1e3b8c6d4c6b7c6 12 13 e2e4c7c5g1f3d7d6h2h3g8f6b1c3 a7a6d2d4c5d4f3d4e7e6g2g4d6d5f1g2f6e4c3e4d5e4g2e4 13 -22
e2e4c7c5g1f3d7d6h2h4c8g4 d2d4c5d4d1d4b8c6f1b5g8f6b1c3f6d7d4e3g7g6 11 16 e2e4c7c5g1f3d7d6h2h4c8g4c2c3 g8f6d1b3d8c7d2d4f6e4f1c4e7e6d4d5e6d5c4d5e4f6b3b7 14 8 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6 c2c4d8c7b1c3g8f6f2f4f8b4f1d3d7d5 9 46 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4 g8f6b1c3f8b4f1d3b4c3b2c3d7d6e1g1e6e5d4f5c8f5e4f5 11 -32 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6 b1c3d8c7h2h3f8b4f1d3b4c3b2c3d7d6c1a3e8g8 12 33 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6 d4c6b7c6e4e5f6d5c3e4d8c7f2f4f8e7 11 38 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6 b7c6e4e5f6d5c3e4d8c7f2f4c7b6a2a3a7a5c2c4d5e3d1d3 15 -44 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6 e4e5f6d5c3e4d8a5c1d2a5c7f2f4 11 63 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6 b1c3d7d6c1e3f8e7d1e2e8g8 9 40 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3 b8c6d4b5d7d6c1f4e6e5f4g5a7a6b5a3f8e7 10 -26 e2e4c7c5g1f3g7g6c2c3 d7d5e4d5d8d5d2d4g8f6b1a3f8g7a3b5b8a6c1e3 10 -32 e2e4c7c5g1f3g7g6c2c3d7d6 d2d4d8c7c1f4f8g7b1a3a7a6a3c4b7b5c4e3c8b7a2a4c5d4 11 73 e2e4c7c5g1f3g7g6c2c3d7d6d2d4 g8f6f1d3c5d4c3d4c8g4e1g1 11 -77 e2e4c7c5g1h3b8c6 b1c3e7e6f1b5g8e7e1g1a7a6b5e2c6d4 11 -38
e2e4c7c5g1h3b8c6d2d3 g8f6h3f4e7e6c2c3 10 50 e2e4c7c5g2g3g7g6 d2d4c5d4d1d4g8f6b1c3b8c6d4d1b7b6g1e2c8a6 11 5 e2e4c7c5g2g3g7g6f1g2 b8c6g1f3f8g7e1g1d7d6c2c3e7e5 12 13 e2e4c7c5g2g4d7d5 h2h3h7h5g4g5e7e6d2d3g8e7 10 -77 e2e4c7c5g2g4d7d5d2d3 d5e4h2h3e4d3d1d3d8d3f1d3g8f6b1c3 11 90 e2e4c7c5h2h3g7g6 g1f3f8g7c2c3g8f6e4e5f6d5d1b3d5c7d2d4c5d4c3d4d7d6 12 19 e2e4c7c5h2h3g7g6f1c4 g8f6b1c3b8c6c4b3e7e6d2d3f8g7 12 -6 e2e4c7c5h2h3g7g6f1c4d7d6 g1f3f8g7e1g1g8f6b1c3b8c6d2d4c5d4f3d4e8g8 12 7 e2e4c7c5h2h4b8c6 g1f3g7g6h4h5g8f6h5g6f7g6b1c3f8g7f1c4f6e4c3e4 11 -4 e2e4c7c5h2h4b8c6g1f3 g8f6b1c3e7e5f1c4f6e4c3e4d7d5c4b5d5e4f3e5 10 14 e2e4c7c6a2a3d7d5 e4e5c6c5c2c3d5d4g1f3b8c6f1b5d4d3d1a4e7e6a4e4 14 11 e2e4c7c6a2a3d7d5e4e5 c6c5d2d4c5d4d1d4b8c6d4f4g7g6b1c3f8g7 9 8 e2e4c7c6a2a4d7d5 e4e5c6c5f1b5c8d7e5e6f7e6g1f3a7a6b5d7d8d7 13 2 e2e4c7c6a2a4d7d5b1c3 d5d4c3e2e7e5g1f3g8f6f3e5f6e4e5f3d4d3 10 13
e2e4c7c6b1a3d7d5 e4e5c8f5d2d4e7e6g1f3c6c5 11 -9 e2e4c7c6b1a3d7d5e4e5 c8f5c2c3e7e6a3c2f7f6d2d4f6e5d4e5b8d7f2f4g8h6g1f3 11 -1 e2e4c7c6b1c3d7d5 d2d4d5e4c3e4g8f6e4g3c8g4d1d2b8d7 10 28 e2e4c7c6b1c3d7d5d2d4 d5e4c3e4g8f6e4f6e7f6f1c4f8d6d1e2d8e7c2c3c8f5a2a4 15 -16 e2e4c7c6b2b3d7d5 e4e5c8f5d2d4e7e6f1d3f5d3d1d3c6c5c2c3c5d4 13 -7 e2e4c7c6b2b3d7d5e4d5 c6d5g1f3c8g4c2c4g8f6f1e2b8c6e1g1 10 15 e2e4c7c6b2b3d7d5e4d5c6d5 g1f3b8c6f1b5c8g4c1b2e7e6e1g1g8f6b5c6b7c6 9 -17 e2e4c7c6b2b4e7e5 d2d4d7d5a2a3d5e4d4e5d8d1e1d1 9 -38 e2e4c7c6c2c3d7d5 e4e5c8f5d2d4e7e6g1f3c6c5f1d3g8e7e1g1f5d3d1d3e7c6 12 33 e2e4c7c6c2c3d7d5e4e5 c8f5d2d4e7e6b1d2c6c5f1b5b8d7g1e2a7a6b5a4b7b5 11 -20 e2e4c7c6c2c3d7d5e4e5c8f5 d2d4e7e6g1f3b8d7f1e2h7h6e1g1g8e7a2a4c6c5c1e3 12 40 e2e4c7c6c2c4d7d5 c4d5c6d5e4d5g8f6g1f3f6d5f1c4b8c6e1g1e7e6 11 23 e2e4c7c6c2c4d7d5c4d5 c6d5e4d5g8f6f1c4f6d5b1c3e7e6g1f3d5c3b2c3 11 -20 e2e4c7c6c2c4d7d5c4d5c6d5 e4d5g8f6f1b5c8d7b5c4d8c7 10 21
e2e4c7c6d1e2c6c5 g2g3b8c6g1f3e7e5b1c3g8f6f1g2d7d6c3d5f6d5 12 12 e2e4c7c6d1e2c6c5f2f4 b8c6g1f3g7g6e2f2d7d6f1c4g8f6b1c3 9 2 e2e4c7c6d1f3e7e5 f3g3d7d6f1e2h7h5f2f4e5f4g3f4g8f6b1c3f8e7 9 -5 e2e4c7c6d1f3e7e5f3g3 d7d6f1e2g8f6d2d3h7h5h2h4c6c5g1f3b8c6 10 8 e2e4c7c6d1g4d7d5 g4h4d5e4b1c3c8f5c3e4 10 -37 e2e4c7c6d1g4d7d5g4h4 d5e4h4e4g8f6e4e2e7e5b1c3f8e7e2e5 10 58 e2e4c7c6d1h5g8f6 h5e2e7e5d2d4e5d4e4e5f6d5g1f3f8e7f3d4d7d6e5d6d8d6 12 -32 e2e4c7c6d1h5g8f6h5e2 e7e5d2d4e5d4e4e5f6d5g1f3f8b4c1d2e8g8f3d4 10 40 e2e4c7c6d2d3d7d5 g1f3d5e4d3e4d8d1e1d1g7g6d1e1b8d7 11 12 e2e4c7c6d2d3d7d5f2f4 d5e4d3e4d8d1e1d1g8f6f1d3f6d7g1f3d7c5b1c3 12 -1 e2e4c7c6d2d3d7d5f2f4d5e4 d3e4d8d1e1d1g8f6b1c3e7e5g1f3e5f4c1f4f6g4 11 10 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6 g1f3b8d7h2h4h7h6h4h5g6h7f1d3h7d3d1d3e7e6e1g1 11 29 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6h2h4 h7h6g1f3b8d7h4h5g6h7f1d3h7d3d1d3 11 -22 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3 d8d4g1e2d4d8e2g3f5e4g3e4e7e6d1e2 10 18
e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3f5e4 d3e4g8f6e4f3b8d7c1f4d8a5d1d2a5d2f4d2e7e5d4e5d7e5 12 17 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6 e4f6e7f6f1c4f8d6d1e2d8e7c1d2c8e6e1c1e8g8g1f3e7d7 13 16 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6 e7f6f1c4f8e7g1f3e8g8e1g1b8d7c4b3 9 -15 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6 f1c4f8d6d1e2d8e7c1d2c8e6e1c1e8g8g1f3e6c4e2c4e7d7 13 22 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6 b1c3b8c6g1f3c8g4c1e3e7e6c4c5f8e7f1b5e8g8h2h3g4h5 12 11 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3 e7e6g1f3f8b4f1d3e8g8c4d5e6d5 12 -18 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3 g7g6b1c3b8c6c4d5f6d5f1c4d5c3b2c3f8g7e1g1e8g8f1e1 12 -18 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6 h2h3e7e6g1f3f8d6e1g1h7h6c2c3b8c6f1e1d8c7b1d2c8d7 12 18 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3 e7e6g1f3f8d6e1g1b8c6c2c3e8g8f1e1d8c7a2a4c8d7 13 -28 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6 g1f3c6b4f3e5e7e6d3b5c8d7e5d7f6d7c2c3b4c6d1a4 13 30 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6 g1f3b8d7f1d3g8e7c3e2f5d3d1d3c6c5c2c3 9 23 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3 b8d7f1d3g8e7c3e2c6c5c2c3f5d3d1d3 9 -22 e2e4c7c6d2d4d7d5e4e5c8f5g1f3 e7e6f1e2c6c5e1g1b8c6b1c3a7a6 9 -40 e2e4c7c6d2d4d7d5e4e5c8f5h2h4 h7h5f1d3f5d3d1d3e7e6g1f3c6c5c1g5d8b6d4c5f8c5e1g1 14 -35
e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5 c2c4e7e6b1c3g8e7g1f3b8d7c4d5e7d5 10 32 e2e4c7c6e1e2d7d5 e4d5c8g4f2f3g4f5e2e1c6d5c2c3e7e5d2d4f8d6d4e5d6e5 11 -77 e2e4c7c6e1e2d7d5e4d5 c8g4f2f3g4f5d2d4c6d5e2e1b8c6c2c3e7e5f1d3f5d3d1d3 13 82 e2e4c7c6e4e5d7d6e5d6 e7d6d2d4d6d5g1f3g8f6f1d3f8d6d1e2d8e7e2e7d6e7c1e3 12 -1 e2e4c7c6f1a6b8a6 g1f3d7d5e4d5c6d5c2c3a6b8f3e5e7e6d2d4f8d6e1g1b8c6 14 -763 e2e4c7c6f1a6b8a6g1f3 d7d6c2c3g8f6e1g1g7g6 14 770 e2e4c7c6f1a6b8a6g1f3d7d5 e4d5c6d5f3e5e7e6d2d4 14 -742 e2e4c7c6f1b5c6b5 g1f3d7d6e1g1a7a6d2d4e7e6b1c3f8e7e4e5 15 -666 e2e4c7c6f1b5c6b5g1f3 d7d5e4d5g8f6e1g1f6d5b1c3e7e6c3b5a7a6b5c3b7b5 15 696 e2e4c7c6f1b5c6b5g1f3e7e6 e1g1d7d6d2d4f8e7f1e1 14 -692 e2e4c7c6f1c4d7d5 e4d5c6d5c4b3c8f5g1f3e7e6b1c3 11 -8 e2e4c7c6f1c4d7d5e4d5 c6d5c4b5b8c6d2d4c8f5c2c4d5c4 11 19 e2e4c7c6f1d3d7d5 b1c3e7e5g1f3f8d6e4d5g8f6d5c6b8c6c3e4e8g8 9 -1 e2e4c7c6f1d3d7d5g1f3 c8g4h2h3g4h5e4d5c6d5g2g4h5g6d3g6h7g6 10 12
e2e4c7c6f1e2d7d5 e4e5c6c5c2c3d5d4d2d3e7e6b1d2g8e7d2e4e7g6g1f3 10 6 e2e4c7c6f1e2d7d5e4e5 c6c5c2c3c8f5d2d4 10 -8 e2e4c7c6f2f3d7d5 d2d4e7e5d4e5 11 13 e2e4c7c6f2f3d7d5d2d4 e7e6b1c3f8e7c1e3d8b6c3a4b6a5c2c3d5e4 12 -16 e2e4c7c6f2f4d7d5 d2d3d5e4d3e4d8d1e1d1g8f6f1d3e7e5g1f3e5f4c1f4 12 12 e2e4c7c6g1e2d7d5 e4d5c6d5d2d4b8c6c2c3g7g6 13 1 e2e4c7c6g1e2d7d5e4d5 c6d5d2d4b8c6c2c3g7g6b1d2g8f6g2g3e7e5f1g2e5d4e2d4 9 8 e2e4c7c6g1e2d7d5e4d5c6d5 d2d4b8c6b1d2g8f6c2c3e7e6d2f3f8d6e2g3 11 -13 e2e4c7c6g1f3d7d5 e4e5c8g4h2h3g4f3d1f3e7e6f3b3b8d7d2d4d8b6 9 21 e2e4c7c6g1f3d7d5e4e5 c8g4d2d4e7e6c2c3g4h5h2h3 12 -9 e2e4c7c6g1h3d7d5 b1c3d5d4c3e2e7e5d2d3f8e7g2g3c6c5f1g2 10 -56 e2e4c7c6g1h3d7d5b1c3 d5d4c3e2e7e5d2d3c6c5c1d2b8c6g2g3c8g4f1g2f8e7 12 59 e2e4c7c6g2g3d7d5 d2d3e7e5g1f3f8d6f1g2g8f6e1g1d5e4d3e4 11 -7 e2e4c7c6g2g3d7d5e4e5 c6c5c2c3c8f5d2d4b8c6g1f3e7e6f1g2c5d4f3d4f5g6d4c6 11 10
e2e4c7c6g2g4d7d5 d2d4d5e4h2h3g7g6b1c3f8g7c3e4 9 -40 e2e4c7c6g2g4d7d5d2d4 d5e4b1c3e7e5c3e4e5d4d1e2c8e6f1g2g8f6e4g5f8b4e1f1 12 62 e2e4c7c6h2h3d7d5 e4e5c8f5d2d4e7e6g1f3c6c5c2c3b8c6f1e2f5g6e1g1 13 9 e2e4c7c6h2h3d7d5e4e5 c8f5d2d4e7e6g1f3c6c5f1e2b8c6e1g1a7a6 11 -11 e2e4c7c6h2h3d7d5e4e5c8f5 g1f3e7e6d2d4c6c5c2c3b8c6f1e2f8e7e1g1a7a6c1e3d8b6 12 16 e2e4c7c6h2h4d7d5 e4e5c6c5c2c3b8c6 9 -8 e2e4c7c6h2h4d7d5e4e5 d5d4g1f3c8g4f1e2d8d5f3d4g4e2d4e2 9 7 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5 g2g4f5e4g1f3e7e6c1d2e4c6a2a3a5b6b2b4c6f3d1f3b8c6 9 119 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6 f1c4c8g4h2h3g4f3d1f3e7e6c1d2a5d8e1c1d8d4c4b3 12 77 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3 c8f5d3f5a5f5e1g1b8d7c3e2f5a5c2c4e7e6c1d2 11 -49 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6 g1f3b8c6d4d5c6b4c3b5d6d8c2c4c7c6a2a3 10 81 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6 h2h3g7g6g2g3d6d8f1g2f8g7e1g1c8e6f3g5 10 87 e2e4d7d5e4d5d8d5b1c3d5d8 d2d4g8f6g1f3c8f5f1d3f5d3d1d3c7c6c1f4e7e6e1c1f8d6 12 70 e2e4d7d5e4d5d8d5b1c3d5d8d2d4 g8f6g1f3e7e6f1d3b8c6c1e3f8b4d1e2 11 -81
e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6 g1f3g7g6c1f4f8g7f1c4b8c6e1g1 13 78 e2e4d7d5e4d5g8f6d2d4 f6d5c2c4d5f6g1f3g7g6f1e2f8g7b1c3 11 -77 e2e4d7d5e4d5g8f6d2d4f6d5 g1f3g7g6c2c4d5b6h2h3f8g7b1c3e8g8f1e2c7c5d4d5e7e6 12 69 e2e4d7d5e4d5g8f6g1f3 f6d5d2d4c8f5f1d3f5d3d1d3d5b4 9 -37 e2e4d7d5e4d5g8f6g1f3d8d5 d2d4d5a5c2c3g7g6f1c4 11 93 e2e4d7d6d2d4g8f6b1c3e7e5 g1f3b8d7h2h3a7a6f1d3b7b5 12 43 e2e4d7d6d2d4g8f6b1c3e7e5g1f3 b8d7a2a4f8e7a4a5a7a6f1d3 9 -38 e2e4d7d6d2d4g8f6b1c3g7g6f2f4 f8g7f1d3e8g8g1f3c7c5d4c5 9 -52 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7 g1f3e8g8f1e2b8c6e1g1c8g4d4d5c6b4 11 88 e2e4e7e5a2a3g8f6 b1c3d7d5e4d5f6d5d2d4d5c3b2c3b8c6f1b5 11 -12 e2e4e7e5a2a3g8f6b1c3 d7d5e4d5f6d5g1f3d5c3b2c3e5e4d1e2d8e7f3d4 9 10 e2e4e7e5a2a4g8f6 g1f3b8c6b1c3f8b4f1d3d7d5e4d5f6d5d3e4c8e6 10 -24 e2e4e7e5a2a4g8f6b1c3 f8b4c3d5f6d5e4d5e8g8g1e2f8e8e2g3b4f8 9 25 e2e4e7e5b1a3g8f6 a3c4d7d6d2d3c8e6c4d2a7a5 10 -47
e2e4e7e5b1a3g8f6a3c4 b8c6g1f3d7d5e4d5d8d5c4e3d5d6d2d3c8e6c2c3 11 55 e2e4e7e5b1c3b8c6 g1f3g8f6f1b5c6d4f3d4e5d4e4e5d4c3e5f6d8f6d2c3f6e5 13 17 e2e4e7e5b1c3g8f6g1f3 b8c6f1b5c6d4f3e5f6e4c3e4d4b5e1g1 12 -25 e2e4e7e5b2b3g8f6 b1c3f8c5g1e2 9 -78 e2e4e7e5b2b3g8f6b1c3 f8c5c1b2e8g8g1f3f8e8f1d3d7d5e1g1c7c6h2h3c5d6 11 76 e2e4e7e5c2c3g8f6 g1f3b8c6d2d4e5d4 10 -11 e2e4e7e5c2c3g8f6d2d4 f6e4f2f3e4d6d4e5d6f5f3f4d7d5g1f3f8c5f1b5b8c6 12 35 e2e4e7e5c2c4f8c5 g1f3b8c6f1e2d7d6b1c3g8e7d2d3 10 -28 e2e4e7e5c2c4f8c5g1f3 b8c6b1c3d7d6f1e2g8e7e1g1e8g8a2a3a7a5c3b5 10 35 e2e4e7e5d1e2b8c6 g1f3f8e7g2g3g8f6f1g2e8g8e1g1d7d5e4d5f6d5b1c3 11 -41 e2e4e7e5d1f3g8f6 f1c4b8c6g1e2c6b4c4b3d7d5e4d5e5e4f3g3 9 -70 e2e4e7e5d1f3g8f6f1c4 b8c6g1e2c6a5d2d3f8e7b1c3e8g8a2a3c7c6 10 20 e2e4e7e5d1f3g8f6f1c4c7c6 b1c3b7b5c4b3a7a5a2a3a5a4 10 -55 e2e4e7e5d1g4g8f6 g4e2b8c6g1f3f8c5d2d3e8g8c2c3d7d5e2c2c8e6f1e2 11 -110
e2e4e7e5d1g4g8f6g4e2 f8c5g1f3b8c6d2d3e8g8c1g5h7h6g5f6d8f6b1c3 10 105 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2 f8g7b1c3e8g8d2d3d7d6a2a3h7h6h2h3g8h7c4a2 10 28 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6 h2h3f8g7a2a4e8g8d2d3c6b4b1a3c7c6c4b3h7h6 11 -25 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3 d7d6d2d3e8g8h2h3c8e6c1g5h7h6g5f6g7f6 10 23 e2e4e7e5d1h5d7d6 f1c4g7g6h5e2d8g5e1f1g5e7b1c3f8g7h2h4b8c6 10 -25 e2e4e7e5d1h5d7d6f1c4 g7g6h5f3g8f6d2d3f8g7b1c3c7c6a2a4e8g8c4a2d6d5e4d5 13 34 e2e4e7e5d2d3g8f6 g1f3b8c6g2g3f8c5f1g2d7d6e1g1e8g8 12 -15 e2e4e7e5d2d3g8f6g1f3 b8c6b1d2d7d5f1e2f8e7e1g1 10 13 e2e4e7e5d2d3g8f6g1f3b8c6 g2g3f8c5f1g2a7a5e1g1e8g8b1d2f8e8c2c3c5a7f1e1 13 -3 e2e4e7e5d2d4e5d4 g1f3f8b4c1d2d8e7f1e2g8f6e4e5 10 0 e2e4e7e5d2d4e5d4g1f3 f8b4b1d2b8c6f1b5g8f6e1g1e8g8e4e5f6g4b5c6d7c6 9 4 e2e4e7e5e1e2g8f6 d2d3d7d5e4d5f6d5e2e1b8c6c2c3f8c5g1f3e8g8f1e2 11 -133 e2e4e7e5e1e2g8f6b1c3 f8c5e2e1d7d5e4d5e8g8d2d3f6d5c3d5d8d5g1f3b8c6 11 126 e2e4e7e5e1e2g8f6b1c3f8c5 e2e1e8g8g1f3f8e8f1c4 10 -92
e2e4e7e5f1a6b8a6 b1c3c7c5g1e2a6c7e1g1d7d6e2g3g8f6 13 -769 e2e4e7e5f1a6b8a6g1f3 d7d6d2d4f7f6e1g1f8e7h2h3c7c6b1c3d8d7c3e2 14 735 e2e4e7e5f1a6b8a6g1f3d7d6 c2c3g8f6d2d4c8d7e1g1f8e7f1e1e8g8d4e5d6e5 14 -765 e2e4e7e5f1b5c7c6 b5e2g8f6g1f3f6e4f3e5d7d5e1g1f8d6d2d4e8g8c1f4f8e8 12 -31 e2e4e7e5f1b5c7c6b5e2 d7d5e4d5c6d5d2d4e5e4c2c4g8f6b1c3 11 35 e2e4e7e5f1c4g8f6d2d3 c7c6g1f3d7d5c4b3d5e4d3e4d8d1e1d1f6e4 10 12 e2e4e7e5f1d3g8f6 b1c3f8c5g1f3e8g8e1g1b8c6c3d5f8e8 10 -24 e2e4e7e5f1d3g8f6b1c3 f8c5g1f3e8g8e1g1f8e8d3c4c7c6f3e5d7d5e4d5c6d5d2d4 11 22 e2e4e7e5f1e2g8f6 g1f3b8c6b1c3d7d5e2b5d5d4c3e2f8d6d2d3e8g8 9 4 e2e4e7e5f1e2g8f6g1f3 b8c6b1c3d7d5e4d5f6d5d2d4e5d4f3d4d5c3b2c3f8d6d4c6 12 6 e2e4e7e5f2f3g8f6 b1c3f8c5g1e2d7d5c3a4 8 -74 e2e4e7e5f2f3g8f6d2d4 e5d4d1d4b8c6d4f2d7d5b1c3d5d4c3d1a7a6a2a3 12 95 e2e4e7e5f2f4e5f4 g1f3f8e7f1c4d7d6 10 -20 e2e4e7e5f2f4e5f4g1f3 g8f6f1c4 8 40
e2e4e7e5g1e2g8f6 b1c3b8c6d2d4e5d4e2d4f8b4d4c6b7c6e4e5 9 -3 e2e4e7e5g1e2g8f6b1c3 d7d5e4d5f6d5c3d5d8d5e2c3d5e6f1b5c7c6 12 15 e2e4e7e5g1e2g8f6b1c3d7d5 d2d4f6e4d4e5e4c3e2c3d5d4c3e4b8c6f2f4d8d5f1d3c8f5 10 -25 e2e4e7e5g1f3b8c6a2a3g8f6 b1c3d7d5e4d5f6d5f1b5d5c3b2c3f8d6d2d4e5d4d1e2d8e7 12 1 e2e4e7e5g1f3b8c6a2a3g8f6b1c3 d7d5f1b5f6e4d1e2e4c3e2e5f8e7e5c3e8g8d2d4f8e8e1g1 10 -2 e2e4e7e5g1f3b8c6a2a4g8f6 b1c3f8b4c3d5f6d5e4d5e5e4d5c6e4f3d1f3d7c6 11 -2 e2e4e7e5g1f3b8c6a2a4g8f6b1c3 f8b4f1b5c6d4c3a2d4f3d1f3b4c5b2b4 9 8 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4 c3d5f6d5e4d5e5e4d5c6e4f3d1f3d7c6f3e4b4e7f1d3g7g6 11 1 e2e4e7e5g1f3b8c6b1a3g8f6 a3c4d7d5e4d5d8d5c4e3d5c5d2d3c8e6 10 -41 e2e4e7e5g1f3b8c6b1a3g8f6a3c4 f6e4d1e2 12 82 e2e4e7e5g1f3b8c6b1c3g8f6d2d4 e5d4f3d4f8b4d4c6b7c6f1d3d7d5e4e5f6e4d3e4b4c3b2c3 13 -21 e2e4e7e5g1f3b8c6b1c3g8f6f1b5c6d4 f3d4e5d4e4e5d4c3e5f6d8f6d2c3f6e5b5e2f8c5c3c4e8g8 11 2 e2e4e7e5g1f3b8c6b1c3g8f6f1b5c6d4f3d4 e5d4e4e5d4c3e5f6d8f6d2c3f8d6e1g1e8g8f1e1 10 3 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1 e8g8c3d5b4c5c2c3f6e4d2d4e5d4c3d4 10 -16
e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8 c3d5f6d5e4d5c6d4f3d4e5d4d1f3b4c5a2a3d7d6b2b4c5b6 12 20 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6 d2d4e5d4f3d4a7a6d4c6d7c6b5d3e8g8e1g1f8e8 11 12 e2e4e7e5g1f3b8c6b2b3f8c5 f1b5g8e7e1g1 8 -17 e2e4e7e5g1f3b8c6b2b3f8c5f1b5 c6d4f3d4c5d4c2c3d4b6e1g1 10 24 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7 c1b2e8g8f3e5d7d5d2d4c5b4c2c3b4d6e4d5c6e5d4e5d6e5 10 -22 e2e4e7e5g1f3b8c6b2b4f8b4 c2c3b4a5f1b5g8f6e1g1e8g8f1e1f8e8 9 -142 e2e4e7e5g1f3b8c6b2b4f8b4c2c3 b4a5f1b5g8f6e1g1e8g8f1e1d7d6b1a3a7a6b5c6b7c6 11 148 e2e4e7e5g1f3b8c6c2c3d7d5 d1a4f7f6e4d5d8d5d2d4c8d7f1c4d5e4c1e3 10 -4 e2e4e7e5g1f3b8c6c2c3d7d5d1a4 d5e4f3e5d8d5e5c6c8d7f1c4d5c6a4c6d7c6e1g1f8d6f1e1 10 19 e2e4e7e5g1f3b8c6c2c4f8c5d2d3 d7d6b1c3g8e7a2a3a7a5c1e3c6d4e3d4e5d4c3a4 11 42 e2e4e7e5g1f3b8c6d1e2f8c5 g2g3g8f6f1g2d7d5e4d5f6d5e1g1 8 -24 e2e4e7e5g1f3b8c6d1e2f8c5d2d3 g8f6c1e3c5b6c2c4e8g8h2h3 11 37 e2e4e7e5g1f3b8c6d2d3g8f6 g2g3f8c5f1g2a7a5f3e5c6e5d3d4 12 4 e2e4e7e5g1f3b8c6d2d3g8f6f1e2 d7d5e4d5f6d5e1g1f8e7d3d4e5e4 12 11
e2e4e7e5g1f3b8c6d2d4e5d4f1c4 g8f6b1d2 10 19 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3 f8b4f1d3d7d5c1d2e8g8e1g1b4c3d2c3d5e4c3f6d8f6d3e4 12 -9 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4 f1d3e8g8e1g1d7d5e4d5c6d5c1g5c8e6c3b5b4e7 10 22 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3 e8g8e1g1d7d5e4d5c6d5c1g5c7c6f1e1h7h6 10 4 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6f1d3 d7d5d1e2f8e7e4e5 10 -12 e2e4e7e5g1f3b8c6e1e2d7d5 d2d3c8g4e2e1d5e4d3e4d8d1e1d1e8c8b1d2f7f5d1e1 11 -124 e2e4e7e5g1f3b8c6e1e2d7d5d2d3 g8f6e4d5f6d5e2e1c8e6f3g5e6f5b1c3f8b4c1d2e8g8 11 121 e2e4e7e5g1f3b8c6f1a6b7a6 b1c3g8e7d2d4d7d6e1g1c6d4f3d4e5d4d1d4d8d7b2b3 13 -643 e2e4e7e5g1f3b8c6f1a6b7a6b1c3 d7d6d2d4c8d7e1g1g8f6c3d5 14 629 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6 d2d4g8f6c1g5f8e7d4e5d6e5d1d8e7d8g5f6d8f6 14 -626 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5 e1g1d7d6b1c3g8f6c3b5f8e7f1e1c8g4 14 -709 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3 f8e7e1g1g8f6c3b5d7d5e4d5f6d5d2d4 13 680 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3d7d6 d2d4g8f6c3b5f8e7e1g1 14 -651 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5 e1g1a8a4a1a4b5a4b1c3d7d6d2d4e5d4f3d4 13 -725
e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1 g8f6d2d4d7d6b1c3f8e7c3b5e8g8c2c4e5d4f3d4 13 672 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1f8e7 d2d4d7d6b1c3g8f6c3b5e8g8f1e1e5d4b5d4 14 -680 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5 a3b5g8f6d2d4d7d6d4e5c6e5f3e5d6e5d1d8e8d8c1e3c8d7 15 -642 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7 e1g1d7d6d2d4e5d4f1e1g8f6b5d4e8g8d4c6b7c6e4e5f6d5 14 -646 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5 c3b5d7d6d2d4c6d4b5d4e5d4 14 -676 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5 d7d6e1g1f8e7f1e1c8g4a2a4 14 642 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6 d2d4c8d7e1g1g8f6b5c3f8e7f1e1e5d4f3d4e8g8 14 -668 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5 c1b2g8e7f3e5c6e5b2e5e7g6e5g3d7d6d2d4b5b4 14 -746 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2 d7d6b1c3b5b4c3d5g8f6 14 730 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6 d2d4c6d4f3d4e5d4d1d4g8e7b1c3e7c6c3b5c6d4 13 -656 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5 c1b2g8f6f3e5c6e5b2e5f8b4e1g1b4e7b1c3d7d6c3b5d6e5 13 -781 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1 f8b4c1b2d7d6d2d4e5d4f3d4g8e7d4c6e7c6b2g7h8g8 14 780 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4 c1b2d7d6d2d4c8g4d1d3g8e7d4e5e8g8 14 -768 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6 a4c6b7c6d2d4e5d4f3d4c6c5d4c6d8d7c6a5f8e7e1g1e8g8 11 32
e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4c6 b7c6d2d4e5d4f3d4c6c5d4e2f8e7e1g1e8g8h2h3 11 -24 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4 d2d4b7b5a4b3d7d5d4e5c8e6b1d2f8e7 9 27 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4 b7b5a4b3d7d5d4e5c8e6c2c3f8e7b3c2e8g8d1e2 11 -40 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5 a4b3d7d5d4e5c8e6c2c3f8c5b3c2f7f5b1d2c5a7 11 35 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5 a4b3e8g8a2a4a8b8b1c3b5b4 11 34 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3 e8g8c2c3d7d6h2h3f8e8d2d4c8b7b3c2e7f8 9 -45 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8 c2c3d7d5d2d4d5e4f3e5c6e5d4e5f6g4e1e4 10 37 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6 e1g1g8e7c2c3 14 -612 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3 d7d6e1g1c8g4f1e1g4h5c3d5 14 606 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3g8f6 d2d4d7d6e1g1f8e7 14 -633 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6 d2d3f8c5b1c3d7d6c1g5b7b5c4b3 9 -7 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3 f8c5e1g1d7d6a2a4h7h6b1c3 11 6 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5 c1e3c5e3f2e3d7d6d1d2c8e6c4e6f7e6d2e2h7h6e1g1 11 -7 e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6 e1g1f7f6d2d4e5d4f3d4c6c5d4e2d8d1f1d1c8d7c1e3 10 6
e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1 f7f6d2d4e5d4f3d4c6c5d4e2d8d1f1d1c8d7c1f4e8c8b1c3 12 -13 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5 c2c4g8f6b1c3f5e4c3e4d7d5e4f6g7f6f3h4 9 -88 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5b1c3 g8f6e1g1f5e4c3e4d7d5e4f6d8f6f1e1e5e4 12 116 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3 d7d5e4d5f6d5e1g1f8c5f1e1e8g8d2d3d5c3b2c3 12 28 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5 e4d5d8d5b1c3d5d6g2g3c8g4f1g2e8c8 10 -62 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5d2d3 f7f5e4d5d8d5b1c3 9 77 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5 d2d4d7d6d1b3g8f6b3b5d8d7b5e2 14 -727 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3 d7d6d2d4f8e7b3b5d8d7e1g1h7h6b5e2 13 710 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3f8e7 d2d4g8f6b3b5e8g8f3e5c6e5b5e5g8h8 14 -730 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5 c4b5c6d4e1g1d4f3d1f3g8e7b1c3e7g6f1d1c7c6d2d4e5d4 15 -640 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5 c6d4e1g1g8e7f3e5e7g6f2f4 14 601 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4 e1g1d4f3d1f3d7d6b2b4g8f6c1b2f8e7a2a4e8g8d2d4c7c6 14 -658 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5 b1c3b5b4c3b5d7d6d2d4e5d4f3d4f8e7e2c4c8d7d4f5 13 -713 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3 b5b4c3d5d7d6e2c4g8f6d2d4f8e7e1g1e8g8c2c3c8d7c3b4 14 731
e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4 c3b5d7d6e1g1f8e7c2c3g8f6d2d4e8g8c3b4e5d4f3d4f8e8 14 -724 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5 b1c3b5b4c3d5f8e7e1g1g8f6f1e1d7d6d3d4e8g8c2c3f6d5 14 -700 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1 d7d6b1c3g8e7d3d4b5b4c3d5c6d4f3d4 14 726 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6 d3d4c8d7b1c3b5b4c3d5g8f6c2c3b4c3b2c3 14 -728 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5 d4d5c6b8f3e5d7d6e5f3g8f6e1g1f8e7b1c3e8g8f1e1b5b4 15 -644 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5 c6b8f3e5d7d6e5d3f8e7e1g1c7c6b1c3g8f6f2f4e8g8e4e5 15 636 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6e7 f3e5e7g6e5d3f8e7b1c3b5b4c3b5d7d6e1g1 15 -589 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5 b1c3b5b4c3d5c6d4f3d4e5d4e2e1c7c6d5f4d7d5 14 -824 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1 b5b4e2f1d7d6d2d4c6d4f3d4e5d4d1d4c7c5d4d3f8e7 14 782 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6 e2f1f8e7f1g1h7h6d2d4e5d4 13 -758 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5 b1c3b5b4c3d5d7d6d2d4c8e6c2c3f7f6d5b4 14 -799 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3 b5b4c3d5d7d6d2d4c6d4f3d4e5d4d1d4c7c5d4c4 13 775 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4 c3d5h7h6f1e1f8e7d2d4d7d6c1e3e5d4f3d4 14 -777 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5 f1e1d7d6b1c3b5b4c3d5f8e7 14 -683
e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4 d7d6b1c3b5b4c3b5e5d4f3d4f8e7d4f5e8f8f5e7g8e7 14 673 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6 b1c3b5b4c3d5g8f6c1g5f8e7d5e7d8e7c2c3c8g4 14 -712 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4 b5c4c7c6c4b3d7d5e4d5c6d5e1g1g8f6c2c3d4e6d2d4 14 -742 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4 b7b5c2c3b5a4c3d4e5d4e1g1c7c5d1a4g8e7d2d3d8c7 15 780 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5 a4b3d8g5e1f1g5h4d2d3d7d6c2c3d4e6 14 -761 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5 d2d4c6e5d4e5d7d6b1c3d6e5d1d8e8d8c3b5f8b4c2c3 14 -617 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3 d7d5e4d5d8d5e1g1b5b4d2d4c8e6c2c3g8f6c3b4f8b4b1c3 15 605 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6 b1c3b5b4c3d5g8f6c2c3f6d5e4d5 13 -654 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5 b1c3g8f6g1f3b5b4c3d5f8c5e1g1h7h6d2d4c5d4c2c3b4c3 14 -794 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5 d2d4e5d4e1g1d7d6g5f3c8g4h2h3g4h5f3d4h5d1 13 -799 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3 b5b4e1g1d7d6f1e1c6d4f3d4e5d4c2c3 13 791 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3d7d6 e1g1b5b4f1e1f8e7h2h3 14 -788 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5 h4f3d7d6e1g1c8d7b1c3 15 -809 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5h4f3f8e7 e1g1b5b4d2d4d7d6c2c3b4c3b1c3c6d4f3d4e5d4d1d4e7f6 13 -770
e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5 b1c3d7d6e1g1c8d7c3b5d7h3f1e1f8e7 14 -746 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3 b5b4c3d5d7d6d2d4c8g4f3g5 14 767 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4 c3d5f8e7e1g1d7d6f1e1c8g4c2c3b4c3d2c3 14 -754 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5 h2h3h7h5g4g5c6d4f3e5d8g5c2c3g5e5 14 -810 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3 d7d6g4g5b5b4c3d5c6d4f3d4e5d4f2f4c7c6d5b4d8a5c2c3 13 781 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6 d2d4c8g4d4d5c6d4f3d4e5d4d1d4c7c6d5c6b7c6 13 -818 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5 b1c3b5b4c3d5d7d6d2d4c8e6f1h1c6d4f3d4e5d4d1d4 14 -811 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3 b5b4c3d5f8e7d2d4d7d6f1h1g8f6d5f6e7f6 14 785 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4 c3d5d7d6d2d4f8e7f1h1g8f6c1e3 14 -775 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5 g1h1b5b4d2d4e5d4c1g5f8e7e4e5d7d5f3d4 13 -835 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3 b5b4c3d5d7d6d2d4c8e6g1h1c6d4f3d4e5d4d1d4 14 795 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4 c3d5d7d6g1h1c8e6d2d4c6d4f3d4e5d4d1d4c7c5 14 -806 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5 b1c3b5b4c3d5f8e7d2d4d7d6e1g1g8f6f1e1e8g8c2c3f6d5 14 -688 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3 b5b4c3d5g8e7d2d4d7d6c2c3c8e6e1g1e7d5 13 659
e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4 c3d5d7d6d2d4f8e7c2c3g8f6e1g1f6d5e4d5c6b8f1e1e8g8 14 -660 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5 b1c3b5b4c3d5d7d6d2d4f8e7c1e3g8f6e1g1e8g8f1e1e5d4 13 -744 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3 b5b4c3d5d7d6d2d4c8g4c2c3b4c3b2c3f8e7 14 744 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3d7d6 d2d4c8g4c3b5f8e7 13 -750 e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4f1e1 e4d6f3e5f8e7b5f1c6e5e1e5e8g8d2d4e7f6e5e1 12 -25 e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4f1e1e4d6 f3e5f8e7b5f1c6e5e1e5e8g8d2d4e7f6e5e1f8e8d4d5e8e1 11 22 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6 d2d3d7d6e1g1h7h6b1c3c6d4f3d4c5d4h2h3a7a6c3d5 12 5 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3 d7d6d2d3c6d4h2h3e8g8f3d4c5d4d1f3c7c6e1g1 13 -2 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6 d2d3a7a5c1g5h7h6g5f6d8f6c3d5f6d8c2c3c8g4 11 10 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6 d2d3h7h6b1c3d7d6h2h3 13 7 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3 a7a5b1c3d7d6e1g1e8g8c1g5h7h6g5h4c8g4 10 -16 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6 d2d3e8g8e1g1h7h6c4b3f8e8f1e1d7d5e4d5f6d5 10 -36 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3 d7d5e4d5f6d5h2h3c8e6e1g1e8g8a3b5f7f6b5c3 11 38 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6 d2d3a7a6c1g5h7h6g5f6d8f6c3d5f6d8 11 21
e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3 a7a6c3d5f6d5e4d5c6d4f3e5d7d6 10 -22 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6 d2d3a7a6e1g1e8g8a2a4d7d5e4d5f6d5f1e1 12 -46 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4 c2c3b4d6d2d4g8f6e1g1e8g8f1e1 11 0 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3 b4a5d2d4e5d4e1g1d4c3d1b3d8f6e4e5f6g6c1a3c3c2b1c3 9 8 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a5 e1g1d7d6f1e1e8g8h2h3h7h6a2a4c8e6c4b5c6e7 12 18 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a6 d3d4e5d4e1g1f6e4c3d4 9 27 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4 c5b6b1d2e8g8a2a4a7a5b4b5c6e7c4a2e7g6 9 3 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6 d3d4c5a7d4e5d6e5d1d8c6d8f3e5f6e4b1d2e4d6 10 2 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4 c5b4b1d2f6e4d4d5c6e7e1g1e4d2f3d2 11 -1 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5 d7d5c4b5f6e4c3d4c5b6b1c3e8g8e1g1c6e7 10 5 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5 c4e2f6e4c3d4c5b6e1g1c8e6b1c3e8g8 10 -2 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6 c2c3c5b6e1g1d7d6a2a4a6a5d2d4g8f6b2b4c8g4h2h3g4h5 14 -687 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3 c5b6d2d4d7d6e1g1g8e7b1a3e7g6f3g5h7h6g5f7e8f7d1h5 15 703 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3d7d6 b2b4c5b6a2a4a6a5d2d4a5b4a4a5c6a5c3b4a5c6 14 -629
e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6 d2d3d7d5e4d5f6d5b1d2c8g4e1g1e8g8h2h3 10 4 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3 a7a5b1c3d7d6a2a4c8g4c3b5g4h5 12 1 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6 b5c6d7c6b1c3f7f6h2h3g8e7e1g1c8e6 8 -12 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4 g8e7f3e5c6e5d2d4b7b5a4b3c5d4d1d4d7d6e1g1 10 16 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5 e1g1g8f6e4f5e8g8d3b5e5e4d2d4c5b6b5c6d7c6 10 -92 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1 g8f6b1c3d7d6e4f5e8g8d3b5c6d4f3d4c5d4b5d3 10 80 e2e4e7e5g1f3b8c6f1c4f8c5c4d5g8e7e1g1 e8g8d2d3e7d5e4d5c6e7c2c4d7d6d3d4e5d4f3d4h7h6b1c3 12 14 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6 b1c3d7d5e4d5f6d5e1g1e8g8d2d3d5c3b2c3h7h6c1e3 11 -39 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3 d7d5e4d5f6d5e1g1e8g8d2d3c8f5c3d5d8d5c1e3c5e3f2e3 12 31 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6 a2a3c5d6e1g1g8f6b2b4h7h6c1b2e8g8b4b5 13 -741 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1 g8f6c2c3f6e4b2b4c5e7b4b5c6b8 13 718 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5 f1e1b7b6c2c3d8d3b1a3c8a6d1b3b6b5a3b5a6b5 13 -771 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6 b1c3d7d5e4d5f6d5 9 -75 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3 f6g4d2d4e5d4c3a4c5b4c1d2b4d2d1d2d7d5f1b5d5e4b5c6 11 115
e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7 f3e5c6e5d2d4c5d4d1d4d7d6b1c3g8f6e1g1e5c6d4d3h8f8 13 -348 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5 c6e5d2d4c5d4d1d4d7d6b1c3g8f6c1g5h7h6g5h4 14 326 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5 d1h5f7f8h5e5d8e7e5f4g8f6 14 -359 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6 e1g1e8g8d2d3f8e8c1e3c5e3f2e3c6a5b1c3a5c4d3c4 9 -2 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3 e8g8c2c3d7d5e4d5f6d5b2b4c5b6a2a4a7a5b4b5c6e7 10 4 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8 e1g1f8e8a2a4h7h6c1e3c5e3f2e3d7d5c4a2c8e6 12 -8 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4 f3e5d8e7e5f7 10 102 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4c1e3 d8f6e3d4c5d4f3d4e5d4e1g1g8e7b1d2e8g8d2b3e7c6c4b5 13 36 e2e4e7e5g1f3b8c6f1c4f8c5e1e2g8f6 d2d3e8g8e2e1f6g4h1f1c6a5b1c3a5c4d3c4 12 -103 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6 h2h3e8g8b1c3c6a5c4b3h7h6f1e1c7c6c3a4c5b4c2c3 11 -47 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6 d2d3a7a6c2c3c5a7a2a4d7d6f1e1 13 17 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3 a7a6b1c3d7d6c3d5f6d5c4d5e8g8c2c3c5a7c1g5 11 -17 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4 e1g1d4e6d1e2d8e7c2c3c5b6 13 -730 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3 d4e6e1g1a7a6g1h1c7c6f2f4d7d5d2d4d5c4 14 661
e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6 e1g1c7c6a2a4c5e7d2d4 13 -706 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5 c4d5c5b6e1g1c7c6d5b3e5g6d2d4d7d6a2a4 12 -458 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4e2 e5g6d2d4c5b6e1g1c7c6c2c4d7d6b1c3f7f5a2a4b6a5e4f5 13 395 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4 d1e2c6d4g1f3d4e2f3h4e2c1b1c3 11 -126 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2 g8f6g1f3h4e4c4f7e8e7e2e4f6e4f7d5e4f2h1f1f2g4 11 145 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4 g1f3d4e2f3h4e2c1b1c3c1a2c4a2g8f6 11 -151 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5 e1g1g5g6b1c3g8e7a2a4a7a5c3d5 15 -661 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1 g5d8g1h1g8f6f2f4d7d6f4f5d6d5e4d5 13 639 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4 c2c3g8f6c4e2f6e4g2g3e4f2g3h4f2d1d2d4e5d4 14 -630 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4 e1g1g8f6c2c3f6g4h2h3g4f2c4f7e8e7 14 -720 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1 h4e4d2d4e4d4c4f7e8f7d1h5g7g6h5f3g8f6c1g5c5e7g5f6 14 728 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4 d2d3e4g6b1c3c5b6d3d4c6d4c4d3g6f6 13 -722 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6 d2d3e8g8e1g1h7h6c2c3d7d6f1e1a7a6d3d4c5a7c1e3 11 -79 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3 e8g8d2d3d7d6c1g5h7h6g5f6d8f6c3d5f6d8c2c3c6a5b2b4 12 72
e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3c6d4 f3e5e8g8e1g1d7d6e5f3c8g4 8 -28 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6 d2d3d7d5e4d5f6d5h1g1c8e6f3g5e8g8g5e4c5e7c1e3 14 -166 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3 f6g4c4f7e8f7f3g5f7g8d1g4c6d4h1g1d4c2e1d1d8f6b1c3 13 193 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3f6g4 c4f7e8f7f3g5f7g8d1g4c6d4g4d1d8f6h1g1h7h6c2c3h6g5 12 -213 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6 d2d3d7d5e4d5f6d5f3g5e8g8b1c3 9 -48 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3 d7d5e4d5f6d5f1h1e8g8b1c3d5c3b2c3c6a5c4b3a5b3a2b3 13 72 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5 f3e5a5c4d3c4f6e4d1d5e8g8d5e4f8e8 10 -72 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6 d2d3c6a5b1c3c7c6c4f7e8f7a2a3f7e8 9 -81 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3 e8g8h2h3c6a5c4b3d7d5b3d5f6d5e4d5d8d5b1c3 12 91 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6 d2d3a7a6b1c3d7d6e1g1e8g8 11 18 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3 d7d6a2a3a7a5b1c3h7h6 12 -17 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6 c2c3h7h6b1d2a7a5a2a4 10 16 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3 d7d6c2c3h7h6a2a4a7a5d3d4e5d4c3d4c5b6 9 74 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6 d1e2e8g8c1e3c6d4f3d4e5d4e3g5c7c6c4b3h7h6 10 -67
e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3 a7a6c1g5h7h6g5f6d8f6c3d5f6d8c2c3c5a7d3d4d7d6 11 -19 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6 c1e3c5b4e3d2d7d6e1g1c8g4h2h3 10 16 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3 a7a5d3d4c5a7d4e5c6e5f3e5d6e5d1d8e8d8c4f7 10 -2 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2 c5a7b2b4h7h6a2a4e8g8h2h3c8e6f1e1c6e7c4e6f7e6 14 -17 e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5 c4b5c7c6d5c6b7c6b5e2h7h6g5f3e5e4f3e5f8d6d2d4e8g8 12 13 e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5 c7c6d5c6b7c6b5d3f6d5g5f3f8d6 10 6 e2e4e7e5g1f3b8c6f1d3g8f6 b1c3a7a6e1g1d7d6d3c4c8g4h2h3g4h5 10 10 e2e4e7e5g1f3b8c6f1d3g8f6e1g1 f8c5f1e1e8g8d3c4c6d4f3d4 10 13 e2e4e7e5g1f3b8c6f1e2g8f6 b1c3d7d5e4d5f6d5e2b5d5c3b2c3f8d6e1g1e8g8 10 -1 e2e4e7e5g1f3b8c6f1e2g8f6b1c3 d7d5e4d5f6d5e1g1d5c3b2c3f8d6d2d4e8g8f1e1e5e4f3d2 11 6 e2e4e7e5g1f3b8c6f3d4e5d4 f1c4d7d6c2c3f8e7e1g1g8f6f1e1f6g4 13 -709 e2e4e7e5g1f3b8c6f3d4e5d4f1c4 g7g6e1g1d7d6c4b3 13 697 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g8f6 e1g1f8e7c4b3e8g8e4e5f6e8e5e6e8d6e6f7g8h8 13 -733 e2e4e7e5g1f3b8c6f3e5c6e5 b1c3c7c6d2d4e5g6f1d3d7d5e4d5g8f6 11 -371
e2e4e7e5g1f3b8c6f3e5c6e5b1c3 e5g6g2g3g8f6f1g2f8b4f2f4b4c3b2c3 13 372 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6 h2h4g6h4b2b3h4g6c1b2g8f6 13 -362 e2e4e7e5g1f3b8c6f3g1g8f6 d2d3d7d5b1d2c8e6g1f3d8d7f1e2d5e4d3e4e8c8e1g1 11 -96 e2e4e7e5g1f3b8c6f3g1g8f6b1c3 d7d5e4d5f6d5f1b5d5c3d2c3d8d1e1d1c8e6c1e3 10 89 e2e4e7e5g1f3b8c6f3g5d8g5 b1c3g5d8g2g3f8e7f1g2h7h5 14 -734 e2e4e7e5g1f3b8c6f3g5d8g5b1c3 g5g6c3b5e8d8d2d4g6e4f1e2e4g2e2f3g2h3 14 726 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8 f1b5c6d4b5c4d7d6e1g1 13 -753 e2e4e7e5g1f3b8c6f3h4d8h4 b1c3c6d4g2g3h4d8f2f4e5f4f1c4d7d5e4d5g8f6e1g1 14 -752 e2e4e7e5g1f3b8c6f3h4d8h4b1c3 f8c5g2g3h4d8f2f4e5f4c3d5f4g3h2g3 14 733 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4 d2d3c7c6g2g3h4d8f1g2h7h5h2h3 13 -748 e2e4e7e5g1f3b8c6g2g3g8f6 d2d3d7d5e4d5f6d5f1g2c8f5e1g1f7f6d3d4 11 0 e2e4e7e5g1f3b8c6g2g3g8f6d2d3 d7d5e4d5d8d5b1c3f8b4f1g2c8g4h2h3e5e4h3g4e4f3d1f3 12 3 e2e4e7e5g1f3b8c6g2g4g8f6 b1c3f8c5g4g5f6g4d2d4e5d4c3d5e8g8h1g1 10 -94 e2e4e7e5g1f3b8c6g2g4g8f6b1c3 d7d5g4g5d5e4g5f6e4f3f6g7f8g7h1g1 11 209
e2e4e7e5g1f3b8c6h1g1f8c5 f1c4g8e7b1c3e8g8d2d3 8 -43 e2e4e7e5g1f3b8c6h1g1f8c5b1c3 g8f6f1c4e8g8g1h1c6d4d2d3c7c6f3d4e5d4c3e2d7d5e4d5 12 110 e2e4e7e5g1f3b8c6h2h3g8f6 b1c3d7d5e4d5f6d5f1b5 11 12 e2e4e7e5g1f3b8c6h2h3g8f6b1c3 f8b4f1d3d7d5e4d5f6d5e1g1e8g8c3d5d8d5 11 8 e2e4e7e5g1f3b8c6h2h4g8f6 b1c3d7d5e4d5f6d5f1b5c8g4e1g1d5c3d2c3d8d1f1d1f8d6 13 -38 e2e4e7e5g1f3b8c6h2h4g8f6b1c3 d7d5e4d5f6d5f1b5d5c3b2c3f8d6d2d4e5d4d1e2d8e7e2e7 11 18 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3 f8d6e1g1e8g8c2c4c7c6f1e1b8d7d3e4d5e4e1e4 8 -48 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6 e1g1f8e7c2c4e4f6b1c3e8g8c4d5f6d5 10 43 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1 f8e7f1e1e8g8d3e4d5e4e1e4c8f5e4e2e7f6 9 -40 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7 f1d3d6d5e1g1e8g8 11 49 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3 d6d5e1g1b8c6c2c4c8g4b1c3e4c3b2c3d5c4d3c4e8g8h2h3 13 -39 e2e4e7e5g1h3d7d5 d2d3g8f6b1d2b8c6h3g5f8c5c2c3 12 -92 e2e4e7e5g1h3d7d5d2d3 g8f6b1d2b8c6c2c3f8c5h3g5e8g8f1e2 12 96 e2e4e7e5g2g3d7d5 d2d3d5e4d3e4d8d1e1d1g8f6b1d2 8 -56
e2e4e7e5g2g3d7d5e4d5 d8d5d1f3d5d6f1g2b8c6g1e2g8f6f3b3a7a5d2d3 10 81 e2e4e7e5g2g4d7d5 e4d5d8d5d1f3d5d7h2h3b8c6b1c3c6d4f3e4f7f5 11 -156 e2e4e7e5g2g4d7d5d2d3 d5e4b1c3e4d3f1d3b8c6d1e2 11 191 e2e4e7e5g2g4d7d5d2d3d5e4 h2h3e4d3f1d3h7h5g4g5g8e7g1f3b8c6d1e2c8f5d3f5e7f5 11 -170 e2e4e7e5h2h3g8f6b1c3 b8c6g1f3f8b4f1b5c6d4b5d3d7d5f3d4e5d4c3d5f6d5 9 27 e2e4e7e5h2h4g8f6 g1f3b8c6b1c3f8b4c3d5f6e4c2c3b4e7d2d4e5d4c1f4 11 -35 e2e4e7e5h2h4g8f6b1c3 f8c5g1f3d7d6c3a4f6e4a4c5e4c5d2d4e5d4d1d4 9 28 e2e4e7e5h2h4g8f6b1c3f8c5 g1f3d7d6d2d4e5d4f3d4e8g8d4b3c5b4f2f3d6d5e1f2b4c3 9 -62 e2e4e7e6a2a3d7d5 e4d5e6d5d2d4g8f6f1d3c7c5g1f3b8c6d4c5f8c5e1g1e8g8 12 -4 e2e4e7e6a2a3d7d5e4d5 e6d5g1f3g8f6d2d4c8e6f1d3f8d6e1g1e8g8f1e1 11 0 e2e4e7e6a2a4d7d5 e4e5c7c5c2c3b8c6d2d4g8e7g1f3c5d4c3d4d8b6b1c3 10 -11 e2e4e7e6a2a4d7d5e4d5 e6d5g1f3g8f6d2d4f8d6f1d3e8g8e1g1c8g4h2h3 11 10 e2e4e7e6a2a4d7d5e4d5e6d5 d2d4g8f6g1f3f8d6f1d3e8g8e1g1c8g4c1g5b8c6 11 -6 e2e4e7e6b1a3d7d5 e4d5e6d5c2c3f8a3d1a4b8c6a4a3d5d4d2d3g8e7f1e2 11 -30
e2e4e7e6b1a3d7d5e4d5f8a3 b2a3e6d5d2d4b8c6f1b5g8e7g1e2e8g8 10 -28 e2e4e7e6b1c3d7d5 d2d4g8f6c1g5d5e4c3e4f8e7e4f6e7f6g5f6d8f6g1f3b8d7 10 27 e2e4e7e6b1c3d7d5d2d4 g8f6e4e5f6d7f2f4c7c5c3e2b8c6c2c3c5d4e2d4 12 -26 e2e4e7e6b2b3d7d5 c1b2b8c6f1b5g8e7b1c3a7a6b5c6e7c6 11 -8 e2e4e7e6b2b3d7d5c1b2 b8c6e4d5e6d5f1b5c8d7d1e2d8e7g1f3e7e2b5e2g8f6b1c3 11 7 e2e4e7e6b2b4f8b4 c2c3b4e7d2d4d7d5e4e5a7a6f1d3c7c5b1d2b8c6d2f3 11 -97 e2e4e7e6b2b4f8b4c2c3b4e7 d2d4d7d5e4e5c7c5f1d3c8d7g1e2b8c6e1g1c5c4 11 -89 e2e4e7e6c2c3d7d5 e4e5d5d4g1f3b8c6d2d3d8d5c3d4c6d4d1a4d5c6a4c6d4c6 10 -5 e2e4e7e6c2c3d7d5e4e5 d5d4g1f3b8c6f1d3g8e7e1g1e7g6d3g6f7g6d2d3 10 -23 e2e4e7e6c2c4d7d5 e4d5e6d5c4d5g8f6f1b5c8d7b5c4b7b5 11 6 e2e4e7e6c2c4d7d5e4d5 e6d5c4d5g8f6f1c4f6d5g1f3d5b6c4e2f8d6e1g1c7c5 14 -4 e2e4e7e6d1e2c7c5 g1f3b8c6c2c3g8f6g2g3d7d5e4d5d8d5 10 14 e2e4e7e6d1e2c7c5g1f3 b8c6g2g3f8e7f1g2d7d5 9 16 e2e4e7e6d1f3c7c5 b2b3b8c6c1b2g8f6e4e5f6d5f3g3c6d4b2d4c5d4 10 -35
e2e4e7e6d1f3c7c5f3e2 g8e7g1f3b8c6g2g3g7g6f1g2f8g7e1g1e8g8f1e1e6e5 12 36 e2e4e7e6d1g4d7d5 e4d5e6d5g4d1d5d4g1f3g8f6d2d3f8e7f1e2c7c5c1g5d8a5 13 -54 e2e4e7e6d1g4d7d5e4d5 e6d5g4d1g8f6g1f3f8d6f1e2e8g8e1g1f8e8 13 69 e2e4e7e6d1h5d7d5 e4d5e6d5d2d4g8f6h5d1f8d6 10 -56 e2e4e7e6d1h5d7d5d2d3 c7c5h5e2b8c6g1f3g8f6g2g3 10 58 e2e4e7e6d1h5d7d5d2d3b8c6 h5e2e6e5g1f3g8f6e4d5d8d5c1d2c8e6b1c3d5d6g2g3c6d4 10 -67 e2e4e7e6d2d3d7d5 e4e5f7f6g1f3c7c5g2g3 10 6 e2e4e7e6d2d3d7d5b1d2 f8e7g1f3c7c5g2g3b7b6f1g2g8f6 12 0 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7 d1g4d8a5c1d2e8f8h2h4h7h6 12 84 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7h2h4 b8c6g1f3d8a5c1d2h7h6 10 -51 e2e4e7e6d2d4d7d5b1c3g8f6 e4e5f6d7c3e2c7c5c2c3c5d4 10 37 e2e4e7e6d2d4d7d5b1c3g8f6e4e5 f6d7f2f4c7c5g1f3b8c6c1e3d8b6f1b5 11 -33 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5 g1f3c5c4d3e2g8f6b2b3c4b3a2b3f8d6c1a3 10 3 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3 c5c4d3e2g8f6b2b3c4b3a2b3f8e7e1g1e8g8b1d2 12 -11
e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3c5c4 d3e2f8b4c2c3 11 46 e2e4e7e6d2d4d7d5e4d5e6d5g1f3 g8f6c2c3f8d6f1d3e8g8e1g1c7c5d4c5d6c5 10 -4 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6 b1c3f8d6c1g5c8e6c3b5d6b4c2c3 9 16 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6f1d3 f8d6e1g1e8g8c1g5c8g4b1d2h7h6g5h4f8e8 11 -17 e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3c8d7 f1e2g8e7d4c5e7g6b2b4c6e5f3e5g6e5e1g1f8e7 8 22 e2e4e7e6e1e2d7d5 e4d5e6d5e2e1g8f6d2d4f8d6b1c3e8g8f1e2c7c5 11 -86 e2e4e7e6e1e2d7d5d2d3 f8c5e4d5e6d5e2e1c5b6g1f3g8f6 9 79 e2e4e7e6e1e2d7d5d2d3b8c6 e2e1d5e4d3e4d8d1e1d1c8d7b1c3e8c8f1d3f8c5 13 -65 e2e4e7e6e4e5c7c5 c2c3d7d6g1f3b8c6d2d4c5d4e5d6f8d6f3d4g8f6d4c6b7c6 10 -22 e2e4e7e6e4e5c7c5g1f3 g8e7c2c3b8c6b1a3e7g6a3c4b7b5c4d6f8d6e5d6 9 21 e2e4e7e6f1a6b8a6 g1e2b7b6c2c4c8b7b1c3g8f6e4e5f6g4 14 -766 e2e4e7e6f1a6b8a6g1f3 b7b6a2a3c7c5e1g1c8b7f1e1g8f6e4e5f6d5d2d3 14 764 e2e4e7e6f1a6b8a6g1f3d7d5 e4d5e6d5e1g1f8d6f1e1g8e7e1e3e8g8e3e1 13 -790 e2e4e7e6f1b5a7a6 b5e2d7d6g1f3g8f6d2d3c7c5c2c3 10 13
e2e4e7e6f1b5a7a6b5e2 d7d5e4d5e6d5g1f3g8f6d2d4c8f5e1g1f8e7f1e1b8c6 13 6 e2e4e7e6f1c4d7d5 e4d5e6d5c4b3g8f6d2d4f8d6g1f3e8g8e1g1h7h6f1e1c8g4 14 -28 e2e4e7e6f1c4d7d5e4d5 e6d5c4e2f8d6g1f3g8f6e1g1h7h6d2d4e8g8h2h3c8f5 14 31 e2e4e7e6f1c4d7d5e4d5e6d5 c4e2g8f6g1f3f8d6d2d4b8c6e1g1e8g8c1g5 11 -26 e2e4e7e6f1d3d7d5 b1c3d5e4d3e4g8f6d2d4f6e4 9 -4 e2e4e7e6f1d3d7d5e4d5 e6d5g1f3f8d6e1g1g8e7d3e2h7h6f1e1 12 14 e2e4e7e6f1e2d7d5 e4d5e6d5d2d4g8f6g1f3f8d6c1g5h7h6g5h4e8g8 14 7 e2e4e7e6f1e2d7d5e4d5 e6d5g1f3g8f6e1g1f8d6c2c4e8g8 11 -3 e2e4e7e6f2f3c7c5b1c3 b8c6f3f4d7d5d2d3g8e7g1f3d5d4 10 59 e2e4e7e6f2f4d7d5b1c3 d5e4c3e4b7b6f1b5c8d7b5d7d8d7g1f3 8 18 e2e4e7e6g1e2d7d5 e4d5e6d5g2g3g8f6f1g2f8d6e1g1c7c6d2d3 12 -17 e2e4e7e6g1e2d7d5e4d5 e6d5d2d4g8f6b1c3f8d6c1g5c7c6e2g3 11 22 e2e4e7e6g1f3d7d5 e4e5c7c5c2c3d5d4c3d4c5d4f1d3b8c6e1g1g8e7d3e4 11 27 e2e4e7e6g1f3d7d5e4d5 e6d5d2d4g8f6f1d3c7c5d3b5b8c6e1g1f8e7d4c5 14 -18
e2e4e7e6g1h3d7d5 e4d5e6d5d2d4c8h3g2h3d8d7c2c3b8c6 12 -39 e2e4e7e6g1h3d7d5e4d5 e6d5d2d4c8h3g2h3b8c6f1g2f8d6e1g1g8e7b1c3 12 33 e2e4e7e6g2g3d7d5 e4e5c7c5c2c3b8c6d2d4g8e7g1f3e7f5f1g2f8e7e1g1e8g8 10 -8 e2e4e7e6g2g3d7d5e4e5 c7c5g1f3b8c6f1g2d8c7d1e2f7f6e5f6g8f6e1g1f8e7d2d3 13 -14 e2e4e7e6g2g3d7d5e4e5c7c5 c2c3d5d4d2d3d4c3b2c3c8d7g1f3 11 15 e2e4e7e6g2g4d7d5 d2d3b8c6f1g2d5e4d3e4d8d1e1d1c8d7h2h3e8c8 10 -70 e2e4e7e6g2g4d7d5d2d3 b8c6b1c3d5d4c3e2e6e5h2h3 11 83 e2e4e7e6h2h3c7c5 g1f3a7a6c2c4 10 9 e2e4e7e6h2h3c7c5g1f3 b8c6b1c3c6d4f1d3g8e7f3d4c5d4c3e2e7c6e1g1d7d5e4d5 10 -16 e2e4e7e6h2h3c7c5g1f3b8c6 b1c3f8e7f1c4a7a6d2d4c5d4f3d4g8f6d4c6b7c6 10 19 e2e4e7e6h2h4d7d5 e4e5c7c5g1f3b8c6c2c3 12 16 e2e4e7e6h2h4d7d5e4e5 c7c5g1f3b8c6c2c3d5d4d2d3d8c7c1f4 12 8 e2e4g8f6e4e5f6d5c2c4 d5b6d2d4d7d6e5d6e7d6f1d3b8c6g1e2c6b4e1g1b4d3d1d3 12 -72 e2e4g8f6e4e5f6d5c2c4d5b6 g1f3d7d6d2d4g7g6a2a4a7a5b1c3f8g7 10 65
e2e4g8f6e4e5f6d5d2d4d7d6 c2c4d5b6g1f3d6e5f3e5g7g6 13 63 e2e4g8f6e4e5f6d5d2d4d7d6c2c4 d5b6e5d6e7d6b1c3b8c6g1f3c8g4c1e3f8e7h2h3g4h5g2g4 11 -55 e2e4g8f6e4e5f6d5g1f3 d7d6c2c4d5b6e5d6e7d6d2d4f8e7a2a4c8f5f1d3 13 -59 e2e4g8f6e4e5f6d5g1f3d7d6 c2c4d5b6d2d4d6e5f3e5g7g6 10 76 f2f3e7e5 b1c3g8f6e2e4d7d5d2d4e5d4d1d4b8c6f1b5d5e4d4d8e8d8 11 -57 f2f3e7e5e2e3 d7d5d2d4b8c6g1e2f8d6b1c3g8f6c3b5 10 83 f2f4g8f6 e2e3c7c5g1f3b8c6f1e2g7g6 10 -18 f2f4g8f6g1f3 g7g6c2c4c7c5b1c3f8g7e2e4d7d6d2d4 12 30 f2f4g8f6g1f3c7c5 c2c4e7e6e2e3d7d5c4d5e6d5f1b5b8c6e1g1 9 -35 g1f3d7d5a2a3c7c5 e2e3b8c6f1b5e7e6d2d4c8d7e1g1g8f6b1d2 9 -4 g1f3d7d5a2a3c7c5c2c3 c8f5d2d4e7e6c1f4g8f6b1d2b8d7 10 20 g1f3d7d5a2a4c7c5 e2e3e7e6d2d4g8f6f1e2f8e7d4c5e7c5e1g1b8c6 11 -3 g1f3d7d5a2a4c7c5e2e3 b8c6f1b5g8f6d2d4e7e6e1g1d8c7b5e2 11 16 g1f3d7d5a2a4c7c5e2e3b8c6 f1b5g8f6e1g1d8c7d2d4a7a6 8 -11
g1f3d7d5b1a3c7c5 c2c3g8f6d2d4c5d4c3d4b8c6e2e3c8f5 11 -34 g1f3d7d5b1c3d5d4 c3e4f7f5e4g3b8c6e2e3d4e3f2e3h7h5f1c4 11 -12 g1f3d7d5b1c3d5d4c3e4 e7e5e2e3g8f6f1b5c7c6e4f6d8f6b5d3c8g4h2h3 11 22 g1f3d7d5b1c3d5d4c3e4e7e5 e2e3g8f6d2d3b8c6e3d4e5d4f1e2c8f5e1g1f6e4d3e4f5e4 12 -10 g1f3d7d5b2b3c8g4 c1b2e7e6e2e3g8f6f1e2c7c6c2c4f8d6e1g1 10 7 g1f3d7d5b2b3c8g4e2e3 e7e5h2h3g4f3d1f3g7g6c1b2f8g7f3g3b8c6f1b5 10 -11 g1f3d7d5b2b4g8f6 a2a3c8f5e2e3a7a5b4a5e7e6f1e2f8d6e1g1 11 -16 g1f3d7d5b2b4g8f6c1b2 e7e5f3e5f8b4g2g3b8d7e5d3b4d6f1g2 12 28 g1f3d7d5b2b4g8f6c1b2e7e5 f3e5f8b4e2e3e8g8f1e2f8e8e1g1b4d6 12 -21 g1f3d7d5c2c3c7c5 d2d4e7e6c1f4f8d6f4d6d8d6b1d2g8f6e2e3e8g8f1d3b8c6 12 2 g1f3d7d5c2c3c7c5d2d4 e7e6e2e3f8d6f1d3g8f6b1d2d8c7e1g1e8g8 11 -9 g1f3d7d5c2c4d5d4 e2e3c7c5b2b4c5b4f3d4e7e5d4c2g8f6d2d4f8e7 14 0 g1f3d7d5c2c4d5d4b2b4 g8f6g2g3c7c5c1b2d8b6b4b5b6c7f1g2e7e5 9 14 g1f3d7d5d2d3g8f6 g2g3c7c5c2c4d5d4f1g2b8c6e1g1e7e5e2e3f8d6e3d4e5d4 10 -20
g1f3d7d5d2d3g8f6g2g3 c7c5f1g2b8c6c2c4e7e5 9 14 g1f3d7d5d2d4 e7e6c2c4d5c4d1a4b8c6b1c3 9 -18 g1f3d7d5d2d4g8f6 c2c4e7e6b1c3f8b4c1g5e8g8e2e3c7c5a2a3b4c3b2c3 11 19 g1f3d7d5d2d4g8f6c2c4 e7e6b1c3c7c5e2e3b8c6a2a3c5d4 10 -14 g1f3d7d5e2e3g8f6 c2c4e7e6b1c3f8e7d2d4e8g8f1d3d5c4d3c4c7c5 12 10 g1f3d7d5e2e3g8f6d2d4 e7e6f1e2f8d6b2b3c7c5e1g1c5d4e3d4e8g8 13 -7 g1f3d7d5e2e3g8f6d2d4e7e6 f1d3c7c5e1g1b8c6b2b3f8e7c1b2b7b6d1e2 10 14 g1f3d7d5e2e4d5e4 f3e5b8d7e5d7c8d7d2d3e4d3f1d3g7g6 11 -112 g1f3d7d5e2e4d5e4f3g5 c8f5g2g4f5g6b1c3h7h5g5e4h5g4d1g4 10 105 g1f3d7d5f3d4e7e5 d4b3g8f6d2d3c8e6e2e3a7a5a2a4f8d6f1e2e8g8e1g1 11 -93 g1f3d7d5f3d4e7e5d4b3 g8f6e2e3 9 115 g1f3d7d5f3e5f7f6 e5f3e7e5d2d4e5e4f3d2f6f5c2c4g8f6c4d5e4e3f2e3f6d5 11 -52 g1f3d7d5f3e5f7f6e5f3 e7e5d2d4e5e4f3d2f6f5c2c4c7c6c4d5c6d5b1c3c8e6 13 52 g1f3d7d5f3e5f7f6e5f3e7e5 e2e3e5e4f3g1f6f5c2c4d5d4e3d4d8d4g1e2d4c4 13 -59
g1f3d7d5f3g1e7e5 e2e3g8f6d2d4e5e4c2c4c7c6b1c3f8d6g1e2e8g8c4d5c6d5 13 -85 g1f3d7d5f3g1e7e5c2c3 f8d6d2d3g8f6e2e4h7h6g1f3e8g8d1c2c7c5 11 112 g1f3d7d5f3g5e7e5 d2d3g8f6g5f3b8c6g2g3h7h6f1g2f8d6e1g1e8g8b1d2 12 -97 g1f3d7d5f3g5e7e5d2d3 h7h6g5f3b8c6e2e4g8f6b1d2c8e6c2c3g7g5f1e2g5g4f3h4 12 96 g1f3d7d5f3h4e7e5 g2g3g7g5h4g2b8c6c2c3 11 -115 g1f3d7d5f3h4e7e5g2g3 f8e7d2d4e7h4g3h4d8h4d4e5c8e6f1g2g8e7 10 125 g1f3d7d5g2g3g7g6 d2d4f8g7f1g2g8f6e1g1e8g8 12 10 g1f3d7d5g2g3g7g6d2d4 g8f6c2c4c7c6b1c3f8g7c4d5c6d5f1g2 10 -18 g1f3d7d5g2g3g8f6f1g2g7g6 c2c4d5c4d1a4f6d7a4c4f8g7d2d4 10 22 g1f3d7d5g2g3g8f6f1g2g7g6c2c4 d5c4d1a4f6d7a4c4f8g7b1c3 9 -13 g1f3d7d5g2g3g8f6f1g2g7g6c2c4c7c6 d2d4f8g7e1g1e8g8b2b3f6e4c1b2a7a5b1c3 12 18 g1f3d7d5g2g3g8f6f1g2g7g6d2d4 f8g7e1g1e8g8c2c4c7c6a2a4a7a5f3e5b8a6b1c3d5c4e5c4 13 -16 g1f3d7d5g2g4c8g4 f1g2b8d7c2c4d5c4d1a4c7c6a4c4g8f6d2d4e7e6b1d2f8d6 13 -198 g1f3d7d5g2g4c8g4f1g2 e7e6d2d4b8c6c2c4d5c4d1a4d8d7a4c4g4f3 13 214
g1f3d7d5h1g1c7c5 c2c3g7g6d2d4 13 -68 g1f3d7d5h1g1c7c5e2e3 d8c7d2d4g8f6g1h1e7e6f1e2b8c6b2b3 10 57 g1f3d7d5h2h3g8f6d2d4 e7e6c2c4c7c5e2e3c5d4e3d4f8b4b1d2e8g8a2a3b4e7f1d3 12 0 g1f3d7d5h2h4c7c5 c2c3b8c6d2d4g8f6c1f4c5d4c3d4c8g4b1c3 9 -25 g1f3d7d5h2h4c7c5e2e3 b8c6d2d4c8g4c2c4e7e6c4d5e6d5 11 53 g1f3e7e6 b1c3d7d5e2e4d5e4c3e4 9 34 g1f3e7e6d2d4 g8f6e2e3d7d5c2c4c7c5b1c3 11 -14 g1f3e7e6d2d4g8f6 e2e3d7d5c2c4f8e7f1e2e8g8 10 14 g1f3g8f6c2c4 e7e6d2d4d7d5b1c3c7c5c4d5c5d4d1d4e6d5c1g5b8c6g5f6 13 -19 g1f3g8f6c2c4c7c5 b1c3b8c6d2d4c5d4f3d4e7e6e2e4f8c5c1e3 12 21 g1f3g8f6g2g3g7g6 f1g2f8g7c2c4e8g8d2d4c7c6b1c3d7d5d1b3d5c4b3c4 11 17 g1f3g8f6g2g3g7g6f1g2 d7d5c2c4d5d4e2e3b8c6e3d4 9 -10 g1h3e7e5 d2d4e5d4d1d4b8c6d4d1d7d5g2g3h7h5f1g2h5h4 13 -47 g1h3e7e5d2d4 e5d4d1d4b8c6d4d2g8f6g2g3d7d5f1g2c8h3g2h3h7h5d2e3 10 59
g2g3d7d5f1g2e7e5 d2d4e5d4g1f3g8f6f3d4c7c5 9 -22 g2g3d7d5f1g2e7e5d2d4 e5d4d1d4g8f6g1f3f8e7d4d3e8g8e1g1c7c5c2c4 9 26 g2g3d7d5g1f3 c7c5f1g2b8c6d2d4c5d4f3d4 9 15 g2g3e7e5 c2c4c7c6g1f3e5e4f3d4d7d5c4d5c6d5d2d3f8c5d3e4 10 20 g2g4d7d5 c2c4b8c6f1g2d5d4g2c6b7c6d1a4c8g4 9 -116 g2g4d7d5h2h3 h7h5g4g5e7e5d2d4e5d4d1d4b8c6d4d3c8e6c1f4g8e7e2e3 11 146 g2g4d7d5h2h3e7e5 d2d3h7h5g4h5g8f6c1g5c8e6f1g2 13 -127 h2h3e7e5 e2e4g8f6b1c3f8b4g1f3e8g8f3e5f8e8e5g4f6e4c3e4e8e4 11 -22 h2h3e7e5e2e4g8f6 g1f3f6e4d2d3e4f6f3e5d8e7d1e2d7d6 10 -18 h2h4e7e5 c2c4g8f6b1c3f8b4 13 -28
]=]
	for path,line,d,v in more:gmatch("(%w+) (%w+) (%d+) (%-?%d+)") do
		local pos=build(path) local k=key(pos) local old=index[k]
		if not old or old.engine~="19" or old.options[1][3]<tonumber(d) then
			local pv={} for u in line:gmatch("....") do pv[#pv+1]=u end
			index[k]={position=pos,options={{pv,tonumber(v),tonumber(d)}},engine="19"}
		end
	end
	-- 19 Lite, 5000 nodes per position. Decode on first lookup and verify board and legal move.
	local extension={}
	local packed=[=[4020817546467778 e2e4c7c5g1f3d7d6c2c3g8f6d1c2d8c7 f1b5c8d7 7 17 2233670500524318 d2d4f7f5c1g5g7g6b1c3h7h6g5h4f8g7e2e3 c7c6f1d3 9 -55 2699178280127585 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4g1f3d4e2 f3h4e2c1 10 -124 286382415500461 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3g8f6 g1f3a8a5d2d4e5d4 13 -715 1700722886811848 d2d4d7d5c2c3e7e6c1f4g8f6b1d2f8d6 e2e3c7c5 8 16 1918566709736628 e2e4e7e5g2g3d7d5d2d3d5e4d3e4d8d1e1d1 c8e6c1e3g8f6f2f3 8 50 4052227424752375 g1f3d7d5b2b3c8g4e2e3e7e5h2h3g4f3d1f3 g8f6c1b2 7 -15 265223676157652 e2e4e7e6a2a4d7d5e4e5c7c5 c2c3b8c6d2d4c5d4 10 -10 4264327294805613 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2g8f6g1f3 h4e4c4f7 9 85 1414726154980536 d2d4d7d5c2c4e7e6d1a4c8d7a4c2c7c5d4c5b8a6 g1f3a8c8 8 -46 491900815774016 e2e4c7c6a2a3d7d5e4e5c6c5c2c3 b8c6d2d4 10 -11 4151487736491056 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6d1d2f8e7e1c1b8d7 f2f4b7b5 9 34 1495312475396915 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6e7f3e5e7g6 e5g6h7g6b1c3c7c6 14 -426 4485633674155411 d2d4f7f5g2g3g8f6f1g2d7d5g1h3e7e6c2c4f8d6c4d5 e6d5c1f4e8g8e2e3 11 -34 1626711723606598 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6h2h3 f8g7f1d3e8g8g1f3 9 -77 932897101418077 e2e4e7e6d1f3c7c5b2b3b8c6c1b2g8f6e4e5f6d5 b1a3c6d4 6 -13 894526651000894 c2c4e7e5h2h3g8f6d2d3d7d5c4d5 f6d5e2e3 7 23 1226244454123125 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5b1c3a7a6c4b3b7b5e3e4 c5d4f3d4 10 12 3283904004588513 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6f1c4 f6d5b1c3 7 14 17018096823357 c2c4e7e5g1h3g8f6b1c3b8c6g2g3d7d5c4d5f6d5f1g2 c8e6h3g5d8g5c3d5 9 61 1715583291050726 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5d3f5a5f5 d1e2b8d7 9 46 1623305108999610 c2c4e7e5d2d4e5d4d1d4g8f6c1g5f8e7 b1c3h7h6g5h4e8g8 9 -5 4367364391311078 d2d4g8f6e1d2c7c5e2e3d7d5 d2e1b8c6 9 -65 1385819963036057 e2e4c7c6b2b3d7d5e4e5c8f5d2d4 e7e6c1e3f5g6 9 -1 2134363447582592 e2e4e7e5g1f3b8c6d2d4e5d4f1c4g8f6b1d2 d7d6d2b3 7 26 1032768475943207 d2d4d7d5a2a3c7c6b1c3g8f6g1f3c8f5f3h4 e7e6g2g3b8d7c1f4 11 4 565636366024817 d2d4d7d5b1c3g8f6c1f4c8f5g1f3c7c6f3h4 f5g6e2e3 9 -17 2481296782056104 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3c5b4e3d2 e8g8c3d5 8 -6 3135157924960273 d2d4g8f6c2c4e7e6d1d3d7d5g1f3 c7c5e2e3 8 29 742109491924293 d2d4g8f6b2b4d7d5e2e3c8f5f1d3f5g6 g1f3e7e6 7 -16 3237174702821040 e2e4c7c5f1e2b8c6g1f3g8f6b1c3e7e5e1g1d7d6 a2a4f8e7 7 11 3300168127963090 c2c4e7e5c4c5f8c5e2e3b8c6a2a3 c5b6b2b4d7d5f1b5 11 235 2937077920076189 e2e4e7e5e1e2g8f6d2d3d7d5e4d5f6d5e2e1 b8c6b1c3 9 115 1602371077487833 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6b1c3d8c7h2h3 f8b4c1d2 8 -27 4488851442568422 d2d4g8f6c2c4g7g6b1c3d7d5c1g5 f6e4g5f4e4c3b2c3 10 -11 52635774969047 d2d3g8f6e2e4e7e5g2g3b8c6f1g2d7d5 e4d5f6d5g1f3c8g4 10 -13 2068393952452309 e2e4c7c5f1e2b8c6g1f3g8f6b1c3 e7e6d2d4 7 -15 4137128123205482 e2e4c7c5g1f3d7d6f3e5d6e5d1h5d8c7b1c3b8c6 c3d5c7d6f1b5c8d7 12 -654 1062920970720068 d2d4d7d5c2c4e7e6a2a3d5c4e2e3a7a6f1c4c7c5 g1f3b7b5 7 12 379691661796449 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6e2f1f8e7f1g1h7h6d2d4e5d4 c2c3e8g8c3d4d7d5 12 -636 3435573167051992 g1f3d7d5h1g1c7c5e2e3d8c7d2d4g8f6 g1h1c8g4f1e2 9 -52 4035119337238372 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3b8c6d4d5c6b4c3b5d6d8 c2c4c7c6d5c6b7c6 11 105 1133545129378238 e2e4e7e5g1f3b8c6h2h4g8f6b1c3d7d5e4d5 f6d5f1c4 9 41 2787217770307027 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6b1c3 f8g7d4c6d7c6d1d8 11 -56 3694344718209260 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6g1f3 f6d5b1c3 8 -18 4057475959018156 e2e4c7c6h2h4d7d5e4e5d5d4g1f3 c8g4d2d3 9 -27 567689427895561 d2d4g8f6g1f3d7d5c2c4d5c4e2e3c7c5f1c4 e7e6e1g1 8 -34 2695084379026906 d2d4g8f6g2g4f6g4e2e4d7d5h2h3g4f6e4e5 f6e4c2c4 10 98 110097732723931 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6f1d3f8e7 e3e4c8b7 8 7 2742151817294930 e2e4e7e5f2f4e5f4g1f3g8f6 b1c3d7d5 10 -4 4363041417044916 c2c4e7e5d1c2g8f6b1c3b8c6e2e3d7d5 c4d5f6d5 8 -24 451571659520220 e2e4e7e5g1f3b8c6d1e2f8c5g2g3g8f6f1g2d7d5e4d5 d8d5b1c3 10 -1 914780581769070 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6d2d4e5d4f3d4a7a6d4c6d7c6 b5e2d8e7 10 -1 1630855052280197 e2e4e7e6b1a3d7d5e4d5e6d5c2c3f8a3d1a4b8c6 a4a3d5d4 8 -33 656798127565015 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6f1g2e7e5 d2d3f8g7c2c3g8e7 8 -8 2006995509958900 d2d4d7d5c2c4e7e6f2f4c7c5e2e3f8e7b1c3 g8f6g1f3e8g8d4c5 10 32 826614298899137 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6d2d4c8g4d4d5c6d4f3d4e5d4 d1d4g4d7c1f4g8f6 13 -601 1294305626574820 e2e4c7c5f2f4e7e6g1f3d7d5f1b5 c8d7b5d7 10 -5 4028845917475271 e2e4e7e5d1g4g8f6g4e2f8c5 f2f4d7d6 6 -101 1315754283382561 c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2d5b6e1g1f8e7a2a4a7a5 e2e3c8e6 8 1 925427142298855 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3b5d7d6e1g1f8e7c2c3g8f6 d2d4e5d4c3d4e8g8 13 -688 1586952530019394 g2g4d7d5h2h3e7e5d2d3h7h5g4h5g8f6c1g5c8e6 h3h4d8d6 6 -120 1826160929064148 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8f3e5d7d6e5d3f8e7e1g1 g8f6f1e1e8g8h2h3 12 484 2442199355403648 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3d5d7d6e2c4g8f6 d2d4f6d5e4d5c6d4 14 -561 4097920290076766 d2d4d7d5c2c4e7e6d1b3c7c5g1f3c5d4c4d5e6d5f3d4f8c5 e2e3b8c6 8 -10 4036801758642713 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5f3e5a5c4d3c4f6e4d1d5 e8g8d5e4 9 51 1564260928314467 e2e4c7c6b2b3d7d5e4d5c6d5g1f3b8c6f1b5c8g4 h2h3g4h5 8 3 596842758308025 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3h7h6 c2c3d7d5e4d5f6d5 10 35 2844537489162490 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5g1f3f8g7 c4d5c6d5 10 12 1812339916131001 d2d4g8f6b1c3d7d5g1f3e7e6c1g5f8e7g5f6 e7f6e2e4e8g8e4e5 10 9 655824482736941 d2d4g8f6a2a3d7d5g1f3e7e6e2e3c7c5f1e2c5d4e3d4 d8c7e1g1 8 -10 1879488959958791 d2d4g8f6c2c4e7e6c1g5h7h6g5f6d8f6e2e3c7c5 b1c3c5d4e3d4b8c6 11 -10 1898359990512795 e2e4c7c5f1c4e7e6g1f3a7a6c4b3b7b5d2d3c8b7 e1g1b8c6 9 9 3132032430462819 e2e4e7e5g2g3d7d5e4d5d8d5d1f3 d5c5c2c3 8 112 3869427489155409 e2e4e7e6g2g3d7d5e4e5c7c5c2c3d5d4d2d3 d4c3b1c3g8e7g1f3 11 6 3985245199427433 e2e4c7c6e4e5d7d6e5d6e7d6d2d4 g8f6f1d3 9 -6 2641201293958945 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4g2g3 h4d8f2f4d7d6c3d5 14 646 1342197889152033 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2g8e7 f3e5c6e5b2e5e7g6 15 -590 2544696306592616 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7g1f3h7h6g5h4f6e4h4e7d8e7 e2e3e4c3b2c3e8g8 11 22 1664105910157952 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3d1f3 d7d6b1c3g8f6d2d4 13 493 540730256726778 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6f1c4f8g7 a2a4e8g8g1f3c8g4 10 65 1545047329042863 g2g4d7d5c2c4b8c6f1g2d5d4g2c6 b7c6h2h3h7h5g4g5 10 147 21443888703933 e2e4e7e6e4e5c7c5g1f3g8e7c2c3b8c6b1a3e7g6 d2d4c5d4 9 -12 724851308136633 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6h2h4g6h4b2b3h4g6 c1b2d7d6d1f3c7c6 12 -373 844588176565624 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3c5b4e3d2d7d6 a2a3b4c3 7 10 248183081573375 d2d4d7d5c1f4g8f6e2e3c7c5d4c5e7e6b2b4 b7b6f1b5 8 -4 924402995422919 e2e4c7c5h2h3g7g6f1c4g8f6 b1c3b8c6 9 11 2818043985739763 d2d4d7d5d1d2g8f6g1f3c7c5 c2c4f6e4d2c2d8a5 8 -18 2687378160958922 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6d2d3 d4e3c1e3 8 12 2631003679327670 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7e1g1d7d6d2d4e5d4f1e1 g8f6e4e5d6e5f3e5 13 568 4126938231539137 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6d1a4c8d7a4b3 e6d5c4d5b8a6c1g5 9 -43 2367364173519901 d2d4d7d5c2c4e7e6d1c2d5c4e2e3b7b5a2a4 c7c6g1f3 8 20 2144118160753172 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4f1b5c6d4c3a2d4f3d1f3 b4c5b2b4 9 15 90559227301080 g1f3d7d5b2b4g8f6c1b2e7e5f3e5f8b4e2e3e8g8f1e2 c7c5e1g1f8e8f2f4 9 30 884003055209428 d2d4g8f6c2c4e7e6g1f3d7d5b1c3b8d7d1c2f8e7e2e4 d5e4c3e4 11 10 1783844121783945 d2d4g8f6c1g5d7d5e2e3c7c5 g5f6e7f6 8 12 1464021935123992 c2c4e7e5b1a3g8f6d2d3b8c6g1f3 d7d5c4d5 9 57 2674126036579462 d2d4d7d5b1c3g8f6c1f4c8f5g1f3 e7e6f3h4f8b4h4f5 9 -5 3659351601812778 d2d4g8f6e1d2c7c5e2e3b8c6 d2e1d7d5g1f3c8g4 12 -72 4263471913867257 d2d4d7d5a2a4c8f5c1f4e7e6e2e3f8d6f4d6d8d6c2c3 g8f6b1d2c7c5f1b5 9 10 2651150091405049 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6 e2e3c8d7a2a3g8f6 10 -33 1917450154569016 d2d4g8f6g1f3g7g6c1f4f8g7b1d2d7d6 e2e4e7e5 9 1 991519132132375 e2e4c7c5b2b4c5b4a2a3e7e6a3b4 f8b4d1g4 9 10 230479847221273 e2e4c7c6b2b3d7d5e4d5c6d5g1f3c8g4c2c4g8f6f1e2 d5d4f3e5 8 32 1132955623718363 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5b1c3a7a6c4b3 b7b5e1g1 9 0 611057580661200 e2e4c7c5d1h5d7d6f1c4g7g6h5e2b8c6 g1f3f8g7e1g1g8f6 9 -32 4382623977773094 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d4e4d4 c4f7e8f7d1h5g7g6 13 -675 1838957123178922 g1f3d7d5f3d4e7e5d4b3g8f6e2e3 b8c6b1c3 8 100 815265072819339 e2e4d7d5e4d5g8f6d2d4f6d5g1f3g7g6c2c4d5b6 b1c3f8g7 7 76 2114156191060954 d2d4d7d5c2c4e7e6d1c2d5c4e2e3b7b5a2a4a7a6 a4b5c8b7 10 46 2369628914755585 d2d4d7d5h2h4c7c5c2c3b8c6g1f3g8f6c1f4 e7e6e2e3 9 16 1668434525569148 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7a4c4a7a6g2g3 b7b5c4c2 7 17 4323419089989981 c2c4e7e5b1a3g8f6d2d3d7d5c4d5d8d5c1d2f8a3 d1a4b8c6 8 -35 1737405879084820 d2d4d7d5c1d2c7c5d4c5g8f6 g1f3e7e6 11 6 4276633308934704 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6b1c3b5b4c3d5g8f6 d4e5f6d5c1g5f7f6 10 -538 140073066737304 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6d1a4 c8d7a4b3e6d5c4d5 11 -36 2311277796065678 e2e4e7e5g1f3b8c6c2c3d7d5d1a4f7f6e4d5d8d5d2d4c8d7 a4b3d5b3 8 -33 2328221550068823 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4 c8g4d4d5c6d4f1g2 9 0 4032554806429860 e2e4e7e6e4e5c7c5c2c3d7d6g1f3 b8c6f1b5 9 16 1162708264658499 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4c3d5f6d5e4d5e5e4 d5c6e4f3 9 4 2921844860892177 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3e8g8d2d3 c6d4f3d4e5d4c3d5 7 48 4049903853956937 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5c2c3g8f6d2d3g7g6 f1e2b8c6c1e3f8g7 13 -249 3246520495873793 d2d4d7d5c2c4e7e6c1d2g8f6e2e3c7c5g1f3 b8c6b1c3 9 2 3138767488691706 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2c5a7b2b4h7h6a2a4 e8g8h2h3c6e7f1e1 10 -7 939236335134259 d2d4d7d5c2c3e7e6c1f4g8f6b1d2 c7c5e2e3 8 -18 762732048503650 d2d4g8f6e1d2c7c5e2e3d7d5d2e1b8c6g1f3c8g4 b1d2e7e6 8 -70 848953997124645 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1e2b8c6 e1g1e7e6h2h3a7a5 9 74 4396605093052096 e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6g1f3d6e5f3e5g7g6 b1c3f8g7 7 61 1166168537762044 c2c4e7e5g1h3g8f6b1c3b8c6g2g3d7d5 c4d5f6d5f1g2c8e6 11 -49 1062186069921746 e2e4e7e5f1a6b8a6g1f3d7d6c2c3g8f6d2d4c8d7e1g1 d8e7f1e1c7c6b2b4 13 631 3369189043439869 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5f6d5 c3e4d8b6 9 60 408396650872452 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8a2a4a8b8b1c3 c6a5d2d4 8 -21 3549045950541548 c2c4e7e5c4c5f8c5e2e3b8c6 a2a3c5b6b2b4d7d5 11 -221 4094627909748868 g1f3d7d5d2d3g8f6g2g3c7c5c2c4d5d4f1g2 b8c6e1g1 9 29 3864207362212917 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7a2a3b8d7 c4d5e6d5 9 3 4095601890165011 e2e4e7e5d2d4e5d4g1f3f8b4b1d2b8c6f1b5g8f6e1g1 a7a6b5c4 7 -24 856131486736908 e2e4c7c5h2h4b8c6g1f3g8f6b1c3 d7d5e4e5f6e4f1b5 9 2 885773385510143 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6b1c3g8f6f1e2 e7e6e1g1d8c7f2f4 8 -22 1402504288804957 a2a4e7e5e2e4g8f6g1f3f6e4f3e5d7d5 d2d3e4d6d3d4f7f6 7 -3 1915203008563037 e2e4e7e6d1h5d7d5d2d3b8c6h5e2e6e5g1f3g8f6 c2c3f8c5 8 -69 4038602376684601 e2e4e7e6b2b4f8b4c2c3b4e7d2d4 d7d5e4e5 8 75 882565085990692 e2e4c7c5a2a4b8c6f1b5g7g6g1f3f8g7b1c3a7a6b5c6 b7c6e4e5 9 -6 1698705955662259 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g8f6e1g1e7e6b1c3f8e7 d2d3b8c6f2f4a7a6 13 -684 618820210724092 e2e4c7c5f1e2b8c6g1f3g8f6b1c3e7e5e1g1d7d6e2c4 f8e7d2d3e8g8a2a4 9 -15 4453588488942290 g1f3d7d5f3g5e7e5d2d3h7h6g5f3b8c6e2e4g8f6 b1d2f8d6 9 -78 127561350290134 e2e4c7c6f1e2d7d5e4e5c6c5c2c3d5d4d2d3 g7g6g1f3 9 -28 768072118031930 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5f1e2d7d6h2h3d8b6b1c3b6b2 c3b5b8a6 8 -7 4132137673749167 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5f3h4e7e6e2e3f8b4f1c4 f5e4e1g1 6 -17 3748340627188599 e2e4c7c6c2c3d7d5e4e5c8f5d2d4e7e6b1d2 c6c5f1b5 7 -13 517564592418208 e2e4e7e5h2h4g8f6g1f3b8c6b1c3f8b4 c3d5f6e4 9 12 2507654762431688 d2d4g8f6h2h3d7d5g1f3c7c5e2e3b8c6c2c4c5d4 e3d4g7g6f1e2f8g7 10 10 4101466792971820 e2e4e7e5g1f3b8c6c2c4f8c5d2d3d7d6b1c3g8e7a2a3a7a5 f1e2e8g8 7 -37 1829901314642644 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8g4h2h3g4f3d1f3e7e6 c1d2a5b6e1c1b8d7 10 64 4450878159989167 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7a2a4d7d6d2d3g8f6 f1g2a8b8e1g1e8g8 9 -11 1489740109261738 e2e4e7e5b2b3g8f6b1c3f8c5c1b2e8g8g1f3f8e8 f1d3d7d5 7 -47 3395894897951244 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6c2c3h7h6a2a4 a7a5b1a3 9 46 3506850765010834 e2e4e7e6e4e5c7c5c2c3d7d6g1f3b8c6d2d4c5d4 e5d6f8d6 9 -31 2605486506662417 e2e4e7e6f1d3d7d5e4d5e6d5g1f3 b8c6b1c3 10 0 928402272075127 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g8f6f1g2b8c6b1c3 f8e7e1g1h7h5h2h3 8 -18 126893539514928 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g8f6f1g2 e7e5c2c3 9 11 3483491285148808 e2e4e7e5g1e2g8f6b1c3d7d5e4d5f6d5c3d5d8d5 d2d4b8c6 7 -31 143583909404861 e2e4c7c6e1e2d7d5e4d5c8g4f2f3g4f5 g2g4f5g6 7 -76 3028564050575418 d2d4d7d5c2c4e7e6b2b4d5c4e2e3b7b5a2a4c7c6 c1d2g8f6g1f3c8b7 10 -165 2493232693122193 e2e4c7c5g1f3d7d6c2c3g8f6d1c2d8c7f1c4 e7e6e1g1d6d5e4d5 10 -5 1828171413166488 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6d2d4d7d6e1g1 d8f6c1e3g8e7e3g5 12 619 265198626565910 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5a4b3d8g5e1f1g5h4d2d3d7d6 b3d5c7c6c2c3c6d5 13 -695 3846890953324974 e2e4e7e5g1f3b8c6d1e2f8c5g2g3 g8f6f1g2d7d5e4d5 8 32 761990364594849 e2e3d7d5c2c4e7e6d2d4f8b4 b1c3c7c5 8 43 1831362117432092 e2e4c7c6b2b3d7d5e4d5c6d5g1f3 b8c6c1b2 8 7 116284519912608 e2e4c7c6d1e2c6c5f2f4b8c6g1f3 e7e6b2b3 8 -30 2212645471124786 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5f1d3f5d3d1d3 e7e6b1c3c6c5c1g5 8 -32 1719343420920437 g1f3d7d5b1c3d5d4c3e4f7f5e4g3 b8c6e2e3 8 -2 4244127425526589 d2d4d7d5c2c4e7e6d1c2d5c4e2e3b7b5a2a4a7a6a4b5c8b7 c2c4a6b5 9 30 3243782766734168 c2c4e7e5h2h3g8f6d2d3d7d5 c4d5f6d5g1f3b8c6 11 -31 1735859518054092 d2d4d7d5c2c4e7e6h2h4c7c5e2e3g8f6 b1c3a7a6 8 -25 4083238859818371 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6d2d3f8g7 c2c3e7e5 8 -16 2887776028570089 e2e4c7c5g1f3d7d6c2c3g8f6f1d3g7g6d3c2 b8c6e1g1 7 -20 4012973051748712 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6b1c3d7d6 c3d5f6d5c4d5c6e7 10 16 3181691396716677 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3e8g8d2d3d7d6a2a3 c6d4e2d4 10 58 3223821977021673 e2e4e7e5c2c4f8c5g1f3b8c6b1c3d7d6f1e2g8e7e1g1 e8g8a2a3 9 37 1662100059926585 e2e4c7c6f1a6b8a6g1f3d7d6c2c3g8f6e1g1 e7e6f1e1f8e7d2d4 12 732 3739276423835461 d2d4d7d5c2c4e7e6e2e4d5e4b1c3f7f5g2g4 b8c6g1e2 9 79 982379242751447 d2d4d7d5c2c4e7e6h2h3c7c5e2e3c5d4e3d4g8f6g1f3f8b4 b1d2d5c4f1c4e8g8 10 8 1989431425308181 d2d4g8f6c1h6g7h6b1c3d7d5e2e3f8g7d1d2b8c6e1c1e8g8 h2h3g8h8g2g4e7e5 12 -681 3353411876740802 e2e4e7e5d1h5d7d6f1c4g7g6 h5f3g8f6 8 -28 3848332414826358 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5c2c3g8f6d2d3g7g6c1e3 f8g7f1e2e8g8b1d2 13 265 3446029538388408 e2e4c7c6b1a3d7d5e4e5c8f5c2c3e7e6 a3c2c6c5d2d4b8c6 10 -9 4111326875703808 b1c3d7d5d2d4g8f6c1f4c7c6e2e3c8f5f1d3 e7e6g1f3 8 -2 2043390935149010 d2d4f7f5g2g3e7e6f1g2 g8f6c2c4 8 -62 3440562138950272 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4g8e7f3e5c6e5d2d4b7b5a4b3 c5d4d1d4e7c6d4e3 6 -43 1554278485163341 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5f6d5f1g2c8f5 e1g1d8d7 9 22 1279281761839186 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3g8f6c4e2f6e4g2g3 e4g3h2g3h4g3g1h1 15 906 1208268024339183 d2d4f7f5g2g3e7e6f1g2g8f6g1f3f8b4c2c3 b4e7c3c4e8g8e1g1 10 -57 1589900998361785 b2b3d7d5c1b2c8g4g2g3b8c6d2d4e7e6f1g2h7h5g1f3 g4f3g2f3d8f6c2c4 9 22 3743838074776632 e2e4e7e5f1a6b8a6g1f3d7d6d2d4f7f6 b1c3c7c6b2b4g8e7 13 -593 3665232085197096 e2e4c7c5b1a3d7d6g2g3b8c6f1g2g7g6g1e2f8g7e1g1 h7h5c2c3 6 -50 2714386491343610 e2e4e7e5g1f3b8c6f1a6b7a6b1c3g8e7d2d4d7d6e1g1c6d4 f3d4e5d4d1d4c8b7 14 -507 281060545604039 d2d4d7d5c1d2c7c5e2e3e7e6c2c4d5c4g1f3 b7b5a2a4 8 6 4363249604450027 e2e4c7c6h2h3d7d5e4e5c8f5g1f3e7e6d2d4c6c5c2c3b8c6 f1e2f8e7e1g1d8b6 9 1 2356104199470128 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5g8f6d2d4 d7d6d4e5d6e5d1d8 12 505 1416132560371468 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3c5c4d3e2g8f6b2b3c4b3a2b3 c8f5e2d3f5d3d1d3 9 -25 2220250349012699 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5f1d3f5d3d1d3e7e6g1f3 c6c5d4c5 7 -25 576225104169352 c2c4e7e5c4c5f8c5b1c3b8c6g1f3 d7d5f3e5 12 205 3123849396523642 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5h4f3f8e7e1g1 d7d6d2d4e5d4f3d4 13 705 3097363548852897 d2d4d7d5b1d2g8f6g1f3e7e6e2e3b7b6 b2b3c8b7c2c4c7c5 9 7 2689410269874443 d2d3g8f6e2e4e7e5g2g3b8c6f1g2d7d5e4d5 f6d5g1f3 8 7 509931777044476 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4f8b4b1c3g8e7 g1f3b8c6 9 -12 2899414701907771 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6c2c3h7h6b1d2 a7a6e1g1 7 -20 3330313839759194 e2e4e7e5g1f3b8c6h2h3g8f6b1c3d7d5e4d5f6d5 f1b5d5c3 10 2 1175701901106174 e2e4e7e5g1f3b8c6h1g1f8c5b1c3g8f6f1c4e8g8g1h1 c6d4d2d3 8 111 2102843767244998 e2e4c7c6a2a4d7d5e4e5 c6c5c2c3b8c6d2d4 9 0 2491423411740500 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4d2d3c7c6g2g3 h4d8f1g2d7d6e1g1 13 665 295387721940611 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7f1g2a8b8a2a4e7e6e1g1 a7a6d2d3 8 -1 4462024168234525 h2h3e7e5e2e4g8f6g1f3f6e4d2d3e4f6 f3e5d8e7 9 -4 903757739757576 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3d1f3d7d6 b1c3g8f6d2d4e5d4 13 -530 4457166824455099 e2e4c7c5d1g4g8f6g4e2b8c6d2d3g7g6g1f3d7d5 e4e5f6d7 8 -66 71019579924847 g1f3e7e6d2d4g8f6e2e3d7d5c2c4f8e7f1e2 e8g8b1c3d5c4e2c4 9 -4 2925653814053337 e2e4c7c5b1a3d7d6c2c3g8f6g2g3b8c6f1g2 e7e5d2d3 8 -9 2906159363527011 d2d4g8f6d1d3d7d5e2e3c7c5g1f3 b8c6d4c5 8 36 667402043038026 e2e4e7e5g1f3b8c6b1a3g8f6a3c4d7d5e4d5d8d5c4e3d5c5 f1e2e5e4 8 -21 844799318685554 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6g1f3 b8c6b1c3a7a6 9 0 4345740185652892 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5c2c3d8b6b1a3d7d6a3c4 b6c6a2a4c8e6f1e2 8 1 2049351469741703 c2c4c7c5g1f3g8f6b1c3b8c6d2d4c5d4 f3d4e7e6 8 19 536520375155905 e2e4c7c6g1e2d7d5e4d5c6d5d2d4b8c6c2c3 e7e5d4e5 8 14 3664574817853752 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4c8g4f1e2f6d7 f4e3c7c5 6 16 812998115399703 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4b8d7g1f3 e8g8f1d3 8 -36 172742545025839 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6h2h3g7g6g2g3d6d8 f1g2b8a6 10 86 3416450364460722 c2c4e7e5c4c5f8c5e2e3b8c6a2a3a7a5 g1f3c5b6 10 -184 1678773640400021 e2e4e7e5d1f3g8f6f1c4c7c6b1c3b7b5 c4b3b8a6d2d3a6c5 10 -49 3328324644522953 e2e4c7c5f2f3e7e6f3f4d7d5 d2d3b8c6g1f3g8e7 9 -46 3558056025038722 e2e4c7c5g1h3b8c6b1c3 e7e6g2g3 9 31 897427437606977 d2d4g8f6a2a3d7d5g1f3g7g6e2e3f8g7c2c4 c7c5d4c5e8g8b1c3 9 -7 3870592464514778 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4c7c6f1d3e8g8d1c2f6h5h4e7 d8e7g1e2 8 -47 4283694885380229 g1f3d7d5e2e4d5e4f3e5b8d7 d2d4d7e5 10 -114 4110363170555593 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6d2d3f8g7c2c3g8f6f1g2 e7e5e1g1e8g8a2a4 9 13 634516251490944 g1f3d7d5b1c3d5d4c3e4f7f5e4g3b8c6e2e3 d4e3f2e3e7e5f1b5 10 -12 2963373712784864 c2c4e7e5b1a3g8f6d2d3b8c6g1f3f8b4 c1d2b4a3 12 -51 140481785407861 e2e4c7c5d2d3b8c6g2g3g8f6c2c4g7g6f1g2d7d6 h2h3h7h5g1e2f8g7 9 2 4173427446357405 a2a3e7e5c2c4g8e7g1f3b8c6 e2e4g7g6 9 8 66965570304157 e2e4e7e6d1h5d7d5e4d5e6d5d2d4g8f6 f1b5c7c6 8 -60 645629621590434 e2e4e7e5g1f3b8c6d1e2f8c5d2d3g8f6c1e3 c5e3f2e3 11 40 4114798028343174 d2d4d7d5c2c4e7e6h2h4c7c5e2e3g8f6g1f3 b8c6b1c3 10 27 3420535132130702 d2d4g8f6b1d2c7c5e2e3c5d4e3d4g7g6 g1f3b8c6 10 -11 1058271344076858 d2d4d7d5c2c4e7e6b2b4d5c4e2e3b7b5a2a4c7c6c1d2 g8f6g1f3c8b7f1e2 10 168 1222021678388364 e2e4c7c6e4e5d7d6e5d6e7d6d2d4d6d5g1f3g8f6f1d3 f8d6e1g1e8g8c1g5 9 -6 3059214381370520 e2e4c7c6a2a4d7d5e4e5c6c5f1b5c8d7e5e6 f7e6g1f3 9 14 4291420981945089 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1c4 f6d5g1f3 8 -21 3780782442801552 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6d1d2f8e7e1c1 f6g4c1b1 9 -31 150353553365189 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5f6e7f6 a1c1f6e7 9 27 4114247406815311 d2d4d7d5c1f4e7e6g1f3f8d6f4d6c7d6e2e3g8f6 c2c4d5c4f1c4a7a6 9 12 2494079209110561 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7g1f3 e8g8b1c3 8 -2 573672997595240 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4f3e5b8c6g2c6b7c6e5c6 d8e8c6e7e8e7d1a4 9 -16 3749573901586565 e2e4c7c5d1f3b8c6c2c3a7a6g1e2g8f6d2d4c5d4 e2d4e7e5 10 -34 3249251710848257 d2d4g8f6c1f4e7e6e2e3d7d5 c2c4f8b4b1c3e8g8 8 18 45363459310197 d2d4g8f6c1h6g7h6d1d3d7d5d3g3e7e6e2e3c7c5 d4c5h8g8g3f4f8c5 12 -731 4429501495547184 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5b1c3d7d6a2a4c8g4c3b5 c5b6h2h3 6 8 2773923672847922 e2e4c7c6g2g3d7d5e4e5c6c5c2c3c8f5d2d4 e7e6f1e2 8 7 3114512467959286 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5c6d7c6b1c3 d8d6d2d3 10 25 1344727431043432 e2e4c7c6g1e2d7d5e4d5c6d5d2d4b8c6c2c3g7g6 e2f4g8f6f1e2f8g7 10 -1 3307707191796854 e2e4c7c5f1e2b8c6g1f3e7e5e2c4g8f6b1c3 f8e7h2h3d7d6 8 -22 934311431453515 d2d4d7d5c2c4e7e6e2e3g8f6g1f3f8e7b1c3e8g8c4d5 e6d5f1d3 9 -8 3012363928025917 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7f1d3g8e7c3e2c6c5 c2c3f5d3 12 24 1120345253436860 e2e4e7e6e1e2d7d5d2d3f8c5e4d5e6d5 e2e1g8f6 8 -94 1969638662786676 g1f3g8f6g2g3g7g6f1g2f8g7c2c4e8g8d2d4c7c6 b2b3b8a6 9 19 1113550089424320 e2e4c7c6b2b4e7e5d2d4d7d5a2a3d5e4 d4e5d8d1 11 -60 4344050779867293 e2e4e7e6d1g4d7d5e4d5e6d5g4d1d5d4 g1f3g8f6 8 -31 2012046065075179 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5f1e1b7b6c2c3 c5d6d2d4g8e7d4e5 12 583 3544206940667520 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4d5b8a6c1e3f6g4e3g5f7f6 g5d2f6f5 10 24 2046587952283357 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3h7h5g4g5c6d4 a2a4d4f3d1f3b5b4 13 -725 755104471582549 d2d4d7d5g1h3c7c5e2e4d5e4d4d5g8f6 b1c3c8g4 9 -65 3823942005256982 e2e4e7e6f1b5a7a6b5e2d7d6g1f3g8f6 d2d3f8e7 7 -5 2024577189940398 e2e4e7e6h2h4d7d5e4e5c7c5g1f3b8c6c2c3d5d4 d2d3g8h6c1f4f7f6 10 -10 3335575872639280 d2d4g8f6c2c4e7e6d1a4c7c5e2e3c5d4 e3d4f8e7 10 -10 1232000965309522 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d2d4c5d4d1d4d7d6 b1c3g8f6 10 -327 1112052820333190 e2e4c7c5g1f3d7d6a2a4g8f6b1c3g7g6d2d4c5d4f3d4 f8g7f1b5 8 -10 3158069869552473 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7h2h3a7a6f1d3 e5d4f3d4 8 -12 747294629759603 d2d4d7d5c2c4e7e6a2a3d5c4e2e3a7a6f1c4 c7c5g1f3 11 -7 2764558135404393 g2g3d7d5g1f3c7c5 d2d4c5d4 8 -8 2796204138519583 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6h2h3f8g7a2a4e8g8d2d3 c6b4c4b3 7 38 146231983638025 e2e4c7c5g1f3d7d6b2b3g8f6b1c3g7g6d2d4 c5d4f3d4 9 -1 1185942026288383 e2e4c7c5g1f3g7g6c2c3d7d6d2d4d8c7c1f4f8g7b1a3 a7a6f1d3b8d7e1g1 10 -63 944268959103913 c2c4e7e5d1c2g8f6b1c3d7d5 c4d5f6d5 8 2 3756618755741053 e2e4e7e5g1f3b8c6f1d3g8f6b1c3a7a6 e1g1f8e7 8 19 3708558600250919 e2e4e7e5g1f3b8c6g2g4g8f6b1c3d7d5g4g5d5e4g5f6e4f3 f6g7f8g7 9 -157 1510026208341323 e2e4c7c5b2b3b8c6g1f3 e7e6c1b2 9 -11 4393180077441406 e2e4e7e6f1e2d7d5e4d5e6d5d2d4g8f6 g1f3f8b4 10 3 1081130301567356 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5b1c3 d7d6c1g5 8 2 3480002067306499 e2e4c7c6f1b5c6b5g1f3d7d6e1g1a7a6d2d4e7e6 a2a4b5a4d4d5b7b5 13 -564 2099288466762241 e2e4c7c6g1h3d7d5b1c3d5d4c3e2e7e5d2d3c6c5c1d2 b8c6g2g3 9 86 3553482756027842 e2e4e7e5g1f3b8c6c2c3d7d5d1a4d5e4 f3e5d8d5 8 50 3658545850137473 e2e4c7c5f1b5a7a6b5e2b8c6g1f3 e7e5b1c3 10 3 1690891077244253 e2e4e7e6f1c4d7d5e4d5e6d5c4e2f8d6g1f3g8f6e1g1 e8g8d2d4f8e8c1g5 10 26 2164156449938235 c2c4e7e5a2a4g8f6d2d3 b8c6g1f3 10 79 4114416642916188 e2e4e7e6g2g3d7d5e4e5c7c5g1f3b8c6f1g2d8c7d1e2 g7g5b1c3 8 24 1360928359682196 e2e4e7e6g2g3d7d5e4e5c7c5c2c3d5d4d2d3d4c3b2c3c8d7 f1g2d7c6g1f3g8e7 11 47 4166451562490056 d2d4f7f5c1g5g7g6b1c3f8g7 d1d2h7h6 7 43 260576601553453 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1h7h6g5h4c7c5d4c5 d5c4f1c4 9 -37 3554761159964716 d2d4g8f6e2e4f6e4g1f3g7g6f1d3e4f6e1g1f8g7 c2c4d7d6b1c3 10 -49 189002706174708 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5d7d6g1h1c8e6 d2d4d8d7c2c3g8e7 13 -663 909541718074915 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5 a8a5g1h1f8c5d2d4 12 674 1528443995035213 e2e4c7c5d2d3b8c6g2g3g7g6f1g2d7d6g1e2 f8g7e1g1e7e5f2f4 9 -13 1585595485240349 e2e4c7c5d1h5d7d6f1b5b8c6d2d3c8d7h5d1d8a5 b1c3g7g6 10 -7 236256169605613 c2c4e7e5d1c2g8f6b1c3b8c6 e2e3d7d5 9 -13 2952650459007537 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3d6d5e1g1e8g8 c2c4c8f5 8 48 2365662679508831 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7c2c4e4f6b1c3e8g8 h2h3c6b4 7 37 4195322832591589 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8g1f3 f8e7c4d5e6d5e2e4 13 633 1857291164922451 e2e4b8c6d2d4d7d5e4d5d8d5g1f3c8g4 b1c3d5f5f1e2e8c8 7 30 2713235887410504 d2d4f7f5g2g3g8f6f1g2e7e6g1f3d7d5c2c4f8b4 b1c3b8c6e1g1e8g8 10 71 944818842176325 e2e4c7c6g2g3d7d5d2d3e7e5g1f3f8d6f1g2 g8f6e1g1e8g8e4d5 9 7 3030005512037581 e2e4e7e6f1e2d7d5e4d5e6d5d2d4g8f6g1f3f8d6 c1g5e8g8e1g1h7h6 10 3 2271567963099408 c2c4c7c5g1f3b8c6d2d4c5d4f3d4g8f6 b1c3e7e6 9 11 1606986655404768 e2e4e7e5g1f3b8c6c2c3d7d5d1a4f7f6e4d5d8d5 b2b4e5e4 6 -36 831856251648025 d2d4d7d6g1f3g8f6c2c4c8f5b1c3 c7c6d1b3d8c7g2g3 7 -57 4014299674407448 d2d4d7d5c1d2c7c5d4c5g8f6e2e3e7e6 b2b4a7a5 10 17 3903765084283494 d2d4g8f6c1f4e7e6e2e3c7c5b1c3c5d4 e3d4f8b4h2h4b8c6 9 -7 1807667523297469 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6d1b3c5c4b3c2g7g6 b2b3c8f5 7 5 3761811616749463 d2d4g8f6b1d2c7c5e2e3c5d4e3d4b8c6g1f3 g7g6f1d3 8 -12 1027227270834827 c2c4e7e5h2h3g8f6d2d3d7d5c4d5f6d5e2e4 f8b4c1d2 9 31 1801815447489864 d2d3g8f6c2c4b8c6g1f3 e7e5b1c3 9 15 2671413424309394 e2e4e7e6f1e2d7d5e4d5e6d5g1f3g8f6e1g1f8d6 d2d4e8g8c2c4d5c4 11 4 1238289696934095 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1g8f6d2d4 b5a4d4e5f6g4h2h3 12 520 2949886672760752 e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4f3d4 c6c5d4b3 10 -9 2424210232888004 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7a2a4 f8e7f1e2e8g8 8 -59 1498735409041386 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8e7g1f3 e8g8e1g1f8e8d1d3 9 -20 1988754615357719 d2d4g8f6c2c4e7e6d1b3d7d5g1f3c7c5e2e3b8c6c1d2a7a6d4c5 f8c5f1e2f6e4b3c2 11 21 3560640165665792 d2d4d7d5c1h6g8h6d1d2e7e6b1c3c7c5 e2e4c5d4f1b5c8d7 14 -624 3049840113731749 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8a2a4a8b8 a4b5a6b5 11 58 1360125025482733 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3b5b4 d2d4e5d4f3d4c6e5 13 -713 2559396071101845 e2e4c7c6c2c4d7d5c4d5c6d5e4d5 g8f6g1f3 10 -21 4249289864312115 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3 c5b6d2d4d7d6b1d2 12 550 3267208127878374 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3d7d6c1e3f8e7 h2h4b8c6 7 72 2413526870368920 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4b1d2f6e4d4d5c6e7e1g1 b4d2f3d2 10 -32 2314489520639740 e2e4c7c5g1f3d7d6a2a4g8f6b1c3a7a6h2h3e7e6d2d4c5d4f3d4 f8e7a4a5c8d7 10 -28 1183764790832788 d2d4d7d5c2c4e7e6d1b3c7c5g1f3c5d4c4d5e6d5f3d4 f8c5e2e3 10 14 3405632150345164 e2e4c7c5e4e5b8c6g1f3e7e6 c2c3d7d6d2d4c5d4 6 -11 2484206836621360 d2d4g8f6c2c4e7e6d1c2c7c5e2e3c5d4 e3d4b8c6g1f3d7d5 9 -9 2480096414845862 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8g4 h2h3g4f3 9 71 1950796644299027 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6d2d4g8f6c1g5f8e7d4e5 d6e5g5f6e7f6d1d5 13 522 3175510788091518 e2e4e7e5d1e2b8c6g1f3f8e7 b1c3g8f6c3d5e8g8 10 -26 3946043208955884 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4c3d5f8e7 f1h1g8f6d2d4d7d6 12 -734 4285799993946121 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6d4c5 c8g4f1b5 9 -16 4068951843294667 e2e4c7c5g1f3d7d6f3d4c5d4c2c3e7e6c3d4d6d5e4e5b8c6f1b5 c8d7b5c6b7c6d2d3 13 640 4280766832680166 e2e4e7e5h2h3g8f6b1c3b8c6g1f3f8b4f1b5c6d4b5d3 e8g8e1g1d4f3d1f3 9 15 385033275837765 e2e4e7e5f2f4e5f4g1f3f8e7f1c4d7d6 e1g1g8f6 9 48 1314000272356159 d2d4g8f6c2c4e7e6c1f4f8b4b1c3c7c5g1f3d7d5e2e3c5d4 e3d4e8g8f1e2b4c3 9 21 1931956036047855 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4c3d5 f6e4d5b4 11 10 1082223687352933 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6h2h3g7g6g2g3 f8g7f1g2 7 -68 3237919945846813 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6b1c3f8g7f2f3 e8g8f1b5 7 -9 2487108832315331 e2e4e7e5g1f3b8c6f3h4d8h4b1c3f8c5g2g3h4d8f2f4e5f4 d1g4e8f8g4f4c6d4 13 -694 3717410989718182 e2e4e7e5g1f3b8c6g2g4g8f6b1c3f8c5g4g5f6g4d2d4 e5d4c3a4 10 109 4464122561139716 e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4f3d4c6c5 d4b3d8d1f1d1f8d6 11 24 2997477534082896 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1e2 d6d5e4e5 10 -70 3160723517901759 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6f1e2e7e5d4e5d6e5 d1d8e8d8 11 72 2086297449485066 d2d4d7d5d1d3c7c5d4c5g8f6 g1f3b8c6 7 -33 467807375325626 e2e4c7c5c2c3g8f6e4e5f6d5g1f3d7d6 d2d4e7e6 8 41 4223460813801804 d2d4d7d5g2g4c8g4c2c4e7e6 f1g2g8f6b1c3g4h5 10 -155 841112927268617 d2d4d7d5c2c4e7e5d4e5g8e7b1c3d5d4 c3b5e7c6e2e3f8b4 9 28 3966900479797491 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3h7h5g4g5c6d4f3e5 d8g5e5f3d4f3d1f3 13 716 288537959239164 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a5d3d4c5a7d4e5c6e5f3e5 d6e5d1d8 11 -6 2642167551491610 e2e4e7e6h2h3c7c5g1f3a7a6 c2c4b8c6 10 26 800050280389623 e2e4c7c5a2a4b8c6f1b5g7g6g1f3f8g7 d2d3d7d6 7 19 3540670309792868 d2d4d7d5c1d2c7c5e2e3e7e6c2c4d5c4g1f3g8f6 f1c4b8c6 10 0 96518351452142 e2e4c7c5a2a4b8c6f1b5g7g6g1f3f8g7b1c3 a7a6b5c6 9 -8 2900453556089168 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4 f8e7a2a4 10 -8 1966618537681682 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6b1c3b5b4 c3d5g8f6d2d3f8e7 13 -564 900004795687732 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5d7d6d2d4c8g4f3g5 g4d1e1d1c6d4c1e3 15 989 645433321069119 e2e4b8c6d2d4d7d5e4e5c8f5g1f3 e7e6f1d3 10 -45 4214417966711747 d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3g8e7e2e3d4e3 d1d8c6d8 10 50 2882939570603838 g1f3d7d5f3g1e7e5c2c3f8d6d2d3 g8f6e2e4e8g8b1d2 9 108 2429881118627716 g1f3d7d5a2a3c7c5e2e3b8c6f1b5e7e6d2d4c8d7 d4c5g8f6b2b4a7a5 10 16 2440929211783819 e2e4c7c6g2g4d7d5d2d4d5e4h2h3g7g6b1c3f8g7 g1e2f7f5g4f5c8f5 10 -25 2778361687176221 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5 d7d6d2d4g8e7c1g5 12 594 3039872847966419 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6g1e2a8b8 a2a4g8f6c3d5e8g8 8 -4 1950847817949913 d2d4g8f6e2e3e7e6g1f3d7d5f1e2 f8e7c2c4 10 -10 1235387432652313 d2d4g8f6e2e4f6e4g1f3g7g6f1d3e4f6e1g1f8g7c2c4 d7d6b1c3 9 73 2903310422185402 e2e4e7e6e4e5c7c5g1f3g8e7c2c3b8c6 d2d4c5d4 9 -5 1917101340224284 d2d4g8f6d4d5e7e6d5e6f7e6 g1f3f8e7e2e3e8g8 9 -10 56672793769721 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4c3d5f6d5e4d5e5e4d5c6 e4f3d1f3 10 8 1916779926087172 e2e4e7e6f2f3c7c5b1c3b8c6f3f4 d7d5d2d3c8d7g1f3 9 46 2136253519118366 e2e4c7c5f1b5a7a6b5e2b8c6g1f3e7e5 d2d3g8f6b1c3d7d5 7 -19 61859677901726 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5g1f3c5d4f3d4f8c5 d4b3c5b6 9 -30 4293996324976911 g2g4d7d5h2h3e7e5d2d3h7h5g4h5g8f6c1g5 d8d6g1f3 8 125 2135268927908083 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3f8e7f2f3c8e6 d1d2d6d5 9 42 1538268954492072 d2d4d7d5c2c4c7c6g1f3g8f6e2e3c8f5c4d5c6d5b1c3 e7e6f3e5 7 -40 1003983704288876 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4d2d3c7c6g2g3h4d8f1g2h7h5 e1g1g8f6f2f4d7d6 13 -674 4171664369356116 e2e4e7e6d1e2c7c5g1f3b8c6c2c3g8f6g2g3d7d5 e4d5f6d5 9 5 1743042246025467 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d2d4c5d4 d1d4d7d6b1c3c8e6 13 -349 631649916431762 e2e4e7e6b2b4f8b4c2c3b4e7d2d4d7d5e4e5a7a6 f1d3c7c5 8 -81 754077369723287 d2d4d7d5c2c3e7e6c1f4g8f6b1d2f8d6e2e3e8g8f1d3 d6f4e3f4 8 -3 3520110343698025 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5e1g1 b5b4d2d4d7d6c2c3 12 595 1634635933820776 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3d7d6e1g1c8g4f1e1g4h5c3d5 a6a8g2g3h5f3d1f3 12 550 3747749711278665 e2e4e7e5f1c4g8f6d2d3c7c6g1f3d7d5c4b3 f8b4c1d2 7 1 4358009599028762 e2e4e7e5f1c4g8f6d2d3c7c6g1f3d7d5 c4b3a7a5 9 0 4340040623768264 c2c4e7e5d1c2g8f6b1c3b8c6e2e3d7d5c4d5c6b4 c2b1b4d5 8 -27 2848265652377738 e2e4c7c5g2g4d7d5h2h3h7h5g4g5e7e6 d2d3g8e7 7 -83 220871066485438 e2e4c7c5h2h3g7g6f1c4g8f6b1c3 f8g7e4e5 11 -14 1745534045646211 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6b1d2f6h5 d4c5h5f4 9 19 957122102808576 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c1g5 h7h6g5f6d8f6c3d5 10 -8 4096847387028802 d2d4g8f6h2h3d7d5e2e3e7e6 g1f3c7c5 10 -3 3992299791466057 d2d4d7d5b2b4e7e5d4e5f8b4c2c3b4a5 g1f3g8e7 8 -48 107343012719032 d2d4d7d5a2a4c8f5c1f4c7c5g1f3e7e6e2e3g8f6f1e2 b8c6e1g1c5c4f3e5 9 14 1023502599888649 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4c6b7c6d2d4e5d4f3d4c6c5d4e2 f8e7e1g1e8g8e2g3 10 -5 402758739234736 e2e4e7e5d1f3g8f6f1c4b8c6g1e2c6a5d2d3f8e7 b1c3c7c6 7 -18 4065989607769769 e2e4c7c6g1e2d7d5e4d5c6d5d2d4b8c6b1d2g8f6 d2b3e7e6 7 -27 3712747058570525 c2c4e7e5g2g4d7d5c4d5d8d5g1f3c8g4b1c3 d5e6d1a4 9 91 2949085084937935 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6e1g1f8e7f1e1c8g4 d2d4g8f6h2h3g4h5 12 -574 1557698195401093 e2e4c7c5g1f3d7d6b2b4c5b4d2d4g8f6 f1d3c8g4 9 0 2385021875568283 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3c6d4f3e5e8g8e1g1d7d6 c3a4b7b5 7 -194 1036473537046693 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6b1c3b8c6 g1f3d5c4 9 -5 3973702359310838 c2c4e7e5g1f3e5e4f3d4b8c6e2e3c6d4e3d4 g8f6b1c3 8 15 1810653398165562 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3b8c6 d4d5c6e5c3b5e5f3 9 125 716445715444521 e2e4c7c5f1b5a7a6b5e2b8c6g1f3e7e5e1g1g8f6 b1c3f8e7 10 -21 3234751403526265 e2e4c7c5g1f3d7d6f3d4c5d4c2c3b8c6f1b5c8d7 b5c6b7c6c3d4e7e6 14 -642 4020589211891999 d2d4f7f5g2g3e7e6c2c4g8f6f1g2d7d5g1f3c7c6d1b3 f8d6f3e5b8d7c1f4 9 -55 3779953118689776 d2d4g8f6g1h3d7d5h3f4 b8d7b1c3 9 30 2386430497075280 e2e4e7e5f1a6b8a6g1f3d7d6d2d4f7f6e1g1f8e7h2h3 c8e6b1c3e6f7c1e3 13 548 1288051010737114 g2g3d7d5f1g2e7e5d2d4e5d4g1f3g8f6f3d4c7c5 d4b3c5c4b3d4f8c5 10 -31 512673334305220 e2e4e7e5g2g3d7d5e4d5d8d5d1f3d5d6f1g2b8c6 g1e2h7h5 9 -84 1182305599966932 e2e4e7e5b1a3g8f6a3c4d7d6d2d3c8e6 c4d2c7c5 9 -46 4421289583967551 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a6d3d4e5d4 c3d4c5b4 9 55 1186343424709039 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3d7d5e4d5f6d5e1g1f8c5 c3e4c5a7 7 -16 1778035563802841 c2c4e7e5d1a4g8f6b1c3b8c6g1f3f8e7e2e3e8g8 d2d4e5d4e3d4f8e8 8 -47 1818137460420406 e2e4c7c5e1e2g8f6b1c3e7e6e2e1b8c6g1f3d7d5e4d5 e6d5d2d4 11 85 2893053574775515 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3d7d6e1g1c8g4 a2a4f8e7h2h3g4f3 13 -527 2352423717953475 d2d4g8f6c2c4e7e6c1h6g7h6b1c3f8g7e2e4 d7d6e4e5f6d7d1g4 13 624 3235141855261512 d2d4d7d5c1h6g8h6d1d2e7e6b1c3c7c5d4c5f8c5e1c1e8g8 e2e4d5d4g1f3b8c6 14 -691 2512289950322552 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3f5e4d3e4g8f6e4f3b8d7 g1e2e7e5 7 37 4266743206880407 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5a4b3d7d5d4e5c8e6c2c3 f8c5b1d2 8 -12 1460832909919505 e2e4c7c5g1f3d7d6b1c3e7e5f1c4h7h6h2h3c8e6 d2d3g8f6 7 37 2905492559982125 d2d4d7d5a2a4c8f5c1f4e7e6 e2e3c7c5c2c3g8f6 10 -11 1523534402881065 e2e4e7e5g1f3b8c6b1a3g8f6a3c4f6e4 d2d3f8b4 10 -35 1201827316027595 e2e4e7e5g1e2g8f6b1c3d7d5e4d5f6d5c3d5 d8d5e2c3 9 34 2447801539266036 e2e4e7e6b1a3d7d5e4d5f8a3b2a3e6d5d2d4b8c6f1b5g8e7 g1e2e8g8 7 -26 2879353042048778 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3e7e5 d4b3b8c6 9 18 1807693311742901 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6c2c3 e8g8b2b4 8 -20 2091580502758089 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5d2d4d5e4f3e5 c6a5b3c2 8 -18 1661800068754134 e2e4c7c5b2b3b8c6f1b5c6d4b1c3 d4b5c3b5 10 19 3098273461424097 d2d4d7d5c2c4d5c4g1f3a7a6e2e3e7e6f1c4c7c5e1g1g8f6d4c5 d8d1f1d1 11 -27 40909595902562 e2e4e7e6d1f3c7c5b2b3b8c6 c1b2d7d5f1b5g8f6 10 -27 2936330460655283 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5e4d5f6d5f1b5 d5c3b2c3 9 15 1784662230504837 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5 a2a4h7h6e1g1d7d6 9 -1 3322558663994981 c2c4e7e5d1a4g8f6b1c3b8c6g1f3h7h6d2d3 f8b4a2a3 7 31 3855809559552369 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5g6c3b5e8d8d2d4g6e4 f1e2c6d4c1e3d4b5 12 -660 4404588469079323 e2e4e7e5d1g4g8f6g4e2f8c5g1f3b8c6d2d3e8g8c1g5 d7d5b1d2 8 98 2077534513443808 e2e4c7c5g1f3d7d6f1d3g7g6c2c3g8f6e1g1b8c6 d3c2c8g4 10 20 3721550289117544 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5e4d5 d8d5b1c3 10 66 2309422780836456 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6f1d3f8d6e1g1e8g8c1g5c8g4b1d2 f8e8c2c4h7h6g5h4 6 -15 786518714997954 d2d4d7d5c1e3c7c5c2c3g8f6b1d2b8c6g1f3 d8b6d1b3 9 44 3959955018086652 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4e2f6e4c3d4c5b6 e1g1e8g8b1c3b6a5 11 1 1017273503831633 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4c5b6b1d2e8g8a2a4a7a5b4b5 c6e7e1g1 8 -19 1855614317551264 e2e4c7c5e4e5b8c6g1f3e7e6f1b5g8e7 c2c3a7a6 9 -31 4216497085324601 d2d4g8f6c2c4e7e6c1f4f8b4b1c3d7d5c4d5f6d5f4d2 d5c3b2c3 8 -2 4273164036637795 e2e4e7e5g1f3b8c6h1g1f8c5b1c3g8f6f1c4 c6d4f3d4e5d4c3a4 10 102 2004951715904025 g1f3g8f6g2g3g7g6f1g2f8g7c2c4e8g8 b1c3d7d5 8 11 2870624423240148 e2e4c7c5g1f3d7d6f3g5g8f6b1c3e7e6g5f3f8e7g2g3d6d5e4d5e6d5 d2d4c8g4f1g2c5d4 10 -34 239494219805260 e2e4c7c5d2d4c5d4g1f3e7e5c2c3g8f6c3d4 f6e4f1d3 8 21 4375132595639430 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7f1e1d7d6h2h3e7e5 b5c6b7c6 7 6 2448161098821757 e2e4e7e5d1h5d7d6f1c4g7g6h5e2d8g5 g1f3g5e7 10 53 2007429815508455 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6c2c3 d7d6f1e1c5a7d3d4 9 -15 3225267736673224 e2e4c7c6f1b5c6b5g1f3e7e6e1g1d7d6d2d4f8e7f1e1 d8c7c1f4a7a6b1c3 12 583 1745542507425613 e2e4d7d5e4d5g8f6g1f3f6d5d2d4c8f5f1d3 f5d3d1d3 9 -48 3417567658355308 e2e4c7c5g2g3g7g6d2d4c5d4d1d4 g8f6b1c3 10 24 333828956055017 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7g1f3e8g8f1e2b8c6e1g1 c8g4e4e5 9 -75 136577200208901 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4f1b5 e8g8e1g1 8 13 158808775391250 d2d4d7d5e2e4d5e4b1c3g8f6f2f3e4f3g1f3 g7g6f1c4 11 61 384545177371788 g1f3d7d5h2h3g8f6d2d4e7e6c2c4 c7c5e2e3b8c6f1d3 9 0 3149296792768745 e2e4c7c5g1f3d7d6g2g4c8g4f1e2g8f6d2d4 f6e4h1g1 11 215 436366201574765 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5c4d5c6d5g1f3 f8g7d1b3b8c6e1g1 10 -13 1153389267091424 b1c3d7d5d2d4g8f6c1f4c7c6e2e3d8b6 c3a4b6d8 9 33 381024127144034 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6d3d4 c5a7d4e5 11 -12 28523798914570 d2d4g8f6c2c4e7e6c1f4f8b4b1c3d7d5c4d5f6d5f4d2c7c5 g1f3e8g8 10 0 3080012419527042 e2e4c7c6e4e5d7d6e5d6e7d6d2d4d6d5g1f3 g8f6f1d3f8d6e1g1 9 1 490333300469017 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3d7d6d2d3e8g8h2h3c8e6c1g5 h7h6g5f6 9 14 4344000076311823 e2e4c7c5g2g3g7g6f1g2b8c6g1f3f8g7 b1c3g8f6 6 -12 2333644491501693 d2d4d7d5c2c4e7e6g2g4c7c5f1g2d5c4g1f3g8f6 g4g5f6d5 9 -25 2939608939593504 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8c2c3d7d5 e4d5f6d5 8 -35 3871007361512028 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4e8g8g1f3b7b6c4d5f6d5h4e7 d5e7f1e2c8b7e1g1 10 -27 1645070344706165 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5d7d6d2d4c6d4f3d4 c7c6d4b5 12 586 1739546245131503 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7a2a3b8d7g1f3 d5c4f1c4 9 9 186168673579797 g1f3d7d5b1c3d5d4c3e4f7f5e4g3b8c6e2e3d4e3 f2e3e7e5f1b5f8d6 11 6 3897671175474368 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6d2d4 b5b4c3d5c8g4c2c3 13 731 2405294744585174 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6h2h3f8g7 e2e4e8g8 9 83 439815326643681 d2d4d7d5b1c3g8f6c1f4c8f5e2e3 e7e6h2h3 9 -2 4197199271373772 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5d2d4c5d4f1e2 h5f3e2f3 12 258 1766547926999047 e2e4e7e5d2d4e5d4g1f3f8b4c1d2d8e7f1e2g8f6 f3d4f6e4 11 -3 3223476587730047 d2d4g8f6c2c4e7e6g1h3d7d5e2e3c7c5c4d5 f6d5f1b5c8d7b5d7 9 34 2783027498704051 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6b1c3b5b4c3d5g8f6c2c3f6d5 e4d5c6e5f3e5d6e5 14 -643 840872840406907 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3h7h6g5h4f8e7f1d3f6e4 h4e7d8e7 9 49 785082693369322 d2d4g8f6c2c4e7e6d1d3d7d5e2e3c7c5g1f3c5d4e3d4d5c4d3c4a7a6 c1g5b7b5 6 -50 1106282609064103 g1f3d7d5g2g4c8g4f1g2e7e6d2d4b8c6c2c4 f8b4c1d2 9 178 1754751702882367 d2d4g8f6b1a3e7e6g1f3c7c5e2e3d7d5f1e2a7a6c2c4 b7b5c4d5 9 29 1375262654489535 e2e4e7e6g2g4d7d5d2d3b8c6f1g2d5e4 g2e4g8f6 11 -86 878737866057133 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6g1f3c6b4f3e5e7e6d3b5 c8d7e5d7f6d7c2c3 11 -16 464240322279380 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1e1d1 g8f6b1c3 9 -19 1054477232797902 e2e4c7c5f1d3g7g6g1f3f8g7e1g1g8f6f1e1b8c6 d3b5e8g8 7 -13 1759782782233392 c2c4e7e5h2h4g8f6b1c3 d7d5c4d5 10 30 613154764689690 d2d4d7d5a2a4c8f5c1f4e7e6e2e3f8d6f4d6 c7d6f1d3 9 2 3154162598209910 d2d4d7d5e1d2g8f6c2c3c7c5d2e1 b8c6g1f3 9 68 3497499934942159 d2d4d7d5c1d2c7c5d4c5g8f6e2e3e7e6b2b4 a7a5c2c3 11 -15 2483182958482577 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7d2d4e7e5b1a3c8d7 e1g1g8f6d4e5d6e5 13 -584 2150316431974851 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5f8e7e1g1d7d6f1e1 g8f6d2d4e8g8a2a4 12 653 3014829670539507 e2e4d7d5e4d5g8f6d2d4f6d5c2c4 d5b6g1f3c8f5f1e2 10 -57 4233971179556214 e2e4e7e5g1f3b8c6h2h3g8f6b1c3d7d5 e4d5f6d5f1c4d5c3 11 5 1194462256360783 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3g8f6g1f3b5b4c3d5 a8a5c2c4f8e7d2d3 12 659 3030251575944646 d2d4d7d5c1f4g8f6e2e3c7c5d4c5e7e6b2b4b7b6c5b6d8b6c2c3 a7a5b4b5 8 -45 1483989239214345 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4c6b7c6d2d4e5d4 d1d4c6c5 9 24 580150440785754 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6e1g1 e7e6d2d4 8 21 2658727972209165 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5f6d5 e4d5e5e4 9 -21 3962760978997624 e2e4e7e5g1f3b8c6f1e2g8f6b1c3d7d5e4d5f6d5e1g1d5c3 d2c3d8d1 8 -25 2350063546434985 d2d4d7d5f2f4g8f6g1f3c7c5e2e3b8c6f1b5 e7e6e1g1 8 42 495920508278229 e2e4e7e5d1e2b8c6g1f3f8e7g2g3 g8f6c2c3 8 45 1862674349221282 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8d6d1e2 d8e7c1d2 9 -24 2179294885047875 e2e4c7c5d1e2b8c6d2d3g8f6g2g3d7d5f1g2c6d4 e2d1c8g4 9 -23 4253443870986768 f2f3e7e5e2e3d7d5 d2d4e5d4 9 -72 1020711749317965 c2c4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e6g2g3 f8e7f1g2 7 -20 2582076323131786 d2d4d7d5c2c4e7e6b1a3g8f6e2e3c7c5g1f3b8c6a3c2 d8c7a2a3 8 35 3290467207595798 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6g1f3b6b2a1b1b2c3f1b5 c8d7f3e5 6 7 3958702201137382 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3d8d4g1e2d4d8e2g3f5e4 g3e4b8d7 10 -12 4028093421258683 e2e4e7e5f2f3g8f6b1c3f8c5g1e2d7d5c3a4 c5e7e2g3 9 138 2387461829628895 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6f1b5c7c6 e4f6d8f6 10 -24 2113704491985401 g1h3e7e5d2d4e5d4d1d4b8c6 d4d2g8f6 8 -69 3020318157530728 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1e1d1g8f6b1c3 e7e5g1f3e5f4c1f4 10 -6 719957833936240 d2d4g8f6g1f3g7g6c1f4f8g7b1d2d7d6e2e4e8g8f1e2 f6h5f4e3 8 -13 1921031915029336 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6d2d4e5d4f3d4 d6e5d4f5 9 -29 2829575476210037 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3a7a5c1g5h7h6g5f6d8f6 c3d5f6d8 9 -8 1776540645292895 d2d4g8f6c1e3e7e6g2g3c7c5 d4c5f6g4 9 -6 2233980699649171 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5f1e1d7d6b1c3 c8g4c3b5f8e7d2d4 12 576 3272580970022159 g1f3d7d5c2c4d5d4b2b4g8f6g2g3c7c5 b4b5b8d7 10 -2 406252389529411 f2f4g8f6g1f3c7c5c2c4e7e6e2e3d7d5c4d5e6d5 b2b3f8d6f1b5b8c6 9 -61 1758326277787194 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1d8c7c2c3d7d6 d2d4c5d4c3d4g8f6 9 10 1388685022212254 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5b2b3a7a5 b3c4f8b4 9 -14 4210512508714403 e2e4c7c5g1f3d7d6g2g4c8g4f1e2 b8c6d2d4g4f3e2f3 10 241 2269869088050674 g1f3d7d5f3e5f7f6e5f3e7e5d2d4e5e4f3d2 f6f5c2c4 10 71 2100809979559494 d2d4g8f6c2c4e7e6d1c2c7c5e2e3c5d4e3d4f8b4 b1c3d7d5 9 4 2556218999758779 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3c6d4h2h3e8g8f3d4 c5d4e1g1 9 -5 230827452705898 d2d4d7d5c2c4e7e6h2h3c7c5e2e3c5d4 e3d4d8c7 9 1 865966251318003 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7g2g3g8f6g1f3a7a6 a4c4f6d5 9 -14 3593038329059535 d2d4d7d5f2f4g8f6g1f3c7c5e2e3 b8c6f3e5 9 36 250314583056238 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4f8e7e1g1b8c6d2d3 e8g8h2h3h7h6f3h2 8 -8 161475452345402 e2e4c7c6a2a3d7d5e4e5c6c5d2d4c5d4 c2c3d4c3b1c3e7e6 10 0 1400960143998905 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3d7d5e4d5f6d5 f1b5e8g8 10 -91 1725332497529317 e2e4c7c6d1e2c6c5g2g3 g7g6f1g2 10 -13 1879580159476343 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1g8f6c2c3f6g4h2h3g4f2 c4f7e8f7d2d4f7e8 13 -516 1326337850326630 d2d4d7d5c1e3c7c5c2c4g8f6g1f3b8c6b1c3c5d4 e3d4d5c4 11 -32 970195656171480 e2e4e7e5g1f3b8c6c2c3d7d5d1a4d5e4f3e5 g8f6e5c6 10 -37 2712054324240299 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5e4d5d8d5b1c3d5d6g2g3 c8g4h2h3 8 81 1295157716771328 e2e4c7c5g1f3g7g6c2c3d7d6d2d4g8f6f1d3c5d4c3d4c8g4 d1b3d8c7 8 66 1793771899001541 d2d4d7d5c1f4e7e6g1f3f8d6e2e3g8f6b1d2e8g8 f1d3c7c5 8 17 652270995664269 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3f6g4c4f7e8f7f3g5f7g8d1g4 h7h6g5f3 9 160 3467383839432030 e2e4e7e5f2f3g8f6b1c3f8c5g1e2 b8c6c3a4 9 72 3239840237933440 e2e4c7c6a2a4d7d5b1c3d5d4 c3e2e7e5 8 6 2595826283709002 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4d5c5b6e1g1 e5g6d5b3 11 400 4292575077991891 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3e8g8d2d3d7d6c1g5h7h6 g5f6d8f6 11 -52 2150407698444383 e2e4d7d5e4d5g8f6g1f3f6d5 d2d4e7e6c2c4d5f6 10 59 3825678420875677 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5a2a4c7c6a4b5 c6b5b2b3b8c6b3c4 11 90 1960787885181161 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3f8e7 d1d2c8e6f2f3d6d5 9 30 656452066533090 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7f1d3g8e7c3e2f5d3 d1d3c6c5 10 28 4328279523041359 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5d8d5 f1g2e5e4 9 -7 1561632329489049 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6b1c3b5b4c3b5e5d4 f3d4f8e7c1f4g8f6 12 -604 3418074560751201 e2e4c7c5g1f3d7d6h2h4c8g4d2d4c5d4d1d4b8c6f1b5g8f6 b1c3a7a6 7 14 4397413262593938 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1g8f6c2c3 c5e7d2d4f6e4d4e5 13 651 1777383937707106 c2c4e7e5a2a4g8f6g1f3e5e4f3d4 b8c6d4c6d7c6e2e3 10 75 1623931080949098 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3a7a6c1g5h7h6g5f6d8f6c3d5 f6d8c2c3d7d6d1d2 10 -1 1473107830183465 d2d4d7d5c2c4e7e6g2g3d5c4f1g2 f8b4c1d2b4d2d1d2 8 -13 4255924589707393 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6e2e4c4c5 g1e2b8c6 9 -129 1310955433485824 e2e4e7e6d1h5d7d5e4d5e6d5d2d4 g8f6f1b5c7c6h5e2 10 64 3334691950012073 d2d4d7d5c1d2c7c5e2e3c5d4e3d4b8c6 f1b5g8f6 7 -3 2753752345318084 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6g1f3c6b4f3e5 b4d3d1d3 10 -20 105513852950584 e2e4c7c5b2b4c5b4a2a3e7e5 g1f3g8f6 8 -8 2486428866011202 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5d2d4c5d4f1e2b8c6f3d4 h5e2d4e2 11 198 1742381688142404 e2e4e7e6g1h3d7d5e4d5e6d5d2d4c8h3g2h3b8c6 b1c3f8b4 8 -47 858462512150825 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5b1c3b5b4c3d5f8e7e1g1g8f6 d3d4d7d6d5e7d8e7 13 -531 2348122502772528 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c3d5f6d5 c4d5d7d6 8 27 1506300060105617 e2e4e7e5d2d3g8f6g1f3b8c6g2g3f8c5f1g2a7a5e1g1e8g8 c2c3d7d5e4d5d8d5 8 5 3923407213354210 e2e4c7c6g2g3d7d5e4e5c6c5c2c3c8f5d2d4b8c6g1f3 e7e6f1e2c5d4f3d4 9 -2 4419616228868453 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3d7d6e1g1b5b4f1e1f8e7 d2d4e5d4f3d4c6e5 13 -701 2702251392325226 f2f4g8f6e2e3c7c5g1f3b8c6 f1b5d8b6b5c6b6c6 11 -14 3392088832503142 e2e4e7e5c2c3g8f6g1f3b8c6d2d4e5d4 e4e5f6d5 8 7 551651758543120 d2d4d7d5c2c4e7e6d1c2d5c4c2c4a7a6 g1f3b7b5c4c2c8b7 7 -24 1213884109749632 d2d4f7f5g2g3e7e6c2c4g8f6f1g2d7d5g1f3 f8d6c4c5d6e7e1g1 8 -61 3813873063676756 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5f1e1d7d6 b1c3c8g4c3b5f8e7 12 -576 3082566809574983 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3g8f6g1f3 f6e4e2e3f8b4c1d2 8 46 3607976299842137 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6b1c3d7d6e4f5 e8g8d1e2 9 15 3553659513843993 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5a4b3d7d5d4e5c8e6c2c3f8c5 b1d2e8g8b3c2f7f5 10 29 4084629080265853 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5b1c3d7d6 e1g1e8g8c3d5h7h6 9 -12 3052140380983240 e2e4c7c5f1a6b8a6g1f3g7g6d2d4f8g7c2c3d7d6 e1g1d8d7e4e5d6e5 13 -624 3839532340645073 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3d7d6 d2d3e8g8e1g1a7a6 9 -23 674234412002289 g1f3d7d5f3g1e7e5e2e3g8f6d2d4e5e4 c2c4c7c6 9 -64 1452827237916542 d2d4g8f6c2c4e7e6d1a4c7c5e2e3c5d4e3d4 b8c6g1f3 8 11 739224755695476 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4c1e3d8f6e3d4c5d4f3d4 e5d4e1g1 9 1 2073347935555661 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8a2a4d7d6g1e2a7a6c3d5 e7e6d5e3g8f6c2c3 10 1 1223189340084420 g1f3e7e6b1c3d7d5e2e4 g8f6e4d5f6d5d2d4 9 -18 4191351896481146 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3d5 d7d6e1g1f8e7d2d4 12 590 620499744394254 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5d8d5b1c3f8b4 f1g2b4c3b2c3e5e4 11 -25 1749504579026538 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1h7h6 g5h4c7c5 10 36 1505190421961507 e2e4e7e5g2g3d7d5e4d5d8d5d1f3d5d6 f1g2b8c6 8 -70 1871698594017246 e2e4c7c6d1g4d7d5g4h4d5e4h4e4 g8f6e4e2c6c5g1f3 10 64 2113704021745168 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3e7e6f1d3b8c6c1e3 c6b4f3e5 9 -46 881687610412243 d2d4d7d5g2g4c8g4c2c4e7e6f1g2b8c6c4d5 e6d5b1c3 12 160 3123871491192396 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3f5e4d3e4g8f6e4f3b8d7c1f4d8a5 c2c3e7e6 9 25 1551763381939816 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3c8f5d1b3d8b6 g5f6g7f6 8 38 2878223122579625 e2e4c7c5c2c4d7d6g1f3e7e5b1c3b8c6d2d3g7g6h2h4 h7h5c1g5f8e7g5e3 9 9 1136344307448745 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4d5b8a6 a1b1a6c5 7 47 3362020351395695 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6a2a3c5d6 b2b4d8d7d2d4e5d4 13 -699 4334890340243155 g1f3d7d5g2g3g7g6d2d4g8f6c2c4c7c6b1c3 f8g7c4d5c6d5f1g2 12 -16 3926846331889335 d2d4g8f6g1f3g7g6c2c4f8g7b1c3e8g8 e2e4d7d6 9 56 839573685037503 e2e4e7e5d1f3g8f6f1c4b8c6g1e2c6a5d2d3 c7c6c1g5f8e7b1d2 8 17 1653616296140778 e2e4e7e6e4e5c7c5c2c3d7d6 g1f3b8c6 8 -22 1682512213022486 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4e5d4e1g1d4c3d1b3 d8f6c1g5f6g6b1c3 9 -55 3844474705476578 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6d2d3d7d6e1g1 a7a6b2b4 8 -6 3420054085219715 e2e4e7e6a2a3d7d5e4d5e6d5d2d4g8f6f1d3 c7c5d4c5 11 25 417513169422569 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1a7a6d1e2b7b5c4d3 c8b7a2a4 7 -19 3679645155373572 d2d4d7d5c2c4e7e6g1h3c7c5d4c5f8c5 c4d5e6d5 8 -51 294004284167663 e2e4c7c6a2a4d7d5b1c3d5d4c3e2e7e5g1f3g8f6 e2g3c8g4 10 24 2946970171027568 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1g5c7c6e2e3f6e4g5h4g7f6 h4f6e4c3 9 40 1198651453499381 e2e4e7e5c2c4f8c5g1f3b8c6b1c3d7d6 a2a3a7a5 9 -36 3126428097650553 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1a4b7b6f1d1c8a6 b1c3c7c6 7 1 2732577488351874 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8e1g1f8e8a2a4h7h6 b1c3d7d5e4d5c6d4 9 0 3596151869754401 e2e4e7e6h2h3c7c5g1f3b8c6b1c3c6d4f1d3 g8e7f3d4 9 -23 1614900053427310 d2d4g8f6d1d3d7d5c2c4c7c5c4d5c5d4 d3d4b8c6 6 -54 3938642556054286 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3d7d6b2b4 c5b6a2a4a6a5e1g1 14 655 4122494710209618 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3f8e7d2d4 d7d6b3b5a8a5b5d3 12 607 4428685938797425 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4a7a6e1g1c7c5a2a4 f8e7d4c5 8 -28 2836645984459482 f2f4g8f6g1f3g7g6c2c4 c7c5b1c3d7d5c4d5 8 6 2900183517075858 g2g4d7d5h2h3h7h5 g4g5e7e5d2d4e5d4 10 -120 3791260035569372 g1f3d7d5d2d4g8f6c2c4e7e6b1c3f8b4c1g5e8g8 e2e3h7h6 7 30 1013755542632969 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1b5b4e2f1d7d6d2d4c6d4f3d4 e5d4e4e5d6d5d1d4 13 607 2467949294676182 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3f6g4d1g4c6d4 e1c1d7d6 9 40 2740595584105020 c2c4e7e5b2b3g8f6c1b2b8c6a2a3d7d5c4d5f6d5 e2e3f8d6g1f3e8g8 8 -36 300865933535686 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5f1b5f6e4d1e2 e4c3e2e5 7 7 4290586688319969 d2d4d7d5c1f4e7e6g1f3f8d6f4d6 c7d6e2e3 9 -10 4383434094657645 e2e4c7c5f1e2b8c6g1f3g8f6b1c3e7e6d2d4 c5d4f3d4f8b4d4c6 9 -19 752440480998273 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6d2d3a7a6e1g1e8g8a2a4 d7d5e4d5 8 30 2691659699194350 e2e4e7e5f1a6b8a6g1f3d7d6d2d4f7f6e1g1 g8e7b1c3c7c6b2b4 12 604 3261401584502709 c2c4e7e5g1f3e5e4f3d4b8c6 e2e3g8f6d2d3f8c5 10 -1 294468474545749 d2d4d7d5d1d2g8f6e2e3c8f5 g1f3c7c6 7 -35 4298733054486064 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5g2g4f5e4g1f3e7e6 a2a3b8c6b2b4e4f3 10 104 4400191823232424 c2c4e7e5f2f4e5f4g1f3f8e7e2e4f4e3d2d4d7d5 c1e3g8f6f1e2 9 -81 4293464843214422 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g7g6e1g1d7d6 d1e1c6e5c4b5c8d7 12 -618 3010752290220748 d2d4g8f6g1h3d7d5h3f4c7c5e2e3b8c6 f1e2c8f5 8 -42 2561027318656179 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5c4d5c6d5 b1c3b8c6 8 17 1717242073206902 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d1h5f7f8 h5e5d8e7d2d4e7e5 14 -361 1114427095040095 e2e4e7e5b1a3g8f6a3c4d7d6d2d3c8e6c4d2a7a5 g1f3b8c6 9 -20 267663764603433 d2d4g8f6a2a3d7d5g1f3g7g6e2e3 f8g7c2c4d5c4f1c4 10 -10 1300648016795515 e2e4c7c5g1f3d7d6c2c4e7e5d2d3b8c6b1c3g7g6g2g3 h7h5f1g2f8h6c1h6 8 7 2121864759586423 d2d4g8f6c1f4e7e6e2e3d7d5c2c4c7c5 b1c3b8c6 9 10 3214022335730794 e2e4c7c5g1f3d7d6f3g1g8f6b1c3a7a6 g2g3g7g6 9 -23 811042834587539 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6g1f3c8f5 f1d3f5g4 8 -29 2734343721916508 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6d1e2e8g8c1e3c6d4 f3d4c5d4 9 -28 591671051751888 e2e4e7e6a2a3d7d5e4d5e6d5 d2d4g8f6g1f3f8d6 12 -11 2812744411954843 e2e4e7e5a2a3g8f6b1c3d7d5e4d5f6d5d2d4d5c3 b2c3e5d4c3d4f8d6 8 -30 4354179961399122 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3c5b4 d3d4e5d4 7 10 1557699068404629 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6c1f4f8g7 e2e4e8g8 9 64 2923170946144494 d2d4d7d5a2a3c7c6b1c3g8f6g1f3c8f5 e2e3e7e6f3h4f8d6 9 -15 1163595209352255 g1f3d7d5f3g1e7e5e2e3 g8f6d2d4 9 83 1827558469594087 g1f3d7d5h2h3g8f6d2d4e7e6 e2e3c7c5f1e2b7b6 10 0 3602910634465518 e2e3d7d5d2d4e7e6g1f3c7c5b2b3g8f6f1d3b7b6 e1g1c8b7 9 7 999460467409942 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6d1b3c5c4b3c2 f6h5g1e2 7 -4 3650777242999059 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5c6d7c6b1c3f7f6h2h3g8e7 d2d3e8g8 10 -22 2790397662381003 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6e4d5f6d5e2e1c8e6f3g5 e6f5b1c3 10 146 626812316896787 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6f1e2g8f6g1f3c8g4 c1b2a8c8e1g1e7e6 9 -24 1066970749558914 c2c4e7e5f2f3d8h4g2g3h4c4 e2e3c4e6f1h3e6b6 11 -137 1723154120428071 e2e4c7c5d1g4g8f6g4e2b8c6 e4e5f6d5 7 -67 1413677160034040 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6e2e1 g7g6f1e2b7b5 10 25 2318396791985320 e2e4e7e5g1f3b8c6d1e2f8c5g2g3g8f6f1g2d7d5 e4d5f6d5 10 -24 3935369919853182 d2d4g8f6c2c4g7g6b1c3d7d5c1g5c7c6c4d5c6d5 g5f6e7f6 10 33 464179142064529 e2e4c7c5b2b4c5b4a2a3e7e5g1f3b8c6c1b2g8f6 f3e5f6e4 8 -30 3929710249543573 e2e4c7c6d2d3d7d5f2f4d5e4d3e4 d8d1e1d1 10 -9 782805595062405 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5a3a4c7c6a4b5 c6b5b2b3 7 18 4102649229314509 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6d2d3 d7d5e4d5f6d5f3g5 11 95 1519568100514886 e2e4e7e5e1e2g8f6b1c3f8c5e2e1e8g8g1f3f8e8 d2d3d7d5c1g5c7c6 9 -75 3428566458037050 e2e4e7e6d2d3d7d5e4e5f7f6 g1f3c7c5 7 3 2515571249596462 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4f3e5d8e7e5f7 e7e4e1f1d4c2c4d3 10 -22 2839838972269814 e2e4e7e5g1f3b8c6d1e2f8c5g2g3g8f6f1g2 e8g8e1g1 10 30 760744934895734 d2d4d7d5c1h6g8h6d1d2e7e6b1c3c7c5d4c5 f8c5e1c1b8c6g1f3 13 659 1841213066864617 e2e4e7e5f1b5c7c6b5e2g8f6g1f3 d7d5f3e5 10 24 1000054875560283 d2d4d7d5c2c4e7e6g1h3c7c5d4c5f8c5g2g3 d5d4f1g2 8 50 2992135919819836 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4c7c6f1d3e8g8d1c2f6h5 h4e7d8e7 8 46 2280359911041089 e2e4e7e6g1e2d7d5e4d5e6d5d2d4g8f6b1c3 c7c6e2g3 10 20 4417705137190150 d2d4d7d5g2g3c7c5g1f3c5d4f1g2g8f6e1g1e7e6 f3d4e6e5 8 4 422260711204809 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6g2g3g8f6f1g2f8b4f2f4 d7d6f4f5 11 308 596945844525335 d2d4d7d5c2c4e7e6g1f3g8f6g2g3d5c4d1a4b8c6 f1g2f8b4c1d2f6d5 10 34 1147202009917443 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6d1c2b8d7b2b3f8d6 c1b2b7b6 7 24 2943298554540855 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6f1d3f8d6e1g1e8g8c1g5c8g4 b1d2f8e8 7 15 462361398862708 e2e4c7c6b1a3d7d5e4e5c8f5d2d4 e7e6f1d3 10 6 143402450530430 d2d4d7d5c2c4e7e6h2h4c7c5e2e3b8c6g1f3g8f6b1c3f8d6d4c5 d6c5a2a3a7a5b2b3 11 3 1538240614297254 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7d2d3g8f6h2h3b8c6 a2a4a7a6 9 26 2400880100960973 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3e8g8 c1g5h7h6 8 -57 3252496946794975 e2e4e7e5g1f3b8c6h2h3g8f6b1c3f8b4f1d3d7d5e4d5 f6d5e1g1 10 4 3571346697500539 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5b1c3b5b4c3d5 f7f5d2d3 12 674 1762638640960534 g1f3d7d5f3d4e7e5d4b3g8f6d2d3 f8d6g2g3 9 109 1571316594868757 e2e4c7c5h2h3g7g6g1f3 b8c6c2c3e7e5d2d4 9 -24 366067688226240 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3e8g8d2d3d7d6 c3a4c6a5 8 -51 3482807423718780 e2e4c7c5g1f3d7d6c2c3g8f6f1d3g7g6 d3c2f8g7 9 22 3815386786179976 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a5d3d4c5a7d4e5 c6e5f3e5 10 11 2966540979306896 e2e4c7c5b1c3b8c6g1e2g8f6d2d4 c5d4e2d4 9 -37 728432934343024 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6e1g1 g8f6d2d4f8e7d4d5 13 561 1733114535868463 c2c4e7e5d1a4g8f6b1c3b8c6g1f3h7h6d2d3f8c5 e2e3e8g8 10 -7 784309177073562 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6f1c4c7c5e1g1e7e6c4b3 b7b5a2a4c8b7a4b5 9 -19 1776685100261620 d2d4f7f5c1g5h7h6 g5d2g8f6 10 36 3965874183946031 e2e4e7e5f1b5c7c6b5e2g8f6 g1f3d7d5 10 -23 805331654477827 d2d4d7d5g2g3c7c5f1g2 c5d4g1f3 8 7 2813973186731238 e2e4c7c5g1f3d7d6a2a3g8f6b1c3g7g6d2d4c5d4 f3d4f8g7f2f3e8g8 11 11 1542915424766530 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8f1b5c6d4b5c4d7d6 c3e2d4e2c4e2c7c6 13 -624 2478538570050642 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5b1c3d7d6a2a4 c8g4c3b5g4h5h2h3 8 21 1648204502762151 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4e1g1d4e6 c2c3c7c6a2a4c5e7 12 -611 185893329186008 e2e4c7c5g1f3d7d6b2b3g8f6b1c3g7g6d2d4c5d4f3d4 f8g7c1b2b8c6d4c6 9 -9 3931221353046749 e2e4c7c5h2h3g7g6f1c4d7d6g1f3f8g7e1g1 g8f6f1e1e8g8c2c3 10 -17 1836022556345375 e2e4c7c6e4e5d7d6e5d6e7d6d2d4d6d5g1f3g8f6 f1d3f8d6 10 7 1214295783328096 d2d4g8f6e2e3e7e6g1f3d7d5f1e2c7c5e1g1 b8c6c2c4 8 -16 1802661023468412 e2e4e7e5f1a6b8a6g1f3d7d6d2d4 e5d4f3d4f8e7b1c3 14 648 2246314516884944 e2e4c7c5g1f3d7d6f3h4g8f6d2d3b8c6g2g3d6d5 f1g2d5e4 9 -32 118450405714341 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1c7c6a2a4 c5e7c4b3g8f6d2d4 13 644 1904991559371885 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c6d4b5d4 e5d4d1d4f7f6h2h3 13 529 2175058745106606 e2e4c7c5d2d3b8c6g2g3g8f6 g1f3e7e6f1g2d7d5 11 1 1975095451398992 c2c4e7e5c4c5f8c5b1c3b8c6g1f3d7d5f3e5 c5f2e1f2 11 187 2500513269024174 e2e4e7e5f1c4g8f6d2d3c7c6 g1f3d7d5 9 -8 2360858591485292 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1d8c7 e4e5g8h6 9 30 4434393022198205 g1f3d7d5c2c3c7c5d2d4e7e6e2e3 g8f6f1e2 8 7 2869431040346303 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8a2a4d7d6 g1e2g8f6 8 -3 1810395581839822 c2c4e7e5e2e3g8f6b1c3f8b4g1e2e8g8 e2g3d7d5 8 5 2451290354253023 d2d4g8f6b1a3e7e6g1f3c7c5e2e3d7d5f1e2c5c4 a3b1b7b5b2b3b8c6 10 -24 1050968874858357 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6d2d4 e5d4f3d4 10 -25 2167178992875072 e2e4c7c5f2f3e7e6f3f4d7d5d2d3b8c6 g1f3b7b6 8 -22 1703342419458735 d2d4g8f6g2g3d7d5g1f3c7c5 d4c5b8c6 8 -15 4352606804748461 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3f6g4 d1g4c6d4g4d1d4c6 12 46 85908593220896 e2e4c7c6d1e2c6c5f2f4b8c6g1f3g7g6e2f2d7d6f1c4 g8f6b1c3 9 -10 4250366326614315 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5c2c3d8b6b1a3d7d6 a3c4b6c7 7 -4 3588398037164569 e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6g1f3d6e5f3e5 b6d7d1a4 8 -62 2687982306859144 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6c2c4 d7d6d1c2c7c6b1c3 10 -69 3670534949461399 d2d4d7d5c2c4c7c6g1f3g8f6e2e3c8f5c4d5c6d5b1c3e7e6 f1b5b8d7 7 14 200036427720511 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1h7h6g5h4c7c5 c4d5f6d5 11 35 2210891796046975 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6d3d4 c8d7a2a4b5a4d4d5 13 649 3739164875953395 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5e1g1d7d6b1c3g8f6c3b5 f8e7d2d4e5d4b5d4 14 599 153912883506844 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6g1f3f6d5 f1c4e7e6b1c3f8e7 8 9 285050218757281 d2d4g8f6c2c4e7e6d1b3d7d5g1f3c7c5e2e3b8c6c1d2a7a6 f1e2c5d4 10 -29 556286341997139 c2c4e7e5h2h3g8f6d2d3d7d5c4d5f6d5e2e4f8b4c1d2 b4d2d1d2 9 45 3493279912738935 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3d7d5 e4d5f6d5b1c3d5c3 10 -101 2259827345259461 e2e4c7c6f1e2d7d5e4e5c6c5c2c3d5d4d2d3e7e6 g1f3b8c6b1d2g8e7 9 40 744119506107704 e2e4e7e5g1f3b8c6b2b4f8b4c2c3b4a5 b1a3d7d5 8 -146 3992468154593565 e2e4e7e5d1e2b8c6g1f3f8e7g2g3g8f6f1g2 d7d5e4d5d8d5b1c3 10 46 328611716866316 d2d4d7d5c1f4g8f6e2e3c7c5d4c5e7e6b2b4b7b6c5b6 f8b4c2c3 9 12 3166899694192207 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5f3h4 f5e6e2e4 8 -1 2111571848766378 d2d4d7d5c1d2c7c5e2e3e7e6c2c4 c5d4e3d4b8c6g1f3 10 18 663776764769311 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3d7d5e4d5f6d5h1g1c8e6 c2c3h7h6g4g5h6g5 8 -167 1060161616976937 e2e4c7c6f1e2d7d5e4e5c6c5c2c3c8f5d2d4 e7e6g1f3d8b6e1g1 9 -20 2328440347987504 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5g2g4f5e4g1f3e7e6c1d2 e4c6f1g2 9 -81 672037902536441 e2e4c7c5g1f3d7d6f3d4c5d4c2c3d6d5 e4d5d8d5c3d4g8f6 13 -556 3423919786274596 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3d7d6e1g1 f8e7d2d4e5d4f3d4 13 527 2555124740750936 e2e4c7c6g1f3d7d5e4e5c8g4h2h3 g4f3d1f3d8b6f1e2 9 -22 4011239120734335 e2e4c7c5f1e2b8c6g1f3e7e5e2c4g8f6 f3g5d7d5 9 27 2958505019487337 d2d4d7d5c2c4e7e6d1a4c8d7a4c2c7c5 d4c5b8a6g1f3g8f6 8 -55 3159192871744704 e2e4e7e6d1h5d7d5d2d3b8c6h5e2e6e5g1f3 g8f6c1g5f8e7c2c3 9 69 4270764242215064 d2d4g8f6c2c4g7g6b1c3d7d5c1g5c7c6 c4d5c6d5 8 29 3816994058582810 g1f3d7d5d2d4e7e6c2c4d5c4d1a4b8c6b1c3 f8b4e2e4 6 -33 2904040017628890 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5b2b3c7c5 b3c4b5c4 9 16 2665320925789543 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3g8f6g1f3 b5b4c3d5a8a5d5f6 12 679 4000177999044266 d2d4d7d5g2g4c8g4c2c3e7e6d1b3b8d7c1f4 f8d6f4d6 12 214 3003602805099086 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6b1c3g8e7d3d4b5b4c3d5 e7g6d4e5d6e5c2c3 13 620 887612283118983 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5f8e7d2d4d7d6 c2c3b4c3b2c3h7h6 11 -576 2275836472883832 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6e2e1e7e6g2g3b7b5f1g2 c8b7d2d3 10 49 2319325575608880 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6e7f3e5e7g6e5d3f8e7 e1g1c7c6e4e5d7d6 13 -462 180175634944320 g1f3d7d5c2c4d5d4b2b4g8f6g2g3c7c5c1b2d8b6 b4b5b8d7 9 -16 632225050380272 e2e4e7e6d1g4d7d5e4d5e6d5g4d1 g8f6d2d4 9 55 3920256736109891 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4b8d7g1f3e8g8 a1c1c7c5 11 35 486882630620065 d2d4d7d5c2c4e7e6f2f3c7c5c4d5c5d4 e2e4e6d5 7 -54 1220145374249297 d2d4g8f6h2h4d7d5c1f4c7c5c2c3 b8c6e2e3 7 41 1925877573589459 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5a4b3d8g5 e1f1d4b3a2b3g5g6 12 -767 4341260332307303 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7a2a4e7e5d2d3a7a5b1d2d8c7b2b3 f7f6d2c4b7b6h3h4 9 -45 1067575835689194 e2e4c7c5g2g3g7g6d2d4 c5d4d1d4 10 14 127320121680197 e2e4c7c5g1f3d7d6f3d4c5d4c2c3d6d5d1a4 c8d7a4d4d5e4d4e4 14 599 4495076710965913 d2d4g8f6b1d2c7c5e2e3c5d4 e3d4g7g6 11 7 3920554242492484 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1b5b4 e2f1a8a6d2d4e5d4 13 -658 1716506299177267 e2e4e7e5g1f3b8c6h2h4g8f6b1c3d7d5e4d5f6d5f1b5d5c3b2c3 f8d6d2d4 7 -4 1961665965057676 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7d2d4e7e5b1a3 c5d4c3d4c8d7e1g1 11 584 80134419774367 e2e4e7e6f1a6b8a6g1e2b7b6c2c4c8b7b1c3g8f6 d2d4d7d6a2a3f8e7 13 -646 3025084369053822 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5b6e7e6b1c3d8b6e2e4 e6d5e4d5 10 -63 3202224701262996 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5c2c3b5a4c3d4 e5d4d1a4c7c5e1g1 14 687 2465867355247949 b2b3d7d5c1b2c8g4g2g3b8c6d2d4d8d7f1g2e8c8h2h3 g4f5g1f3g8f6e1g1 9 -27 854745094083211 d2d4d7d5c2c4e7e6d1b3c7c5g1f3c5d4 c4d5g8f6 9 7 1065094646912371 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c8d7e1g1g8f6 d4e5c6e5f3e5d6e5 12 -538 4316582020012690 e2e4c7c5d2d4c5d4g1f3e7e5 c2c3b8c6 11 -7 1577858307642621 e2e4c7c5g1f3d7d6f3g5g8f6b1c3e7e6g5f3f8e7g2g3d6d5 e4d5e6d5 10 -37 2759762173297649 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5e1g1d7d6 d2d4e5d4f3d4c6d4 12 -610 688788915277040 e2e4e7e6a2a4d7d5e4d5e6d5g1f3g8f6d2d4 f8d6f1d3 10 8 2938031081872495 e2e4e7e5g1f3b8c6b2b4f8b4c2c3b4a5f1b5g8f6e1g1 e8g8d1a4 12 133 799545929928657 d2d4d7d5c2c4e7e6c1h6g8h6b1c3c7c6c4d5 e6d5e2e4f8b4f1d3 13 691 2910622763403188 e2e4c7c5h2h3g7g6f1c4d7d6g1f3 g8f6d1e2f8g7c2c3 10 -21 4106768448623405 e2e4c7c5d2d4c5d4g1f3e7e5c2c3g8f6 f3e5b8c6e5c6d7c6 11 29 104672507951490 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7f1g2a8b8 d2d3h7h5 6 -8 1457923191176128 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6d2d3b8c6 e3d4e5d4 10 -16 2966550918706184 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g8f6e1g1f8e7c4b3e8g8e4e5 c6e5d2d3e5c6b3a4 14 823 1928738804712415 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7a2a4f8e7a4a5 e8g8f1d3 9 -55 1293056570390418 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3b5d7d6e1g1f8e7c2c3 g8f6d2d4e5d4c3d4 13 669 721477667764389 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6d2d3b8c6e1g1 g8f6b1d2d8c7c4b5 13 670 2569665140983594 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5g1f3d8b6 e2e4d5f6 9 45 2723047885943069 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6 f1c4e7e6 6 32 393053453688364 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6d2d3d7d6 b1c3h7h6 7 12 4466509729855131 d2d4g8f6c2c4c7c5d4d5b7b5g1f3 e7e6d5e6 8 -72 3488806103594324 e2e4c7c6h2h4d7d5e4e5d5d4g1f3c8g4f1e2d8d5 e1g1g4f3 8 29 572810497919113 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6g1f3b6b2 a1b1b2c3f1b5c3a5 9 -23 3964082632017809 d2d4g8f6c2c4e7e6d1a4c7c5e2e3b8c6g1f3 d7d5b1c3 9 12 1137164632174073 e2e4e7e5g1f3b8c6h2h3g8f6b1c3f8b4f1d3 d7d5e4d5f6d5d3e4 8 -1 2531473530329165 e2e4c7c5g2g3g7g6f1g2b8c6g1f3f8g7e1g1d7d6 d2d3h7h5 6 1 1670073966657494 d2d4d7d5c2c4e7e6g1h3c7c5d4c5f8c5g2g3g8f6f1g2e8g8c4d5 e6d5e1g1 10 19 2432265869779801 e2e4c7c5g1f3g7g6c2c3d7d6d2d4d8c7c1f4 g8f6b1a3 8 -57 2862251401571464 e2e4e7e6d2d3d7d5b1d2f8e7g1f3 c7c5c2c3b8c6f1e2 10 -8 2162039521674343 c2c4e7e5g1f3e5e4f3d4b8c6e2e3g8f6 b2b3c6d4 7 -2 465087912919180 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4c8g4f1e2f6d7h2h4g4f3e2f3 c7c5d4d5 8 7 4285357092305918 c2c4e7e5h2h4g8f6b1c3f8b4c3d5f6d5 c4d5e8g8 8 -26 2888870287333558 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4f8b4b1c3g8e7g1f3 b8c6f1d3 6 3 2728934211830689 e2e4c7c5g1f3d7d6h1g1g8f6b1c3b8c6g1h1c8d7 d2d4c5d4 8 -18 2333479553578135 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1b5c8d7b5c4d8c7 d2d3b7b5 8 59 1267900904875514 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6e4d5f6d5 e2e1c8e6b1c3h7h6 9 -134 4212120251330318 d2d4g8f6g2g4f6g4e2e4d7d6h2h3g4f6 b1c3g7g6c1e3f8g7 11 -89 4113087065265070 e2e4e7e6d1e2c7c5g1f3b8c6c2c3 f8e7d2d4c5d4c3d4 10 6 1911642268215072 g2g3e7e5c2c4c7c6 d2d4e5d4 9 16 76669311262068 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5g6b1c3g8e7a2a4a7a5 c3d5e7d5 12 -587 3632270808924684 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5b4c5c2c3f6e4d2d4 e5d4b5d3 7 -150 593740701436483 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3c8f5d1b3 b7b6g1f3f8e7f3e5 8 -31 2338348313918152 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6d2d4 c5d4f3d4a7a6e1g1 10 -14 127123888530217 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6h2h3 f8g7f1d3e8g8g1f3 9 -70 331632849372083 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3g8f6c4e2f6e4 d2d4c5b6b1d2e4d2 12 -637 4239406410785518 d2d4g8f6g1f3g7g6c2c4f8g7b1c3e8g8e2e4d7d6c1e3e7e5 f1e2e5d4 10 37 235260228910413 c2c4e7e5f2f4e5f4g1f3f8e7e2e4f4e3 d2d4d7d5 9 -122 2816351087823873 e2e4e7e6h2h4d7d5e4e5c7c5g1f3b8c6c2c3 d5d4b1a3 8 0 1743215511468460 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5b1c3a7a6 c4e2b7b5 7 21 574077955253541 d2d3g8f6e2e4e7e5g2g3b8c6f1g2 d7d5e4d5 10 18 200910343945164 d2d4d7d5c1f4g8f6e2e3c7c5d4c5e7e6b2b4b7b6 c5b6f8b4c2c3b4d6 6 -8 3901135209478543 e2e4e7e6c2c4d7d5e4d5e6d5 d2d4g8f6 10 2 3196406674248040 e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3c8d7f1e2g8e7 e1g1e7g6e2d3f8e7 10 39 689642617350378 d2d4g8f6c2c4e7e6d1d2d7d5e2e3f8e7g1f3e8g8f1d3c7c5e1g1 d5c4d3c4c5d4e3d4 11 31 4326203090362436 d2d4d7d5c2c4e7e6d1c2d5c4c2c4a7a6g1f3b7b5c4c2 c8b7a2a4 9 11 2644633495553535 e2e4c7c5b1a3d7d6g2g3b8c6f1g2g7g6g1e2 e7e5c2c3f8g7d2d3 9 -4 188875711871014 c2c4e7e5h2h4g8f6d2d3c7c6g1f3 f6g4b1c3 8 50 1025142510911008 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5f1e1 c5b6c2c3g8e7d2d4 13 725 3462993708006732 c2c4e7e5g1f3e5e4f3d4b8c6e2e3g8f6b1c3c6d4 e3d4d7d5d2d3c7c6 10 2 115140698821479 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7 c4d5e6d5b1c3c7c5 10 0 1606027852407610 d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8b4c1d2 a7a5a2a3b4e7c4d5 11 -8 1837708537016023 d2d4d7d5e1d2g8f6d2e1g7g6c2c3c7c5g1f3 b8c6d4c5e7e5b2b4 9 61 3182890890787622 d2d4g8f6c2c4e7e6c1h6g7h6b1c3f8g7 e2e4d7d6g1f3e8g8 14 -650 449559026154240 d2d4d7d5d1d2g8f6e2e3c8f5f1d3e7e6g1f3f8d6 d3f5e6f5 9 -22 1881472917207009 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5d2d4c5d4f1e2b8c6f3d4h5e2 d4e2g8f6 11 -182 753506735132360 d2d4g8f6c2c4e7e6g1h3d7d5e2e3 c7c5c4d5c5d4d5e6 9 36 1739552625178500 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4c6e5 d4e5f8b4c2c3b4e7 13 -552 1081648687892166 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6e4f5e8g8d3b5 e5e4d2d4 10 101 1089104946862325 e2e4c7c6h2h3d7d5e4e5c8f5g1f3e7e6d2d4c6c5c2c3 b8c6f1e2c5d4f3d4 8 -10 2901138089155411 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1g8f6c2c3 c5b6d2d4d7d6b1d2 12 654 1308898745185603 e2e4e7e5c2c4f8c5g1f3b8c6f1e2d7d6b1c3 g8e7d2d3 8 41 3677983082540407 d2d4d7d5c2c4e7e6h2h4c7c5e2e3g8f6g1f3f8e7 d4c5e8g8 9 -24 3550435902529437 e2e4c7c6f1b5c6b5g1f3e7e6e1g1d7d6 a2a4b5b4c2c3b4c3 13 -585 3173387479934497 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5c2c3g8f6 d2d3e7e6 11 -275 1038975141749439 e2e4c7c5d1f3b8c6c2c3g8f6f1b5d8b6 b1a3e7e6 9 -26 4244794833330319 e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6e5d6e7d6b1c3 c8f5d1f3 8 -69 1947439725970432 c2c4e7e5b1a3g8f6d2d3d7d5c4d5 f6d5g1f3 9 52 493916202517668 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5c1e3c5e3 f2e3d7d6e1g1c6a5 10 -21 1759695276700690 e2e4c7c5f1a6b8a6g1f3d7d6e1g1e7e5 c2c3g8f6d2d4f8e7 13 -671 1903352521517481 d2d4d7d5c2c4e7e6f2f4c7c5e2e3g8f6 g1f3b8c6 8 -52 185243784981070 d2d4g8f6e2e4f6e4f1d3 d7d5g1f3c8g4h2h3 11 78 2992550816817086 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4e8g8g1f3b7b6c4d5f6d5 h4e7d5e7 8 31 50003549643255 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5c2c3b5a4c3d4e5d4 e1g1c7c5d1a4c8b7 14 -667 822105500761988 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5g8e7d2d4d7d6c2c3 e7d5e4d5c6e7d4e5 12 589 2312824291380505 d2d4d7d5g1f3g8f6c2c4c7c6c4d5c6d5c1f4d8b6 b1c3b6b2f4d2c8f5 8 26 1491946155170485 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7c1b2e8g8f3e5d7d5 d2d4c5b6 9 22 593426271582584 e2e4e7e6f1b5a7a6b5e2d7d5e4d5e6d5 g1f3g8f6 10 -4 2810966023009112 e2e4e7e6c2c3d7d5e4e5d5d4g1f3b8c6 f1b5c8d7 7 25 4086108082602685 e2e4c7c5g1f3g7g6c2c3d7d5e4d5d8d5 d2d4g8f6b1a3f8g7 10 41 3920802253707565 d2d4g8f6c1h6g7h6b1c3d7d5d1d2b8d7e1c1 h8g8g1f3d7b6e2e3 13 721 691464389948620 e2e4c7c5g1f3d7d6g2g3g8f6b1c3e7e5d2d3b8c6 f1g2f8e7 8 11 3963663235475924 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5b2b3a7a5b3c4 f8b4b1c3g8f6c1b2 7 12 1374851585512335 e2e4e7e6f1a6b8a6g1f3b7b6a2a3c7c5e1g1 g8e7b1c3e7g6d2d4 13 676 3109849208511198 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1e1d1g8f6f1d3 e7e5g1f3 8 -9 3426469542522459 d2d4d7d5b2b4e7e5d4e5f8b4c1d2 b4d2d1d2 10 67 314481445436614 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6f1c4c7c5 e1g1e7e6c4e2b7b5 10 28 866882678016653 e2e4d7d5e4d5g8f6g1f3d8d5d2d4 c8g4f1e2 7 -62 1216617809532056 c2c4e7e5d1b3g8f6b1c3b8c6e2e3g7g6f1e2 f8g7d2d3b7b6g1f3 9 6 716971757432316 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5c2c3 g8f6d2d4g7g6e1g1 13 713 2446828096265362 e2e4e7e5f1d3g8f6b1c3f8c5g1f3e8g8e1g1b8c6 c3d5d7d6c2c3f6d5 9 -9 792238021134577 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3f6g4d2d4e5d4 c3a4c5e7 10 -67 1821118902977932 c2c4e7e5h2h4g8f6b1c3f8b4c3d5f6d5c4d5e8g8 g1f3d7d6 7 -31 3778750871069196 g1f3d7d5g2g4c8g4f1g2e7e6d2d4 c7c6c2c4g8f6e1g1 9 197 683703304323344 e2e4c7c6f1c4d7d5e4d5c6d5c4b5b8c6d2d4 c8f5g1f3 7 19 308184453496500 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3d7d6c1e3f8e7d1e2 e6e5d4f5c8f5e4f5 11 -29 4317881108265687 d2d4d7d5c2c4e7e6b2b4d5c4e2e3b7b5a2a4c7c6c1d2g8f6 g2g3c8b7f1g2a7a5 8 -135 2259531987872001 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6e2e3c4e6f1h3 e6a6d2d4b8c6g1e2 10 164 2132058345011347 d2d4d7d5c2c4e7e6b1d2c7c5d4c5f8c5e2e3g8f6g1f3e8g8 f1e2d8e7c4d5e6d5 9 -25 593094515299479 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8e1g1f8e8a2a4h7h6c1e3 c6d4e3d4 10 30 2264173958737581 e2e4e7e5d1g4g8f6g4e2b8c6g1f3 f8c5d2d3 8 110 3125497097554933 d2d4d7d5c2c4e7e6f2f3c7c5c4d5e6d5 e2e3b8c6 9 -61 2009713226405042 e2e4e7e6g2g3d7d5e4e5c7c5c2c3b8c6d2d4g8e7 g1f3c8d7 9 -3 4146854563198091 g1f3d7d5h2h4c7c5c2c3b8c6 d2d4e7e6 10 -44 2569840689927566 e2e4e7e6g2g3d7d5e4e5c7c5g1f3b8c6f1g2d8c7 e1g1c8d7f1e1g8e7 11 -6 3811955457944917 e2e4c7c5g1f3d7d6h2h4c8g4c2c3g8f6d1b3d8c7 f3g5e7e6 9 5 295187526290380 d2d4d7d5b1c3g8f6c1f4c8f5 e2e3e7e6f1d3f5d3 10 7 2744845491363046 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3b8d7a1c1h7h6g5h4 d5c4f1c4 9 -27 3993026230548330 d2d4d7d5f2f4g8f6g1f3c8f5e2e3e7e6c2c4 c7c5c4d5e6d5b1c3 8 54 3959206887190940 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5d7d6d2d4 f7f6g1h1g8e7d4e5 12 671 2265928506829487 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6b1c3 d5c4f1c4 9 8 4391421701361126 e2e4e7e5g1f3b8c6e1e2d7d5d2d3c8g4 e2e1g8f6 8 -124 2829353857543859 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5a2a4c7c6 b1c3g8f6 8 -34 1902219915901709 e2e4e7e5g1f3b8c6f1d3g8f6b1c3a7a6e1g1d7d6d3c4c8g4 h2h3g4h5 9 0 2531947928421314 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4f8e7d2d3 b8c6e1g1 7 -23 1198695844394278 d2d4d7d5c2c4e7e6g2g4c7c5f1g2d5c4 g1f3b8c6 10 -65 199443429983139 e2e4e7e6d1e2c7c5g1f3b8c6g2g3f8e7f1g2 d7d5d2d3g8f6e1g1 9 -1 108174351262774 d2d4g8f6c2c4e7e6c1f4f8b4b1c3d7d5c4d5 e8g8d5e6 7 6 1179869809270064 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5e1g1d7d6b1c3 f8e7d2d4c6d4f3d4 12 613 3801118171020496 e2e4e7e6g2g3d7d5e4e5c7c5c2c3d5d4 b1a3b8c6 9 7 1796280017825704 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3f5e4d3e4g8f6e4f3b8d7c1f4 f6d5f4d2 6 -37 4298485244493489 c2c4e7e5a2a4g8f6g1f3e5e4f3d4b8c6d4c6d7c6 d2d4e4d3 8 -97 552008296071509 e2e4e7e5g1f3b8c6d1e2f8c5d2d3g8f6c1e3c5b6c2c4e8g8 e3b6a7b6 10 -26 1098384522957341 d2d4d7d5c2c4e7e6c1h6g8h6e2e3g7g6c4d5e6d5f1b5c7c6 b5d3a7a5g1f3f8b4 12 -809 2390987984032729 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d4e4d4c4f7e8f7 d1h5f7f8h5f3g8f6 14 -684 3589850378237974 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6g1f3e8g8 f1e2f8e8 8 -137 3633941575317 a2a4e7e5e2e4g8f6g1f3f6e4 f3e5d8h4d1e2f8c5 10 -28 3145216188734035 g1f3d7d5b2b4g8f6a2a3c8f5 e2e3a7a5 6 -12 715736602737144 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6b1c3 b5b4c3d5g8f6e1g1 14 509 456953366425436 e2e4c7c5g1f3d7d6c2c3g8f6f1d3g7g6d3c2f8g7 h2h3e8g8 10 22 2834672369533752 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3g7g6 f1c4f8g7h2h3e8g8 10 85 2738112246563857 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3e8g8h2h3c6a5c4b3 a5b3a2b3 11 156 1084075143536084 e2e4c7c5f1b5a7a6b5e2b8c6g1f3e7e5e1g1 g8f6b1c3 10 13 1552767851818938 f2f4g8f6e2e3c7c5 b2b3d7d5 8 -31 1615369347660164 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3d7d5e4d5f6d5 d2d3d5c3 9 -42 4125061927274869 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4c3d5f8e7d2d4d7d6f1h1 c8g4f3e5c6e5d4e5 13 638 381525791043552 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5g6c3b5e8d8d2d4g6e4f1e2 e4g2e2f3g2g6d4e5 12 618 47457218305192 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1c4f6d5b1c3 e7e6d2d4d5c3b2c3 9 -10 1877742336221764 c2c4e7e5d1a4g8f6b1c3b8c6g1f3h7h6d2d3f8c5e2e3 d7d6f1e2 6 12 801476631466241 b2b3d7d5c1b2c8g4g1f3e7e6e2e3g8f6f1e2 f8e7c2c4c7c5h2h3 8 -10 3943376129126802 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7h2h3 g8f6d2d3 9 -26 756250307013629 g2g4d7d5c2c4b8c6f1g2d5d4 h2h3e7e5 8 -100 1168033828304448 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6d2d4d7d6e1g1g8e7 a2a4a6a5d4d5c6b8 12 -628 316964984770487 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2c5a7b2b4 e8g8c4b3 8 -5 1257349640510362 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6d2d4c6d4 f3d4e5d4d1d4h7h5 14 -595 3119972144447575 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7a2a4e7e5 a4a5g8f6 8 58 2341546741373454 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5f8e7 d2d4d7d6e1g1g8f6 12 -504 3308573049130615 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4g1f3d4e2f3h4e2c1b1c3c1a2 c4a2g8f6 9 -122 3023943905851117 a2a3e7e5c2c4g8e7 b1c3d7d5 9 9 1537994147349330 e2e4c7c6a2a4d7d5b1c3d5d4c3e2e7e5g1f3 g8f6e2g3h7h5f3e5 8 0 2740719220533858 e2e4c7c6a2a4d7d5e4e5c6c5 c2c3c8f5 9 15 805361069198871 d2d4d7d5c1e3c7c5c2c4g8f6g1f3b8c6b1c3 c5d4e3d4 10 63 877387469740928 e2e4c7c6f1e2d7d5e4e5c6c5c2c3c8f5 g1f3b8c6d2d4e7e6 9 34 348833076583914 e2e4e7e5g1f3b8c6h1g1f8c5f1c4g8e7b1c3e8g8d2d3 d7d6c3a4c5b4c2c3 9 42 2702131046617125 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7e1g1d7d6d2d4e5d4 b5d4c6e5d4f5e7f6 12 -557 1925495919395153 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1b5b4e2f1d7d6d2d4c6d4 f3d4e5d4e4e5d6d5 14 -687 2441906415765067 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3c6d4e3d4 d7d6d1d2e8g8f2f3 9 -60 1241863667224077 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5g8e7 d2d4d7d6e1g1d8d7 12 -493 94472274087862 e2e4c7c5d1f3b8c6c2c3g8f6 f1b5e7e5d2d3d7d5 10 -63 588387334807542 e2e4c7c6b2b3d7d5e4d5c6d5g1f3b8c6f1b5 f7f6c2c4 6 -8 1477324427473873 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6b1c3d8c7h2h3f8b4f1d3b4c3 b2c3d7d6 8 21 3987059316008202 e2e4e7e6f1c4d7d5e4d5e6d5c4e2f8d6g1f3 g8f6d2d4 9 17 1426365634205345 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6c2c4d7d6b1c3e8g8 a1b1c7c6b2b4a6c7 9 71 836298765622029 g1f3d7d5a2a3c7c5e2e3 e7e6d2d4g8f6d4c5 7 -19 3515837535918810 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4d6d2d4g8f6e1g1 h7h6f1e1 9 -1 285750399410333 g1f3d7d5e2e4d5e4f3e5 b8d7d2d4 9 153 134803982368602 e2e4c7c6f1d3d7d5b1c3e7e5g1f3f8d6e4d5 g8f6d5c6b8c6h2h3 11 -21 4292560102000566 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7f1d3e8g8g1f3c7c5d4c5 d6c5d1e2c8g4e4e5 11 -66 3375278788440252 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5g2g4 f5d7f1g2 9 -71 3532779006427012 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5e2e3f6h5 f4g5h7h6 7 -2 2717500166295422 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6f1e2 c7c6g1f3 9 121 1870398229756056 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4d5b8a6c1e3f6g4 e3d2f7f5 10 28 764982821038664 d2d4d7d5c1f4g8f6e2e3c7c5d4c5e7e6 b2b4b7b6 6 10 3926726321980480 f2f3e7e5b1c3 d7d5e2e3 10 76 728556570655710 d2d4g8f6b2b4d7d5e2e3c8f5f1d3 e7e6a2a3 8 25 3141944157066315 d2d4d7d5c2c4e7e6f2f4c7c5e2e3f8e7b1c3g8f6g1f3 b8c6a2a3 9 49 3948021323447372 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5b1c3d7d6 c1g5h7h6g5f6d8f6 9 -3 2891619903539502 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5b6e7e6 b1c3f6d5 8 19 777167146404441 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7d2d4e7e5 b1a3c8d7e1g1f7f6 13 -590 3861991914373151 e2e4c7c5f1e2b8c6g1f3g8f6b1c3e7e6d2d4d7d5 e4d5e6d5 9 37 2256797012179437 e2e4e7e5g1f3b8c6f1e2g8f6b1c3d7d5e4d5f6d5e1g1 d5c3b2c3 8 23 2706826675970215 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3g8f6c4e2f6e4g2g3e4f2 g3h4f2d1d2d4e5d4 12 -623 1277626136166403 e2e4e7e6d1h5d7d5d2d3c7c5h5e2b8c6g1f3g8f6 e4d5f6d5 9 -53 930311684555039 d2d4d7d5c2c4e7e6e2e4d5e4b1c3b8c6c1e3g8f6 h2h3f8e7g1e2e8g8 9 -49 340706387416136 g1f3g8f6g2g3g7g6f1g2f8g7 c2c4e8g8 8 20 996452296359450 e2e4c7c5g1f3d7d6b1a3g8f6e4e5d6e5 f1b5c8d7 8 -3 2045464614312995 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1f8e7d2d4 e5d4f3d4b5b4c2c3 13 571 188731726999218 e2e4c7c5f1b5a7a6b5e2b8c6g1f3g8f6b1c3e7e5 d2d3d7d6 9 -13 3369056072291450 e2e4e7e6b1a3d7d5e4d5 e6d5g1f3 9 28 2289664201307222 e2e4c7c5g1f3d7d6e1e2g8f6b1c3c8g4e2e1b8c6 h2h3g4f3 8 -17 4076024165019063 e2e4c7c5g1f3d7d6h2h4c8g4d2d4c5d4 d1d4b8c6 7 12 4423204973541084 g1f3d7d5f3g1e7e5e2e3g8f6 d2d4b8c6 9 -82 2641480063428465 e2e4e7e6e1e2d7d5e4d5e6d5 e2e1d5d4f1b5b8d7 10 -67 4289812836404464 e2e4c7c5d1f3b8c6c2c3a7a6g1e2 e7e6d2d4 9 34 1472022771863017 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8 a2a4d7d6g1e2 8 -5 2119963808802949 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5c2c3b5a4 c3d4e5d4d1a4c8b7 14 -631 4345671685322396 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c1g5h7h6g5f6d8f6 c3d5f6d8 7 -1 3343143008342527 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1f8e7d2d4d7d6b1c3g8f6c3b5e8g8 a1a3e5d4f3d4c6d4 13 -549 3177917969619593 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3d7d6d2d4f8e7b3b5 d8d7b5e2g8f6d4d5 13 608 2682736458798813 f2f3e7e5b1c3g8f6 e2e3d7d5 9 -63 1421727625704255 d2d4d7d5b1d2g8f6g1f3e7e6e2e3f8e7f1e2e8g8 b2b3b7b6c1b2b8d7 9 6 4214632802548017 e2e4c7c5g1f3d7d6f3g5g8f6b1c3e7e6g5f3f8e7g2g3d6d5e4d5 e6d5f1g2d5d4c3e2 11 39 3781352002802891 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6e1g1e8g8 d2d3d7d5 9 0 2624451288668895 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g8f6 b1c3b8c6 9 11 4478949386664770 d2d4g8f6c2c4e7e6g2g3d7d5f1g2f8e7g1f3b8d7d1c2 e8g8e1g1 6 -34 2058105339725111 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4c1e3d8f6e3d4 c5d4f3d4 11 11 552091637990062 e2e4c7c6g1f3d7d5e4e5c8g4d2d4e7e6c2c3g4h5h2h3 g8e7f1e2c6c5e1g1 9 -26 581731522056787 e2e4c7c5h2h3g7g6f1c4g8f6b1c3b8c6c4b3e7e6d2d3 d7d5e4d5 7 -4 1711024058018325 e2e4c7c5f1b5a7a6b5e2b8c6g1f3g8f6b1c3 e7e5d2d3 10 12 2241800883429553 d2d4d7d5c2c4c7c6g1f3g8f6e2e3c8f5c4d5c6d5 d1a4f5d7 7 15 108743441340660 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5e1g1d7d6 h2h3h7h6c1e3g7g5 7 -14 4010622214856279 d2d4g8f6c2c4g7g6b1c3d7d5g1f3f8g7c1g5f6e4c4d5 e4g5f3g5e7e6 11 36 4223529179935691 e2e4c7c5f1d3g7g6g1f3f8g7c2c3b8c6d3c2d7d5e4d5 d8d5d2d3c8f5e1g1 9 38 1267321338528939 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4b8d7f1e2 e7e5d4e5 9 -44 3765902697224828 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6f1c4c7c5e1g1 e7e6d4c5d8d1f1d1 11 -25 1358729365240943 e2e4c7c5c2c4d7d6g1e2e7e5 b1c3h7h5 8 -17 2994890774169174 e2e4c7c6g1h3d7d5b1c3d5d4c3e2e7e5d2d3f8e7 g2g3h7h5f2f4 8 -61 446984556175730 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g8f6f1g2g7g6c2c3e7e5 d2d3f8g7 8 -13 486732131365885 c2c4e7e5c4c5f8c5b1c3d7d5e2e3d5d4c3e4c5b6g1f3 b8c6f1b5g8f6b5c6 12 242 3003111013129465 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6d2d3 a7a6b1c3b7b5c4b3 12 682 1682518928683187 d2d4d7d5c2c4d5c4g1f3a7a6e2e3e7e6 f1c4c7c5 12 32 80952461246106 e2e4c7c5d1f3b8c6c2c3g8f6f1b5 d8c7f3e2e7e5g1f3 9 44 1297776913520917 e2e4e7e5g1f3b8c6e1e2d7d5d2d3c8g4e2e1d5e4d3e4 d8d1e1d1f7f5h2h3 10 107 3956155601333690 e2e4c7c5d1g4g8f6g4h4b8c6 g1f3e7e5 8 -79 4257445498134176 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6b1d2f6h5d4c5g7g6 f4e5c6e5 9 30 1732654509407732 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4e1g1d4e6d1e2d8e7 c2c3c7c6b2b4c5b6 12 -644 384969946578002 e2e4c7c6g2g4d7d5d2d4d5e4b1c3e7e5c3e4e5d4d1e2 c8e6c1f4 7 43 4461655005225090 e2e4c7c5f2f4e7e6g1f3b8c6c2c4g8h6b1c3f8e7d2d4 c5d4f3d4 8 -23 2070661514366110 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6d2d4c6d4f3d4e5d4d1d4 f7f6b1c3c7c6a2a4 12 591 277561522817004 e2e4c7c6d2d3d7d5g1f3d5e4d3e4d8d1 e1d1g8f6 8 8 1808095516015990 g1f3d7d5e2e3g8f6d2d4e7e6f1d3c7c5e1g1b8c6b2b3f8e7 c1b2e8g8 8 10 3141008724954277 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7d2d3e7e5a2a4b7b6 e1g1g8e7 7 72 3084590389445358 e2e3d7d5d2d4e7e6g1f3 g8f6c2c4 7 -15 204599690247381 e2e4e7e6g2g3d7d5e4e5c7c5g1f3b8c6 c2c3d8c7 8 -5 4264184250050740 e2e3d7d5d2d4e7e6g1f3c7c5b2b3g8f6 c1b2c5d4 8 6 3575406885710396 e2e4e7e6g1h3d7d5e4d5e6d5 h3f4g8f6d2d4f8d6 11 -37 3491123361777461 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7a2a4d7d6 d2d4c5d4 8 34 3497039169571925 d2d4g8f6h2h4d7d5c1f4c7c5c2c3e7e6e2e3 f8d6f4d6d8d6g1f3 9 16 650581522561635 e2e4c7c5c2c3g8f6e4e5f6d5g1f3d7d6d2d4 e7e6f1d3 8 -53 1533172262586967 e2e4e7e6e1e2d7d5e4d5e6d5e2e1g8f6d2d4f8d6 b1c3e8g8c1g5f8e8 7 -101 2523412789302028 d2d4d7d5a2a4c8f5c2c3 g8f6g1f3 9 4 2331290162518189 d2d4f7f5g2g3g8f6f1g2d7d5g1h3e7e6c2c4f8d6 e1g1e8g8b1c3c7c6 8 49 214813086805383 g1f3d7d5e2e3g8f6c2c4e7e6 b1c3c7c5 7 14 506820788483658 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c3d5f6d5e4d5c6d4 f3d4c5d4 9 12 3694416844914929 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3f6g4d1g4c6d4g4d1 d4c6a1c1d7d6f1e2 9 -58 4147074301358898 e2e4e7e5f1b5c7c6b5e2d7d5e4d5c6d5d2d4e5e4c2c4 f8b4c1d2 9 16 4268354508838048 e2e4e7e5g1f3b8c6g2g4g8f6b1c3f8c5 g4g5f6g4d2d4e5d4 8 -74 3761813967166222 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6h2h3g7g6 f1c4f8g7 10 97 3839987800452303 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5f1b5 f6e4d1e2 8 20 198596510742728 e2e4e7e5g1e2g8f6b1c3d7d5d2d4f6e4d4e5e4c3e2c3d5d4 c3b5b8c6 7 -24 3159973573897654 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5f3e5 f7f6e5f3g8h6e1g1 13 687 951199713477611 e2e4e7e5h2h4g8f6g1f3 b8c6b1c3 10 36 2474488119634411 g1f3d7d5c2c4d5d4e2e3c7c5b2b4c5b4 e3d4e7e6 9 34 2919036683721834 d2d4d7d5h2h3c7c5e2e3g8f6g1f3e7e6f1e2c5d4 e3d4f8d6 9 7 3432685140194457 e2e4c7c5g1f3d7d6h1g1g8f6b1c3b8c6g1h1c8d7d2d4c5d4 f3d4g7g6c1e3f8g7 9 -27 3642409258189413 e2e4c7c5g1f3d7d6h1g1g8f6b1c3g7g6 g1h1b8c6 8 -43 1842146148698680 e2e4c7c5f1a6b8a6g1f3g7g6d2d4f8g7e1g1d7d6 d4c5a6c5b1c3c5e6 13 -647 1261458920576852 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6g1f3e8g8f1e2b4a5 e1g1f8e8d2d4b8d7 10 -114 3325246025566952 e2e4e7e5e1e2g8f6b1c3f8c5e2e1d7d5e4d5e8g8d2d3 f6d5c3d5 11 137 1186722392637553 e2e4c7c5g1h3b8c6b1c3e7e6 g2g3g8f6 9 -22 778504715558520 d2d4d7d5b1a3e7e6e2e3c7c5g1f3g8f6c2c4b8c6f1e2 c5d4f3d4 9 33 132756494687895 e2e4c7c5g1f3d7d6g2g4c8g4f1e2g8f6d2d4g4f3e2f3 c5d4d1d4 11 166 907057708710489 e2e4e7e5g1f3b8c6b1c3g8f6f1b5c6d4f3d4e5d4e4e5d4c3e5f6d8f6 d2c3f6e6 9 18 808326998548721 e2e4c7c5g1f3d7d6f3d4c5d4c2c3e7e6c3d4d6d5e4e5 g8h6b1c3c8d7f1d3 12 672 3365920906990062 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6c2c4c8b7b1c3f8e7 d4d5d7d6 10 74 1326308435605586 d2d4d7d5g2g3c7c5f1g2c5d4 g1f3g8f6 8 -7 2110118030400427 e2e4e7e5g1f3b8c6c2c3d7d5d1a4f7f6e4d5 d8d5d2d4 10 24 2543339732180515 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a5e1g1d7d6f1e1e8g8h2h3h7h6 d3d4c5b6 10 24 2865172939966074 g1f3d7d5d2d3g8f6g2g3c7c5c2c4d5d4f1g2b8c6 e1g1e7e5e2e3f8d6 11 -12 1704008014158602 d2d4g8f6d4d5e7e6d5e6f7e6e2e3b8c6f1e2f8d6 g1f3d8e7 10 -3 3198192517810734 e2e4c7c5d1e2b8c6d2d3g8f6g2g3d7d5 f1g2c8g4 8 -46 3338151417334084 e2e4c7c5b1a3d7d6c2c3 g8f6g1f3e7e6f1e2 9 -13 3749859453780399 e2e4e7e6d2d4d7d5b1c3g8f6e4e5f6d7c3e2c7c5 c2c3d8a5 9 50 914785282694605 b2b4e7e5a2a3d7d5c1b2 a7a5b2e5b8c6e5b2 8 26 3600595659781854 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3b5b4e1g1d7d6f1e1c6d4 f3d4e5d4d2d3f8e7 14 -637 3690473443115190 e2e4c7c5g1f3d7d6h1g1g8f6b1c3b8c6g1h1 g7g6d2d4c5d4f3d4 9 34 1176319545462311 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4c3d5f6d5 e4d5e5e4 8 6 945848160091315 e2e4e7e5g1e2g8f6b1c3b8c6 d2d4e5d4e2d4f8b4 10 13 1637394145844337 b2b3e7e5c1b2b8c6c2c4 g8f6e2e3 10 16 188122544270127 e2e4c7c5b2b3b8c6f1b5c6d4b1c3d4b5c3b5 a7a6b5c3 8 15 1797774600676685 d2d4d7d5h2h3c7c5e2e3g8f6g1f3e7e6f1e2c5d4e3d4f8d6 e1g1b8c6e2d3e8g8 9 20 1156514829013013 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2e8g8e1g1 d7d6c3d5 8 -33 3011629765814285 e2e4e7e6h2h4d7d5e4e5c7c5g1f3 b8c6c2c3 8 0 2930545945261879 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5e1g1d7d6a2a4h7h6 c2c3e8g8h2h3c5a7 9 -13 2884755836323043 e2e4c7c5h2h3g7g6f1c4g8f6b1c3b8c6c4b3 b7b5d2d3c8a6g1f3 8 20 494903144131135 c2c4e7e5d2d4e5d4d1d4b8c6d4e3 f8e7b1c3 10 56 475009377369097 e2e4c7c5d1g4g8f6g4e2b8c6d2d3g7g6g1f3 f8g7g2g3 9 67 597945948994585 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5e4d5f6d5f1b5 d8d6g1f3 9 83 2489080365197914 d2d4d7d5c2c4e7e5d4e5g8e7b1c3d5d4c3b5e7f5 g1f3b8c6 10 109 705389630334425 c2c4e7e5a2a3g8f6b1c3d7d5c4d5f6d5 d1c2f8e7 9 -24 2830173510749124 c2c4c7c5b1c3g8f6g1f3e7e6e2e4b8c6d2d4 c5d4f3d4 10 -11 864483085164887 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6g2g3 h7h5d2d4h5h4c1e3 12 344 2029762059178844 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6d2d3 d7d6h2h3 9 -11 4373942368866946 d2d4g8f6h2h4d7d5c1f4 c7c5e2e3 8 26 1203045815800048 e2e4c7c6b2b3d7d5e4e5c8f5 g1f3e7e6 6 0 319643749889768 e2e4c7c6c2c3d7d5e4e5c8f5d2d4e7e6g1f3 h7h6f1e2 8 -24 3100261515215311 d2d4d7d5c2c4e7e6g1h3c7c5d4c5f8c5g2g3g8f6f1g2e8g8 c4d5e6d5 9 -17 2253397784950824 d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8b4c1d2a7a5f1g2d5c4 b1c3b8c6 8 1 3920652829151579 e2e4c7c6h2h3d7d5e4e5c8f5d2d4e7e6g1f3 b8d7c2c3c6c5c1e3 8 -13 2022936406006519 e2e4c7c5g1f3d7d6e1e2g8f6b1c3c8g4e2e1b8c6f1b5a7a6 b5c6b7c6 11 17 3587590808094143 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3e8g8e1g1d7d5e4d5c6d5 c1g5c7c6d1f3b4e7 9 10 42517875793658 e2e4c7c5f2f3e7e6f3f4d7d5d2d3b8c6g1f3 b7b6f1e2 6 25 4107408254951752 d2d4g8f6c2c4e7e6g2g3d7d5f1g2d5c4g1f3f8b4 b1c3b8c6 9 5 185170315093482 d2d4d7d5e2e4d5e4b1c3g8f6f2f3e4f3g1f3c8f5 f3e5b8c6 8 -22 3452260179026344 c2c4e7e5g1f3e5e4f3d4b8c6e2e3c6d4e3d4d7d5 d2d3g8f6 8 -3 2393417730243515 g1f3d7d5f3e5f7f6e5f3e7e5d2d4e5e4f3d2f6f5c2c4 c7c6b1c3f8e7e2e3 10 49 1631310780903015 g1f3d7d5b2b4g8f6c1b2e7e5f3e5f8b4g2g3b8d7 e5d3b4d6 8 -22 3040309168121409 e2e4c7c5g1f3d7d6f3g5g8f6b1c3b8c6f2f4e7e6f1e2 g7g6g5f3 7 20 185969082456915 d2d4g8f6h2h4d7d5c1f4c7c5 e2e3b8c6b1c3c5d4 10 -15 3812735555514706 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4c5b6b1d2e8g8 a2a4a7a5 11 -2 2098008182347145 g1f3d7d5b1a3c7c5c2c3g8f6d2d4 b8c6d4c5 7 26 1719720978574761 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6g1f3e6d5 c4d5f8g7 9 61 2092054027855748 e2e4c7c5g1f3d7d6a2a4g8f6b1c3a7a6h2h3e7e6 d2d4c5d4 10 25 1988437700659655 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3d7d5e4d5 f6d5e1g1 10 20 3415412047335775 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6b1c3b8c6g1f3 d5c4f1c4 9 -4 4259174257908868 c2c4e7e5b1c3g8f6g1f3b8c6e2e3f8b4d1c2 d7d5c4d5 9 27 2623327346147049 e2e4c7c5b2b4c5b4a2a3e7e6a3b4f8b4c2c3 b4e7d2d4d7d5 10 39 4275812245435637 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3d7d5e4d5f6d5e1g1e8g8d2d3 c8f5c3d5 9 31 3943674441330149 e2e4c7c5b1a3d7d6g2g3b8c6f1g2g7g6 c2c3f8g7 10 8 2550791222891514 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3f8e7e1g1g8f6c3b5d7d5e4d5 c6d4b5d4e5d4c2c4 12 466 1488721401965908 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6f1b5c7c6e4f6 d8f6b5e2f8c5e1g1 9 16 4320449265616810 e2e4c7c6f1e2d7d5e4e5c6c5 c2c3b8c6 9 29 1573383155352298 g1f3d7d5e2e4d5e4f3e5b8d7e5d7c8d7d2d3e4d3 f1d3g8f6b1c3 12 -92 1290213068657571 d2d4g8f6g1h3d7d5h3g5c7c5 e2e3b8c6 7 -64 1493029803065894 e2e4c7c5g1e2g8f6b1c3e7e5e2g3h7h5f1c4 h5h4g3f5 10 -4 93075807940845 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7c1b2e8g8 f3e5c6e5 6 -43 1605696499195538 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1a4b7b6 f1d1c8b7 6 29 3103721922586364 e2e4c7c5c2c4d7d6g1f3e7e5b1c3b8c6 h2h3g7g6 9 -4 2266499880224322 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5e1g1d7d6a2a4 e8g8h2h3 9 7 2391298921709572 g1f3d7d5g2g3g8f6f1g2g7g6c2c4d5c4d1a4f6d7 a4c4f8g7 8 21 546912678526698 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6f1d3 c8b7c2c4 7 14 1642714269653741 c2c4e7e5a2a4g8f6d2d3d7d5 c4d5f6d5 10 -71 930067232612302 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1g8f6c2c3f6e4b2b4c5e7 d2d4e4f6d4e5f6d5 12 -649 1831972777565359 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5c4d5c6d5g1f3f8g7b1c3c8f5 d1b3d8b6 7 35 4411979921213582 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4c3d5d7d6d2d4 c8g4c2c3e5d4f3d4 11 646 1460914304332430 d2d4g8f6c1e3e7e6g2g3 d7d5g1f3b7b6f1g2 10 25 112727406120836 d2d4d7d5g1h3c7c5e2e4d5e4d4d5c8h3g2h3f7f5 b1c3e7e5 8 -8 332495886112203 e2e4e7e6d1h5d7d5e4d5e6d5d2d4g8f6h5d1f8d6 g1f3e8g8f1e2f8e8 9 -55 3563591924955186 e2e4c7c5h2h3g7g6f1c4d7d6g1f3f8g7e1g1g8f6 f1e1e8g8c2c3d8c7 9 14 1762656303373024 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c3d5f6d5e4d5 c6d4f3d4 10 -13 3418994210770587 d2d4d7d5e1d2g8f6c2c3e7e5 d4e5f6g4 8 -71 644180638376797 e2e4e7e5d2d4e5d4g1f3f8b4b1d2b8c6f1b5g8f6 e4e5f6g4 9 14 315185924199102 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5g5f6 g7f6c3d5 8 -20 883808568239995 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5b4c5c2c3f6e4 d2d4e5d4 8 89 535595956789870 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6b1c3d7d6c3d5f6d5 c4d5h7h6c2c3e8g8 9 11 2328868340672839 d2d4d7d5c2c4e7e6b1a3g8f6e2e3c7c5g1f3b8c6a3c2a7a6 d4c5f8c5a2a3e8g8 11 -32 2087511382483343 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3d7d5e4d5f6d5 f3g5e8g8 11 -138 2224176155676251 d2d4d7d5f2f3e7e6b1c3c7c5e2e4 c5d4d1d4b8c6f1b5 10 77 2617343642223609 c2c4e7e5b1a3g8f6d2d3b8c6g1f3f8b4c1d2b4a3b2a3 e5e4d3e4 11 65 1710879401274996 d2d4d7d5c2c4e7e6c1g5d8g5b1c3c7c6g1f3 g5d8c4d5e6d5e2e4 13 574 4267569575827832 e2e4e7e5g2g4d7d5e4d5 d8d5d1f3d5f3g1f3 10 140 2879618447182059 e2e4c7c5g1f3d7d6f3e5d6e5d1h5d8c7b1c3b8c6f1b5g8f6 b5c6b7c6h5e2g7g6 14 -618 1901614628325669 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3f5e4d3e4g8f6 e4f3d8c7g2g3e7e6 11 50 2188087974602021 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5b6e7e6b1c3 f6d5c3d5 10 -29 1478254688430704 e2e4g8f6e4e5f6d5c2c4d5b6g1f3d7d6d2d4 d6e5f3e5 8 -67 4213820737961736 e2e4c7c6f1c4d7d5e4d5c6d5c4b3 c8f5g1f3e7e6b3a4 8 9 481810182399962 e2e4e7e5h2h3g8f6b1c3b8c6g1f3f8b4f1b5c6d4 b5c4d4f3d1f3c7c6 8 -3 1364222418716718 e2e4c7c6b2b3d7d5e4d5c6d5g1f3c8g4c2c4 e7e6f1e2 6 35 1400432422983178 g1f3d7d5g2g4c8g4f1g2e7e6d2d4b8c6c2c4d5c4 d1a4d8d7 8 -200 4499567309409360 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d2d4d7d6d1b3g8f6b3b5d8d7 b5e2b7b5d4d5c6b8 12 -614 3304563699080120 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7a2a4e7e5d2d3a7a5 c1e3b7b6 7 61 157283434611660 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4b1d2f6e4d4d5 c6e7e1g1 10 -23 618600271045122 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4d5c4 f1c4a7a6 10 -40 1154640808095858 d2d4d7d5c1g5b8c6g1f3f7f6 g5f4g7g5f4g3 10 -7 2362042706548185 d2d4g8f6e2e3e7e6g1f3 d7d5c2c4 8 -11 2685092601142624 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6e2f1f8e7f1g1 b5b4d2d4d7d6c2c3 13 638 4039695762464142 e2e4e7e5a2a4g8f6g1f3b8c6b1c3f8b4f1d3 d7d5e4d5f6d5d3e4 10 30 385715458239854 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6d1c2b8d7b2b3 f6e4f1e2 6 -26 3135467385442622 e2e4c7c5b1a3d7d6g2g3b8c6f1g2 g7g6c2c3 10 -5 3959137177991284 d2d4d7d5c2c4e7e6c1h6g8h6b1c3c7c6c4d5e6d5 e2e4f8b4e4d5e8g8 14 -684 1696388630279750 e2e4e7e6f1c4d7d5e4d5e6d5c4e2g8f6g1f3f8d6d2d4b8c6 b1c3h7h6 9 -17 1210331764325629 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3e7e6g1f3f8b4f1d3e8g8c4d5 f6d5e1g1b8c6c1d2 9 -19 703628299285901 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3g8f6 e2e3c8b7g1f3f8d6 8 -42 4218657330272429 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1a4 b7b6a4c4 9 -27 2436922413687863 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1a7a6g1h1c7c6f2f4 d7d5e4d5c6d5c4b3 13 639 1266960771634294 e2e4e7e5g1f3b8c6c2c4f8c5d2d3d7d6b1c3 g8e7f1e2 9 45 988291692840006 d2d4g8f6f2f4d7d5g1f3c7c5e2e3b8c6f1b5c5d4e3d4 c8g4h2h3g4f3d1f3 9 33 3343993620959876 e2e4c7c6g2g4d7d5d2d4d5e4b1c3e7e5c3e4e5d4 g4g5c8f5f1d3g8e7 7 -21 457584375099709 g1f3d7d5b2b4g8f6c1b2e7e5f3e5f8b4e2e3 e8g8c2c4b8d7a2a3 9 20 1678611187340238 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d2d4d7d6d1b3g8f6 b3b5f6d7d4d5 13 -648 3078910773472688 e2e4e7e6d1e2c7c5g1f3b8c6 b2b3d7d5 9 4 2409666743338141 e2e4c7c6g2g4d7d5d2d4d5e4b1c3e7e5 c3e4d8d4 8 -32 3262260189102714 e2e4e7e6d1f3c7c5f3e2g8e7g1f3b8c6g2g3 d7d5d2d3 8 27 2898529503316115 e2e4c7c5b1a3d7d6g2g3b8c6 f1g2e7e5 10 6 2577951865700616 e2e4e7e5h2h4g8f6b1c3f8c5g1f3d7d6d2d4e5d4f3d4 e8g8f1e2 7 16 2509821454052667 d2d4d7d5c2c4e7e6e2e4d5e4b1c3f7f5g2g4b8c6 c1e3g8f6h2h3f8d6 9 -75 2695474427816326 g1f3d7d5f3h4e7e5g2g3f8e7d2d4e7h4g3h4 b8c6d4e5d8h4d1d5 9 95 613769051294667 d2d4d7d6g1f3g8f6c2c4c8f5b1c3c7c6 f3h4f5d7 8 77 2441377284358996 d2d4d7d5c2c4e7e6b1d2c7c5d4c5 g8f6b2b4a7a5b4b5 11 18 1761686218008866 d2d4d7d5c2c4e7e6g1h3c7c5c4d5e6d5e2e3c5d4e3d4 c8h3g2h3 8 40 1096851056340906 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6e1g1f8e7f1e1 g8f6d2d4e8g8d4d5 13 575 3249168435987280 e2e4e7e6d2d4d7d5b1c3g8f6e4e5f6d7f2f4c7c5g1f3 b8c6f1b5 9 -35 2045554000444594 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6g4g5 b5b4c3b5g8e7d2d4 13 804 2429172812095586 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1a7a6 d2d4e5d4c3d4c5d4 11 -592 3219820752821601 e2e4e7e6a2a4d7d5e4e5c7c5c2c3b8c6d2d4g8e7 g1f3c5d4c3d4c8d7 10 0 3245013824705327 d2d4d7d5c1h6g8h6b1c3e7e6d1d2 f8e7e2e4e8g8g1f3 13 736 2214316811681797 e2e4c7c6a2a4d7d5b1c3d5d4c3e2e7e5g1f3g8f6f3e5 f6e4e2g3 9 12 1126634455289598 e2e4e7e5d2d3g8f6g1f3b8c6g2g3f8c5 f1g2e8g8c2c3d7d5 8 -6 3109128007646230 e2e4e7e6e1e2d7d5e4d5 e6d5e2e1d5d4f1b5 11 58 3230872942534276 e2e4c7c5a2a4b8c6f1b5g7g6g1f3 f8g7e1g1a7a6b5c6 10 -11 3995284994866883 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3c6d4f3e5 e8g8d2d3 10 83 981011049808044 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2c5a7b2b4h7h6 c4b3e8g8h2h3c6e7 10 11 2574498509759348 d2d4g8f6a2a3d7d5g1f3g7g6e2e3f8g7c2c4e8g8c4d5 f6d5f1e2 7 -13 2306087554274529 e2e4e7e6f2f3c7c5b1c3b8c6f3f4d7d5d2d3g8e7g1f3 b7b6h2h4 7 27 1034110209157948 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5d3f5a5f5e1g1b8d7 f1e1e7e6 10 38 1184233413566698 e2e4e7e6b2b4f8b4c2c3 b4e7g1f3c7c5d2d4 11 85 668257423872298 d2d4d7d5b1a3e7e6e2e3c7c5g1f3g8f6c2c4b8c6 f1e2c5d4 9 -27 188981417329725 b2b3d7d5c1b2c8g4g2g3b8c6d2d4e7e6 c2c3d8f6h2h3 9 1 2373317253619322 e2e4e7e5g1f3b8c6f3e5c6e5b1c3c7c6d2d4e5g6f1d3d7d5 h2h4d5e4 11 -340 3546432999493006 e2e4c7c5g1f3d7d6f3g5g8f6f1b5c8d7b5d7d8d7d2d3 h7h6g5f3 11 23 1714470228043575 d2d4g8f6c2c4e7e6g1f3d7d5b1c3b8d7d1c2f8e7 c1f4e8g8e2e3c7c5 8 30 4263069038092207 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d3e4g6b1c3 g8e7f1e1c5b6d3d4 13 683 2904085080048373 e2e4c7c6b2b3d7d5e4e5c8f5d2d4e7e6f1d3 f5d3d1d3c6c5c2c3 12 19 2749413454981384 g1f3d7d5e2e4d5e4f3g5c8f5 b1c3g8f6 8 -92 3779515992822639 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6d2d3b8c6e1g1g8f6c1e3 b7b6b1c3f8g7f2f4 13 665 2102857131584255 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5d3f5a5f5e1g1b8d7c3e2 e7e6c2c4 8 -45 4240182277663968 e2e4c7c6f1c4d7d5e4d5c6d5c4b3c8f5 g1f3e7e6 8 -17 1603399320811731 d2d4d7d5c1e3c7c5c2c4 d5c4d4c5 10 34 2071055525453643 e2e4c7c6g2g3d7d5d2d3e7e5 d1e2b8d7 9 -10 2412947773920153 d2d4d7d5c2c4e7e6c1g5d8g5b1c3c7c6g1f3g5e7 e2e4d5e4c3e4g8f6 12 -668 4474106145975713 c2c4e7e5e2e3g8f6b1c3f8b4g1e2e8g8e2g3 c7c6f1e2 8 5 4240996356911503 e2e4e7e5f1d3g8f6b1c3f8c5g1f3e8g8e1g1f8e8 a2a4d7d5 7 -28 3434233112819934 e2e4e7e6d2d4d7d5b1c3g8f6e4e5f6d7c3e2 c7c5c2c3 10 -56 3439573518138413 e2e4e7e6b1c3d7d5d2d4g8f6c1g5d5e4 c3e4f8e7g5f6g7f6 10 24 3057616242175132 e2e4e7e5g1f3b8c6f1a6b7a6b1c3g8e7d2d4d7d6 c1g5h7h6g5e3e5d4 12 -521 674729830611063 e2e4e7e5d1g4g8f6g4e2b8c6g1f3f8c5 d2d3e8g8 8 -102 174125042496320 e2e4e7e5f1a6b8a6b1c3 d7d6g1f3g8e7d2d4 13 610 2730704474696712 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5g6c3b5 e8d8d2d4a7a6d4d5 13 690 1497056949983435 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6b1c3 b5b4c3d5c6e7d5e7 13 610 279523116470757 c2c4e7e5d2d3g8f6g1f3b8c6 b1c3d7d5 9 -16 3062259757597495 e2e4c7c5d1f3b8c6c2c3g8f6f1b5e7e5 d2d3d7d5 8 -41 4312791736530532 g1f3d7d5g2g4c8g4f1g2b8d7c2c4d5c4 b1a3e7e5a3c4e5e4 10 -111 2842530161347445 d2d4d7d5b1c3g8f6c1f4c8f5g1f3c7c6f3h4e7e6e2e3 f5g4f2f3g4h5f1e2 10 4 2703228260463480 e2e4c7c5f1d3g7g6g1f3f8g7c2c3b8c6 d3c4e7e6c4b3g8e7 8 -16 1657802135231051 d2d4g8f6e2e4f6e4g1f3g7g6f1d3e4f6 c2c4f8g7 9 -58 1214222044722970 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4e4e5d7d5c4e2f6e4c3d4 c5b4b1d2 8 24 2309841975813413 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6a2a3c5d6e1g1 f7f6c2c4h7h5b1c3 12 692 1882033679438121 d2d4d7d5c1d2c7c5d4c5g8f6e2e3 e7e5b2b4 10 15 2836599041644745 d2d4d7d5c1e3c7c5c2c3g8f6 e3f4d8b6 6 -34 2838129956368492 d2d4g8f6c1h6g7h6b1c3d7d5d1d2 f8g7e2e3e8g8f1d3 13 697 3843410734442216 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1g8e7f3e5e7g6f2f4 g6e5f4e5d7d6d2d3 14 614 3212318961202285 c2c4e7e5d1b3g8f6b1c3b8c6e2e3f8c5 a2a3e8g8b3c2d7d5 9 -25 2760201851250560 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3h7h6b1c3d7d6 h2h3a7a6e1g1c5a7 9 5 2342864633613692 g1h3e7e5d2d4e5d4d1d4b8c6d4d1d7d5 h3f4g8f6 9 -33 574092394030025 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6c2c3 c5b6a2a4e8g8b2b4 8 48 750203609792595 e2e4e7e5g1e2g8f6b1c3d7d5e4d5f6d5 c3d5d8d5 8 -20 1410073304843118 e2e4e7e5f1a6b8a6g1f3d7d6c2c3g8f6 d2d4f6d7h2h3f8e7 13 -707 1773343896864021 e2e4c7c6g1f3d7d5e4e5c8g4h2h3g4f3d1f3e7e6 c2c3d8b6d2d4c6c5 9 10 4331801916573220 e2e4c7c5g1f3d7d6a2a4g8f6b1c3a7a6 d2d4c5d4f3d4g7g6 9 29 30645293892299 c2c4e7e5d2d3g8f6g1f3b8c6a2a3 d7d5c4d5 10 14 3547371990720506 d2d4g8f6c2c4e7e6g1f3d7d5b1c3b8d7 c1f4d5c4 7 31 2564787985909681 e2e4c7c6g2g3d7d5e4e5c6c5c2c3 c8f5h2h4 10 5 882604775925358 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g8f6 c4b5c8d7b5d7f6d7 12 -699 3248716401117003 e2e4c7c6a2a4d7d5e4e5c6c5f1b5c8d7 d2d4c5d4 8 2 2114364445504028 e2e4e7e5f1a6b8a6g1f3d7d6c2c3g8f6d2d4c8d7 d4e5d6e5f3e5d8e7 13 -609 681130445986346 e2e4e7e5g1f3b8c6g2g4g8f6b1c3d7d5g4g5d5e4 f3g1f6d5 8 -251 3401669272929515 e2e4c7c5e4e5b8c6g1f3d8c7 d2d4c5d4 9 -3 2020584494694962 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6d1b3 c5c4b3c2g7g6e3e4 9 -21 857437626520761 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5d8d5b1c3f8b4f1g2 e5e4f3g5 6 25 1881360227211666 d2d4f7f5c1g5g7g6b1c3h7h6 g5d2f8g7e2e3d7d5 10 54 4181987097729900 d2d4g8f6f2f3d7d5b1c3c7c5 e2e4e7e6 9 -52 4330615585119720 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7h2h3a7a6f1d3b7b5 e1g1c8b7 10 75 3984299559218180 e2e4e7e6b1a3d7d5e4d5f8a3b2a3e6d5d2d4b8c6f1b5 c8f5g1e2a7a6b5c6 6 21 483554254309165 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6h2h3f8g7e2e4e8g8f1d3 f6h5c1g5d8b6d1d2 9 -83 990370408626203 e2e4e7e5g1e2g8f6b1c3d7d5d2d4f6e4d4e5e4c3e2c3 f8b4f1b5c7c6b5d3 9 20 4191439402262747 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3g7g6c1f4f8g7 d1d2e8g8 9 71 3581354190317331 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6c4d5e7d5e2e4d5c3d1d8e8d8 b2c3b8c6 9 118 2783766832070887 e2e4c7c5b1c3b8c6g1e2g8f6 d2d4c5d4e2d4g7g6 12 43 1348867066202824 e2e4c7c6e1e2d7d5e4d5c8g4f2f3g4f5e2e1c6d5 d2d4b8c6 8 -90 3268417897084500 c2c4e7e5b2b4f8b4g1f3d7d6g2g3c7c5 f1g2b8c6c1b2g8e7 10 -133 1415369252056770 e2e4e7e5f2f3g8f6d2d4e5d4d1d4 b8c6d4f2d7d5b1c3 11 72 3557680616393109 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5 f6d5c3e4 7 -92 3624481382952231 d2d4f7f5c1g5g7g6b1c3f8g7d1d2b8c6e1c1h7h6 g5e3c6a5 9 23 3310515503172856 d2d4d7d5c2c4e7e6a2a4c7c5e2e3g8f6g1f3f8e7 f1e2e8g8e1g1b7b6 9 -14 3293405468120041 g1f3d7d5e2e4d5e4f3g5c8f5g2g4f5g6b1c3 b8c6f1g2 6 52 4067248938968678 g1f3d7d5a2a3c7c5c2c3c8f5d2d4e7e6 c1f4d8b6 8 -32 4132765391968196 e2e4e7e6e4e5c7c5g1f3g8e7c2c3 b8c6b1a3 9 12 3139249744364748 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2e8g8e1g1e5e4f3g5 b4c3b2c3f8e8d1c2 11 -42 1815102963604045 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6d2d4 c8g4a4a5 9 14 1513601252916181 f2f3e7e5b1c3g8f6e2e4d7d5d2d4 e5d4d1d4 11 65 2765490814057308 c2c4e7e5b2b4f8b4g1f3 e5e4f3d4g8f6c1b2 12 120 609445875845219 e2e4c7c5d2d3b8c6g2g3g7g6f1g2d7d6g1e2f8g7a2a4e7e5 e1g1h7h5 7 3 596566272191655 e2e4c7c6g1e2d7d5e4d5c6d5d2d4b8c6b1d2g8f6c2c3 e7e5d4e5 9 5 2024445897587608 g1f3d7d5f3g5e7e5d2d3h7h6g5f3b8c6 e2e4d5e4 11 -85 2509741671481879 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3b8c6f2f3e7e5 d4c6b7c6 8 60 718243445571218 d2d4d7d5g2g4c8g4c2c3e7e6d1b3 b8d7c3c4 10 176 1450072988248418 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5d2d4e5d4e1g1d7d6 c2c3d4c3b1c3g8f6 13 -599 1568036034161927 c2c4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3 g7g6g2g3c6d4d1d4 9 -30 4441840416619626 e2e4c7c6f1d3d7d5g1f3c8g4 h2h3g4h5e4d5c6d5 9 0 1466489021009567 d2d4g8f6d1d2d7d5e2e3c7c5g1f3b8c6f1b5a7a6 b5c6b7c6 8 -33 2378009659466135 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6d2d4c5d4f3d4 a7a6c4b3 8 -17 2324749524454584 e2e4c7c5f2f3e7e6g1h3b8c6h3f2a7a6 g2g3h7h5f1g2h5h4 8 -35 3862167866161885 d2d4g8f6b1a3e7e6g1f3c7c5e2e3 c5d4e3d4f8a3b2a3 10 36 966666479652828 d2d4d7d5f2f3e7e6b1c3g8f6e2e4c7c5f1b5 c8d7b5d7b8d7g1e2 10 63 4167876704877022 e2e4c7c5g1f3d7d6b1c3e7e5f1c4h7h6h2h3 g8f6d2d3 9 -27 2911179832079368 d2d4d7d5c1e3c7c5c2c3g8f6b1d2b8c6 g1f3e7e6g2g3c5d4 10 -41 2181811129622899 d2d4d7d5c2c4e7e6h2h4c7c5e2e3b8c6g1f3g8f6b1c3 f8e7d4c5 9 29 1308406147312263 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4d6d2d4 g8f6e1g1 7 5 1752208796763342 g1f3d7d5a2a3c7c5c2c3c8f5 d2d4e7e6 11 -21 1034021494573562 e2e4e7e5g1f3b8c6f1c4g8f6f3g5d7d5e4d5c6a5c4b5c7c6d5c6b7c6b5d3f6d5 g5f3f8d6 9 -20 1613493446566481 e2e4c7c6d1e2c6c5f2f4b8c6g1f3g7g6e2f2d7d6 f1b5f8g7b5c6b7c6 9 23 209295856883195 e2e4c7c5d1e2b8c6d2d3g7g6g2g3f8g7f1g2g8f6g1f3 d7d5e4e5f6d7c1f4 9 25 1930733977009093 g1f3d7d5a2a4c7c5e2e3e7e6d2d4 g8f6f1e2 9 12 3001616094545604 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g8f6e1g1 f8e7f1e1e8g8d2d3 13 669 1715952185412008 d2d4d7d5b1d2g8f6g1f3e7e6e2e3b7b6f1d3c8b7e1g1 c7c5b2b3f8e7f1e1 6 -5 992770404458488 g1f3d7d5f3g5e7e5d2d3g8f6g5f3b8c6 g2g3f8c5f1g2e8g8 9 -105 2640171976111834 e2e4c7c6d1f3e7e5f3g3d7d6f1e2g8f6d2d3h7h5 h2h4b8a6 8 -10 2509143166800608 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5g1f3f8g7c4d5c6d5 e1g1c8f5b1c3b8c6 8 15 3648004659291284 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4d5c5b6 d2d4e5g6b1c3g8f6 12 -365 2821596734378104 e2e4e7e5f1b5c7c6b5e2d7d5e4d5 c6d5d2d4 10 26 740708862030382 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d4e4d4c4f7e8f7d1h5 g7g6h5f3f7g7c1e3 13 617 3475556128231118 d2d4d7d5c2c4d5c4e2e4e7e5g1f3f8b4b1c3e5d4f3d4 g8e7f1c4 8 -1 463582383533632 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g7g6f1g2f8g7a2a4b8c6f3d2 g8e7b1c3 8 9 3660398985066473 e2e4c7c5f2f4e7e6g1f3b8c6c2c4 g8e7d2d3 8 13 992159946003289 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8a2a4 c6a5b3a2 9 -23 4046540219818299 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7f1d3g8e7c3e2c6c5c2c3 f5d3d1d3 8 -34 2051435424138918 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6f1g2e7e5e1g1f8g7c2c3g8e7 b1a3e8g8 8 -24 232687370448213 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3f8b4c1d2g8f6 e2e3c8b7 8 -29 1947618162467568 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3 f8d6e2e3 8 41 1858114780315718 d2d4d7d5c2c4e7e6f2f3c7c5c4d5e6d5b1c3b8c6e2e3c5d4 e3d4f8d6 10 -60 2056552128668121 d2d4g8f6c2c4e7e6d1a4c7c5e2e3b8c6g1f3d7d5c4d5f6d5 d4c5f8c5 8 -17 2699386265945135 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7h2h3g8f6 d2d3e8g8 8 24 667709824415511 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d5e4d5 d8d5d1e2f8e7b1c3 13 476 3636197555709686 e2e4e7e5g2g4d7d5d2d3d5e4h2h3e4d3f1d3h7h5g4g5 b8c6b1c3g8e7d1e2 10 181 2593856832367252 d2d4g8f6c2c4e7e6b1c3f8b4a2a3b4c3b2c3d7d5c4d5e6d5c1g5 c8f5e2e3 9 -5 1107841730039481 e2e4c7c6b1a3d7d5e4e5c8f5d2d4e7e6g1f3c6c5 c2c3b8c6 7 14 3075874732099547 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4e8g8f1d3c7c6h2h3 f6e4h4e7 10 -21 4019700924167169 d2d4d7d5c2c4e7e6d1b3c7c5g1f3b8c6e2e3g8f6d4c5f8c5 f1e2e8g8 8 -42 946850816503036 e2e4d7d5e4d5g8f6d2d4f6d5g1f3g7g6c2c4d5b6h2h3 c7c5d4d5 8 -58 1080096685636454 d2d4g8f6g2g3d7d5g1f3c7c5d4c5e7e6f1g2f8c5 c2c4b8c6 9 -10 1365517276110939 e2e4e7e6g1e2d7d5e4d5e6d5g2g3 b8c6f1g2 6 11 3047441057897217 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5a2a4 c7c6a4b5 9 38 3980767898025821 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6g1f3b6b2a1b1b2c3 f1b5c8f5b1b3c3c2 9 -7 511527230011787 e2e4e7e5f2f3g8f6d2d4e5d4d1d4b8c6d4f2 d7d5b1c3f8b4c1d2 10 71 1033566437541701 e2e4e7e6f1e2d7d5e4d5e6d5g1f3g8f6e1g1 f8d6d2d4 9 -6 2272813191434220 e2e4c7c5g1f3d7d6f1d3g7g6e1g1g8f6 d3b5c8d7 6 6 3857690027622361 g1f3d7d5d2d3g8f6g2g3c7c5c2c4d5d4 f1g2b8c6 10 -22 3961324151352130 e2e4c7c6a2a3d7d5e4e5c6c5 b2b4e7e6 9 30 1927338913442905 d2d4d7d5b2b4e7e5d4e5f8b4c2c3 b4a5e2e3 11 57 1806937524909664 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6d2d4c8g4d4d5c6d4f3d4 g4d1e1d1c7c6d5c6 13 804 2797537073923366 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7a2a4d7d6d2d4 c5d4f3d4 10 -6 2188735504070283 d2d4g8f6c2c4c7c5d4d5b7b5g1f3a7a6e2e4f6e4f1d3 e4f6e1g1d7d6c4b5 10 -54 4041278858474870 d2d4d7d5g2g4c8g4c2c4e7e6f1g2b8c6c4d5e6d5 b1c3f8b4 8 -179 8488196162736 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6d3d4c5a7d4e5d6e5 d1d8c6d8f3e5f6e4 12 20 1301886395078422 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1b5 b8d7b1c3 9 -28 563492910680536 e2e4e7e5d1h5d7d6f1c4g7g6h5f3g8f6d2d3 f8g7g1e2 8 35 3672029800811191 b2b3e7e5c1b2b8c6c2c4g8f6b1c3d7d5 c4d5f6d5 8 -32 121899060721024 e2e4c7c5g1f3d7d6c2c3g8f6d1c2d8c7f1c4e7e6 d2d4a7a6 8 6 1501731559209083 e2e4e7e5f1a6b8a6g1f3d7d6c2c3g8f6d2d4c8d7e1g1f8e7 d1b3d7c6d4e5f6e4 13 -594 4108617755604761 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3g8f6g1f3b5b4c3d5f8c5 d2d4e5d4c1g5d7d6 10 -584 3325475232870212 d2d4d7d5c2c4e7e6f2f4c7c5e2e3g8f6g1f3b8c6a2a3c8d7 b1c3a8c8 9 -29 3071715822788105 g2g4d7d5h2h3h7h5g4g5e7e5d2d4e5d4d1d4 g8e7d4d2b8c6f1g2 11 165 522916481397097 d2d4d7d5c1h6g8h6b1c3e7e6d1d2f7f5f2f3 f8b4a2a3b4a5b2b4 12 761 3624747594103878 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5d8d5b1c3 f8b4f1g2 7 14 2366299665269186 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c1g5h7h6g5f6 d8f6c3d5 10 0 3309875898359663 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6d3d4c5a7d4e5d6e5d1d8c6d8 f3e5f6e4b1d2e4d6 12 23 2638558928005326 d2d4d7d5c2c4d5c4g1f3a7a6e2e3e7e6f1c4c7c5e1g1 g8f6c4e2b8c6d4c5 11 -31 4287425331910915 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g7g6f1g2f8g7a2a4b8c6 c2c3h7h6 6 -10 1320955404732151 d2d4d7d5c2c4e7e6a2a4c7c5e2e3g8f6g1f3f8e7c4d5e6d5d4c5 e7c5f1b5b8c6 9 31 3094653622752077 d2d4g8f6c2c4e7e6c1h6g7h6b1c3f8g7e2e4d7d6g1f3 e8g8f1d3b8c6e4e5 13 685 4016654943646657 e2e4e7e5g1f3b8c6b2b4f8b4c2c3b4a5f1b5g8f6e1g1e8g8 d2d3f8e8 8 -167 1380076950560507 e2e4c7c5g2g4d7d5h2h3h7h5g4g5e7e6d2d3g8e7 f1g2e7g6g1e2b8c6 9 -79 1857694443668974 c2c4e7e5h2h3g8f6d2d3d7d5c4d5f6d5 g1f3b8c6 9 -34 222847770680111 d2d4g8f6c2c4e7e6c1h6g7h6b1c3c7c5e2e4c5d4d1d4d7d6e1c1e6e5 d4d2a7a6c4c5c8e6 13 -533 2461562110507663 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5b1c3c7c6f1e2g8f6 g1f3c8b7 7 -71 2624973502639657 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3d5d7d6e2c4g8f6d2d4 f6d5e4d5c6e7e1g1 14 620 3725752581811483 g1f3d7d5c2c4d5d4b2b4g8f6g2g3c7c5c1b2 c5b4a2a3 7 24 4095062550987555 e2e4c7c6b1c3d7d5d2d4d5e4c3e4g8f6e4g3c8g4 g1e2g7g6 7 5 707880960049818 e2e4c7c6g2g3d7d5d2d3e7e5g1f3f8d6 f1g2g8f6 8 -7 4203390893800748 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6h2h3f8g7a2a4e8g8d2d3c6b4 b1a3d6d5e4d5b4d5 10 -34 3822459443496964 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6g4g5b5b4c3d5c6d4 f3d4e5d4d1f3g8e7 14 -688 383496383886138 e2e4c7c6f1d3d7d5b1c3 g7g6g1f3 8 -9 279587251626699 e2e4c7c6b1a3d7d5e4e5c8f5 c2c3e7e6 8 -1 1604702438655744 h2h3e7e5e2e4g8f6g1f3f6e4 d1e2d7d5b1c3c8f5 10 -23 2118061447558231 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5c4d5e6d5 a2a3b4e7g1e2e7d6 8 16 1719698548192739 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5c1e3 c5e3f2e3 9 21 1250639497494087 d2d4d7d5c1d2c7c5e2e3e7e6c2c4d5c4g1f3g8f6f1c4c5d4 f3d4f8c5 9 5 2924092006898152 e2e4c7c6f1a6b8a6g1f3d7d6 b1c3g7g6d2d4g8f6 13 -678 3975928888243810 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7g2g3g8f6g1f3a7a6a4c4b7b5 c4c2c8b7f1g2a8c8 11 -25 563190972077882 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3d7d5e4d5f6d5e1g1 d5f4d2d3f4e2d1e2 10 38 282804818844358 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5f3e5 a5c4d3c4 8 78 3441161583832941 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g8f6e1g1f8e7 d2d3d7d6c1g5h7h6 13 -656 3682990791298961 e2e4c7c5g1f3d7d6f1b5b8d7d2d4c5d4 c2c3a7a6 7 35 2425615362350694 d2d4f7f5g2g3g8f6f1g2d7d5g1h3e7e6c2c4f8d6c4d5e6d5c1f4 c7c6e1g1 8 -36 2665848109593445 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5b1c3b5b4 c3d5c6e7d5e7g8e7 13 -723 3699488688832441 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6e2e4g7g6h2h3f8g7 g1f3e8g8 9 77 3019794801624693 e2e4e7e5g1f3b8c6c2c3d7d5d1a4d5e4f3e5d8d5e5c6c8d7f1c4 d5c6a4c6d7c6e1g1 11 33 3848398430195029 d2d4g8f6f2f4d7d5g1f3c8f5c2c4e7e6 e2e3c7c5 9 -54 784681294885307 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6g1f3 c8g4h2h3 10 22 3362381455506691 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5b1c3g8f6e1g1f5e4c3e4d7d5 e4f6d8f6c2c4d5c4 12 -81 1419502842969927 d2d4g8f6g2g4f6g4e2e4d7d5 f1e2g4f6 8 -68 1928326594030737 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7e1g1 d7d6d2d4g8f6d4e5 13 566 28483840559531 g1f3d7d5g2g3g7g6d2d4f8g7f1g2g8f6e1g1e8g8 c2c3c7c6 8 11 1165509457409869 e2e4c7c5g1f3d7d6c2c3g8f6d1c2d8c7f1c4e7e6e1g1d6d5 e4d5e6d5 9 23 399320493659399 e2e4e7e6d1e2c7c5g1f3b8c6g2g3 d7d6f1g2 8 -6 1467700469332628 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1 e1d1g8f6f1d3b8a6 12 18 3290324901631258 e2e4e7e6e4e5c7c5c2c3 d7d6g1f3 9 18 4310784072929813 e2e4c7c6f1b5c6b5g1f3e7e6e1g1 g8e7d2d4d7d5f1e1 13 593 2059653849802257 e2e4e7e6h2h3c7c5g1f3b8c6b1c3c6d4f1d3g8e7 f3d4c5d4 10 46 1023612871945047 e2e4e7e6g2g4d7d5d2d3b8c6b1c3d5d4c3e2e6e5 h2h3h7h5 9 -72 164133936183386 e2e4c7c5d1h5d7d6f1b5b8c6 d2d3g8f6 6 -20 1937434650890453 e2e4e7e6f1b5a7a6b5e2d7d5e4d5 e6d5g1f3f8d6d2d4 12 6 1786996344913146 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5c2c4e7e6b1c3g8e7g1f3b8d7 a2a3a7a6c4d5e7d5 10 36 2552434290143843 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5b1c3g8f6 e1g1f5e4 9 -88 161646367312807 d2d4d7d5a2a3c7c6e2e3c8f5c2c4e7e6d1b3d8b6b3b6a7b6 b1c3h7h5f1e2b8d7 11 -18 1401439579186922 e2e4c7c5g1f3d7d6h2h4c8g4d2d4c5d4d1d4 b8c6d4a4 10 -13 3820104510224446 g1f3d7d5f3d4e7e5d4b3g8f6d2d3c8e6e2e3a7a5 a2a4f8d6f1e2e8g8 11 -106 1904067678098502 g1f3d7d5g2g3g7g6d2d4g8f6c2c4c7c6b1c3f8g7 d1b3d5c4 10 10 1013280674323213 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g7g6f1g2f8g7a2a4 g8e7h2h4 9 10 3747330448975623 d2d4d7d5c2c4e7e6a2a4c7c5e2e3g8f6g1f3 b8c6b1c3 8 21 733775085710807 d2d4g8f6c2c4e7e6d1c2c7c5e2e3b8c6 g1f3d7d5 11 -16 484451541099136 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1a7a6d1e2b7b5 c4d3c8b7 10 3 4279659276681781 f2f4g8f6g1f3g7g6 c2c4c7c5 9 -9 3909357127512021 e2e4e7e6d1g4d7d5e4d5e6d5 g4d1f8d6 7 -68 960428115920232 d2d4g8f6c1e3e7e6g1f3f8e7e3f4 e8g8e2e3 7 14 1675530822253468 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7a2a4f8e7a4a5a7a6 f1c4e8g8 8 52 3610362864147865 e2e4c7c5g1f3d7d6c2c4e7e5d2d3b8c6b1c3g7g6g2g3f8g7f1g2 g8e7e1g1 7 6 2077182273988650 d2d4d7d5c1d2c7c5e2e3c5d4e3d4b8c6f1b5g8f6 g1f3e7e6b1c3 7 -9 3665581570954789 e2e4c7c5g1f3g7g6c2c3d7d6d2d4g8f6f1d3 f8g7h2h3 7 -47 615722451889579 e2e4e7e5g1f3b8c6h2h3g8f6b1c3f8b4f1d3d7d5 e4d5f6d5 10 -34 154164588608722 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7d2d3e7e5 a2a4b7b6b1d2h7h6 9 63 2591584032460904 e2e4c7c5a2a4b8c6f1b5g8f6d2d3e7e5g1f3d7d6 b1c3f8e7e1g1e8g8 10 16 1271530011253282 d2d4d7d5c2c4e7e6f2f3c7c5c4d5c5d4e2e4f8c5g1e2 e6d5e2d4 9 90 361778023977478 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6c2c3h7h6 b2b4c5b6 8 -23 4407078858054800 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6f1e2e7e5d4e5d6e5d1d8e8d8 c1e3b8c6 9 53 2053654431294772 e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4f1e1e4d6f3e5f8e7b5f1c6e5 e1e5e8g8 10 41 1450210995976808 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5c2c4e7e6b1c3 f8e7f1d3f5d3d1d3 8 -42 274591564081296 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2g8e7f3e5c6e5b2e5e7g6 e5b2c7c6d1e2d7d6 13 -572 2920253437236814 d2d4g8f6c2c3d7d5g1f3e7e6c1f4f8d6e2e3 e8g8f3e5d6e5d4e5 7 -16 2792581411976115 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6e2e4 c4c5f3f4d7d5f4e5 10 125 2025220421240393 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4e8g8f1d3c7c6 h2h3f8e8 6 32 2619068842824009 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6 f1d3f6e4 8 -2 64416284130596 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4d6d2d4g8f6 e1g1h7h6 8 8 3957185926512181 d2d4g8f6b2b3d7d5c1a3c8g4h2h3g4h5g1f3b8d7 e2e3c7c5 6 -9 1438250841545507 e2e4e7e6d1f3c7c5f3e2g8e7g1f3b8c6 d2d3d7d5c2c3e6e5 8 -22 1683652340391239 e2e4c7c5g1f3d7d6h2h4c8g4c2c3g8f6d1b3 d8c7b1a3a7a6d2d3 9 2 436933276778705 e2e4c7c5c2c3g8f6e4e5f6d5d2d4e7e6g1f3c5d4 c3d4b7b6 9 22 4342464460299001 d2d4g8f6c1d2c7c5d4c5e7e5d2e3f6g4d1d2b8c6b1c3 d8a5a2a3 9 15 3391362594954116 e2e4e7e5g1f3b8c6d1e2f8c5d2d3g8f6c1e3c5b6 b1d2d7d5 6 -38 4058411189735724 g1f3d7d5g2g3g7g6d2d4g8f6c2c4c7c6b1c3f8g7c4d5 c6d5f1g2f6e4f3e5 9 -21 2880349788748770 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6d2d4d7d6 a2a4a6a5d4e5d6e5 13 -628 3931972304487826 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6e4d5 f6d5e2e1 10 104 1144274024516313 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6f1d3f8e7c2c3 c8b7a4a5 9 20 2806088330650968 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6b1c3f8g7c1e3g8f6d4c6 d7c6d1d8 10 -49 2491336308946965 d2d4g8f6f2f3d7d5b1c3c7c5e2e4e7e6d4c5f8c5 e4e5f6d7 9 -70 4150951956487893 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8d6e1g1e8g8 c2c4c7c6b1c3e4c3 11 38 1911519572078139 d2d4g8f6e1d2c7c5e2e3d7d5d2e1b8c6 g1f3c8f5 7 -68 2589622572941915 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3d7d5e4d5f6d5 f3g5e8g8 8 -84 4218924279894612 g1f3d7d5b2b4g8f6c1b2e7e5f3e5 f8b4g2g3e8g8f1g2 10 16 3425403959807361 e2e4c7c5g1f3d7d6b1a3g8f6f1b5 c8d7d2d3e7e6e1g1 11 0 1342557448612721 d2d4g8f6b2b4d7d5e2e3c8f5 a2a3e7e6 6 -20 2013785301311642 c2c4e7e5d1c2g8f6b1c3b8c6e2e3d7d5c4d5 f6d5g1f3 9 33 1226599648306680 g1f3d7d5e2e3g8f6d2d4e7e6f1d3 c7c5e1g1 8 -4 440095774990288 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6e2e3c4e6 f1h3e6b6 10 -116 48377876097937 e2e4e7e6d1h5d7d5d2d3b8c6h5e2e6e5g1f3g8f6e4d5 f6d5g2g3c8g4f1g2 12 60 1733216816310270 d2d4d7d5d1d2g8f6g1f3c7c5e2e3b8c6 c2c4f6e4 7 -49 1176684276097816 e2e4c7c6b2b3d7d5e4e5 c6c5g1f3 9 4 4439642228216354 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3d7d6d2d3e8g8h2h3c8e6 c1g5h7h6 9 -24 3397839433915963 e2e4c7c5g1f3d7d6f1a6b8a6c2c3g7g6e1g1f8g7d2d4c8d7 f1e1c5d4c3d4g8h6 12 -609 3285216927258080 e2e4c7c5d1g4g8f6g4h4b8c6g1f3e7e5f1c4 f8e7e1g1 8 74 1543392375114910 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4c1b2d7d6d2d4c8g4d1d3g8e7 d3b5g4f3d4d5f3e4 13 -658 1813946450039162 e2e4c7c5e1e2g8f6b1c3b8c6e2e1e7e6f1b5 d7d5b5c6b7c6d2d3 10 64 2869097202083403 e2e4e7e6d1e2c7c5g1f3b8c6c2c3g8f6 g2g3e6e5f1g2f8e7 11 -3 1745603150406007 d2d4d7d5c2c4e7e6f2f4c7c5e2e3f8e7b1c3g8f6g1f3e8g8 c4d5e6d5 9 -58 850489344210250 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5f1d3 f5d3d1d3 10 -35 2605493088060139 d2d4d7d5c2c4d5c4e2e4e7e5g1f3f8b4b1c3 e5d4f3d4 6 -51 1221969698838282 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6d2d4c6d4f3d4 e5d4d1d4c7c6e1g1 14 583 2937659232481117 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3h7h6g5h4b8d7 a1c1c7c6 8 31 4152165486599172 e2e4c7c5g1f3d7d6f3d4c5d4c2c3d6d5d1a4c8d7a4d4d5e4d4e4 d7c6e4b4e7e6b4b3 13 585 2669461098175847 c2c4e7e5g2g4d7d5c4d5d8d5 g1f3c8g4 11 -85 3514380158206598 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6e1g1d8c7d2d4a7a6 b5c6b7c6a4a5e7e6 9 -19 2677068595166380 e2e4e7e6g1e2d7d5e4d5e6d5d2d4g8f6b1c3f8d6c1g5 c7c6d1d2 11 36 506590170704066 e2e4c7c5a2a3g7g6g1f3f8g7f1c4b8c6 e1g1e7e6 8 -14 798467050025409 d2d4g8f6c2c4e7e6c1f4f8b4b1d2c7c5 d4c5b4c5 7 -18 1269128873662205 c2c4e7e5h2h4g8f6d2d3c7c6g1f3f6g4e2e3 d7d5b1c3 7 31 1399783953375362 e2e4c7c5g1f3d7d6e1e2g8f6b1c3c8g4e2e1b8c6f1b5 e7e6h2h3 8 14 3740292914840242 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5d1a4c8d7a4b3 d5c4b3c4 9 -21 681347968079355 e2e4c7c6a2a4d7d5b1c3d5d4c3e2 e7e5g1f3 8 -10 1553920873181127 c2c4e7e5d2d3g8f6g1f3b8c6e2e3d7d5c4d5d8d5 b1c3d5d8f1e2f8e7 11 3 2115115799875847 d2d4d7d5e2e3e7e6c2c4g8f6g1f3f8e7c4d5 e6d5f1d3 9 8 1566595042909828 d2d3g8f6e2e4e7e5g2g3 d7d5e4d5 9 50 3721495958901803 d2d4g8f6b2b4d7d5e2e3c8f5g1f3 e7e6a2a3 8 23 1846827406200118 d2d4d7d5a2a3c7c6e2e3c8f5c2c4e7e6d1b3 d8c7g1f3 6 6 817426257920295 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5f6d5e4d5c6d4 f3d4e5d4 8 16 2767982345236566 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4d5c5b6e1g1c7c6d5b3e5g6 a2a4d7d5 11 -427 3518253582179648 e2e4e7e5a2a4g8f6g1f3b8c6b1c3f8b4f1d3d7d5 e4d5f6d5 11 -13 3889349394924449 e2e4e7e5b1a3g8f6a3c4d7d6d2d3 c8e6g2g3 7 53 2794980400455902 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3g8f6 d2d3f8g7 9 41 2534534956880611 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d5 e4d5d8d5e1g1b5b4 14 -479 3714562115443199 b2b3d7d5c1b2c8g4g2g3b8c6d2d4e7e6f1g2h7h5 h2h4g7g5 8 -8 3514626557920456 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5a6e7e6 d5e6f7e6 11 31 3907651402651226 e2e4c7c5g1f3b8c6d2d4c5d4f3d4e7e6c1f4d7d6 d4b5e6e5 6 32 2932552467011795 d2d4g8f6b2b3d7d5c1a3c8g4h2h3 g4h5c2c3 10 15 872709905610389 g1f3d7d5h2h4c7c5c2c3 e7e6d2d4f8d6d4c5 9 29 4198799895282087 e2e4c7c5e1e2g8f6b1c3b8c6e2e1 e7e6f1b5d7d5e4e5 9 58 2144991271083154 d2d4d7d5c1h6g8h6b1c3e7e6d1d2f7f5 h2h4c7c6e1c1b7b5 12 -802 3351150291876883 c2c4c7c5b1c3g8f6g1f3e7e6e2e4b8c6d2d4c5d4 f3d4f8b4 10 20 3644093560094600 e2e4c7c5h2h3g7g6g1f3f8g7 c2c3d7d6 8 17 3200937365514655 c2c4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3d7d5c4d5 f6d5d4c6 10 -44 2485786104719138 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3d7d6d2d4f8e7 b3b5c8d7b5b7a8b8 13 -564 4090868988681946 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8e7g1f3e8g8e1g1 b8d7f1e1f8e8h2h3 11 -13 2186705678634625 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5d2d3f7f5e4d5d8d5 g2g3c8e6 8 -56 1130499148833591 d2d4d7d5c1f4g8f6e2e3c7c5g1f3b8c6f1b5c5d4e3d4c8g4e1g1 e7e6h2h3g4f3d1f3 9 -8 2689837053630284 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5d2d3f7f5e4d5 d8d5g2g3 11 52 4453196962567683 e2e4e7e6a2a4d7d5e4e5 c7c5c2c3 7 -12 2981791969664682 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5f8e7e1g1 d7d6d2d4g8f6d5f6 13 690 3289843989087336 g1f3d7d5b2b4g8f6a2a3c8f5e2e3 a7a5f3d4 7 28 570380214375822 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3f8e7f2f3c8e6d1d2 e8g8e1c1 8 -31 2981395742266487 d2d4d7d5c1d2c7c5d4c5 e7e6e2e4 9 16 2738183567484974 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d6h2h3f8e8d2d4 c6a5b3c2 7 -58 2607266440404775 e2e4e7e5h2h4g8f6b1c3f8c5g1f3d7d6c3a4 f6e4a4c5e4c5d2d4 11 74 2697729968538092 g2g3d7d5f1g2e7e5d2d4e5d4g1f3 f8b4c1d2 8 13 896603217877935 e2e4c7c6d1h5g8f6h5e2e7e5 g1f3d7d5 9 -20 2416926097540207 d2d4f7f5g2g3g8f6f1g2d7d5c2c4e7e6b1c3c7c6 c1f4d5c4 8 49 1956442950397600 d2d4g8f6c1h6g7h6d1d3d7d5d3g3 h8g8g3b3e7e6e2e3 13 774 185914282273976 e2e4e7e5f2f3g8f6d2d4e5d4d1d4b8c6 d4e3c6b4 6 -93 1927634136458768 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6c2c4d7d6 b1c3e8g8d1c2d8e8 9 63 3033679882190084 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5c2c4g8f6b1c3f5e4 c3e4d7d5 9 -122 3020614656411479 e2e4c7c5g1e2g8f6b1c3e7e5e2g3h7h5 f1c4h5h4 8 18 3224453925962212 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d3e4g6b1c3c5b6d3d4c6d4 c4d3f7f5f1e1d7d6 12 -629 405825874242216 e2e4e7e6f1d3d7d5b1c3d5e4d3e4 g8f6e4f3 9 20 3833167788456695 b1a3e7e5g2g3d7d5d2d3f8b4c1d2 b4a3b2a3g8f6g1f3 10 97 541755746636802 d2d4d7d5d1d3c7c5e2e3b8c6 g1f3c5c4d3d1g8f6 8 -41 4070249991370402 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8c4d5e6d5g1f3f8d6d1b3c7c6 a1d1g8e7e2e4e8g8 13 -663 1428537631430055 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6h2h3 d6d5e4d5f6d5b1c3 9 58 613486118242677 e2e4c7c5h2h3g7g6g1f3f8g7c2c3g8f6e4e5f6d5 d2d4d7d6 7 14 3944625521066713 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3a7a5c1g5 h7h6g5f6 9 3 4025862661545377 e2e4e7e5g1f3b8c6c2c3d7d5d1a4d5e4f3e5d8d5e5c6 b7c6f1c4d5d7d2d3 11 -74 4121303342022278 e2e4c7c5d2d4c5d4g1f3e7e5c2c3b8c6 c3d4e5d4f3d4d7d5 11 32 2985873983883075 e2e4e7e6e4e5c7c5c2c3d7d6g1f3b8c6d2d4 c5d4f1b5d6e5f3e5 12 20 1330060103682323 e2e4e7e5g1e2g8f6b1c3d7d5e4d5f6d5c3d5d8d5e2c3 d5d4d1f3 9 30 2340219850012262 e2e4c7c6e1e2d7d5e4d5c8g4f2f3g4f5d2d4c6d5 e2e1b8c6 7 -88 416392316234522 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6d3d4c5a7 d4e5d6e5d1d8c6d8 10 18 292264980458793 d2d4f7f5g2g3g8f6f1g2d7d5c2c4e7e6b1c3c7c6g1f3 f8d6d1c2 10 -51 336900993426249 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5b1c3c7c6f1e2g8f6g1f3 c8b7e1g1b8d7f3e5 9 46 2937285637232013 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3c6d4 f3d4c5d4 8 5 3064758608675182 e2e4e7e5g1h3d7d5d2d3g8f6b1d2b8c6c2c3 f8e7h3g5a7a5f1e2 10 93 2305325588948670 d2d4d7d5a2a4c8f5c2c3c7c6 g1f3e7e6 7 1 2536741204239645 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3 d1f3d7d6b1c3f8e7 14 -526 2997622190412906 c2c4e7e5a2a4g8f6g1f3e5e4f3d4b8c6d4c6 d7c6e2e3 9 83 1970492700571775 e2e4e7e5g1f3b8c6c2c4f8c5d2d3d7d6 f1e2c8g4 9 -26 3206763048439983 f2f3e7e5e2e3d7d5d2d4b8c6 b1c3g8f6f1b5f8d6 9 -56 2490929470834574 e2e4c7c5g1e2g8f6b1c3e7e5 e2g3d7d5e4d5f6d5 8 20 2549153326687288 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6d2d3d7d6e1g1h7h6b1c3c6d4 f3d4c5d4 9 11 2707821340678341 d2d4d7d5b1d2g8f6g1f3e7e6e2e3f8e7 f1e2c7c5c2c4e8g8 6 4 4118943976273256 d2d4d7d5h2h3c7c5e2e3g8f6g1f3e7e6c2c4b8c6 b1c3a7a6 9 -4 1940280301585242 d2d4g8f6g2g3d7d5g1f3c7c5f1g2 c5d4e1g1 8 23 3880099703578018 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7d2d3 b8c6e1g1 9 -26 159927479523822 g1f3g8f6g2g3g7g6f1g2d7d5c2c4d5d4e2e3 b8c6e1g1 9 2 104999831927041 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3f8g7a2a4e7e5d2d3a7a5b1d2 f7f6d2c4 9 -47 1587280592753600 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5b1c3g8f6e1g1f5e4c3e4d7d5e4f6 d8f6c2c4 11 105 758238965172299 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6e1g1g8e7c2c3 d7d5e4d5d8d5d2d4 12 560 295916786093005 e2e4e7e5d2d3g8f6g1f3b8c6b1d2d7d5f1e2f8e7e1g1 e8g8c2c3h7h6b2b4 7 12 2900104741901318 e2e4c7c5g1f3d7d6f1a6b8a6c2c3c8d7e1g1g8f6d2d4 f6e4f1e1e4f6d4c5 13 621 2173577795173641 e2e4c7c5g2g3g7g6d2d4c5d4d1d4g8f6 f1g2d7d6 8 -5 473096405304594 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5f6d5c3e4 d8c7d1h5 8 -37 3481628211000030 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4c8g4f1e2f6d7h2h4 b8c6f4e3 7 -14 2210421158648794 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5d2d4e5d4e1g1 f8e7g5f7e8f7b1c3 13 703 1640676989776098 d2d4d7d5c2c3e7e6c1f4f8d6 e2e3d6f4 8 13 1831494484252276 e2e4c7c5d1g4g8f6g4h4b8c6g1f3 e7e5f1c4 10 86 3019150361463078 e2e4c7c5b1c3b8c6g1f3e7e5f1c4d7d6 d2d3f8e7h2h3g8f6 10 30 2714278435508867 e2e4c7c6f1a6b8a6g1f3d7d6c2c3g8f6 d1c2c8g4d2d4g4f3 13 -765 1488183473077729 d2d4d7d5f2f3e7e6b1c3g8f6e2e4c7c5f1b5c8d7 b5d7d8d7 10 -62 3661075727819073 e2e4e7e5g1f3b8c6f3d4e5d4f1c4d7d6 c2c3f8e7e1g1g8f6 12 -703 184822239472708 e2e4e7e5f1b5c7c6b5e2d7d5 e4d5c6d5d2d4e5e4 11 -26 3736303577561675 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5 g1f3c5d4 9 -23 3016850832795260 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5d7d6d2d4 f7f6c2c3c8g4c3b4 12 638 3152272325419947 f2f4g8f6g1f3g7g6c2c4c7c5 d2d3f8g7e2e4d7d6 11 -6 1453740105356425 g2g3d7d5f1g2e7e5d2d4e5d4g1f3g8f6 f3d4c7c5 8 -29 3087391179299172 e2e4e7e5c2c3g8f6g1f3 b8c6d2d4 9 9 2234588069022481 d2d4d7d5c2c4e7e6d1a4c8d7a4c2c7c5e2e3b8a6g1f3 a8c8a2a3c5d4e3d4 8 33 1870037796987126 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5e6d5d1d2h6g8 e2e4f8h6d2c2g8f6 12 -618 2438220427506652 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8c2c3d7d5e4d5f6d5b2b4 c5e7e1g1 8 22 529749925154585 e2e4c7c6h2h4d7d5e4e5d5d4g1f3c8g4 d2d3e7e6 7 2 3892149110110239 c2c4e7e5b1c3g8f6g1f3b8c6e2e3f8b4d1c2e8g8f1e2 f8e8e1g1e5e4f3e1 9 14 96610894187817 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1e1d1g8f6 f1d3b8d7 8 5 971414088732494 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5f3e5e7e6d2d4 f8e7e1g1 12 644 1808826253209213 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6h2h3f8g7a2a4e8g8 a4a5c8e6 7 -44 2487721977191694 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6b1c3d8c7h2h3f8b4f1d3 b7b5d1e2 8 29 2357735648710069 d2d4f7f5g2g3g8f6f1g2e7e6g1h3d7d5c2c4f8d6e1g1e8g8 d1b3b8c6 8 48 3672009250729389 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5e2e3f6h5f4g5c7c6f1e2 h7h6g5h4b8d7f3d2 9 -2 4086320232093216 d2d4g8f6c1f4e7e6e2e3c7c5 g1f3b8c6 8 12 3404247973866359 b2b3d7d5c1b2c8g4g1f3e7e6e2e3g8f6f1e2g4h5e1g1 f8d6c2c4 9 -7 2462674636238121 g1f3d7d5b2b3c8g4e2e3e7e5h2h3 g4h5c1b2 7 -8 3290649337999339 e2e4c7c5g1f3d7d6f1d3g7g6e1g1g8f6d3b5c8d7 b5d7d8d7f1e1b8c6 10 0 655318923610458 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6d2d4c5d4f3d4a7a6a2a4 f8e7c4b3 9 -16 684001414859184 g1f3d7d5d2d4g8f6c2c4e7e6b1c3f8b4c1g5 d5c4d1a4 7 -24 977099480428450 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3e7e5d4b3 c8e6c1e3 8 -20 3904649947246355 d2d4d7d5c2c4e7e6g2g3d5c4g1f3c7c5d1a4b8c6d4c5f8c5f1g2 d8a5a4a5 6 -5 2070811543374020 d2d4d7d5g1f3g8f6c2c4c7c6c4d5c6d5 b1c3b8c6 7 13 4004884709223563 d2d4g8f6g1f3g7g6c1f4f8g7b1d2f6h5f4e5f7f6e5g3 d7d6c2c3 7 -7 2258670294411851 e2e4c7c5g1f3d7d6b2b3g8f6b1c3g7g6d2d4c5d4f3d4f8g7 c1b2e8g8 8 -17 1963385457161315 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4 g8f6d4e5d6e5d1d8 13 499 815886411146747 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6f1b5c8d7 b5c4b7b5 9 21 2859325095045911 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6d2d4c5d4 f3d4a7a6 11 22 1225606461020827 e2e4e7e5d1f3g8f6f1c4b8c6g1e2c6b4 f3b3d7d5 8 10 2985346531393311 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6d2d4g8f6c1g5 c8b7d4e5d6e5d1e2 12 467 3446969940128440 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3f8b4 c1d2g8f6 8 -48 3641292635852601 d2d4d7d6g1f3g8f6c2c4e7e6 b1c3d6d5 9 52 1485457697983557 d2d4d7d5c2c4e7e6g2g4c7c5f1g2d5c4g1f3g8f6e1g1f6g4 b1a3c5d4 10 -36 1153759235984970 e2e4b8c6d2d4d7d5e4d5d8d5g1f3c8g4b1c3 g4f3c3d5 9 -70 4116224379579693 e2e4e7e5e1e2g8f6b1c3f8c5e2e1d7d5e4d5 e8g8f1c4 10 113 2273524251538617 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5f1e2d7d6h2h3d8b6 d1c1b8c6c2c3e8g8 8 -27 3879862840221077 d2d4f7f5g2g3e7e6f1g2g8f6g1f3f8b4c2c3b4e7 c3c4f6e4 9 59 4223512995186835 e2e4e7e5g1f3b8c6f1c4f8c5c4d5g8e7e1g1e8g8d2d3e7d5e4d5 c6e7f3e5 9 21 559173428805629 e2e4c7c5d1h5d7d6f1c4g7g6h5e2b8c6g1f3f8g7 c4b5c8d7a2a4g8f6 9 -35 534163494413966 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6d2d4c6d4f3d4e5d4d1d4g8e7 b1c3c7c6f2f4e7g6 14 -541 1125632000076254 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4d6 d2d4g8f6e1g1e8g8 10 1 670040178144938 b2b4e7e5a2a3d7d5c1b2b8d7e2e3a7a5 g1f3e5e4 8 -27 713213575001857 g1f3e7e6d2d4g8f6e2e3d7d5c2c4c7c5 b1c3b8c6 8 6 1547316234143108 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3d7d5e4d5f6d5b1d2 d5f4e1g1 6 12 750514346100613 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a5d3d4 c5b6h2h3 8 -23 3349138666180181 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6e2f1f8e7f1g1h7h6 d2d4d7d6b1c3e5d4 13 -710 1923887908039072 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4c1e3d8f6e3d4c5d4 f3d4e5d4c2c3d4c3 12 17 16265734945174 d2d4f7f5c1g5g7g6b1c3h7h6g5h4 d7d5e2e3 10 -61 3974717775896493 e2e4e7e6f2f4d7d5b1c3d5e4c3e4b7b6f1b5c8d7 b5d3b8c6g1f3f7f5 10 6 2301816290999304 e2e4e7e6f1d3d7d5b1c3d5e4d3e4g8f6d2d4f6e4 c3e4b7b6 9 -67 4408881222403940 e2e4e7e5g1f3b8c6f1c4f8c5e1e2g8f6d2d3e8g8e2e1f6g4 h1f1c6a5 8 -87 1629038853888579 e2e4e7e5g1f3b8c6h1g1f8c5b1c3g8f6f1c4e8g8 d2d3c6d4 8 -44 2066797693750229 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3e8g8 a3b1d7d5 8 -48 2951605493327735 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3d7d5e4d5f6d5 e1g1d5c3 9 -26 2177906906248 c2c4e7e5e2e3g8f6b1c3f8b4 g1e2e8g8 9 13 1791463438562984 e2e4c7c5d1g4g8f6g4e2b8c6d2d3 g7g6g1f3f8g7b1c3 8 67 1738371532126340 e2e4e7e5f1d3g8f6b1c3f8c5g1f3e8g8e1g1 f8e8f1e1c7c6d3f1 7 22 3611860334743583 e2e4c7c5h2h4b8c6g1f3g7g6 h4h5f8g7 6 20 1721315961366704 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6c1f4g8f6e2e3c8f5 f2f3f6h5 6 11 1851448423861580 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6b1c3f8d6c1g5 c7c6f1d3 8 -6 3816926901399538 d2d4g8f6g1f3d7d5c2c4e7e6b1c3a7a6c4c5 b7b6b2b4 7 -24 3767676385163563 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6e2e3 c4e6f1g2b8c6g1e2 10 129 788639941496485 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5f3e5e7e6 d2d4g7g6b1c3f7f6 12 -661 4302053170725797 e2e4c7c6d1h5g8f6h5e2e7e5d2d4e5d4e4e5 f6d5g1f3 10 54 3098616231697573 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6 e2e1e7e5f1c4b7b5 9 -30 1424637814460086 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5g8e7d2d4 c6d4c1g5d4f3d1f3 12 530 3289394774757899 c2c4e7e5d1b3g8f6b1c3b8c6e2e3g7g6f1e2f8g7 d2d3a8b8 9 -5 4228674762250161 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6a2a3a7a5b1c3h7h6 c1e3e8g8e1g1c6d4 8 16 4401408375396676 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d2d4d7d6 b1a3f8e7a3b5g8f6 13 -612 3546211246357186 e2e4e7e6g2g3d7d5e4e5c7c5c2c3b8c6d2d4 d8a5b1d2 8 0 2513289114590403 e2e4e7e5g2g4d7d5d2d3d5e4b1c3 f8b4c1d2 10 139 3425338414402877 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a6d3d4e5d4e1g1f6e4c3d4 c5a7b1c3 8 -46 358465295055779 e2e4e7e6g1e2d7d5e4d5e6d5g2g3g8f6f1g2 c7c6e1g1 11 8 4258525721249514 d2d4g8f6h2h4d7d5c1f4c7c5c2c3e7e6e2e3f8d6 f4d6d8d6 6 -12 536787593421714 d2d4g8f6c2c4e7e6c1h6g7h6b1c3d7d5g1f3f8g7 f3e5e8g8e2e3d5c4 12 -625 1736045140486860 e2e4c7c5a2a3g7g6g1f3f8g7f1c4 b8c6c4b3e7e6d2d3 10 19 2430755840864699 e2e4c7c6d1h5g8f6h5e2e7e5d2d4e5d4 e4e5f6d5 9 -47 4471006573881963 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5f6e7f6h2h4 c7c5g2g4 9 -5 2054413575692116 b2b3d7d5c1b2c8g4d2d4g8f6b1c3g4f5f2f3 e7e6g2g4 7 21 2144311170520566 d2d4d7d5d1d2g8f6g1f3c7c5e2e3b8c6f1b5f6e4d2e2 c8g4h2h3 8 34 3019589703652943 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6f1e2 g8f6g1f3 9 26 2317506086309479 d2d4d7d5c2c4e7e6e2e4d5e4b1c3b8c6c1e3g8f6g2g3f8e7 a2a3e8g8f1g2e6e5 8 -67 4228292637951384 e2e4c7c5a2a4b8c6f1b5g8f6d2d3e7e5g1f3 d7d6e1g1 9 -19 2329535950310009 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3e8g8d2d3d7d6c1g5h7h6g5f6 d8f6c3d5 10 35 4331178765209829 e2e4e7e6e1e2d7d5d2d3f8c5 d3d4c5b6e4e5c7c5 11 -50 3802471052191424 e2e4c7c6e4e5d7d6e5d6e7d6 d2d4d6d5f1d3f8d6 8 -3 3636052563376779 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5f1d3f5d3 d1d3e7e6g1f3c6c5 8 15 1632328816368036 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6 b2b3e7e6b5c6b7c6 6 -20 1964581392059475 d2d4g8f6h2h3d7d5e2e3 c7c5c2c4 9 7 1586754685030295 e2e4c7c5f1d3g7g6g1f3f8g7c2c3b8c6d3c2d7d5 e1g1d5e4 8 -8 1428467586456794 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6c2c3f8d6f1d3e8g8e1g1 f8e8c1g5 8 -3 596168164535477 g1f3d7d5f3g1e7e5c2c3f8d6d2d3g8f6e2e4h7h6 g1f3e8g8b1d2c7c5 10 -106 1317182112110742 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8a2a4d7d6g1e2a7a6 c3d5h7h5 9 -1 2452888560685497 e2e4c7c5a2a3g7g6g1f3f8g7f1c4b8c6e1g1d7d6h2h3 h7h6b1c3g6g5c3e2 9 5 3634036975297483 d2d4g8f6c1e3e7e6g2g3c7c5g1f3d7d5 d4c5f6g4 8 -21 214788843008752 d2d4g8f6e2e4f6e4f1d3e4f6c2c4g7g6g1f3 d7d6b1c3f8g7 9 80 1990490493883757 e2e4c7c6a2a3d7d5e4e5c6c5d2d4c5d4d1d4 b8c6f1b5e7e6g1f3 10 8 2833215327730913 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6f1c4c7c5e1g1e7e6c4b3b7b5 a2a4c8b7 11 16 2930590268832202 d2d4d7d5c2c4e7e6d1c2d5c4c2c4a7a6g1f3 b7b5c4c2c8b7e2e3 10 6 4119750869663603 c2c4e7e5e2e3g8f6b1c3f8b4g1e2e8g8e2g3f8e8 f1e2c7c6a2a3b4f8 10 0 2539209834620157 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3e8g8 e1g1f8e8 10 27 1587993197654625 e2e4e7e6e1e2d7d5d2d3f8c5e4d5 g8f6e2e1 9 92 2019397357348297 g1f3g8f6c2c4e7e6d2d4d7d5b1c3c7c5c4d5 f6d5e2e4 7 -42 4419160298633940 e2e4e7e5g1f3b8c6b1c3g8f6f1b5c6d4f3d4e5d4e4e5d4c3e5f6 d8f6d2c3f8c5e1g1 9 -19 1992615145209121 e2e4c7c6g2g4d7d5d2d4d5e4b1c3e7e5c3e4 e5d4d1e2 7 31 3241696798069410 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5c2c3g8f6d2d3 e7e6f1e2b8c6f3d2 11 313 1432724075003934 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c8d7e1g1 g8f6d4e5d6e5b5c3 12 474 2661239448731688 d2d4d7d5c1g5b8c6g1f3f7f6g5h4g7g5h4g3h7h5h2h4 g5g4f3g1 12 70 4224389194557975 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3c8f5f1d3f5d3 d1d3c7c6 9 61 2174301547736706 d2d4d7d5c2c4e7e6e2e4d5e4b1c3b8c6c1e3 g8f6a2a3 10 58 3326712066626508 e2e4c7c5g1f3d7d6f1a6b8a6c2c3g7g6e1g1f8g7d2d4c8d7f1e1 d7g4b1a3g4f3d1f3 12 619 1181780094895306 e2e4e7e5g2g4d7d5d2d3d5e4b1c3e4d3f1d3 b8c6d1e2g8f6h2h3 10 129 3351519924895753 d2d4g8f6f2f3d7d5b1c3c7c5e2e4 e7e6c1g5b8c6f1b5 11 46 4122716530303453 d2d4d7d5c2c4e7e6g2g3d5c4f1g2c7c5g1f3b8c6b1a3 c5d4a3c4g8f6e1g1 10 15 1651706279067143 e2e4c7c5g1f3d7d6h2h3g8f6b1c3a7a6d2d4c5d4f3d4 e7e6f1d3 9 -24 3821040076789536 e2e4e7e5b1a3g8f6a3c4d7d6 d2d3c8e6c1g5f8e7 9 -51 36322626824072 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3b8c6f2f3f8g7d1d2 c8d7e1c1e8g8g2g4 6 -78 1418974047557701 e2e4e7e5g1f3b8c6f1c4f8c5e1e2g8f6d2d3e8g8e2e1f6g4h1f1c6a5 c1g5g4f6 9 -74 1752558148384764 e2e4c7c5g1f3d7d6a2a3g8f6b1c3a7a6d2d4c5d4 d1d4b8c6 9 1 2948096598518785 e2e4e7e5g1f3b8c6f1d3g8f6e1g1f8c5 b1c3e8g8a2a3d7d5 10 -13 3735680426180180 e2e4e7e6a2a3d7d5e4d5e6d5d2d4g8f6f1d3c7c5 g1f3b8c6 9 -16 1990749787772060 d2d4g8f6c2c3d7d5g1f3e7e6c1f4f8d6e2e3d6f4e3f4e8g8 b1d2b7b6f1d3c7c5 9 12 3947368958573372 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6d2d4e7e6 b1d2f8d6 6 -19 771264366902590 e2e4e7e5d1f3g8f6f1c4b8c6g1e2c6a5 d2d3c7c6b1c3b7b5 9 -20 318791458249010 g2g3d7d5f1g2e7e5d2d4e5d4 g1f3g8f6 8 -31 50558737889483 d2d4g8f6c2c3d7d5g1f3e7e6g2g3 c7c5f1g2 10 8 2668154359814 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6c2c4c8b7 b1c3c5d4 11 -8 1064146790645880 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5b2b3c7c5g1f3c8b7 b3c4b5c4 9 4 3262599534231076 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5d2d4e5d4 c2c3h7h6g5f3g8e7 12 -719 4037679972987361 e2e4e7e5g1f3b8c6f1c4f8c5b2b4c5b4c2c3b4a5d2d4e5d4e1g1d4c3 d1b3d8f6 10 24 1530372278682128 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3 c6d4c3d5g8e7 12 723 2509836497353481 d2d4g8f6b1c3d7d5g1f3e7e6e2e3f8e7f1d3c7c5b2b3 b7b6c1b2c8b7d1e2 9 10 107371353090344 d2d4d7d5c2c4e7e6d1c2d5c4c2c4a7a6g1f3b7b5c4c2c8b7 c1g5g8f6 7 -26 687952607216936 e2e4e7e6d2d3d7d5b1d2f8e7g1f3c7c5g2g3b7b6f1g2 b8c6e1g1 7 -19 2197869617827483 d2d4d7d5c2c4e7e6a2a3d5c4e2e3a7a6f1c4c7c5g1f3g8f6 e1g1b7b5 6 17 2739571303027949 e2e4c7c6d2d3d7d5g1f3d5e4d3e4 d8d1e1d1 9 -11 1348095161675287 e2e4e7e5d2d3g8f6g1f3b8c6b1d2d7d5f1e2f8e7 e1g1a7a5 8 -26 3883330567742476 g1f3d7d5f3h4e7e5g2g3f8e7d2d4e7h4g3h4d8h4 d4e5b8c6 9 -93 1108000355319064 e2e4e7e6b2b4f8b4c2c3b4e7d2d4d7d5e4e5c7c5f1d3c8d7 g1e2c5c4 8 -76 209318018603494 d2d4d7d5e1d2g8f6c2c3e7e5d4e5f6g4d2e1f8c5e2e3 b8c6b1d2 9 69 2772342792951752 b2b3e7e5c1b2b8c6c2c4g8f6g1f3 e5e4f3e5 10 32 4083739717832269 g1f3d7d5e2e3g8f6d2d4e7e6f1e2f8d6b2b3c7c5e1g1 b7b6c2c4e8g8c4d5 7 -17 3369111208385269 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a6d3d4e5d4e1g1 d4c3e4e5 10 -31 69944998167240 e2e4e7e6a2a4d7d5e4e5c7c5c2c3b8c6 d2d4g8e7g1f3c5d4 9 1 3577634354683360 d2d4d7d5c2c4e7e6g2g4c7c5f1g2d5c4g1f3 b8c6b1a3 9 83 3841599236897694 d2d4g8f6c1d2c7c5e2e3c5d4e3d4 b8c6g1f3e7e6f1d3 10 0 1038290675828269 d2d4d7d5c2c4e7e6d1d3c7c5g1f3g8f6e2e3c5d4e3d4d5c4d3c4 a7a6a2a4 8 39 1308556310863731 d2d4g8f6c2c4e7e6c1h6g7h6b1c3c7c5e2e4c5d4d1d4d7d6 c4c5b8c6f1b5f8g7 14 -590 664559951534119 d2d4d7d5f2f3e7e6b1c3g8f6e2e4 c7c5c1e3 8 40 193417282644788 d2d4d7d5c2c4e7e6c1d2g8f6e2e3c7c5g1f3a7a6d4c5 f8c5d2c3e8g8 11 -2 2521757701020583 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6e1g1d7d6 a2a4a6a5d2d4g8e7 13 -636 1201219409368542 d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8b4c1d2a7a5f1g2d5c4e1g1 e8g8a2a3b4e7d1c2 7 -2 1665080226412564 d2d4d7d5c2c4e7e6d1b3c7c5g1f3c5d4c4d5e6d5 f3d4b8c6 9 -4 2195923134385797 g1f3d7d5g2g3g7g6d2d4g8f6 c2c4d5c4 9 14 4333415972050335 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4d1a4b7b6f1d1 c8b7b1c3 8 -39 2019713466204486 e2e4e7e6d2d4d7d5b1c3g8f6e4e5f6d7f2f4c7c5g1f3b8c6 c3e2b7b5 7 7 1548202171541686 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4c7c6f1d3e8g8d1c2 f8e8g1e2 9 -30 1197258345198553 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4g2g3h4d8f2f4 d7d6d2d3c7c6f1g2 13 666 1849613958806177 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6 b1c3d7d6c3d5f6d5 6 18 17917734337813 f2f4g8f6g1f3g7g6c2c4c7c5b1c3f8g7 e2e4d7d6 10 2 1068513752649924 e2e4e7e5d1f3g8f6f1c4c7c6b1c3b7b5c4b3 b5b4c3a4 8 34 1042980126663093 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3d7d6b2b4c5b6a2a4a6a5d2d4a5b4 a4a5c6a5c3b4a5c6 14 -548 1480300766034830 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3c5c4d3e2g8f6 b2b3c4b3 9 14 810006465058730 g1f3d7d5b2b3c8g4e2e3e7e5h2h3g4f3d1f3g7g6c1b2 f8g7b1c3 8 -24 3946920953232262 e2e4c7c5g1f3d7d6b1a3g8f6f1b5c8d7 d2d3e7e6 8 -7 2166491907810551 d2d4d7d5g1h3c7c5e2e4d5e4 d4d5c8h3 8 -63 3154631825430442 e2e4c7c5g1f3d7d6h1g1g8f6b1c3g7g6d2d4c5d4d1d4 b8c6d4e3 8 44 3591000108923172 e2e4e7e5g1f3b8c6f3g1g8f6d2d3d7d5b1d2 f8c5h2h3 8 99 3540595496589108 d2d4d7d5c2c4e7e6d1c2d5c4e2e3b7b5a2a4a7a6a4b5c8b7b1c3 a6b5a1a8 12 -6 2720922495744407 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6e1g1g8e7 b1c3e7g6d2d4c6d4 14 -522 3718010837679425 e2e4c7c5d1h5d7d6f1c4g7g6h5e2f8g7c2c3b8c6 g1f3g8f6 9 -31 238005479667260 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4b8d7 d1c2e7e5 8 35 3493572113661099 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6c1f4f8g7f3d2b8a6 e2e4f6h5 9 81 750989147242673 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1c4f6d5 b1c3e7e6 7 -2 4213301747396184 d2d4g8f6c2c4c7c5d4d5b7b5g1f3a7a6 b1d2d7d6 9 82 2542141379278542 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6f1d3b8d7b1c3f8d6e3e4 d5e4c3e4 9 -34 3479901801559131 d2d4d7d5c2c4e7e6e2e3g8f6g1f3f8e7b1c3e8g8c4d5e6d5f1d3 c8g4c3e2f6e4h2h3 11 5 4436124669995195 e2e4c7c5g1f3d7d6f3d4c5d4c2c3d6d5d1a4c8d7a4d4d5e4 d4e4d7c6e4c2g8f6 14 -577 3112713595999889 d2d4g8f6c2c4e7e6d1c2c7c5e2e3b8c6g1f3 c5d4e3d4 10 6 3788674014485203 d2d4g8f6c2c4e7e6c1h6g7h6b1c3d7d5g1f3f8g7e2e3e8g8 g2g4f6e4g4g5h6g5 12 -620 3101635483723610 e2e4e7e6d1h5d7d5d2d3c7c5h5e2b8c6g1f3g8f6g2g3 f8e7f1g2 8 28 1411460234704119 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4f8e7e1g1 b8c6d2d3 8 -16 1061469704189481 e2e4g8f6e4e5f6d5g1f3d7d6c2c4d5b6e5d6 e7d6d2d4 10 -56 1241085584214477 d2d4d7d5a2a4c8f5c1f4c7c5g1f3e7e6e2e3 a7a6f1e2 8 24 774445198987897 e2e4e7e6a2a3d7d5e4d5e6d5d2d4 g8f6b1c3f8d6c1g5 9 8 1844095385573848 e2e4e7e5b2b3g8f6b1c3f8c5c1b2e8g8g1f3 f8e8f1e2d7d5c3d5 8 86 2168656047665550 e2e4e7e5a2a4g8f6b1c3f8b4c3d5f6d5e4d5e8g8g1e2 c7c6c2c3 9 54 2601873048040408 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6h2h3 f8g7d2d3 9 35 2816779752015695 g1f3d7d5f3g5e7e5d2d3g8f6g5f3b8c6g2g3 c8e6f1g2 10 89 1763218811820881 e2e4c7c5d1f3b8c6c2c3g8f6f1b5e7e5g1e2 a7a6b5c6 9 52 337140073127034 d2d3g8f6e2e4e7e5g2g3b8c6 g1f3d7d5 12 -16 1962313897423493 e2e4e7e6f1c4d7d5e4d5e6d5c4b3g8f6 g1f3f8d6d1e2c8e6 10 -25 3206736588500130 c2c4e7e5e2e3g8f6b1c3f8b4g1e2 e8g8a2a3b4c3e2c3 11 -5 66419045266494 d2d4g8f6b1d2c7c5e2e3c5d4e3d4b8c6g1f3g7g6 f1d3f8g7 8 3 3384341312690031 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4f1b5c6d4 f3e5c7c6 8 -2 1581568271004269 d2d4g8f6c2c4e7e6e1d2f8b4d2c2d7d5a2a3b4e7b1c3c7c5 e2e3e8g8 10 -182 356834853269406 g1f3d7d5b2b3c8g4e2e3e7e5h2h3g4f3d1f3g7g6 c1b2f8g7 9 33 4330650775469019 e2e4e7e6d1h5d7d5d2d3b8c6h5e2 e6e5e4d5 7 46 324681007657995 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4b1d2f6e4 d4d5c6e7 8 30 1999770338753633 e2e4c7c5e4e5b8c6g1f3d8c7b1a3c6e5a3b5 c7b8d2d4 11 54 3589531784607011 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1a7a6g1h1 c5e7d2d4d7d6b1d2 13 620 2653834094806503 d2d4g8f6h2h3d7d5e2e3e7e6c2c4 c7c5g1f3b8c6b1c3 11 7 4369862503613517 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7a2a3 c7c5d4c5 8 -2 3943030605303688 d2d4d7d5e2e4d5e4b1c3g8f6f2f3e4f3g1f3g7g6f1c4 f8g7c1f4 9 54 1302492958638520 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4f8e7d2d3b8c6 c1g5e8g8 8 20 50738786234790 b1c3d7d5d2d4g8f6c1f4c7c6 d1d3d8a5g1f3e7e6 7 -5 4328715843068132 g1f3d7d5g2g3g8f6f1g2g7g6c2c4d5c4d1a4f6d7a4c4 f8g7e1g1e8g8d2d4 9 -21 1674662815791832 e2e4e7e5d2d3g8f6g1f3b8c6b1d2d7d5 h2h3h7h6 7 -39 3440080218995019 g1f3d7d5h2h4c7c5e2e3b8c6d2d4 c8g4c2c4 9 52 4015447726230645 d2d4g8f6g1f3g7g6c2c4f8g7b1c3e8g8e2e4 d7d6h2h3 10 -54 715715112462995 d2d4g8f6c2c4e7e6c1h6g7h6b1c3f8g7e2e4d7d6 f2f4b8c6g1f3e8g8 13 -572 3243835350858364 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7g2g3g8f6 f1g2f8e7a4c4d7b6 10 -35 2635013297893565 d2d4f7f5g2g3g8f6f1g2d7d5c2c4e7e6b1c3 f8e7g1f3e8g8e1g1 8 -48 3291821700729541 e2e4c7c5g2g3g7g6f1g2b8c6g1f3f8g7e1g1 d7d6c2c3 8 4 1160913556483709 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6 c2c4c5d4e3d4f8b4 11 -13 2194636403131622 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5 e4d5f6d5 13 -17 3633690377127648 d2d4g8f6c2c4e7e6d1c2c7c5e2e3b8c6g1f3c5d4 e3d4d7d5 8 -13 3977499627168222 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3d6d5e1g1b8c6c2c4c8g4b1c3 e4f6c4d5f6d5d3e4 9 -54 4357109155658855 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4f8b4c1d2 b8c6g1f3b4d2d1d2 8 13 3147089269390963 e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3c8d7f1e2g8e7d4c5e7g6b2b4c6e5 f3e5g6e5a2a4f8e7 9 16 347741772431183 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6c2c4d7d6b1c3 e8g8a1b1 9 -65 669283383993898 d2d4d7d5c2c3e7e6c1f4f8d6f4d6c7d6b1d2 g8f6e2e3a7a6g1e2 9 10 3458365235726799 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5e6d5d1d2h6g8e1c1 f8h6e2e3e8f8g1f3 13 676 4502454731846645 d2d4d7d5c2c4d5c4g1f3g8f6e2e3a7a6f1c4 e7e6c4d3c7c5e1g1 9 -22 3744553432948227 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5c2c3 b7b6b1d2 10 -3 549589227446951 d2d4g8f6c2c4e7e6c1f4f8b4b1d2c7c5a2a3 b4d2d1d2c5d4g1f3 11 -18 2560893474443886 g1f3d7d5f3h4e7e5g2g3g7g5 h4g2b8c6 8 -69 681415393775015 d2d4g8f6c2c4e7e6c1h6g7h6b1c3d7d5g1f3f8g7e2e3 b8d7a1c1 13 617 4493320954170781 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d6h2h3f8e8 d2d4c6a5b3c2c7c5 10 70 1073526431033452 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3e7e6g1f3f8d6 e1g1h7h6f3e5b8c6 7 33 2094161554152417 e2e4c7c5b1a3d7d6c2c3g8f6 g2g3b8c6f1g2e7e5 9 1 2847416181354753 e2e4c7c5g2g4d7d5d2d3d5e4h2h3e4d3d1d3 d8d3f1d3b8c6b1c3 10 128 1330827105680172 f2f3e7e5b1c3g8f6e2e4d7d5 d2d4e5d4d1d4d5e4 10 -56 503756406801051 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6 c2c4c7c6b1c3e8g8 10 80 1199154259269311 e2e4e7e6h2h3c7c5g1f3a7a6c2c4 d8c7d2d4 6 -16 441537572373888 e2e4e7e6g2g3d7d5e4e5c7c5g1f3b8c6f1g2 g7g5h2h3 6 22 1354801610877172 d2d4d7d5g1f3g8f6c2c4c7c6c4d5c6d5c1f4 d8b6d1c2 9 -8 660467125099957 e2e4e7e6c2c3d7d5e4e5d5d4g1f3b8c6f1d3g8e7 e1g1e7g6 8 7 121660652688131 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5g8f6d2d4d7d6d4e5 d6e5d1d8e8d8f3g5 14 526 2205777038769976 d2d4d7d5b1a3e7e6e2e3c7c5 c2c3b8c6 7 -37 4340698629772214 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1g8e7f3e5 e7g6e5f3d4f3d1f3 14 526 1138786074886259 d2d4g8f6c2c4g7g6b1c3d7d5g1f3f8g7c1g5f6e4c4d5e4g5f3g5 e7e5g5f3 9 -18 3468183748539168 e2e4e7e5g1f3b8c6d2d3g8f6f1e2d7d5e4d5f6d5e1g1f8e7 h2h3c8e6 8 -25 812880254700186 d2d4d7d5c1e3c7c5c2c3g8f6b1d2b8c6g1f3c8f5 h2h3h7h5 7 -28 2196104996076326 e2e4e7e5d2d3g8f6g1f3b8c6b1d2 d7d5c2c3 10 33 4252335844968389 d2d4d7d5c2c4e7e6g1h3c7c5d4c5d5d4e2e3f8c5e3d4c5d4f1d3g8f6 h3g5b8c6 8 -47 2414822332088355 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3d7d6d2d4 e5d4c3b5f8e7b2b4 12 550 4212255304315226 d2d4d7d5c2c4e7e6d1b3c7c5g1f3b8c6e2e3g8f6d4c5 f8c5f1e2 11 25 3454412163557567 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3a7a5b1c3d7d6a2a4c8g4 c3b5g4h5 8 1 3772988785929597 d2d4d7d5c2c4e7e6b1d2c7c5e2e3c5d4e3d4g8f6c4d5f6d5g1f3 b8c6a2a3f8e7f1d3 8 21 1018257490461769 g1f3d7d5f3e5f7f6e5f3e7e5d2d4 e5e4f3d2c7c6c2c4 11 49 2581409452606255 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2g8e7f3e5c6e5 b2e5e7g6e5b2c7c6 14 -574 1287038817734669 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7c2c4e4f6b1c3 e8g8c4d5 8 -30 44461672836810 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8a5 c1d2h8g8 9 101 142677489058988 e2e4e7e6d1h5d7d5d2d3c7c5h5e2b8c6 g1f3f8e7c2c3g8f6 9 -41 2706308222654201 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6d2d3e8g8 b1c3d7d6c1g5c8g4 10 -51 2879474797942076 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4e2e5g6d2d4c5b6e1g1c7c6c2c4 d7d5c4d5 10 380 1127371370933208 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6h2h3e8g8b1c3c6a5c4b3 a5b3a2b3 7 60 4410180108951720 d2d4d7d5c1h6g8h6d1d2h6g4b1c3g4f6e1c1 b8d7g1f3d7b6e2e4 12 697 517870896153180 d2d4d7d5a2a3c7c6b1c3g8f6 g1f3b8d7 7 6 4466105175227128 e2e4e7e6d1e2c7c5g1f3b8c6g2g3f8e7 f1g2d7d5d2d3g8f6 10 0 4293388082458268 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3b8c6g1f3 c8g4c1e3 9 -6 2105684179749635 c2c4e7e5c4c5f8c5b1c3b8c6g1f3d7d5f3e5c5f2e1f2 c6e5d2d4 10 177 36975663147237 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4e2e5g6d2d4c5b6e1g1 c7c6b1c3d7d5e2d3 12 421 2626714417913107 c2c4e7e5d2d3g8f6g1f3b8c6a2a3d7d5c4d5f6d5 e2e4d5f6f1e2f8e7 11 -6 1128782208566828 c2c4e7e5b2b4f8b4g1f3d7d6 c1b2g8f6 11 -125 2980620479913878 h2h3e7e5e2e4g8f6b1c3f8b4g1f3 e8g8f1c4d7d6d2d3 10 22 2153742924914289 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5c2c4e7e6 b1c3g8e7g1f3b8d7 11 38 1084492055226265 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6d1e2 f6g4c1e3 7 68 1048779282411482 g1f3d7d5d2d4g8f6c2c4e7e6b1c3f8b4 d1a4b8c6c1g5h7h6 11 29 2299423615415406 e2e4e7e5h2h4g8f6g1f3b8c6b1c3f8b4c3d5 f6e4d5b4c6b4h4h5 11 1 109302390243144 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4c3d5 e8g8f1g2 10 -5 1020901871384372 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6d1b3c5c4 b3c2g7g6 9 16 2000892064958791 e2e4e7e5e1e2g8f6b1c3f8c5e2e1 d7d5e4d5e8g8g1f3 11 128 2556810721468349 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5d7d6d2d4c6d4 f3d4e5d4c1f4g8e7 13 -683 1965879137172790 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7f1d3 f5d3c2d3 8 -36 4308094495554030 e2e4c7c5d1e2b8c6g1f3e7e5g2g3f8e7f1g2g8f6 e1g1e8g8 9 -13 4369317657715416 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6h2h3e8g8b1c3 c6a5c4b3 8 60 1591722703685233 d2d4g8f6a2a3d7d5g1f3e7e6e2e3 c7c5c2c4 7 -2 2744966307128863 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5f3e5a5c4d3c4f6e4 e5f7d8h4 8 -34 2743861705997654 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6f1e2c8f5 g1f3e8g8 11 -110 422477561655572 b2b3d7d5c1b2c8g4g2g3b8c6d2d4d8d7f1g2 e7e6c2c4g8f6b1c3 6 -23 3022668792728501 c2c4e7e5b1c3g8f6g1f3b8c6e2e3f8b4d1c2e8g8f1e2f8e8e1g1 e5e4f3d4 9 38 3131205188481687 e2e4e7e5f1a6b8a6g1f3d7d6d2d4f7f6e1g1f8e7 c1e3c8g4d1e2g8h6 13 -606 601606887878476 g1f3d7d5h2h4c7c5e2e3b8c6d2d4c8g4c2c4e7e6 c4d5e6d5 9 -37 4237093920941489 e2e4c7c5g1f3d7d6f3h4g8f6d2d3g7g6g2g3b7b5 f1g2c8b7 7 -10 388797300910306 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5b1c3d7d6c1g5b7b5 c4d5c8d7 8 44 2429728000295051 d2d4g8f6c2c4e7e6e1d2f8b4d2c2d7d5a2a3b4e7e2e3c7c5 b1c3c5d4 9 -162 4219891813221268 d2d4f7f5g2g3g8f6f1g2e7e6g1h3d7d5c2c4f8d6e1g1e8g8b1c3 c7c6d1b3b8d7f1d1 11 -55 1167978423630361 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7e1g1d7d6 d2d4g8f6d4e5d6e5 13 -562 3828183249111850 e2e4c7c5h2h4b8c6g1f3g7g6h4h5g8f6h5g6f7g6 b1c3f8g7d2d4d7d5 11 22 1150052227424128 d2d4f7f5c1g5h7h6g5h4g7g5e2e3f8g7 h4g3d7d6h2h4g8f6 11 37 1528374688613944 c2c4c7c5g1f3g8f6b1c3b8c6d2d4 c5d4f3d4 11 -23 1593368255912966 e2e4c7c5g1f3d7d6a2a4g8f6b1c3g7g6d2d4c5d4 f3d4b8c6 9 20 4437632684114786 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6h2h4g6h4b2b3h4g6c1b2g8f6 e4e5g6e5d1e2d8e7 10 -172 1184945279582358 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3d7d6b2b4c5b6a2a4a6a5 d2d4e5d4b4b5c6e7 12 -634 3300515330593906 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1g8f6c2c3f6e4b2b4 c5f8b4b5c6e7f3e5 12 682 1093747521949037 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6f1d3d7d5d1e2f8e7e4e5 f6d7c2c4 10 -3 149744102162929 e2e4c7c5e4e5b8c6g1f3d8c7b1a3c6e5a3b5e5f3d1f3 c7d8f3f4 10 43 4447941242520134 c2c4e7e5d2d4e5d4d1d4b8c6d4e3f8e7e3d2g8f6 b1c3e8g8e2e3d7d5 9 -72 3108186799901409 e2e4c7c6h2h4d7d5e4e5c6c5 d2d4c5d4 7 -2 3855128787495363 e2e4c7c6d1f3e7e5f3g3d7d6f1e2g8f6d2d3 f8e7f2f4 9 19 4224902208192817 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4c6e5d4e5d7d6b1c3d6e5 d1d8e8d8c1g5f7f6 14 -469 3127654185876061 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4f8b4c1d2b8c6 d2b4c6b4g1f3g8f6 10 -1 3715506815280601 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3g7g6b1c3b8c6c4d5f6d5 d1b3d5c3 8 14 1837243876639061 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3d7d6d2d4c8g4c3b5 g4f3d1f3c6d4b5d4 13 518 2117799937766554 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c8g4d4d5c6d4f1g2 g7g6a2a4 9 -17 2922026856789876 e2e4e7e5g2g3d7d5d2d3d5e4d3e4d8d1 e1d1b8c6 8 -53 3926476564571278 d2d3g8f6c2c4b8c6 e2e4e7e5c1e3f8b4 10 -12 811546849238694 e2e4c7c5d1e2b8c6g1f3e7e5g2g3f8e7 b1c3g8f6 6 -26 3910402227427652 e2e4e7e5g1f3b8c6b2b3f8c5f1b5c6d4f3d4c5d4 c2c3d4b6 10 16 1261547030694227 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6c1f4e6d5e4d5 f8g7d1e2 8 -88 1667823932570389 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6d2d4e5d4f3d4a7a6 b5e2e8g8 7 28 4474461474527846 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6b1c3g8e7d3d4 b5b4c3b5e7g6c1g5 13 619 3841194279163967 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1g8f6d2d4d7d6b1c3f8e7 a4b5a8a1b5c6a1a6 12 -524 2912908121910997 e2e4c7c6h2h4d7d5e4e5c6c5c2c3b8c6 d2d4c8f5 9 -11 4228293712497222 e2e4e7e5b1a3g8f6a3c4b8c6 g1f3d7d5 11 -62 429730468982356 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5b4c5 c2c3f6e4 9 64 238975564955995 d2d4g8f6c2c4e7e6g1h3d7d5c4d5e6d5g2g3f8b4 c1d2b4d6 11 -32 1552024556140407 e2e4c7c6d2d4d7d5e4e5c8f5g1f3e7e6f1e2c6c5e1g1b8c6b1c3 a7a6c1e3c5c4a2a3 10 15 3623049524989033 d2d4f7f5g2g3e7e6c2c4g8f6 b1c3f8b4 8 55 588671745277285 d2d4g8f6c2c4e7e6c1h6g7h6b1c3d7d5 c4d5f6d5c3d5e6d5 13 -618 3650893693588811 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4b8d7f1e2e7e5d4e5 d6e5f4e3d8e7h2h3 10 -6 2952791556124035 c2c4e7e5b2b4f8b4g1f3d7d6g2g3 f7f5d1b3 9 133 731799053146317 e2e4c7c6g1e2d7d5e4d5c6d5d2d4 c8f5e2g3 8 12 2064266137025613 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5a3a4c7c6a4b5c6b5 b2b3f8b4c1d2b4d2 10 -26 3607912970543154 d2d4d7d5c2c4e7e6d1b3c7c5g1f3b8c6 e2e3c5d4f3d4g8f6 10 -24 2427133315997792 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6c3d5f6d5e4d5c6d4f3e5 d7d6e5f3c8g4c2c3 10 25 228811528792660 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8d6d1e2d8e7c1d2c8e6 e1c1e8g8 7 25 926553032204145 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6d2d3b8c6e3d4e5d4 f1e2h7h6 8 -16 1157274779584096 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3c6a5b1c3c7c6c4f7e8f7 a2a3d7d5b2b4c5d4 9 -198 1151158641785912 g1f3d7d5g2g3g8f6f1g2g7g6d2d4f8g7e1g1e8g8c2c4 d5c4d1a4 8 -10 4296009428353838 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3c5b4e3d2d7d6e1g1 c6a5c4b3e8g8c3d5 9 13 4221499891631906 d2d4g8f6a2a4e7e6g1f3c7c5e2e3b7b6c2c4 c5d4e3d4 10 8 2912711754354732 e2e4c7c5e4e5b8c6g1f3d8c7b1a3c6e5 d2d4c5d4 10 -28 4417377343116164 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5c2c3 g8f6f1e2 10 271 1169776690973405 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5e2e3 f6h5f4g5 10 -4 1454739739736289 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6b1c3 f8b4f1d3 7 3 3445896567223397 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6e1g1a7a6d3d4c5a7d4e5 d6e5d1d8 11 -7 3944969432927015 e2e4e7e5a2a4g8f6b1c3f8b4c3d5f6d5e4d5 e8g8f1e2 9 34 2872423899597167 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8f3e5d7d6e5f3 g8f6e1g1f8e7f3d4 12 551 199129940136048 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7h2h4b8c6g1f3 c8d7h4h5 9 -57 212588304170618 d2d4d7d5g2g4c8g4c2c3e7e6d1b3b8d7 c1f4f8d6 8 -203 1940016038100630 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8c6 g1f3a7a6 9 -29 1808209884634998 d2d4g8f6c2c4e7e6d1d2d7d5e2e3f8e7g1f3e8g8f1d3 d5c4d3c4 9 25 2530982409695574 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3g7g6 d1b3f8g7 7 16 2504487697497213 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6b1c3b5b4c3d5g8f6 e1g1f8e7d5e7c6e7 12 -550 2090258110790682 d2d4g8f6c1e3e7e6g2g3c7c5g1f3d7d5d4c5b8a6 f1g2f8c5 9 11 3032499057843398 d2d4d7d5c2c4e7e6g1h3c7c5d4c5d5d4e2e3f8c5 e3d4c5d4 8 -40 3312016063075227 e2e4c7c5b1c3b8c6g1f3e7e5f1c4d7d6e1g1f8e7c3d5 g8f6d5e7 10 -5 274944743463310 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5d1a4c8d7 a4b3d5c4 9 22 426395108109179 e2e4c7c5d1e2b8c6d2d3g8f6g2g3d7d5f1g2c6d4e2d1 e7e5c2c3 8 35 1579950186385668 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3f6g4c4f7e8f7f3g5 f7g8d1g4d7d5g5e6 11 135 3415656835199955 d2d4g8f6g1f3g7g6c2c4f8g7b1c3d7d5c4d5f6d5 e2e4d5c3b2c3c7c5 11 36 3512177134448876 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6c2c3h7h6a2a4a7a5 d1e2e8g8 7 -57 1812952926859025 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5c2c4g8f6 b1c3f5f4c3e2f8c5 8 -42 3448410528706234 d2d4d7d5f2f4g8f6g1f3c7c5 e2e3b8c6c2c3c5c4 10 -41 3587626267044828 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5g6b1c3g8e7a2a4 a7a6d2d4e5d4c3d5 13 618 2803958239445311 d2d4d7d5c2c4e7e6f2f4c7c5e2e3g8f6g1f3b8c6a2a3 a7a6b1c3 8 53 1141653081685741 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5d7d6 d2d4f8e7c2c3h7h6 13 -574 140663109655771 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6b1c3b5b4c3d5 c8e6c2c3g8e7f3g5 11 506 2100876196508181 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3b5b4c3d5d7d6d2d4c8g4c2c3 g8e7d4e5d6e5c3b4 12 610 4446028942140113 e2e4e7e5b2b3g8f6b1c3f8c5c1b2 e8g8c3a4c5b4c2c3 9 52 2808406528990249 e2e4e7e5g1f3b8c6f3g1g8f6d2d3 d7d5b1c3f8c5f1e2 11 107 2309853929742712 e2e4c7c5h2h4b8c6g1f3g8f6b1c3e7e5f1c4 f8e7d2d3h7h6f3d2 11 -10 3191871617701277 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5b1c3b5b4c3d5c6d4 f3d4e5d4e2e1c7c6 15 -659 2655552378326086 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6e2f1f8e7f1g1h7h6d2d4 d7d6b1c3c8d7 14 642 3144636286481108 d2d4d7d5b1d2g8f6g1f3e7e6e2e3 f8e7f1d3 7 -2 2818068632364563 d2d4d7d5b1d2g8f6g1f3e7e6e2e3f8e7f1e2 c7c5d4c5 9 -3 851025930038696 e2e4c7c6f1e2d7d5e4e5c6c5c2c3 b8c6d2d4c5d4c3d4 8 -38 1943295927147109 d2d4d7d5c1d2c7c5e2e3c5d4 e3d4b8c6 8 -15 3873425288429086 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6d2d3f8g7c2c3g8f6 b1d2e8g8 8 -28 4123426112975013 g1f3d7d5b2b4g8f6a2a3c8f5e2e3a7a5b4a5 a8a5a3a4 9 17 2535979910700843 e2e4e7e6f1a6b8a6g1f3b7b6a2a3c7c5e1g1c8b7 b1c3g8e7f1e1a6c7 13 -620 2016897767516484 e2e4e7e5g2g4d7d5d2d3d5e4h2h3e4d3f1d3 h7h5g4g5b8c6b1c3 11 163 1318391881316867 e2e4c7c5g1f3d7d6d2d4g8f6b1c3c5d4d1d4b8c6f1b5e7e5 d4d3a7a6 6 21 837198940322671 e2e4e7e5a2a3g8f6b1c3d7d5e4d5 f6d5d1h5 9 11 1281527766202527 e2e4e7e5g1f3b8c6b2b3f8c5f1b5c6d4f3d4 e5d4d1h5 9 5 2878504847027951 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3f8e7d2d4g8f6 b3b5e8g8d4e5f6e4 13 -660 4178710365240732 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5e1g1d7d6b1c3g8f6c3b5f8e7 f1e1e8g8d2d4e5d4 13 -610 1124343589815263 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3d7d5e4d5 f6d5f3g5 8 126 2053656512918567 g1f3e7e6b1c3d7d5 e2e4d5d4 10 16 1146670662500902 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5c6 d7c6e1g1 10 -7 3123458071603845 d2d4d7d5c2c4e7e6g1h3c7c5c4d5e6d5e2e3 c5d4h3f4b8c6e3d4 10 44 3012816903062899 d2d4f7f5g2g3g8f6f1g2d7d5g1h3e7e6 e1g1f8d6c2c4c7c6 8 50 3691034809924945 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8f3e5 g8f6e1g1f8e7e5d3 11 518 3001496017530900 g2g3d7d5g1f3c7c5f1g2 b8c6d2d4 8 4 3593347856472750 e2e4c7c6g2g3d7d5d2d3 e7e5g1f3 8 8 1086487966210701 e2e4e7e5f1b5c7c6b5e2d7d5e4d5c6d5d2d4e5e4 c2c4g8f6b1c3f8b4 9 -34 3644434852731604 d2d4d7d5c2c4e7e6g1h3c7c5c4d5e6d5e2e3c5d4 e3d4g8f6h3f4f8d6 11 -41 2712334369627502 g1f3d7d5e2e3g8f6d2d4e7e6f1e2f8d6 c2c4b7b6 8 13 2870982975354370 g1f3d7d5g2g3g8f6f1g2g7g6c2c4c7c6d2d4f8g7e1g1e8g8 d1b3a7a5 8 26 849610458396829 e2e4c7c6a2a3d7d5e4e5c6c5c2c3d5d4g1f3b8c6 f1b5d8b6 9 12 546056156018117 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d5e4d5d8d5e1g1b5b4d2d4 c8e6c1f4e8c8c2c4 13 537 586483361894163 e2e4e7e6b2b4f8b4c2c3b4e7d2d4d7d5e4e5c7c5f1d3 c8d7d1g4 8 79 1224484600527046 e2e4e7e6c2c3d7d5e4e5d5d4g1f3b8c6d2d3d8d5 c1f4g8e7 6 -6 4063452879969895 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6d2d4c8d7e1g1 a8b8c1e3g8f6d4e5 12 523 552089891897010 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5c6d7c6b1c3f7f6 d2d3g8e7c1e3c5e3 9 -22 2155206414133953 d2d4d7d5c2c4e7e6c1d2g8f6e2e3c7c5g1f3a7a6d4c5f8c5c4d5 e6d5d1c2 10 10 613815524240257 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6d2d3f8g7c2c3 g8f6f1g2e7e5c1e3 10 33 3601220960261056 e2e4c7c5d2d3b8c6g2g3g7g6f1g2d7d6g1e2f8g7 e1g1e7e5b1a3g8f6 8 -9 3719634698095228 e2e4c7c5d1e2b8c6d2d3g8f6g2g3 d7d5c2c3e7e5b1d2 9 47 50010601035327 d2d4d7d5e2e4d5e4b1c3g8f6f2f3 e4f3g1f3 9 59 174091732546801 d2d4f7f5g2g3e7e6f1g2g8f6g1f3f8b4 c2c3b4e7c3c4f6e4 13 53 3491749534997728 e2e4e7e5f1e2g8f6g1f3b8c6b1c3d7d5e4d5f6d5d2d4 f8b4c1d2 12 61 3812618433252538 e2e4e7e5a2a3g8f6b1c3d7d5e4d5f6d5g1f3d5c3b2c3 e5e4d1e2 9 38 58088198328368 c2c4e7e5d2d4e5d4d1d4b8c6d4e3f8e7 e3d2g8f6b1c3e8g8 11 -58 3925378141982475 e2e4c7c5g1f3d7d6f3g1g8f6b1c3a7a6g1f3e7e6d2d4c5d4 f3d4b7b5c1e3f8e7 10 -31 4432809590629585 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5f3e5a5c4 d3c4e8g8 11 -75 4320376735924587 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3a7a6b1c3d7d6 a2a3b7b5 7 6 2112748912667996 e2e4e7e5g1f3b8c6f1c4f8c5e1e2g8f6d2d3e8g8e2e1f6g4h1f1 c6a5c1g5 8 68 4108927350178129 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f6e4d2d4b7b5a4b3d7d5d4e5c8e6 c2c3f8c5b3c2f7f5 8 32 967015831278777 d2d4d7d5e2e4d5e4b1c3g8f6f2f3e4f3g1f3g7g6 f1c4f8g7 11 -55 917130142496428 d2d4g8f6c2c4e7e6c1g5h7h6g5h4c7c5e2e3 c5d4e3d4 9 35 2237455747397842 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6c1f4f8g7f3d2 e8g8d2c4 8 -15 2318233264228850 e2e4c7c5b2b3b8c6g1f3g7g6 c1b2g8f6 8 23 1444617206899602 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6e4f5 e5e4d3e4 10 77 3034948481073620 g1f3d7d5d2d4g8f6c2c4e7e6b1c3c7c5e2e3b8c6a2a3 c5d4e3d4f8e7c4c5 11 -16 4356201593593414 a2a3e7e5c2c4g8e7g1f3b8c6d2d4 e5d4f3d4c6d4d1d4 13 -10 3084328140623507 c2c4e7e5a2a3g8f6b1c3d7d5c4d5f6d5g1f3 d5c3b2c3 9 3 3760345038369471 d2d4g8f6c1g5d7d5g1f3f6e4g5h4 c7c6e2e3 7 13 765662048594697 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3b8c6g1f3c8g4 c1e3e7e6 9 12 1173202579795797 e2e4c7c5g1h3b8c6b1c3e7e6f1b5 g8e7e1g1 9 36 2332474814967892 d2d4g8f6c1h6g7h6b1c3d7d5d1d2b8d7 f2f3e7e5d4e5d7e5 13 -567 1429270786283151 e2e4c7c5g1f3d7d6h2h3g8f6b1c3a7a6 d2d4c5d4 8 17 1434054660030175 e2e4e7e6g2g3d7d5e4e5c7c5g1f3 g8e7c2c3b8c6d2d4 10 2 2537558574144559 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3d7d6d2d4c8g4 c3b5f8e7d4e5d6e5 13 -594 437792351330825 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3d7d5e4d5 f6d5f1b5 9 98 2780138598705709 d2d4d7d5c2c4e7e6b1d2c7c5e2e3c5d4e3d4g8f6 g1f3d5c4 9 -21 3434053736195314 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3f6g4e3g5h7h6g5h4g7g5 h4g3f8g7d1d2h6h5 9 45 1246381329932589 g1f3d7d5d2d4e7e6c2c4d5c4d1a4 b8c6a4c4 9 -19 2505305403027906 d2d4d7d5c2c4e7e6e2e4d5e4b1c3f7f5 f2f3b8c6 8 -89 3331193195717815 d2d4d7d5f2f3e7e6b1c3c7c5e2e4c5d4d1d4b8c6f1b5 c8d7b5c6b7c6g1e2 11 95 2771404876018174 e2e4c7c5b2b3b8c6g1f3g7g6c1b2 g8f6e4e5 11 -11 4327967242095101 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5f6 e7f6d1c2 9 -37 2745152936804010 d2d4d7d5f2f3e7e6b1c3c7c5e2e4c5d4 d1d4b8c6 10 -47 3468303355306093 g1f3d7d5f3e5f7f6e5f3e7e5e2e3e5e4f3g1 b8c6d2d4 9 62 2327206469436285 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6b1c3b5b4c3d5g8f6 d2d4f6d7h2h4h7h6 13 -560 1750941742404910 d2d4g8f6c2c4e7e6d1c2c7c5e2e3b8c6g1f3c5d4e3d4 f8e7b1c3 10 16 2444168336429743 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5 c1f4e7e6 7 51 3117648842166033 e2e4e7e5g1f3b8c6d2d3g8f6f1e2d7d5e4d5 f6d5e1g1f8d6b1c3 11 15 3038362684504744 g1f3d7d5c2c4d5d4e2e3 c7c5b1a3 9 13 2518674448187570 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1d8c7c2c3 d7d6d2d3 8 -15 3618032347419885 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6d1e2e8g8c1e3c6d4f3d4 e5d4e3g5 11 8 132610763463590 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4c6b7c6d2d4 e5d4d1d4 9 -31 2663854548917162 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3g7g6c1f4f8g7f1c4 e8g8h2h3 8 -51 3302423467172723 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3h7h5g4g5 g8e7b1c3b5b4c3d5 13 752 3875563169658758 e2e4c7c5g1f3d7d6c2c4e7e5d2d3b8c6 b1c3f8e7 7 0 4172778842489629 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5c2c3a6b8 d2d4b8c6e1g1e7e6 12 -695 2222225374241282 g1f3d7d5f3g5e7e5d2d3g8f6g5f3 f8d6g2g3e5e4d3e4 11 111 158464796562372 e2e4c7c5g1f3d7d6h2h4c8g4d2d4c5d4d1d4b8c6f1b5 e7e5d4a4 8 -7 2987020826995501 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6e1g1e8g8d2d3f8e8c1e3c5e3 e2e3c6a5 9 -20 799296508360945 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8f1e2e7e5d4d5 a7a5d1c2 8 -46 833745718713774 e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3c8d7f1e2g8e7d4c5e7g6 b2b4f8e7b1d2c6e5 7 0 2881021696260050 e2e4c7c5c2c4d7d6g1e2 g7g6d2d4 7 -21 1606726958736571 d2d4d7d5c2c4e7e6g1h3c7c5d4c5d5d4e2e3f8c5e3d4c5d4 b1c3b8c6 10 -45 1053792363825311 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4f8e7f1d3d6d5e1g1b8c6c2c4c8g4 b1c3e4f6 9 65 2683890689095022 d2d4g8f6f2f3d7d5b1c3c7c5e2e4e7e6d4c5 f8c5e4e5 10 87 3426305679060260 g1f3d7d5e2e4d5e4f3g5c8f5g2g4f5g6b1c3h7h5g5e4 h5g4d2d4g8f6e4f6 8 64 2436700996437277 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3e7e6 g1f3f8d6e1g1b8c6 9 39 1147071792176867 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5f6e7f6h2h4b8c6a1c1 e6e5c4d5e5d4c3e4 13 -23 4348310894902739 e2e4c7c6b2b4e7e5d2d4d7d5 d4e5b8d7 8 -29 1427038683375856 e2e4c7c5c2c4d7d6g1e2e7e5d2d3 b8c6e2c3g8f6f1e2 10 5 2920976585657190 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5e4d5f6d5f1b5d5c3d2c3 d8d1e1d1 10 83 4062796956030212 e2e4c7c5c2c4d7d6g1e2e7e5d2d3b8c6c1e3f8e7 e2c3e7g5 8 -7 1986677981303929 d2d4g8f6h2h3d7d5g1f3c7c5e2e3b8c6c2c4 e7e6b1c3a7a6c4d5 10 14 3337746929537389 d2d4d7d5g2g4c8g4c2c4e7e6f1g2b8c6c4d5e6d5b1c3 g8e7g1f3d8d7e1g1 9 156 1710125159325880 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2c5a7 h2h3c6a5 10 10 863649731961401 e2e4e7e5g1f3b8c6f3h4d8h4b1c3f8c5g2g3h4d8f2f4 d7d6c3d5h7h6 13 708 1069133076092825 d2d4g8f6c2c4e7e6g1h3d7d5e2e3c7c5 b1c3d5c4 6 -52 1699390085803790 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5d8g1h1g8f6f2f4d7d6 f4e5d6e5b1c3c5e7 12 -580 498287462718640 e2e4e7e6d2d3d7d5b1d2f8e7g1f3c7c5g2g3 g8f6f1g2e8g8e1g1 10 -5 1730384126870129 e2e4c7c6f1c4d7d5e4d5c6d5c4b5 c8d7b5d7d8d7g1f3 12 33 1847862096717589 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5d7d6d2d4 c8g4f1e1g4f3d1f3 13 704 1132498283416319 d2d4d7d5c1f4e7e6g1f3g8f6e2e3f8d6b1d2e8g8f1d3b7b6 f4g5h7h6g5h4c8a6 9 32 86252773566432 d2d4g8f6b1c3d7d5g1f3e7e6e2e3f8e7f1d3 c7c5d4c5 8 3 3959359535428185 d2d4d7d5c2c4e7e6d1c2d5c4e2e3b7b5a2a4a7a6a4b5 c8b7b5a6b8a6c2a4 11 -42 490737049184248 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8f1b5c6d4b5c4d7d6e1g1 c7c6f2f4g8f6f4e5 13 656 591502151623735 e2e4c7c5g1f3d7d6g2g4c8g4f1e2g8f6d2d4g4f3 e2f3c5d4 12 -171 4317692665273978 e2e4e7e5g1f3b8c6h1g1f8c5b1c3g8f6 d2d3c6d4 8 -67 2040617612732360 e2e4c7c5c2c3g8f6e4e5f6d5d2d4e7e6 c3c4d5b4 8 29 1854230208372901 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5f1e1b7b6 b2b3g8e7c2c3e8g8 12 -655 538455374676216 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6b1c3 b5b4c3b5g8e7d2d4 13 584 2223473960402674 e2e4c7c5d1f3b8c6c2c3g8f6f1b5d8b6b1a3 e7e6f3e2 8 19 3706476459517210 e2e4c7c5g1f3d7d6f3h4g8f6d2d3b8c6 g2g3d6d5 7 -36 4289765221844904 g1f3d7d5c2c3c7c5d2d4e7e6 c1f4f8d6 8 1 3565975198559791 e2e4c7c5g1f3d7d6g2g4c8g4h2h3g4h5d2d4 c5d4f1e2 10 258 2182677524415873 d2d4d7d5c1f4g8f6e2e3c7c5g1f3b8c6f1b5c5d4e3d4c8g4 h2h3g4f3 8 17 3501588463452426 e2e4e7e6h2h3c7c5g1f3b8c6b1c3f8e7f1c4 a7a6d2d4 6 -17 2475791976111874 g2g3d7d5g1f3c7c5f1g2b8c6d2d4c5d4 f3d4g8f6 10 19 4354476527581825 e2e4e7e5g2g3d7d5e4d5d8d5 g1f3c8g4 9 -46 4487102132891437 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1g8f6e4e5 f6d5c2c4 11 -37 2292651486313746 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5c2c4e7e6b1c3g8e7g1f3 f5g4c1g5d8b6d1c2 8 -37 1115082481820748 d2d4d7d5c2c4e7e6g1h3c7c5c4d5e6d5e2e3c5d4e3d4c8h3 g2h3f8d6 9 -29 382418712916915 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6g1f3c6b4f3e5e7e6 d3b5c8d7 9 87 2523241068673764 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6e4f5e8g8 d3b5c6d4 10 -26 1097738202450253 d2d4d7d5c2c4e7e6c1d2g8f6e2e3f8e7g1f3e8g8 b1c3b7b6c4d5e6d5 8 0 3219487384619428 e2e4e7e6g1f3d7d5e4d5e6d5 d2d4g8f6 7 7 2804850086703451 d2d4d7d5a2a3c7c6e2e3c8f5c2c4e7e6d1b3d8b6 b3b6a7b6 8 -19 3544939155347884 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6b1c3d7d6c3d5f6d5c4d5 c5a7c2c3 8 -13 1285338935626076 e2e4e7e5f1d3g8f6b1c3f8c5g1f3e8g8e1g1f8e8d3c4 c7c6d2d3 8 29 2895190582991090 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6d2d4e7e6e1g1 f8d6c2c4 8 22 1585321886933582 e2e4e7e5g1f3b8c6f1c4f8c5c4d5g8e7e1g1e8g8d2d3e7d5e4d5c6e7c2c4 d7d6d3d4 9 33 1987395287085237 e2e4d7d6d2d4g8f6b1c3e7e5g1f3b8d7a2a4f8e7 f1d3c7c6a4a5e5d4 8 40 2322483036923712 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7e2e3e8g8g1f3h7h6g5f6e7f6h2h4b8c6 g2g4e6e5 9 63 2042798004598943 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6c2c3c5a7 f1e1d7d6 7 12 4248010520309602 e2e4c7c5g1f3d7d6f1a6b8a6c2c3g7g6e1g1 f8g7f1e1g8f6d2d4 12 670 3764546726839265 e2e4e7e6f1a6b8a6g1f3d7d5e4d5e6d5e1g1f8d6 b1a3c7c6d2d4f7f6 11 -670 1969276887194837 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g8f6f1g2g7g6c2c3 f8h6e1g1 9 17 3737878681915570 e2e4c7c6h2h3d7d5e4e5c8f5g1f3e7e6 c2c3c6c5 8 5 2511500652119678 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3e8g8d2d3d7d6 a2a4c6b4 8 -29 2849636733188068 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3d7d6e1g1c8g4f1e1g4h5 b2b4a6a8c3d5c6e7 12 -450 1685029800862392 e2e4c7c6d1g4d7d5g4h4d5e4b1c3 c8f5c3e4 8 45 1048484731365201 e2e4c7c5d1e2b8c6g1f3e7e5g2g3f8e7f1g2 g8f6a2a4d7d6e1g1 9 22 4398924903189770 e2e4e7e6e1e2d7d5e4d5e6d5e2e1g8f6d2d4 f8d6b1c3 8 86 1944092209758395 e2e4e7e5g1f3b8c6f1d3g8f6b1c3a7a6e1g1d7d6 d3c4c8g4 8 13 2027656211893515 e2e4e7e6f1a6b8a6g1e2b7b6c2c4c8b7 b1c3c7c5a2a3f8e7 13 -679 4159834768316819 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6d2d3a7a6e1g1e8g8 b1c3d7d6 7 -22 3892251323391895 e2e4e7e6f1b5a7a6b5e2d7d6g1f3g8f6d2d3 c7c5c2c4 9 2 605623759648769 d2d4g8f6e2e4f6e4g1f3g7g6f1d3e4f6e1g1 f8g7f1e1d7d6c2c4 11 71 2894759433903816 e2e4e7e5g1f3b8c6f3e5c6e5b1c3c7c6d2d4e5g6f1d3 d7d5e1g1f8e7f1e1 12 381 2585189662365808 d2d4g8f6g1f3g7g6c2c4f8g7b1c3d7d5c4d5f6d5e2e4 d5c3b2c3 11 -28 3019627781728879 e2e4d7d5e4d5g8f6d2d4f6d5g1f3g7g6c2c4d5b6h2h3f8g7 b1c3b8c6 8 49 3261672429558519 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4g8e7 f3e5c6e5 9 10 2081416600771747 e2e4c7c5f2f4e7e6g1f3d7d5f1b5b8d7e4d5e6d5 e1g1f8e7 6 -8 2896883749603404 d2d4g8f6c2c4e7e6c1h6g7h6b1c3c7c5e2e4c5d4d1d4d7d6e1c1 b8c6d4d2c8d7g1f3 14 642 2359543385382624 e2e4d7d5e4d5g8f6g1f3f6d5d2d4c8f5 f3h4d8d7 9 56 35370606816722 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3g8f6c4e2 f6e4d2d4c5b6a2a4 13 560 1132945281504487 g1f3d7d5c2c4d5d4b2b4g8f6 e2e3d4e3 8 -2 4184067223959234 d2d4d7d5d1d2g8f6e2e3c8f5f1d3 f5g6b2b3b8c6c1a3 9 24 3119188957480630 e2e4c7c6b1c3d7d5d2d4d5e4c3e4g8f6e4g3 c8g4f1e2 10 -7 4282278943575065 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6c4d5e7d5e2e4d5c3d1d8 e8d8b2c3 11 -66 1558034115351144 d2d4d7d5b1a3e7e6c2c3b8d7c1f4 f8a3b2a3 9 37 678385329702157 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4g8e7f3e5 c6e5d2d4 9 0 4245821465036841 c2c4e7e5a2a3g8f6b1c3d7d5c4d5 f6d5e2e4 9 12 2484902450586216 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c8d7 a2a4f8e7d4d5c6b8 12 -544 1792759706229889 e2e4c7c5g1f3d7d6a2a3g8f6b1c3a7a6d2d4c5d4f3d4c8d7 c1e3f6g4e3g5 10 49 402548402878241 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8d6d1e2d8e7 c1d2c8e6 9 22 2078448656736512 g1f3d7d5e2e4d5e4f3g5c8f5g2g4f5g6b1c3h7h5 g5e4h5g4 7 -81 3325634731074889 d2d4d7d5a2a3c7c6e2e3c8f5c2c4e7e6 c4c5b8d7 7 -12 2311336894434987 e2e4e7e6e1e2d7d5d2d3b8c6e2e1d5e4d3e4d8d1e1d1 f8c5f2f3c8d7g1h3 11 52 849835636267466 d2d4g8f6c2c4e7e6e1d2f8b4d2c2d7d5a2a3b4e7e2e3c7c5b1c3 b8c6d4c5 8 158 427676198331455 e2e4e7e5d2d3g8f6g1f3b8c6g2g3f8c5f1g2a7a5e1g1 d7d6a2a4e8g8b1a3 10 4 2052826853348457 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3c8f5 f3e5f5e6 9 122 872652687698184 c2c3g8f6d2d4e7e6 c1g5h7h6 10 1 1550086870254746 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8f1b5 c6d4e1g1d4b5c3b5 13 678 1920919359731414 e2e4c7c5g1f3d7d6g2g3g8f6b1c3e7e5d2d3 c8e6f1g2 9 -4 1659829945999424 e2e4c7c6a2a3d7d5e4e5c6c5d2d4c5d4d1d4b8c6d4f4 g7g5f4g3 8 54 710009842273181 d2d4d7d5c1f4e7e6g1f3f8d6f4d6c7d6 e2e3g8f6 9 1 1941194713663368 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6d2d4c5d4f3d4f8e7 c4b3b8c6 8 26 185249359103224 e2e4c7c5f1a6b8a6g1f3g7g6d2d4f8g7c2c3 d7d6b1a3b7b6e1g1 13 682 655280778348729 e2e4c7c6e1e2d7d5e4d5c8g4f2f3g4f5d2d4c6d5e2e1 b8c6c1f4 9 96 3485149462739920 d2d4g8f6c1h6g7h6d1d3d7d5 b1c3b8c6e1c1 12 -700 70409658587948 e2e4e7e6g2g4d7d5d2d3b8c6b1c3d5d4c3e2 e6e5f1h3f8d6g4g5 9 95 980186292494584 d2d4d7d5f2f3e7e6b1c3g8f6e2e4c7c5 c1e3b8c6 6 -32 235003688540071 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4c6e5d4e5d7d6 b1c3c8d7e5d6f8d6 12 -502 1453485714044571 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3a7a6b1c3 d7d6e1g1e8g8c3e2 8 -10 2197050770445989 d2d4d7d5g2g4c8g4c2c3e7e6 d1b3b8d7 8 -191 550213386244302 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g7g6e1g1 g8h6d2d3f8g7c1h6 12 636 4001752834650452 d2d4g8f6c2c4e7e6g2g3d7d5f1g2f8e7 g1f3d5c4 10 24 3270840591888129 e2e4c7c5f1c4e7e6g1f3g8f6b1c3d7d5 e4d5e6d5 10 -3 4106244018230360 e2e4e7e6f1c4d7d5e4d5e6d5c4e2g8f6 d2d4f8d6 9 -26 372737066712231 e2e4c7c5f1c4e7e6g1f3a7a6c4b3 b7b5d2d3 7 -10 1426588394600139 e2e4c7c5e4e5b8c6g1f3e7e6f1b5g8e7e1g1a7a6 b5c6e7c6d2d3d7d5 11 -41 1866054974139210 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3h7h5g4g5c6d4f3e5d8g5 e5f3d4f3d1f3g5f6 13 -710 2108196865314789 e2e4c7c5f1d3g7g6g1f3f8g7c2c3b8c6d3c2 d7d5d2d3 8 17 3347734409696895 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5f6d5e4d5c6d4f3d4 e5d4f1e1 9 -24 71301035815529 e2e4c7c5g1h3b8c6d2d3g8f6h3f4e7e6 g2g3d7d5 9 -26 1987070112134992 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6d2d3b8c6e1g1g8f6c1e3f6d7 f2f4d7b6f4f5b6c4 13 -581 4070467244990241 e2e4e7e6d1f3c7c5f3e2g8e7g1f3b8c6g2g3g7g6 d2d3b7b6 9 -15 4129996703319944 e2e4c7c5h2h4b8c6g1f3g7g6h4h5g8f6 h5g6f7g6 10 14 4133389282124939 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6d2d3a7a6 c2c3e8g8 6 -25 3520569497161257 c2c4e7e5g1f3e5e4f3d4b8c6e2e3c6d4e3d4d7d5d2d3 f8b4b1c3 7 0 4090485588295026 e2e4c7c5g1f3d7d6c2c4e7e5b1c3b8c6d2d3g7g6f1e2 f8g7h2h4 8 0 2878339304646430 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8f3e5d7d6e5d3f8e7 b1c3c7c6 11 -504 1182287601768768 e2e4c7c6d1g4d7d5g4h4d5e4h4e4g8f6e4e2 c6c5b2b3 9 49 3535705984587271 b2b3d7d5c1b2c8g4g2g3b8c6d2d4e7e6f1g2h7h5g1f3g4f3 g2f3g8f6 10 -8 16926360149795 g1f3d7d5d2d4e7e6c2c4d5c4d1a4b8c6 e2e3f8b4 9 18 4308652571508795 d2d4g8f6f2f4d7d5g1f3c8f5c2c4e7e6e2e3c7c5 c4d5e6d5 9 -50 2794316484492838 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6c1f4 d8b6e2e4 6 -14 2344065269532420 f2f4g8f6g1f3c7c5c2c4 e7e6e2e3 9 30 4207877664352360 e2e4e7e6f1b5a7a6b5e2d7d6g1f3g8f6d2d3c7c5 c2c3d6d5 6 -2 621668883524653 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5b1c3c7c6f1e2g8f6g1f3c8b7 a2a4a7a6 7 -48 4327697807663445 e2e4c7c5g1f3d7d6e1e2g8f6b1c3c8g4 e2e1a7a6f1e2b8c6 10 -19 3363396401837028 e2e4c7c6g1h3d7d5b1c3d5d4c3e2e7e5 h3g1g8f6 8 -64 86869209349072 e2e4c7c5g1f3d7d6f3d4c5d4c2c3e7e6c3d4d6d5e4e5b8c6f1b5c8d7 b5c6b7c6d2d3g8e7 14 -638 2375872986867285 d2d4d7d5c2c4e7e6e2e4d5e4b1c3b8c6 d4d5c6e5 9 -38 10381558226160 c2c4e7e5e2e3g8f6b1c3f8b4g1e2e8g8a2a3b4c3e2c3 d7d5c4d5 9 -1 2116685330187539 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7 d2d4g8f6e4e5d6e5 12 -636 3513548551001133 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5c1b2g8f6 b1c3d7d5e4d5f6d5 13 -653 1231581367257005 e2e4c7c5g1f3d7d6a2a3g8f6b1c3a7a6d2d4 c5d4f3d4g7g6f1e2 10 -14 3591851997498934 g1f3d7d5f3e5f7f6e5f3e7e5e2e3e5e4f3g1f6f5c2c4 d5d4d2d3f8b4c1d2 11 83 801940956132955 e2e4e7e5g2g4d7d5d2d3d5e4h2h3e4d3f1d3h7h5 g4g5b8c6 9 -169 1470785333804136 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4d8c7b1c3g8f6 f2f4f8b4 8 56 576032967651372 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6g1f3e6d5c4d5f8g7f1d3a7a6 h2h3b7b5e1g1e8g8 10 54 1782819303219000 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1g5c7c6e2e3f6e4 h2h4e8g8f1e2e4g5 9 27 933103878387592 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5f1e1b7b6c2c3d8d3b1a3 c5a3d1a4c8d7a4a3 13 668 3090735807635236 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5e6d5d1d2h6g8e1c1g8f6 e2e4c7c6e4d5f8e7 13 -541 841833993911330 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6b1c3f8b4 f1d3b4c3b2c3d7d6 8 41 3045114263500469 d2d4g8f6g1f3d7d5c2c4d5c4e2e3c7c5f1c4e7e6e1g1c5d4 e3d4f8e7 8 51 1800366732990751 e2e4e7e5a2a3g8f6b1c3d7d5e4d5f6d5 d1h5c8e6 6 -19 2821852670212047 d2d4d7d5c1h6g8h6d1d2h6g4b1c3g4f6 e2e4d5e4e1c1e7e6 12 -710 2834772097912414 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3g8f6d2d4d7d6 d4d5c6e7a2a4e7g6 14 -547 3436247089215480 d2d4f7f5c1g5h7h6g5h4g7g5 e2e3f8g7h4g3d7d6 11 39 2365016291812932 g1f3d7d5e2e4d5e4f3e5b8d7e5d7c8d7 d2d3d7c6b1d2g8f6 8 -135 1825840186169542 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5 e6d5e2e4f8g7c3d5 14 695 4138797381749515 d2d4d7d5b2b3c7c5e2e3c5d4e3d4 c8f5g1f3 9 23 2243291101137659 e2e4e7e5g1f3b8c6f1c4f8c5c4d5g8e7e1g1e8g8d2d3e7d5 e4d5c6e7 10 -2 2939962589092057 g1f3d7d5d2d4e7e6 c1f4g8f6 6 22 2827484940811827 e2e4c7c5d2d3b8c6g2g3g7g6f1g2d7d6 g1f3f8g7 9 7 2659985221559514 e2e4e7e5f1b5c7c6b5e2g8f6g1f3f6e4f3e5d7d5 d2d3e4f6 7 -8 879456783565933 e2e4e7e6b2b3d7d5c1b2b8c6 e4d5e6d5 9 11 3943462425962311 d2d4g8f6c2c4e7e6c1g5h7h6g5f6 f8b4b1c3d8f6d1d3 10 8 1917511133402968 e2e4c7c5f1a6b8a6g1f3d7d6e1g1e7e5c2c3 f8e7d2d4c5d4c3d4 13 618 3662655264430744 e2e4c7c6a2a4d7d5b1c3d5d4c3e2e7e5 f2f4g8f6 8 -2 941050653340297 d2d4d7d5e1d2g8f6c2c3e7e5d4e5f6g4d2e1f8c5 g1h3b8c6 8 -83 120232555535051 e2e4c7c6b2b3d7d5e4d5c6d5g1f3c8g4c2c4g8f6 f1e2b8c6 9 -37 3659289078419028 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5a3a4 c7c6b2b3 7 17 939974661029430 d2d4g8f6c1g5d7d5g1f3f6e4g5h4f7f6c2c4g7g5h4g3 h7h5d1c2h5h4c4d5 10 93 1252310703688558 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2g8f6g1f3h4e4c4f7 e8d8e2e4 10 35 3650183372093729 e2e3d7d5d2d4e7e6g1f3c7c5b2b3g8f6f1d3 b8c6e1g1f8e7c1b2 8 -4 2898506938453892 e2e4c7c5f1d3g7g6g1f3f8g7 e1g1b8c6f1e1d7d6 6 -5 1374730702488319 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6g1f3 b6b2a1b1 7 37 700171518332253 g1f3d7d5h2h3g8f6d2d4e7e6c2c4c7c5 e2e3b8c6 8 3 1080186541831797 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6c4d5 e7d5e2e4d5b4c1e3 10 -44 531265662350737 g1f3d7d5f3e5f7f6e5f3e7e5e2e3e5e4f3g1f6f5 d2d4c7c6f1e2f8d6 10 -57 2727035409791942 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5a2a4c7c6b1c3g8f6a4b5 c6b5c3b5 10 55 4060211471925567 e2e4c7c6b1c3d7d5d2d4d5e4c3e4g8f6e4f6e7f6f1c4 d8e7d1e2 7 -29 2714775196985803 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4d8c7b1c3 g8f6f1e2f8b4e1g1 9 -45 4175342231673611 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1a8a4a1a4 b5a4b1c3c6d4f3d4 14 566 793023491228400 d2d4g8f6c2c4e7e6c1f4f8b4b1c3c7c5g1f3d7d5e2e3 c5d4e3d4 10 0 4079997720206483 d2d4g8f6c2c4g7g6b1c3d7d5c1g5c7c6c4d5c6d5e2e3 f6e4h2h4f8g7a1c1 9 -25 500929157087335 e2e4c7c6f1c4d7d5e4d5c6d5c4b5b8c6 g1f3c8g4 8 -20 572435357974444 e2e4c7c6a2a4d7d5e4e5c6c5f1b5c8d7e5e6f7e6 g1f3a7a6b5d7d8d7 9 -21 3260037286665594 e2e4e7e5g1h3d7d5d2d3g8f6b1d2 f8c5h3g5 10 95 3443541029473308 e2e4e7e6d2d3d7d5e4e5f7f6g1f3c7c5g2g3 b8c6e5f6 10 22 3649139279613564 e2e4e7e5c2c4f8c5g1f3b8c6f1e2 d7d6d2d3c8g4e1g1 8 25 4447253620361445 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6g1f3f8g7 a2a4e8g8 9 73 3783712308628107 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3d7d5e4d5 f6d5e1g1 9 -15 3944459172754318 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3f6g4d2d4 e5d4c3d5 10 75 461613670905281 b2b4e7e5a2a3d7d5 c1b2g8f6 9 -36 1483173749697144 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5d2d3f7f5e4d5d8d5b1c3 d5f7d3d4 9 66 3731699349306148 d2d4g8f6d1d3d7d5c2c4c7c5c4d5c5d4d3d4b8c6 d4d1f6d5 11 -60 4004686058317165 d2d4g8f6a2a3d7d5g1f3g7g6e2e3f8g7c2c4e8g8 c4d5f6d5e3e4d5b6 9 19 542396761865986 d2d4g8f6c1d2c7c5d4c5e7e5d2e3f6g4d1d2b8c6 b1c3g4e3 7 -29 3223076599607717 e2e4c7c5g1f3d7d6f1b5b8d7d2d4c5d4d1d4e7e5d4d3 g8f6c1g5 10 -10 4368653473081571 g1f3d7d5d2d4g8f6c2c4e7e6b1c3c7c5 c4d5f6d5e2e4d5c3 12 23 2010098909932415 e2e4c7c6f2f3d7d5d2d4e7e6b1c3f8e7c1e3d8b6 a2a3e6e5 8 56 3431941844540059 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3f8e7 d2d4b5b4c3d5d7d6 13 -524 4346822222116467 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3a7a6b1c3d7d6e1g1e8g8 a2a3c5a7c1e3c6d4 10 8 564332241068153 e2e4e7e6f1b5a7a6b5e2d7d6g1f3 c7c5d2d4 9 -22 2680220079746605 e2e4e7e6b2b3d7d5c1b2b8c6e4d5e6d5f1b5c8d7 d1e2d8e7b1c3e8c8 8 -22 2962244465111824 e2e4c7c6e1e2d7d5e4d5c8g4f2f3g4f5e2e1 c6d5f1b5b8c6d2d4 12 106 1400254859482034 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6g1f3c6b4f3e5e7e6d3b5c8d7 e5d7f6d7 7 23 4247805019343757 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1a7a6g1h1c7c6 d2d4e5d4c3d4c5d4 13 -499 1906407904153047 e2e4c7c5g1e2g8f6b1c3d7d5c3d5f6d5 e4d5d8d5 11 18 3041846462718678 e2e4e7e6g1e2d7d5e4d5e6d5d2d4g8f6b1c3f8d6 c3b5e8g8 8 -14 1161222143636695 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3 c5e3f2e3d7d6d3d4 10 -7 549052373166457 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6a2a3c5d6e1g1g8f6b2b4 f6d7c2c3a7a6d2d4 13 706 2019515957005588 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6b1c3 d8c7d2d4 8 -19 4185943931056197 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5b1c3 b5b4c3d5d7d6d3d4 12 665 540284534625683 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3e7e5d4b3f8e7 c1e3c8e6 7 1 2157017642982052 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3a7a6 e1g1d7d6c4b3e8g8 11 12 4464371915609121 d2d4d7d5c2c4e7e6e2e3g8f6g1f3f8e7 d1c2e8g8 6 11 251475999025604 d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3g8e7f1g2 e7g6e1g1 10 -86 69826532932827 e2e4c7c6f1d3d7d5g1f3c8g4h2h3 g4f3d1f3b8d7f3e2 9 -15 4421324438323004 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1g5c7c6e2e3f6e4g5h4 b8d7c4d5e4c3b2c3 7 -31 3855383716044686 c2c4e7e5g2g3g8f6f1g2c7c6g1f3e5e4 f3d4d7d5d2d3f8b4 11 -5 1551672652680601 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3e8g8e1g1 d7d5e4d5f6d5c1g5 9 31 3565260713349496 e2e4c7c5d2d4c5d4g1f3e7e5c2c3g8f6c3d4f6e4d4e5 f8c5c1e3 7 13 1551088586653624 d2d4g8f6g2g4f6g4e2e4d7d5h2h3 g4f6e4e5 10 107 3717540065808584 d2d4g8f6b1a3e7e6g1f3c7c5 c2c3c5d4c3d4f8e7 9 -38 2482457392378189 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6h2h3g7g6g2g3d6d8f1g2f8g7 e1g1e8g8 11 94 3242691932916703 e2e4c7c5g1f3d7d6b1c3e7e5f1c4h7h6h2h3c8e6c3d5 g8f6d1e2 9 -29 195366586588091 b1c3d7d5d2d4g8f6c1f4c7c6e2e3 c8f5g1f3 7 -8 4203726545261037 e2e4c7c6a2a3d7d5e4e5c6c5c2c3d5d4 c3d4c5d4 8 17 763122030220411 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5f1e1d7d6b1c3b5b4c3d5 f7f6a2a3g8e7d2d4 12 589 683675635580707 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5c6d7c6b1c3f7f6h2h3 c8e6d2d3 8 41 2951332969409922 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8g1f3g8f6 c4d5e6d5e2e4f6e4 13 -642 471375637247068 e2e4c7c6f1b5c6b5g1f3d7d6e1g1a7a6d2d4 e7e6b1c3f8e7f1e1 13 639 4500883993012741 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4g8e7f3e5c6e5 d2d4c5a7d4e5 9 5 1994476540532098 g2g3d7d5g1f3c7c5f1g2b8c6d2d4c5d4f3d4 g8f6e1g1 8 2 1645460393486529 c2c4e7e5g1h3g8f6b1c3b8c6c3d5 c6b4d5b4f8b4g2g3 10 55 866352875190078 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6e2e1e7e6g2g3 b7b5f1g2 10 35 994306759076101 d2d4d7d5c2c4e7e6b1a3g8f6e2e3c7c5g1f3b8c6a3c2f8d6c4d5 e6d5d4c5d6c5a2a3 9 21 4418344876288955 d2d3g8f6c2c4b8c6g1f3e7e5c1g5 h7h6g5d2 9 32 2420653589238412 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4 c6e5d4e5b5b4c1e3 13 553 544799981094433 c2c4e7e5g2g4d7d5c4d5d8d5g1f3 c8g4b1c3 9 61 2756140521411647 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6e7f3e5e7g6e5d3 g8f6b1c3b5b4e4e5 12 504 847158684434576 e2e4c7c5d2d4c5d4g1f3e7e5c2c3 b8c6c3d4e5d4f3d4 9 -1 277003245202276 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4g1f3d4e2f3h4 e2c1b1c3 10 93 2046429796996620 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4f8b4b1c3 g8f6g1f3 7 28 2459738256204166 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5d8g1h1g8f6f2f4 e8g8d2d3c5e7b1c3 14 554 4247787155551881 e2e4c7c6f1c4d7d5e4d5c6d5c4b3c8f5g1f3e7e6 b3a4b8c6 6 -29 4394780231385537 e2e4c7c5a2a4b8c6f1b5d7d5d1e2g8f6d2d3 c8g4g1f3 7 -2 2806844520374221 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g7g6e1g1d7d6c4b3 f8g7d2d3g8f6f2f4 13 643 60547292424371 d2d4d7d5c1d2c7c5e2e3c5d4e3d4 b8c6f1b5a7a6b5c6 9 9 3666281281530521 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2e8g8e1g1e5e4 f3g5b4c3 9 59 141675436726605 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6g1f3g8f6 c1g5h7h6 7 3 205176436024457 e2e4c7c6c2c4d7d5c4d5c6d5e4d5g8f6f1b5c8d7b5c4 b7b5c4b3a7a5a2a4 10 -47 4344911466094113 e2e4c7c6d2d4d7d5e4e5c8f5h2h4h7h5f1d3f5d3d1d3e7e6 g1f3g8h6c1h6h8h6 8 31 1566515394555261 e2e4c7c5g1f3d7d6f3e5d6e5d1h5d8c7 b1c3b8c6f1b5e7e6 13 -680 2523189827650033 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3d7d5e4d5f6d5b1d2c8g4 h2h3g4h5e1g1c5b6 12 -7 1954815194984115 g2g3d7d5g1f3c7c5f1g2b8c6d2d4 g8f6e1g1 7 0 3787079501824884 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6g4g5b5b4c3d5c6d4f3d4 e5d4d5b4g8e7d2d3 13 582 4252481643097914 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4g1f3 d4e2f3h4 12 136 1087657844120871 c2c4e7e5d1b3g8f6b1c3b8c6e2e3f8c5g1f3 a7a5d2d3 6 6 1607688582171989 d2d4d7d5c2c4e7e6h2h3c7c5e2e3c5d4e3d4g8f6 g1f3b7b6 10 5 1527916945461109 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5f6d5f1g2 c8g4h2h3 9 17 1193368736105562 d2d4d7d5a2a3c7c6e2e3c8f5c2c4 e7e6f1d3f5d3d1d3 12 6 190388763014072 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6d3d4c8d7b1c3b5b4c3d5g8f6 c1g5h7h6 10 -484 4075906639821628 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4c3d5f6d5e4d5e5e4d5c6e4f3 d1f3d7c6f3e4d8e7 10 -5 1590112409057461 g1f3d7d5f3e5f7f6e5f3e7e5d2d4e5e4 f3g1f6f5c2c4g8f6 9 -53 2980200008821629 e2e4c7c6b1a3d7d5e4e5c8f5c2c3e7e6a3c2f7f6d2d4 b8d7f2f4 6 -7 4129948215853391 d2d4d7d5c2c4e7e6d1b3c7c5g1f3b8c6e2e3g8f6d4c5f8c5f1e2 e8g8e1g1 6 23 1612044933519160 e2e4c7c5g1f3d7d6h2h3g8f6b1c3a7a6d2d4 c5d4d1d4 10 -19 1671639870082641 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2e8g8 f3h4b4c3 7 12 2857308499550762 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5f8e7e2e3h7h6g5h4e8g8 f1d3c7c5 6 25 2315275460875747 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3e7e6f1d3b8c6 d1e2c6d4 9 51 185539679529065 b2b3d7d5c1b2c8g4g2g3b8c6d2d4d8d7 g1f3g8f6 7 11 3980238296608804 e2e4c7c5c2c4d7d6g1f3e7e5b1c3b8c6d2d3g7g6 g2g3g8f6 7 1 3033281774687770 e2e4e7e6f1a6b8a6g1f3d7d5e4d5e6d5e1g1f8d6f1e1g8e7 b2b4e8g8c1b2f7f6 12 -723 3010537790180714 e2e4e7e5d2d4e5d4g1f3f8b4c1d2d8e7f1e2 b4d2b1d2 8 -2 1476452928872893 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5 f6d5e4d5e5e4f3e1 10 63 4445410156154919 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4f3e5b8c6 e5c6b7c6 8 32 418611122035122 h2h3e7e5e2e4g8f6g1f3f6e4d2d3e4f6f3e5d8e7 d1e2d7d5 9 -18 3282105871420959 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6e1g1 d7d6d2d4g8f6b1a3 13 631 4201234947043813 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8g4h2h3g4f3d1f3 e7e6a2a3 8 -64 3176089951504333 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c5d4f3d4g7g6 d4c6b7c6 8 11 3049687935479805 e2e4e7e5b2b3g8f6b1c3f8c5c1b2e8g8 f1d3d7d5 8 -41 2040710356752387 e2e4e7e5c2c3g8f6g1f3b8c6d2d4 e5d4e4e5f6e4f1d3 8 8 3413507268722320 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3f8e7d2d4g8f6b3b5e8g8f3e5c6e5 d4e5f6e4c1e3c7c6 13 -672 1525114678293628 e2e4e7e5h2h4g8f6b1c3f8c5g1f3d7d6 d2d4e5d4 10 2 3915624906124053 d2d4d7d5c1f4g8f6e2e3c7c5c2c3b8c6b1d2d8b6d1b3c5c4b3c2g7g6b2b3 c8f5c2c1c4b3a2b3 11 23 375852151942760 e2e4e7e5f1c4g8f6d2d3c7c6g1f3 d7d5e4d5 9 6 2505743738007064 d2d4g8f6d1d2d7d5e2e3c7c5g1f3b8c6f1b5a7a6b5c6 b7c6d4c5f6e4d2d4 10 24 3848209785667054 e2e4e7e6f1d3d7d5b1c3d5e4d3e4g8f6d2d4 f6e4c3e4 8 97 859779598532595 d2d4d7d5g1h3c7c5e2e4d5e4d4d5g8f6b1c3g7g6 h3g5f8g7 10 -40 663404915468444 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5d3f5a5f5e1g1 b8d7h2h3 9 -42 849652633097219 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6b1c3f8g7f2f3d7d5e4d5 f6d5d4c6b7c6c3d5 10 -9 156642755201336 c2c3g8f6d2d4e7e6c1f4 c7c5e2e3 8 0 1385665299908272 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6g1f3 g8f6d1c2b8a6a2a3 11 -5 4399246048671186 c2c4e7e5a2a4g8f6g1f3e5e4f3d4b8c6d4c6d7c6d2d4 e4d3b1c3d3e2d1d8 11 120 81115921688562 d2d4d7d5b1a3e7e6e2e3c7c5g1f3 c5c4c2c3 7 28 3525225503880118 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5f3e5b8d7 e5c4e7e6 9 20 1544760769463345 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3b5b4c3d5 d7d6d2d4c8e6f3g5 13 616 304236417763941 d2d4g8f6g2g4f6g4e2e4d7d6 g1f3g7g6 7 -96 1777576544641810 e2e4c7c5d1g4g8f6g4e2b8c6d2d3g7g6g1f3d7d5g2g3 c8g4c2c3 10 125 4325486388990819 d2d4d7d5c2c4e7e6e1d2f8b4b1c3d5c4d2e1a7a6a2a3 b4c3b2c3 10 120 2136965922303615 g1f3d7d5b2b4g8f6c1b2e7e5f3e5f8b4g2g3 e8g8f1g2 8 28 4140304187214149 e2e4c7c5g1h3b8c6b1c3e7e6f1b5g8e7 e1g1a7a6 9 -24 4447294586114237 c2c4e7e5b1a3g8f6d2d3b8c6g1f3f8b4c1d2b4a3 b2a3e8g8 9 -64 2180775902047472 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3d7d6b2b4c5b6 a2a4a6a5e1g1g8e7 13 -597 1551315846736360 e2e4c7c5g1f3d7d6f3g5g8f6b1c3b8c6f2f4e7e6f1e2f8e7e1g1 e8g8d2d3 9 22 4453436243598077 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6b1c3d7d6a4c6b7c6 d2d4e5d4 9 30 364419248116500 d2d4d7d5c2c4e7e5d4e5g8e7b1c3d5d4c3b5e7f5g1f3 f8c5c1g5 7 -113 4765002679563 d2d4g8f6c2c4g7g6b1c3f8g7e2e4d7d6g1f3e8g8c1f4c8g4f1e2f6d7h2h4g4f3 e2f3g7d4 9 5 2316420020660669 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4e1g1d4e6d1e2 c5d6c4e6d7e6f1d1 13 627 1254997393456872 e2e4c7c5b2b4c5b4a2a3e7e5g1f3b8c6 a3b4f8b4 8 -22 480874347260637 e2e4e7e5g1f3b8c6d2d3g8f6f1e2d7d5 b1d2f8d6c2c3a7a5 11 -20 860010954882281 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5g6c3b5e8d8 d2d4a7a6 12 -696 4116388847401798 d2d4d7d5c2c4e7e6d1d3c7c5g1f3g8f6e2e3c5d4 e3d4d5c4 8 -28 3190603153234584 e2e4c7c5d1e2b8c6d2d3g7g6g2g3f8g7f1g2g8f6g1f3e7e5 c1g5d7d6b1c3h7h6 7 -9 2740905984554955 g1f3e7e6b1c3d7d5e2e4d5e4 c3e4b7b6 10 35 2367882895616806 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c5d4f3d4 e7e5d4b3 8 -7 932439895400133 d2d4d7d5f2f4g8f6g1f3c8f5e2e3e7e6 f3e5f8e7 9 -46 1899427117745453 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3d7d5e4d5f6d5e1g1 d5c3b2c3f8d6d2d4 10 20 4186395093010430 e2e4c7c6f1a6b8a6g1f3d7d5e4d5c6d5 a2a4g8f6e1g1e7e6 13 -661 1814850385640432 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5e1g1a7a6d1e2b7b5c4d3c5d4 f1d1c8b7 9 21 3859794666212006 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1 e7e5c2c3 10 -2 588911563673369 e2e4e7e6e1e2d7d5e4d5e6d5e2e1g8f6 g1f3f8d6 6 -100 803435941968982 e2e4c7c5e4e5b8c6g1f3e7e6f1b5g8e7e1g1 a7a6b5c6 9 28 1771851731648780 d2d4g8f6c1d2c7c5d4c5e7e5d2e3f6g4d1d2 b8c6g1f3 7 39 2292726970942540 d2d4f7f5c1g5g7g6b1c3f8g7d1d2b8c6e1c1h7h6g5f4 c6d4g1f3 8 4 364078492798425 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7c1b2e8g8f3e5d7d5d2d4c5b4 b2c3a7a5b5c6e7c6 11 -11 360176459710881 g1f3d7d5a2a4c7c5e2e3e7e6d2d4g8f6f1e2f8e7 e1g1e8g8 7 -5 3245007780834701 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6b1c3d7d6e4f5e8g8d3b5 c5b6a2a4 8 54 165175946756165 e2e4c7c6h2h3d7d5e4e5c8f5d2d4e7e6g1f3c6c5f1e2 a7a6e1g1 6 -4 3819004542924997 e2e4e7e5g1f3b8c6c2c3d7d5d1a4d5e4f3e5d8d5 e5c6b7c6 10 98 226547996373335 e2e4e7e6f1d3d7d5e4d5e6d5 g1f3f8d6e1g1b8c6 9 -11 2920694256925884 d2d4d7d5d1d3c7c5e2e3b8c6g1f3 c5d4e3d4 8 38 3646567764481116 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3d1f3d7d6b2b4g8f6 b1c3f8e7a2a4c8e6 12 -540 1827109523965597 e2e4e7e5d2d4e5d4g1f3f8b4 c1d2b4d2 10 10 327811270666522 e2e4e7e5g1f3b8c6g2g3g8f6d2d3d7d5e4d5 f6d5f1g2 8 13 558018191105635 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6d3d4c8d7b1c3b5b4c3d5 c6d4f3d4e5d4d1d4 12 502 3159145727448001 d2d4d7d5f2f4g8f6g1f3c8f5 e2e3e7e6f3e5h7h5 8 -44 1164961925101163 e2e4c7c6f1b5c6b5g1f3d7d6e1g1a7a6 f1e1e7e6a2a4b5a4 13 -549 3726049819458435 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6f1d3d7d5d1e2f8e7 b1c3e8g8 7 42 3419048608288273 e2e4c7c5d2d3b8c6g2g3 d7d5e4d5 8 -2 4408479622463607 g1f3d7d5b2b3c8g4e2e3e7e5h2h3g4f3 d1f3b8c6c1b2a7a6 10 9 3886131357563100 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6b1d2 c5d4e3d4 8 3 2688715931926830 e2e4c7c5b1a3d7d6c2c3g8f6g2g3b8c6 f1g2e7e5d2d3f8e7 10 -1 312039879355863 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3e7e6g1f3 f8d6e1g1 7 -40 197583713593062 e2e4c7c5c2c4d7d6g1e2e7e5d2d3b8c6 b1c3h7h5 7 -3 861201248635406 d2d4g8f6e2e3e7e6g1f3d7d5f1e2c7c5e1g1b8c6 b2b3f8d6 8 17 2152177894310150 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2g8f6g1f3h4e4 c4f7e8d8 9 -42 3309025016997620 d2d4d7d5c2c4d5c4e2e4e7e5g1f3f8b4 c1d2b4d2 10 53 1383475304734299 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5c2c3d8b6b1a3 d7d6f1e2f6h5f4g5 8 0 1728374918689999 e2e4e7e6f1b5a7a6b5e2d7d5e4d5e6d5g1f3g8f6 e1g1f8d6d2d4e8g8 10 -4 2480586326436821 c2c4e7e5e2e3g8f6b1c3f8b4g1e2e8g8a2a3 b4c3e2c3 10 -9 3877432959459190 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8c6a4c4 g8e7g1f3e7f5b1c3 8 36 3941811904372079 e2e4c7c5g1f3d7d6f3e5d6e5d1h5 d8d6b1c3g8f6c3b5 13 663 175914512533749 e2e4e7e5g1f3b8c6f1c4f8c5c4a6b7a6c2c3c5b6e1g1d7d6a2a4 a6a5b1a3g8f6a3c4 12 599 4360416444837533 e2e4e7e5d2d4e5d4g1f3f8b4c1d2 b4d2b1d2 9 -15 425919299456232 b2b3d7d5c1b2c8g4g2g3b8c6d2d4e7e6f1g2 h7h5h2h4 9 14 3297811045607949 c2c4e7e5b1a3g8f6d2d3f8b4c1d2b4a3 b2a3e8g8 9 -56 4056681624075411 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6d1f3g8f6b1c3 d8c7f3g3 9 13 1538156802082655 e2e4c7c6d1f3e7e5f3g3d7d6f1e2g8f6d2d3h7h5h2h4 c6c5f2f4 8 8 3769654163771327 d2d4g8f6g1f3d7d5c2c4e7e6b1c3a7a6c4c5b7b6 c5b6c7b6 10 18 759353908570175 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5b6 e7e6b1c3 10 -39 3403876326014271 d2d4g8f6c2c4e7e6g2g3d7d5f1g2d5c4g1f3f8b4b1c3 b8d7e1g1 7 -12 1887046559300598 e2e4c7c5g1f3d7d6h2h4c8g4c2c3g8f6d1b3d8c7d2d4f6e4f1c4 e7e6d4d5 8 27 191652392240959 e2e4e7e5g1f3b8c6f3d4e5d4f1c4d7d6c2c3 g8f6a2a4f8e7c3d4 13 671 4194874290141229 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7a2a4d7d6d2d4c5d4 c2c3c8g4c3d4g4f3 10 4 3334323995920070 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6c1f4e6d5e4d5f8g7 d1e2e8f8 10 85 2812498684011448 f2f4g8f6e2e3c7c5g1f3b8c6f1e2 d7d5e1g1 9 10 700253651523443 d2d4g8f6b1c3d7d5g1f3e7e6e2e3f8e7 c3a4b7b6 7 -17 3056324473843189 d2d4d7d5c2c4e7e6b1c3g8f6c1g5f8e7g1f3h7h6g5h4f6e4h4e7 d8e7e2e3 10 -26 4193117727071290 e2e4c7c5b1c3b8c6g1f3g7g6d2d4 c5d4f3d4 12 -27 4230463359296121 e2e4e7e5d2d3g8f6g1f3b8c6g2g3f8c5f1g2d7d6 c2c3e8g8 8 14 2355810319764401 e2e4e7e5e1e2g8f6b1c3f8c5e2e1d7d5 e4d5e8g8d2d3c7c6 9 -120 2860555683048361 e2e4e7e5b1c3g8f6g1f3b8c6f1b5c6d4f3e5f6e4c3e4 d4b5e1g1 10 -53 3913289515669837 e2e4c7c5d1h5d7d6f1c4g7g6h5e2f8g7 g1f3g8f6c2c3e8g8 8 -27 667156449360636 e2e4e7e5e1e2g8f6d2d3 d7d5e4d5f6d5e2e1 11 112 117359437484552 f2f4g8f6g1f3c7c5c2c4e7e6e2e3 d7d5f1e2f8e7d2d3 9 21 2126699740071572 e2e4e7e6f1a6b8a6g1f3d7d5e4d5e6d5e1g1 f8d6b1c3c7c6f1e1 12 580 1563862618998326 d2d4g8f6c2c4e7e6c1g5h7h6g5f6d8f6e2e3 f8b4b1d2 8 6 180664471867256 d2d4d7d5a2a4c8f5c2c3c7c6g1f3 e7e6g2g3 8 -2 1137873677642861 c2c3g8f6d2d4e7e6c1f4c7c5e2e3c5d4 c3d4f6d5f4g3d8b6 9 12 1040760380771210 e2e4c7c5g1f3b8c6d2d4c5d4f3d4e7e6c1f4 a7a6d4c6 8 -23 90826311208874 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3b5b4c3d5d7d6d2d4 c8g4f3e5d6e5d1g4 11 596 1458507592736862 c2c4e7e5g1f3e5e4f3d4b8c6e2e3g8f6b1c3 c6d4e3d4c7c6d2d3 8 -1 258004011873657 e2e4c7c5d1h5d7d6f1b5b8c6d2d3c8d7h5d1 e7e6g1f3 9 34 4455924752483008 e2e4e7e5g2g4d7d5d2d3d5e4b1c3e4d3f1d3b8c6 d1e2g8f6 10 -150 3600299496585705 e2e4c7c5g2g4d7d5h2h3 d5e4b1c3 8 58 658801962999364 e2e4e7e5g1e2g8f6b1c3d7d5d2d4f6e4d4e5 e4c3e2c3 8 15 1157217695880568 c2c4e7e5b1a3g8f6d2d3b8c6g1f3f8b4c1d2b4a3b2a3d8e7 g2g3e5e4 9 -63 14538116899097 d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3g8e7 f1g2e7g6 9 73 889617327549198 e2e4c7c5g1f3d7d6a2a4g8f6b1c3g7g6 f1b5c8d7 7 17 1164733657676485 c2c4e7e5d1b3g8f6b1c3b8c6e2e3g7g6f1e2f8g7g1f3 e5e4f3g5 9 38 4329669004831254 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3e7e6g1f3f8d6e1g1b8c6c2c3 d8c7f1e1 7 -37 3505355779211007 c2c4e7e5b2b4f8b4g1f3d7d6g2g3c7c5f1g2 b8c6e1g1f7f5d2d3 10 114 1613592100414391 e2e4c7c5f1c4e7e6g1f3a7a6c4b3b7b5d2d3 d8c7e1g1b8c6f1e1 8 -14 118417364369226 e2e4e7e5e1e2g8f6d2d3d7d5e4d5f6d5 e2e1c8f5 10 -127 2134654506830442 g1f3d7d5d2d3g8f6g2g3c7c5f1g2b8c6c2c4e7e5 c4d5f6d5 10 3 323111611794825 c2c4e7e5b1c3g8f6g1f3b8c6g2g3d7d5c4d5f6d5f1g2d5b6e1g1f8e7a2a4 a7a5d2d4 11 0 240590896453366 e2e4c7c5g2g3g7g6d2d4c5d4d1d4g8f6b1c3b8c6 d4d1d7d6f1g2f8g7 11 6 565189838098441 e2e4e7e5g1f3b8c6g2g4g8f6b1c3f8c5g4g5f6g4d2d4e5d4 c3d5d7d6f1e2g4e5 10 -97 1427549480722668 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5e4d5f6d5f1b5d5c3 d2c3d8d1 10 -87 54928655069943 e2e4c7c6h2h3d7d5e4e5c8f5d2d4e7e6g1f3c6c5 f1b5b8c6 8 22 2585706974206626 e2e4e7e6b1c3d7d5d2d4g8f6c1g5d5e4c3e4f8e7 g5f6g7f6 10 20 3968349194276998 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1g8f6c2c3f6g4h2h3 g4f2c4f7e8e7d1h5 12 567 805197810274587 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3c6d4e3d4d7d6 f1e2e8g8 9 42 2626719454631860 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8c4d5e6d5 e2e4g8f6e4e5f6d7 12 -602 3338545226831046 d2d4f7f5g2g3e7e6c2c4g8f6f1g2d7d5 g1f3f8e7 8 62 2275900809428213 c2c4e7e5b2b4f8b4g1f3d7d6g2g3c7c5f1g2b8c6 e1g1f7f5 9 -129 1178891933642041 d2d4g8f6b2b3d7d5c1a3c8g4f2f3 g4f5e2e3 8 -3 1793133234303760 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5g1f3f8g7c4d5c6d5c1f4 b8c6e1g1 8 -6 3308975387761719 e2e4e7e5f1e2g8f6g1f3b8c6b1c3d7d5e4d5f6d5 e2b5d5c3 9 -18 350277157065734 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3d7d5e4d5f6d5h1g1 h7h5c4d5 8 136 3797057781290963 c2c4e7e5a2a4g8f6d2d3d7d5c4d5 f6d5g2g3 8 68 2025047692983581 e2e4e7e6b1a3d7d5e4d5e6d5 c2c3g8f6 7 -24 3400167101427871 e2e4e7e5g1f3b8c6d2d3g8f6g2g3f8c5f1g2a7a5f3e5 c6e5d3d4 10 -13 2109179509165771 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8c2c3d7d5d2d4d5e4 f3e5c6a5 9 -3 547928967924312 c2c4e7e5a2a4g8f6g1f3e5e4f3d4b8c6 e2e3c6d4 10 -66 3378697021322101 d2d4g8f6g1f3d7d5c2c4d5c4e2e3c7c5 f1c4e7e6 8 22 4430748671355943 e2e4e7e6f2f3c7c5b1c3b8c6f3f4d7d5d2d3g8e7 g1f3g7g6 8 -25 3855551541887969 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5b6e7e6b1c3d8b6 e2e4e6d5c3d5f6d5 12 64 1093384336000041 d2d4g8f6c2c4e7e6d1a4c7c5e2e3b8c6g1f3d7d5c4d5 f6d5b1c3c8d7a4b3 8 27 4307405127116748 e2e4e7e6d1f3c7c5f3e2g8e7g1f3b8c6g2g3g7g6f1g2 f8g7d2d3 9 16 4472380542467196 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6c1f4 f6h5f4e3 8 -75 719395593979648 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5g8f6d2d4d7d6 d4e5d6e5d1d8e8d8 12 -501 1806020359464429 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1 c5b6a2a4a7a5c4a2 12 561 3847713964322129 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7h2h4b8c6g1f3d8a5c1d2h7h6 h4h5c8d7 8 54 1527415012836507 e2e4c7c5b2b3b8c6g1f3g7g6c1b2g8f6 f1b5f8g7 7 14 2393994543299909 e2e4c7c6f2f3d7d5d2d4e7e6 b1c3g8f6 8 19 1053751532136382 d2d4f7f5g2g3g8f6f1g2d7d5c2c4e7e6b1c3c7c6g1f3f8d6 c4c5d6c7 8 51 1725589977966806 g1f3d7d5a2a3c7c5e2e3b8c6f1b5e7e6 c2c4c8d7e1g1 7 -22 1579595059214431 e2e4c7c5g1f3d7d6f3h4g8f6d2d3b8c6g2g3d6d5e4d5f6d5f1g2 e7e5b1c3 9 29 2838629270134843 e2e4e7e5g1f3b8c6f3d4e5d4f1c4d7d6c2c3f8e7e1g1g8f6 c4b5e8g8b5c6b7c6 13 -652 1228472057345495 g1f3d7d5h1g1c7c5c2c3g7g6d2d4 g8f6g2g3 9 62 3344197711547444 c2c4e7e5b2b3g8f6c1b2b8c6g1f3e5e4 f3d4f8c5 10 -23 2362986735040507 c2c4e7e5b1c3g8f6g1f3b8c6g2g3f8b4f1g2e8g8e1g1e5e4f3g5b4c3b2c3 f8e8d1c2d8e7d2d3 12 -6 2526579048495699 c2c4e7e5h2h3g8f6d2d3d7d5c4d5f6d5e2e4f8b4 c1d2b4d2 12 -27 1852610041596501 e2e4c7c5g1f3d7d6g2g3g8f6b1c3e7e5 f1g2f8e7d2d3b8c6 9 11 2852968534802477 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6h2h3e8g8b1c3c6a5c4b3h7h6 c3a4c5b4 8 -35 1206279231861719 d2d4f7f5g2g3g8f6f1g2d7d5c2c4 e7e6g1h3c7c6e1g1 10 -53 2985564590734350 d2d4g8f6c2c4e7e6d1b3d7d5g1f3f8e7e2e3 c7c5c4d5 9 11 4381138394041557 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5c4d5 e6d5g1e2f8e8e1g1 10 -19 2334998850164290 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6c4d5e7d5e2e4d5c3 d1d8e8d8 10 103 1003968325295912 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3d1f3g8e7 f1d1e7g6b1c3f8d6 12 -569 389581494953700 d2d4g8f6c2c4e7e6e1d2f8b4d2c2d7d5a2a3b4e7b1c3 c7c5e2e3b8c6g1f3 11 188 3538891987927342 e2e4e7e5c2c4f8c5g1f3b8c6 f1e2g8e7 9 -28 3178339582256425 d2d4f7f5g2g3e7e6f1g2g8f6g1f3 f8e7e1g1e8g8c2c4 9 -60 1711391340564624 e2e4c7c6d1g4d7d5g4h4d5e4b1c3c8f5 c3e4d8a5 9 -31 4144677529265190 e2e4c7c6g1f3d7d5e4e5c8g4h2h3g4f3d1f3 d8b6c2c3 8 -9 2991168722280363 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3d7d5 e4d5f6d5h2h3c8e6 12 -122 652331906983576 d2d3g8f6c2c4 e7e5e2e4 9 15 3425424980079616 e2e4c7c5f2f4e7e6g1f3d7d5f1b5b8d7e4d5 e6d5d1e2 9 3 1058365700011429 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5e2c4f8e7e1g1b8c6 d2d3a7a6a2a4e8g8 12 11 3351239006471830 g1f3d7d5a2a3c7c5c2c3c8f5d2d4e7e6c1f4 g8f6b1d2 7 20 1948349302731817 e2e4e7e5g1f3b8c6d1e2f8c5d2d3g8f6c1e3c5b6c2c4 d7d6h2h3f6d7e2d2 8 20 1216547294644393 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1b5b4e2f1d7d6d2d4 f8e7a2a3g8f6d4e5 12 672 3398712342697605 e2e4c7c5b2b3b8c6g1f3g7g6c1b2g8f6e4e5 f6d5b1c3d5c3d2c3 10 0 3851242737790867 c2c4e7e5b2b4f8b4c1b2d7d6e2e3 b4a5g1e2 9 116 4014880785238398 g1f3d7d5e2e3g8f6c2c4e7e6b1c3 c7c5d2d4 9 -6 2278270315824670 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5b1c3b5b4c3d5f8e7 d3d4d7d6d5e7d8e7 12 -609 3508920683253072 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c8d7e1g1g8f6b5c3 f8e7d4e5d6e5c3d5 13 535 3192929813172249 e2e4e7e5f1e2g8f6g1f3b8c6b1c3d7d5e2b5d5d4 c3e2d8d6 9 -27 1409078707130719 d2d4d7d5g2g3c7c5f1g2c5d4g1f3g8f6e1g1 e7e6f3d4 8 3 4182346657493790 e2e4c7c5g1f3d7d6f3g5g8f6f1b5c8d7b5d7 d8d7d2d3 10 23 2090007413023206 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5g6b1c3 g8e7d2d3e8g8g1h1 12 549 4232779072619273 e2e4c7c5b1c3b8c6g1f3g7g6d2d4c5d4f3d4 g8f6f2f4f8g7e4e5 8 -45 2575098693203061 g1f3e7e6b1c3 d7d5e2e4 9 -13 1944898834388966 d2d4d7d5e1d2g8f6c2c3e7e5d4e5 f6g4d2e1 10 69 3050120360335426 d2d4d7d5a2a4c8f5c1f4e7e6e2e3 f8e7g1f3 8 0 17178736850176 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5d7d6d2d4c8e6 f1e1f7f6a2a4e6f7 13 -609 2989996090950282 e2e4c7c5d1h5d7d6f1c4g7g6h5e2b8c6g1f3 g8f6d2d3 9 22 1871712294030551 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4c6e5d4e5 b5b4a2a4d7d6c1f4 13 536 2709254273258274 e2e4c7c6f1b5c6b5g1f3d7d5 e4d5g8f6d1e2a7a6 13 -620 2985439208272798 d2d4d7d5c1f4e7e6g1f3f8d6 e2e3d6f4e3f4g8f6 9 16 1271242712804988 e2e4c7c5g1f3d7d6a2a3g8f6b1c3a7a6d2d4c5d4f3d4 g7g6f1e2f8g7e1g1 11 -17 3415443074206688 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3d7d6c1e3f8e7d1e2e8g8 g2g4e6e5d4f5c8f5 9 91 2937760706915120 d2d4d7d6g1f3g8f6c2c4e7e6b1c3 d6d5c1g5b8d7c4d5 9 -59 3595412066274039 d2d4d7d5c2c4e7e6d1d3c7c5g1f3g8f6e2e3 c5d4e3d4 10 44 956540991764932 e2e4e7e6e1e2d7d5e4d5e6d5e2e1 g8f6d2d4 11 101 4257113271542960 d2d4g8f6a2a3d7d5g1f3e7e6c2c4d5c4d1a4 b8d7a4c4c7c5b1c3 11 24 1983140880226760 e2e4e7e5a2a3g8f6b1c3d7d5e4d5f6d5d2d4 b8c6g1f3 9 42 1909393846095312 e2e4e7e6a2a3d7d5e4d5e6d5g1f3g8f6d2d4 f8d6f1d3e8g8e1g1 8 7 3851962998437841 d2d4g8f6d1d2d7d5e2e3c7c5g1f3b8c6f1b5e7e6 e1g1c8d7 6 -35 2736005190267575 e2e4e7e5g1f3b8c6f3d4e5d4f1c4g8f6e1g1f8e7c4b3e8g8e4e5f6e8 f2f4d7d6d2d3c6a5 13 -707 190847983617844 d2d4g8f6b1c3d7d5g1f3e7e6c1g5f8e7 e2e3e8g8g5h4c7c5 9 -7 3719851212713555 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5b1c3d7d6c1g5 h7h6g5f6 8 23 1684935646513871 d2d4g8f6c2c4e7e6c1f4f8b4b1d2c7c5a2a3b4d2d1d2c5d4 g1f3d7d6 8 20 2567816371155230 d2d4g8f6c1f4e7e6e2e3d7d5c2c4c7c5b1c3b8c6g1f3 c5d4f3d4f8b4f1e2 9 -18 1333389218941942 e2e4e7e6f2f3c7c5b1c3b8c6 f3f4d7d5g1f3d5d4 8 -57 2724476587540532 e2e4e7e6g2g3d7d5e4e5c7c5c2c3d5d4d2d3d4c3 b2c3b8c6 9 18 3162459665266010 e2e4c7c5g1f3d7d6h2h4c8g4c2c3g8f6 d1b3d8d7 7 -1 121527412929272 e2e4e7e6g1e2d7d5e4d5e6d5g2g3g8f6 d2d4h7h5 8 -23 213810833408882 e2e4c7c5b1a3d7d6g2g3b8c6f1g2g7g6g1e2f8g7 e1g1e7e5 8 7 868608751575336 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5c4d5e6d5g1e2f8e8e1g1 b4f8h2h3 8 -20 134650662581127 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5d8g1h1 g8f6f2f4e8g8f4e5 13 527 1281466115919411 d2d4d7d5c2c4e7e6g2g4c7c5f1g2d5c4g1f3g8f6e1g1 b8c6d4c5 8 40 3793664665269618 d2d4d7d5c2c4e7e6d1a4c8d7a4c2c7c5d4c5b8a6g1f3 a6c5c4d5 8 49 2593277064682015 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5c4c7c6c4b3 d4b3a2b3d7d5e4d5 12 722 3115827136685706 d2d4d7d5b2b4e7e5d4e5f8b4c1d2d8e7g1f3b8c6 d2b4e7b4 8 -71 536073444203751 e2e4c7c5g1f3d7d6f1b5b8d7d2d4c5d4d1d4e7e5d4d3g8f6c2c4 f8e7b5d7 10 -21 2557404995292354 e2e4c7c6b2b4e7e5d2d4d7d5a2a3d5e4d4e5d8d1 e1d1a7a5 9 -41 834141744527425 d2d4g8f6c1e3e7e6g2g3c7c5g1f3d7d5d4c5 b8d7b2b4 9 4 1588877590357639 g1f3d7d5d2d3g8f6g2g3c7c5 f1g2b8c6 8 -7 483312891282382 e2e4e7e6d2d3d7d5b1d2f8e7 g1e2c7c5 8 1 904546030475203 d2d4d7d5c2c4e7e6g2g4c7c5f1g2 d5c4d4c5 10 78 2083902557623699 d2d4g8f6b2b3d7d5c1a3c8g4h2h3g4h5 c2c4e7e6a3f8e8f8 10 -7 3468309063768161 d2d4d7d5g2g3c7c5g1f3c5d4 f1g2g8f6 8 -4 1269155803694461 e2e4c7c6g1f3d7d5e4e5c8g4d2d4e7e6c2c3 c6c5f1b5b8c6e1g1 10 -14 2612328076243175 d2d4g8f6b1d2c7c5e2e3c5d4e3d4 g7g6f1d3 9 -4 651158402600182 e2e4c7c5f1e2b8c6g1f3g8f6b1c3e7e6d2d4d7d5e4d5e6d5 e1g1c5d4 8 32 4079899939475245 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3e8g8 d2d3d7d6 9 -34 527220853237929 d2d4g8f6d1d3d7d5e2e3c7c5 c2c3b8c6 7 -47 4102038904982003 e2e4c7c6f1b5c6b5g1f3d7d5e4d5g8f6 e1g1f6d5b1c3e7e6 12 -595 2439432815753548 c2c4e7e5d2d4e5d4d1d4b8c6 d4d1g8f6 7 -31 1250609948273229 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4 g8f6g1f3 7 15 1932737946968898 e2e4e7e5d1h5d7d6f1c4g7g6h5f3g8f6d2d3f8g7b1c3 c7c6a2a4a7a5h2h3 7 26 4015230271367175 e2e4c7c5g1f3d7d6b1a3g8f6f1b5c8d7d2d3 d7b5a3b5 10 0 3790152748160308 e2e4e7e5f2f3g8f6d2d4e5d4d1d4b8c6d4f2d7d5b1c3 f8b4c1d2 8 90 886395663844359 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4f3e5 d8e7e5d3 9 -35 4104827203406573 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6b1c3f8g7d4c6b7c6e4e5 f6h5f2f4 8 -40 4006591643024414 d2d4g8f6c1h6g7h6d1d3 d7d5b1c3b8c6e1c1 13 677 624965494824461 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1a7a5f1e1b7b6c2c3d8d3 d1a4d3d7d2d4c5e7 10 -578 1541714318862497 e2e4c7c6h2h3d7d5e4e5c8f5d2d4e7e6 g1f3c6c5 9 12 2849057502568339 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4c1b2d7d6d2d4 d8e7g1h1b4a5a2a4 13 727 2715085261627437 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5b1c3b5b4c3d5 d7d6d3d4f8e7c2c3 12 606 2840980241136395 d2d4d7d5c2c4e7e6c1e3d5c4d1a4b8d7a4c4a7a6g2g3b7b5 c4c6a8b8 8 -26 4470785291049731 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5 d7d6d2d4c8g4c2c3 12 680 3229295622074875 d2d4d7d5a2a4c8f5c1f4e7e6e2e3f8d6f4d6d8d6 g1f3g8f6 7 -4 3953426803975361 e2e4d7d5e4d5g8f6g1f3d8d5d2d4d5a5 c1d2a5f5 10 122 1446200504191664 g2g4d7d5h2h3e7e5d2d3h7h5 g4h5c8e6 10 -134 1644643829580371 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5b1c3h7h6c1e3c5b4e3d2d7d6e1g1c8g4 h2h3g4f3 9 13 2025855392244461 g1f3d7d5b1a3c7c5c2c3g8f6d2d4c5d4c3d4b8c6 e2e3f6e4 6 -30 59252032155221 e2e4c7c6f1e2d7d5e4e5c6c5c2c3d5d4 d1c2b8c6 7 13 3883888308234376 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3g8f6d2d3f8g7e1g1 e8g8b1d2 9 -32 4418568644072455 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3d8d4g1e2d4d8e2g3f5e4g3e4 e7e6d1e2g8f6c1g5 9 8 2936780615285678 c2c4e7e5f2f4e5f4g1f3f8e7 d1c2b8c6 8 -101 767455749524087 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7f1g2a8b8a2a4e7e6 d2d4c5d4 9 46 4394764583776100 e2e4c7c5g1f3d7d6h1g1g8f6b1c3b8c6g1h1c8d7d2d4 c5d4f3d4 11 18 2021741881328245 e2e4e7e5f2f4e5f4g1f3f8e7f1c4 c7c6d2d4 8 26 3549154207699863 d2d4d7d5c1h6g8h6d1d2h6g4b1c3 g7g6h2h3g4f6e1c1 13 759 4014197192572679 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1d4f3d1f3d7d6b2b4 g8f6d2d4f8e7c1b2 12 538 491587326272360 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g8f6f1g2b8c6b1c3f8e7 e1g1a7a6c3d5f6d5 8 14 3418307125923284 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4d8c7 b1c3g8f6 11 45 3148802045661931 d2d4d7d5c2c4e7e6c1h6g8h6b1c3c7c6 c4d5e6d5e2e4f8b4 14 -709 2710527438896381 d2d4d7d5c2c4e7e6f2f4c7c5e2e3f8e7 g1f3g8f6c4d5e6d5 8 -43 2054326204434465 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8f3e5d7d6 e5f3g8f6b1c3b5b4 11 -504 3534636842482173 e2e4e7e5g1f3b8c6g2g4g8f6b1c3f8c5g4g5f6g4 d2d4e5d4 10 -127 3071407101257491 d2d4d7d5f2f4g8f6g1f3c8f5e2e3e7e6c2c4c7c6b1c3 f8b4f1e2 8 41 524639197372061 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6a2a3 a7a6c4a2 8 -9 1453918541974238 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3b8c6g1f3 g7g6e1g1c8f5d3f5 10 -37 3970727833939729 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8c4d5 e6d5e2e4g8f6e4e5 14 601 2916574970512651 e2e4c7c5g2g4d7d5h2h3h7h5g4g5e7e6d2d3 f8d6g1e2g8e7f1g2 10 89 4420219501559986 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6c1f4g8f6e2e3c8f5g1e2b8d7 e2g3f5g6f1d3f8b4 11 16 1605612686946243 e2e4c7c6h2h3d7d5e4e5c8f5g1f3 e7e6d2d4 8 -15 1581895729455495 e2e4c7c5f1a6b8a6g1f3g7g6d2d4 f8g7d4c5a6c5b1c3 13 650 3449238442246649 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6b1d2f6h5d4c5 h5f4e3f4 8 -19 2255878100715064 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6e4d5f6d5e2e1c8e6 c2c4f8b4 7 -145 1265208036809169 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3c6d4f3e5e8g8e1g1d7d6e5f3 c8g4c4e2 12 100 2601399522858272 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5f6d5c3e4d8c7 d1h5d5b4 8 35 3419738983886482 d2d4g8f6c2c4e7e6d1a4c7c5e2e3c5d4e3d4f8e7b1c3e8g8 g1f3d7d5 7 -9 3835540518356410 d2d4d7d5c2c4e7e6c1g5d8g5b1c3c7c6 c4d5e6d5e2e4d5e4 13 -631 1772041047748106 g2g3d7d5g1f3c7c5f1g2b8c6 d2d4c5d4f3d4e7e5 10 4 2540541292553391 g2g4d7d5c2c4 d5c4b1a3 9 138 204032615046459 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6d1c2b8d7b2b3f8d6c1b2e8g8 f1d3f8e8 6 24 4238631618671634 d2d4d7d5c2c4e7e6f2f3c7c5c4d5c5d4e2e4f8c5g1e2g8e7 e2d4e6d5 9 -53 3309674359636119 d2d4g8f6c1e3e7e6g1f3f8e7e3f4f6h5f4c1d7d5 g2g3c7c5 6 -26 3912795104553851 d2d4d7d5g1h3c7c5e2e4d5e4d4d5c8h3g2h3f7f5b1c3 e7e5h1g1 8 -17 4061780263409215 c2c4e7e5d1c2g8f6b1c3d7d5c4d5f6d5 g1f3b8c6 7 -16 2743322232453133 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1g8f6 d2d3f6g4h2h3g4f2 13 -674 4340956916216000 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2g8e7f3e5c6e5b2e5 e7g6e5g3d8f6b1c3 12 523 1867638674384643 d2d4d7d5b2b4e7e5d4e5f8b4c2c3b4a5g1f3 b8c6g2g3 9 53 1687610718046538 c2c4e7e5g1h3g8f6b1c3b8c6g2g3 d7d5c4d5 8 36 3301796554972060 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5 a8a6d2d4e5d4f3d4 12 615 2374386261601725 e2e4c7c6d2d3d7d5f2f4d5e4d3e4d8d1e1d1g8f6b1c3e7e5 g1f3f8b4 7 -1 3487517760434655 e2e4c7c5b1c3b8c6g1e2g8f6d2d4c5d4 e2d4e7e5 11 38 2385342215069046 e2e4e7e5g1f3b8c6f3e5c6e5b1c3c7c6 a2a3e5g6d2d4f8e7 11 -321 2611008840920574 e2e4c7c6e1e2d7d5e4d5c8g4 f2f3g4f5 9 -68 2557671340617981 e2e4e7e5e1e2g8f6b1c3f8c5e2e1e8g8g1f3f8e8f1c4 c7c6d2d3 9 110 3429691273526228 d2d4g8f6h2h3d7d5g1f3c7c5e2e3b8c6 c2c4e7e6b1c3f8d6 8 3 671371367657805 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1g8f6e4e5f6d5 c2c4d5c7 9 43 4209391185310262 e2e4c7c5g1f3g7g6c2c3d7d5e4d5d8d5d2d4g8f6b1a3 f8g7a3b5 6 -52 1368550026728653 g1f3d7d5e2e3g8f6d2d4e7e6f1d3c7c5e1g1b8c6b2b3 b7b6f3e5c8b7c1b2 8 -7 3079515926732953 e2e4e7e5e1e2g8f6b1c3f8c5e2e1e8g8 f1e2d7d5d2d3d5d4 10 -110 3333496753792617 d2d4d7d5b1a3e7e6c2c3b8d7c1f4f8a3b2a3g8f6 e2e3c7c5 8 -45 2017954754269146 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1e7e5c2c3g8e7d2d4 c5d4c3d4 9 -13 1175957031021310 d2d4g8f6c2c4e7e6c1g5h7h6g5f6d8f6e2e3c7c5b1c3 c5d4e3d4 10 0 416962413485399 e2e4c7c6d1f3e7e5f3g3d7d6 d2d3f8e7 6 -3 1718640554233901 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6d1e2e8g8c1e3c6d4f3d4e5d4 e3g5c7c6 8 -26 3925896528068947 b2b4e7e5c1b2f8b4b2e5g8f6g1f3d7d5 e2e3e8g8 8 -31 3068110355869687 e2e4e7e5g1f3b8c6b1a3g8f6a3c4f6e4d1e2 d7d5c4e5c6e5f3e5 12 83 1600384971344041 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6b1c3f8g7c1e3 g8f6d4c6 10 -43 3069911108216796 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a6d3d4 c5a7f3e5 9 -25 3562430173103604 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6h2h3f8g7e2e4e8g8f1d3b8d7 c1f4f8e8e1g1c5c4 8 76 1965760671956481 b2b3d7d5c1b2c8g4d2d4 g8f6h2h3g4f5g1f3 10 3 2613639790036044 d2d4d7d5e1d2g8f6c2c3c7c5d2e1b8c6g1f3e7e6c1f4c5d4 c3d4d8b6 8 -142 1119951846733368 e2e4e7e6g1e2d7d5e4d5e6d5g2g3g8f6f1g2f8d6 d2d4e8g8 9 -24 3406029384856010 c2c4e7e5g1f3e5e4f3d4b8c6e2e3 g8f6b1c3 8 -2 603241896451101 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6e1g1f8e7f1e1c8g4a2a4 g8f6h2h3g4h5g2g4 12 569 1299591634491764 d2d4g8f6f2f3d7d5b1c3e7e6e2e4c7c5c1e3c5d4 e3d4d5e4 12 -51 3577946837146276 e2e4c7c5d1e2b8c6d2d3g7g6g2g3f8g7f1g2 e7e5g1f3 8 11 451014725090429 e2e4e7e6d2d3d7d5b1d2f8e7g1f3c7c5g2g3b7b6 e4e5g8h6 9 11 2140393019744761 e2e4e7e5g1f3b8c6a2a4g8f6b1c3f8b4f1b5c6d4c3a2d4f3 d1f3b4d6 8 0 2560098064894964 e2e4c7c5a2a3g7g6g1f3f8g7b1c3 b8c6f1e2g8f6e1g1 10 3 3445787503850615 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3g8f6d2d4 d7d6d4d5c6e7c1g5 12 496 615155444059996 e2e4e7e5g1f3b8c6f1b5a7a6e1e2a6b5h1e1g8f6e2f1f8e7 d2d4d7d6b1c3e5d4 13 -664 227939090058161 d2d4d7d5c2c4c7c6g1f3g8f6e2e3c8f5c4d5 c6d5b1c3 8 -54 1009090335422811 g1f3d7d5g2g3g7g6d2d4f8g7 f1g2g8f6c2c3e8g8 10 10 1087625205623533 c2c4e7e5d1a4g8f6b1c3b8c6 e2e3f8c5 8 -25 2456038836226104 d2d4d7d5b1c3g8f6c1f4c8f5g1f3c7c6 e2e3e7e6 10 4 61287767381048 e2e4c7c5a2a3g7g6g1f3f8g7b1c3b8c6f1b5c6d4 e1g1g8f6 8 -19 1350162326500634 d2d4g8f6b2b4d7d5e2e3c8f5g1f3e7e6 a2a3f8e7 8 -24 545825605347390 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3c8f5d1b3d8b6g5f6b6b3a2b3 g7f6g1e2 10 -33 639997216840807 e2e4c7c6h2h4d7d5e4e5d5d4g1f3c8g4f1e2 e7e6h4h5b8d7 10 11 979959167036864 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3d7d5e4d5f6d5f3g5 h7h6g5e4 9 114 3518085958005384 e2e4c7c6b2b3d7d5e4e5c8f5d2d4e7e6 g1f3g8e7 9 -6 1415213044388795 b2b3d7d5c1b2c8g4g2g3b8c6d2d4d8d7f1g2e8c8 h2h3g4f5 9 12 3693347702726864 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5e2e3f6h5f4g5c7c6h2h3 h7h6g5h4b8d7g2g4 10 12 174670224516486 e2e4c7c5h2h3g7g6g1f3f8g7c2c3 g8f6e4e5 10 -25 4291528836340102 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5g8e7d2d4d7d6 c1g5d8d7d4e5e7d5 9 -499 3621398264441027 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6f1d3b8d7b1c3f8d6 e1g1e8g8h2h3f8e8 9 34 2661157315575193 g2g4d7d5h2h3e7e5d2d3 h7h5g4h5c8e6f1g2 10 140 3336740445181041 d2d4g8f6c1d2c7c5d4c5e7e5d2e3f6g4 d1d2g4e3d2e3b8c6 12 -34 4124506470296013 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3f8d6 e1g1e8g8c2c4c8g4 11 49 3165034470912534 d2d4d7d5a2a3c7c6b1c3g8f6g1f3c8f5f3h4e7e6 h4f5e6f5 8 3 4379885039687376 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1f4d5c4 e2e4c8g4f1c4g4f3 9 55 89292441533475 e2e4e7e6g2g3d7d5e4e5c7c5c2c3 b8c6d2d4 8 1 1253647668559661 e2e4c7c6f2f3d7d5d2d4e7e6b1c3f8e7 c1e3g8f6 9 23 171050385895755 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2d7d6h2h3f8g7 d2d3e8g8g2g4h7h6 8 -33 1194194769480012 d2d4g8f6c2c4e7e6g1h3d7d5e2e3c7c5c4d5f6d5d4c5f8c5 b1c3e8g8 8 -36 2244915095652023 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1d3c8f5d3f5 a5f5f3e5 9 -54 2171558244672534 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6 e4d5f6d5 12 -131 2524343520732907 e2e4c7c5g1f3d7d6f1d3g7g6e1g1g8f6d3b5c8d7b5d7d8d7f1e1 e7e5d2d3 7 -9 1952464962692948 e2e4c7c5g1f3g7g6c2c3d7d5 e4d5d8d5d2d4g8f6 9 45 3007490668014548 e2e4c7c6h2h4d7d5e4e5d5d4g1f3c8g4f1e2d8d5f3d4 d5g2h1f1 10 39 715999657408411 e2e4c7c5g2g4d7d5h2h3h7h5g4g5 e7e6d2d3 9 84 4140700683049309 g1f3d7d5b1c3d5d4c3e4f7f5 e4g3g8f6e2e3d4e3 11 6 3118854649031803 g1f3d7d5b2b4g8f6a2a3 e7e6e2e3 8 20 1299399967950034 e2e4e7e6a2a4d7d5e4e5c7c5c2c3 g8e7g1f3 8 -4 3394413746557431 e2e4c7c6f1d3d7d5b1c3e7e5g1f3f8d6e4d5g8f6 d5c6b8c6 10 16 3407046816059173 d2d4g8f6g2g3d7d5g1f3c7c5d4c5 b8c6c2c4d5d4f1g2 10 -4 3623048584810262 c2c4e7e5f2f3d8h4g2g3h4c4b1c3g8f6 e2e4c4e6 8 -156 4411651791343361 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3b5b4c3d5d7d6 d2d4c8g4c2c3g4h5 13 -598 3174376570463149 c2c4e7e5d1a4g8f6b1c3b8c6g1f3f8e7e2e3 e8g8d2d4e5d4e3d4 10 24 2312930466836583 d2d4d7d5a2a4c8f5c2c3c7c6g1f3e7e6 g2g3g8f6 10 -6 1515123101633361 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5 e4d5f6d5f1b5d5c3 12 -84 3136697570529413 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c8g4d4d5 c6d4f1e2 12 -29 701426820211674 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6b1c3d7d6e1g1c8g4f1e1 h7h5h2h3g4f3d1f3 12 558 2464293594201175 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1c7c6 d2d4e5d4c3d4c5d4 14 -577 2414555986955806 e2e4c7c5f1b5a7a6b5e2b8c6g1f3g8f6 b1c3e7e6 6 -17 1672085390721384 d2d4d7d5e2e4d5e4b1c3g8f6 f2f3e4f3g1f3c8f5 9 -59 4010343579835281 e2e4c7c5b1c3b8c6g1f3g7g6 d2d4c5d4f3d4f8g7 13 53 4290580778504154 g2g3e7e5c2c4c7c6g1f3 e5e4f3d4d7d5c4d5 10 2 490430141001875 e2e4e7e6g2g4d7d5d2d3b8c6f1g2d5e4d3e4d8d1 e1d1f8c5 9 -83 3190112905661849 d2d4d7d5c1f4e7e6g1f3f8d6e2e3g8f6b1d2 e8g8c2c3c7c5f3e5 10 -22 1798171902527191 e2e4e7e5g1f3b8c6f3h4d8h4b1c3f8c5g2g3h4d8 c3d5c5d6f1c4g8f6 13 -616 2398251770687160 g1f3d7d5g2g3g8f6f1g2g7g6c2c4c7c6d2d4f8g7e1g1e8g8b2b3f6e4 c1b2c6c5 9 18 3907841658779986 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3d7d6d2d3 c6a5a2a4a5c4d3c4 9 28 4173302131335070 e2e4c7c5g1f3d7d6f3g5g8f6f1b5c8d7 b5d7d8d7 8 -26 463463179406312 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3f6g4d1g4 c6d4g4d1 8 -39 1505395318436207 d2d4d7d5c2c4e7e5d4e5g8e7b1c3c8e6c4d5e7d5e2e4 d5c3d1d8e8d8b2c3 11 -47 2629269949864646 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3e7e5d4b3c8e6d1d2 b7b5e1c1 8 -28 3797157308303813 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5h4f3f8e7e1g1b5b4d2d4d7d6 c2c3g8f6d4d5c6b8 14 -666 3309496393130320 e2e4c7c6f1b5c6b5g1f3d7d5e4d5g8f6e1g1f6d5b1c3 d5c3b2c3e7e6d1e2 14 606 3350124398945609 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6d2d4g8f6 c3d5f8e7e1g1h7h6 12 -519 197691903794872 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4c1b2d7d6d2d4c8g4 d4e5g4f3 11 -633 583732134110060 a2a4e7e5e2e4g8f6g1f3 f6e4d2d3 9 39 4171853148128976 e2e4c7c6d2d4d7d5e4d5c6d5f1d3g8f6h2h3e7e6g1f3f8d6e1g1b8c6 f1e1c6b4 9 37 3092250672043562 e2e4c7c6f2f3d7d5d2d4e7e6b1c3f8e7c1e3d8b6c3a4 b6c7a4c3 8 -31 2365331997691615 e2e4c7c5b2b3b8c6f1b5c6d4 a2a4e7e6g1f3g8e7 10 1 4163594898120157 e2e4c7c6d1g4d7d5g4h4d5e4h4e4g8f6e4e2e7e5 e2e5c8e6 6 -72 1544468703065128 e2e4c7c6g2g3d7d5e4e5c6c5c2c3c8f5d2d4b8c6 f1h3f5h3 8 0 586127093063696 c2c4e7e5g2g3g8f6f1g2c7c6g1f3e5e4f3d4 d7d5d2d3 10 5 4335241841025645 g1f3d7d5c2c3c7c5d2d4e7e6c1f4f8d6 f4d6d8d6e2e3g8f6 10 6 2953606911278695 e2e4d7d5e4d5d8d5b1c3d5d6d2d4g8f6g1f3c7c6h2h3 c8f5g2g4 11 -87 2980966540969942 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3f6g4c4f7e8f7f3g5f7g8d1g4c6d4 h1g1d7d5 6 -141 1859897131677224 e2e4e7e6g1f3d7d5e4d5e6d5d2d4g8f6f1d3c7c5 e1g1c5c4 8 18 3929265131600253 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6g1f3g8f6c1f4 f6h5f4d2 8 -7 1295480541194695 e2e4g8f6e4e5f6d5c2c4d5b6g1f3d7d6 e5d6e7d6d2d4g7g6 10 67 881417571415526 e2e4b8c6d2d4d7d5e4d5d8d5g1f3 c8g4f1e2d5d7d4d5 10 -64 2703826697971022 e2e4c7c5e1e2g8f6b1c3e7e6e2e1b8c6 f2f4d7d5 8 -55 1316907707874607 e2e4e7e5g1f3b8c6b2b3f8c5f1b5c6d4 f3d4d8h4 9 -2 1467860101717321 c2c4e7e5b1a3g8f6d2d3f8b4c1d2b4a3b2a3 e8g8e2e4d7d6g1e2 10 53 2385342685202176 e2e4c7c5g2g4d7d5h2h3h7h5 g4g5e7e6e4d5e6d5 9 -86 2515505301211452 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d3e4g6b1c3c5b6d3d4 b6d4c4d3g6f6c3d5 13 613 1773656043346671 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g7g6d2d3b8c6 c4d5c8d7d5c6d7c6 14 -628 3314060864518806 d2d4f7f5c1g5h7h6g5h4g7g5e2e3f8g7h4g3 g8f6b1c3 8 -36 3943533209707806 e2e4e7e6a2a4d7d5e4d5e6d5d2d4g8f6g1f3f8d6f1d3e8g8 e1g1c8g4 9 -11 2739826903285896 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3d7d6 b3b5g8f6d2d4f6d7 12 -640 2728832267160982 e2e4c7c6g1e2d7d5e4d5c6d5d2d4b8c6b1d2g8f6c2c3e7e6 d2f3f8d6e2g3e8g8 11 3 3038020250274887 e2e4c7c5g1f3d7d6f3g5g8f6b1c3e7e6g5f3f8e7 d2d4c5d4 9 -17 115566609729157 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6g1f3e8g8f1e2 d8e7e1g1f8e8b1c3 10 126 1574827571751027 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6h2h3f8g7e2e4 e8g8f1d3 8 -83 3570684057734224 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5c1e3c5e3f2e3 b7b5c4b3e8g8e1g1 10 10 2642758735999912 e2e4c7c5g1f3d7d6e1e2g8f6b1c3c8g4e2e1 a7a6h2h3 8 13 1268231989793926 e2e4c7c5d1e2b8c6d2d3g7g6g2g3 d7d5f1g2 6 7 3272677004948464 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3e8g8h2h3c6a5c4b3d7d5 b3d5f6d5 10 -92 1805611237863127 d2d4g8f6c2c4g7g6g2g3c7c6f1g2d7d5c4d5c6d5g1f3f8g7b1c3 e8g8f3e5 9 -9 3263629993832445 e2e4c7c5a2a3g7g6g1f3f8g7 d2d4c5d4 9 -4 2461257082713001 d2d4d7d5g2g3c7c5f1g2c5d4g1f3g8f6 e1g1e7e6 9 5 2368176103733083 d2d4g8f6g1f3g7g6c1f4f8g7b1d2f6h5f4e5f7f6e5g3d7d6 e2e4e8g8 6 -16 3488927456434694 d2d4d7d5e1d2g8f6d2e1g7g6 g1f3c7c5 7 -48 3453200782471592 e2e4e7e6f2f4d7d5b1c3d5e4c3e4b7b6f1b5 c8d7b5d3 8 2 4321242593101463 d2d4d7d5a2a3c7c6e2e3c8f5c2c4e7e6d1b3d8b6b3b6 a7b6g1f3g8f6f1e2 10 10 4396910456741040 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3h7h6b1c3 d7d6e1g1 8 -3 4304108717294383 b1a3e7e5g2g3d7d5d2d3 g8f6g1f3 6 55 180058512878254 e2e4e7e5g1f3b8c6f1c4f8c5c4b5a7a6b5a4g8e7f3e5c6e5d2d4 b7b5a4b3 6 -23 3913931672351590 c2c4e7e5a2a3g8f6b1c3d7d5c4d5f6d5g1f3d5c3 b2c3b8c6 10 -1 1540252508771834 e2e4c7c5d2d3b8c6g2g3g8f6c2c4g7g6 h2h3a8b8f1g2d7d6 10 -1 3015696938405403 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6c2c3h7h6b1d2a7a5 d2f1e8g8 8 9 159590149159295 g1h3e7e5d2d4e5d4d1d4b8c6d4d2g8f6 g2g3d7d5f1g2f6e4 9 -42 1673011756790657 h2h3e7e5e2e4g8f6g1f3f6e4d2d3 e4f6f3e5d8e7d1e2 8 16 2811094628982975 d2d4g8f6c2c4c7c5d4d5b7b5c4b5a7a6b5a6e7e6b1c3 e6d5c3d5 7 -39 3622346053830961 e2e4e7e5g1f3b8c6f1c4f8c5g2g4g8f6d2d3f6g4c4f7e8f7f3g5f7g8 d1g4c6d4 8 -162 3928893148182727 d2d4d7d5c2c3e7e6c1f4f8d6f4d6c7d6b1d2g8f6 e2e3b8c6f1d3e6e5 9 -13 2191183181584573 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6d2d3e8g8e1g1 d7d6c2c3 9 58 435458908270612 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3f8e7e1g1g8f6c3b5 d7d6h2h3e8g8b5c3 13 602 2286461744318231 e2e4g8f6e4e5f6d5c2c4d5b6g1f3d7d6d2d4g7g6 b1c3f8g7e5d6c7d6 10 64 3658850407884985 e2e4c7c5g1f3d7d6b2b3g8f6b1c3 g7g6f1b5c8d7e1g1 9 -11 2286964348705755 e2e4e7e5g1f3b8c6f3g1g8f6d2d3d7d5 e4d5f6d5g1f3c8e6 10 -107 3732311151014166 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3a7a5c1g5h7h6 g5h4c6d4f3d4c5d4 10 -6 1417311034414530 d2d4g8f6a2a3d7d5g1f3e7e6e2e3c7c5f1e2c5d4e3d4f8d6 e1g1a7a6e2d3h7h6 10 8 4030880645280718 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5f3e5 e7e6e2e3f8b4f1c4 9 -10 3081210906542657 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6d2d3a7a6e1g1 e8g8c1b2 10 13 1204767658420006 d2d4g8f6c2c4e7e6d1d2d7d5e2e3f8e7g1f3e8g8f1d3c7c5 b2b3b7b6 7 -27 1966343596179418 d2d4d7d5b2b4e7e5d4e5f8b4c1d2d8e7 b1c3d5d4 8 -77 4022373510736506 d2d4d7d5c2c4e7e6b1a3g8f6e2e3c7c5 g1f3b8c6 8 -36 2860310022062991 e2e4e7e6b1a3d7d5e4d5e6d5c2c3f8a3d1a4 b8c6a4a3 11 33 803142599417764 e2e4e7e5g1f3b8c6f1b5a7a6c2c3a6b5d1b3d7d6d2d4f8e7b3b5d8d7 e1d1g8f6b1d2e5d4 12 -638 1220748244249936 d2d4g8f6c1d2c7c5e2e3c5d4 e3d4b8c6 9 -7 58458435657368 e2e3d7d5c2c4e7e6d2d4f8b4b1c3 c7c5c4d5e6d5f1b5 9 -27 164019768893990 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6b1c3 e8g8d3c4 10 63 736555728350207 d2d4g8f6c1d2c7c5d4c5e7e5 c2c4f8c5 8 -11 4086561460582477 e2e4e7e5g1f3b8c6e1e2d7d5d2d3g8f6e4d5f6d5e2e1 c8f5b1c3d5c3b2c3 9 136 3992857330350789 e2e4e7e5b2b3g8f6b1c3f8c5 c1b2e8g8d1f3b8c6 9 -44 975399799604212 e2e4e7e6d1g4d7d5e4d5e6d5g4d1d5d4g1f3g8f6 f1c4d8e7 8 -36 2752339022612521 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3g7g6b1c3b8c6c4d5 f6d5f1c4d5b6c4b3 13 -29 695695224400803 e2e4e7e5g1f3b8c6f1b5a7a6d1e2a6b5b1c3b5b4c3b5d7d6e1g1 f8e7d2d4c8g4f1d1 13 607 33702825598423 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3d7d6d2d4g8f6c3b5f8e7 d4e5c6e5f3e5d6e5 13 -555 1739993243302639 d2d4d7d5b1c3g8f6c1f4c8f5e2e3c7c6f1d3e7e6 g1f3b8d7h2h3f8e7 10 2 4496788882997650 g1f3d7d5h1g1c7c5e2e3d8c7 c2c4e7e5 9 -35 2835360058989861 e2e4e7e5c2c4f8c5g1f3b8c6b1c3 d7d6d2d3 9 29 3109511004983237 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3d7d5e4d5 f6d5h2h3e8g8f1h1 12 94 324450457126047 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4 b8c6g1f3g8f6c1b2 9 36 890678746466111 e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6e5d6e7d6b1c3b8c6g1f3 f8e7f1e2e8g8b2b3 9 -60 1395337745802678 e2e4e7e6f2f3c7c5b1c3b8c6f3f4d7d5 f1b5c8d7g1f3g8e7 11 -52 435822161447638 d2d4g8f6g2g4f6g4e2e4d7d6h2h3 g4f6b1c3 9 65 2866931181762254 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7c2c4e4f6 h2h3d5c4 8 37 862983465617780 e2e4c7c5g1f3d7d6f3e5d6e5d1h5d8c7b1c3 b8c6c3d5 12 659 3327547098682944 d2d4g8f6b2b4d7d5e2e3c8f5f1d3f5g6c1b2e7e6 a2a3a7a5 8 -44 3148275802276649 e2e4c7c5g1f3g7g6c2c3d7d6d2d4d8c7 d4c5d6c5 8 73 4035071386973086 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5d2d4c6e5d4e5d7d6b1c3 c7c6c1f4b5b4c3e2 13 533 4335262928406763 c2c4e7e5c4c5f8c5e2e3b8c6a2a3a7a5g1f3d8e7 b1c3g8f6 9 -218 3091948800551280 e2e4e7e6a2a3d7d5e4d5e6d5g1f3g8f6d2d4c8e6f1d3 h7h6b1d2 9 -4 3501424801431469 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5c2c3b5a4c3d4e5d4e1g1 c7c5d2d3g8e7c1g5 12 647 2038039180329023 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3d7d5e4d5f6d5 e1g1d5b6c1g5 8 -37 2205134277585013 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d2d4 d8h4e1g1h4e4c2c3 9 346 3296295644262337 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4f3e5b8c6g2c6 b7c6e5c6 9 -29 3404651857001453 d2d4d7d5a2a4c8f5c2c3c7c6g1f3e7e6b1d2h7h6 b2b4a7a5 7 -20 1983599496716502 g1h3e7e5d2d4e5d4d1d4b8c6d4d2g8f6g2g3 f8c5f1g2 8 40 4386216080477459 e2e4c7c6c2c3d7d5e4e5c8f5d2d4e7e6b1d2c6c5 f1b5b8d7 6 10 3907271225864110 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6b1c3d7d6 e4f5e8g8 8 -9 4259664639749112 d2d4d7d5c2c4e7e6g1h3c7c5d4c5f8c5g2g3g8f6 f1g2b8c6c4d5e6d5 9 -19 1737645697289328 e2e4e7e5h2h3g8f6b1c3b8c6g1f3f8b4f1b5 e8g8e1g1 8 8 3161823283784108 e2e4e7e5h2h4g8f6b1c3f8c5g1f3 d8e7d2d3 7 25 4493684677097789 e2e4e7e5f2f3g8f6d2d4e5d4d1d4b8c6d4f2d7d5 c1d2c6b4 9 -90 553757941647306 b2b4e7e5a2a3d7d5c1b2b8d7e2e3 a7a5g1f3a5b4a3b4 11 23 3654672694681338 e2e4c7c5f1a6b8a6g1f3g7g6d2d4f8g7 d4c5a6c5e1g1b7b6 13 -633 2155574166682143 e2e4c7c5g1f3d7d6f1c4g8f6b1c3e7e6 d2d4c5d4 6 20 3344713008559571 d2d4d7d5f2f3e7e6b1c3c7c5e2e4c5d4d1d4b8c6 f1b5c8d7 8 -70 3348406787211581 e2e4e7e5g2g4d7d5d2d3d5e4h2h3 h7h5g4g5 11 168 1048811786611144 d2d4g8f6c1g5d7d5e2e3c7c5g5f6g7f6d4c5 e7e6b2b4 8 -17 1365776099813313 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6g1f3c5d4 e3d4b7b6f3e5f8e7 11 4 1755615142707095 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5g6 c3b5e8d8b5c3f7f5 13 -661 1743912132921575 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6 e4f5e5e4 9 -72 619200588916240 c2c4e7e5b2b4f8b4c1b2d7d6e2e3g8f6f1e2c8f5g1f3 b8d7e1g1e8g8h2h3 9 107 2131780515764343 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4g2g3h4d8 f1g2c7c6d2d3g8f6 12 -606 307889230563602 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6 b1c3f6d5 6 -21 3753690971880715 e2e4e7e6d1f3c7c5b2b3b8c6c1b2g8f6 e4e5f6d5 8 -34 1886077145444432 d2d4d7d5c1f4e7e6g1f3f8d6e2e3g8f6 c2c3d6f4e3f4e8g8 9 18 102379493406597 g1f3d7d5f3g1e7e5e2e3g8f6d2d4 b8d7g1f3e5e4f3d2 10 77 401879114526897 d2d4g8f6b1c3d7d5g1f3e7e6e2e3f8e7f1d3c7c5 b2b3b7b6 9 -6 489888451137643 g1f3d7d5b1c3d5d4c3e4f7f5e4g3b8c6 e2e3d4e3 9 20 3127553047072360 d2d4g8f6d1d3d7d5c2c4 c7c5c4d5 9 45 1320941704753543 e2e4c7c5g1e2g8f6b1c3d7d5c3d5f6d5e4d5 d8d5d2d4 8 -20 4404379072983055 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3e8g8h2h3c6a5 d1e2a5c4d3c4b7b5 9 -114 160120489398323 c2c4e7e5b1a3g8f6d2d3f8b4c1d2b4a3b2a3e8g8e2e4 d7d6g1e2 9 53 1214566963949345 e2e4e7e5f2f4e5f4g1f3g8f6f1c4 f6e4b1c3 9 115 2320169203940000 d2d4g8f6g1h3d7d5h3g5c7c5e2e3b8c6f1b5d8c7 e1g1a7a6b5c6c7c6 7 -46 812554542518505 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3a7a5b1c3d7d6e1g1e8g8c1g5 h7h6g5h4 9 -8 4138800202287338 d2d4d7d5c2c3e7e6c1f4g8f6 b1d2f6h5 8 18 1434399579134368 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3g7g6c1f4f8g7f1c4b8c6 h2h3e8g8e1g1a7a6 10 74 3440554147187851 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3e8g8e1g1d7d5 e4d5c6d5c1g5h7h6 10 0 2940581375339724 e2e4c7c6g1h3d7d5b1c3d5d4 c3e2e7e5h3g1g8f6 11 -62 2015097216720729 d2d4g8f6c2c4e7e6d1b3d7d5g1f3f8e7e2e3e8g8f1e2c7c5 c4d5e6d5d4c5c8e6 10 -6 3695823451878332 e2e4e7e5g1f3b8c6f1a6b7a6b1c3d7d6d2d4c8d7e1g1g8f6 c3d5h7h6b2b4f8e7 12 -534 1400428930836294 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3d7d6d2d4c8g4c3b5f8e7 d4e5d6e5d1d8e7d8 13 -596 2184800631190487 h2h3e7e5e2e4g8f6g1f3 b8c6b1c3 9 32 2874816038035605 e2e4c7c6d1e2c6c5g2g3b8c6g1f3 e7e5b1c3d7d6c3d5 10 -17 2814202797049718 d2d4d7d5c1g5b8c6g1f3f7f6g5h4g7g5 h4g3g5g4 10 -8 2579880015129801 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7 f1e2f8b4a2a4g8e7 9 20 274901292953846 c2c4e7e5c4c5f8c5e2e3 b8c6g1f3 11 219 2148299567590197 d2d4g8f6c2c4e7e6b1c3f8b4a2a3b4c3b2c3d7d5 g1f3d5c4d1a4b8d7 9 7 4089953837888911 e2e4e7e5f2f3g8f6d2d4e5d4 d1d4b8c6 8 -57 2218871545303813 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5c4c7c6c4b3d7d5e4d5c6d5 e1g1g8f6f1e1d4c6 13 -679 3625157857344796 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6c1f4f8g7f3d2b8a6h2h3 e8g8e2e4 7 -43 3623396526122800 e2e4c7c6d2d4d7d5b1c3d5e4c3e4g8f6e4f6e7f6f1c4f8e7 c2c3b8d7d1f3d7b6 9 19 2085905050069213 c2c4e7e5g2g4d7d5c4d5d8d5g1f3c8g4b1c3d5d6 c3b5d6c5 7 -71 1372107879175001 d2d4f7f5c1g5g7g6b1c3f8g7d1d2b8c6 e2e3h7h6 7 46 2024084793550529 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3e8g8e1g1 d7d5e4e5 7 -2 682010943745988 e2e4c7c5d1g4g8f6g4h4 b8c6g1f3h7h6 11 97 2755950399515698 g1f3d7d5h2h4c7c5e2e3b8c6d2d4c8g4c2c4e7e6c4d5 e6d5b1c3 9 42 2814630252468925 g1f3d7d5f3g1e7e5c2c3f8d6 d2d4e5e4 8 -104 1071684175495457 e2e4c7c6g2g4d7d5d2d4d5e4h2h3g7g6 b1c3h7h5g4h5h8h5 9 -42 3329734676305650 e2e4e7e6f1e2d7d5e4d5e6d5g1f3 g8f6d2d4f8d6e1g1 10 -2 2749961725934101 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4f8b4 b1c3b8c6 8 -26 171984609404128 e2e4c7c5g1f3d7d6h2h4c8g4d2d4c5d4d1d4b8c6 d4a4g8f6 9 14 597995510975299 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3g7g6b1c3b8c6 c1e3f8g7 8 24 278898689174596 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6d4c5e7e6c2c4f8c5 f1e2e8g8e1g1d8e7 10 2 1183915827351587 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5f1e2d7d6 e1g1e8g8 7 8 1791099110788833 g1f3d7d5d2d4e7e6c2c4d5c4 e2e3f8b4 8 25 1997714523461476 e2e4c7c5c2c3g8f6e4e5f6d5g1f3d7d6d2d4c5d4c3d4d6e5 f3e5b8c6 8 30 691229339780019 b2b3d7d5c1b2c8g4g1f3e7e6e2e3g8f6 c2c4c7c6h2h3g4f5 8 17 2492223522248146 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7d1g4d8a5c1d2e8f8 h2h4h7h5g4g5b8c6 10 103 4085735225768301 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1f4 c7c5d4c5 8 -7 3837438783088297 e2e4c7c5h2h4b8c6g1f3g8f6b1c3e7e5 f1c4f8e7 8 5 1079377365113944 e2e4c7c6d1h5g8f6h5e2e7e5d2d4 e5d4e4e5f6d5g1f3 9 25 2519026687457184 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3d7d5 e4d5f6d5 9 -31 2670686515018561 c2c4c7c5g1f3g8f6b1c3b8c6d2d4c5d4f3d4d8b6e2e3 g7g6f1e2f8g7h2h3 8 -22 3098152981471110 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5b1c3d7d6d2d4c8g4d4d5 c6b8d1e2b5b4e2b5 13 810 950796166016568 e2e4e7e6f1e2d7d5e4d5e6d5 d2d4f8d6 12 3 1709786955740597 e2e4e7e5g1f3b8c6f1c4f8c5h1g1g8f6d2d3c6a5b1c3 d7d6g1h1 9 51 3440206273082229 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6c2c3c5a7a2a4d7d6 b2b4e8g8 6 6 3049860529399721 e2e4c7c6f1b5c6b5g1f3d7d5e4d5g8f6e1g1 d8d5f1e1d5d8d2d4 12 561 1750394411452965 d2d4d7d5c2c4e7e6h2h4c7c5e2e3b8c6 b1c3g8f6g1f3d5c4 9 -28 1789337309620754 e2e4e7e5g1f3b8c6f1b5a7a6b2b3a6b5c1b2d7d6b1c3b5b4 c3d5c8d7d2d4 13 -617 4227881703160237 e2e4e7e6g1e2d7d5e4d5e6d5d2d4 b8c6g2g3 9 21 3765933992383366 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5e4d5f6d5f1b5d5c3 b2c3c8g4h2h3g4h5 8 -21 481831806861673 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5e6d5 e2e4c7c6e4d5f8e7 13 -698 1489125755303523 e2e4e7e6b1c3d7d5d2d4g8f6e4e5f6d7 c3e2a7a5 9 38 3364803680237527 e2e4c7c6f1d3d7d5b1c3e7e5 e4d5c6d5 9 -7 2096712922046318 e2e4e7e5g1f3b8c6h2h4g8f6b1c3d7d5e4d5f6d5 f1b5d5c3b2c3c8g4 8 -15 2313536828952428 c2c4e7e5h2h4g8f6d2d3c7c6 g1f3h7h6e2e4d7d5 8 -42 4414374611801151 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6e1g1e8g8d2d3f8e8 b1c3h7h6 8 11 3056921232663712 e2e4c7c5e1e2g8f6b1c3e7e6e2e1 b8c6f1b5 9 58 2548628426266707 e2e4e7e5a2a4g8f6b1c3f8b4c3d5f6d5e4d5e8g8 d1h5b4e7f1d3g7g6 9 -33 2199900853756060 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6h2h3f8g7 g1f3a7a6 10 69 4078774183823886 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6d2d3b8c6e3d4 e5d4f1e2 9 16 3230943726145517 d2d4d7d5g2g4c8g4c2c4e7e6f1g2b8c6 b1c3g8e7d1a4d5c4 9 -157 1551879093745269 e2e4e7e6c2c4d7d5e4d5e6d5c4d5 g8f6b1c3c7c6g1f3 7 -16 3956884122210224 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1 d4f3d1f3c7c6b1c3 14 577 1536064721907429 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5h7h6f1e1f8e7d2d4d7d6 a2a3g8f6d5f6e7f6 12 -646 3848707017381202 d2d4g8f6c1g5d7d5e2e3c7c5g5f6g7f6 f1b5c8d7 6 28 71519095057013 c2c4e7e5b1a3g8f6d2d3f8b4c1d2b4a3b2a3e8g8 e2e3d7d5c4d5f6d5 8 -48 3206303760605160 e2e4e7e6f1c4d7d5e4d5e6d5c4b3 g8f6g1f3d8e7d1e2 10 27 1419214067108412 d2d4g8f6c2c4e7e6g1h3d7d5c4d5e6d5 b1c3c7c5c1g5f8e7 11 -33 3352411369218624 d2d4g8f6h2h4d7d5c1f4c7c5c2c3e7e6 e2e3d8b6d1b3 7 -22 1197922462307195 d2d4g8f6c1g5d7d5g1f3f6e4g5h4f7f6 f3d2e4d6h4g3e7e6 9 21 2767695584080048 e2e4c7c5g1f3d7d6b1c3e7e5f1c4f8e7d2d3g8f6h2h3 b8c6f3h2c8e6h2g4 7 -25 2484452363239666 e2e4c7c5b2b4c5b4a2a3e7e5g1f3 b8c6c1b2 10 28 3783972274036470 e2e4c7c5g1f3d7d6h2h3g8f6b1c3a7a6d2d4c5d4f3d4e7e6 f1d3f8e7 8 36 2061729140577585 d2d4g8f6d4d5e7e6d5e6f7e6e2e3 b8c6g1f3 8 34 268179800434553 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5g2g4f5e4g1f3e7e6c1d2e4c6 h1g1b8d7 6 64 2158703086321704 e2e4e7e6b2b3d7d5c1b2b8c6e4d5e6d5f1b5 c8d7g1f3d8e7d1e2 9 8 2085744813123983 e2e4e7e6f1e2d7d5e4d5e6d5g1f3g8f6 d2d4f8d6 10 8 4399224424221546 e2e4c7c5h2h4b8c6g1f3g8f6b1c3e7e5f1c4f6e4c3e4 d7d5c4b5d5e4f3e5 10 48 3516231278471329 e2e4e7e6b2b3d7d5c1b2b8c6e4d5 e6d5g1f3 10 -4 509100304264905 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6d1c2b8d7b2b3f8d6c1b2e8g8f1d3 b7b6e1g1 8 -25 3201131584095397 e2e4e7e5g1f3b8c6h1g1f8c5f1c4g8e7 b1c3e8g8 8 -46 1908364125202815 g1f3d7d5a2a3c7c5e2e3b8c6f1b5e7e6d2d4 g8f6c2c4 7 9 3259889607917560 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5f1b5f6e4 f3e5d8f6 8 48 1777190390898341 e2e4c7c5d2d3b8c6g2g3g8f6c2c4g7g6f1g2 f8g7g1e2d7d6b1c3 9 2 4215727195770572 e2e4e7e5g1f3b8c6e1e2d7d5d2d3c8g4e2e1d5e4d3e4d8d1 e1d1e8c8 9 -101 1326268141327603 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3b8c6d4b5d7d6c1f4e6e5 f4g5a7a6 9 41 3420542720699908 d2d4d7d5c2c4e7e6c1h6g8h6b1c3g7g6c4d5e6d5d1d2 f8g7h2h4e8g8g1f3 13 654 2711541042123241 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1e7e5c2c3g8e7 d2d4c5d4c3d4e5d4 11 28 1874389783245724 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3f6g4d2d4e5d4c3a4 c5b4c2c3 10 96 1726619698859303 e2e4e7e6a2a3d7d5e4d5e6d5g1f3g8f6 d2d4c7c5f1b5c8d7 9 -10 1550937281645065 e2e4e7e5g2g3d7d5d2d3d5e4d3e4d8d1e1d1g8f6 f2f3f8c5 7 -52 1559663415674389 e2e4c7c5h2h4b8c6g1f3g8f6 e4e5f6g4 8 -21 4162995654641013 e2e4c7c5d2d4c5d4g1f3e7e5c2c3g8f6c3d4f6e4 a2a3b8c6 7 -15 3881660436220552 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5h4c2c3g8f6 d2d4c5e7b1d2h4h5 13 -500 306302910867092 d2d4d7d5c1h6g8h6b1c3e7e6 g1f3c7c6e2e4f8e7 13 -760 1364607699379722 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6g1f3c5d4e3d4f8b4c1d2b4d2 d1d2e8g8b1c3b7b6 9 -10 1579028521261538 d2d4g8f6c1e3e7e6g1f3f8e7 e3g5e8g8 7 -19 138847985725516 e2e4c7c5g1f3d7d6f1e2g8f6b1c3e7e5 e2c4f8e7 8 9 692279946505298 g1f3d7d5c2c3c7c5d2d4e7e6e2e3f8d6 c3c4g8f6 8 -2 730599693265948 e2e4e7e5g1f3b8c6b2b4f8b4c2c3b4a5f1b5 g8f6e1g1 10 158 3983909980602620 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5a4b3 g8f6d2d3f8e7e1g1 12 701 2616628284061064 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5c2c4g8f6b1c3f5e4c3e4 d7d5e4f6g7f6f3h4 13 100 4217391350465868 e2e4e7e5g1f3b8c6f1c4g8f6d2d3f8c5e1g1d7d6c2c3a7a6b1d2c5a7b2b4h7h6a2a4e8g8 h2h3c6e7f1e1e7g6 10 9 1907349044645698 d2d4g8f6a2a3d7d5g1f3e7e6e2e3c7c5 c2c4c5d4e3d4d5c4 12 -4 661590060162205 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6d1a4c8d7 a4b3d8c7 9 63 4111888376888171 e2e4e7e6c2c3d7d5e4e5d5d4g1f3b8c6f1d3g8e7e1g1 f7f5f1e1 7 -3 1317123282270414 e2e4c7c5a2a3g7g6g1f3f8g7b1c3b8c6f1b5 c6d4e1g1 8 17 2783781740914132 b1a3e7e5g2g3d7d5d2d3f8b4c1d2b4a3 b2a3g8f6 8 -85 164578449419852 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d5e4d5d8d5 e1g1f8d6f1e1g8e7 12 -442 1444308350974773 c2c4e7e5b1a3g8f6d2d3d7d5c4d5d8d5 e2e4d5d8 9 -21 1919910860532799 e2e4c7c5g1f3d7d6b2b3g8f6e4e5d6e5 f3e5d8d4 7 -35 1890470366110010 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4e1g1d4e6d1e2d8e7c2c3 c7c6c4e6e7e6d2d4 13 640 1066699904715799 e2e4e7e5g1f3b8c6f1b5a7a6h2h4a6b5b1c3b5b4c3d5d7d6d2d4c8g4 d1d3g8e7a2a4 12 -603 2320629835068375 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7f1e1e8g8d3e4d5e4 e1e4c8f5 8 42 2926133584800761 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1d7d6c2c4e8g8b1c3d8e8 f1e1e7e5 9 57 1569803610840600 d2d4f7f5g2g3g8f6f1g2d7d5g1h3e7e6c2c4 b8c6c4d5 9 -49 4302991960822810 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4c1b2 d7d6d2d4f7f6d4e5 13 629 1904184800393857 e2e4e7e5d1g4g8f6g4e2f8c5g1f3 e8g8e2c4b7b6b2b4 10 105 601907147649298 e2e4c7c6b2b3d7d5e4d5c6d5g1f3b8c6 f1b5c8g4 8 -4 4290635444495011 e2e4e7e5g1e2g8f6b1c3d7d5e4d5 f6d5c3d5 10 25 4334896586179527 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7f1e1e8g8d3e4 d5e4e1e4 9 -29 1263544889228035 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8c4d5e6d5g1f3f8d6 e2e4d5e4f3e5g8f6 12 -562 2122410680175179 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6f1c4f6d5g1f3 d8e7c4e2 8 10 1854833078120119 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5d7d6d2d4c8e6g1h1 g7g6c2c3 12 600 1716132435225702 d2d4g8f6f2f4d7d5g1f3c8f5c2c4 e7e6e2e3 8 47 3984703711055724 e2e4e7e5f1e2g8f6g1f3b8c6b1c3d7d5e2b5 d5d4f3e5 8 51 470880353035528 g1f3d7d5c2c4d5d4e2e3c7c5b2b4c5b4f3d4e7e5 d4f3e5e4 8 -10 1307825439416576 e2e4c7c5f2f4e7e6g1f3d7d5 f1b5c8d7 11 2 3405027802919235 e2e4e7e6b1a3d7d5e4d5e6d5c2c3f8a3 d1a4b8c6 8 -24 1449804695251230 e2e4e7e5g1f3g8f6f3e5d7d6e5f3f6e4d2d4d6d5f1d3b8c6e1g1f8e7f1e1 e8g8b1c3e4c3b2c3 9 -49 1849354127662302 e2e4c7c5a2a4b8c6f1b5g8f6d2d3e7e5 g1f3d7d6 8 36 4126683907170214 c2c4e7e5b2b3g8f6c1b2b8c6a2a3d7d5 c4d5f6d5 10 -28 660920906061779 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1f4d5c4e2e4f6h5f4e5 c8g4e5g7 8 -68 2815337283214609 e2e4e7e6b1c3d7d5d2d4g8f6e4e5f6d7f2f4c7c5c3e2 b8c6g1f3 8 -9 2931696011787058 d2d4d7d5c2c4e7e6f2f3c7c5c4d5c5d4e2e4f8c5g1e2g8e7e2d4 d8b6d5d6 8 78 3965842620009617 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5h7h6 d2d4d7d6f1e1g8f6 13 -657 3544730430658541 e2e4d7d5e4d5d8d5b1c3d5d8d2d4g8f6g1f3e7e6f1d3 c7c5c1f4 10 -63 2801068063517220 d2d4d7d5e1d2g8f6c2c3c7c5d2e1b8c6 g1f3c5d4 8 -90 565892503515708 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8g1f3g8f6g2g3d5c4 e2e4f8b4f1c4b4c3 13 -665 2862833251248560 c2c4e7e5b1c3g8f6g1f3b8c6e2e3f8b4d1c2e8g8 c3d5f8e8f1d3e5e4 8 11 903816636605698 g2g3d7d5f1g2e7e5d2d4e5d4d1d4g8f6 g1f3b8c6d4d1c8f5 11 -15 2688855283019670 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5g5f3b5b4e1g1d7d6f1e1c6d4f3d4 e5d4c2c3f8e7c3d4 14 653 4415953812501944 g1f3d7d5h2h4c7c5e2e3b8c6d2d4c8g4 c2c4c5d4 7 -56 3453459606155865 g1f3d7d5g2g3g7g6d2d4f8g7f1g2g8f6e1g1 e8g8c2c4 8 -14 85639830227848 e2e4c7c5g1f3g7g6c2c3d7d5e4d5 d8d5b1a3g8f6f1c4 10 -52 2357056622690305 e2e4c7c5f1a6b8a6g1f3d7d6e1g1e7e5c2c3f8e7 d2d4g8f6d4e5d6e5 14 -623 380883969958914 c2c4e7e5d1c2g8f6b1c3b8c6e2e3 d7d5c4d5f6d5g1f3 11 28 82568464212254 e2e4c7c5e4e5b8c6g1f3d8c7b1a3 c6e5a3b5 10 49 2168909834635595 e2e4e7e5g1f3b8c6f1c4f8c5b2b3g8f6d2d3a7a6e1g1e8g8a2a4d7d5 e4d5f6d5f1e1c8g4 10 -45 3440629296058119 e2e4c7c5g1f3d7d6f3d4c5d4c2c3e7e6c3d4d6d5 e4d5e6d5f1d3b8c6 13 -616 2251601935103233 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4c2c3d4e6e1g1c7c6a2a4c5e7 d2d4e5d4c3d4d7d5 13 -633 933226238630239 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5b1c3b5b4 c3b5d7d6d3d4f8e7 13 -624 3321833165350934 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5h4f3d7d6e1g1c8d7 b1c3b5b4c3d5g8f6 13 -647 4113644939843464 e2e4e7e6g1f3d7d5e4e5c7c5 c2c3b8c6d2d4d8b6 8 30 140093684060716 d2d4d7d5c2c4e7e6g2g3d5c4f1g2c7c5g1f3b8c6b1a3c5d4 a3c4g8f6 10 -24 3015339863547525 e2e4g8f6e4e5f6d5d2d4d7d6c2c4d5b6e5d6e7d6b1c3b8c6 f1d3c6d4 8 71 3318068199846197 e2e3d7d5c2c4e7e6d2d4f8b4b1c3g8f6 c1d2c7c5 7 27 3366973058340006 e2e4e7e6f1d3d7d5e4d5e6d5g1f3f8d6 e1g1g8e7 8 -7 524886470051740 e2e4c7c5d1f3b8c6c2c3g8f6f1b5d8b6b1a3c6e5 f3g3e5g6 8 4 4036290961193325 e2e4c7c5g1f3d7d6b1c3e7e5f1c4h7h6 d2d3g8f6 6 32 4139417108171431 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3e8g8e1g1d7d5e4d5 c6d5c1g5 7 -34 26278063249155 d2d4g8f6g2g4f6g4e2e4d7d5h2h3g4f6e4e5f6d7 c2c4e7e6 8 -51 4379102725841627 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5d7d6g1h1 c6e7d5e7f8e7d2d4 12 688 1419234818645025 d2d4g8f6c2c4e7e6c1g5h7h6g5f6d8f6 b1c3f8b4 7 -15 754219071299255 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3c5c4d3e2f8b4c2c3 b4d6b2b3c4b3a2b3 10 -31 3615999701208066 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d5e4d5d8d5e1g1 b5b4d2d4c8e6f1e1 13 493 2287812610907853 d2d4d7d5h2h3c7c5e2e3g8f6g1f3e7e6 f1e2b7b6 6 -6 780254361455622 e2e4e7e6d1h5d7d5d2d3b8c6h5e2e6e5 e4d5d8d5b1c3d5a5 8 -50 3296746537348184 e2e4e7e5g1f3b8c6f1b5a7a6c2c4a6b5c4b5c6d4e1g1g8e7 f3d4e5d4d2d3d7d5 12 -496 2374488474737057 e2e4c7c6d2d4d7d5e4e5c8f5b1c3e7e6g1f3b8d7f1d3g8e7c3e2 f5d3d1d3 9 -28 4090294727602713 d2d4d7d5c2c4e7e5d4e5d5d4g1f3b8c6g2g3g8e7f1g2e7g6h2h4 f8e7e1g1e8g8e2e3 10 -28 252719145403249 e2e4e7e6a2a4d7d5e4e5c7c5c2c3b8c6d2d4 g8e7g1f3 10 -1 2072548026311254 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3c8f5 d1f3f5g6g5f6d8f6 9 43 2739288571497143 d2d4g8f6g1f3g7g6c1f4f8g7b1d2d7d6e2e4e8g8f1e2c7c5d4c5 f6h5f4e3 8 -15 3738005877497582 d2d4g8f6c2c4e7e6d1b3d7d5g1f3c7c5e2e3 b8c6b3c2 8 26 1767173697487687 e2e4e7e6d1g4d7d5e4d5e6d5g4d1g8f6g1f3 f8d6d2d4 9 61 3986390229114690 d2d4g8f6e2e4f6e4g1f3g7g6 f1d3e4f6 10 -82 3558501277088146 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c5d4f3d4g7g6f2f3c6d4 d1d4f8g7 11 -9 4240207260003542 d2d4g8f6g1h3d7d5h3f4c7c5e2e3 b8c6f1b5c8f5e1g1 9 44 1108273953530799 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4c3d5f8e7d2d4 d7d6f1h1h7h6c1e3 13 630 525573689427515 e2e4e7e6h2h3c7c5g1f3b8c6b1c3f8e7 f1b5c6d4 9 12 1500603788824063 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6d1f3 f7f6f3h5 9 -22 2331088892554424 g1f3d7d5b2b3c8g4e2e3e7e5 h2h3g4f3 9 15 2599670494450511 e2e4c7c5d1g4g8f6g4e2b8c6d2d3g7g6 b1c3d7d5 6 -86 1392676575893497 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3c6a5f3e5a5c4d3c4f6e4d1d5e8g8 d5e4d7d6c1e3c5e3 11 -59 851934432245194 e2e4c7c5a2a4b8c6f1b5g7g6 g1f3f8g7 9 13 3097054894509591 e2e4e7e5g1f3b8c6f1c4f8c5c4f1g8f6b1c3f6g4d2d4e5d4c3a4c5b4c1d2 d8e7f1e2 8 102 2092886508075311 e2e4e7e6h2h4d7d5e4e5c7c5g1f3b8c6c2c3d5d4d2d3 g8e7h4h5 8 7 2595470888022362 e2e4c7c5g1f3d7d6f1d3g7g6e1g1g8f6d3b5c8d7b5d7d8d7 e4e5d6e5 9 -8 2195976322933262 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1g8f6c2c3f6e4b2b4c5e7b4b5 c6b8d2d4f7f5f3e5 13 681 189506922270114 e2e4e7e6d1e2c7c5g1f3b8c6c2c3g8f6g2g3 d7d5e4d5d8d5f1g2 9 -27 205009751932421 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5c4c7c6c4b3d7d5e4d5 g8f6d5c6d4c6e1g1 13 677 2642702256728702 d2d4g8f6c2c4e7e6g1h3d7d5c4d5e6d5g2g3f8b4b1c3e8g8 f1g2c7c5 7 -20 3330287312666733 d2d4d7d5d1d3c7c5d4c5 g8f6e2e4 9 44 2379763468957777 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3f8e7e1g1 g8f6d2d4d7d6c1e3 12 614 4218880090359493 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1g5c7c6 c4d5c6d5 9 31 2768130560994290 d2d4d7d5b1d2g8f6g1f3e7e6e2e3b7b6f1d3c8b7 f3e5f8d6 8 8 2733849579208823 e2e4e7e6f1d3d7d5b1c3 d5e4d3e4 10 20 4268967855312529 e2e4e7e5g1f3b8c6f3h4d8h4b1c3f8c5g2g3h4d8f2f4e5f4c3d5 g8e7c2c3c5d6d2d4 11 583 4154538350760358 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6f1e2g8f6g1f3 c8f5e1g1 9 33 3035495006292302 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6b1c3b5b4c3d5g8f6c1g5 c8e6c2c3f8e7d5e7 12 414 3799819149662159 d2d4g8f6g1f3d7d5c2c4e7e6b1c3a7a6 c1g5d5c4 8 44 1986806117294001 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3f6g4e3g5 h7h6g5h4 9 -48 3327651595258918 d2d4d7d5h2h4c7c5c2c3b8c6g1f3g8f6c1f4d8b6 d1b3c5d4 10 -28 3000008486127807 d2d4d7d5b1d2g8f6g1f3e7e6 e2e3c7c5f1e2b8c6 12 -6 3443179388032825 d2d4g8f6d1d3d7d5c2c4c7c5 c4d5c5d4 9 -46 3303695961216853 d2d4g8f6d1d2d7d5e2e3c7c5g1f3b8c6f1b5a7a6b5c6b7c6 d2e2c5d4e3d4c8f5 9 -34 44046842883558 d2d4g8f6c1h6g7h6b1c3d7d5e2e3 f8g7g1e2e8g8e2g3 13 666 4322511326530069 e2e4e7e5g1f3b8c6f1c4f8c5h1f1g8f6d2d3d7d5e4d5f6d5f1h1e8g8b1c3 d5c3b2c3c8g4a1b1 9 102 1339361774749296 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d3e4g6 b1c3c5b6d3d4d7d6 13 -715 1722310088905242 d2d4g8f6c2c4e7e6g1f3d7d5g2g3f8b4c1d2a7a5 f1g2d5c4 8 17 893162621650523 d2d4d7d5b2b4e7e5d4e5f8b4 c2c3b4a5 8 -48 3450784265920738 d2d4d7d5c2c4e7e6d1d3c7c5g1f3g8f6 e2e3b8c6 9 -35 2388561729799873 e2e4c7c6d1g4d7d5g4h4d5e4 b1c3g8f6 9 -34 3764438200832173 e2e4e7e5g2g4d7d5e4d5d8d5 d1f3d5e6f1b5b8c6 11 -126 4449054842748161 d2d4g8f6c2c4e7e6d1a4c7c5e2e3c5d4e3d4f8e7b1c3e8g8f1e2 d7d5c4d5 9 27 3905040801957597 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4c5b6 e1g1a7a5 7 13 2540415910280400 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6g5f6g7f6b5a3b7b5c3d5 f6f5e4f5 10 -41 3131145284183014 e2e4e7e5d2d4e5d4g1f3f8b4b1d2 c7c5f1c4 6 -4 3259134559894264 c2c4e7e5h2h4g8f6b1c3f8b4 g1f3b4c3b2c3d7d6 7 -17 2832668668276405 d2d4g8f6c2c4e7e6c1f4f8b4b1c3d7d5c4d5f6d5f4d2c7c5c3d5b4d2 d1d2d8d5 11 32 4239597405891660 e2e4e7e5g1f3b8c6f1c4f8c5c4e6d7e6e1g1g8f6 d1e2c5b6d2d3e8f8 12 -700 2837189285999920 g1f3d7d5c2c4d5d4e2e3c7c5b2b4 d4e3f2e3c5b4d2d4 9 -9 477941526533719 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1g8f6d2d4d7d6 a4b5a8a1b5c6f8e7 14 -453 3450972977563613 d2d4g8f6b1a3e7e6g1f3c7c5e2e3d7d5f1e2 c5d4e3d4 7 26 2577957506913531 e2e4c7c5f2f3e7e6g1h3b8c6h3f2 d7d5d2d3g8e7g2g3 10 59 3060029266520270 d2d4d7d5g2g3c7c5g1f3c5d4f1g2g8f6e1g1e7e6f3d4 e6e5d4b3 10 6 3916202860734081 e2e4e7e5g1f3b8c6f1b5a7a6f3g1a6b5b1c3g8f6g1f3b5b4 c3d5f8e7d2d4d7d6 13 -633 484003468397247 e2e4d7d5e4d5g8f6g1f3d8d5d2d4d5a5c2c3 c7c5d4c5 8 -92 2896809406442262 d2d4d7d5a2a3c7c6b1c3g8f6g1f3 c8f5f3h4 8 11 1295874015049288 d2d4g8f6b1d2c7c5e2e3c5d4e3d4g7g6g1f3 d8c7c2c3 8 -22 1641814833852044 e2e4e7e5g1f3b8c6f1c4f8c5c4e2g8f6b1c3d7d5e4d5f6d5e1g1e8g8 c3d5d8d5 8 -25 2526058714665260 c2c4c7c5g1f3g8f6b1c3b8c6d2d4c5d4f3d4d8b6 c1e3f6g4 9 60 3595304682003108 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5b1c3c7c6 a2a4g8f6 8 -18 1305223703546224 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8e1g1f8e8a2a4h7h6c1e3c5e3 f2e3d7d6 9 14 2588413676668425 d2d4d7d5c2c4e7e6a2a3d5c4e2e3b7b5b2b3 c4b3f1b5 6 -14 1678537448729074 e2e4c7c6h2h4d7d5e4e5d5d4 f1c4b7b5c4d3g8h6 8 38 3006228851890020 e2e4e7e6e1e2d7d5d2d3b8c6e2e1 d5e4d3e4d8d1e1d1 12 92 3421624152785470 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5c4 b7b5c4d3a8b8c2c3 13 716 2677636543268261 d2d4d7d5c1h6g8h6b1c3 e7e6e2e4f8e7e4d5 12 718 1169837871159593 d2d4g8f6c2c4e7e6c1f4f8b4b1c3c7c5g1f3 c5d4f3d4 7 13 2606313144303248 e2e4c7c6g1f3d7d5e4e5c8g4d2d4 e7e6f1e2 8 -25 258064923351359 d2d4d7d5g2g4c8g4c2c3e7e6d1b3b8d7c1f4f8d6 f4d6c7d6e2e3g8e7 12 -244 611465761836341 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5e4d5f6d5 f1b5d5c3 10 -87 2079303298881521 g2g3d7d5f1g2e7e5d2d4e5d4d1d4g8f6g1f3f8e7d4d3 c7c5b1c3 10 38 2299459477423548 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7d2d4 c8d7e1g1a8d8c1f4 12 617 3007463200701081 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5b1c3g8f6e1g1f5e4c3e4 d7d5e4f6 10 144 3063729357882630 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6g1f3 f8g7f1e2 10 -86 3786819469360450 e2e4c7c6d1f3e7e5f3g3d7d6f1e2g8f6 d2d3b8a6b1c3a6b4 10 -2 2014139085205924 d2d4g8f6c2c3d7d5g1f3e7e6c1f4 f8d6e2e3 8 -4 2891787594934257 e2e4e7e5g1f3b8c6f1c4f8c5a2a4g8f6d2d3h7h6b1c3d7d6h2h3 e8g8e1g1a7a5c3e2 9 -6 1931875984788190 e2e4e7e5g1f3b8c6f1b5a7a6a2a4a6b5e1g1g8f6 d2d4a8a4b1c3a4a1 13 -472 3294498988241007 d2d4g8f6c2c4e7e6c1f4f8b4b1c3c7c5 e2e3c5d4e3d4d7d5 8 8 3549986755320930 g1f3d7d5g2g4c8g4f1g2b8d7c2c4d5c4d1a4c7c6 a4c4g8f6b1c3e7e5 12 -206 3515686163623383 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6g1f3c5d4e3d4f8b4c1d2 b4d2d1d2 11 10 3396633962657866 e2e4c7c5f2f3e7e6f3f4d7d5d2d3 b7b6g1f3c8b7e4e5 8 36 3372389351157679 d2d4g8f6e2e4f6e4g1f3g7g6f1d3 e4f6c2c4 10 60 3073959275325132 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3d7d6e1g1c8d7c3b5 f8e7c2c4g8f6d2d4 12 637 1321899970360874 e2e4e7e5g1f3b8c6f1c4f8c5b1c3g8f6d2d3a7a6 c3d5h7h6 7 34 865936970724177 e2e4e7e6b2b3d7d5c1b2b8c6f1b5 c8d7e4d5e6d5d1e2 11 7 513422203921874 e2e4c7c5h2h3g7g6f1c4g8f6b1c3b8c6c4b3e7e6 g1f3b7b5e4e5f6h5 10 20 2840684212335974 e2e4c7c5g1f3d7d6d2d4g8f6b1c3c5d4d1d4b8c6f1b5 c8d7d4d1 9 -21 3813391882356466 d2d4d7d5c2c4e7e6c1f4d5c4e2e3b7b5b1c3 a7a6a2a4 6 30 767670585363375 e2e4c7c5g1f3d7d6f3h4g8f6d2d3g7g6g2g3b7b5c2c3 f8g7f1g2 7 20 534066855169989 e2e4e7e5g1f3b8c6f1c4f8c5d2d4c6d4c1e3d8f6 f3g5g8h6 8 1 2719066137367959 e2e4e7e5g1f3b8c6d2d3g8f6g2g3f8c5f1g2a7a5f3e5c6e5 d3d4d7d5 10 48 203721878759560 c2c4c7c5b1c3g8f6g1f3e7e6 e2e4b8c6 10 35 3593691029755413 e2e4c7c5g1f3d7d6f1a6b8a6c2c3c8d7e1g1g8f6 d2d4f6e4f1e1f7f5 12 -665 4186558352082548 e2e4c7c5g1f3g7g6c2c3d7d6d2d4g8f6f1d3c5d4 c3d4c8g4 9 69 2583983385383499 e2e4e7e5e1e2g8f6d2d3d7d5e4d5f6d5e2e1b8c6 g1f3c8f5 10 -131 1067111578184146 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d3 e4g6d3d4c5d4a2a4 13 698 2169624924012720 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3d7d5e4d5f6d5h2h3 d5b6c4b3 8 40 191086996034784 e2e4e7e5b1c3g8f6g1f3b8c6f1b5c6d4f3e5f6e4 c3e4d4b5 7 38 3724776250915227 e2e4c7c6f1d3d7d5g1f3c8g4h2h3g4h5 e4d5c6d5 10 31 1826400814308129 d2d4d7d5c2c4e7e6g1f3g8f6g2g3d5c4d1a4 b8d7f1g2 7 -15 1665307889346092 e2e4c7c5g1f3d7d6b2b3g8f6e4e5d6e5c1b2e5e4f3e5a7a6 d2d3g7g6 10 -50 2779699189248592 d2d4d7d5b1a3e7e6c2c3 c7c5g1f3 9 32 836274588997618 e2e4e7e6a2a4d7d5e4d5e6d5g1f3g8f6d2d4f8d6f1d3 e8g8e1g1 10 8 1903837933494416 d2d4d7d5b1a3e7e6c2c3b8d7c1f4f8a3 b2a3c7c5 10 -38 2849198331196582 e2e4c7c5g1f3d7d6g2g3g8f6b1c3b8c6d2d4c5d4 f3d4g7g6f1g2c6d4 9 24 2618539442935721 d2d4g8f6c2c4e7e6d1b3d7d5g1f3f8e7e2e3e8g8f1e2 b7b6e1g1c8a6f1d1 8 6 2611682158529559 e2e4d7d5e4d5d8d5b1c3d5a5d2d4g8f6g1f3c7c6f1c4c8g4h2h3 g4f3d1f3 10 -68 1795973646821971 e2e4e7e5g1f3b8c6f1b5a7a6b1c3a6b5c3b5d7d6d2d4c6d4 f3d4e5d4c2c3d4d3 12 -473 3693419359549810 e2e4e7e6f1a6b8a6g1f3d7d5e4d5e6d5e1g1f8d6f1e1 g8e7b1a3e8g8a3b5 13 650 4151897596538757 e2e4e7e5g1f3b8c6f3g1g8f6b1c3d7d5e4d5 f6d5f1b5c8e6g1f3 11 89 2073124772168276 d2d4d7d5g2g3c7c5f1g2c5d4g1f3g8f6e1g1h7h6 f3e5b8d7 9 -7 4069098783101519 d2d4d7d5c2c4c7c6g1f3g8f6e2e3e7e6f1d3 b8d7e1g1f8d6b1c3 8 -34 312038872001855 e2e4c7c6c2c3d7d5e4e5c8f5d2d4 e7e6f1e2 9 -19 1086982981734869 d2d4g8f6g1f3g7g6c1f4f8g7b1d2d7d6e2e4 e8g8c2c3b8d7f1c4 8 -20 471453069322653 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6d4c5e7e6c2c4 f8c5b1c3e8g8f1e2 9 -4 3667712065119848 d2d4d7d5c2c4e7e6g2g3d5c4g1f3c7c5d1a4b8c6d4c5f8c5 f1g2d8b6 9 3 1611642460480261 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5g1f3 c5d4f3d4 9 28 2527790026598135 d2d4d7d5c2c4e7e6d1d3c7c5g1f3g8f6e2e3c5d4e3d4d5c4 d3c4b8c6 10 -16 1350653581234294 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5e1g1d7d6a2a4h7h6b1c3 c8g4h2h3 8 24 2221443799264306 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3b5b4c3d5f8e7e1g1d7d6 c2c3c8g4c3b4g4f3 12 -663 4010594680593843 e2e4c7c5d1h5d7d6f1c4g7g6h5e2b8c6g1f3f8g7e1g1 g8f6c4b5 7 20 3859987407115540 d2d4f7f5g2g3e7e6c2c4g8f6f1g2 f8b4c1d2b4d2d1d2 9 -60 3316794026917438 e2e4e7e5g1f3b8c6h2h3g8f6b1c3d7d5e4d5f6d5f1b5 d5c3b2c3 10 9 2237828872593768 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d1h5f7f8h5e5d8e7e5f4g8f6 e4e5d7d6 10 -255 563678197415119 e2e4e7e5d1h5b8c6f1c4g7g6h5f3g8f6g1e2f8g7b1c3e8g8d2d3 d7d6h2h3 7 23 2848401981455313 e2e4c7c5d1g4g8f6g4h4b8c6g1f3e7e5f1c4f8e7 d2d3d7d5 8 -54 2422469519057298 d2d4g8f6c2c4e7e6d1d2d7d5e2e3c7c5g1f3b8c6 b1c3c5d4 9 -15 2598943988206575 e2e4e7e5g1f3b8c6f1c4f8c5g2g3g8f6b1c3c6d4f3e5e8g8 f2f3c7c6 8 -84 4270620861860060 e2e4e7e5g1f3b8c6f1c4f8c5f3g5d8g5e1g1g5d8g1h1g8f6 c4f7e8f7f2f4d7d6 12 -600 917867931209945 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c2c4f8g7c1e3g8f6b1c3c6d4 e3d4e8g8 8 49 1897712393655092 d2d4d7d5b1a3e7e6e2e3c7c5g1f3g8f6c2c4 b8c6f1e2 9 30 204365043071373 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5b1c3b5b4c3d5d7d6g1h1c8e6d2d4c6d4 f3d4e5d4d1d4e6d5 14 -571 2459535038615608 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4c5b6b1d2e8g8a2a4a7a5 b4b5c6e7c4b3c7c6 11 5 1470045866236160 e2e4c7c5g2g3g7g6d2d4c5d4d1d4g8f6b1c3 b8c6d4d1 10 3 3475040495579639 e2e4e7e5g1f3b8c6f1b5a7a6e1g1a6b5d2d4d7d6b1c3b5b4c3d5g8f6c1g5f8e7 d4e5c6e5f3e5d6e5 13 -529 2308250014922088 d2d4d7d5c2c4e7e6e2e4d5e4b1c3f7f5g2g4b8c6c1e3 g8f6h2h3 9 108 2401719699679963 d2d4g8f6c2c4e7e6g1f3d7d5b1c3b8d7d1c2f8e7e2e4d5e4 c3e4f6e4 10 4 4438514189181676 e2e4c7c5b2b3b8c6f1b5c6d4b1c3d4b5c3b5a7a6 b5c3b7b5 10 -11 1676704393744217 d2d4d7d5d1d3c7c5e2e3b8c6g1f3g8f6 c2c3g7g5 6 -50 4124092849353716 e2e4e7e5g1f3b8c6f3e5c6e5b1c3e5g6g2g3g8f6 d1e2c7c6f1g2d7d6 12 -343 2274891638748756 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6e1g1e8g8d2d3f8e8c1e3 c5e3f2e3 10 21 1330643095112170 e2e4c7c5a2a3g7g6g1f3f8g7b1c3b8c6 b2b4d7d6b4c5d6c5 10 -10 2586146719206552 g1f3d7d5e2e3g8f6c2c4 e7e6b1c3c7c5d2d4 11 -19 4212941986337380 e2e4c7c5g1e2g8f6b1c3e7e5e2g3h7h5f1c4h5h4 g3f1h4h3 8 29 1973760568302531 d2d4g8f6d4d5e7e6d5e6f7e6g1f3b8c6c1f4d7d5e2e3 f8d6c2c4d6b4b1c3 8 12 980111143579061 g1f3d7d5f3e5f7f6e5f3e7e5e2e3 e5e4f3g1 8 52 2693816384574175 e2e4e7e5b2b3g8f6b1c3f8c5g1e2 b8c6e2g3d7d5e4d5 9 72 2960435317914674 d2d4f7f5c1g5g7g6b1c3f8g7d1d2b8c6e1c1 h7h6g5e3 9 -17 3359836265830872 d2d4g8f6b2b4d7d5e2e3c8f5g1f3e7e6a2a3a7a5b4b5 b8d7c2c4 8 24 2524320888609463 e2e4e7e5g1f3b8c6f1b5a7a6h2h3a6b5b1c3b5b4c3d5f8e7d2d4 d7d6c2c3b4c3a2a4 13 480 4356047333752371 e2e4e7e6g1f3d7d5e4e5c7c5c2c3d5d4 f1d3b8c6 7 24 2342999552252652 g2g4d7d5c2c4b8c6f1g2d5d4g2c6b7c6 h2h3e7e5 10 -120 3179624030257010 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8f1b5c6d4b5c4 c7c6a2a4g8e7e1g1 13 625 801977691195917 e2e4c7c5h2h3g7g6g1f3f8g7c2c3g8f6e4e5 f6d5d2d4 10 -18 2619651431407591 e2e4c7c5g1f3b8c6f1b5g7g6b5c6d7c6h2h3g8f6d2d3f8g7e1g1f6h5 e4e5f7f6 9 131 262825157838148 e2e4e7e5f2f3g8f6b1c3f8c5 f3f4d7d6 8 -73 536263163238346 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4d8c7b1c3g8f6f2f4 f8b4e4e5 9 -47 1857951118450127 e2e4c7c6f1d3d7d5g1f3c8g4h2h3g4h5e4d5 c6d5g2g4 10 -28 1911221058480321 e2e4e7e5g1f3b8c6f1b5a7a6f3g5a6b5d2d4 c6d4b1c3g8f6c3d5 13 753 2095191006248934 e2e4d7d5e4d5g8f6d2d4f6d5c2c4d5f6g1f3g7g6 f1e2f8g7b1c3e8g8 10 91 2191727624586628 d2d4d7d5c2c4c7c6g1f3g8f6e2e3c8f5c4d5c6d5b1c3e7e6d1b3 d8c7f3h4f5e4f2f3 9 -21 2727199407692102 e2e4c7c6a2a4d7d5e4e5c6c5f1b5 c8d7g1f3 9 -15 4057439895540121 e2e4e7e6a2a4d7d5e4d5e6d5d2d4 g8f6f1d3 9 1 1943592627526422 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6c2c3f8d6f1d3e8g8 e1g1c7c5 9 8 359409457630064 d2d4d7d5c1e3c7c5c2c4g8f6 b1c3c5d4 8 -18 2929559406463002 e2e4e7e5g1f3b8c6f1b5g8f6e1g1f6e4f1e1e4d6f3e5f8e7 b5f1e8g8 7 30 2654063168024785 e2e4e7e5f1a6b8a6g1f3d7d6c2c3 g8e7d2d4e7g6d4e5 12 716 1733667172294410 e2e4c7c5g1f3d7d6d2d4g8f6b1c3 c5d4f3d4a7a6c1e3 10 -40 4380119687053455 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6d2d3e8g8c2c3 d7d5e4d5 10 28 47474947837103 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3d7d5c1d2e8g8 e1g1f8e8 8 0 4239803578359466 g1f3d7d5b2b4g8f6c1b2e7e5f3e5f8b4e2e3e8g8f1e2f8e8 e5f3c7c5 7 -19 3616966227054000 d2d4d7d5a2a4c8f5c2c3c7c6g1f3e7e6b1d2 f8d6e2e3g8f6f3h4 9 15 1550326621311171 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6c1f4g8f6 e2e3f8d6 10 28 543040933317600 c2c4e7e5a2a4g8f6g1f3e5e4 f3d4b8c6e2e3 9 -78 3675542792605121 e2e4e7e5g1f3b8c6f1c4f8c5e1f1g8f6d2d3d7d6h2h3e8g8b1c3c6a5 f1e1a5c4 7 -76 2656607216083612 e2e4e7e5g1f3b8c6f1c4f8c5c4d5g8e7e1g1e8g8 d2d3d7d6 7 -24 1447537603547498 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d2d4c5d4d1d4d7d6b1c3 e5c6d4d1g8f6c1g5 12 346 3252756979405729 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3d7d6e1g1 g8f6d2d4e5d4f3d4 12 688 961521098852000 e2e4e7e6d2d4d7d5e4d5e6d5g1f3g8f6b1c3f8d6c1g5c8e6c3b5d6b4 c2c3b4a5 10 75 2166467059516737 e2e4d7d5e4d5d8d5b1c3d5a5d2d4c8f5g2g4f5e4g1f3 e7e6c1d2 8 -87 1489416814601153 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7c1b2 e8g8f3e5 7 21 263477119607930 e2e4c7c6g2g4d7d5d2d4d5e4h2h3 e7e6c2c4f7f5b1c3 10 103 3770651179173773 e2e4c7c6f1c4d7d5e4d5c6d5c4b5b8c6d2d4c8f5c2c4 g8f6g1f3 7 23 2111403620134152 e2e4e7e6f1a6b8a6g1f3b7b6a2a3 g8e7b1c3e7g6d2d4 12 635 2717641330596212 c2c4e7e5a2a3g8f6b1c3d7d5c4d5f6d5g1f3d5c3b2c3 f8d6e2e4e8g8d2d4 8 6 1260560693332061 e2e4e7e5g1f3b8c6f1b5a7a6b5a6a8a6e1g1 d7d6b1c3c8g4h2h3 12 546 936408346791617 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5d4c5 f8c5e2e3 8 18 3343562874809375 d2d4d7d5c2c4e7e6b1a3g8f6e2e3c7c5g1f3b8c6a3c2f8d6 d4c5d6c5a2a3a7a5 11 -16 3748477560678880 e2e4e7e5g1f3b8c6f1b5a7a6f3e5a6b5e5f3d7d6b1c3b5b4c3d5 f8e7e1g1g8f6d2d4 11 490 2871040327562744 d2d4g8f6f2f4d7d5g1f3c7c5e2e3b8c6f1b5c5d4 f3d4c8d7 7 -41 2263374251236107 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5f8e7e1g1d7d6d2d4e5d4f1e1g8f6 b5d4c6e5d4f5c8f5 12 -562 3871812911821519 e2e4c7c6f1d3d7d5g1f3c8g4h2h3g4h5e4d5c6d5 g2g4h5g6 7 12 1933975452243744 e2e4e7e5g1f3b8c6f1b5a7a6b5c4g8f6d2d3f8c5c1e3c5e3f2e3d7d6 d1d2c8e6c4e6f7e6 9 -1 1074871387660943 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3d7d5e4d5 f6d5h2h3c5a3b2a3 10 31 3983762302055213 e2e4e7e6f2f4d7d5b1c3d5e4c3e4b7b6f1b5c8d7b5d7 d8d7d2d4 9 10 109593248135747 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g8f6b1c3e7e5d4b5d7d6c1g5a7a6b5a3b7b5g5f6g7f6c3d5f8g7 f1d3c6e7 7 46 4140634801862162 d2d4d7d5c1e3c7c5c2c3g8f6b1d2 b8c6g1f3 9 42 253938786812304 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5c1b2 f8b4f3e5c6e5b2e5 12 636 1846328562871610 e2e4c7c5f1d3g7g6g1f3f8g7e1g1 b8c6d3b5 9 2 4243925685292420 d2d4d7d5g1f3g8f6c1f4c7c5e2e3b8c6b1d2f6h5d4c5g7g6f1b5 h5f4e3f4 9 -20 1386749149628069 d2d4g8f6c2c4e7e6g1h3d7d5e2e3c7c5c4d5f6d5d4c5 f8c5e3e4d5b4d1d8 10 31 1302015202479943 e2e4c7c5g1f3d7d6a2a3g8f6b1c3 e7e5f1c4b8c6d2d3 11 -23 1666877352292482 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5f6d5c3e4d8c7f2f4 c7b6c2c4 7 -19 3804259783355553 e2e4e7e6f1b5a7a6b5e2d7d5 e4d5e6d5 9 6 2017596336331920 d2d4g8f6a2a3d7d5g1f3e7e6e2e3c7c5f1e2 d8c7d4c5 8 -2 2218940515672405 e2e4e7e5g1f3b8c6f3h4d8h4b1c3c6d4d2d3c7c6g2g3h4d8f1g2 g8f6c1e3d4e6f2f4 12 633 4279582448911800 e2e4c7c5g1f3g7g6c2c3d7d6d2d4g8f6 d4c5d6c5 9 71 2915259025847429 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6e2e1e7e6g2g3b7b5 d2d4c8b7d4c5f6e4 7 -39 506227924832774 e2e4e7e5d1f3g8f6f1c4c7c6b1c3 b7b5c4b3 9 59 2689289387031443 e2e4c7c5g2g3g7g6f1g2b8c6g1f3f8g7e1g1d7d6c2c3 e7e5a2a4 9 0 2971552918871431 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6f1c4 f8g7a2a4 8 -68 904779200192738 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4b1d2 f6e4e1g1 9 -5 902271685927602 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4d5 c5b6b1c3e5g6d2d4 13 417 1852269285964666 e2e4e7e5f2f3g8f6b1c3 f8c5c3a4 9 67 1823802234786919 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4f8b4 c1d2b4d2 11 -14 3185901614017410 e2e4e7e6f1a6b8a6g1e2b7b6 b1c3h7h5d2d4h5h4 12 -649 2424897922354675 c2c4e7e5d2d4e5d4d1d4g8f6 b1c3b8c6 8 3 2205320907261667 d2d4g8f6c2c3d7d5g1f3e7e6c1f4f8d6e2e3d6f4 e3f4b7b6 8 13 288767301039219 e2e4e7e6d1f3c7c5f3e2g8e7 g2g3d7d5 6 -34 2606838850576266 d2d4g8f6g1f3g7g6c1f4f8g7b1d2f6h5f4e5f7f6 e5g3e8g8e2e3d7d6 9 -1 3624273867389996 d2d4d7d5e2e4d5e4b1c3g8f6f2f3e4f3 g1f3e7e6 9 -44 1996423493927407 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4c7c5b1c3 a7a6e1g1 8 -25 889823902900985 c2c4e7e5g1h3g8f6b1c3b8c6c3d5f6d5 c4d5c6e7e2e4e7g6 11 2 3368650980275131 d2d4g8f6b1d2c7c5e2e3c5d4e3d4g7g6g1f3f8g7 f1d3e8g8e1g1d8c7 8 6 4235075847986354 e2e4c7c5g1f3b8c6f1b5g7g6e1g1f8g7a2a4d7d6d2d4c5d4f3d4c8d7 c1e3g8f6 6 1 1865198652969283 d2d4g8f6c2c4e7e6c1h6g7h6b1c3f8g7e2e4d7d6g1f3b8c6 f1d3e6e5d4d5c6e7 13 -662 3853507613294059 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5 e4d5f6d5 8 -24 568190554747677 d2d4d7d5c1h6g8h6d1d2e7e6b1c3c7c5d4c5f8c5 e2e4d5d4c3a4c5e7 13 -658 3668045030258534 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5 a2a4c7c6b2b3 9 -13 3651785137910169 e2e4c7c5g1f3d7d6f3g5g8f6f1b5 b8c6e1g1 8 11 752909842163498 g1f3d7d5g2g3g7g6d2d4g8f6c2c4 d5c4f1g2 8 -18 3555047383891304 e2e4c7c5g1f3d7d6h2h4c8g4d2d4 c5d4d1d4 9 -16 1584279473253570 h2h3e7e5e2e4g8f6b1c3f8b4g1f3e8g8 f1c4c7c6 8 -17 3480446446284504 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8a2a4 g8f6g1e2 10 8 4427835527545886 e2e4c7c6c2c3d7d5e4e5c8f5d2d4e7e6g1f3b8d7f1e2 f7f6e1g1 7 -29 3910649902986787 e2e4e7e5g1f3b8c6f1e2g8f6b1c3d7d5e4d5f6d5e2b5d5c3 b2c3c8g4 9 -22 1885388784516531 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2g8f6 g1f3h4e4 8 -86 1840512550443994 e2e4c7c5d1h5d7d6f1c4g7g6h5e2 b8c6g1f3 9 24 3373424982021358 e2e4c7c5g1f3d7d6c2c4e7e5d2d3b8c6b1c3g7g6g2g3f8g7 f1g2g8f6a1b1a8b8 10 1 116817747742510 e2e4e7e6e4e5c7c5g1f3g8e7c2c3b8c6b1a3e7g6a3c4 b7b5c4d6 8 34 3187738966977449 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8g2g3f8e7f1g2 h7h5h2h3d7d6e1g1 12 648 3173255314452973 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3c8f5d1b3d8b6g5f6 b6b3a2b3 11 -35 3128372163159327 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6c1f4e6d5 e4d5f6h5 10 83 2521615999348070 e2e4e7e6d1h5d7d5d2d3c7c5h5e2b8c6g1f3 g8f6g2g3 7 37 3779849159396525 d2d4g8f6g1f3g7g6c1f4f8g7b1c3d7d5e2e3f6h5f4g5 c7c6g5h4b8d7f3d2 8 -2 603122960976455 d2d4g8f6c2c3d7d5g1f3e7e6g2g3c7c5f1g2 f8e7e1g1 8 4 4500929726976422 e2e4c7c6g1f3d7d5e4e5c8g4h2h3g4f3 d1f3e7e6 8 10 3059066702711487 e2e4e7e5g1f3b8c6h2h4g8f6b1c3d7d5e4d5f6d5f1b5c8g4 d1e2f7f6e2c4d5f4 7 18 468166867595992 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3h7h5 g4h5d7d5e4d5d8d5 13 -749 3022521920009393 e2e4e7e6b1c3d7d5d2d4g8f6c1g5d5e4c3e4 f8e7g5f6 9 -30 1337137999187959 d2d4d7d5c2c4e7e6f2f3c7c5c4d5e6d5b1c3b8c6e2e3 c5d4e3d4 9 54 1751904373331609 e2e4c7c5g1f3d7d6b2b4c5b4d2d4g8f6f1d3g7g6 e1g1f8g7 9 2 2606396352061398 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1h4e4d2d4e4d4c4f7 e8f7d1h5g7g6h5f3 14 611 2132619241608020 d2d4g8f6c2c4e7e6c1e3d7d5c4d5f6d5e3d2c7c5g1f3c5d4 f3d4f8c5d4b3c5b6 12 -23 1272402785714622 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5b2b3 b8c6b3c4 9 18 1750260768837280 f2f4g8f6g1f3c7c5c2c4e7e6e2e3d7d5c4d5 e6d5f1b5 10 44 2017432540103791 e2e4c7c6b2b3d7d5e4d5c6d5g1f3b8c6f1b5c8g4c1b2 d8b6a2a4e7e6b5c6 8 13 269721594778592 e2e4e7e5g1f3b8c6f1c4f8c5e1g1g8f6d2d3a7a6b1c3 d7d6c3d5 9 -14 1807883702241745 e2e4c7c5c2c3g8f6e4e5f6d5g1f3d7d6d2d4c5d4c3d4 d6e5f3e5b8c6f1c4 9 -13 4334026027713572 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g8f6e1g1 e7e6d2d3b8c6c4b5 12 685 2930128361890231 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5a4b7b5c2c3 b5a4c3d4e5d4d1a4 14 654 847201060721013 e2e4e7e5g1f3b8c6d1e2f8c5d2d3g8f6 c1e3d7d6c2c3d8e7 9 -25 2925118235379783 d2d4g8f6c2c4e7e6e1d2f8b4d2c2d7d5a2a3 b4e7e2e3 10 178 2941696520126043 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3d7d5 e4d5f6d5e1g1c8g4 11 -32 1530611694117299 e2e4c7c6g2g3d7d5e4e5c6c5 c2c3c8f5 7 2 2919668767015860 d2d4c7c5d4d5g8f6b1c3g7g6e2e4d7d6f1c4f8g7g1f3 e8g8a2a4 9 -65 1017515941098034 e2e4c7c5g1f3d7d6b2b4c5b4d2d4g8f6f1d3g7g6a2a3b4a3e4e5 d6e5d4e5f6d7e5e6 11 32 3522480051574935 e2e4e7e5g1f3b8c6f1c4f8c5h2h4g8f6d2d3d7d6c2c3h7h6a2a4a7a5d3d4 c5b6d4d5 9 91 2376920034465034 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a5e1g1 d7d6d3d4c5a7b1a3 9 -24 1272651065784511 d2d4g8f6g2g3d7d5g1f3c7c5d4c5e7e6f1g2 f8c5c2c4 9 -2 422275015590090 d2d4d7d5c2c4e7e6c4d5e6d5b1c3c7c6c1f4g8f6e2e3c8f5g1e2 d8b6c3a4 7 -15 1860222508118487 e2e4e7e5g1f3b8c6f1c4f8c5f3g1d8h4d1e2c6d4g1f3d4e2f3h4e2c1b1c3 c1a2c4a2g8f6h4f5 11 145 817742568311246 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3a7a5e1g1d7d6f1e1e8g8h2h3 h7h6a2a4 6 -17 3231723219663120 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3e8g8e1g1h7h6c4b3f8e8 a3c4d7d5e4d5f6d5 6 -38 1443815954497411 e2e4e7e5g1f3b8c6d2d4e5d4f3d4g8f6d4c6b7c6b1c3f8b4f1d3d7d5c1d2 e8g8e1g1 9 -1 1212749959743009 d2d4d7d5g1h3c7c5e2e4d5e4d4d5c8h3g2h3 g7g6a2a4 10 31 212096176421352 e2e4c7c5f2f4e7e6g1f3b8c6c2c4g8h6b1c3 f8e7d2d4 7 -9 520544691787778 d2d4g8f6c2c4e7e6d1d2d7d5e2e3f8e7 g1f3e8g8f1e2d5c4 9 -22 2812309703556002 b2b4e7e5a2a3d7d5c1b2b8d7e2e3a7a5b4b5 c7c5d2d3g8f6c2c4 9 41 3500246528858300 d2d4d7d5c1f4e7e6g1f3f8d6f4d6c7d6e2e3g8f6f1d3 b8c6c2c4 7 -2 2402347350609112 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8d6d2d4e5d4 f3d4d6e5 9 12 1911749787015988 e2e4e7e5g1f3b8c6f1c4f8c5d1e2g8f6e1g1e8g8d2d3 d7d5e4d5 9 9 2611625880737295 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3f8b4c1d2g8f6g1f3 c7c5e2e3 6 42 790377163076222 e2e4e7e5g1f3b8c6f1b5a7a6a2a3a6b5b1c3f8e7e1g1g8f6c3b5d7d5 e4d5f6d5c2c4d5f6 13 -556 1840251376151390 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4d5c4f1c4f8b4c1d2 b4d2d1d2g8f6g1f3 11 22 2435607207481111 d2d4g8f6c2c4e7e6b1c3f8b4a2a3b4c3 b2c3b7b6c1g5h7h6 9 1 510919995088507 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3d7d6g1e2a8b8a2a4a7a6e1g1b7b5 a4b5a6b5 8 32 1661482482502824 e2e4e7e6c2c3d7d5e4e5d5d4 c3d4g8e7 8 28 875835870337519 d2d4g8f6c2c4e7e6d1c2c7c5e2e3c5d4e3d4f8b4b1c3d7d5 g1f3e8g8c1g5b8c6 11 13 3465705245951202 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d4e5d4c3d4c5b4b1d2f6e4d4d5c6e7 e1g1b4d2f3d2e4f6 10 -8 3580874889568781 d2d4f7f5c1g5h7h6g5h4g7g5e2e3 f8g7h4g3 8 -6 3103181710301293 e2e4e7e5d1h5d7d6f1c4g7g6h5e2d8g5e1f1 g5e7d2d3c7c6 10 28 1921508126481790 d2d4g8f6c2c4g7g6b1c3d7d5c1g5c7c6c4d5 c6d5e2e3 9 -39 147034780550238 e2e4e7e5g1f3b8c6f1b5a7a6g2g3a6b5b1c3d7d6e1g1c8d7 c3b5g8f6c2c4d7g4 12 -645 2429408265010894 e2e4c7c5e1e2g8f6b1c3b8c6e2e1e7e6f1b5c6d4e4e5 f6d5c3d5e6d5a2a4 12 82 1615793646671399 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6e7f3e5e7g6e5d3f8e7b1c3 d7d6c3b5g8f6h2h4 12 500 2423333429067955 e2e4c7c5g1f3d7d6f1d3g7g6e1g1g8f6d3b5c8d7b5d7 d8d7e4e5 10 12 2664246545500324 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4e2e5g6 e1g1c5b6a2a4c7c6 12 -320 1492529280673250 d2d4d7d5c2c4e7e6a2a4c7c5e2e3c5d4e3d4f8b4b1c3g8e7g1f3e8g8 f1e2h7h6 8 -9 3581132571726572 e2e4c7c5g1f3d7d6b1a3g8f6e4e5d6e5f3e5a7a6f1e2e7e6e2f3 a8a7c2c3 8 9 1162394036304664 e2e4c7c6d2d3d7d5g1f3d5e4 d3e4d8d1 9 7 1363572337416105 e2e4e7e5d2d3g8f6g1f3b8c6g2g3f8c5f1g2 e8g8e1g1 9 0 1772777023151098 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5e4g3f5g6g1f3b8d7 h2h4h7h6 7 31 1188331478331305 c2c4e7e5d2d4e5d4d1d4b8c6d4e3f8e7e3d2 g8f6b1c3 9 77 3103132819840638 d2d4d7d5c2c4e7e6d1a4c8d7a4c2c7c5e2e3 b8c6g1f3c5d4e3d4 11 66 1468217780823480 d2d4g8f6c1g5d7d5e2e3 f6e4g5f4 8 -1 4495814701110104 e2e4c7c5f1c4e7e6g1f3g8f6 d1e2b8c6 9 10 3996937397057522 g1f3d7d5e2e4d5e4f3g5c8f5g2g4f5g6 f1g2g8f6 10 -72 2847020692736333 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4e2e5g6d2d4 c5e7b1c3c7c6f2f4 10 322 2891227705575441 g1f3d7d5a2a4c7c5e2e3b8c6f1b5g8f6e1g1d8c7d2d4 e7e6c2c4 8 18 2271223111085980 e2e4c7c5g2g3g7g6f1g2b8c6g1f3 f8g7b1c3 9 -5 4436967290712851 d2d4g8f6c2c4g7g6b1c3d7d5g1f3f8g7c1g5 c7c6c4d5 8 -27 3597190119738806 e2e4e7e5g1f3b8c6f1b5a7a6b5a4g8f6e1g1f8e7f1e1b7b5a4b3e8g8a2a4a8b8b1c3b5b4 c3d5c6a5b3a2f6d5 9 32 888119454052908 e2e4e7e5g1f3b8c6f3g1g8f6d2d3d7d5b1d2c8e6g1f3d8d7 f1e2e8c8c2c3h7h6 10 -82 4315093817035227 d2d4g8f6h2h4d7d5c2c3c7c5g1f3 b8c6d4c5e7e5b2b4 11 46 1956001526448177 e2e4e7e5g1h3d7d5d2d3g8f6 e4d5f6d5h3g5h7h6 10 -103 1315501571035284 d2d4g8f6g1f3g7g6c1f4f8g7e2e3c7c5f1e2d7d6h2h3 d8b6d1c1 9 25 3217459909638240 c2c4e7e5h2h4g8f6b1c3f8b4c3d5f6d5c4d5 c7c6g1f3 10 27 3254774380626601 d2d4g8f6c2c4e7e6d1c2c7c5e2e3c5d4e3d4f8b4b1c3d7d5g1f3 e8g8c1f4 9 -15 747492139187788 e2e4e7e5g1f3b8c6f1b5a7a6f3h4a6b5h4f3f8e7e1g1b5b4 f1e1d7d6c2c3c8g4 12 -687 3705444186493689 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3g7g6c1e3b8c6f2f3f8g7d1d2d6d5d4c6 b7c6e4d5c6d5e1c1 11 -53 96795643505420 e2e4c7c5h2h4b8c6g1f3g7g6h4h5g8f6h5g6 f7g6b1c3 10 -14 177144093046425 e2e4c7c5f1c4e7e6g1f3g8f6b1c3d7d5c4b5 c8d7e4d5f6d5d1e2 10 3 2777699316038446 e2e4b8c6d2d4d7d5e4e5c8f5g1f3e7e6 c2c3f7f6 9 28 2667705811328301 e2e4e7e6d1f3c7c5f3e2g8e7g1f3 d7d5e4d5 8 2 932734043829436 e2e4c7c5g1f3g7g6c2c3d7d6d2d4d8c7c1f4f8g7b1a3a7a6 d4c5c7c5 6 50 2966522645532736 e2e4c7c5g1f3d7d6g2g4c8g4f1e2g8f6 e4e5d6e5 8 -234 2095186103776570 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5c2c4g8f6b1c3f5e4c3e4d7d5 e4f6g7f6f3h4c8e6 12 -90 2345807595093639 e2e4e7e5f1e2g8f6g1f3b8c6b1c3d7d5e4d5 f6d5e2b5d5c3b2c3 11 11 1980609793814784 e2e4e7e5g1f3b8c6f1c4f8c5c4f7e8f7f3e5c6e5d1h5f7f8h5e5d8e7 e5f4e7f7d2d3d7d6 12 -334 721770808774814 b2b3d7d5c1b2c8g4d2d4g8f6 g1f3e7e6 7 -8 4422303590093471 e2e4c7c5g1f3d7d6e1e2g8f6b1c3a7a6e2e1e7e6 d2d4c5d4 8 -22 303709368293919 e2e4c7c5b2b3b8c6f1b5c6d4b1c3d4b5 c3b5a7a6b5c3b7b5 10 -18 3994729605180926 e2e4c7c5g1f3d7d6h2h4c8g4c2c3g8f6d1b3d8c7d2d4 f6e4b1a3 8 31 3260213036933143 g1f3d7d5h1g1c7c5e2e3d8c7d2d4g8f6g1h1e7e6f1e2 b8c6b1d2 8 52 797795881465860 e2e4c7c5g1f3d7d6f3g5g8f6b1c3b8c6f2f4 g7g6f1c4 10 38 1983699560927601 e2e4c7c5h2h3g7g6f1c4d7d6g1f3f8g7e1g1g8f6b1c3 b8c6d2d4c5d4f3d4 9 -14 1528559774023446 d2d4d7d5c2c4e7e6g1f3g8f6g2g3f8e7f1g2e8g8e1g1d5c4f3e5b8c6g2c6b7c6 e5c6d8d7d1a4e7d6 9 37 233691101521918 d2d4d7d5d1d3c7c5e2e3b8c6g1f3g8f6c2c4 c6b4d3b3 8 61 268179531888977 e2e4c7c5f2f3e7e6g1h3b8c6 f1e2d7d5d2d3g8f6 9 -38 2864979728666936 f2f3e7e5b1c3g8f6e2e4d7d5d2d4e5d4 d1d4b8c6 10 -57 3213862770283003 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1e7e5 c2c3d8b6 9 25 3059223984775963 e2e4e7e6b1a3d7d5e4d5e6d5c2c3 g8f6d2d4 6 14 183000534245803 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6b1c3d7d6e4f5e8g8 f1e1g8h8c3e4f6e4 7 -43 2401115083743151 d2d4g8f6c1d2c7c5d4c5e7e5d2e3 f6g4d1d5d7d6b1c3 8 47 2928628406486550 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6d2d3d7d6e1g1h7h6b1c3 a7a5h2h3 10 -5 184216414745178 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7a2a4d7d6d2d3g8f6f1g2 e8g8e1g1a7a6h2h3 9 0 3177877742531929 e2e4e7e6d2d3d7d5b1d2f8e7g1f3c7c5 c2c3b8c6f1e2d8c7 8 1 4060028334374676 e2e4e7e6d2d4d7d5b1c3f8b4e4e5c7c5a2a3b4c3b2c3g8e7h2h4b8c6g1f3d8a5c1d2 c8d7h4h5 10 -48 705733408170079 e2e4c7c5b1c3b8c6g2g3g7g6g1e2f8g7a2a4d7d6d2d3g8f6f1g2c8d7 c3d5f6d5e4d5c6d4 11 -4 2360281442712610 e2e4e7e6f1a6b8a6g1f3b7b6 d2d4f8e7b1c3d7d6 12 -615 3923817879379547 d2d4d7d5c2c4c7c6g1f3g8f6b1c3d5c4a2a4c8f5f3e5b8d7e5c4 d7b6c4e5 8 -25 573196786038702 e2e4e7e5g1f3b8c6f1b5a7a6b2b4a6b5e1g1f8b4c1b2d7d6d2d4e5d4 f3d4g8e7d4f5c8f5 11 -582 4075591404104735 d2d4d7d5c2c4d5c4g1f3g8f6e2e3e7e6f1c4a7a6e1g1c7c5a2a4b8c6 b1c3f8e7d1e2d8c7 9 14 3226966208463876 d2d4d7d6g1f3g8f6c2c4c8f5b1c3c7c6f3h4 f5c8e2e4g7g6h4f3 9 -79 2956954629061694 g1f3d7d5c2c4d5d4b2b4g8f6g2g3 c7c5f1g2c5b4a2a3 9 -9 3257306071759010 g1f3d7d5h2h4c7c5e2e3b8c6 d2d4g8f6 8 -49 950977960590690 e2e4e7e5g1f3b8c6f1c4f8c5f3e5c6e5c4d5c5b6e1g1c7c6d5b3 d7d5e4d5 11 407 2951803942830609 e2e4e7e5g1f3b8c6f1b5a7a6b1a3a6b5a3b5g8f6d2d4d7d6d4e5c6e5 c1f4e5f3d1f3a8a5 13 -456 551140088136960 e2e4c7c5g2g4d7d5d2d3d5e4 b1c3e4d3 8 -123 2913326242298370 d2d4d7d5c2c4e7e6h2h3c7c5e2e3g8f6b1c3b8c6g1f3a7a6a2a3 d5c4f1c4b7b5c4a2 11 12 1719697003468514 d2d4d7d5d1d2g8f6g1f3c7c5e2e3b8c6f1b5 f6e4d2e2a7a6b5c6 8 45 1659662926150373 e2e4c7c5g1f3d7d6c2c4e7e5b1c3b8c6d2d3g7g6f1e2f8g7 a2a3a7a5 8 1 1016012292113775 d2d4g8f6c2c4e7e6d1a4c7c5e2e3c5d4e3d4f8e7 b1c3e8g8 8 -10 1682011690750515 e2e4e7e5g1f3b8c6f1d3g8f6e1g1f8c5f1e1e8g8d3c4c6d4 f3d4d7d5 8 -11 1035713183658004 d2d4g8f6g2g3d7d5g1f3c7c5d4c5e7e6 b2b4a7a5 8 5 1747959829773084 g1f3d7d5a2a4c7c5e2e3e7e6 b2b3a7a6 9 -8 3863058706005676 g1f3d7d5b1c3d5d4c3e4e7e5e2e3 g8f6e4f6d8f6e3d4 9 5 4045107555924228 e2e4e7e6g1e2d7d5e4d5e6d5 g2g3h7h5h2h3 7 -23 1669787138224671 e2e4d7d6d2d4g8f6b1c3g7g6f2f4f8g7f1d3e8g8g1f3c7c5 d4c5d6c5h2h3f6h5 11 63 283246309961474 d2d4d7d5e1d2g8f6d2e1g7g6c2c3c7c5g1f3f8g7 e2e3e8g8 9 -62 2172533299639038 e2e4c7c6f1a6b8a6g1f3d7d5e4d5 c6d5e1g1e7e6f1e1 13 663 1752092480573844 g1f3d7d5b2b4g8f6a2a3c8f5e2e3a7a5b4a5e7e6 c2c4f8d6 7 -11 257190335472389 c2c4e7e5f2f4e5f4g1f3f8e7g2g3 g8f6f1g2d7d5c4d5 11 113 3435130399937241 e2e4c7c5d1e2b8c6d2d3g8f6g2g3d7d5f1g2 c8g4f2f3 6 44 943697317444082 e2e4c7c5g1f3d7d6b2b4c5b4d2d4g8f6f1d3 e7e6c2c3b4c3b1c3 8 14 3203536952432112 e2e4e7e5g1f3b8c6f1b5a7a6f3d4c6d4b5c4c7c6 c2c3d4e6c4e6d7e6 13 -698 729662716366328 d2d4d7d5c1d2c7c5e2e3e7e6c2c4d5c4g1f3g8f6f1c4 a7a6d4c5f8c5c4e2 10 2 1373650345051169 d2d4d7d5c1d2c7c5e2e3c5d4e3d4b8c6f1b5g8f6b1c3 c8f5g1f3 10 32 1279111786935907 d2d4f7f5g2g3g8f6f1g2e7e6g1h3d7d5c2c4f8d6e1g1 e8g8c1g5 7 -50 729098394877957 e2e4e7e5g1f3b8c6f1c4f8c5b1a3g8f6d2d3e8g8e1g1h7h6c4b3 f8e8a3c4 8 31 1792359113580208 g1f3d7d5g2g3g8f6f1g2g7g6c2c4c7c6d2d4f8g7e1g1 d5c4b1c3 9 -1 4040420992791906 e2e4e7e6c2c3d7d5e4e5d5d4g1f3 d4d3d1a4 8 -8 2605549029982253 g1f3d7d5b1c3d5d4c3e4e7e5e2e3g8f6f1b5 c7c6b5d3 9 15 4012802740978301 c2c4e7e5d2d3g8f6g1f3b8c6a2a3d7d5 c4d5f6d5 9 -17 1800687878671286 e2e4c7c5g1f3e7e6d2d4c5d4f3d4b8c6b1c3g8f6d4c6b7c6e4e5f6d5c3e4d8a5 c1d2a5b6 9 71 2716477765562319 e2e4c7c5g1f3b8c6d2d4c5d4f3d4g7g6c1e3g8f6b1c3f8g7f2f3d7d5 f1b5c8d7 9 66 3218418914121885 e2e4e7e5g1f3b8c6f1b5a7a6b5f1d7d5e4d5d8d5 d2d3c8f5 8 -84 1008964147193300 e2e4e7e5g1f3b8c6f1c4f8c5f3d4c6d4e1g1d4e6d1e2d8e7c2c3c5b6 a2a4e6f4e2d1c7c6 13 -565 483583333164586 e2e4e7e5g1f3b8c6f3h4d8h4b1c3f8c5 d1f3c6d4f3d1c7c6 12 -647 1362314752097557 e2e4e7e5g1f3b8c6f1b5a7a6h1f1a6b5b1c3b5b4c3d5 d7d6f1h1g8e7 12 661 424456884818610 a2a3e7e5c2c4g8e7g1f3b8c6d2d4e5e4 f3d2e4e3f2e3d7d5 10 59 1770722282410811 e2e4e7e5g1f3b8c6f1b5a7a6d2d4a6b5d4d5c6b8 f3e5d7d6e5d3f8e7 13 -502 864637412356151 c2c4e7e5f2f4e5f4g1f3f8e7e2e4 f4e3d2d4 8 110 3760839986671640 d2d4d7d5c2c4e7e6e2e3g8f6g1f3f8e7b1c3 e8g8c4d5e6d5 9 -12 229305066829688 e2e4e7e6d2d4d7d5e4e5c7c5c2c3b8c6g1f3c8d7f1e2 g8h6c1h6g7h6e1g1 9 -36 544696895017410 e2e4c7c5b1c3b8c6g2g3g7g6f1g2f8g7d2d3a8b8a2a4d7d6g1e2 e7e6h2h4 8 6 1094462745919496 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3f6g4e3g5h7h6g5h4g7g5h4g3 f8g7f1e2h6h5h2h3 9 -38 3128606676030119 d2d4g8f6f2f3d7d5b1c3e7e6e2e4c7c5c1e3c5d4d1d4 b8c6f1b5 10 59 3841429194947399 g1f3d7d5f3g5e7e5d2d3g8f6 g2g3f8c5 9 -89 3986627092461071 d2d4d7d5c2c4e7e6h2h3c7c5e2e3c5d4e3d4g8f6g1f3 d8c7b1c3 8 -5 1535388180585506 d2d4d7d6g1f3g8f6c2c4c8f5 d1b3b8d7 7 67 3908601542267846 e2e4c7c6d1e2c6c5g2g3b8c6g1f3e7e5b1c3g8f6 c3d5d7d6c2c3f6d5 10 15 1631934201012608 e2e4c7c5g1f3d7d6d2d3e7e5g2g3g8f6f1g2b8c6 b1c3f8e7 8 13 3292854980909463 e2e4c7c5g1f3d7d6e4e5d6e5f3e5a7a6d1f3g8f6b1c3e7e6c3e4 f8e7h2h4b8d7e4f6 9 9 2949850273497039 e2e4e7e5g1f3b8c6a2a3g8f6b1c3d7d5e4d5f6d5 f1b5d5c3 9 -22 3958268298690534 e2e4c7c6f1a6b8a6g1f3d7d6c2c3 g8f6d2d3c8g4 13 739 1711709934117152 e2e4e7e5g1f3b8c6b1c3g8f6f1b5c6d4f3d4e5d4e4e5d4c3e5f6d8f6d2c3 f8e7c1e3 9 -22 2958634699919550 d2d4g8f6c2c4e7e6b1c3f8b4a2a3b4c3b2c3d7d5c4d5e6d5 c1g5h7h6g5h4g7g5 9 8 1683123678979521 e2e4e7e5g1f3b8c6f1b5a7a6g2g4a6b5h2h3 b7b6b1c3b5b4c3d5 12 756 4247071797256593 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6f1c4f6d5 g1f3d8e7 8 -4 540900567236225 e2e4e7e6b1a3d7d5e4d5f8a3b2a3e6d5 g1f3g8f6 7 -20 3777701003134252 e2e4c7c6d2d3d7d5g1f3d5e4d3e4d8d1e1d1 g8f6f3d2 8 -18 3115873005049638 e2e4e7e5b1a3g8f6a3c4b8c6g1f3d7d5e4d5d8d5c4e3 d5d7d2d3 8 61 839411366257295 e2e4e7e6g2g3d7d5e4e5c7c5c2c3d5d4d2d3d4c3b2c3 d8c7g1f3 6 -35 1368391938686541 d2d4d7d5c2c4e7e6a2a4c7c5e2e3g8f6 c4d5f6d5 9 -23 1017699750277594 g1f3d7d5h1g1c7c5e2e3d8c7d2d4g8f6g1h1 c8g4h2h3g4f3d1f3 10 49 2488464332616034 e2e4e7e5g2g4d7d5d2d3d5e4h2h3e4d3 f1d3h7h5g4g5f8d6 12 -155 2970715469014832 e2e4e7e5g1f3b8c6f1b5a7a6b5c6d7c6e1g1f7f6d2d4e5d4f3d4c6c5d4e2 d8d1f1d1 10 11 3703822273726814 g1f3d7d5f3d4e7e5d4b3g8f6d2d3c8e6e2e3 f8d6f1e2 9 102 2876969231229330 e2e4e7e5g1f3b8c6f1d3g8f6e1g1f8c5f1e1 f6g4e1f1 9 38 686744113827426 d2d4g8f6a2a4e7e6g1f3c7c5e2e3d7d5 f1e2f8e7 9 -10 3810544082649950 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4e3d4d5c4f1c4f8b4 c1d2b4d2d1d2g8f6 12 -15 1403361483034230 e2e4c7c5b1a3d7d6c2c3g8f6g2g3b8c6f1g2e7e5 g1e2d6d5 8 7 1329991536152455 d2d4d7d5c2c4e7e6c1h6g8h6e2e3g7g6c4d5e6d5 b1c3c7c6g1f3f8g7 12 -732 2187921961935016 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6g1f3g7g6b1c3b8c6c4d5f6d5f1c4 d5b6c4b3f8g7h2h3 9 -13 2083193109204562 e2e4e7e5g1f3b8c6h2h4g8f6b1c3d7d5e4d5f6d5f1b5 d5c3b2c3 9 15 870386939131115 e2e4c7c5h2h4b8c6g1f3g7g6h4h5 g8f6h5g6 10 -18 3663515279196333 e2e4e7e6d2d4d7d5e4d5e6d5f1d3c7c5g1f3c5c4d3e2g8f6b2b3c4b3 a2b3f8e7e1g1e8g8 9 17 3203210635765317 e2e4e7e5g1f3b8c6f1c4f8c5e1e2g8f6d2d3 d7d5e4d5 10 109 998144858542463 e2e4e7e5b1a3g8f6a3c4d7d6d2d3c8e6c4d2 b8c6g1f3h7h6c2c3 9 35 601681969624796 h2h3e7e5e2e4g8f6b1c3f8b4 a2a3b4c3 8 -15 3847648889099042 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1d7d6c2c4e8g8b1c3d8e8f1e1a7a5 e2e4f5e4 10 83 2593788869581951 e2e4e7e5g1f3b8c6b2b3f8c5f1b5g8e7c1b2e8g8f3e5d7d5d2d4 c5b6e5c6 8 0 2711573009000958 e2e4c7c5g1f3d7d6d1e2b8c6g2g3g7g6f1g2e7e5e1g1f8g7c2c3 g8e7a2a4a8b8b1a3 9 17 2339043995101989 e2e4e7e5f1c4g8f6d2d3c7c6g1f3d7d5c4b3d5e4d3e4 d8d1e1d1 11 119 3549417866853229 d2d4g8f6c2c4g7g6g1f3f8g7b1c3d7d5c1f4d5c4e2e4 e8g8f1c4c8g4f4e3 9 -49 2944937390917815 e2e4c7c5g1f3d7d6b2b3g8f6e4e5d6e5c1b2e5e4 f3e5b8d7 8 -65 519656403823102 d2d4d7d5c2c4e7e6c1h6g8h6e2e3g7g6 g1f3f8g7c4d5e6d5 12 -721 3375110962627143 d2d4d7d5c2c4d5c4g1f3a7a6e2e3e7e6f1c4 g8f6e1g1c7c5b2b3 11 -28 294251355365380 e2e4e7e5g1f3b8c6f3g5d8g5b1c3g5d8f1b5c6d4 b5c4c7c6e1g1b7b5 13 -675 294369417721846 e2e4e7e6c2c4d7d5e4d5e6d5c4d5g8f6f1b5 b8d7d1e2f8e7b1c3 8 -7 4412996882345458 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6c1e3f6g4e3g5h7h6g5h4 g7g5h2h3 9 -40 1804359965457063 d2d4d7d5e1d2g8f6d2e1 c7c5e2e3b8c6g1f3 9 65 771107420567978 d2d4d7d5e2e3e7e6c2c4g8f6g1f3f8e7c4d5e6d5 f1d3e8g8 8 1 742943180911944 d2d4f7f5g2g3g8f6f1g2e7e6g1f3d7d5c2c4f8b4c1d2 a7a5e1g1e8g8d1c2 11 -57 293687168084178 d2d4f7f5g2g3g8f6f1g2g7g6g1f3f8g7e1g1b8a6c2c4d7d6b1c3e8g8f1e1 c7c6c1f4 9 -58 4309403388619011 e2e4e7e5g1f3b8c6f1c4f8c5a2a3g8f6b1c3d7d6d2d3a7a5 c3d5h7h6e1g1e8g8 9 3 1438106923624187 d2d4g8f6c2c4e7e6c1g5h7h6g5h4c7c5e2e3c5d4 e3d4d8b6 8 -26 3665435638431045 e2e4e7e6f1d3d7d5b1c3d5e4d3e4g8f6 e4f3c7c5 9 -19 832274170794791 d2d4g8f6d4d5e7e6d5e6f7e6e2e3b8c6 g1f3e6e5 8 -38 3379198953972345 c2c4e7e5f2f4e5f4g1f3f8e7g2g3f4g3h2g3g8f6 f1g2d7d5 11 -124 1109420997921544 e2e4e7e5g1f3b8c6f1b5a7a6b5d3f7f5c2c4g8f6b1c3 f5e4c3e4 10 97 3591415140409674 e2e4e7e5g1f3b8c6f1c4f8c5c4d3f7f5e1g1g8f6e4f5e8g8d3b5e5e4 d2d4c5b6 9 -114 1314126796602143 d2d4g8f6c2c4e7e6d1c2c7c5e2e3b8c6g1f3c5d4e3d4f8e7 b1c3e8g8c1f4d7d5 10 -5 2930061876435187 e2e4c7c5g1f3d7d6f3g5g8f6b1c3b8c6f2f4e7e6 f1b5c8d7e1g1h7h6 8 -23 1915234035111136 g1f3d7d5b1a3c7c5c2c3g8f6 e2e3b8c6 10 -41 482840709064944 d2d4g8f6c2c4e7e6c1f4f8b4b1d2 c7c5a2a3 6 3 1431004582900295 e2e4c7c5g1f3d7d6f1a6b8a6c2c3d8c7d2d4e7e5b1a3c8d7e1g1 f8e7b2b4c5c4b4b5 12 578 959415385766300 d2d4d7d5c2c4e7e6d1d2d5c4e2e3b7b5b2b3a7a5b3c4f8b4 b1c3g8f6 9 -13 444727134897304 e2e4g8f6e4e5f6d5c2c4d5b6d2d4d7d6e5d6e7d6 f1d3g7g6 8 65 366153447816737 e2e4c7c6b2b4e7e5d2d4 e5d4d1d4 9 40 1259160466374922 e2e4c7c5g1f3d7d6f3e5d6e5f1c4g8f6e1g1e7e6b1c3 a7a6f2f4f8d6f4f5 13 689 3827796759540470 d2d4d7d5b2b3c7c5e2e3c5d4e3d4b8c6f1e2g7g6 g1f3g8f6e1g1f8g7 9 -25 1738089068957074 d2d4g8f6c2c4e7e6b1c3f8b4e2e3e8g8f1d3d7d5c4d5e6d5g1e2 b4d6c3b5 7 -22 1696933812149069 d2d4g8f6c2c4e7e6c1g5h7h6g5f6d8f6e2e3c7c5b1c3c5d4 e3d4f8b4a1c1b8c6 10 -12 842429140793174 e2e4c7c6f1b5c6b5g1f3d7d5e4d5 g8f6e1g1f6d5f1e1 13 582 2952439921212820 e2e4e7e6g2g4d7d5d2d3b8c6f1g2d5e4d3e4 d8d1e1d1 11 106 2800078099615459 g1f3d7d5f3e5f7f6e5f3e7e5e2e3e5e4f3g1f6f5c2c4d5d4 e3d4d8d4 10 -96 4186987822194687 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5g1h1b5b4d2d4e5d4c1g5f8e7 h2h4d7d6f3d4c6e5 13 -767 3159223898292803 g1f3d7d5b1a3c7c5c2c3 b8c6d2d4 9 39 3181423305199945 e2e4e7e5c2c3g8f6d2d4f6e4f2f3e4d6d4e5 d6f5f1d3 10 29 616896896515102 c2c3g8f6d2d4e7e6c1f4c7c5e2e3 c5d4e3d4b7b6g1f3 11 -3 3400216730405823 e2e3d7d5d2d4e7e6g1f3c7c5 c2c4g8f6 10 12 1261114874329874 e2e4e7e5f1b5c7c6b5e2g8f6g1f3f6e4 f3e5d8g5 7 -7 242979341189046 e2e4c7c5g1f3g7g6c2c3d7d6d2d4g8f6f1d3c5d4c3d4c8g4e1g1 f8g7c1e3b8c6h2h3 9 -59 1816202259258234 d2d4d7d5c2c4e7e5d4e5g8e7b1c3d5d4c3b5 b8c6g1f3 10 -67 1771748578201929 d2d4d7d6g1f3g8f6c2c4e7e6b1c3d6d5g2g3d5c4 f1g2c7c5e1g1b8c6 10 75 1089361218649380 e2e4c7c5g1f3d7d6f3g1g8f6b1c3a7a6g1f3 e7e5a2a4b8c6f1c4 10 21 4192924381569508 e2e4e7e5g1f3b8c6g2g4g8f6b1c3d7d5g4g5d5e4g5f6 e4f3f6g7f8g7h1g1 10 193 1101223390973071 g1f3d7d5g2g3g8f6f1g2g7g6c2c4d5c4 d1a4f6d7 10 21 1833872116556475 d2d4d7d5c2c4e7e6b1c3g8f6c4d5e6d5c1g5c7c6e2e3h7h6 g5h4a7a5 8 33 910807563534019 d2d4g8f6c1h6g7h6b1c3d7d5e2e3f8g7d1d2b8c6e1c1 e8g8f1b5c8d7 14 659 484981008179256 e2e4e7e5g1f3b8c6f1b5a7a6h1g1a6b5g1h1b5b4d2d4e5d4 a2a3b4a3f3d4c6d4 13 -717 3876854333295909 c2c4c7c5b1c3g8f6g1f3e7e6e2e4 b8c6f1e2e6e5d2d3 9 -19 3445971716205292 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3e7e5d4b3f8e7c1e3e8g8 d1d2c8e6 9 36 243280473925691 e2e4e7e5g1f3b8c6f1c4f8c5c4b3g8f6d2d3d7d5e4d5f6d5 h2h3c8e6 7 -1 3101722855148705 e2e4c7c5g1f3e7e6d2d4c5d4f3d4a7a6c2c4g8f6b1c3d8c7h2h3f8b4 d1f3b4c3 8 7 414665235303730 e2e4c7c6d2d4d7d5b1c3d5e4c3e4c8f5f1d3d8d4 g1f3d4d8 7 25 2800151569848488 e2e4c7c5g1f3d7d6d2d4c5d4f3d4g8f6b1c3a7a6f2f3e7e5d4b3f8e7c1e3e8g8d1d2 b7b5h2h4 8 -52 3371678626985281 e2e4c7c5g1f3b8c6f1b5g7g6b5c6b7c6e1g1f8g7f1e1e7e5c2c3 g8e7d2d4 10 -13 2601562848957795 d2d4f7f5c1g5g7g6b1c3f8g7d1d2 h7h6g5f4 9 -29 665661799268046 d2d4g8f6g1f3g7g6c1f4f8g7b1d2f6h5f4e5 f7f6e5g3d7d6e2e3 9 1 1546214185008673 e2e4e7e5g1f3b8c6f1c4f8c5h2h3g8f6d2d3d7d6c2c3h7h6b1d2a7a5a2a4 c5b6c4b5 6 -10 4156119230569037 e2e4e7e5g1f3b8c6f1b5a7a6d2d3a6b5e1g1d7d6d3d4c8d7b1c3b5b4 c3d5c6d4f3d4e5d4 13 -545 2296412892307805 e2e4e7e5g1f3b8c6f1b5a7a6e1f1a6b5b1c3b5b4c3d5h7h6f1e1f8e7d2d4 d7d6d5e7d8e7c2c3 13 591 602184305258578 e2e4c7c6f1d3d7d5g1f3c8g4h2h3g4h5e4d5c6d5g2g4 h5g6d3b5 10 16 3371646458681409 e2e4c7c5a2a4b8c6f1b5g8f6d2d3 e7e5g1f3 7 -7 1089074860467352 e2e4c7c5g1f3e7e6d2d4c5d4f3d4g8f6b1c3b8c6d4b5d7d6 c1f4e6e5 8 44 2696356604433445 e2e4c7c6d2d4d7d5e4d5c6d5c2c4g8f6b1c3b8c6g1f3c8g4c1e3e7e6 c4c5g7g6 9 7 1359229081820376 e2e4c7c5d1h5d7d6f1c4g7g6h5e2b8c6g1f3f8g7e1g1c8g4 c4b5d8c8d2d3g8f6 11 -21 209524258312909 e2e4e7e5g1f3b8c6f1c4f8c5f3h4d8h4e1g1g8f6c2c3f6g4 h2h3d7d5d2d4d5c4 15 -527 3516733546797128 g1f3d7d5f3g1e7e5e2e3g8f6d2d4e5e4c2c4c7c6 c1d2h7h5 8 -75 829240950110319 d2d4g8f6c2c4c7c5d4d5e7e6b1c3g7g6e2e4d7d6g1f3e6d5c4d5f8g7f1d3 c8g4c1f4e8g8h2h3 10 -43 4029594854223418 e2e4e7e5g1f3b8c6b1c3g8f6f1b5f8b4e1g1e8g8c3d5b4c5c2c3 f6e4d2d4 8 -19 1729755737207969 e2e4c7c5h2h4b8c6g1f3g8f6b1c3e7e5f1c4f6e4 c4f7e8f7 6 -71 409130141294005 b2b4e7e5a2a3d7d5c1b2b8d7 e2e3g8f6 10 -22 1403277469239618 d2d4d7d5c2c4e7e6b1d2c7c5e2e3c5d4 e3d4b8c6g1f3g8f6 10 -12 705476934804518 e2e4e7e5g1f3b8c6f1c4f8c5c2c3g8f6d2d3d7d6b2b4c5b6b1d2 a7a5b4b5 9 -14 975873324885909 e2e4e7e5g1f3b8c6h1g1f8c5b1c3g8f6f1c4e8g8g1h1c6d4 d2d3c7c6 7 -138 4099516884570554 f2f4g8f6g1f3c7c5c2c4e7e6e2e3d7d5 f1e2f8d6e1g1e8g8 9 -31 3855262833124755 e2e4e7e5g1f3b8c6f1b5a7a6b5e2g8f6b1c3d7d5 e4d5f6d5 9 -30 332517779359331 d2d4g8f6c2c4c7c5d4d5e7e6b1c3e6d5c4d5d7d6g1f3g7g6h2h3 f8g7e2e4 10 -75 3642608043345216 d2d4d7d5d1d2g8f6g1f3c7c5e2e3b8c6f1b5f6e4 d2e2a7a6b5c6b7c6 9 -35 982996954462328 e2e4c7c5f1c4e7e6g1f3a7a6 c4e2d7d5e4d5e6d5 10 12 3006078688496940 e2e4b8c6d2d4d7d5e4d5d8d5 g1f3e7e5 9 64 1476677233629880 d2d4d7d5c2c4e7e6c4c5b7b6c5b6a7b6b1c3f8b4c1d2 g8f6e2e3 7 33 1812733591558065 d2d4d7d5d1d2g8f6e2e3c8f5f1d3e7e6 d3f5e6f5d2d3g7g6 10 -14 1593987848052288 e2e4c7c6f1b5c6b5g1f3d7d6 e1g1a7a6a2a4b5a4 12 -613 1582190415131314 e2e4e7e5b1a3g8f6a3c4b8c6g1f3d7d5 e4d5d8d5 11 -56 1009749886061985 e2e4e7e6g1f3d7d5e4e5c7c5c2c3d5d4c3d4c5d4 a2a3b8c6 7 11 163986324646793 d2d4d7d5c2c4e7e6b2b3c7c5e2e3c5d4d1d4b8c6d4b2g8f6 g1f3d5c4f1c4a7a6 9 -37 4288337191723760 d2d4d7d5c2c4e7e6c1g5d8g5b1c3g5d8c4d5e6d5g1f3f8d6d1b3 g8h6b3d5e8g8e2e4 13 568 3989713501818209 e2e4c7c5g1f3d7d6f1b5b8d7d2d4c5d4d1d4e7e5 d4d3g8f6 7 20 2738347967919146 d2d4d7d5c1e3c7c5c2c4g8f6g1f3 d5c4b1c3c5d4f3d4 12 10 3717232015899102 e2e4e7e5g2g3d7d5e4d5d8d5d1f3d5d6f1g2b8c6g1e2 h7h5h2h3 7 89 ]=]
	for h,pos in packed:gmatch("(%d+) ()%w+ %w+ %d+ %-?%d+ ") do extension[tonumber(h)]=pos end
	function Vision.reviewed(b, seen, style, legacy)
		if b.assumed or b.limited or (b.half or 0) > 12 then return end
		local k = key(b) local r = index[k]
	if not r and extension[k] then
	local path,line,d,v=packed:match("(%w+) (%w+) (%d+) (%-?%d+)",extension[k])
	if path then
	local pos=build(path)
	if same(b,pos) and key(pos)==k then
		local pv={} for u in line:gmatch("....") do pv[#pv+1]=u end
		r={position=pos,options={{pv,tonumber(v),tonumber(d)}},engine="19"} index[k]=r
	end
	end
	end
		if not r or (not legacy and r.engine ~= "19") or r.position.s ~= b.s or not same(b, r.position) or seen and (seen[k] or 0) > 1 then return end
		local opts = r.options local offset = (b.s == -1 and style or 0) % #opts local candidates, first, chosen = {}, nil, nil
		for i = 1, #opts do
			local v = opts[1 + (offset + i - 1) % #opts] local m = notation(b, v[1][1])
			if m and (not seen or (seen[key(play(b, m))] or 0) < 2) then
				candidates[#candidates + 1] = { u = v[1][1], v = v[2], d = v[3], line = v[1] }
				if not first then chosen = v first = m end
			end
		end
		if not first then return end
		return first,
			{
				score = chosen[2], bookDepth = chosen[3], bookPeak = chosen[4], bookEngine = r.engine, depth = 0, peak = 0, nps = 0, nodes = 0, cuts = 0,
				elapsed = 0, pv = { table.unpack(chosen[1]) }, candidates = candidates,
			}
	end
end
-- A search owns its mutable state. A cancelled job never publishes over a newer position.
local function outcome(board, seen)
	local list = moves(board)
	if not list.any then if hit(board, king(board), -board.s) then return board.s == 1 and "Мат · чёрные победили" or "Мат · белые победили" end return "Пат" end
	if dead(board) or (board.half or 0) >= 100 or (seen and (seen[key(board)] or 0) >= 3) then return "Ничья" end
	return nil, list
end
local function fenOf(b) local letters="PNBRQK"
local out={} for rank=9,2,-1 do
local n=0 for f=1,8 do
local x=b[rank*10+f]
if x==0 then n=n+1 else if n>0 then out[#out+1]=tostring(n);n=0 end
local c=letters:sub(A(x),A(x)) out[#out+1]=x>0 and c or c:lower() end
end if n>0 then out[#out+1]=tostring(n) end
if rank>2 then out[#out+1]="/" end end
local rights=""
for _,v in ipairs({{25,28,1,"K"},{25,21,1,"Q"},{95,98,-1,"k"},{95,91,-1,"q"}}) do if not b[-v[1]] and not b[-v[2]] and b[v[1]]==6*v[3] and b[v[2]]==4*v[3] then rights=rights..v[4] end
end return table.concat(out)..(b.s==1 and " w " or " b ")..(rights=="" and "-" or rights).." "..(b.e~=0 and sq(b.e) or "-").." "..(b.half or 0).." "..(F((b.ply or 0)/2)+1)
end
-- Local-only UCI companion. Accept a line only for the pending request, with legal moves.
local function parseSF(b,id,body)
	if type(body)~="string" or #body>600 then return end
	local token,d,unit,v,n,line=body:match("^SF19|(%d+)|(%d+)|(%a+)|([%-]?%d+)|(%d+)|([a-h1-8qnr ]+)$")
	d,v,n=tonumber(d),tonumber(v),tonumber(n)
	if token~=tostring(id) or not d or d<1 or d>45 or not v or not n or n<1 or n>1e11 then return end
	if unit=="mate" and v~=0 and A(v)<500 then v=v>0 and 100001-2*v or -100000-2*v
	elseif unit~="cp" or A(v)>50000 then return end
	local pv,first={},nil
	for u in line:gmatch("%S+") do
	if #pv>=45 or not u:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then return end
	local m=notation(b,u) if not m then return end
	first=first or m pv[#pv+1]=u b=play(b,m) end
	if first then return first,{depth=d,score=v,nodes=n,pv=pv,sf=true} end
end
-- Cached principal moves are hints only. Re-evaluate the exact side, rights and repetition history.
local quick,slots,cursor={},{},1
local function rememberLine(board,pv)
	for i=1,math.min(#pv,6) do
	local m=notation(board,pv[i]) if not m then break end
	local k=key(board) if not quick[k] then if slots[cursor] then quick[slots[cursor]]=nil end slots[cursor]=k cursor=cursor%256+1 end
	quick[k]=pv[i] board=play(board,m) end
end
local function firstHint(board,list)
	local k=key(board) local saved=quick[k] or (experience[k] and experience[k].u)
	if saved then for _,m in ipairs(list) do if uci(m)==saved then return m,"Из памяти" end end end
	local best,chosen=-math.huge,nil
	local s=board.s local enemy=board.bk
	if s==-1 then enemy=board.wk end
	if not enemy then for _,i in ipairs(S) do if board[i]==-6*s then enemy=i break end end end
	for _,m in ipairs(list) do
	local i,j=m[1],m[2] local p=A(board[i])
	local value=(pst[board[i]][j]-pst[board[i]][i])*s
	if board[j]~=0 or m[3] or p==1 and board.e==j then value=value+exchange(board,m)*3
	elseif p==6 and A(j-i)==2 then value=value+62
	elseif p~=6 then
	if hit(board,i,-s) and not hit(board,i,s) then value=value+V[p]*.8 end
	if hit(board,j,-s) then value=value-V[p]*(hit(board,j,s) and .12 or 1) end
	end
	if direct(board,i,j,p,enemy) then local c=play(board,m) if hit(c,enemy,s) and not moves(c,true,true,true).any then return m,"Мат в 1" end value=value+12 end
	if value>best then best,chosen=value,m end
	end
	return chosen,"Быстрый вариант"
end
-- Extend only on demand. The continuation is separate from the principal variation.
local function extend(board,pv,limit,live,notify,useBook)
	local pos,seen=board,{}
	for _,u in ipairs(pv) do
	local m=notation(pos,u) if not m then return end
	seen[key(pos)]=true pos=play(pos,m) end
	while #pv<limit and live() do
	local k=key(pos) if seen[k] or outcome(pos) then return end seen[k]=true
	local m
	if useBook then m=Vision.reviewed(pos,nil,0,true) end
	if not m then
	local c=cache() local untilTime=os.clock()+.12
	local function allow() return live() and os.clock()<untilTime end
	local best
	for d=1,2 do local v,pick=search(pos,d,-200000,200000,0,allow,best and uci(best),c) if not v or not pick then break end best=pick end
	m=best or neuralRank(pos,moves(pos)) end
	if not m or not live() then return end
	pv[#pv+1]=uci(m) pos=play(pos,m) if notify then notify() end end
end
-- Self-play trains a bounded output adapter. Never write weights from interrupted games.
local function snapshot(w) return {w[1],w[2],w[3],w[4],w[5],w[6]} end
-- Two fixed sets of teacher-labelled residuals: unseen self-play games and unrelated positions.
local anchors={-6200,-4,-44,-32,0,-28,-81,-4900,21,19,100,0,100,100,-1656,0,0,26,0,-2,10,-1239,0,0,2,0,69,19,7632,0,-7,-9,-19,78,-47,16400,0,56,100,0,100,41,-5784,0,0,42,0,16,14,-16164,0,0,-21,0,19,83,2358,0,0,57,0,100,-8,18330,11,-19,32,0,2,66,200,-38,-21,-26,-42,-100,-82,6968,30,11,47,21,25,-1,7400,0,20,-33,0,-100,-94,10602,0,36,83,0,-17,9,-5000,-8,-25,100,0,100,43,7540,0,0,25,0,-85,90,-5650,0,0,-30,0,60,-2,-4053,0,0,-20,0,60,-13,100,12,56,100,1,100,-57,-1982,0,0,24,0,35,-18,5500,0,10,100,6,55,100,-4100,0,-72,-100,-63,-68,-100,-3224,16,0,-46,0,96,-32,131,0,0,-9,0,66,32,14100,-35,-29,-100,-85,-73,10,-31300,0,-50,-100,-31,-23,-100,-1686,0,0,-18,0,87,36,-3835,0,28,29,0,-100,-24,34100,62,0,14,0,100,33,-21105,0,50,23,6,36,56,-1331,22,0,65,0,7,-67,-18080,0,0,-17,0,48,-84,-4500,0,-69,-55,0,-38,-56,12821,0,27,7,0,13,39,-11804,0,44,14,0,-62,-62,-32789,0,41,42,26,-64,52,-11661,-28,11,88,0,-100,-47,11265,0,12,55,0,-87,53,-24023,0,4,12,3,54,6,422,-6,0,-7,0,-98,82,-12123,7,-25,41,0,93,-60,-16016,8,17,7,0,21,-48,14579,0,12,48,0,-65,67,12320,-10,-30,-13,0,-15,-49,10000,-71,-2,-55,-2,-18,-40,21228,0,0,68,0,-11,-29,1065,0,0,5,0,10,13,-8900,-15,-12,75,0,100,52,27900,25,58,92,43,74,22,3786,0,-8,36,0,58,-45,1106,10,0,-16,0,100,1,-4651,0,0,-9,0,10,3,5500,-28,-13,-28,0,-99,-86,-7655,0,31,21,0,-100,100,-2782,0,0,11,0,-28,38,20300,0,47,100,-9,100,38,2537,-2,0,23,0,-48,-32,-4318,3,0,-7,0,100,16,-15562,0,31,24,0,-33,97,17099,0,0,-1,0,57,100,-5800,0,19,92,0,100,83,15156,0,0,42,0,-23,-67,-5207,14,-3,5,0,100,-3,3800,0,-10,-70,-5,-29,-100,-15192,0,21,45,24,-3,-76,7158,0,0,15,0,10,-10,900,-4,-25,-100,-18,-99,-100,2952,-3,21,90,-24,-24,68,11979,17,0,-13,0,19,-75,6639,5,-40,-22,-24,39,29,7400,0,0,-41,0,-100,-86,5081,16,-9,0,0,58,1,3197,-79,-42,30,-45,-100,100,632,0,0,15,0,14,35,-6875,0,-25,-82,0,100,-37,16300,4,58,100,0,100,40,-2883,0,0,62,0,3,-36,-17424,-29,0,7,-1,-71,-23,-3302,0,0,-1,0,100,8,10095,34,23,26,22,4,1,-9937,0,0,16,0,-58,33,14900,-2,0,-79,-11,-62,-100,3624,0,0,-88,0,81,-43,-8975,0,0,66,0,70,-15,21152,0,0,28,0,11,22,-24000,-14,-19,-100,-32,-78,-85,43,0,0,-17,0,73,-17,12791,0,0,-94,0,-52,37,7845,0,-15,31,-5,45,-90,-2163,0,0,34,0,-20,-48,-9050,0,0,12,0,-100,77,-10964,7,0,-39,22,76,-71,-4520,0,0,-8,0,-100,100,3003,0,0,-36,0,66,-18,12723,0,4,-68,0,75,-77,618,0,0,4,0,18,24,-10200,-75,-11,20,-22,-100,-100,7300,-68,-23,-60,-18,-44,-30,-1978,2,9,9,0,94,-26,25098,0,30,-29,8,12,-36,-6518,0,0,96,0,-36,-74,17285,0,7,-67,0,-34,-22,6681,-63,-5,-60,0,-29,-8,-3346,0,0,-14,0,21,-25,-138,0,0,-47,0,100,-37,-19900,0,32,-64,0,-85,-90,6885,8,48,41,21,-15,-32,-10547,13,-23,41,0,73,-66,-7021,0,-43,-3,-17,99,-59,-653,2,29,20,4,-42,42,-15100,14,58,65,11,57,69,-2256,8,0,20,0,35,-6,25812,0,20,33,0,-5,8,33400,23,12,46,25,60,49,-5397,0,-22,-100,0,100,-13,-5734,0,-7,-100,0,100,8,-9981,0,-28,-63,0,100,-62,21400,9,49,100,0,100,22,-6437,-5,8,73,9,-4,56,-6582,0,0,-27,0,2,-29,-6743,5,0,59,0,71,-28,7603,0,10,26,0,11,32,12087,0,0,24,0,-100,-46,-34832,-24,0,91,0,-100,45,-8924,-48,-7,80,5,-87,100,18601,-36,-9,-8,0,90,21,6100,-35,0,-38,0,-56,-84,-17928,2,7,-22,0,31,35,-796,0,0,100,0,-5,-14,1737,0,-28,52,0,100,-82,-12098,0,3,40,11,-100,-30,-27091,0,40,89,47,-96,48,-7177,0,0,-21,0,98,-12,-9200,0,25,96,13,100,-38,3215,0,29,-29,0,100,-77,-25692,0,-2,-21,0,37,-14,7258,0,0,-18,0,1,17,-11575,0,0,-72,-17,-27,-23,-21400,-42,-1,-25,0,-100,-40,11900,-12,-37,-43,-26,-70,-79,-4253,0,0,-26,0,31,-37,-3297,29,0,84,0,26,-79,204,0,0,55,0,-29,14,312,0,0,25,0,-56,55,-5100,29,21,100,1,100,-2,-32083,-28,0,87,0,-100,47,-1895,0,-7,-56,0,96,-35,-12330,0,25,37,20,100,-32,-9299,17,0,81,0,100,-32,8605,0,-2,-3,-7,-92,4,-14778,4,8,18,0,91,4,18600,25,44,100,26,100,73,1105,0,0,19,0,6,-6,2300,0,11,100,18,80,-3,1081,0,-6,86,-1,41,-59,10254,0,0,-40,0,100,-13,2300,0,-18,100,26,100,52,-29726,0,-18,-32,0,100,-42,8718,0,-8,21,0,-35,-97,13491,0,-46,-44,0,100,-16,2900,-32,0,-27,0,-64,-77,-5778,0,0,6,0,-25,28,-1078,0,40,35,1,-100,-37,12377,0,38,28,0,45,23,14100,35,0,28,16,100,40,-4298,0,0,28,0,-8,7,-10851,32,0,83,0,29,-86,200,-9,0,-86,0,-100,-100,14149,0,0,-96,-13,-44,-4,1329,0,2,84,0,94,-63,-9098,0,30,7,0,-100,100,-434,0,-1,-51,0,60,31,1778,0,0,30,0,8,-10,-2806,0,0,72,0,100,-27,-3143,12,34,51,0,100,-15,-15996,0,0,-72,-11,-89,100,26200,0,15,82,0,-62,100,-3356,0,-14,-10,0,75,-12,-737,0,0,-46,0,100,-20,10242,0,-29,25,0,70,-29,1700,0,-47,-25,0,-40,-76,-1855,0,0,66,-35,78,-97,-8904,0,0,-6,0,-53,46,4276,0,22,-60,0,-84,100,-8726,0,0,19,-32,100,-85,5631,0,-54,-100,0,97,-100,10906,0,-9,29,0,54,-38,29200,-19,-20,-100,-70,-69,73,3334,0,18,79,-35,82,41,-3855,0,0,60,0,7,16,-8791,12,0,59,0,22,-31,16342,0,12,-83,0,-69,-13,2400,0,-53,-40,0,-37,-58,-5974,1,0,78,0,94,-59,-11800,22,15,100,49,100,29,6859,11,59,53,21,-56,-65,13223,-15,0,-51,-11,-79,-16,-9723,32,5,60,0,100,-16,5571,3,35,98,0,11,-5,-26267,0,33,59,13,-100,100,21500,0,20,64,0,100,100,-21300,0,0,37,0,100,100,8382,-77,-45,40,-27,-100,83,12590,-10,-30,-13,0,-15,-49,2900,-30,-4,-96,-48,-98,-93,-56,0,0,57,0,-10,-13,-6105,21,-10,9,49,100,-53,-1727,6,-4,62,13,97,-77,24900,16,34,100,7,61,100,-895,4,-16,67,6,100,-71,-2389,8,-31,6,9,100,-65,-433,0,19,2,32,21,-82,-12605,0,-43,41,0,100,-65,-153,0,0,-20,0,60,-13,-624,0,0,3,0,-66,-13,-3793,0,0,-34,0,3,-81,2988,0,0,-37,0,100,-99,13211,0,0,30,0,-26,-76,5944,0,33,-66,0,-80,-48,11047,0,0,5,0,13,-82,9321,0,0,39,0,3,-37,-200,0,0,0,0,0,0,34000,41,-1,98,0,74,96,1497,0,0,-18,0,-63,9,10044,0,-38,-68,-21,83,54,-4695,0,0,-63,0,100,12,6581,0,0,-15,0,2,38,1,4,0,3,0,-2,-29,-2000,17,0,100,37,100,-9,-3776,0,22,100,0,-84,7,9400,0,8,100,0,96,-7,-11451,-11,33,93,15,-34,29,15352,17,0,5,0,-17,-67,4244,0,-10,-6,-1,36,29,10963,-7,0,2,0,-100,-53,-19100,12,51,100,58,-70,74,-5713,0,21,-2,0,-76,50,-5951,0,21,33,0,73,-66,7806,0,0,24,0,72,-20,21300,0,-50,-31,0,-46,-80,-13800,0,-62,-44,0,-81,-42,8368,0,0,-86,0,100,-56,10778,0,53,50,0,-15,-53,-4113,0,-22,-77,0,100,-49,-2422,0,0,49,0,13,-50,-29420,-2,0,-31,0,-100,39,-5243,0,0,-50,0,94,-19,-10598,10,-14,67,0,91,-77,-4715,9,0,39,7,16,0,2708,0,-52,-30,0,100,-100,-560,0,0,-7,0,72,-28,3501,0,0,-16,0,44,-64,4517,0,0,-67,0,-100,3,-4995,0,-12,-44,0,36,-46,7538,-24,-1,-20,0,-99,-28,27000,0,-59,-64,0,-31,-29,17100,-51,-19,-100,-62,-100,-86,9651,0,-7,-40,-11,100,-20,13100,-3,-23,100,12,100,14,-23484,0,0,-6,0,-100,87,1106,0,0,-28,0,-48,41,-702,0,0,-1,0,44,-46,-13254,19,-1,17,-1,100,-64,267,0,-13,39,-14,-100,-21,26319,0,0,-49,0,-26,-90,2760,9,-4,66,0,52,-54,-4851,-33,-44,100,0,-88,44,11263,-21,-15,100,0,54,55,-19162,-38,0,26,0,-90,34,-12000,0,49,27,0,71,55,16292,0,0,-76,0,57,-29,-17738,14,0,44,0,24,-60,-2403,0,-11,81,0,50,-77,13590,0,-23,-100,0,46,-100,10500,17,52,100,0,29,62,21200,-1,-26,-22,-20,-56,-71,-11494,0,0,-35,0,-34,50,3225,0,21,-14,14,-96,-96,4318,0,0,34,0,27,0,-9892,0,-4,-9,0,65,-21,-34436,0,-2,26,0,100,-6,23800,0,-24,-26,-28,-44,-100,-13917,2,22,93,5,70,-10,-1900,-22,2,100,0,-59,100,5171,0,-20,-100,0,36,-98,1973,0,0,-31,5,80,-71,8331,0,0,14,0,-84,67,-5000,31,12,90,15,100,-26,7064,0,-13,-29,0,100,-47,3572,0,-13,-41,0,100,4,-16100,0,63,100,86,44,88,-12643,0,37,100,20,-1,4,-12984,-46,-37,100,0,-23,84,11455,0,0,-2,0,-20,-63,-4519,0,0,42,0,39,-33,-11400,20,38,100,53,33,16,-4452,0,-7,-15,0,54,3,7436,0,6,-2,0,70,-66,26338,-9,0,-34,-15,-32,-29,-2900,-79,-15,15,-24,-100,-99,13360,0,29,5,0,-83,-23,8800,0,17,95,2,-6,99,2640,0,0,-44,0,-14,-71,-6998,0,15,-15,0,-100,-83,9429,0,18,60,0,-100,11,-9511,0,0,45,0,-53,31,5276,7,24,29,0,100,-14,-1100,-25,-35,-49,-70,-100,-100,8355,4,0,-3,0,100,56,530,0,12,71,-19,-100,13,15428,12,-20,13,0,58,-94,17100,-2,0,-75,-15,-100,-100,26100,-18,-70,-100,-50,-99,-100,3927,-7,0,-98,0,21,-44,1840,-61,-32,80,-37,-100,100,-3000,62,27,100,63,100,-10,-6228,18,0,-37,8,100,-89,7100,0,1,100,5,27,100,-5096,0,34,87,-16,-100,-31,-6445,11,0,-12,15,58,-54,27796,39,0,21,19,96,-11,12000,0,-2,-35,0,-62,-90,8000,0,-21,-22,0,-58,-99,8520,0,0,34,0,35,14,-578,5,-18,-19,0,-50,-100,7241,-57,-24,89,-25,-100,100,-12500,55,38,74,83,100,72,-18902,0,4,6,0,7,-56,-1294,0,0,30,8,-1,6,7203,0,-17,44,-14,-7,-87,-1009,0,-25,-50,-16,-21,-39,11000,0,-93,-83,0,-62,-60,8172,0,0,36,0,100,-75,-6846,0,-11,0,0,53,-68,-7967,3,30,-25,0,-40,100,-1044,38,-36,-60,0,100,-4,10693,0,0,-32,0,31,-64,3249,0,-8,-35,0,100,21,-5600,0,13,90,0,72,89,3778,2,0,-30,0,4,-61,8202,0,0,-22,1,86,-64,3988,16,19,-7,0,33,-41,-15369,-11,-3,3,0,98,-24,-2500,-5,-33,-100,-11,-91,-81,-3026,16,-25,79,3,100,-59,1244,0,0,-42,0,67,-27,23077,0,36,46,0,-79,-23,20400,-13,-17,-80,0,-45,-100,-4838,0,8,76,0,51,-35,-13200,39,28,76,69,100,22,7209,-86,-18,0,0,-100,68,-5200,0,23,21,0,100,78,544,5,7,6,0,100,-11,12351,0,-16,-65,-39,-74,31,-1976,0,-47,-49,0,30,-55,10800,20,38,100,28,98,82,2900,35,23,88,70,100,11,-23990,-22,0,13,-4,6,-22,-2417,0,0,33,0,27,4,-17244,29,0,-45,20,99,-65,-200,0,0,100,0,39,98,-1484,0,0,100,0,-14,-12,3433,0,-6,75,0,91,1,14674,0,0,-100,0,65,-91,2757,8,20,7,6,100,-69,-6044,0,23,84,-10,-86,14,-766,14,-15,-10,0,67,-31,4724,-35,0,-21,0,-37,-82,-4843,0,0,-7,0,69,-6,-1948,0,0,13,0,-14,26,6564,0,17,32,0,-44,12,5517,0,0,-43,0,17,-2,5839,0,0,22,0,0,-65,6111,0,16,29,-31,-100,-56,-3620,0,0,71,0,81,-47,5985,0,0,-1,0,-40,5,-7800,64,35,79,67,100,92,-5020,0,0,83,0,44,10,-4050,8,0,52,-24,47,-69,17213,0,0,-90,0,39,-33,4750,0,-8,25,-25,-63,-55,-2537,0,19,26,0,-100,-27,-11720,20,-8,57,14,100,-56,6400,41,19,41,37,58,55,-5589,-39,0,-39,-12,-42,100,2570,12,0,2,0,49,-26,-10144,0,0,-93,0,100,-66,-3880,0,0,-16,0,-75,96,-9464,0,0,64,0,-97,-25,-22854,-51,-44,-5,0,22,100,-10013,16,15,-38,9,100,-91,15500,1,9,91,30,100,73,7119,67,0,89,81,-27,-100,13874,0,0,-20,0,92,86,-14300,0,0,-100,0,-100,-100,14200,-13,0,48,0,74,81,11390,1,33,-3,0,95,-7,-12247,0,4,-41,28,-79,-24,340,0,0,0,0,6,-44,27301,0,-17,87,0,-2,100,-3344,34,6,39,31,96,-84,6300,0,0,-10,0,98,27,26200,0,0,38,0,100,90,-5118,0,15,-22,0,100,29,788,0,-1,39,0,-98,16,-26700,3,0,100,0,100,-9,4055,0,0,-34,8,41,14,-18580,-1,-23,45,-11,-16,30,1800,2,37,36,51,-10,69,-19447,-16,-4,-30,-5,-100,77,19659,0,0,38,0,-31,100,25659,52,0,53,0,84,-58,-4947,0,-1,71,0,-100,47,-6767,0,0,-21,0,27,-4,14557,0,0,-61,0,72,-100,-6997,0,-77,-10,0,63,-26,11331,0,0,-47,0,89,-61,-10074,0,-12,46,0,-5,-1,23357,0,0,-100,-10,-16,3,4073,36,0,77,0,100,-66,-5995,-10,0,-10,0,15,82,27525,0,0,40,0,100,-47,-24900,-34,-86,-100,0,-100,-82,3000,-6,-49,-43,-9,-100,-3,-27007,35,0,100,0,49,-11,-26700,0,0,-51,0,-100,-37,-3192,0,0,100,0,47,-62,-213,46,0,97,0,81,-70,-29500,-68,-15,-100,-20,-100,-89,2388,0,-30,-29,-21,40,-92,-12,8,29,100,0,14,-61,-7359,6,0,-14,0,100,-75,-6287,1,-46,13,0,100,60,-3900,-2,-84,-73,0,83,100,-4018,-16,0,2,3,17,-34,-10164,0,0,-83,15,24,100,-21199,-9,0,-30,0,75,-69,11570,0,0,91,0,-100,65,-17356,0,0,-12,0,80,-34,-31298,38,18,-18,46,28,-100,-2963,0,0,-6,0,-35,-3,12670,0,1,56,-18,-11,73,-3549,0,0,11,0,100,-72,4511,0,0,26,0,46,-100,8400,37,0,38,0,100,4,2744,0,0,-10,0,58,-49,-1051,45,0,94,26,-56,-32,5479,0,2,63,71,-11,25,400,0,-49,-76,0,-38,-47,-25903,0,-39,87,0,-100,96,9291,0,0,-100,0,100,-21,3790,0,0,-2,0,-74,-100,22500,10,9,45,38,42,100,-27800,36,76,100,0,89,-54,-18200,-13,-18,-59,-7,-100,-37,12098,20,0,50,72,-77,-100,-6471,0,0,64,0,-100,-38,-491,0,6,100,21,-100,-54,-10353,0,-30,-46,-27,-65,83,1633,0,0,-71,0,9,36,-1600,3,15,60,-9,35,88,1200,29,27,12,68,-30,100,1767,0,0,-100,0,100,-60,-20322,-13,0,-34,-17,88,-51,-16046,24,0,22,0,-24,-19,-2453,9,48,43,13,2,-77,-757,-17,0,-53,-2,-40,-30,-11119,9,0,35,0,93,-56,-5909,0,0,35,0,87,-81,281,0,16,7,34,-97,18,-23200,5,20,-100,3,-58,-93,-4800,-3,0,-100,-1,-47,-100,15600,0,0,-15,0,35,32,-5212,0,0,-21,0,86,23,31654,-14,-54,-42,-29,-28,-17,4278,0,0,22,0,-53,30,13609,0,7,5,0,14,43,20200,0,0,4,-10,48,15,262,0,-42,-83,-47,100,-65,-4100,24,59,46,22,100,-13,363,-30,-21,-2,0,85,100,5174,0,0,6,0,-8,20,-4471,-9,16,49,0,-100,82,-9500,-29,-8,-98,-3,-94,-69,-4722,-33,-57,-46,0,-32,100,14742,0,-9,-25,0,68,100,4300,39,32,100,39,88,-21,-10905,0,-45,8,0,-100,75,-7215,0,1,99,0,-100,97,-1213,1,0,56,0,29,100,-11015,9,-35,49,0,-34,100,-17691,0,-11,-77,0,100,-40,19230,-26,11,16,-21,-48,-6,4500,-6,-32,-100,0,5,-71,6155,0,21,37,-24,-30,-56,-20300,0,-51,-92,-47,-82,-100,25700,-9,33,-58,-2,-87,-91,-10788,0,15,33,0,42,-55,2030,0,0,-80,0,37,-20,5823,0,0,-63,32,100,-94,-6859,0,-1,-51,0,-100,7,-10859,0,-7,26,-6,-20,98,-4134,0,13,9,0,-95,60,-23900,28,59,92,0,89,-13,-3213,9,29,41,0,50,27,5409,0,-11,-41,6,-100,-39,-8608,0,36,-19,7,-100,-77,5759,0,0,-13,0,100,67,-5284,0,0,-5,0,0,-14,-20500,-35,10,-100,-17,-57,-100,900,-7,-24,-70,-3,-100,-23,-2874,-6,6,-38,0,5,-7,5401,28,71,0,54,9,-83,-11680,-6,-27,-30,0,1,55,-9906,16,-13,72,0,100,-53,-1975,6,32,100,11,-100,89,-22675,0,0,20,0,80,4,-32442,0,0,-23,0,100,-100,8774,0,0,93,0,-100,100,12772,33,5,-37,85,64,-100,-6257,5,22,15,4,-66,-52,23115,44,0,68,24,69,-86,-1607,0,4,23,0,-14,-33,-2661,0,0,-29,0,-82,37,-2018,0,0,-35,0,-23,-8,-300,31,0,19,55,100,4,-8100,14,0,31,0,94,100,3342,0,-7,-6,4,69,-2,573,-11,0,-100,0,16,44,-10200,0,8,100,0,-16,99,2700,71,80,100,15,-9,58,-27817,-13,-7,40,0,-10,18,-7634,2,-46,19,0,87,71,-5397,5,0,71,0,98,-75,-10892,6,0,-20,0,94,-58,2775,0,-44,14,-2,-23,19,11826,26,21,92,34,93,-100,-800,0,68,100,42,84,87,2509,0,0,-62,0,-33,56,-27404,0,21,-28,0,100,-19,4998,19,0,-1,0,63,-33,12025,2,1,-5,3,-80,-1,-7240,0,16,6,23,-100,-37,-7100,-24,-5,-100,0,-100,-100,-1072,0,0,-15,0,-48,0,6700,21,39,63,66,100,8,-5560,0,0,16,0,69,-15,-11612,0,-5,-67,0,100,100,-9659,1,18,94,-2,-24,-20,-17176,0,0,28,0,-47,59,-11472,-9,0,11,0,-13,-1,394,0,0,75,0,-79,-34,6103,0,0,75,0,-100,-48,-2146,0,0,10,0,12,38,-2453,-4,12,2,1,-100,28,7521,-27,-3,14,0,77,92,7700,0,0,-100,1,-74,-27,23217,11,56,100,0,-54,-51,-4400,0,0,-13,0,100,100,8472,-2,0,46,0,-85,36,-5599,0,0,12,0,35,-22,-24941,0,0,84,40,-100,62,-26900,10,0,53,26,-6,7,4463,0,-28,-54,3,-84,34,22640,0,0,-66,0,-19,-100,9133,-17,0,-55,0,-97,100,-8000,0,48,94,0,53,77,8405,0,0,-73,0,95,51,11942,0,0,-100,0,77,-20,1966,0,0,-40,0,92,-100,19736,-23,-16,-14,-7,0,15,-16000,-54,-56,-100,-100,0,12,12800,29,60,90,52,100,57,215,1,-51,-83,0,100,-16,-3134,-25,0,-87,0,100,41,16400,-3,26,-85,12,-89,-83,-667,0,0,-33,0,37,-95,-32394,0,0,59,0,-5,100,-573,0,-23,-43,-46,54,76,6685,0,0,71,-4,-24,0,2650,1,0,41,29,98,-86,9749,0,15,2,16,38,26,-9667,0,0,-98,-23,18,-32,6517,10,7,-4,25,30,-99,-500,-24,-46,-100,-17,-89,-96,-9700,0,0,-86,0,-53,-71,-18600,18,0,79,0,100,-3,-12104,-47,-56,-24,0,-21,-27,-18343,-33,-12,-93,0,-32,39,-700,54,19,100,0,83,100,-1829,18,0,35,0,100,-100,7201,0,28,45,0,72,-66,-13926,0,-9,-67,0,-9,100,3969,3,0,-44,0,-8,-100,4903,36,1,10,25,100,-31,5550,0,0,-81,0,9,35,9538,0,0,-58,0,100,2,-30600,-27,-14,-78,0,-91,-58,23169,-7,11,-20,-12,-26,10,-94,-2,0,-62,-1,-22,-23,-25671,0,0,12,0,-51,34,-2492,0,0,26,0,3,45,-1507,27,-10,-42,0,100,-79,614,0,0,23,0,-99,34,2843,0,0,11,0,28,60,9200,-14,10,-60,18,-68,-78,34000,0,0,90,0,76,100,-3500,0,2,44,-9,85,100,-5357,0,0,14,0,-22,14,633,0,2,25,0,-63,-100,-22113,0,13,61,0,44,-81,1595,0,0,12,0,5,58,-5800,0,-19,-5,0,-100,-100,11066,0,43,32,12,-100,-85,-5324,0,11,100,0,54,-18,-23400,-30,-22,-95,-2,-100,-100,-1761,0,46,71,24,30,-21,-5336,0,0,-7,0,100,-75,-15000,0,-43,-74,-28,-89,-91,26339,-24,-11,42,-34,3,17,-16,-20,0,-48,0,30,-47,13175,0,0,-43,0,100,14,4793,-11,10,-12,-5,13,-17,2400,-12,-98,-45,-32,15,-14,30057,0,0,-100,0,17,-100,-1883,0,-7,-18,0,-2,-45,-1946,0,0,93,0,-100,29,-3541,0,17,100,0,77,-66,-2608,0,-2,22,0,-46,-12,-3801,-24,0,-21,0,49,100,-4071,0,0,20,0,-4,23,-28800,-54,13,-41,-9,-59,-83,-7755,-38,-72,-69,0,87,-12,-7629,-51,0,-4,0,74,100,-25592,43,35,71,0,-17,34,-3200,3,3,83,0,100,89,-10400,0,14,69,4,47,56,5400,7,15,98,0,46,32,-6693,0,0,98,0,-79,26,-20734,0,11,-19,40,-100,-100,-12791,0,-60,-48,0,100,100,-11619,0,0,-49,0,100,100,700,83,100,100,47,100,100,6639,1,10,100,0,-5,-100,-22175,0,0,-4,0,13,-30,-6681,0,16,79,48,41,-33,1870,0,0,50,0,-9,-26,-4629,0,0,-43,0,-79,-3,16987,0,0,43,0,84,-26,-22688,0,0,-88,0,100,33,19700,0,-18,-65,0,-36,-100,-300,0,-17,-6,-24,-98,31,4776,6,-11,64,0,-72,12,13800,65,52,100,32,82,100,14857,0,0,40,0,-99,-21,16231,0,4,12,0,66,31,4092,0,0,12,0,-75,-97,-9107,0,0,-11,-25,60,100,2172,0,0,56,0,-6,86,9613,0,0,-26,0,20,-16,-100,0,-18,-36,0,-100,-100,-18237,0,0,-65,0,100,100,-15772,0,0,53,0,-19,99,-8075,0,46,-36,39,-36,-3,3966,0,-4,-53,-3,-100,-7,5246,0,0,9,0,-31,-29,3648,0,-11,-33,0,4,-47,-3516,0,0,-8,0,5,-7,-6053,0,24,-45,0,-10,74,-12375,0,0,100,0,44,-94,11246,0,0,-11,0,-43,22,701,0,0,-74,0,100,-73,12873,0,0,62,0,-36,-63,-6871,0,0,-26,0,99,-66,-573,0,0,-69,-29,-34,47,-34080,0,-13,-31,0,44,-97,-9484,22,83,100,0,-49,-75,-7100,0,-36,-23,-13,-94,43,3408,0,-51,-42,-18,44,-24,-13800,0,-61,-49,-19,-44,-100,-18900,0,-31,-65,0,-100,-86,3797,0,0,-2,0,0,-15,5800,-10,0,16,0,-100,-98,-2996,0,0,-27,0,66,25,-1800,28,19,100,0,100,100,17122,0,51,-6,0,47,-60,11000,-13,-27,61,0,74,100,-9114,12,0,98,10,-69,25,-13960,15,0,55,-7,-9,100,3386,0,-1,-55,0,-53,23,553,-21,0,-16,-21,-100,48,-5980,-35,0,-100,0,-32,51,6903,-35,-10,-36,0,-12,54,-1759,0,0,25,0,26,40,14900,0,0,57,0,100,66,5211,0,0,-22,0,100,23,-33689,0,0,-7,1,32,-12,4700,22,43,58,5,59,72,-16078,9,-4,-89,0,93,-100,-715,0,0,-85,0,79,-74,25600,0,5,100,0,69,27,2949,0,0,37,0,-33,60,1300,0,-44,-100,0,-100,-94,-9374,-19,15,-70,-23,-25,12,-15900,-62,-62,-100,-56,-100,-66,-23390,0,0,64,-4,-67,100,8613,0,0,-4,0,-9,-85,-448,0,0,-94,0,45,-37,3537,0,0,100,0,-100,-4,-13736,0,0,18,0,4,99,-6167,0,0,14,0,45,2,5763,0,0,20,0,-93,82,-3921,11,2,25,16,92,-66,-21200,-8,-75,-100,-28,-28,-89,-8800,0,-21,-54,0,-100,-100,1926,0,0,-82,0,38,-4,-25446,0,0,30,42,100,-65,19400,48,27,88,98,100,54,682,34,25,-21,24,-9,-93,22916,0,0,66,9,27,-40,-23079,-34,-12,-65,0,44,83,24927,0,0,100,-5,-7,-90,-10500,13,0,42,0,83,100,22834,0,48,35,0,-54,-17,25689,2,15,-47,13,100,50,-7820,4,3,100,0,-40,-92,-28904,21,0,98,0,-94,-36,9852,8,36,62,66,76,-83,-34966,16,-6,30,0,100,-41,-17000,0,0,100,0,100,100,-15237,0,0,100,0,-35,3,4161,-25,-14,53,0,-100,-19,18269,-3,0,-100,0,0,-37,-2100,0,51,-14,6,11,-68,-1528,0,0,-14,0,-2,-65,-26825,2,21,80,0,75,-36,-3151,0,0,-14,0,-8,-21,-5537,0,0,69,21,-100,-69,2298,3,0,21,30,-67,-100,17700,11,50,100,12,74,-44,-15045,20,0,-51,6,10,58,-21100,9,7,91,13,90,11,15100,5,57,95,29,81,36,-22800,0,0,-100,0,-100,-100,5200,-19,0,58,0,98,97,-19976,-38,15,-22,-20,-67,-43,6906,0,0,100,0,-100,19,6286,13,0,100,6,41,-54,-5000,0,1,100,0,85,100,-8461,22,17,-97,7,-18,-100,-25061,0,5,-24,0,7,79,13574,-9,18,-81,-8,28,62,24227,0,57,73,0,-100,-7,2506,3,20,50,13,74,-87,-2089,0,0,29,0,16,-84,994,0,-48,30,-25,-66,100,21700,100,99,100,14,100,90,-3900,0,0,-100,0,100,-13,10074,0,51,85,54,30,-41,-2272,13,0,3,0,96,-75,-453,0,-2,28,0,-30,35,1204,0,0,12,0,-7,-41,12247,0,13,-22,0,-31,54,26900,17,44,100,73,89,70,-9299,0,-33,21,0,-100,59,15500,0,0,11,0,100,100,14600,51,0,64,0,100,100,-23307,0,0,9,-27,100,3,}
Brain.accepted=0
local function losses(w,allow)
	local a,b=0,0
	for i=1,#anchors,7 do
	if allow and i%224==1 and not allow() then return end
	local residual=anchors[i]
	for j=1,6 do residual=residual-anchors[i+j]*w[j] end
	local e=A(residual*.01) local loss=e<90 and e*e/180 or e-45 if i<=#anchors/2 then a=a+loss else b=b+loss end end
	return a,b
end
local zeroA,zeroB=losses(Brain.baseWeights)
-- Shipped adapter accepted after 24 offline self-play games. Revalidate on this runtime.
local currentA,currentB=zeroA,zeroB
do
	local w={1.32247759,2.38854898,-1.07646216,.10574459,-.28993476,-.45881193}
	local a,b=losses(w)
	if a<zeroA and b<zeroB then Brain.delta=w currentA,currentB=a,b end
end
-- Held-out games. Compare legal decisions at the same node count on the actual device.
local suite={{"r1bq1r1k/1p1n2pp/2p5/p1b1pp2/4P3/1BP1NN2/PP1P1PPP/R1B1QRK1 b - - 1 14","f5e4"},{"3qk3/p3pp2/6rb/2pb1B2/7p/P2PQ3/2PN1PPP/1RB1K2R b K - 2 23","h6e3"},{"r3kbnr/ppp3pp/4b3/4p3/P1p5/4P3/1P3PPP/RNB1KB1R w kq - 0 10","b1a3"},{"r1bqk2r/pp1n1ppp/1bp5/8/8/2PN4/PPP1BPPP/R1BQK2R w KQkq - 3 10","c3c4"},{"rnbqrbk1/pp3ppp/5n2/3pp3/N7/P3P1N1/1P1PBPPP/R1BQK2R w KQ - 0 10","d2d4"},{"r3kbnr/pp3ppb/1qn1p2p/3p4/2pPPB2/2P5/PP1N1PPP/R1Q1KBNR w KQkq - 1 10","f1e2"},{"r1b1kb1r/ppq2ppp/2n5/4p3/3P3n/2N2B2/PPP1NPPP/R1BQK2R w KQkq - 2 10","f3e4"},{"1r2kb1r/pp3ppp/1qp1pn2/5b2/3P4/1QN2N2/PP2PPPP/R3KB1R w KQk - 0 10","b3b6"},{"rnbq1rk1/pp3ppp/3b1n2/3pp3/8/1P1P1NP1/P2QPPBP/RNB2RK1 w - - 1 10","c1a3"},{"r2qk2r/pb1nbppp/2p1pn2/1p6/2pPPB2/2N2N2/PPQ1BPPP/R4RK1 w kq - 6 10","e4e5"},{"r2qk2r/ppp1bppp/2n5/5b2/1n6/2NP1NP1/PP2PPBP/R1BQK2R w KQkq - 1 10","e1g1"},{"r1bqk2r/pp3p1p/2np1npb/2p1p3/4P3/N1P2NP1/PP1PQPBP/R1B1K2R w KQkq - 3 10","d2d3"},{"r1bq1rk1/pp3ppp/2n1pn2/2b5/2p5/2N1PN2/PPQBBPPP/R3K2R w KQ - 0 10","e2c4"},{"r1bq1rk1/ppp2pp1/3p1n1p/8/1bBQP3/2N5/PPP2PPP/R1B1R1K1 w - - 0 10","c4f7"},{"rn1qr1k1/pp3ppp/2pb1n2/3p4/3P2b1/P1N1PNP1/1P3PBP/R1BQK2R w KQ - 7 10","e1g1"},{"rn1qk2r/5pp1/1ppbpn2/p2p1b1p/Q1PP4/P1N1P3/1P1N1PPP/R1B1KB1R w KQkq - 2 10","f1e2"},{"r3k1nr/pppbbppp/n3p3/1B6/4N3/1P3N2/P1P2PPP/R1B1K2R w KQkq - 2 10","b5a6"},{"r1bq1rk1/p2p1ppp/2p1pn2/8/Bb2P3/2N1B3/PPP2PPP/R2QK2R w KQ - 0 10","e3d2"},{"r1bq1rk1/pp1nbppp/2p1p1n1/4P3/P1Bp4/5N2/1PPPQPPP/RNB1R1K1 w - - 7 10","d2d3"},{"rnb1k2r/ppn2ppp/4p3/2N5/3q4/3B4/PPP2PPP/R1BQK2R w KQkq - 0 10","c1e3"},{"r1bqk2r/ppppp2p/5b1B/3Pnp2/7p/2N3P1/PPP1PPBP/R2QK2R w KQkq - 0 10","e2e4"},{"r2qk1nr/ppp2p2/2nbb3/3pp2p/1P1PP1p1/2PB4/P2NNPPP/R1BQK2R w KQkq - 1 10","b4b5"},{"rnbk3r/ppp1bpqp/3ppn2/1N6/3PP3/4BN1R/PPP2PP1/R2QKB2 w Q - 6 10","e4e5"},{"r1bqk2r/p1p2pp1/2n4n/1p1pp2p/4P2P/P1PP1PP1/P5B1/R1BQK1NR w KQkq - 0 10","d1e2"},{"r1bqk2r/ppp1npbp/2n3p1/1B1p4/3PP3/2N5/PP3PPP/R1BQK1NR w KQ - 1 10","e4d5"},{"r1b1k1nr/2p1qppp/p1pb4/8/2pP4/4BN2/PP3PPP/RN1Q1RK1 w kq - 0 10","f1e1"},{"2kr1bnr/ppp3pp/2n2p2/1B2P1B1/4N1b1/8/PPP2PPP/R3K1NR w - - 0 10","e5f6"},{"r1bqk2r/4npbp/p1ppp1p1/2p5/P3PP2/2N2N2/1PPP2PP/R1BQ1RK1 w kq - 1 10","d2d3"},{"2b1k2r/1p1nnp1p/3p4/r3b1B1/2P4P/P5P1/R3PPB1/1N3RK1 w k - 5 18","g5d2"},{"r3k2r/ppp1bppp/4bn2/8/2Pp4/3P1B2/Pq1B1PPP/R2QR1K1 w kq - 0 16","a2a4"},{"r2qk2r/p2bppbp/1p3np1/1BnP4/3Q1B2/2N1P3/PP3PPP/R3K1NR w KQkq - 2 10","b5d7"},{"3k3q/8/p1p4N/3p4/8/K4P1P/8/8 w - - 1 52","h6f7"},{"r1bqk2r/1pp1bpp1/2n2n1p/4p3/p1Pp3P/P2P1NP1/1P2PPB1/RNBQK2R w KQkq - 1 10","b2b4"},{"rnbq1k1r/2p2pp1/p3pn1p/1p6/1bpP4/2N2N1P/PP1BPPP1/R2QKB1R w KQ - 0 10","a2a3"},{"r2qk1nr/1pp3pp/2n1bp2/p3P3/1bPp3N/6P1/PP1NPPBP/R1BQ1K1R w kq - 2 10","d2e4"},{"r1b1kb1r/1pppnpp1/p4q2/nB2p1N1/PP2P3/2NP3p/2P2PPP/R1BQ1RK1 w kq - 0 10","b4a5"},{"rn1qk2r/p2p1ppp/1p1bbn2/2p1N3/8/2NB1Q2/PPP2PPP/R1B1K2R w KQkq - 6 10","e5c4"},{"r2qk2r/pbp2ppp/2p5/1p1nP3/1bBP4/2N2Q2/PPP2PPP/R1B1K2R w KQkq - 0 10","c4b3"},{"r1b1k1nr/pp1p2pp/1q3p2/n2B4/1b2P3/5N2/PP3PPP/RNBQK2R w KQkq - 5 10","b1c3"},{"rnbq1rk1/pp3pp1/4pn1p/3p4/1bPp4/1QN1PN2/PP2BPPP/R1BR2K1 w - - 0 10","b3b4"},{"r1b1k2r/ppp1qppp/1bn5/4p3/2B1Nn1P/3P4/PPP2PP1/R1BQK1NR w kq - 1 10","g2g3"},{"r3kbnr/p1p3pp/2p2p2/4pb2/3P4/1PN5/P1P1QPPP/qNB1K2R w Kkq - 0 10","d4e5"},{"r1b1r1k1/1pppqpp1/p1nb1n1p/4p3/3PP2N/2PB4/PP3PPP/RNBQR1K1 w - - 2 10","d4d5"},{"r1bqk2r/1pp1n1pp/2pb1p2/p7/1P1QP3/4BN2/P1P2PPP/RN3RK1 w kq - 0 10","c2c3"},{"rn1qk2r/1bp2ppp/p3pn2/bp6/2pP2P1/P1N2N2/1P2PPBP/R1BQK2R w KQkq - 2 10","g4g5"},{"r1bqkb1r/ppp2ppp/8/8/3p4/2Q5/PPP2PPP/R1B1KB1R w KQkq - 0 10","c3g3"},{"r1q1kb1r/pp1npppp/2p1bn2/4N3/3P1BP1/2N5/PPP1BP1P/R2QK2R w KQkq - 0 10","d1d2"},{"r1b1nrk1/1pp2ppp/2p2q2/p1b5/4P3/2NP4/PPP1BPPP/R1B1QRK1 w - - 2 10","g1h1"},{"r1bq1rk1/pp3ppp/2n2b2/2pnp3/8/1PN1PN2/P2PBPPP/1RBQ1RK1 w - - 1 10","c1a3"},{"r1bqk2r/pppp1pb1/2n4p/8/4P1p1/4BN2/PPPQ1PPP/R3KB1R w KQkq - 0 10","f3d4"},{"r3k1nr/p2qp2p/p1p2ppb/P2p4/3P2b1/4PNB1/1PPN1PPP/R2QK2R w KQkq - 0 10","e1g1"},{"rnb1kb1r/1p3pp1/p3p2n/2p3Np/2B1P3/5P2/PPPN2PP/R1B1K2R w KQ - 0 10","a2a4"},{"r2qkb1r/1bpp1p2/p1n2np1/7p/Q3P3/4B2P/PPPNBPP1/R3K1NR w KQkq - 0 10","g1f3"},{"rnbq1rk1/pp3pp1/4pn2/b2p3p/2P2B2/P3PN2/1P1NQPPP/R3KB1R w KQ - 2 10","b2b4"},{"rnb2rk1/pNp2pp1/7p/P2Q2P1/1q2nP2/5B2/1PP4P/R4R1K w - - 0 23","d5e4"},{"r1bqkb1r/5ppp/2p2n2/p1ppp3/P3P3/1N1P4/1PP2PPP/RNBQK2R w KQ - 1 10","e1g1"},{"r3k1nr/pp2bppp/2n5/qBpN4/3P2b1/5N2/PPP2PPP/R1BQK2R w KQkq - 1 10","c2c3"},{"1rq1kb1r/Q1pnppp1/5n2/3pN3/3P3p/P1N5/1Pb1PPPP/R1B1KB1R w KQk - 1 10","b2b4"},{"rnbq1rk1/pp2bp1p/2p2p2/3p4/1P6/P1N2N2/2PPQPPP/R3KB1R w KQ - 2 10","e2d3"},{"1rbqk2r/ppppnppp/5n2/PP6/3pP3/2N5/2PP1PPP/R1BQKB1R w KQk - 0 10","e4e5"},{"r6k/1p4pp/2p5/p1p1N1pq/P3P1b1/2N1R1P1/1P5P/4R1K1 w - - 2 24","e5g4"},{"rn1q1rk1/ppp2pp1/4b2p/8/3P2n1/2N1P2N/PP1Q1PPP/R3KB1R w KQ - 0 10","f1e2"},{"r3kqnr/ppp2pp1/2nb3p/3p4/3P2b1/P2BBN2/1PP2P1P/RN1Q1RK1 w kq - 1 10","b1d2"},{"rn1qk1nr/3b2pp/pp1bp3/3pNp2/3P4/2N5/PPP1BPPP/R1BQR1K1 w kq - 4 10","e2h5"},{"rnbqk2r/p2pbppp/4p1n1/2p1P1B1/8/N4N2/PPP1BPPP/R2Q1RK1 w kq - 4 10","g5e7"},{"r1bqkb1r/pp3ppp/4p3/8/1nPpB3/8/PP3PPP/RNBQ1RK1 w kq - 0 10","b1a3"},{"rnb1r1k1/pp2bppp/1q3n2/2pp4/3P4/2PB1N1P/PP3PP1/RNBQK2R w Q - 1 10","b2b3"},{"r1bqk2r/ppp2pbp/2np1np1/8/2PNP3/2N1BP2/PP1Q2PP/R3KB1R w KQkq - 3 10","e1c1"},{"rn1qk1nr/pbp1bppp/8/1P1pP3/4P3/2P3PN/1P3P1P/RN1QKB1R b KQkq - 0 10","b8d7"},{"1r1q1rk1/1b1npp2/1p1p2p1/2pP2Bn/Q1PbP3/2N2P2/PP2B1PP/R3K2R w KQ - 3 15","a4c2"},{"6r1/p1bk1p2/1pR3b1/3P3p/7R/1P3P2/P4P2/6K1 w - - 1 31","h4a4"},{"r1bqk2r/p2ppp2/np3npp/2P5/4P3/4BN2/P1PNBPPP/Q4K1R w kq - 0 10","c5c6"},{"rn1qr1k1/pp3ppp/4bn2/2bp4/8/3B1N1P/PPP1QPP1/RNB1K2R w KQ - 3 10","c1e3"},{"r2qk1r1/pppb3p/2n1pp1p/1B1pP3/1b1P3P/2N2N2/PPP1QPP1/R3K2R w KQq - 6 10","e1c1"},{"rnb2rk1/pp3ppp/3qpn2/3p4/2P5/2N1PN2/PP2BPPP/R2QK2R w KQ - 2 10","e3e4"},{"rn1qk2r/pp2ppbp/3p1np1/2pP4/P1B1P3/2N2Q1P/1PP2PP1/R1B1K2R w KQkq - 1 10","a4a5"},{"r1b2k1r/pp2qp1p/n1p2n2/2Pp4/4p3/2NP4/PP2PPPP/R1BQKB1R b KQ - 0 10","a6c5"},{"r3k1nr/ppp2ppp/8/2b5/Pn1N2b1/5N2/1PP2PPP/R1B1KB1R w KQkq - 1 10","c2c3"},{"3r1knr/p1p2qpp/3b4/5b2/3N1P2/2N5/PPP3PP/R1BQR1K1 b - - 0 14","d6c5"},{"rnbq1rk1/pp2bppp/2p2n2/3p4/3P4/2P2NP1/PP3PBP/RNBQ1RK1 w - - 2 10","a2a4"},{"r1bqk2r/1p2nppp/1bpp1n2/pP2p3/P1B1P3/2PP1N1P/5PP1/RNBQK2R w KQkq - 0 10","b5c6"},{"rnbq1k1r/ppp2pb1/4p3/3p2pp/P2P3P/2N1P3/1PPQ1PP1/R3KBNR w KQ - 0 10","h4g5"},{"r1bqr1k1/ppp2ppp/2np1n2/2bBp3/2P5/2NP1N2/PP3PPP/R1BQR1K1 w - - 0 10","c1g5"},{"rn1qkb1r/pbpp2pp/4pp2/2PnP1N1/1p1P4/5QP1/PP3P1P/RNB1KB1R w KQkq - 0 10","g5e4"},{"rnb1k2r/pp2bppp/2ppq3/2n5/6P1/2NPBN2/PPP1QP1P/R3KB1R w KQkq - 1 10","e1c1"},{"r1b1kb1r/pp1n1ppp/2p1pn2/3p4/3P1B1P/2P1PN1q/PP1NBP2/R2QK1R1 w Qkq - 2 10","d1c2"},{"2rq3r/pp1pkppp/2n2n2/4p3/4P3/2bB4/PPP2PPP/R1BQK2R w KQ - 0 10","b2c3"},{"1rb2rk1/ppN2ppp/3p4/n1b3N1/8/6P1/PP2B2P/R3KR2 w Q - 2 17","a1d1"},{"rnb1k2r/ppq2ppp/3bpn2/8/3P4/PpN2N2/4BPPP/R1BQK2R w KQkq - 0 10","c3b5"},{"rnbq1rk1/4bppp/p2p1n2/1p2p3/2B1P3/1NN1B3/PPP1KPPP/R2Q3R w - - 0 10","c4d5"},{"r1bqk2r/p2p1ppp/2p1pn2/8/4Pb2/P1N2Q2/1PP2PPP/R3KB1R w KQkq - 0 10","f3f4"},{"1rb1kb1r/ppN1pppp/8/2P5/6n1/4P3/P1n1KPPP/1R3BNR b k - 2 14","e8d7"},{"2r2rk1/p2bnppp/5q2/QBp5/3N1B2/2P5/P1P2PPP/3R1RK1 b - - 4 17","d7b5"},{"2r2k1r/1pp1bp2/p3bn1p/3p4/2N3p1/6B1/PPP2PPP/RN2R1K1 w - - 1 18","c4e5"},{"r1bq1rk1/1pp1bppp/2n1pn2/p7/2pP4/1QN1PN2/PP1BBPPP/R4K1R w - - 0 10","e2c4"},{"r1b1k1nr/p1ppbppp/1p6/8/4q3/5N2/PPPPBPPP/R1BQ1RK1 w kq - 0 10","f1e1"},{"r1bq1rk1/pp3ppp/4p3/2bp4/1n2PQ2/3B4/PPP1NPPP/RN2K2R b KQ - 4 11","b4d3"},{"r1bqk2r/ppp1b1pp/2np1p2/1N2p3/2PP4/5N2/PP2QPPP/R1B2K1R w kq - 1 10","d4d5"},{"r2q1rk1/pp1b1ppp/2n1p3/1B1p4/3N4/5Q2/PBPn1PPP/2KR3R w - - 3 13","d4c6"},{"rnb2b2/ppk5/4qN2/2p1pp1Q/6P1/3P3P/PPP2P2/R1B3KR b - - 0 19","e6f6"},{"r1b1k2r/pp2bppp/1qp2n2/n2p2B1/P2P4/5NP1/1P2PPBP/RN1Q1RK1 w kq - 2 10","b1d2"},{"r2qk1nr/1pp2pp1/p1pb2p1/8/4P1P1/7P/PPPP1P2/RNBQ1RK1 w kq - 0 10","d1f3"},{"r1b1kb1r/p2p1ppp/2p5/qp1nP3/3p4/2P5/PP1PBPPP/RNBQ1RK1 w kq - 1 10","c3d4"},{"rnb1k2r/ppppbppp/1q6/4P3/2B5/5N2/P1PB1PPP/R2Q1RK1 w kq - 4 10","d2g5"},{"r1bq1rk1/pppp1ppp/2n2n2/3N4/4P3/8/PPPQ1PPP/2KR1BNR w - - 3 10","d2f4"},{"r3kbr1/1pp1np2/8/4p1Bp/bn2P3/2N2N2/1P2KPPP/R2R4 w q - 0 16","a1a4"},{"rn1qkb1r/pp2npp1/4p1b1/3pP1Pp/3p1N1P/2N5/PPP2P2/R1BQKB1R w KQkq - 0 10","c3b5"},{"rnbq1rk1/ppp2pp1/5n1p/3p4/2PNp3/P1P5/RP2PPPP/2BQKB1R w K - 0 10","c4d5"},{"rn2kb1r/pp1q1ppp/5n2/2pp4/3P4/5N1P/PPP2PP1/RNBQK2R w KQkq - 0 10","e1g1"},{"rn1q1rk1/ppp2ppp/1b1p1n2/3Pp1B1/2B1P1b1/2P2N2/PP3PPP/RN1Q1RK1 w - - 1 10","h2h3"},{"rnbqk2r/pp3p1p/2p3p1/2P1b3/3Pp3/4P3/PP1B1PPP/R2QKB1R w KQkq - 0 10","d4e5"},{"r3kbnr/ppqn2pp/2p1p3/4pb2/2BP1N2/2N5/PP1B1PPP/R2QK2R w KQkq - 0 10","c4e6"},{"3r3r/p7/7p/2p1nkpB/4pp2/2b4P/PP2NPP1/1R3RK1 b - - 1 28","c3d4"},{"r1b1k2r/pp2nppp/2n1p3/q2pP3/2pP4/2P2N2/P1PQBPPP/R1B2RK1 w kq - 3 10","a2a4"},{"rnb2rk1/ppq1b1pp/2p1pn2/3p4/2PP1Np1/8/PP1NPPBP/R1BQ1RK1 w - - 2 10","f4d3"},{"r2qkb1r/ppp1p3/2n2pp1/6B1/3P4/2N1P3/PP3KP1/3R1B1R w kq - 0 13","h1h8"},{"r1bqkb1r/pp3pp1/2n4p/3pPp2/3P4/2N2N2/PP3PPP/R1BQK2R w KQkq - 0 10","c1d2"},{"r1b1k2r/pp1n1ppp/1q2pn2/2bp4/2P5/2NQPNB1/PP3PPP/R3KB1R w KQkq - 3 10","d3c2"},{"r3kb1r/pp2pppp/2n5/3n1b2/8/2Pp1N2/PP2BPPP/RNB1K2R w KQkq - 0 10","f3h4"},{"rnbqk2r/ppp1bpp1/4p2p/3pN3/2PP1P2/2N5/PP2KPPP/R2Q1B1R w kq - 3 10","e2e1"},{"rnbq1rk1/1p2bppp/2p5/p2pQ3/8/2P1BN2/PPP2PPP/2KR1BR1 w - - 0 10","e3d4"},{"rn2k2r/pp3ppp/1q2b3/3n4/1b1P4/2N2N2/PP2BPPP/R1BQK2R w KQkq - 4 10","d1d3"},{"r1bq1rk1/1pppbppp/n3pn2/p2P2B1/2P5/1QN2N1P/PP2PPP1/3RKB1R w K - 1 10","e2e4"},{"r1b1kb1r/p1qnnppp/4p3/1p1pP3/2p4P/3P1NP1/PPP1QPB1/RNB2RK1 w kq - 0 10","d3d4"},{"1rbqkb1r/p1pn1ppp/1p2p3/8/3PB3/2P2N2/P4PPP/R1BQK2R w KQk - 2 10","e1g1"},{"3rkbnr/pp3ppp/1qn1p3/3pPb2/P2p4/5N2/1PP1BPPP/RNBQ1RK1 w k - 1 10","a4a5"},{"r1bq1rk1/ppp2ppp/2p2n2/8/1b2P3/2N2N2/PPPP1PPP/R1BQR1K1 w - - 3 10","h2h3"},{"r1b2bnr/1p2k2p/2p2B2/p2p4/3N4/2N2B2/PPP2PPP/2R1K2R b K - 0 13","g8f6"},{"r1bqk2r/pp2nppp/2n1p3/b2pP3/3P4/PpN2N2/2PB1PPP/R2QKBR1 w Qkq - 0 10","c2b3"},{"r1b1kb1r/1pq2ppp/p1nppn2/8/2B1P3/2N2N2/PP2QPPP/R1BR2K1 w kq - 2 10","c1f4"},{"r1b1k1nr/p4ppp/8/1p2B3/3pp2P/PPq5/2PQ1PP1/R3KB2 w Qkq - 0 16","f1b5"},{"r1b1k2r/pp1n1pbp/2pp2p1/q3p3/P1PPn3/R1N1PN1P/1P2BPP1/2BQK2R w Kkq - 5 10","e1g1"},{"r2qk2r/pppb1ppp/5n2/2bpp3/2Pn2P1/P1N5/1P2PP1P/R1BQKBNR w KQkq - 1 10","g4g5"},{"N1b2k2/R2p3p/1p6/2b2pp1/P7/5NKP/1r1B1PP1/7R b - - 1 27","c5d6"},{"r1bqkb1r/p4ppp/2p2n2/8/2p5/2N5/PP2BPPP/R1BQK2R w KQkq - 0 10","d1a4"},{"r2qk2r/ppp1npp1/2nb3p/4p3/2P3b1/1P1P1NP1/P4PBP/RNBQ1RK1 w kq - 1 10","h2h3"},{"r1b1k2r/pp1pp1bp/7p/n7/4P3/2N2N2/PPP2PPP/R3KB1R w KQkq - 0 11","c3d5"},{"r1bq1rk1/ppp2ppp/2np1n2/8/3PP3/2N1B3/PPP1B1PP/R2QK2R w - - 4 10","d1d2"},{"r3k1nr/pppbqppp/2n2b2/8/3p4/4P3/PPPNBPPP/RNBQK2R w KQkq - 0 10","e3e4"},{"rn1q1rk1/1bp1bppp/pp2pn2/8/P1BP4/4PN2/1P1NQPPP/R1B1K2R w KQ - 0 10","b2b3"},{"r3kb1r/pppq1ppp/2nn4/1B1p4/3P4/2P5/PP3PPP/RNBQK2R w KQkq - 1 10","b5e2"},{"1r2kb1r/pp1q1ppp/4pn2/2pp4/3P1P2/2P1P3/PP4PP/RN1QK1NR w KQk - 1 10","d1e2"},{"r1bq1rk1/4ppbp/p1pp1np1/2p5/4P3/2PP1NP1/PP3P1P/RNBQR1K1 w - - 0 10","b1d2"},{"r1bqk2r/pp1nppb1/5npp/2pPN3/2BP4/1PP2Q2/P4PPP/RNB1K2R w KQkq - 1 10","e1g1"},{"r3kb1r/ppp2ppp/2n1b3/7q/3pN3/5N2/PPP2PPP/R1BQR1K1 w kq - 1 10","e4g5"},{"r2qkb1r/pp1b3p/2n1pp2/2pp3P/3P2n1/2N2N2/PPP1BPP1/R1BQK2R w KQkq - 2 10","a2a3"},{"rnb2kr1/ppp1npbp/4p3/6P1/2pqP3/2N2N2/PP1BKPP1/2RQ1B1R b - - 3 10","d4d6"},{"r1bq1rk1/ppp2ppp/8/3nn3/1b1N4/2N1P3/PP2BPPP/R1BQK2R w KQ - 0 10","c1d2"},{"rnb1k2r/ppp1qppp/1b1p4/3Pp2n/2B1P3/2P2N2/PP1N1PPP/R1BQ1R1K w kq - 3 10","a2a4"},{"rn1qkbnr/1bp2ppp/p3p3/4N3/Pp1PN3/4B3/1PP1BPPP/R2QK2R w KQk - 3 10","e2f3"},{"rn2k2r/p2q1p2/3Rp1p1/2p1P2p/4N3/5NPP/nP3P2/1K5R w kq - 0 22","e4f6"},{"rn2kb1r/1pq2ppp/p2ppn2/8/Pp2P3/2N5/2PPNPPP/R1BQ1RK1 w kq - 0 10","c3a2"},{"2kr1bnr/pppq2pp/2n5/4pp2/8/P1PP1Q2/1P1N1PPP/R1BK1B1R w - - 0 10","d1c2"},{"rnb1kb1r/pp2q1p1/2p1pn1p/8/3PN3/6Q1/PPP2PPP/R1B1KB1R w KQ - 1 10","f1d3"},{"r2qkb1r/1bpp1ppp/2n2n2/p3p3/P3P3/1Bp2N2/1P1P1PPP/RNBQR1K1 w kq - 0 10","b2c3"},{"r2qkb1r/pp1bpp1p/5np1/nQ1p4/3P4/2N1BNP1/PP2PP1P/R3KB1R w KQkq - 6 10","b5d3"},{"r1b1k1nr/pppp1ppp/8/3N4/6Pb/7P/PPP2P2/R1B1KB2 w Qkq - 2 14","d5c7"},{"r1bqk2r/2ppbp1p/p1n2n2/8/1p2P3/1B2BN2/PPP2PPP/RN1QK2R b KQkq - 2 10","a6a5"},{"r1b1kb1r/ppppn1p1/6p1/3PP3/q2B1p2/2P5/PP3PPP/RNQ1KB1R b KQkq - 4 13","e7d5"},{"r1b1k1nr/pp3ppp/2p1p3/8/1b2P3/2N1B3/PPP2PPP/2KR1B1R w - - 2 10","e3d4"},{"r2qk1nr/pp2bpp1/2n1p2p/2PpP3/PP4b1/2P2N2/4BPPP/RNBQK2R w KQkq - 0 10","f3d4"},{"rnb1kbr1/1p1p1p1p/2q1pn2/p3P3/P2P3P/3B4/1P3PP1/RN1QK1NR w KQq - 1 12","e5f6"},{"1r1qk2r/1pp1b1pp/2n1pn2/p2p1p2/Q1PP2b1/P3PN2/1P1NBPPP/R1B1K2R w KQk - 0 10","h2h3"},{"rn1q1rk1/ppp1bppp/4pn2/5b2/1P1P4/2P2N1P/P3BPP1/RNBQ1RK1 w - - 1 10","a2a4"},{"rn1qk1nr/p4ppp/1p2p3/2ppP3/3P3P/P1Pb4/2P2PP1/R1BQK1NR w KQkq - 0 10","c2d3"},{"r1bqk2r/pp2bppp/2nnp3/3p4/3p1B2/N1P2N2/PP3PPP/R2QKB1R w Qkq - 0 10","f3d4"},{"rnbqk2r/p1p1ppb1/1n4p1/1N2P2p/P1pP4/5NP1/1P3P1P/R1BQKB1R w KQkq - 0 10","a4a5"},{"rn1qkb1r/pp2pbpp/2p1p2n/3p4/5P2/2N2N1P/PPPPB3/R1BQK2R w KQkq - 2 10","d2d4"},{"rnbq1rk1/p1p2ppp/1p1pp3/8/2PP4/P1Q2N2/1P2PPPP/R3KB1R w KQ - 0 10","e2e3"},{"r1bqkb1r/p4p1p/1pn1pn2/2pp2p1/2P1P3/3P1NP1/PP1N1PBP/R1BQK2R w KQkq - 0 10","f3g5"},{"rnb1k2r/ppp2p2/4p3/3pP1Bp/1b1n4/2NB4/PPP2PPP/R3K1NR w KQkq - 0 10","e1c1"},{"rb1qk1nr/pp1b1ppp/2n1p3/1Npp4/6P1/1P2PN2/P1PP1P1P/R1BQKBR1 w Qkq - 7 10","c1b2"},{"r1bqkb1r/1p2pppp/p2p1n2/8/P2nPB2/2N5/1PP1BPPP/R2Q1RK1 w kq - 0 10","d1d4"},{"rnbqkb2/ppp3pr/6N1/3p1p2/3Pn2p/6P1/PP2PPBP/RNBQ1RK1 w q - 0 10","f2f3"},{"r1bBk2r/ppp2pp1/8/3pPN1p/1n4n1/2N5/PPPKQbPP/R4B1R b kq - 1 11","c8f5"},{"r1bqkb1r/pp1p1ppp/2p3n1/8/2BQP3/7P/PPP2PP1/RNB2RK1 w q - 0 10","f1d1"},{"rnbq1rk1/pp3ppp/4pn2/4P1B1/1bBp4/2N2N2/PP3PPP/R2QK2R w KQ - 0 10","f3d4"},{"4r1r1/p1k5/2pb1n1p/3p4/P2P4/2N5/2P2Q2/2K2B1R b - - 1 36","d6a3"},{"r1b1k2r/pp1n2pp/2n1pq2/2bp4/5B2/2NB1N2/PPP2PPP/R2QK2R w KQkq - 0 10","f4g3"},{"rnbqkb1r/p2p1ppp/1pp1pn2/3P4/2P5/2N3P1/PP2NPBP/R1BQK2R w KQkq - 1 10","e1g1"},{"rn1qkbr1/1pp1pppp/1p6/8/1P1p4/3B3b/P4PPP/RNBQK2R w KQq - 0 10","g2h3"},{"1rbqkb1r/pp2nppp/2n1p3/3pP1B1/3P4/5N2/PP2BPPP/RN1QK2R w KQk - 7 10","b1c3"},{"rnbq1rk1/1p2ppbp/2p2np1/p7/2BP4/2N2N1P/PPP2PP1/R1BQR1K1 w - - 0 10","a2a4"},{"3R4/4n1kr/8/6pp/4P3/1b4P1/PP3P1P/6K1 w - - 1 27","a2b3"},{"r2qk1nr/ppp2p2/4p3/3p2pp/1n1P4/1P1PPN2/1B3PPP/R2QK1NR b KQkq - 1 10","g5g4"},{"rnbq1rk1/2p2ppp/pp2pb2/8/P2P1B2/2P2N2/1P3PPP/R2QKB1R w KQ - 0 10","d1c2"},{"r2q1rk1/pp1nppbp/3p1np1/2pP4/2P1P3/2N2b1P/PP2BPP1/R1BQ1RK1 w - - 0 10","e2f3"},{"r1b2rk1/p1p2ppp/2p5/3p4/1b1Pn1Pq/2N2Q1P/PPP2P2/R1B1KB1R w KQ - 1 10","a2a3"},{"rnbq1rk1/pp3ppp/1b3n2/3p4/1P6/P1N1P3/2Q2PPP/R1B1KBNR w KQ - 1 10","c1b2"},{"r2qkb1r/pb1p1ppp/4p3/3nP3/1p1N3P/3Q4/PP2BPP1/RNB3KR b kq - 0 12","d8c7"},{"rnb1kb1r/2pnqppp/p3p3/4P3/Pp6/2N2N2/1PP2PPP/R1BQKB1R w KQkq - 0 10","c3e2"},{"1r1qk2r/p3bppp/2nppn2/1pp5/4P1b1/2PPBN2/PP2BP1P/RN1QK2R w Qk - 4 10","h1g1"},{"rqb1kbnr/1p1p1ppp/8/1p2p3/1n2P3/2N1B1Q1/PPP2PPP/R3KB1R w KQkq - 2 11","e1c1"},{"r1bqk2r/pp2bp2/3p1npp/2p1p1B1/2BnP2P/2NP4/PPP2PP1/R2QK1NR w KQkq - 0 10","g5f6"},{"r3k2r/pppqbppp/2n3n1/3p1b2/1PP5/P1Q1PN2/3N1PPP/R1B1KB1R w KQkq - 1 10","c4d5"},{"r1br2k1/pp2bppp/2n1pn2/2P5/4P3/2N1B3/PPP1N1PP/R3KB1R w KQ - 0 10","a1d1"},{"r1bqk2r/p3bppp/2p1p3/3p4/4PBn1/2N5/PPPQ1PPP/R3KB1R w KQkq - 0 10","e4d5"},{"2bk3r/1p1n1pN1/7p/P1b1p1PQ/3p1P2/7P/2Pn4/5K2 w - - 1 28","f1e2"},{"r1bqkb1r/pp4pp/n1p1p3/1N1n1p2/2PPB3/8/PP1B1PPP/R2QK1NR w KQkq - 0 10","c4d5"},{"rn1q1rk1/p2p1p1p/b2b1np1/2pP4/8/2N2N2/PP1BPPPP/R2QKB1R w KQ - 2 10","g2g3"},{"r2qk2r/pp2npb1/2np2pp/2pNp3/P3P1b1/3P1NP1/1PP2PBP/R1BQ1RK1 w kq - 3 10","h2h3"},{"1rbk3r/p1p3p1/2pb1p2/8/2BP3P/4N1p1/PP3P2/R1BR2K1 b - - 0 20","g3f2"},{"1rb1kb1r/pppnpppp/1q3n2/1N6/1P1P4/P2B4/2P1NPPP/R1BQK2R w KQk - 7 10","c1f4"},{"r1bq1rk1/1p2ppbp/p1np1np1/8/4P3/1NN1B2P/PPP1BPP1/R2QK2R w KQ - 3 10","c3d5"},{"r1b1k2r/pp2qppp/2n2n2/3p4/1bpP4/2P2NP1/PP3PBP/RNBQK2R w KQkq - 1 10","c1e3"},{"r1bq1rk1/1pp1nppp/4pn2/p2p4/2PP4/2N1PN2/PP2BPPP/R2QK2R w KQ - 2 10","h2h3"},{"r1b2rk1/pp2nppp/2n1p3/q1ppP3/3P2QP/P1P5/2PB1PP1/R3KBNR w KQ - 1 10","h1h3"},{"r1b1kb1r/pp2pp2/1qn4p/3p2pn/3P4/1QPB2B1/PP3PPP/RN2K1NR w KQkq - 6 10","b3b6"},{"r2qk2r/ppp2ppp/5n2/n4b2/PbBPp3/2N1P3/1P1QNPPP/R1B1K2R w KQkq - 3 10","c4a2"},{"r3k2r/ppp2ppp/2nqb3/8/2P1P1n1/5N2/PP1N1PPP/R2QKB1R w KQkq - 1 10","f1e2"},{"B1bb4/7k/PN4p1/K7/2P1p3/2n5/2P5/8 b - - 0 42","e4e3"},{"r2qk2r/pp1b1p2/2n1pb2/2pp2pp/6P1/P1N2N1P/1PPP1PB1/R1BQ1K1R b kq - 0 13","h5g4"},{"r2qk2r/pp2nppp/2bbp3/2p5/3pPBP1/3P1N2/PPP1NP1P/R2QK2R w KQkq - 4 10","h2h4"},{"rq3rk1/4n1p1/pp1p3p/4pp2/1P1p2b1/P1P2N2/3P1PPP/R2QRBKN b - - 1 20","e5e4"},{"r3kbnr/1pp2ppp/p1n1q3/4p2b/7N/2NP1P2/PPP3PP/R1BQKB1R w KQkq - 1 10","g2g4"},{"r2qk2r/pbpp1ppp/1p6/2nPp3/Q1P1P3/2P5/P5PP/R1B1KBNR w KQkq - 1 10","a4a3"},{"r3k2r/1pqb1p1p/2n1pp2/p2pN3/1b6/N7/2PPBPPP/R1BQK2R b Qkq - 5 12","f6e5"},{"r1bqk1nr/1p1pbp2/2n4p/p1pNp3/2P1P2p/3P1N2/PP2BPP1/R1BQK2R w KQkq - 0 10","d5e7"},{"r1bq1rk1/pp1pbppp/2n1pn2/1N6/2P1P3/2N1B3/PP2BPPP/R2QK2R w KQ - 7 10","d1d2"},{"r1bqkbnr/1p2pp1p/p1np2p1/2pN4/2P1PP2/3P1N2/PP4PP/R1BQKB1R w KQkq - 2 10","d3d4"},{"r3k2r/pb1p1ppp/nq2p3/1pbP4/2p1PB2/2N2N1P/PP3PP1/R2QKB1R w KQkq - 6 11","d1d2"},{"r2qk2r/pp3ppp/2n5/b3Pb2/4n3/P3PN2/1P1B1PPP/RN1QKB1R w KQkq - 1 10","f1b5"},{"r2k3r/pppnbppp/2p1b3/8/4P3/2PB4/PP1N1PPP/R1B1K2R w KQ - 5 10","d2f3"},{"rn1qk1r1/p2p1ppp/1p2pn2/8/1QPp4/B5PP/PP2PP2/RN2KBNb w Qq - 0 10","f2f3"},{"1rbqk2r/pppp1ppp/8/2b5/1n2P3/3QB3/PPP2PPP/RN2KB1R w KQk - 5 10","d3b3"},{"r1b1k2r/pp2bpp1/2n1pn1p/2P3B1/2B1PP2/2N5/PP4PP/3RK1NR w Kkq - 0 10","g5h4"},{"rnb1k1nr/ppp1b2p/8/4P1p1/2P1pp2/2N1B3/PP3PPP/2KR1BNR w - - 2 10","e3d2"},{"rnbq1rk1/1pp2pp1/3p3p/p1bPp2P/8/P3P3/1P1PNPP1/R1BQKB1R w KQ - 2 10","d2d4"},{"r4kr1/p1p1np1p/1p1q1p2/3P1b2/2BP4/2P1PQ2/P2N1PPP/R3K2R b K - 4 17","f5g4"},{"r2q1rk1/p2pbpp1/b1n1pn1p/1pp5/4PB2/2PP1N2/PP1NBPPP/R2QK2R w KQ - 4 10","e1g1"},{"r1q1kb1r/pQ3ppp/B1n2n2/3pp3/3P1Bb1/2P5/PP3PPP/RN2K1NR w KQkq - 0 10","b7c8"},{"r1bq1rk1/ppp2ppp/2B5/8/3b4/4B3/PPP2KPP/RN1QR3 b - - 1 11","d4e3"},{"1rbq1rk1/ppp2ppp/2nb1n2/8/2BPp3/4PN2/PP3PPP/RNBQ1RK1 w - - 0 10","f3d2"},{"r1bqk2r/4bppp/p1P5/2p1p2P/p1P4n/2NP1N2/PPQ2PP1/R1B1K2R b KQkq - 2 12","h4g2"},{"1rb3k1/ppp2rp1/2Pp1pq1/8/4R3/2P2NPp/P3BP1P/R1BQ2K1 b - - 4 19","g6e4"},{"rn2kb1r/pp3pp1/4pq1p/1P1p4/3P4/5N2/1PP2PPP/RN1QK2R w KQkq - 0 10","b1d2"},{"r1b2knr/pp2bppp/1qn5/1Bpp4/8/5N2/PPP2PPP/RNBQK2R w KQ - 4 10","b5c6"},{"2rqkb1r/1p1bpp1p/2np1np1/1P6/4P3/2N5/PP1N1PPP/R1BQK2R w KQk - 1 11","b5c6"},{"r1b1k2r/ppqpbppp/2n5/1BppP3/8/3P1N2/PPP2PPP/R1BQR1K1 w kq - 0 10","d3d4"},{"r1bq1rk1/3nppbp/pp1p1np1/2pP4/2P1PB2/1QN2N2/PP2BPPP/R3K2R w KQ - 0 10","a2a4"},{"r7/p2n3p/1ppk4/3Pp1r1/8/8/P1K1BPPP/3R1R2 b - - 0 22","c6c5"},{"r1b1k1nr/ppp1q1pp/1bn5/1B2ppN1/8/5N2/PPPP1PPP/R1BQK1R1 w Qkq - 2 10","b5c6"},{"r1b1k2r/ppq1bppp/2n2n2/2p1p3/3pP3/2PP1N1P/PP1NBPP1/R1BQR1K1 w kq - 0 10","a2a3"},{"r2qk2r/p4ppp/1pnbbn2/2ppp1N1/4P3/3P1PP1/PPPN2BP/R1BQ1RK1 w kq - 5 10","f3f4"},{"r3kbnr/pp4pp/1qn1b3/2p5/3pN3/2PP3P/PP2PPB1/R1BQK1NR w KQkq - 0 10","e4g5"},{"r1bq1rk1/pp1n1pbp/3p1np1/2pP4/4P3/2N5/PP1NBPPP/R1BQK2R w KQ - 3 10","a2a4"},{"rn1q1rk1/pppbppbp/5np1/8/2BP2P1/2N2N1P/PPP2P2/R1BQ1RK1 w - - 1 10","f1e1"},{"r2k3r/1pp2ppp/2p1bn2/p5B1/1b2P3/2N2P2/PPP3PP/R3KB1R w KQ - 2 10","e4e5"},{"r1b2rk1/pp1p1pbp/1q2p1pn/nNpPP2P/8/5N2/PPP1QPP1/R1B1KB1R b KQ - 4 10","h6f5"},{"r3kb1r/ppp2ppp/3p1q2/1N3b2/8/2N3P1/PPn2P1P/R1BQKB1R w KQkq - 0 10","e1d2"},{"r1b1kb1r/pp2q1pp/2p2P2/8/2Q1n3/4BN2/PPP2PPP/R3K2R b KQkq - 0 13","e4f6"},{"r1b1kb1r/ppq2ppp/2n2n2/4p3/2p4P/5NP1/P3PPB1/RNBQ1RK1 w kq - 0 10","b1a3"},{"r1bqk2r/ppp1b1Rp/2n1pn2/3p4/2PP4/4PN2/PP3P1P/RNBQKB2 w Q - 3 10","b1c3"},{"r1b1k2r/pp1p1ppp/2pb1qn1/1B6/P2P4/2N5/1PP2PPP/R1BQK2R w KQkq - 0 10","b5e2"},{"r2qk2r/pbp2pp1/1pnppn1p/8/P1PP4/2P1BN2/2Q1PPPP/R3KB1R w KQkq - 1 10","e3f4"},{"r1bq1rk1/2p2ppp/p1pb1n2/1p6/3NP3/2N4P/PPP2PP1/R1BQ1RK1 w - - 0 10","c1g5"}}
local verified
local function trial(line,w,allow)
	local b=fen(line[1]) local c=cache() metrics(c)
	c.collect=true c.fastRoot=true c.learnWeights=w
	local m,p=neuralRank(b,moves(b)) c.policy=p
	local function tick() return c.nodes<700 and (c.nodes%8~=0 or allow()) end
	for d=1,5 do c.quick=d==1 local v,u=search(b,d,-200000,200000,0,tick,uci(m),c) if not v or not u then m=Brain.refine(c,m) or m break end m=u end
	return uci(m)==line[2]
end
local function challenge(w,allow,notify)
	local wins=0 local nextHits={}
	for i,test in ipairs(suite) do
	if notify and i%4==1 then notify(0,i) end
	if not allow() then return end
	local before
	if verified then before=verified[i] else before=trial(test,Brain.delta,allow) end
	if not allow() then return end
	local after=trial(test,w,allow) if not allow() or before and not after then return end if after and not before then wins=wins+1 end nextHits[i]=after end
	if wins>0 then return nextHits end
end
local floorA,floorB=currentA,currentB
function Brain.validation() return currentA/384,currentB/384,zeroA/384,zeroB/384 end
function Brain.serialize()
	local fields={"LC14",Brain.games,Brain.samples,Brain.accepted}
	for j=1,6 do fields[#fields+1]=string.format("%.8f",Brain.delta[j]) end
	return table.concat(fields," ")
end
function Brain.restore(data)
	if type(data)~="string" or #data>220 then return false end
	local a={} for v in data:gmatch("%S+") do a[#a+1]=v end
	if #a~=10 or a[1]~="LC14" then return false end
	for i=2,10 do local v=tonumber(a[i]) if not v or v~=v or (i>4 and A(v)>8) or (i<=4 and (v<0 or v>1e9 or v~=F(v))) then return false end a[i]=v end
	local d={} for j=1,6 do d[j]=a[j+4] end
	local va,vb=losses(d)
	if va>floorA+.01 or vb>floorB+.01 or a[4]>a[2] then return false end
	verified=nil currentA,currentB,Brain.accepted=va,vb,a[4]
	Brain.games,Brain.samples,Brain.delta=a[2],a[3],d return true
end
local seeds={"e2e4 e7e5","d2d4 d7d5","e2e4 c7c5","c2c4 e5","g1f3 d5","e2e4 e6","d2d4 Nf6","e2e4 c6"}
function Brain.playGame(allow,showProgress,seed)
	local b=start() local samples,seen={},{}
	local ctx=cache() ctx.learnWeights=snapshot(Brain.delta) ctx.audit=false local initial=Brain.games
	local index=(seed or Brain.games)%#seeds+1
	for token in seeds[index]:gmatch("%S+") do b=play(b,assert(notation(b,token))) end
	local result,reason=nil,nil
	for ply=1,128 do
	if not allow() then return nil end
	local k=key(b) seen[k]=(seen[k] or 0)+1
	local terminal,list=outcome(b,seen)
	if terminal then reason=terminal result=not moves(b).any and hit(b,king(b),-b.s) and -b.s or 0 break end
	local work=prepare(b)
	metrics(ctx) ctx.seen=seen ctx.quick=true ctx.collect=true ctx.fastRoot=true
	local deep=ply%4==0
	local function tick() return ctx.nodes<(deep and 1200 or 520) and (ctx.nodes%8~=0 or allow()) end
	local best,value,depth
	for d=1,(deep and 3 or 2) do
	ctx.quick=d==1
	local v,m=search(b,d,-200000,200000,0,tick,best and uci(best),ctx) if not m then break end best,value,depth=m,v,d end
	if not allow() then return nil end
	best=best or firstHint(b,list)
	if ply<=6 and (ply+index)%3==0 and #list>3 and not hit(b,king(b),-b.s) then
	local pick=list[1+((seed or Brain.games)*37+ply*17)%#list]
	if not hit(b,pick[2],-b.s) and b[pick[1]]*b.s~=6 then best=pick value=nil end
	end
	if work.phase>=1200 and value and depth>=2 and A(value)<1100 and seen[k]==1 and not hit(b,king(b),-b.s) then
	local x={} local raw=evaluateRaw(work,nil) local correction=Brain.score(work,ctx.learnWeights,x,raw)
	local static=raw*b.s+correction
	if A(correction)<144 and A(value*b.s-static)<300 then samples[#samples+1]={x=x,v=static,goal=value*b.s,ply=ply,deep=depth>=3} end
	end
	b=play(b,best) if showProgress then showProgress(ply,uci(best)) end end
	if not allow() then return nil end
	if not result then
	local last=outcome(b,seen) if last then result=not moves(b).any and hit(b,king(b),-b.s) and -b.s or 0 reason=last else result=0 reason="Лимит партии" end end
	local grad={0,0,0,0,0,0} local norm=0
	for i,row in ipairs(samples) do
	local nextRow=samples[i+1]
	local target=row.goal if nextRow and nextRow.ply==row.ply+1 then target=.6*target+.4*nextRow.goal end
	if reason~="Лимит партии" then local w=.25*.95^(b.ply-row.ply) target=target*(1-w)+w*result*550 end
	local err=math.max(-150,math.min(150,target-row.v)) for j=1,6 do grad[j]=grad[j]+row.x[j]*err*(row.deep and 1.6 or 1) end norm=norm+1 end
	local updated=snapshot(Brain.delta)
	local va,vb
	if norm>=6 then
	-- Regularize noisy game gradients toward a ridge fit from disjoint teacher-labelled games.
	local prior={1.8,3,-.6,.1,-1,.1}
	local rate=.12/math.sqrt(1+Brain.accepted/12)
	for _,mix in ipairs({1,.15,.025}) do
	for j=1,6 do
	local td=math.max(-6,math.min(6,grad[j]/norm))
	updated[j]=math.max(-8,math.min(8,updated[j]+rate*(prior[j]-updated[j]+mix*td))) end
	va,vb=losses(updated,allow)
	if not va then return nil end
	if va<=currentA and vb<=currentB and va+vb<currentA+currentB-.04 then break end
	updated=snapshot(Brain.delta) end
	end
	if not allow() or Brain.games~=initial then return nil end
	if va and va<=currentA and vb<=currentB and va+vb<currentA+currentB-.04 then
	local passed=challenge(updated,allow,showProgress)
	if not allow() or Brain.games~=initial then return nil end
	if passed then verified=passed Brain.delta=updated Brain.accepted=Brain.accepted+1 currentA,currentB=va,vb end
	end
	Brain.samples=Brain.samples+norm Brain.games=Brain.games+1
	return reason,norm,result
end

local function analyze(board, opt, alive, preview)
	local began = os.clock()
	if not Vision.valid(board) then return nil, "Недопустимая позиция" end
	local seen=opt.seen or opt.profile and opt.profile.seen
	local why,list if opt.legal then list=opt.legal else why,list=outcome(board,seen) end
	if why then return nil, why end
	if opt.book then local m, r = Vision.reviewed(board, seen, 0, true) if m then return m, "Дебютная книга", r end end
	if preview then local fast,stage=firstHint(board,list) preview(0,fast,nil,stage) if alive and not alive() then return nil,"Отменено" end end
	local budget = math.max(0.04, math.min(8, opt.time or 0.8)) local ctx = cache() ctx.profile = opt.profile or tracker()
	ctx.profile.seen = opt.seen or ctx.profile.seen ctx.bot = -board.s ctx.draw=-(opt.contempt or Brain.contempt)*board.s ctx.noBook = not opt.book
	ctx.budget = budget ctx.maxDepth = math.max(1, math.min(45, opt.depth or 12)) ctx.guardWindow = math.min(0.035, budget * 0.12)
	if opt.resume and opt.resume.k==key(board) and opt.resume.d<=ctx.maxDepth then ctx.ready=opt.resume end
	local stop = began + budget
	local function more() if alive and not alive() then ctx.cancelled = true return false end return os.clock() < stop end
	ctx.pause = more
	local polls=0
	local function tick() polls=polls+1 if polls%8~=1 then return true end return more() and os.clock()<stop-ctx.guardWindow end
	local hint
	hint, ctx.policy = neuralRank(board, list) ctx.neuralFirst = hint and uci(hint)
	ctx.legal=list ctx.parallel=opt.parallel
	local m, tag, r = plan(board, 3, ctx, tick, preview or function() end)
	if ctx.cancelled then return nil, "Отменено" end
	if r then
		r.elapsed = os.clock() - began r.nn = uci(hint)
		-- Only show legal continuations reachable from the displayed move.
		local line, pos = { uci(m) }, play(board, m)
		for j = 2, #r.pv do local nextMove = notation(pos, r.pv[j]) if not nextMove then break end line[j] = uci(nextMove) pos = play(pos, nextMove) end
		r.pv = line
	end
	return m, tag, r
end
-- Optional Studio path. Install as a client LocalScript named LuChess in StarterPlayerScripts.
-- Workers only provide move-order hints. No game state is mutated by the workers.
local function partition(board,offset,stride,depth,seconds,weights)
	local legal=moves(board)
	local ctx=cache() ctx.learnWeights=weights ctx.collect=true
	local untilTime=os.clock()+seconds
	local function tick() return os.clock()<untilTime end
	local best,done
	for d=1,math.min(7,depth-1) do
	local winner,score=nil,-math.huge
	for i=offset,#legal,stride do
	local m=legal[i] local child=play(board,m)
	local v=search(child,d,-200000,200000,0,tick,nil,ctx) if not v then return best,done end if -v>score then winner,score=packMove(m),-v end end
	best,done=winner,d
	end
	return best,done
end
local function actorWorker()
	if not script or script.Name~="LC12Worker" or not script:IsA("LocalScript") or not script.Parent:IsA("Actor") then return false end
	local actor=script.Parent local result=actor.Parent:WaitForChild("ParallelResult")
	actor:BindToMessageParallel("Rank",function(serial,raw,offset,stride,depth,seconds,weights)
	local board=fen(raw)
	if not board then return end
	local id,d=partition(board,offset,stride,depth,seconds,weights) task.synchronize() if id and result.Parent then result:Fire(serial,id,d) end end)
	actor:SetAttribute("Listening",true)
	return true
end
if game and actorWorker() then return end
local function workers(gui)
	local pool={actors={},serial=0}
	if not script or script.Name~="LuChess" or not script:IsA("LocalScript") then return pool end
	local signal=Instance.new("BindableEvent") signal.Name="ParallelResult" signal.Parent=gui
	signal.Event:Connect(function(id,move,d) if pool.serial==id and pool.hints then pool.hints[move]=math.min(1200,320*d) end end)
	for i=1,2 do
	local a=Instance.new("Actor") a.Name="Line"..i a.Parent=gui
	local child=script:Clone() if child then child.Name="LC12Worker" child.Parent=a child.Enabled=true pool.actors[i]=a end end
	return pool
end
function Brain.dispatch(pool,board,options)
	if #pool.actors==0 or options.depth<3 or options.time<.2 then return end
	pool.serial=pool.serial+1 pool.hints={} options.parallel=pool.hints
	local raw=fenOf(board)
	for i,a in ipairs(pool.actors) do
	if a:GetAttribute("Listening") then
	a:SendMessage("Rank",pool.serial,raw,i,#pool.actors,options.depth,math.min(.085,options.time*.30),snapshot(Brain.useExperience and Brain.delta or Brain.baseWeights))
	end
	end
end

if not game then
	return {
		start = start, fen = fen, moves = moves, play = play, uci = uci, notation = notation, analyze = analyze, policy = neuralRank,
		vision = Vision, recover = recover, prepare = prepare, apply = apply, undo = undo, key = key, eval = eval, hit = hit, king = king,
		partition=partition,brain=Brain,cache=cache,search=search,metrics=metrics,pack=packMove,unpack=unpackMove,outcome=outcome,learnBook=learnBook,fenOf=fenOf,parseSF=parseSF,extend=extend,firstHint=firstHint,
	}
end
local function launch()
	local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") local input = game:GetService("UserInputService")
	local old = pg:FindFirstChild("LuChess")
	if old and old:IsA("ScreenGui") then old:Destroy() end
	local off, rgb = UDim2.fromOffset, Color3.fromRGB
	local function new(kind, parent, props) local o = Instance.new(kind) for k, v in pairs(props) do o[k] = v end o.Parent = parent return o end
	local function round(obj, r) new("UICorner", obj, { CornerRadius = UDim.new(0, r) }) end
	local gui = new("ScreenGui", pg, {
		Name = "LuChess", ResetOnSpawn = false, DisplayOrder = 990, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Global,
	})
	local bg,card,tile=rgb(12,16,25),rgb(25,36,49),rgb(32,42,59)
	local tweens=game:GetService("TweenService")
	local function animate(o,props,duration)
		if TweenInfo and tweens then tweens:Create(o,TweenInfo.new(duration or .16,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),props):Play()
		else for k,v in pairs(props) do o[k]=v end end
	end
	local mint, dim, white = rgb(113, 237, 199), rgb(173, 191, 209), rgb(246, 249, 255)
	local function box(parent, name, x, y, w, h, color, r, z)
		local o = new("Frame", parent, { Name = name, Position = off(x, y), Size = off(w, h), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z or 6, })
		if r > 0 then round(o, r) end
		return o
	end
	local function label(parent, x, y, w, h, str, size, color, button)
		local o = new(button and "TextButton" or "TextLabel", parent, {
			Name = button and str or "Label", Position = off(x, y), Size = off(w, h), Text = str, BackgroundColor3 = tile,
			BackgroundTransparency = button and 0 or 1, TextColor3 = color or white, BorderSizePixel = 0, TextSize = size, ZIndex = 10,
			TextXAlignment = button and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
			Font = (button or size >= 18) and Enum.Font.GothamBold or Enum.Font.GothamMedium,
		})
		if button then round(o, 10) end
		return o
	end
	local function btn(parent, x, y, w, h, str, size) return label(parent, x, y, w, h, str, size or 14, white, true) end
	local colors={}
	local function active(o,on) if colors[o]==on then return end colors[o]=on animate(o,{BackgroundColor3=on and mint or tile,TextColor3=on and bg or white}) end
	local panel = box(gui, "Panel", 12, 60, 336, 360, bg, 19, 5) panel.Active = true
	new("UIStroke", panel, { Color = rgb(78, 98, 119), Transparency = 0.28, Thickness = 1 })
	local scale = new("UIScale", panel, { Scale = 1 }) local header = label(panel, 16, 2, 214, 46, "LuChess", 22, white)
	header.Active = true local badge = label(panel, 122, 4, 110, 42, "BOT   /   1.4", 12, mint)
	local fold = btn(panel, 240, 7, 40, 34, "–", 19) local close = btn(panel, 285, 7, 39, 34, "×", 19)
	local miniBtn = btn(panel, 231, 7, 39, 34, "+", 20) local strip = box(panel, "Tabs", 0, 48, 336, 42, bg, 0)
	local pages, tabs = {}, {}
	for i, name in ipairs({ "Игра", "Прогноз", "Поиск", "Доска", "NNUE" }) do
		tabs[i] = btn(strip, 10 + (i - 1) * 64, 1, 60, 37, name, 12) pages[i] = box(panel, name, 0, 94, 336, 252, bg, 0)
	end
	local indicator=box(strip,"Selection",18,39,44,2,mint,1,13)
	local gamePage, forecastPage, settings, source = table.unpack(pages) local hero = box(gamePage, "Hint", 12, 0, 312, 102, card, 14)
	if ColorSequence then
		hero.BackgroundColor3=white
		new("UIGradient",hero,{Color=ColorSequence.new(rgb(24,60,62),rgb(27,34,55)),Rotation=18})
		new("UIStroke",hero,{Color=rgb(71,130,131),Thickness=1,Transparency=.42})
	end
	local rail=box(hero,"Depth",14,96,284,3,tile,2,9)
	local fill=box(rail,"Progress",0,0,0,3,mint,2,10)
	local state = label(hero, 14, 7, 289, 23, "Ищу 2D-доску", 13, mint) local hint = label(hero, 14, 30, 286, 40, "—", 28, white)
	local info = label(hero, 14, 70, 289, 24, "Открой партию с ботом", 13, dim)
	local detail = label(gamePage, 16, 107, 304, 42, "", 14, dim) detail.TextWrapped = true
	local arrowBtn = btn(gamePage, 12, 154, 151, 41, "Стрелка") local redo = btn(gamePage, 171, 154, 153, 41, "Пересчитать")
	local trainer = btn(gamePage, 12, 204, 312, 45, "Играть с ботом LuChess")
	active(trainer, true)
	local prevLine=btn(forecastPage,232,-4,40,34,"‹",21)
	local nextLine=btn(forecastPage,280,-4,40,34,"›",21)
	local linePage,lengths=0,{2,4,6,15,45}
	local lineTitle = label(forecastPage, 16, 0, 214, 28, "Основная линия", 17, white)
	local lineBox = box(forecastPage, "Line", 12, 33, 312, 116, card, 12) local lines = {}
	for i = 1, 3 do lines[i] = label(lineBox, 14, 4 + (i - 1) * 36, 286, 34, "", 17, white) end
	local lineNote = label(forecastPage, 16, 154, 304, 47, "", 13, dim) lineNote.TextWrapped = true local counts = {}
	for i,n in ipairs(lengths) do counts[i]=btn(forecastPage,12+(i-1)*63,208,59,40,tostring(n),15) end
	local depth=12 local depthLabel = label(settings, 16, 2, 205, 36, "", 16, white)
	local minus = btn(settings, 224, 0, 46, 38, "−", 19) local plus = btn(settings, 278, 0, 46, 38, "+", 19)
	local times = { 0.25, 0.8, 2, 5 } local limits = {}
	label(settings, 16, 49, 304, 23, "Время на поиск", 13, dim)
	for i, str in ipairs({ "0,25 с", "0,8 с", "2 с", "5 с" }) do limits[i] = btn(settings, 12 + (i - 1) * 79, 77, 75, 38, str) end
	local bookBtn=btn(settings,12,126,150,40,"Дебютная книга",12)
	local toggleHint=btn(settings,170,126,154,40,"Подсказки на доске",12)
	local sfBtn=btn(settings,12,175,150,39,"Stockfish 19",13)
	local maxBtn=btn(settings,170,175,154,39,"Глубина 45",13)
	local sfOn,sfStatus=false,"ожидание"
	local note=label(settings,16,215,304,37,"",12,dim)
	note.TextWrapped = true local reset = btn(source, 12, 0, 312, 39, "Найти доску Roblox")
	local sideBtn = btn(source, 12, 48, 151, 38, "Снизу · авто") local whoBtn = btn(source, 171, 48, 153, 38, "Играю · авто")
	local inputBox = new("TextBox", source, {
		Position = off(12, 97), Size = off(312, 63), BackgroundColor3 = card, TextColor3 = white, TextSize = 13, TextWrapped = true,
		Font = Enum.Font.GothamMedium, PlaceholderText = "FEN или 1. e4 e5 2. Nf3 …", PlaceholderColor3 = dim, Text = "", ClearTextOnFocus = false,
		BorderSizePixel = 0, ZIndex = 11,
	})
	round(inputBox, 10)
	local accept = btn(source, 12, 169, 312, 39, "Открыть в тренажёре")
	local sourceNote = label(source, 14, 212, 311, 40, "Для автопоиска начни со стартовой позиции.", 13, dim)
	sourceNote.TextWrapped = true local arena = box(panel, "Trainer", 0, 94, 336, 394, bg, 0)
	local boardBox = box(arena, "Board", 16, 0, 304, 304, card, 0, 7) local arenaInfo = label(arena, 16, 305, 309, 38, "", 14, mint)
	local restart = btn(arena, 12, 345, 99, 39, "Заново", 13) local back = btn(arena, 118, 345, 99, 39, "Отменить", 13)
	local switch = btn(arena, 224, 345, 100, 39, "За чёрных", 13) local squares = {}
	local mini, tab, customX, customY = false, 1, nil, nil local mode, forced, mine = "auto", nil, nil
	local g, b, lastMove, report, selected, ended
	local history, profile = {}, tracker() local arrowOn, bookOn, timeIndex, pvCount = true, true, 2, 4 local job, epoch = 0, 0
	local think, commit, show, redraw, autoReset, startTraining, chooseSquare
	local resume
	local workerPool={actors={},serial=0}
	local okWorkers,result=pcall(workers,gui)
	if okWorkers then workerPool=result end
	local function learningPanel(page)
	local path="LuChess-NNUE-14.txt"
	local storage="В памяти сеанса"
	local safeWrite=false
	if type(readfile)=="function" then
	local ok,data=pcall(readfile,path)
	if ok and Brain.restore(data) then storage="Загружено" safeWrite=true
	elseif not ok and type(isfile)=="function" then local checked,exists=pcall(isfile,path) safeWrite=checked and not exists end
	end
	local banner=box(page,"Training",12,0,312,91,card,14)
	local heading=label(banner,14,5,280,23,"NNUE   /   SELF-PLAY",12,mint)
	local stats=label(banner,14,26,293,35,"",18,white)
	local status=label(banner,14,59,284,22,"",12,dim)
	local bar=box(banner,"Progress",14,83,0,3,mint,1,11)
	local toggle=btn(page,12,101,188,41,"Начать обучение",14)
	local experience=btn(page,210,101,114,41,"Опыт",12)
	local draw=btn(page,12,150,151,38,"Ничья",12)
	local pace=btn(page,171,150,153,38,"Кадр",12)
	local help=label(page,15,192,306,55,"",12,dim) help.TextWrapped=true
	local running,serial=false,0
	local function render()
	heading.Text="NNUE   /   "..(running and "ТРЕНИРОВКА" or "SELF-PLAY")
	stats.Text=Brain.games.." партий   ·   "..Brain.accepted.." принято"
	status.Text=Brain.samples.." поз.   ·   "..storage
	toggle.Text=running and "Остановить" or "Начать обучение"
	draw.Text="Избегать ничьих: "..(Brain.contempt>0 and "да" or "нет")
	pace.Text=Brain.budget<.003 and "Цель 120 FPS" or "Цель 60 FPS"
	help.Text="Обучение идёт на этой вкладке. Новые веса проходят три проверки. "..(#workerPool.actors>0 and "Поиск с Actors." or "Локальный поиск.")
	experience.Text=Brain.useExperience and "Опыт вкл." or "База NNUE" active(experience,Brain.useExperience)
	active(toggle,not running) active(draw,Brain.contempt>0) active(pace,Brain.budget<.003) end
	local function stop() if running then serial=serial+1 running=false render() end end
	experience.Activated:Connect(function() Brain.useExperience=not Brain.useExperience resume=nil render() if b then think() end end)
	draw.Activated:Connect(function() Brain.contempt=Brain.contempt==0 and 18 or 0 resume=nil render() if b then think() end end)
	pace.Activated:Connect(function() Brain.budget=Brain.budget<.003 and .004 or .00165 render() end)
	toggle.Activated:Connect(function()
	if running then stop() return end
	running=true serial=serial+1 local id=serial render()
	task.spawn(function()
	local slice=os.clock()
	local function allow()
		if os.clock()-slice>Brain.budget*.65 then task.wait() slice=os.clock() end
		return gui.Parent~=nil and running and serial==id and tab==5 and not mini
	end
	while allow() do
		local ok,reason,n=pcall(Brain.playGame,allow,function(ply,move)
		if ply==0 and serial==id and gui.Parent then status.Text="Проверка ходов   ·   "..move.." / 256" bar.Size=off(F(284*move/256),3)
	elseif ply%4==1 and serial==id and gui.Parent then status.Text="Партия "..(Brain.games+1).."   /   "..ply.."   ·   "..move bar.Size=off(F(284*ply/128),3) end end)
		if not ok then warn("LuChess training",reason) storage="Пауза из-за ошибки" break end
		if not reason or not gui.Parent or serial~=id then break end
		resume=nil
		if safeWrite and type(writefile)=="function" then
		local data=Brain.serialize()
		local saved=pcall(writefile,path,data) local good,check=pcall(readfile,path) storage=saved and good and check==data and "Сохранено" or "В памяти сеанса" end
		render() task.wait(.25)
	end
	if gui.Parent and serial==id then stop() end
	end) end) render() return stop end
	local haltTraining=learningPanel(pages[5])

	local function sideName(s) return s == 1 and "белые" or s == -1 and "чёрные" or "авто" end
	local function pretty(u)
		local names = { q = "Ф", r = "Л", n = "К", b = "С" } local suffix = names[u:sub(5)]
		return u:sub(1, 2) .. " → " .. u:sub(3, 4) .. (suffix and " = " .. suffix or "")
	end
	local marks = {}
	function marks.paint(grid, m)
		local d = grid.d
		local function center(i) if grid.s == -1 then i = 119 - i end return grid.x + (i % 10 - 1) * d, grid.y + (9 - F(i / 10)) * d end
		local x, y = center(m[1]) local u, v = center(m[2]) local dx, dy = u - x, v - y local len = math.sqrt(dx * dx + dy * dy)
		if len == 0 or d <= 0 then return end
		dx, dy = dx / len, dy / len local w = math.max(2, math.min(11, d * 0.105))
		local function segment(i, a, b, c, e)
			local angle = math.deg(math.atan2(e - b, c - a)) local length = math.sqrt((c - a) ^ 2 + (e - b) ^ 2) for layer = 0, 1 do
				local o = marks[i + 3 * layer] local pad = layer == 0 and math.max(2, w * 0.55) or 0 o.Size = off(length + w + pad, w + pad)
				o.Position = off((a + c) / 2, (b + e) / 2) o.Rotation = angle o.Visible = true
			end
		end
		for k = 1, 2 do local o = marks[k] o.Position = off(center(m[k])) o.Size = off(0.86 * d, 0.86 * d) o.Visible = true end
		u, v = u - 0.075 * d * dx, v - 0.075 * d * dy
		segment(3, x + 0.20 * d * dx, y + 0.20 * d * dy, u, v)
		for k = -1, 1, 2 do segment(k == -1 and 4 or 5, u, v, u - d * (0.28 * dx + k * 0.19 * dy), v - d * (0.28 * dy - k * 0.19 * dx)) end
	end
	for i = 1, 2 do
		local color = i == 1 and rgb(255, 179, 73) or mint local o = new("Frame", gui, {
			AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, BackgroundColor3 = color,
			BackgroundTransparency = i == 1 and 0.71 or 0.6, Active = false, ZIndex = 24,
		})
		round(o, 9)
		new("UIStroke", o, { Color = color, Thickness = 2 })
		marks[i] = o
	end
	for i = 3, 8 do
		local o = new("Frame", gui, {
			Name = "LuChessArrow", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = i <= 5 and rgb(15, 26, 37) or mint, BorderSizePixel = 0,
			Active = false, Visible = false, ZIndex = i <= 5 and 24 or 25,
		})
		round(o, 90)
		marks[i] = o
	end
	local foldedOnce = false
	local lastArrow
	local function arrows()
	local pos=mode=="local" and boardBox.AbsolutePosition
	local size=mode=="local" and boardBox.AbsoluteSize.X or 0
	local visible=arrowOn and lastMove and g and (mode~="local" or not mini and tab==1 and arena.Visible)
	if not visible then if lastArrow then for _,mark in ipairs(marks) do mark.Visible=false end lastArrow=nil end return end
	local x,y=pos and pos.X or g.x,pos and pos.Y or g.y
	if lastArrow and lastArrow.x==x and lastArrow.y==y and lastArrow.d==g.d and lastArrow.s==g.s and lastArrow.w==size and lastArrow.id==packMove(lastMove) and lastArrow.text==g.textOnly then return end
	lastArrow={x=x,y=y,d=g.d,s=g.s,w=size,id=packMove(lastMove),text=g.textOnly}
	if g.textOnly and not g.ruler then for _,mark in ipairs(marks) do mark.Visible=false end return end
		if not arrowOn or not lastMove or not g then return end
		if mode == "local" then
			if mini or tab ~= 1 or not arena.Visible then return end
			local size = boardBox.AbsoluteSize.X / 8 local v = boardBox.AbsolutePosition - gui.AbsolutePosition
			marks.paint({ x = v.X + size / 2, y = v.Y + size / 2, d = size, s = g.s }, lastMove)
		elseif not g.textOnly or g.ruler then marks.paint(g, lastMove) end
	end
	local function fit()
		local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		if w < 10 or h < 10 then return end
		local pw, ph = mini and 280 or 336, mini and 48 or arena.Visible and 491 or 356
		local ratio = math.min(1.16, (w - 16) / pw, (h - 18) / ph) scale.Scale = ratio panel.Size = off(pw, ph)
		local x = customX or (w - pw * ratio) * 0.5 local y = customY or (h - ph * ratio) * 0.5
		if not customX and mode == "auto" and g and g.d > 0 then
			local left, right = g.x - g.d * 0.5, w - g.x - g.d * 7.5 x = left > right and 9 or w - pw * ratio - 9
			if math.max(left, right) < pw * ratio then y = (g.y - g.d * 0.5 > h - g.y - g.d * 7.5) and 8 or h - ph * ratio - 8 end
		end
		panel.Position = off(math.clamp(x, 4, math.max(4, w - pw * ratio - 4)), math.clamp(y, 4, math.max(4, h - ph * ratio - 4)))
		arrows()
	end
	local function update()
		badge.Text=mode=="local" and "ТРЕНАЖЁР" or sfOn and (sfStatus=="активен" and "SF 19  /  ON" or sfStatus=="подключение" and "SF 19  /  …" or "LC  /  LOCAL") or "BOT   /   1.4"
		active(arrowBtn, arrowOn)
		active(toggleHint, arrowOn)
		toggleHint.Text = "Стрелка · " .. (arrowOn and "вкл" or "выкл") arrowBtn.Text = arrowOn and "Стрелка · вкл" or "Стрелка · выкл"
		active(bookBtn, bookOn)
		bookBtn.Text = "Книга · " .. (bookOn and "вкл" or "выкл") depthLabel.Text = "Глубина до " .. depth
		for i, o in ipairs(limits) do active(o, timeIndex == i) end
										for i,o in ipairs(counts) do active(o,pvCount==lengths[i]) end
		sideBtn.Text="Снизу · "..sideName(forced) whoBtn.Text="Играю · "..sideName(mine)
		sfBtn.Text=sfOn and "SF 19 · вкл" or "SF 19 · выкл" active(sfBtn,sfOn)
		note.Text=sfOn and "Stockfish 19  /  "..sfStatus or "Лимит глубины в полуходах. Время может ограничить поиск."
		local pv=report and (report.tail or report.pv) or {}
		local count=math.min(pvCount,#pv)
		linePage=math.min(linePage,math.max(0,F((count-1)/6)))
		lineTitle.Text=count>0 and ("Линия  "..(linePage*6+1).."–"..math.min(count,linePage*6+6).." / "..count) or "Прогноз"
		for i,o in ipairs(lines) do
			local j=linePage*6+i*2-1
			o.Text=j<=count and (j..". "..pretty(pv[j])..(j<count and "     "..(j+1)..". "..pretty(pv[j+1]) or "")) or ""
			o.TextColor3=report and j<=#report.pv and mint or dim
		end
		lineNote.Text=report and ("Основная линия · "..math.min(count,#report.pv).."   /   Продолжение · "..math.max(0,count-#report.pv).."\n"..(report.busy and "Считаю продолжение…" or "Бот может выбрать другой ход.")) or "Здесь появятся варианты после расчёта."
local title = lastMove and pretty(uci(lastMove)) or state.Text
		if mode == "local" and lastMove and report then title = title .. "   " .. scoreText(report.score) end
		header.Text = mini and ("LC   " .. title) or "LuChess" header.TextSize = mini and 13 or 22 local tag = state.Text
		if report and report.depth > 0 and tag == "Поиск" then tag = "Глубина " .. report.depth end
		if report and A(report.score) > 99000 then tag = "Готово" end
		arenaInfo.Text = lastMove and (title .. "   ·   " .. tag) or state.Text
		arrows()
	end
					local function expandView()
		local r,pos=report,b
		if not r or r.busy or tab~=2 or mini then return end
		r.tail=r.tail or {table.unpack(r.pv)}
		if #r.tail>=pvCount then return end
		r.busy=true update()
		task.defer(function()
			local slice=os.clock()
			local function alive()
				if os.clock()-slice>Brain.budget then task.wait() slice=os.clock() end
				return gui.Parent~=nil and tab==2 and not mini and report==r and pos==b and #r.tail<pvCount
			end
			local ok,err=pcall(extend,pos,r.tail,45,alive,function()
				if report==r then update() end
				task.wait() slice=os.clock()
			end,bookOn)
			if not ok then warn("LuChess / forecast / "..tostring(err)) end
			r.busy=false if report==r and gui.Parent then update() end
		end)
	end
	prevLine.Activated:Connect(function() linePage=math.max(0,linePage-1) update() end)
	nextLine.Activated:Connect(function() linePage=linePage+1 update() end)
	show = function(n)
		if n~=5 or mini then haltTraining() end
		local changed=tab~=n
		tab = n strip.Visible = not mini fold.Visible = not mini close.Visible = not mini miniBtn.Visible = mini badge.Visible = not mini
		arena.Visible = not mini and n == 1 and mode == "local"
		for i, o in ipairs(pages) do o.Visible = not mini and i == n and not arena.Visible active(tabs[i], i == n) end
		if changed then
			animate(indicator,{Position=off(18+(n-1)*64,39)},.21)
			if pages[n].Visible then pages[n].Position=off(0,101) animate(pages[n],{Position=off(0,94)},.2) end
		end
		if n==2 and not mini then expandView() end
		badge.Text=mode=="local" and "ТРЕНАЖЁР" or "BOT   /   1.4"
		update()
		fit()
	end
	for i, o in ipairs(tabs) do o.Activated:Connect(function() show(i) end) end
	fold.Activated:Connect(function() mini = true show(tab) end)
	miniBtn.Activated:Connect(function() mini = false show(tab) end)
	close.Activated:Connect(function() job = job + 1 gui:Destroy() end)
	local drag, origin, initial
	header.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = io origin = io.Position initial = panel.Position
		end
	end)
	local moveEvent = input.InputChanged:Connect(function(io)
		if
			drag
			and (io == drag or drag.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseMovement)
		then
			customX = initial.X.Offset + io.Position.X - origin.X customY = initial.Y.Offset + io.Position.Y - origin.Y
			fit()
		end
	end)
	local endEvent = input.InputEnded:Connect(function(io) if io == drag then drag = nil end end)
	gui.Destroying:Connect(function() moveEvent:Disconnect() endEvent:Disconnect() job = job + 1 epoch = epoch + 1 end)
	boardBox:GetPropertyChangedSignal("AbsolutePosition"):Connect(arrows)
	boardBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrows)
	-- A small custom pixel set keeps the board independent of font and asset support.
	local sprites = {
		{ "", "     ###", "    #####", "    #####", "     ###", "    #####", "     ###", "    #####", "   #######", "  #########", "", "  #########", },
		{
			"    #   #", "   ######", "  ### ####", " ####  ####", "###########", "###  ######", "##  #######", "   #######", "  ########",
			"  #########", "", " ###########",
		},
		{ "      #", "     ###", "    ## ##", "   ## ####", "   # #####", "   #######", "    #####", "   #######", "    #####", "  #########", "", " ###########", },
		{
			"", " ##  ###  ##", " ##  ###  ##", " ###########", "  #########", "   #######", "   #######", "   #######", "   #######", "  #########",
			"", " ###########",
		},
		{
			"      #", " #    #    #", " #  # # #  #", " ## # # # ##", " ###########", "  #########", "   #######", "  #########", "   #######",
			"  #########", "", " ###########",
		},
		{
			"      #", "    #####", "      #", "  ### # ###", " ###########", " ###########", "  #########", "   #######", "  #########", "   #######",
			"", " ###########",
		},
	}
	local artPool={}
	local function drawPiece(sqObj, p)
		if sqObj.p == p then return end
		if sqObj.art then
	local pool=artPool[sqObj.p] or {} artPool[sqObj.p]=pool
	sqObj.art.Visible=false pool[#pool+1]=sqObj.art sqObj.art=nil
	end
	sqObj.p=p
	if artPool[p] and #artPool[p]>0 then local art=table.remove(artPool[p]) art.Parent=sqObj.button art.Visible=true sqObj.art=art return end
		if p == 0 then return end
		local art = box(sqObj.button, "Piece", 6, 7, 26, 24, bg, 0, 9) sqObj.art = art art.BackgroundTransparency = 1
		for row, pattern in ipairs(sprites[A(p)]) do
			local at = 1
			while true do
				local x, y = pattern:find("#+", at)
				if not x then break end
				local length = (y - x + 1) * 2
				box(art, "Edge", (x - 1) * 2 - 1, (row - 1) * 2 - 1, length + 2, 4, rgb(27, 39, 53), 0, 10)
				box(art, "Fill", (x - 1) * 2, (row - 1) * 2, length, 2, p > 0 and rgb(255, 253, 232) or rgb(10, 15, 23), 0, 11)
				at = y + 1
			end
		end
	end
	for y = 0, 7 do
		for x = 0, 7 do
			local index = y * 8 + x + 1 local o = new("TextButton", boardBox, {
				Position = off(x * 38, y * 38), Size = off(38, 38), Text = "", Name = "Cell" .. index, AutoButtonColor = false, BorderSizePixel = 0,
				ZIndex = 8,
			})
			local coord = label(o, 1, 0, 12, 10, "", 9, bg) coord.ZIndex = 12
			local dot = box(o, "Target", 14, 14, 10, 10, rgb(31, 130, 99), 6, 13) dot.Visible = false
			local item = { button = o, x = x, y = y, dot = dot, coord = coord } squares[index] = item
			o.Activated:Connect(function() if item.i then chooseSquare(item.i) end end)
		end
	end
	local promotion = box(arena, "Promotion", 19, 122, 298, 60, bg, 14, 31) promotion.Visible = false local promotionMoves = nil
	local function playLocal(m)
		if not b or mode ~= "local" then return end
		local verified = notation(b, uci(m))
		if not verified then return end
		history[#history + 1] = b
		commit(g, play(b, verified), verified)
	end
	for idx, name in ipairs({ "Ферзь", "Ладья", "Слон", "Конь" }) do
		local o = btn(promotion, 8 + (idx - 1) * 72, 8, 66, 44, name, 13) o.ZIndex = 32
		o.Activated:Connect(function() if promotionMoves and promotionMoves[6 - idx] then playLocal(promotionMoves[6 - idx]) end end)
	end
	redraw = function()
		if mode ~= "local" or not b then return end
		local targets = {}
		if selected then for _, m in ipairs(moves(b)) do if m[1] == selected then targets[m[2]] = true end end end
		switch.Text = g.s == 1 and "За чёрных" or "За белых"
		for _, q in ipairs(squares) do
			local i = cell(q.x, q.y, g.s) q.i = i local shade = (q.x + q.y) % 2 == 0 and rgb(192, 212, 214) or rgb(104, 136, 157)
			q.button.BackgroundColor3 = selected == i and mint or shade
			q.coord.Text = q.x == 0 and tostring(F(i / 10) - 1) or q.y == 7 and sq(i):sub(1, 1) or "" q.dot.Visible = targets[i] or false
			drawPiece(q, b[i])
		end
	end
	chooseSquare = function(i)
		if mode ~= "local" or ended or b.s ~= g.s or promotion.Visible then return end
		if selected and selected ~= i then
			local options = {}
			for _, m in ipairs(moves(b)) do if m[1] == selected and m[2] == i then if m[3] then options[m[3]] = m else playLocal(m) return end end end
			if next(options) then promotionMoves = options promotion.Visible = true return end
		end
		selected = (selected ~= i and b[i] * b.s > 0) and i or nil
		redraw()
	end
	local function clear(message)
		job = job + 1 lastMove = nil report = nil linePage=0 animate(fill,{Size=off(0,3)},.08)
		hint.Text = "—" state.Text = message info.Text = "" detail.Text = ""
		update()
	end
	local function present(m, d, v, tag, r)
		local changed=not lastMove or uci(lastMove)~=uci(m)
		lastMove=m report=r hint.Text=pretty(uci(m))
		if changed then hint.Position=off(20,30) animate(hint,{Position=off(14,30)}) end
		animate(fill,{Size=off(F(284*math.min(1,r and 1 or math.max(.035,d/depth))),3)})
		if r then linePage=0 end
		state.Text = tag if b.assumed then state.Text = state.Text .. " · проверь очередь" end
		info.Text = "Ходят " .. sideName(b.s) .. "   /   " .. (v and scoreText(v) or "предварительно")
		if r then
			if r.bookDepth then
				detail.Text = "Дебютная книга  /  глубина записи "..r.bookDepth
			else
				detail.Text = "Глубина "
					.. d
					.. " из "
					.. depth
					.. "   ·   "
					.. r.nodes
					.. " узлов   ·   "
					.. F(r.elapsed * 1000 + 0.5)
					.. " мс"
			end
			if g.textOnly and not g.ruler then detail.Text = "Доска не найдена · ход по записи партии" end
		else
			detail.Text = d > 0 and "Завершена глубина " .. d
				or "Предварительный ход · идёт проверка"
		end
		update()
	end
	think = function()
		if not b or not g then return end
		clear("Считаю ход")
		local board, grid, token = b, g, job local list
		ended,list=outcome(board,profile.seen)
		if ended then clear(ended) return end
		local bot = board.s ~= (grid.player or grid.s)
		if bot then state.Text = "Ход бота" info.Text = "Ходят " .. sideName(board.s) if mode == "auto" then detail.Text = "Жду ответ на доске" update() return end end
		local settingsNow = {
			time = bot and math.min(0.75, times[timeIndex]) or times[timeIndex], depth = bot and math.min(depth, 5) or depth, book = bookOn,
			profile=profile,legal=list,resume=resume and resume.board==board and resume.book==bookOn and resume or nil,
		}
										if not bot and not book[key(board)] then Brain.dispatch(workerPool,board,settingsNow) end
		local resolved=false
		local function live() return gui.Parent~=nil and token==job and g and b==board end
		local function publish(m,r,tag)
			if not live() then return end
			if not r.sf and r.depth>=2 and not r.partialDepth and A(r.score)<90000 then
				resume={board=board,k=key(board),half=board.half or 0,level=3,d=r.depth,u=uci(m),v=r.score,pv=r.pv,book=bookOn}
			end
			rememberLine(board,r.pv)
			present(m,r.depth,r.score,tag,r)
			if tab==2 then expandView() end
		end
		update()
		if not bot and sfOn then
			sfStatus="подключение" update()
			if task.delay then task.delay(settingsNow.time+1.6,function()
				if live() and sfStatus=="подключение" then sfStatus="нет ответа" update() end
			end) end
			task.defer(function()
				if not live() then return end
				local started=os.clock()
				local send=request or http_request or (http and http.request)
				local ok,result=pcall(function()
					if type(send)~="function" then return end
					return send({Url="http://127.0.0.1:19745/analyse",Method="POST",
						Headers={["Content-Type"]="text/plain",["X-LuChess"]="1"},
						Body=token.."|"..F(settingsNow.time*1000).."|"..depth.."|"..fenOf(board),Timeout=7})
				end)
				if not live() then return end
				local m,r
				if ok and type(result)=="table" and tonumber(result.StatusCode)==200 then m,r=parseSF(board,token,result.Body) end
				if m and r.depth<=depth and os.clock()-started<settingsNow.time+1.5 and (r.depth>=3 or A(r.score)>99000 or depth<3) then
					r.elapsed=os.clock()-started
					if not (report and A(report.score)>99000 and r.score<99000) then resolved=true sfStatus="активен" publish(m,r,"Stockfish 19") return end
				end
				sfStatus="локальный поиск" update()
			end)
		end
		task.spawn(function()
			if bot then task.wait(.27) end
			if not live() or resolved then return end
			local slice=os.clock()
			local function alive() if os.clock()-slice>Brain.budget then task.wait() slice=os.clock() end return live() and not resolved end
			local function preview(d,m,v,stage)
				if not bot and live() and not resolved then present(m,d,v,stage or "Уточняю ход") if d==0 and not settingsNow.resume then task.wait() slice=os.clock() end end
			end
			local ok,m,tag,r=pcall(analyze,board,settingsNow,alive,not bot and preview or nil)
			if not live() or resolved then return end
			if not ok then warn("LuChess / search / "..tostring(m)) clear("Ошибка расчёта") detail.Text="Повтори анализ" return end
			if not m then clear(tag or "Нет ходов") return end
			if bot then playLocal(m) return end
			publish(m,r,tag)
		end)
	end
commit = function(grid, pos, one, two, restoreHistory)
		if not Vision.valid(pos) then clear("Проверь позицию") return end
		if b and one and b[one[1]] * b.s > 0 then
			local prev = b
			for _, m in ipairs({ one, two }) do
				local after = play(prev, m) if prev.s ~= (grid.player or grid.s) then observe(profile, prev, m) else Adapt.record(profile, prev, after) end
				prev = after
			end
		elseif not b or not same(pos, b) then profile = tracker() profile.seen[key(pos)] = 1 end
		if restoreHistory then for _, p in ipairs(history) do local k = key(p) profile.seen[k] = (profile.seen[k] or 0) + 1 end end
		g, b = grid, pos g.reference = b
		if mode == "auto" and not foldedOnce and not customX and g.d > 0 and tab == 1 then
			local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y local available = math.max(g.x - g.d * 0.5, w - g.x - g.d * 7.5)
			if w > 20 and h > 20 and available < 336 * math.min(1.16, (w - 16) / 336, (h - 18) / 356) + 10 then mini = true show(1) end
			foldedOnce = true
		end
		selected = nil promotion.Visible = false promotionMoves = nil lastMove = nil report = nil
		redraw()
		fit()
		think()
	end
	local initialBoard
	startTraining = function(board, side)
		epoch = epoch + 1 mode = "local" history = {} b = nil g = nil initialBoard = board customX = nil customY = nil mini = false
		show(1)
		commit({ s = side, player = side }, board)
	end
	autoReset = function()
		epoch = epoch + 1 mode = "auto" history = {} g = nil b = nil selected = nil profile = tracker() promotion.Visible = false
		clear("Ищу 2D-доску")
		info.Text = "Открой партию с ботом" detail.Text = "Если доска не видна, доступен встроенный тренажёр."
		show(1)
	end
	trainer.Activated:Connect(function() startTraining(start(), mine or 1) end)
	restart.Activated:Connect(function() startTraining(initialBoard, g.s) end)
	switch.Activated:Connect(function() startTraining(initialBoard, -g.s) end)
	back.Activated:Connect(function()
		if promotion.Visible then promotion.Visible = false promotionMoves = nil return end local index = #history
		while index > 0 and history[index].s ~= g.s do index = index - 1 end
		if index == 0 then return end
		local pos = history[index] for j = #history, index, -1 do history[j] = nil end b = nil
		commit(g, pos, nil, nil, true)
	end)
	accept.Activated:Connect(function()
		local raw = inputBox.Text:match("^%s*(.-)%s*$")
		if #raw > 4096 then sourceNote.Text = "Слишком длинная запись" return end
		local pos
		if raw:find("/", 1, true) then
			pos = fen(raw)
		elseif raw:match("^[a-h][1-8][a-h][1-8]") then pos = recover({ uci = raw }) else pos = recover({ { raw = raw, t = raw:lower(), x = 0, y = 0 } }) end
		if not Vision.valid(pos) then sourceNote.Text = "Проверь FEN или список ходов" return end
		sourceNote.Text = "Позиция загружена"
		startTraining(pos, mine or pos.s)
	end)
	reset.Activated:Connect(function() autoReset() end)
	local function nextSide(s) if not s then return 1 elseif s == 1 then return -1 end end
	sideBtn.Activated:Connect(function()
		forced = nextSide(forced)
		if mode == "auto" then autoReset() show(4) end
		sourceNote.Text = "Снизу на доске Roblox · " .. sideName(forced)
		update()
	end)
	whoBtn.Activated:Connect(function()
		mine = nextSide(mine)
		if mode == "auto" then autoReset() show(4) end
		sourceNote.Text = "Цвет в Roblox и при загрузке позиции · " .. sideName(mine)
		update()
	end)
	arrowBtn.Activated:Connect(function() arrowOn = not arrowOn update() end)
	redo.Activated:Connect(function() if b then think() else autoReset() end end)
	toggleHint.Activated:Connect(function() arrowOn = not arrowOn update() end)
	local function configure() update() if b then think() end end
	for i, o in ipairs(limits) do o.Activated:Connect(function() timeIndex = i configure() end) end
	for i, o in ipairs(counts) do o.Activated:Connect(function() pvCount=lengths[i] linePage=0 update() expandView() end) end
	minus.Activated:Connect(function() depth = math.max(1, depth - 1) configure() end)
	plus.Activated:Connect(function() depth = math.min(45, depth + 1) configure() end)
	sfBtn.Activated:Connect(function() sfOn=not sfOn sfStatus="ожидание" configure() end)
	maxBtn.Activated:Connect(function() depth=45 configure() end)
	bookBtn.Activated:Connect(function() bookOn = not bookOn configure() end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		customX = nil customY = nil
		if mode == "auto" then local was = tab autoReset() show(was) else fit() end
	end)
	autoReset()
	local items = {} local sensor = { static = {}, events = {} }
	function sensor.forget(o) sensor.static[o] = nil local e = sensor.events[o] if e then e:Disconnect() sensor.events[o] = nil end end
	local dirty=true local watches={}
	local function register(o)
		if not o:IsDescendantOf(gui) then
			if o:IsA("ImageLabel") or o:IsA("ImageButton") then
				items[o] = 1
			elseif o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
				items[o] = 2
			elseif o:IsA("Frame") or o:IsA("CanvasGroup") or o:IsA("ViewportFrame") or o:IsA("ScrollingFrame") then items[o] = 3 end
	if items[o] then
	dirty=true
	if o.Changed and not watches[o] then watches[o]=o.Changed:Connect(function(prop)
		if prop=="ImageRectOffset" or prop=="ImageRectSize" or prop=="AbsoluteSize" or prop=="ImageColor3" or prop=="Text" or prop=="Image" or prop=="Visible" or prop=="Position" or prop=="AbsolutePosition" or prop=="Name" or prop=="Size" then dirty=true end
	end) end
	end
		end
	end
	gui.Destroying:Connect(function() for _,conn in pairs(watches) do conn:Disconnect() end end)
	local add = pg.DescendantAdded:Connect(register)
	local remove = pg.DescendantRemoving:Connect(function(o) if watches[o] then watches[o]:Disconnect() watches[o]=nil end if items[o] then dirty=true end items[o]=nil sensor.forget(o) end)
	for _, o in ipairs(pg:GetDescendants()) do register(o) end
	gui.Destroying:Connect(function() add:Disconnect() remove:Disconnect() for o in pairs(sensor.events) do sensor.forget(o) end end)
	local lastJournal, lastBoard, historyMemo = nil, nil, {}
	local function readJournal(labels)
		local parts = {}
		for _, o in ipairs(labels) do if not o.raw:match("^%s*%d+:%d+") then parts[#parts + 1] = o.raw .. "@" .. F(o.x * 0.25) .. "," .. F(o.y * 0.25) end end
		table.sort(parts)
		local stamp = (labels.uci or "") .. "|" .. table.concat(parts, "|")
		if stamp ~= lastJournal then lastBoard = recover(labels, nil, historyMemo) lastJournal = stamp end
		return lastBoard
	end
	local skins = { templates = {}, names = {}, seen = {}, attempts = {}, busy = 0, probes = 0, window = 0, nextIndex = 0 }
	function skins.key(o) return o.Image .. "|" .. tostring(o.ImageRectOffset) .. "|" .. tostring(o.ImageRectSize) .. "|" .. tostring(o.ImageColor3) end
	function skins.id(o) return tonumber(o.Image:match("^rbxassetid://(%d+)$") or o.Image:match("[?&]id=(%d+)")) end
	function skins.refresh(cache)
		if os.clock() < skins.nextIndex then return end
		skins.nextIndex = os.clock() + 1.25 local index = {}
		for o, k in pairs(items) do
			if k == 1 and o.Parent and o.Image ~= "" then
				local p = Vision.identity(o, pg, cache)
				if p then local id = skins.key(o) if index[id] == nil then index[id] = p elseif index[id] ~= p then index[id] = false end end
			end
		end
		skins.templates = index
	end
	function skins.model(o)
		local model = o:FindFirstChildOfClass("WorldModel") or o
		return model:FindFirstChildOfClass("Model") or model:FindFirstChildOfClass("MeshPart") or model:FindFirstChildOfClass("Part")
	end
	function skins.board(o, labels)
		local function attr(a, b, c) return o:GetAttribute(a) or o:GetAttribute(b) or o:GetAttribute(c) end
		labels.player = Vision.side(attr("PlayerColor", "LocalColor", "MyColor")) or labels.player
		labels.turn = Vision.side(attr("SideToMove", "Turn", "CurrentTurn")) or labels.turn
		labels.orientation = Vision.side(attr("Orientation", "BottomSide", "BoardOrientation")) or labels.orientation
		local white = o:GetAttribute("WhiteToMove")
		if type(white) == "boolean" then labels.turn = white and 1 or -1 end
		local flip = o:GetAttribute("Flipped")
		if type(flip) == "boolean" then labels.orientation = flip and -1 or 1 end
		local last = attr("LastMove", "LastMoveUCI", "lastMove")
		if type(last) == "string" then
			local a, b = last:lower():match("^([a-h][1-8])[%s%-x]*([a-h][1-8])[qrbn]?$")
			if a then labels.lastPair = { square(a), square(b) } end
		end
		local snapshot = attr("FEN", "Fen", "fen")
		if type(snapshot) == "string" and #snapshot < 180 and snapshot:find("/", 1, true) then
			labels[#labels + 1] = { t = snapshot:lower(), raw = snapshot, x = 0, y = 0 }
		end
		local history = attr("MoveHistory", "PGN", "Moves")
		if type(history) == "string" and #history < 8192 then
			if history:match("^%s*1%.") then
				labels[#labels + 1] = { t = history:lower(), raw = history, x = 0, y = 0 }
			elseif history:match("^%s*[a-h][1-8][a-h][1-8]") then labels.uci = history end
		end
	end
	local clockReadings
	local lastClocks, running, clockAt = {}, nil, 0
	local function scan()
		local list, labels, rects, tiles = {}, {}, {}, {} local clocks, now, groups = {}, os.clock(), {}
		local visibility, metadata = {}, {}
		local function visible(o)
			if o == pg then return true end
			if not o then return false end
			if visibility[o] ~= nil then return visibility[o] end
			local ok = not (
					o:IsA("GuiObject") and not o.Visible
					or o:IsA("ScreenGui") and not o.Enabled
					or o:IsA("CanvasGroup") and (o.GroupTransparency or 0) >= 0.99
				) and visible(o.Parent)
			visibility[o] = ok
			return ok
		end
		local function put(k, x, y, w, p, z, piece, object)
			if p then k = k .. "#" .. p end
			list[#list + 1] = { key = k, x = x, y = y, w = w, p = p, z = z, piece = piece, object = object }
		end
		local batch=0
		for o, kind in pairs(items) do
			batch=batch+1
			if batch%32==0 and os.clock()-sensor.slice>Brain.budget then task.wait() sensor.slice=os.clock() end
			if o.Parent and visible(o) then
				local z = o.AbsoluteSize local v = o.AbsolutePosition + z * 0.5 - gui.AbsolutePosition local path = o.Name local parent = o.Parent
				local named, kindHint, sideHint
				local tag = o.Name:lower()
				if
					kind == 1
					or kind == 2 and #o.Text <= 12
					or kind == 3
						and (o:IsA("ViewportFrame") or tag:find("piece", 1, true) or Vision.name(tag) or o:GetAttribute("PieceType") or o:GetAttribute(
							"Piece"
						) or o:GetAttribute("Figure") or o:GetAttribute("pieceType") or o:GetAttribute("ChessPiece") or o:GetAttribute(
							"PieceName"
						) or o:GetAttribute("PieceColor"))
				then
					named, kindHint, sideHint = Vision.identity(o, pg, metadata, sensor)
				end
				if kind == 2 then for j = 1, 3 do if not parent or parent == pg then break end path = path .. " " .. parent.Name parent = parent.Parent end end
				local lastTag = tag:find("lastmove", 1, true) or tag:find("last_move", 1, true)
				if lastTag and z.X > 8 and z.Y > 8 and (kind ~= 1 or o.ImageTransparency < 0.95) then
					labels.lastMove = labels.lastMove or {}
					labels.lastMove[#labels.lastMove + 1] = { x = v.X, y = v.Y }
				end
				if
					(not g or g.textOnly or g.direct)
					and z.X >= 9
					and z.X <= 240
					and A(z.X - z.Y) < 0.08 * z.X
					and (kind == 3 or kind == 1 or o:IsA("TextButton"))
				then
					local container = o.Parent
					if
						container
						and container.Parent
						and container:IsA("GuiObject")
						and (
							container.AbsoluteSize.X > 6 * z.X and container.AbsoluteSize.Y < 1.6 * z.Y
							or container.AbsoluteSize.Y > 6 * z.Y and container.AbsoluteSize.X < 1.6 * z.X
						)
					then
						container = container.Parent
					end
					local row = groups[container] or {} groups[container] = row
					if #row < 97 then row[#row + 1] = { x = v.X, y = v.Y } end
				end
				local file, rank = tag:match("^([a-h])([1-8])$")
				if file and (rank == "1" or rank == "8") and (file == "a" or file == "h") and A(z.X - z.Y) < 0.12 * z.X then tiles[file .. rank] = { x = v.X, y = v.Y } end
				if z.X >= 80 and A(z.X - z.Y) < 0.055 * z.X and (kind == 3 or kind == 1) then
					local board = tag:find("board", 1, true) or tag:find("chess", 1, true) or tag == "grid" or tag == "доска" board = board
						or o:GetAttribute("SideToMove")
						or o:GetAttribute("MoveHistory")
						or o:GetAttribute("FEN")
						or o:GetAttribute("Fen")
						or o:GetAttribute("fen")
						or o:GetAttribute("PGN")
					if board then skins.board(o, labels) end
					if board or z.X >= 140 then local d = (z.X + z.Y) / 16 rects[#rects + 1] = { x = v.X - 3.5 * d, y = v.Y - 3.5 * d, d = d, priority = board and 11 or 2 } end
				end
				if kind == 1 and o.Image ~= "" and o.ImageTransparency < 0.95 and z.X > 6 and z.Y > 6 then
					local decor = tag:find("highlight", 1, true)
						or tag:find("shadow", 1, true)
						or tag:find("marker", 1, true)
						or tag:find("legalmove", 1, true)
						or tag:find("lastmove", 1, true)
						or tag == "dot"
						or tag == "glow"
						or tag:find("selection", 1, true)
						or tag:find("overlay", 1, true)
						or tag:find("outline", 1, true)
						or tag:find("last_move", 1, true)
						or tag:find("indicator", 1, true)
					if named or not decor then
						local k = skins.key(o) local asset = skins.id(o) local template = skins.templates[k]
						if template and (not kindHint or A(template) == kindHint) and (not sideHint or template * sideHint > 0) then named = named or template end
						if not named and asset and skins.names[asset] then named = Vision.asset(skins.names[asset], kindHint, sideHint) end
						if not named and not asset then named = Vision.asset(o.Image:match("([^/]+)$"), kindHint, sideHint) end
						put(k, v.X, v.Y, math.max(z.X, z.Y), named, o.ZIndex, tag:find("piece", 1, true), o)
						local item = list[#list] item.asset = asset item.kindHint = kindHint
						if kindHint and not named and o.ImageColor3 then
							local color = o.ImageColor3 local hi = math.max(color.R, color.G, color.B) local lo = math.min(color.R, color.G, color.B)
							if hi - lo < 0.15 then item.tint = lo > 0.8 and 1 or hi < 0.34 and -1 or nil end
						end
					end
				elseif kind == 2 and o.Text ~= "" and o.TextTransparency < 0.95 then
					local t = o.Text:gsub("<.->", ""):gsub("️", ""):match("^%s*(.-)%s*$") local symbol = named or Vision.name(t)
					if symbol and (named or #t <= 3 or tag:find("piece", 1, true)) and not t:match("^[a-h][1-8]$") then
						put("glyph" .. symbol, v.X, v.Y, math.min(z.X, z.Y), symbol, o.ZIndex, true, o)
					else
						labels[#labels + 1] = { x = v.X, y = v.Y, t = t:lower(), raw = t }
						local name = path:lower():gsub("[_%- ]", "")
						if name:find("movehistory", 1, true) or name:find("movelist", 1, true) or name:find("notation", 1, true) then
							local first = clean(t):match("^([^,%s;]+)")
							if
								first
								and ( first:match("^[KQRBN]?[a-h]?[1-8]?x?[a-h][1-8]=?[QRBN]?$") or first:match("^[a-h][1-8][a-h][1-8][qrbn]?$") or first == "O-O" or first == "O-O-O" )
							then
								labels.moves = labels.moves or {}
								labels.moves[#labels.moves + 1] = { t = t, x = v.X, y = v.Y }
							end
						end
						local side = clockSide(path) local seconds = clockSeconds(t)
						if side and seconds then if clocks[side] ~= nil and clocks[side] ~= seconds then clocks[side] = false else clocks[side] = seconds end end
					end
				elseif kind == 3 and o:IsA("ViewportFrame") then
					local model = skins.model(o)
					if model or named then
						local id = model and model.Name or "" local p = model and Vision.identity(model, pg, metadata)
						put("viewport" .. id, v.X, v.Y, z.X, p or named, o.ZIndex, true, o)
					end
				elseif kind == 3 and named and z.X > 8 and z.Y > 8 and A(z.X - z.Y) < 0.35 * z.X then
					put("frame" .. named, v.X, v.Y, math.max(z.X, z.Y), named, o.ZIndex, true, o)
				end
			end
		end
		clockReadings = {}
		for side, seconds in pairs(clocks) do
			if seconds then
				clockReadings[side] = { seconds = seconds, at = now } local before = lastClocks[side]
				if before and before > seconds and before - seconds < 4 then running = side clockAt = now end
			end
		end
		lastClocks = clocks
		if now - clockAt < 1.3 and clocks[running] then labels.running = running end
		if tiles.a1 and tiles.h8 and tiles.a8 and tiles.h1 then
			local a, z = tiles.a1, tiles.h8 local d = A(z.x - a.x) / 7
			if
				d >= 10
				and A(A(z.y - a.y) - 7 * d) < 0.24 * d
				and (z.x - a.x) * (z.y - a.y) < 0
				and A(tiles.h1.y - a.y) < 0.2 * d
				and A(tiles.a8.x - a.x) < 0.2 * d
			then
				labels.orientation = z.x > a.x and 1 or -1
				rects[#rects + 1] = { x = math.min(a.x, z.x), y = math.min(a.y, z.y), d = d, priority = 16 }
			end
		end
		Vision.tiles(groups, rects)
		local light, dark = 0, 0
		for _, o in ipairs(list) do if o.kindHint == 6 and o.tint then if o.tint == 1 then light = light + 1 else dark = dark + 1 end end end
		if light == 1 and dark == 1 then
			for _, o in ipairs(list) do if o.kindHint and o.tint and not o.p then o.p = o.kindHint * o.tint o.key = o.key .. "#" .. o.p end end
		end
		local filtered = list
		table.sort(rects, function(a, z) return a.priority > z.priority or a.priority == z.priority and a.d > z.d end)
		while #rects > 16 do rects[#rects] = nil end
		return filtered, labels, rects, metadata
	end
	local function breathe() local now = os.clock() if not sensor.slice or now - sensor.slice > Brain.budget then task.wait() sensor.slice = os.clock() end end
	-- Poll only visible PlayerGui elements. Never dispatch clicks or server events.
	local previousEpoch, pending, missing, suspended = -1, nil, nil, false local known = {}
	local function autoCycle()
		local token = epoch
		if previousEpoch ~= token then previousEpoch = token pending = nil missing = nil suspended = false lastJournal = nil historyMemo = {} known = {} end
		local list, labels, rects, metadata = scan() local record = readJournal(labels) local now = os.clock()
		local grid, pos, reason, one, two
		if g and b and not g.textOnly and not g.direct and (forced or not labels.orientation or labels.orientation == g.s) then
			local view = Vision.snapshot(g, list, labels, record)
			if view then
				if same(view, b) then
					if not record or same(record, view) then grid, pos = g, b if record and (key(b) ~= key(record) or b.limited) then pos = record end end
				else
					pos, one, two = Vision.link(b, view) if pos then grid = g end
				end
			end
		end
		if not grid then
			if record then grid = Vision.direct(labels, rects, list, record, forced, g and g.direct and g or nil) end
			if grid then
				pos = record
			else
				grid, pos, reason = find(list, labels, forced, b, known, breathe, rects)
				if not grid and next(known) then grid, pos, reason = find(list, labels, forced, b, {}, breathe, rects) end
			end
		end
		if token ~= epoch or mode ~= "auto" or not gui.Parent then return end
		if grid and pos and Vision.valid(pos) then
			local side = mine or labels.player or grid.player or grid.s local signal = Vision.turn(labels, grid.s)
			if pos.assumed and signal then
				local corrected = prepare(pos) corrected.s = signal corrected.assumed = nil corrected.e = 0
				if Vision.valid(corrected) then pos = corrected end
			end
			if labels.turn and labels.turn ~= pos.s then
				grid = nil reason = "Смена хода"
			elseif
				g
				and b
				and same(pos, b)
				and key(pos) == key(b)
				and (pos.half or 0) == (b.half or 0)
				and g.s == grid.s
				and g.player == side
				and g.textOnly == grid.textOnly
				and b.assumed == pos.assumed
			then
				local changed = A(g.x - grid.x) > 0.3 or A(g.y - grid.y) > 0.3 or A(g.d - grid.d) > 0.1 grid.reference = b grid.player = side
				g = grid
				if not g.textOnly then Vision.track(g, b, list) end
				if changed then fit() end
				missing = nil pending = nil if suspended then suspended = false think() end
				return
			else
				if b and not one and not same(b, pos) then local linked, m1, m2 = Vision.link(b, pos) if linked and linked.s == pos.s then one, two = m1, m2 end end
				grid.player = side local stamp = key(pos) local confirmed = grid.direct or (one and not pos.assumed and not grid.shape and not grid.textOnly and not pos.limited and (labels.turn==pos.s or record and same(record,pos)))
					or pending
						and pending.key == stamp
						and pending.s == grid.s
						and pending.player == side
						and same(pending.b, pos)
						and A(pending.x - grid.x) < 1.5
						and A(pending.y - grid.y) < 1.5
				if confirmed then
					pending = nil missing = nil suspended = false
					if not grid.textOnly then Vision.track(grid, pos, list) if grid.map and not pos.limited and not grid.guessed then known = grid.map end end
					commit(grid, pos, one, two)
				else
					if not suspended then clear("Сверяю позицию") suspended = true end
					pending = { b = pos, key = stamp, s = grid.s, player = side, x = grid.x, y = grid.y }
				end
				return
			end
		end
		pending = nil if not missing then missing = now end
		if not g or now - missing > 0.14 or labels.turn and b and labels.turn ~= b.s then
			if not suspended then clear("Ищу доску") suspended = true end
			if now - missing > 0.55 then g = nil end
			state.Text = reason or "Ищу 2D-доску" info.Text = "Сеток " .. #rects .. "   ·   объектов " .. #list
			detail.Text = "Начни партию с ботом. Для ручного ввода позиции открой «Доска»."
			if #list > 0 then skins.refresh(metadata) end
			update()
		end
	end
	task.defer(function()
		local slice = os.clock()
		learnBook(function() if gui.Parent and os.clock() - slice > Brain.budget then task.wait() slice = os.clock() end end)
	end)
	local nextWarning,nextScan = 0,0
	while gui.Parent do
		if mode=="auto" and (dirty or sensor.dirty or pending or missing or not g or not pg.Changed or os.clock()>=nextScan) then
			sensor.dirty=false dirty=false nextScan=os.clock()+(g and g.direct and .05 or .095)
			sensor.slice = os.clock() local ok, err = pcall(autoCycle)
			if not ok and gui.Parent and mode == "auto" then
				if os.clock() > nextWarning then warn("LuChess / scan / " .. tostring(err)) nextWarning = os.clock() + 4 end
				epoch = epoch + 1 g = nil
				clear("Повторный поиск")
				detail.Text = "Доступны встроенная доска и ввод FEN"
			end
		end
		task.wait(mode=="local" and .16 or pending and .012 or g and .016 or .10)
	end
end
launch()

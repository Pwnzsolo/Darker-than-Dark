local S = game:GetService("AssetService")
local raw = game:GetService("EncodingService"):Base64Decode(buffer.fromstring(B64))
local r32, ru = buffer.readf32, buffer.readu32
local nv, nl = ru(raw, 0), ru(raw, 4)
local pc = 8
local pi = pc + nv * 12
local pn = pi + nl * 4
local pu = pn + nl * 12
local m = S:CreateEditableMesh()
local vs, ns, us = table.create(nv), table.create(nl), table.create(nl)
for i = 0, nv - 1 do
	vs[i] =
		m:AddVertex(Vector3.new(r32(raw, pc + i * 12), r32(raw, pc + i * 12 + 4), r32(raw, pc + i * 12 + 8)))
end
for i = 0, nl - 1 do
	ns[i] =
		m:AddNormal(Vector3.new(r32(raw, pn + i * 12), r32(raw, pn + i * 12 + 4), r32(raw, pn + i * 12 + 8)))
	us[i] = m:AddUV(Vector2.new(r32(raw, pu + i * 8), r32(raw, pu + i * 8 + 4)))
end
for t = 0, nl - 1, 3 do
	local f = m:AddTriangle(vs[ru(raw, pi + t * 4)], vs[ru(raw, pi + t * 4 + 4)], vs[ru(raw, pi + t * 4 + 8)])
	m:SetFaceNormals(f, { ns[t], ns[t + 1], ns[t + 2] })
	m:SetFaceUVs(f, { us[t], us[t + 1], us[t + 2] })
end
if DRY then
	return "dry " .. NAME .. " " .. tostring(m:GetSize())
end
local ok, res, id = pcall(function()
	return S:CreateAssetAsync(
		m,
		Enum.AssetType.Mesh,
		{
			Name = NAME,
			Description = "Original model for Lewter",
			CreatorId = game:GetService("StudioService"):GetUserId(),
			CreatorType = Enum.AssetCreatorType.User,
		}
	)
end)
return string.format("MESH %s %s %s", NAME, tostring(res), tostring(id))

-- Pure-Lua AWS Cognito USER_SRP_AUTH implementation (zero C/FFI dependencies).
-- Compatible with Lua 5.1 and Control4 LuaJIT.
-- Implements: SHA-256, HMAC-SHA256, HKDF-SHA256 ("Caldera Derived Key"), Base64,
-- unsigned BigInt (base 2^24), and Cognito PASSWORD_VERIFIER challenge math.

local M = {}

local floor = math.floor
local char = string.char
local byte = string.byte
local sub = string.sub
local format = string.format
local concat = table.concat

-- Cognito 3072-bit safe prime N (RFC 3526 / amazon-cognito-identity-js)
M.N_HEX = "ffffffffffffffffc90fdaa22168c234c4c6628b80dc1cd1" ..
          "29024e088a67cc74020bbea63b139b22514a08798e3404dd" ..
          "ef9519b3cd3a431b302b0a6df25f14374fe1356d6d51c245" ..
          "e485b576625e7ec6f44c42e9a637ed6b0bff5cb6f406b7ed" ..
          "ee386bfb5a899fa5ae9f24117c4b1fe649286651ece45b3d" ..
          "c2007cb8a163bf0598da48361c55d39a69163fa8fd24cf5f" ..
          "83655d23dca3ad961c62f356208552bb9ed529077096966d" ..
          "670c354e4abc9804f1746c08ca18217c32905e462e36ce3b" ..
          "e39e772c180e86039b2783a2ec07a28fb5c55df06f4c52c9" ..
          "de2bcbf6955817183995497cea956ae515d2261898fa0510" ..
          "15728e5a8aaac42dad33170d04507a33a85521abdf1cba64" ..
          "ecfb850458dbef0a8aea71575d060c7db3970f85a6e1e4c7" ..
          "abf5ae8cdb0933d71e8c94e04a25619dcee3d2261ad2ee6b" ..
          "f12ffa06d98a0864d87602733ec86a64521f2b18177b200c" ..
          "bbe117577a615d6c770988c0bad946e208e24fa074e5ab31" ..
          "43db5bfce0fd108e4b82d120a93ad2caffffffffffffffff"
M.G_HEX = "2"

--------------------------------------------------------------------------------
-- Pure-Lua 32-bit bitwise helpers (no bit/bit32 library required)
--------------------------------------------------------------------------------
local MOD32 = 4294967296

local function bxor32(a, b)
  local r, p = 0, 1
  for _ = 1, 32 do
    local x, y = a % 2, b % 2
    if x ~= y then r = r + p end
    a = (a - x) / 2
    b = (b - y) / 2
    p = p * 2
  end
  return r
end

local function band32(a, b)
  local r, p = 0, 1
  for _ = 1, 32 do
    local x, y = a % 2, b % 2
    if x == 1 and y == 1 then r = r + p end
    a = (a - x) / 2
    b = (b - y) / 2
    p = p * 2
  end
  return r
end

local function bnot32(a)
  return (MOD32 - 1) - (a % MOD32)
end

local function rrot32(a, n)
  local p = 2 ^ n
  local lo = a % p
  return ((a - lo) / p) + lo * (2 ^ (32 - n))
end

local function rshift32(a, n)
  return floor((a % MOD32) / (2 ^ n))
end

-- Use LuaJIT's built-in bit library when available for speed.
local has_bit, bit = pcall(require, "bit")
if has_bit and bit and bit.bxor and bit.band and bit.bnot and bit.ror and bit.rshift then
  local _bxor, _band, _bnot, _ror, _rshift = bit.bxor, bit.band, bit.bnot, bit.ror, bit.rshift
  bxor32 = function(a, b) return _bxor(a, b) % MOD32 end
  band32 = function(a, b) return _band(a, b) % MOD32 end
  bnot32 = function(a) return _bnot(a) % MOD32 end
  rrot32 = function(a, n) return _ror(a, n) % MOD32 end
  rshift32 = function(a, n) return _rshift(a, n) % MOD32 end
end

--------------------------------------------------------------------------------
-- SHA-256 (FIPS 180-4)
--------------------------------------------------------------------------------
local K256 = {
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
}

local function u32_to_be(n)
  n = n % MOD32
  local b4 = n % 256; n = (n - b4) / 256
  local b3 = n % 256; n = (n - b3) / 256
  local b2 = n % 256; n = (n - b2) / 256
  local b1 = n % 256
  return char(b1, b2, b3, b4)
end

function M.sha256_raw(msg)
  msg = tostring(msg or "")
  local len = #msg
  local bitlen = len * 8
  local padlen = (56 - ((len + 1) % 64)) % 64
  local padded = msg .. "\x80" .. string.rep("\0", padlen) ..
    u32_to_be(floor(bitlen / MOD32)) .. u32_to_be(bitlen % MOD32)

  local h0, h1, h2, h3 = 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a
  local h4, h5, h6, h7 = 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  local w = {}

  for i = 1, #padded, 64 do
    for j = 1, 16 do
      local o = i + (j - 1) * 4
      local b1, b2, b3, b4 = byte(padded, o, o + 3)
      w[j] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
    end
    for j = 17, 64 do
      local w15, w2 = w[j - 15], w[j - 2]
      local s0 = bxor32(bxor32(rrot32(w15, 7), rrot32(w15, 18)), rshift32(w15, 3))
      local s1 = bxor32(bxor32(rrot32(w2, 17), rrot32(w2, 19)), rshift32(w2, 10))
      w[j] = (w[j - 16] + s0 + w[j - 7] + s1) % MOD32
    end

    local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7
    for j = 1, 64 do
      local S1 = bxor32(bxor32(rrot32(e, 6), rrot32(e, 11)), rrot32(e, 25))
      local ch = bxor32(band32(e, f), band32(bnot32(e), g))
      local temp1 = (h + S1 + ch + K256[j] + w[j]) % MOD32
      local S0 = bxor32(bxor32(rrot32(a, 2), rrot32(a, 13)), rrot32(a, 22))
      local maj = bxor32(bxor32(band32(a, b), band32(a, c)), band32(b, c))
      local temp2 = (S0 + maj) % MOD32

      h = g
      g = f
      f = e
      e = (d + temp1) % MOD32
      d = c
      c = b
      b = a
      a = (temp1 + temp2) % MOD32
    end

    h0 = (h0 + a) % MOD32
    h1 = (h1 + b) % MOD32
    h2 = (h2 + c) % MOD32
    h3 = (h3 + d) % MOD32
    h4 = (h4 + e) % MOD32
    h5 = (h5 + f) % MOD32
    h6 = (h6 + g) % MOD32
    h7 = (h7 + h) % MOD32
  end

  return u32_to_be(h0) .. u32_to_be(h1) .. u32_to_be(h2) .. u32_to_be(h3) ..
         u32_to_be(h4) .. u32_to_be(h5) .. u32_to_be(h6) .. u32_to_be(h7)
end

function M.bytes_to_hex(s)
  local out = {}
  for i = 1, #s do
    out[i] = format("%02x", byte(s, i))
  end
  return concat(out)
end

function M.hex_to_bytes(hex)
  hex = tostring(hex or "")
  if #hex % 2 == 1 then hex = "0" .. hex end
  local out = {}
  for i = 1, #hex, 2 do
    out[#out + 1] = char(tonumber(sub(hex, i, i + 1), 16) or 0)
  end
  return concat(out)
end

function M.sha256_hex(msg)
  return M.bytes_to_hex(M.sha256_raw(msg))
end

function M.hex_hash(hex_str)
  return M.sha256_hex(M.hex_to_bytes(hex_str))
end

--------------------------------------------------------------------------------
-- HMAC-SHA256 & HKDF-SHA256
--------------------------------------------------------------------------------
function M.hmac_sha256_raw(key, msg)
  local blocksize = 64
  if #key > blocksize then
    key = M.sha256_raw(key)
  end
  if #key < blocksize then
    key = key .. string.rep("\0", blocksize - #key)
  end
  local ipad, opad = {}, {}
  for i = 1, blocksize do
    local k = byte(key, i)
    ipad[i] = char(bxor32(k, 0x36))
    opad[i] = char(bxor32(k, 0x5c))
  end
  local inner = M.sha256_raw(concat(ipad) .. msg)
  return M.sha256_raw(concat(opad) .. inner)
end

function M.compute_hkdf(ikm, salt)
  local prk = M.hmac_sha256_raw(salt, ikm)
  local info = "Caldera Derived Key" .. char(1)
  local okm = M.hmac_sha256_raw(prk, info)
  return sub(okm, 1, 16)
end

--------------------------------------------------------------------------------
-- Base64 encode / decode
--------------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_INV = {}
for i = 1, #B64 do
  B64_INV[byte(B64, i)] = i - 1
end

function M.base64_encode(data)
  local out = {}
  local len = #data
  for i = 1, len, 3 do
    local a = byte(data, i)
    local b = byte(data, i + 1)
    local c = byte(data, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1 = floor(n / 262144) % 64
    local c2 = floor(n / 4096) % 64
    local c3 = floor(n / 64) % 64
    local c4 = n % 64
    out[#out + 1] = sub(B64, c1 + 1, c1 + 1) ..
                    sub(B64, c2 + 1, c2 + 1) ..
                    (b and sub(B64, c3 + 1, c3 + 1) or "=") ..
                    (c and sub(B64, c4 + 1, c4 + 1) or "=")
  end
  return concat(out)
end

function M.base64_decode(s)
  local out = {}
  local clean = tostring(s or ""):gsub("[^%w%+/=]", "")
  for i = 1, #clean, 4 do
    local c1 = B64_INV[byte(clean, i)] or 0
    local c2 = B64_INV[byte(clean, i + 1)] or 0
    local ch3 = byte(clean, i + 2)
    local ch4 = byte(clean, i + 3)
    local c3 = (ch3 and ch3 ~= 61) and (B64_INV[ch3] or 0) or 0
    local c4 = (ch4 and ch4 ~= 61) and (B64_INV[ch4] or 0) or 0
    local n = ((c1 * 64 + c2) * 64 + c3) * 64 + c4
    out[#out + 1] = char(floor(n / 65536) % 256)
    if ch3 and ch3 ~= 61 then
      out[#out + 1] = char(floor(n / 256) % 256)
    end
    if ch4 and ch4 ~= 61 then
      out[#out + 1] = char(n % 256)
    end
  end
  return concat(out)
end

--------------------------------------------------------------------------------
-- Unsigned BigInt (little-endian base 2^24, exact in IEEE-754 double)
--------------------------------------------------------------------------------
local BASE = 16777216 -- 2^24

local function bn_trim(a)
  local n = #a
  while n > 0 and a[n] == 0 do
    a[n] = nil
    n = n - 1
  end
  return a
end

local function bn_from_hex(hex)
  hex = tostring(hex or ""):gsub("^0+", "")
  if hex == "" then return {} end
  local a = {}
  local len = #hex
  local i = len
  while i > 0 do
    local start = i - 5
    if start < 1 then start = 1 end
    a[#a + 1] = tonumber(sub(hex, start, i), 16)
    i = start - 1
  end
  return bn_trim(a)
end

local function bn_to_hex(a)
  local n = #a
  if n == 0 then return "0" end
  local out = { format("%x", a[n]) }
  for i = n - 1, 1, -1 do
    out[#out + 1] = format("%06x", a[i])
  end
  return concat(out)
end

local function bn_cmp(a, b)
  local na, nb = #a, #b
  if na ~= nb then return na < nb and -1 or 1 end
  for i = na, 1, -1 do
    if a[i] ~= b[i] then
      return a[i] < b[i] and -1 or 1
    end
  end
  return 0
end

local function bn_add(a, b)
  local na, nb = #a, #b
  local n = na > nb and na or nb
  local r = {}
  local carry = 0
  for i = 1, n do
    local s = (a[i] or 0) + (b[i] or 0) + carry
    if s >= BASE then
      r[i] = s - BASE
      carry = 1
    else
      r[i] = s
      carry = 0
    end
  end
  if carry > 0 then r[n + 1] = carry end
  return bn_trim(r)
end

-- Assumes a >= b.
local function bn_sub(a, b)
  local na = #a
  local r = {}
  local borrow = 0
  for i = 1, na do
    local d = (a[i] or 0) - (b[i] or 0) - borrow
    if d < 0 then
      r[i] = d + BASE
      borrow = 1
    else
      r[i] = d
      borrow = 0
    end
  end
  return bn_trim(r)
end

local function bn_mul(a, b)
  local na, nb = #a, #b
  if na == 0 or nb == 0 then return {} end
  local r = {}
  for i = 1, na + nb do r[i] = 0 end
  for i = 1, na do
    local ai = a[i]
    local carry = 0
    for j = 1, nb do
      local idx = i + j - 1
      local p = ai * b[j] + r[idx] + carry
      carry = floor(p / BASE)
      r[idx] = p - carry * BASE
    end
    local idx = i + nb
    while carry > 0 do
      local s = r[idx] + carry
      if s >= BASE then
        r[idx] = s - BASE
        carry = 1
      else
        r[idx] = s
        carry = 0
      end
      idx = idx + 1
    end
  end
  return bn_trim(r)
end

-- Fast limb-by-limb remainder a mod m (Knuth-style base 2^24 reduction).
local function bn_mul_scalar(a, s)
  if s == 0 or #a == 0 then return {} end
  if s == 1 then
    local c = {}
    for i = 1, #a do c[i] = a[i] end
    return c
  end
  local r = {}
  local carry = 0
  for i = 1, #a do
    local p = a[i] * s + carry
    carry = floor(p / BASE)
    r[i] = p - carry * BASE
  end
  if carry > 0 then r[#r + 1] = carry end
  return r
end

local function bn_div_scalar(a, d)
  local r = {}
  local rem = 0
  for i = #a, 1, -1 do
    local cur = rem * BASE + a[i]
    local q = floor(cur / d)
    r[i] = q
    rem = cur - q * d
  end
  return bn_trim(r), rem
end

local function bn_mod(a, m)
  local na, nm = #a, #m
  if nm == 0 then error("Division by zero") end
  if na < nm or (na == nm and bn_cmp(a, m) < 0) then
    local copy = {}
    for i = 1, na do copy[i] = a[i] end
    return copy
  end

  local f = floor(BASE / (m[nm] + 1))
  local u = bn_mul_scalar(a, f)
  local v = bn_mul_scalar(m, f)
  local nu, nv = #u, #v
  local vn1 = v[nv]
  local vn2 = v[nv - 1] or 0

  -- Ensure an extra top slot for the leading quotient step.
  u[nu + 1] = 0

  for j = nu - nv + 1, 1, -1 do
    local hi = u[j + nv] or 0
    local lo = u[j + nv - 1] or 0
    local lo2 = u[j + nv - 2] or 0
    local num = hi * BASE + lo
    local qhat = floor(num / vn1)
    local rhat = num - qhat * vn1
    if qhat >= BASE then
      qhat = BASE - 1
      rhat = num - qhat * vn1
    end
    while rhat < BASE and qhat * vn2 > rhat * BASE + lo2 do
      qhat = qhat - 1
      rhat = rhat + vn1
    end

    if qhat > 0 then
      local borrow = 0
      for i = 1, nv do
        local p = qhat * v[i] + borrow
        local qcarry = floor(p / BASE)
        local subval = p - qcarry * BASE
        local diff = (u[j + i - 1] or 0) - subval
        if diff < 0 then
          u[j + i - 1] = diff + BASE
          borrow = qcarry + 1
        else
          u[j + i - 1] = diff
          borrow = qcarry
        end
      end
      local top = (u[j + nv] or 0) - borrow
      if top < 0 then
        -- qhat was 1 too large: add v back once.
        local carry = 0
        for i = 1, nv do
          local s = (u[j + i - 1] or 0) + v[i] + carry
          if s >= BASE then
            u[j + i - 1] = s - BASE
            carry = 1
          else
            u[j + i - 1] = s
            carry = 0
          end
        end
        u[j + nv] = top + carry
      else
        u[j + nv] = top
      end
    end
  end

  local rem = bn_trim(u)
  if f > 1 then
    rem = bn_div_scalar(rem, f)
  end
  return rem
end

-- Modular exponentiation: base^exp mod m (square-and-multiply, LSB-first).
local function bn_modpow(base, exp, m)
  local result = { 1 }
  local b = bn_mod(base, m)
  for i = 1, #exp do
    local limb = exp[i]
    local bits = (i == #exp) and nil or 24
    local bit_idx = 0
    while (bits and bit_idx < bits) or (not bits and limb > 0) do
      if limb % 2 == 1 then
        result = bn_mod(bn_mul(result, b), m)
      end
      limb = floor(limb / 2)
      bit_idx = bit_idx + 1
      if limb > 0 or (bits and bit_idx < bits) or i < #exp then
        b = bn_mod(bn_mul(b, b), m)
      end
    end
  end
  return result
end

-- Compute (a - b) mod m safely when a, b may be >= m or a < b.
local function bn_sub_mod(a, b, m)
  local am = bn_mod(a, m)
  local bm = bn_mod(b, m)
  if bn_cmp(am, bm) < 0 then
    am = bn_add(am, m)
  end
  return bn_sub(am, bm)
end

--------------------------------------------------------------------------------
-- Cognito SRP helpers
--------------------------------------------------------------------------------
local BIG_N = bn_from_hex(M.N_HEX)
local BIG_G = bn_from_hex(M.G_HEX)
local BIG_K = bn_from_hex(M.hex_hash("00" .. M.N_HEX .. "0" .. M.G_HEX))

function M.pad_hex(hex_str)
  local h = tostring(hex_str or ""):lower()
  if h == "" then h = "0" end
  if #h % 2 == 1 then
    h = "0" .. h
  elseif sub(h, 1, 1):match("[89abcdef]") then
    h = "00" .. h
  end
  return h
end

function M.format_cognito_timestamp(unix_time)
  local ts = os.date("!%a %b %d %H:%M:%S UTC %Y", unix_time or os.time())
  return (ts:gsub(" 0(%d) ", " %1 "))
end

-- Generate a random 128-byte (1024-bit) hex string for small_a.
-- Uses os.time(), os.clock(), and Lua's math.random (seeded per call).
function M.generate_small_a_hex()
  local seed = (os.time() % 2147483647) + floor((os.clock() * 1000000) % 2147483647)
  math.randomseed(seed)
  local hex = {}
  for i = 1, 256 do
    hex[i] = format("%x", math.random(0, 15))
  end
  local a = bn_mod(bn_from_hex(concat(hex)), BIG_N)
  if #a == 0 then
    a = { 1 }
  end
  return bn_to_hex(a)
end

-- Create a new SRP session with small_a and large_a = g^a mod N.
function M.new_session(username, password, user_pool_id, client_id, small_a_hex)
  local a_hex = small_a_hex or M.generate_small_a_hex()
  local small_a = bn_mod(bn_from_hex(a_hex), BIG_N)
  if #small_a == 0 then
    error("Invalid small_a")
  end
  local large_a = bn_modpow(BIG_G, small_a, BIG_N)
  if #large_a == 0 then
    error("Safety check for A failed")
  end
  local pool_name = tostring(user_pool_id or ""):match("^[^_]+_(.+)$") or tostring(user_pool_id or "")
  return {
    username = tostring(username or ""),
    password = tostring(password or ""),
    user_pool_id = tostring(user_pool_id or ""),
    pool_name = pool_name,
    client_id = tostring(client_id or ""),
    small_a = small_a,
    large_a = large_a,
    large_a_hex = bn_to_hex(large_a),
  }
end

-- Build PASSWORD_VERIFIER ChallengeResponses table from Cognito challenge params.
function M.process_challenge(session, challenge_params, timestamp_override)
  local user_id = challenge_params.USER_ID_FOR_SRP
  local salt_hex = challenge_params.SALT
  local srp_b_hex = challenge_params.SRP_B
  local secret_block_b64 = challenge_params.SECRET_BLOCK

  if not user_id or not salt_hex or not srp_b_hex or not secret_block_b64 then
    return nil, "Incomplete PASSWORD_VERIFIER ChallengeParameters"
  end

  local big_b = bn_from_hex(srp_b_hex)
  local u_hex = M.hex_hash(M.pad_hex(session.large_a_hex) .. M.pad_hex(bn_to_hex(big_b)))
  local u_val = bn_from_hex(u_hex)
  if #u_val == 0 then
    return nil, "SRP U value cannot be zero"
  end

  local user_pass = session.pool_name .. user_id .. ":" .. session.password
  local user_pass_hash = M.sha256_hex(user_pass)
  local x_hex = M.hex_hash(M.pad_hex(salt_hex) .. user_pass_hash)
  local x_val = bn_from_hex(x_hex)

  local g_mod_pow_xn = bn_modpow(BIG_G, x_val, BIG_N)
  local k_gxn = bn_mul(BIG_K, g_mod_pow_xn)
  local base_s = bn_sub_mod(big_b, k_gxn, BIG_N)
  local exp_s = bn_add(session.small_a, bn_mul(u_val, x_val))
  local s_val = bn_modpow(base_s, exp_s, BIG_N)

  local hkdf = M.compute_hkdf(
    M.hex_to_bytes(M.pad_hex(bn_to_hex(s_val))),
    M.hex_to_bytes(M.pad_hex(bn_to_hex(u_val)))
  )

  local timestamp = timestamp_override or M.format_cognito_timestamp()
  local secret_block_bytes = M.base64_decode(secret_block_b64)
  local msg = session.pool_name .. user_id .. secret_block_bytes .. timestamp
  local signature = M.base64_encode(M.hmac_sha256_raw(hkdf, msg))

  return {
    TIMESTAMP = timestamp,
    USERNAME = user_id,
    PASSWORD_CLAIM_SECRET_BLOCK = secret_block_b64,
    PASSWORD_CLAIM_SIGNATURE = signature,
  }, nil
end

-- Expose BigInt helpers for testing
M._bn_from_hex = bn_from_hex
M._bn_to_hex = bn_to_hex
M._bn_modpow = bn_modpow

return M

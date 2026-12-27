-- Sega Genesis (No-Control AV Source) - Control4 DriverWorks
-- Exposes HDMI, Composite Video, and Stereo Audio outputs for Watch routing with no IR/IP/Serial control.

local PROXY_BINDING_ID = 5001

local function dbg(msg)
  if Properties and Properties["Debug Mode"] == "On" then
    print("[Sega Genesis AV] " .. tostring(msg))
  end
end

function OnDriverLateInit()
  dbg("Sega Genesis AV Source initialized (No Control).")
end

function ReceivedFromProxy(idBinding, strCommand, tParams)
  -- Intentionally no-op: Original Sega Genesis is controlled via wired controllers and physical Power/Reset switches.
  dbg("Ignored proxy command id=" .. tostring(idBinding) .. " cmd=" .. tostring(strCommand))
end

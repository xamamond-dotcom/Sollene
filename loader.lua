-- GekkoHub loader
-- Loads the built bundle straight from GitHub raw.
-- A cache-busting query keeps executors / CDNs from serving an old build.
loadstring(game:HttpGet("https://raw.githubusercontent.com/xamamond-dotcom/GekkoHub/main/dist/GekkoHub.lua?v=" .. tostring(tick())))()

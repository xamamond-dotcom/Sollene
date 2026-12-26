-- Sollene loader
-- Loads the built bundle straight from GitHub raw.
-- A cache-busting query keeps executors / CDNs from serving an old build.
loadstring(game:HttpGet("https://raw.githubusercontent.com/xamamond-dotcom/Sollene/main/dist/Sollene.lua?v=" .. tostring(tick())))()

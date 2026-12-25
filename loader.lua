-- Sollene loader
-- Loads the built bundle straight from GitHub raw.
-- NOTE: raw.githubusercontent.com returns 404 for private repositories
-- unless the request is authenticated. Make the repo public for this
-- loader to work as-is.
loadstring(game:HttpGet("https://raw.githubusercontent.com/xamamond-dotcom/Sollene/main/dist/Sollene.lua"))()

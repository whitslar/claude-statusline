# Changelog

## [2.0.0](https://github.com/whitslar/claude-statusline/compare/v1.1.0...v2.0.0) (2026-12-22)


### ⚠ BREAKING CHANGES

* the script is now ~/claude-statusline/statusline. Update the statusLine command in ~/.claude/settings.json to drop the .sh extension.

### Features

* **cache:** show prompt cache status ([3f6651a](https://github.com/whitslar/claude-statusline/commit/3f6651a34b7ad7c9688198296d396c9a9f61cb35))
* **chrome:** show when Claude in Chrome is on for the session ([a1f3d7a](https://github.com/whitslar/claude-statusline/commit/a1f3d7a03d493cf941464804809467d2fcdb0b2b))
* **config:** read options from a config file ([54691f8](https://github.com/whitslar/claude-statusline/commit/54691f81d42eefcb49350efce312dc859aed6df3))
* **debug:** write debug info to a log file ([66988bb](https://github.com/whitslar/claude-statusline/commit/66988bb344d076c4d4b71c72b3a9123f925ee5a3))
* **install:** add a one-line installer ([8282058](https://github.com/whitslar/claude-statusline/commit/82820586dbdf50ce9907bb3ae95fa12416e0b55e))
* **layout:** drop lower-priority sections to fit the terminal width ([ebd59a7](https://github.com/whitslar/claude-statusline/commit/ebd59a71e3518f208ab738c2e48191bb82c5b15d))
* **plan:** show when the session has a saved plan ([d9328c0](https://github.com/whitslar/claude-statusline/commit/d9328c0fae1b5c5045be65b7a4dbcec9a2a42d9f))
* **remote:** show when Remote Control is connected ([5f6c9f9](https://github.com/whitslar/claude-statusline/commit/5f6c9f933cfc7e44c803276933b65cce358ca13e))
* **session:** show 5-hour rate limit usage percentage ([eadcd39](https://github.com/whitslar/claude-statusline/commit/eadcd39dd19030a34e1a2ae638d7ec4f0977ec50))
* **update:** add --update and --rollback ([42f78a3](https://github.com/whitslar/claude-statusline/commit/42f78a310ef91bd509fdaecd09c67d7ddffbfd60))
* **update:** check for new releases and show when one is available ([2e27df9](https://github.com/whitslar/claude-statusline/commit/2e27df9dd1d5f66144738aa64f6c37634f08d30d))
* **usage:** save rate-limit usage for other tools ([cd0f790](https://github.com/whitslar/claude-statusline/commit/cd0f790138d86dfb88ab8929c5a475ac51bc7b2c))
* **usage:** separate reset timer and usage % with a bullet ([cbf9448](https://github.com/whitslar/claude-statusline/commit/cbf944824e174be82f27f256148dba81be63e55f))
* **usage:** show usage % after the reset timer in the timer's color ([eda078b](https://github.com/whitslar/claude-statusline/commit/eda078bf73d16e9fe6d5f45c285f8f6a96cd24e9))
* **weekly:** add opt-in 7-day usage percentage and reset timer ([4398f40](https://github.com/whitslar/claude-statusline/commit/4398f404d178a9bd3c247485110c824bd353aa2c))
* **weekly:** show the 7-day countdown in its largest unit ([47f5467](https://github.com/whitslar/claude-statusline/commit/47f54675b852dc932834a3752650f8c5ed62928a))


### Bug Fixes

* **daily:** honor CLAUDE_STATUSLINE_DAILY_CACHE_TTL ([1202189](https://github.com/whitslar/claude-statusline/commit/1202189f12c8fbcba6583d39e9af6ad520330783))
* **session:** hide estimated timer when no 5-hour limit applies ([79db74b](https://github.com/whitslar/claude-statusline/commit/79db74b74500cf1dfcf72b343cc15b084d9086c2))


### Performance

* cut subprocesses per refresh from ~52 to ~10 ([693308d](https://github.com/whitslar/claude-statusline/commit/693308df83615b4d8a53b078584bf1ad56765feb))


### Refactoring

* keep state in ~/.claude/claude-statusline/ ([6265c78](https://github.com/whitslar/claude-statusline/commit/6265c78ed17557f965babd79217d0e160e969645))
* rename statusline.sh to statusline ([b5d7a9e](https://github.com/whitslar/claude-statusline/commit/b5d7a9e9d68dd162130cc90c6600a0a5e2d14625))
* resolve shellcheck findings ([236a921](https://github.com/whitslar/claude-statusline/commit/236a92138c0697ff699405743ec58684ff8a5aae))


### Documentation

* **readme:** install from GitHub releases ([cc53c08](https://github.com/whitslar/claude-statusline/commit/cc53c086f94a741f0111d75ebf065c34aea90c43))

## [1.1.0](https://github.com/whitslar/claude-statusline/compare/v1.0.0...v1.1.0) (2026-12-11)


### Features

* add --version flag ([1dea889](https://github.com/whitslar/claude-statusline/commit/1dea889f38c67ff64d708cfb277653c34b9c1136))
* **model:** show reasoning effort level next to model name ([1c072fe](https://github.com/whitslar/claude-statusline/commit/1c072fe67c5fc984fc5bf6a8ce0e9e7cea76ba70))
* **session:** use rate_limits.five_hour.resets_at for session timer ([6f099ed](https://github.com/whitslar/claude-statusline/commit/6f099ed6e05aefa6473ac77ee85e87205d276256))


### Bug Fixes

* **context:** account for auto-compact window in context percentages ([49d8bf8](https://github.com/whitslar/claude-statusline/commit/49d8bf899c8229db9ffc19ff63d6dff0f7852e8f))


### Documentation

* **claude:** add branch, PR and release rules ([8d56e5f](https://github.com/whitslar/claude-statusline/commit/8d56e5fc8c975f8b9a382e8e478902e113c99038))
* document versioning, releases and commit conventions ([1b7a1bd](https://github.com/whitslar/claude-statusline/commit/1b7a1bd589ad5fff58cb44dcef9d36c51513d69b))
* **readme:** recommend refreshInterval in statusLine setup ([e34dbe9](https://github.com/whitslar/claude-statusline/commit/e34dbe9f07d3620b1c75b8b078570b10211cd78c))

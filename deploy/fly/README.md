# Deploying to Fly.io

The Hugging Face Space path needs a PRO subscription — `POST /api/repos/create`
answers `402 Payment Required` for a Docker Space on a free account. Fly runs
the same container instead, so `deploy/huggingface/Dockerfile` and
`deploy/huggingface/stage.sh` are reused as-is; nothing here forks them.

## First deploy

```bash
brew install flyctl
flyctl auth login
deploy/fly/deploy.sh
```

`deploy.sh` stages the tree, refuses to continue if the staged files contain
anything credential-shaped, deploys, and then pins the app to one machine.

To inspect what would ship without deploying:

```bash
deploy/fly/deploy.sh --stage-only   # writes .fly-staged/ (gitignored)
```

## One machine, always on — deliberately

This app is not stateless, and the config reflects that in three places:

- **`--ha=false`** on deploy, and `flyctl scale count 1` after. Fly provisions
  two machines by default. Rooms live in the `ROOMS` dict in `server/app.py`
  with no shared store behind it, so a second machine would serve some players
  a different game than the one the QR code sent them to.
- **`auto_stop_machines = 'off'` / `min_machines_running = 1`.** Rounds are
  driven by `asyncio` timers inside the process. A machine that stops
  mid-match takes the match with it, and a cold start in front of a room full
  of phones is its own kind of failure.
- **`concurrency.type = "connections"`.** Players hold a websocket open for a
  whole match, so request-per-second limits would measure the wrong thing.

Scaling this past one machine is not a config change. It needs rooms moved to
a shared store and the timers moved with them.

## After deploying

The app answers on `https://x-decoy.fly.dev`. Two things do not update
themselves:

- `web/static-assets/qr.png` still decodes to the original author's Space URL.
  Regenerate it against the Fly host before showing it to anyone:

  ```bash
  python -c "import segno; segno.make('https://x-decoy.fly.dev/?room=GROK', error='h').save('web/static-assets/qr.png', scale=8, border=2, dark='#04070B', light='#FFFFFF')"
  ```

- `scripts/space_mode_check.sh` defaults to the Space host. Point it at Fly
  with `SPACE_BASE_URL=https://x-decoy.fly.dev scripts/space_mode_check.sh`.

## Live mode

The Dockerfile defaults to `ARCADE_MODE=demo`, which makes no external calls.
For live mode set the key as a Fly secret rather than baking it into the image:

```bash
flyctl secrets set ARCADE_MODE=live XAI_API_KEY=... --config deploy/fly/fly.toml
```

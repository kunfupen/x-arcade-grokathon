# Deploying to Render

Render's free tier is the only host tested here that runs this container at no
cost with no code changes. The two alternatives were ruled out on facts, not
preference:

- **Hugging Face Docker Space** — `POST /api/repos/create` returns
  `402 Payment Required` on a free account. Gradio-on-ZeroGPU is the usual free
  escape hatch and also 402s until the account is 30 days old.
- **Fly.io** — no free allowance, only a one-time trial credit, then
  pay-as-you-go (roughly $3–4/month for one always-on `shared-cpu-1x`).

`deploy/fly/` and `deploy/huggingface/` are kept. Both work the moment you're
willing to pay for them.

## Deploying

Render deploys from GitHub, so this is a dashboard flow, not a CLI one:

1. https://dashboard.render.com → **New** → **Blueprint**
2. Connect `kunfupen/x-arcade-grokathon` and pick the `main` branch
3. Render reads [`render.yaml`](../../render.yaml) at the repo root and creates
   the `x-decoy` web service
4. **Apply**. The first build takes a while — it installs Python deps and copies
   ~67 MB of prebaked media into the image

The service lands at `https://x-decoy.onrender.com` (Render appends a suffix if
that name is taken). Every push to `main` redeploys.

## The spin-down, and why it is survivable

A free web service sleeps after 15 minutes with no inbound traffic and takes
about a minute to wake. For a demo driven by a QR code that sounds fatal, but:

- Render counts **websocket messages from existing connections** as inbound
  traffic, so an in-progress match keeps the service awake indefinitely.
- Only the *first* visitor after an idle period pays the wake cost.

So warm it up before you show it to anyone — open the URL a couple of minutes
early and wait for it to answer. If you want it awake for a whole event without
babysitting, point an uptime pinger at `/health` every 10 minutes.

Two consequences of the free tier worth knowing:

- **The filesystem is ephemeral.** Nothing written at runtime survives a
  restart. This app doesn't care — all media is baked into the image.
- **Rooms are lost on spin-down.** `ROOMS` in `server/app.py` is process memory,
  so a match cannot survive a sleep. It won't sleep mid-match, per above.

## After the first deploy

`web/static-assets/qr.png` still decodes to the original author's Hugging Face
Space. Regenerate it against the real host or phones will join someone else's
demo:

```bash
python -c "import segno; segno.make('https://x-decoy.onrender.com/?room=GROK', error='h').save('web/static-assets/qr.png', scale=8, border=2, dark='#04070B', light='#FFFFFF')"
```

Then commit and push; Render redeploys on its own.

## Live mode

The image ships `ARCADE_MODE=demo` and makes no outbound calls. For live mode,
add the key in the Render dashboard as a **secret** env var — never in
`render.yaml`, which is committed:

```
ARCADE_MODE=live
XAI_API_KEY=<your key>
```

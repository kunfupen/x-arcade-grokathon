# Render build for X Decoy.
#
# Render builds from the git repo, not from a locally staged tree, so this
# cannot reuse deploy/huggingface/stage.sh the way the Fly and Space paths do.
# The COPY list below mirrors that script's staged file list exactly — keep the
# two in sync. Notably absent and deliberately so: fixtures/ (record/replay of
# xAI calls, only reachable in live mode), paper/, artifacts/, and the decks.

FROM python:3.13-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY config.py fixtures_core.py ./
COPY server/ ./server/
COPY cartridges/ ./cartridges/
COPY plugins/ ./plugins/
COPY services/ ./services/
# The full web tree, including the ~67 MB of prebaked mp4/gif/jpg/mp3 the demo
# plays. This is the bulk of the image and is not optional: the media gates in
# stage.sh exist because a media-less build looks like a working app.
COPY web/ ./web/

# Offline demo: no API keys, no outbound calls. Live mode is opt-in via the
# Render dashboard (ARCADE_MODE=live plus XAI_API_KEY as a secret).
ENV ARCADE_MODE=demo
ENV ARCADE_GIF_MODE=alternate
ENV ARCADE_MATCH_ROUNDS=6
ENV ARCADE_IMAGINE_FAST=1
ENV ARCADE_IMAGINE_VIDEO_DURATION=1
ENV ARCADE_IMAGINE_WARMUP=1

# Render assigns the port at runtime and expects the service to bind it, unlike
# the Space's fixed 7860. Shell form on purpose so ${PORT} expands; exec form
# would pass the literal string to uvicorn.
EXPOSE 10000
CMD uvicorn server.app:app --host 0.0.0.0 --port ${PORT:-10000}

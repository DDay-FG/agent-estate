# voice-stack — local MLX STT service

Warm, always-on speech-to-text for Apple Silicon (FastAPI on 127.0.0.1:8990).
English routes to Parakeet (mlx-community/parakeet-tdt-0.6b-v3); other or
explicit languages lazy-load Whisper (mlx-community/whisper-large-v3-turbo).
Long audio is transcribed in chunks (30 s windows, 5 s overlap). A memory
circuit breaker tracks MLX active+cache bytes against a headroom threshold
and schedules a clean SIGTERM restart when exceeded; the supervisor brings
the service back warm.

Endpoints: POST /transcribe, POST /v1/audio/transcriptions
(OpenAI-compatible), GET /health.

Run: `uvicorn stt_service:app --host 127.0.0.1 --port 8990` (deps: fastapi, uvicorn, soundfile, parakeet-mlx, mlx-whisper).
For always-on use, adapt com.dday.voice-stt.plist.template (substitute $HOME).

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Setup
bundle install
rails db:create db:migrate

# Development server
bin/dev           # starts with foreman (preferred)
rails server      # or just the Rails server

# Tests
rails test                          # all tests
rails test test/models/foo_test.rb  # single test file
rails test test/models/foo_test.rb:42  # single test by line number

# Linting & security
rubocop                  # style check
brakeman                 # security analysis
bundle audit             # dependency vulnerability check
bundle exec importmap audit  # JS dependency check

# All CI checks
ruby config/ci.rb

# Database
rails db:migrate
rails db:seed
rails dbconsole
```

## Architecture

**TuneLoop** is a Spotify-integrated Rails app that analyzes audio features of tracks (tempo, energy, danceability, valence, etc.) and surfaces similar track recommendations.

**Rails 8.1** with **PostgreSQL** in development/test. Production uses **Solid Stack** (SQLite-backed via 4 separate databases: `primary`, `cache`, `queue`, `cable`).

**Solid Stack**:
- **Solid Queue** — background jobs; can run in-process with Puma via `SOLID_QUEUE_IN_PUMA=1`
- **Solid Cache** — cache store (production); memory cache in development
- **Solid Cable** — Action Cable backend

**Frontend**: Hotwire stack — Turbo + Stimulus via importmap (no bundler/webpack). Assets served by Propshaft.

**Deployment**: Kamal with Docker. HTTP acceleration via Thruster. Service name: `spotify_experiment`.

**Ruby version**: 3.3.5 (see `.ruby-version`).

**Style**: RuboCop with `rubocop-rails-omakase` (Basecamp's opinionated defaults) — no overrides.

## Key Models

- **User** — Spotify OAuth user with access/refresh tokens. Has many `TrackAnalysis`.
- **TrackAnalysis** — Per-user analysis record for a Spotify track. Stores audio features (`tempo`, `energy`, `danceability`, `valence`, `acousticness`, `instrumentalness`, `speechiness`, `liveness`, `loudness`, `key`, `mode`), `preview_url`, and `recommendations` (JSON). Unique on `user_id + spotify_track_id`.
- **SpotifyTracksDataset** — Pre-loaded public dataset of tracks with audio features. Powers instant similarity search via Euclidean distance (`similar_to` method). Indexed on `spotify_id` and `track_name + artist_name`.

## Services

- **SpotifyService** — Spotify API client. Handles OAuth token refresh, playlist fetching, and paginated saved-tracks retrieval. Raises `ApiError`/`RateLimitError`.
- **ReccobeatsService** — Audio analysis via multipart upload of a preview clip. Returns audio features. Falls back to `recommendations` endpoint.
- **DeezerService** / **ItunesService** — Fallback preview URL sources when Spotify preview is unavailable.

## Authentication Flow

Spotify OAuth 2.0 with CSRF state validation. `SessionsController` handles `/auth/spotify` → `/auth/spotify/callback`. Tokens stored on `User`; auto-refreshed on expiry. All routes except login require `require_login` (defined in `ApplicationController`).

## Background Jobs

**CacheUserTracksJob** — Fetches and caches a user's saved Spotify tracks (6h TTL). Uses a running-key lock (30min TTL) to prevent duplicate executions. Retries on rate limits (5 attempts, 30s delay).

## Track Analysis Flow

`TrackAnalysesController#create` → find-or-initialize `TrackAnalysis` → look up in `SpotifyTracksDataset` (instant, no API) → if not found, call ReccoBeats with preview URL (fetched from Deezer/iTunes as fallback) → store features + recommendations JSON.

## Environment Variables

Required: `SPOTIFY_CLIENT_ID`, `SPOTIFY_CLIENT_SECRET`. Use `.env` in development (dotenv-rails).

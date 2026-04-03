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

**Rails 8.1** greenfield project — no custom application code yet.

**Solid Stack** (all SQLite-backed in all environments):
- **Solid Queue** — background jobs (Active Job adapter in production); can run in-process with Puma via `SOLID_QUEUE_IN_PUMA=1`
- **Solid Cache** — cache store (production)
- **Solid Cable** — Action Cable backend

Production uses 4 separate SQLite databases: `primary`, `cache`, `queue`, `cable` (see `config/database.yml`).

**Frontend**: Hotwire stack — Turbo + Stimulus via importmap (no bundler/webpack). Assets served by Propshaft.

**Deployment**: Kamal with Docker. HTTP acceleration via Thruster. Service name: `spotify_experiment`.

**Ruby version**: 3.3.5 (see `.ruby-version`).

**Style**: RuboCop with `rubocop-rails-omakase` (Basecamp's opinionated defaults) — no overrides.

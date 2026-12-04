# dieta-gra

A mobile-first diet and training tracker built with Rails 8.1, PostgreSQL and Hotwire. It works as a PWA: one codebase serves the user app and a desktop-first back office for content creators ("Studio").

This is a personal project, developed with an AI-assisted workflow (planning, implementation and automated review rounds, with every diff reviewed by a human).

## What it does

- **Day view and meal plan.** Plan meals per day and slot, mark them as eaten, and recalculate the rest of the day to hit a calorie goal.
- **Recipes.** One ingredient set per recipe. Other calorie levels are computed on the fly instead of stored copies. Photos, tags, steps.
- **Pantry and shopping lists.** Stock with expiry batches, reservations for planned meals, and shopping lists generated from the plan minus what is already at home.
- **Food log.** Every eaten portion is stored as a snapshot, so later recipe or product edits never change history.
- **Body measurements, steps, supplements and workouts.** Trends, estimates of energy burn, a workout logger with records.
- **Gamification (optional module).** XP, quests, streaks, bosses and badges. No penalties.
- **Studio.** Creators build recipes and plans, publish them, and see anonymous aggregate stats (k-anonymity, with an opt-out for followers).

## Stack

- Ruby 4.0, Rails 8.1
- PostgreSQL (UUIDv7 primary keys, `citext`, per-column CHECK constraints)
- Hotwire (Turbo, Stimulus), importmap, Tailwind CSS 4
- Active Storage with libvips for photos
- Solid Queue, Solid Cache, Solid Cable
- RSpec, RuboCop (omakase), Brakeman, bundler-audit; CI on GitHub Actions

## Design notes

- **Service objects.** Business logic lives in `app/services` (for example `Users::Register`, `MealPlans::AddEntry`, `Recipes::Scale`). Each has one public `call` and returns a result object. Models keep associations, validations and scopes. Controllers only handle params, auth and rendering.
- **Database as the last line of defence.** Constraints mirror model validations, and concurrent writes are guarded with row locks and advisory locks.
- **Idempotent rewards.** Gamification XP is stored as an append-only event log with unique keys, so undoing an action revokes exactly what it paid.
- **Small, reviewed PRs.** One migration, model and spec set per step.

## Getting started

Requirements: Ruby 4.0.x (see `.ruby-version`), PostgreSQL, libvips.

```sh
bin/setup
bin/dev
```

Then open http://localhost:3000. There is no public sign-up: accounts are created through `Users::Register` (for example from `bin/rails console`).

## Tests and checks

```sh
bundle exec rspec
bin/rubocop
bundle exec brakeman
```

## Status

Actively developed, single-user instance for now. No hosting or payments yet.

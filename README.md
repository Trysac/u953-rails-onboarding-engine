# u953-rails-onboarding-engine

Mountable Rails engine for multi-step onboarding: declarative steps, conditional branches, progress saved in the database, versioned migrations and signed links to continue later.

## Why

Product teams often build signup and onboarding wizards by hand in controllers. Users who leave halfway lose their answers or return to a step that no longer exists after a release, and conditional steps make naive progress bars jump inaccurately. `Trysac::RailsOnboardingEngine` defines flows as immutable data with validations and visibility conditions, computes progress percentages strictly over the steps that apply, persists state behind a clean store interface, and lets users safely resume via HMAC-SHA256 signed tokens. The engine serves those flows as web pages; the flow logic itself does not need Rails.

## Installation

The gem is not on RubyGems yet. Point the Gemfile at the repository:

```ruby
gem "u953-rails-onboarding-engine", git: "https://github.com/Trysac/u953-rails-onboarding-engine",
                                    require: "trysac/rails_onboarding_engine"
```

## Usage in Rails

```bash
bin/rails onboarding:install:migrations db:migrate
```

```ruby
# config/routes.rb
mount Trysac::RailsOnboardingEngine::Web => "/start"

# config/initializers/onboarding.rb
Rails.application.config.onboarding.tap do |onboarding|
  onboarding.flow = Trysac::RailsOnboardingEngine::Flow.define(:signup, version: 1) do
    step(:account) { field :email, type: :email, required: true }
    step(:plan)    { field :plan, type: :enum, in: %w[free pro], required: true }
    step(:team, if: ->(data) { data[:plan] == "pro" }) { field :seats, type: :integer, min: 2 }
  end
  onboarding.on_complete = ->(progress) { Account.create!(progress.data) }
end
```

`/start` now shows the current step, saves each answer, goes back, and gives a link to continue on another device.

| Setting | Default | What it does |
|---|---|---|
| `flow` | none, required | The flow to serve |
| `subject` | nobody signs in | `->(controller) { controller.current_user&.id }`: one progress per user, on any device |
| `on_complete` | nothing | Receives the progress once, in the transaction that finishes it: if it raises, the flow is not finished |
| `finish_path` | a "done" page | Where to go at the end |
| `parent_controller` | `"ActionController::Base"` | For example `"ApplicationController"`, to use its `current_user` |
| `layout` | a plain one | For example `"application"`; its links need `main_app.` |
| `token_ttl` | 7 days, in seconds | How long a link lasts |

Texts come from the locale: `onboarding.<flow>.<step>.title` and `onboarding.<flow>.<step>.<field>.label`. To change the
pages, copy `app/views/trysac/rails_onboarding_engine/steps` to your application. To delete the answers of a person, call
`Trysac::RailsOnboardingEngine::RecordStore.new.forget(user.id)`.

## Usage without Rails

```ruby
require "trysac/rails_onboarding_engine"

flow = Trysac::RailsOnboardingEngine::Flow.define(:signup, version: 1) do
  step(:account) { field :email, type: :email, required: true }
  step(:plan)    { field :plan, type: :enum, in: %w[free pro], required: true }
end
engine = Trysac::RailsOnboardingEngine::Engine.new(
  flow: flow, store: Trysac::RailsOnboardingEngine::MemoryStore.new, secret: ENV.fetch("ONBOARDING_SECRET")
)
progress = engine.start("user-42")
result = engine.submit(progress.id, :account, { email: "ada@example.test" })
```

## Features

- **Declarative DSL (`Flow.define`)**: Define steps, typed fields (`:string`, `:email`, `:integer`, `:boolean`, `:enum`), visibility predicates (`if: ->(data) { ... }`), and sequential version migrations (`migrate(from: 1)`).
- **Branch-Aware Progress**: Calculates `percent = floor(100 * completed_visible_steps / visible_steps)` dynamically and prunes stored answers belonging to steps that become invisible when an earlier answer changes.
- **HMAC-SHA256 Resume Tokens**: Base64url-encoded JSON claims (`f`, `p`, `v`, `e`) signed with RFC 2104 HMAC-SHA256 and verified using `OpenSSL.fixed_length_secure_compare` before parsing. Tokens never contain user answers.
- **Pluggable Storage**: Includes `RecordStore` (Active Record), `MemoryStore` (bounded with `max_entries: 10_000`) and `JsonFileStore` (atomic write-to-temp then `File.rename`).

## Limits

- One flow per application.
- Answers are stored as plain JSON. Encrypt the database or do not ask for secrets in a flow.
- Nothing deletes abandoned progresses: remove the old rows without `completed_at` when your policy says so.
- It sends no email. The link to continue is shown on the page.
- File uploads and fields that depend on JavaScript are not supported.

## Development

```bash
bundle install
ruby scripts/check.rb
```

## License

MIT

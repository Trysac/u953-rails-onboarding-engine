# frozen_string_literal: true

require "trysac/rails_onboarding_engine/web"
require "action_dispatch/testing/integration"

# A Rails application that mounts the engine. ONBOARDING_TEST_DATABASE_URL changes its database (SQLite in memory).
class HostApp < Rails::Application
  config.load_defaults 8.1
  config.root = __dir__
  config.eager_load = true
  config.hosts.clear
  config.secret_key_base = "0" * 64
  config.logger = Logger.new(LOG = StringIO.new)
  config.action_dispatch.show_exceptions = :none
  config.onboarding.subject = ->(controller) { controller.request.headers["X-User"] }
  config.onboarding.flow = Trysac::RailsOnboardingEngine::Flow.define(:signup) do
    step(:account) { field :email, type: :email, required: true }
    step(:plan) { field :plan, type: :enum, in: %w[free pro], required: true }
    step(:team, if: ->(data) { data[:plan] == "pro" }) do
      field :seats, type: :integer, min: 2, max: 50, required: true
      field :newsletter, type: :boolean
    end
  end
end

ENV["DATABASE_URL"] = ENV.fetch("ONBOARDING_TEST_DATABASE_URL", "sqlite3::memory:")
HostApp.initialize!
HostApp.routes.draw { mount Trysac::RailsOnboardingEngine::Web => "/start" }
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
ActiveRecord::MigrationContext.new(File.expand_path("../../db/migrate", __dir__)).migrate

# frozen_string_literal: true

require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require_relative "record_store"
require_relative "wizard"

module Trysac
  module RailsOnboardingEngine
    # The mountable Rails engine: it serves a {Flow} as a web wizard and keeps its progress in the database.
    # The host application configures it through `config.onboarding`.
    class Web < ::Rails::Engine
      isolate_namespace RailsOnboardingEngine
      engine_name "onboarding"

      # Settings of the host application, with the values used when it sets none.
      config.onboarding = ActiveSupport::OrderedOptions.new.merge!(
        flow: nil, subject: nil, on_complete: nil, finish_path: nil, token_ttl: Engine::DEFAULT_TOKEN_TTL,
        parent_controller: "ActionController::Base", layout: "trysac/rails_onboarding_engine/application"
      )

      # Answers and resume tokens never reach the logs.
      initializer "onboarding.filter_parameters" do |app|
        app.config.filter_parameters += [/\Aanswers\z/, /\Atoken\z/, /\Aonboarding_state\z/]
      end

      # Builds the wizard for the configured flow.
      #
      # @return [Wizard]
      # @raise [Error] with code :invalid_flow when `config.onboarding.flow` is not a {Flow}
      def self.wizard
        settings = config.onboarding
        engine = RailsOnboardingEngine::Engine.new(flow: settings.flow, store: RecordStore.new, secret: secret,
                                                   token_ttl: settings.token_ttl)
        Wizard.new(engine, on_complete: settings.on_complete)
      end

      # Derives the key that signs the resume tokens from the application's `secret_key_base`.
      #
      # @return [String] 32 bytes
      def self.secret
        ::Rails.application.key_generator.generate_key("trysac onboarding resume token", 32)
      end
      private_class_method :secret
    end
  end
end

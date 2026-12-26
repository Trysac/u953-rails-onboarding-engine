# frozen_string_literal: true

Trysac::RailsOnboardingEngine::Web.routes.draw do
  root to: "steps#show"
  post "/", to: "steps#submit", as: :submit
  post "back", to: "steps#back"
  get "resume", to: "steps#resume"
end

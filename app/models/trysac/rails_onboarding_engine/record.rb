# frozen_string_literal: true

module Trysac
  module RailsOnboardingEngine
    # Row of a progress. The answers are inside `onboarding_state`, which the logs filter.
    class Record < ActiveRecord::Base
      self.table_name = "onboarding_progresses"
    end
  end
end

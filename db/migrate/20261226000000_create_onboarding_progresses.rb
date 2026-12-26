# frozen_string_literal: true

# One row per subject and flow.
class CreateOnboardingProgresses < ActiveRecord::Migration[8.1]
  def change
    create_table :onboarding_progresses, id: :string, limit: 36 do |t|
      t.string :flow_name, null: false
      t.string :subject_id, null: false, limit: Trysac::RailsOnboardingEngine::Engine::MAX_SUBJECT_ID_LENGTH
      t.integer :version, null: false
      t.json :onboarding_state, null: false
      t.datetime :completed_at
      t.timestamps
      t.index %i[flow_name subject_id], unique: true
      t.index :subject_id
    end
  end
end

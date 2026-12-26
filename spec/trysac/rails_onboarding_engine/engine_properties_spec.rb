# frozen_string_literal: true

require "spec_helper"

RSpec.describe Trysac::RailsOnboardingEngine::Engine do
  describe "TokenCodec and Progress invariants" do
    let(:rng) { Random.new(1337) }
    let(:secret) { "a" * 32 }
    let(:clock) { Trysac::RailsOnboardingEngine::FrozenClock.new(Time.utc(2025, 6, 1, 0, 0, 0)) }
    let(:flow) do
      Trysac::RailsOnboardingEngine::Flow.define(:prop_flow) do
        step(:one) { field :val, type: :integer, min: 0, max: 1000, required: true }
        step(:two) { field :flag, type: :boolean, required: true }
      end
    end

    let(:engine) do
      described_class.new(flow: flow, store: Trysac::RailsOnboardingEngine::MemoryStore.new,
                          clock: clock, secret: secret)
    end

    def mutate_one_character(token)
      idx = rng.rand(0...token.length)
      return nil if token[idx] == "."

      token.dup.tap { |mutated| mutated[idx] = token[idx] == "x" ? "y" : "x" }
    end

    it "maintains percent in 0..100" do
      25.times { |i| expect(engine.start("subj-#{i}").percent).to be_between(0, 100) }
    end

    it "rejects any single-character token mutation" do
      25.times do |i|
        mutated = mutate_one_character(engine.resume_token(engine.start("subj-#{i}")))
        next if mutated.nil?

        expect { engine.resume(mutated) }.to raise_error(Trysac::RailsOnboardingEngine::Error)
      end
    end
  end
end

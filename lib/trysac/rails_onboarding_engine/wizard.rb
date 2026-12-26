# frozen_string_literal: true

module Trysac
  module RailsOnboardingEngine
    # What the web pages do with a flow: one progress per subject, changed by one request at a time.
    class Wizard
      # Prefix of the subjects the wizard invents for visitors who have not signed in.
      ANONYMOUS = "anonymous:"

      # Engine that runs the flow.
      # @return [Engine]
      attr_reader :engine

      # Initializes a wizard.
      #
      # @param engine [Engine] engine over a {RecordStore}
      # @param on_complete [#call, nil] called once with the finished {Progress}, inside the transaction that ends it
      def initialize(engine, on_complete: nil)
        @engine = engine
        @on_complete = on_complete
      end

      # Returns the progress of a subject, and starts it the first time.
      #
      # @param subject [#to_s, nil] subject identifier; nil starts one for an unknown visitor
      # @return [Progress]
      def open(subject)
        return @engine.start("#{ANONYMOUS}#{SecureRandom.uuid}") if subject.nil?

        find(subject) || @engine.start(subject)
      rescue ActiveRecord::RecordNotUnique
        find(subject)
      end

      # Submits the answers of a step.
      #
      # @param id [String] progress identifier
      # @param step [String, Symbol] step name
      # @param answers [Hash] answers by field
      # @return [Result]
      # @raise [Error] as {Engine#submit}
      def submit(id, step, answers)
        @engine.store.locked(id) do
          result = @engine.submit(id, step, answers)
          @on_complete&.call(result.progress) if result.progress.complete?
          result
        end
      end

      # Moves a progress to the previous step.
      #
      # @param id [String] progress identifier
      # @return [Progress]
      # @raise [Error] as {Engine#back}
      def back(id)
        @engine.store.locked(id) { @engine.back(id) }
      end

      # Tells whether a progress belongs to a visitor who has not signed in.
      #
      # @param progress [Progress] the progress
      # @return [Boolean]
      def anonymous?(progress)
        progress.subject_id.start_with?(ANONYMOUS)
      end

      private

      def find(subject)
        id = @engine.store.id_for(@engine.flow.name, subject.to_s)
        id && @engine.load(id)
      end
    end
  end
end

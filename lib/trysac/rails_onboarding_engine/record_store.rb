# frozen_string_literal: true

module Trysac
  module RailsOnboardingEngine
    # Keeps every {Progress} as a row of `onboarding_progresses`, through Active Record.
    class RecordStore
      # Loads a progress by id.
      #
      # @param id [String] progress identifier
      # @return [Progress]
      # @raise [Error] with code :not_found when there is no such row
      def fetch(id)
        progress_of(Record.find_by(id: id), id)
      end

      # Inserts or updates the row of a progress.
      #
      # @param progress [Progress] progress to save
      # @return [Progress]
      # @raise [ActiveRecord::RecordNotUnique] when the subject already has another progress in the same flow
      def save(progress)
        record = Record.find_or_initialize_by(id: progress.id)
        record.completed_at ||= Time.now.utc if progress.complete?
        record.update!(subject_id: progress.subject_id, flow_name: progress.flow_name, version: progress.version,
                       onboarding_state: progress.to_h)
        progress
      end

      # Runs a block in a transaction that holds the row of a progress, so two requests cannot change it at once.
      #
      # @param id [String] progress identifier
      # @yieldreturn [Object]
      # @return [Object] what the block returns
      # @raise [Error] with code :not_found when there is no such row
      def locked(id, &)
        Record.transaction do
          progress_of(Record.lock.find_by(id: id), id)
          # The query cache of the request may hold the row as it was before the lock.
          Record.uncached(&)
        end
      end

      # Finds the progress of a subject in a flow.
      #
      # @param flow_name [String] flow name
      # @param subject_id [String] subject identifier
      # @return [String, nil] its id
      def id_for(flow_name, subject_id)
        Record.where(flow_name: flow_name, subject_id: subject_id).pick(:id)
      end

      # Deletes every progress of a subject, answers included.
      #
      # @param subject_id [#to_s] subject identifier
      # @return [Integer] number of rows deleted
      def forget(subject_id)
        Record.where(subject_id: subject_id.to_s).delete_all
      end

      private

      def progress_of(record, id)
        raise Error.new(:not_found, "Progress not found: #{id}") if record.nil?

        Progress.from_h(record.onboarding_state)
      end
    end
  end
end

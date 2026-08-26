# frozen_string_literal: true

module SkillCore
  module Skillsets
    class DiscardService
      attr_reader :workspace, :error

      def initialize(workspace: ::Workspace.current)
        @workspace = workspace
      end

      def call
        return mutation_in_progress_failure if discard_or_publish_in_progress?

        return true if draft_skillsets.blank?

        ::BaseRedis.with_lock(discard_lock_key, lock_ttl) do
          with_transaction_retry do
            mark_published_as_latest
            destroy_drafts
          end
        end

        true
      end

      private

      def mark_published_as_latest
        published_skillsets.each { |skillset| skillset.update!(is_latest_version: true) }
      end

      def destroy_drafts
        draft_skillsets.each(&:destroy!)
      end

      def draft_skillsets
        @_draft_skillsets ||= workspace.skillsets.draft
      end

      def published_skillsets
        workspace.skillsets.published.where(is_latest_version: false)
      end

      def with_transaction_retry
        attempt = 0
        begin
          attempt += 1
          ActiveRecord::Base.transaction do
            yield
          end
        rescue ActiveRecord::StaleObjectError
          retry if attempt < ::SkillCore::Skillsets::Constants::MAX_RETRIES
          raise
        end
      end

      def discard_lock_key
        SkillCore::Skillsets::OperationTracker.discard_key(workspace)
      end

      def lock_ttl
        SkillCore::Skillsets::Constants::MIGRATION_LOCK_TTL
      end

      def mutation_in_progress_failure
        @error = :discard_or_publish_in_progress
        false
      end

      def discard_or_publish_in_progress?
        SkillCore::Skillsets::OperationTracker.mutation_in_progress?(workspace)
      end
    end
  end
end

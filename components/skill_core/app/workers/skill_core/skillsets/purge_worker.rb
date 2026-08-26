# frozen_string_literal: true

module SkillCore
  module Skillsets
    class PurgeWorker < BaseWorker
      sidekiq_options queue: :skillset_data_cleanup, retry: 3

      def perform(args)
        ::SkillCore::Skillsets::PurgeService.new(
          workspace_id: args[:workspace_id],
          skillset_ids: args[:skillset_ids]
        ).call
      rescue => e
        log_error(e, args)
        raise e
      end

      private

      def log_error(err, args)
        TaggedLogWriter.error(
          tag: 'SKILLSET-PURGE',
          msg: "Error while hard deleting skillsets for workspace: #{args[:workspace_id]}, account: #{Account.current.id}: # Message: #{err.message} - Backtrace: #{err.backtrace.join("\n")}"
        )
      end
    end
  end
end

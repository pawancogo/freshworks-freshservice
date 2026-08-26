# frozen_string_literal: true
module Ocs
  module Worker
    class WorkspaceDeleter < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 1

      def self.enqueue(workspace_id)
        return unless Account.current.oncall_scheduling_enabled?
        SidekiqWorker.enqueue(self, product_workspace_id: workspace_id)
      end

      def perform(args)
        Oncall::Api::Workspace.delete(args.tap { |hsh| hsh[:account_id] = Account.current.id })
      end
    end
  end
end

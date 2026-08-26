# frozen_string_literal: true
module Ocs
  module Worker
    class UpdateWorkspace < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 1

      def perform(args)
        args.delete(:current_user_id)
        operation = args.delete(:operation_type)
        safe_send(operation, args)
      end

      def self.enqueue(workspace_id:, name: nil, status: nil, operation_type: 'update')
        return unless Account.current.oncall_scheduling_enabled?
        SidekiqWorker.enqueue(self, { product_workspace_id: workspace_id, status: status, name: name, operation_type: operation_type })
      end

      private

      def update(args)
        Oncall::Api::Workspace.update(args.tap { |hsh| hsh[:account_id] = Account.current.id })
      end
    end
  end
end

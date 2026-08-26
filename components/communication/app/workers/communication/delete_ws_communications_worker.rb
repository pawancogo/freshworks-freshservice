# frozen_string_literal: true

module Communication
  class DeleteWsCommunicationsWorker < BaseWorker
    sidekiq_options queue: :communication_delete, retry: 3

    def self.enqueue(args)
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      workspace_id = args[:workspace_id]

      prefix = Constants.workspace_path(account_id: Account.current.id, workspace_id: args[:workspace_id])

      Account.current.communications.where(workspace_id: workspace_id).find_each(batch_size: 300) do |communication|
        # callbacks to destroy associations like attachments, channels etc
        communication.destroy
      end

      CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_CONFIG[:communications_bucket])
    end
  end
end

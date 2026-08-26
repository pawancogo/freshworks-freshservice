# frozen_string_literal: true

module Communication
  class DeleteCommunicationsWorker < BaseWorker
    sidekiq_options queue: :communication_delete, retry: 3

    def perform(args)
      workspace_id = args[:workspace_id]
      comm_object_id = args[:object_id]
      comm_object_type = args[:object_type]

      prefix = Constants.object_communication_paths(object_display_id: comm_object_id,
        object_type: comm_object_type, workspace_id: args[:workspace_id], account_id: Account.current.id)
      Account.current.communications.public_send(comm_object_type).where(object_id: comm_object_id, workspace_id: workspace_id)
        .find_each(batch_size: 300) do |communication|
        # callbacks to destroy associations like attachments, channels etc
        communication.destroy
      end

      CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_CONFIG[:communications_bucket])
    end
  end
end

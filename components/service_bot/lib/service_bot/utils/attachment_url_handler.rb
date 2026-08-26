# frozen_string_literal: true

module ServiceBot
  module Utils
    class AttachmentUrlHandler
      def initialize(params:)
        @channel_type = params[:channel_type]
        @channel_unique_id = params[:channel_unique_id]
        @attachment = params[:attachment]
      end

      def active_url
        ServiceBot::Actions::RealmFiles.new(
          realm_file_id: @attachment["id"],
          channel_type: @channel_type,
          realm_workspace_id: @channel_unique_id
        ).active_attachment_url
      end
    end
  end
end

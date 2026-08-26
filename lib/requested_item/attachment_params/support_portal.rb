# frozen_string_literal: true
module RequestedItem
  module AttachmentParams
    class SupportPortal
      def initialize(params)
        @params = params.to_h
      end

      def attachments
        @_attachments ||= (@params[:attachments] || {}).each_with_object({}) { |(item_id, attachment_values), output| output[item_id.to_i] = attachment_values.split(',').map(&:to_i) }
      end

      def cloud_attachments
        @_cloud_attachments ||= (@params[:cloud_attachments] || {}).each_with_object({}) { |(item_id, cloud_files), output| output[item_id.to_i] = cloud_files }
      end
    end
  end
end

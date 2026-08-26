# frozen_string_literal: true
module RequestedItem
  module AttachmentParams
    class AgentPortal
      def initialize(params)
        @params = params
      end

      def attachments
        @_attachments ||= begin
          @_attachments = {}
          @_attachments[@params[:item_id].to_i] = @params[:attachments]
          @params[:child_items].each { |child_item_params| @_attachments[child_item_params[:service_item_id].to_i] = child_item_params[:attachments] }
          @_attachments
        end
      end

      def cloud_attachments
        @_cloud_attachments ||= begin
          @_cloud_attachments = {}
          @_cloud_attachments[@params[:item_id].to_i] = @params[:cloud_attachments]
          @params[:child_items].each { |child_item_params| @_cloud_attachments[child_item_params[:service_item_id].to_i] = child_item_params[:cloud_attachments] }
          @_cloud_attachments
        end
      end
    end
  end
end

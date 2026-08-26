# frozen_string_literal: true

module ServiceBot
  module Services
    module Concerns
      module AutoTicketAttachmentHandler
        extend ActiveSupport::Concern

        private

        def associate_attachments_to_model(model)
          return if processed_attachments.blank?
          attachment_ids = ServiceBot::AttachmentAssociator.limited_attachment_ids(saved_attachments.values)
          ServiceBot::AttachmentAssociator.associate(attachment_ids, model: model)
        rescue => e
          Rails.logger.error("Failed to associate attachments: #{e.message}, account: #{Account.current.id}")
        end

        def processed_attachments
          @params.dig(:responses, 0, :intent_meta, :attachment_processing_summary, :processed_attachments) || []
        end

        def saved_attachments
          return {} if processed_attachments.blank?
          @_saved_attachments ||= ServiceBot::Utils::AttachmentRepository.new(params: attachment_context).saved_attachments
        end

        def attachment_context
          {
            channel_type: @params.dig(:channel_context, :channel_type),
            channel_unique_id: @params.dig(:channel_context, :channel_unique_id),
            attachments: processed_attachments
          }
        end
      end
    end
  end
end

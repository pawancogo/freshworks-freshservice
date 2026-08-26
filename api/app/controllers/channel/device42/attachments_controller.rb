# frozen_string_literal: true

module Channel
  module Device42
    class AttachmentsController < ::AttachmentsController
      include CommonConcern
      include CloudFilesHelper

      before_action :build_object, only: [:create]
      skip_before_action :load_object, only: [:associate]
      before_action :load_draft_object, :validate_associate_params, only: [:associate]
      skip_before_action :check_draft_type, only: [:destroy]

      def build_object
        @item = scoper.standalone.build(attachment_params)
        @item.skip_virus_detection = false
      end

      def associate
        begin
          associate_channel_attachment(@item, params[:attachable_type], params[:attachable_id].to_i)
          head :no_content
        rescue StandardError => e
          Rails.logger.error "Attachment association error for Account: #{current_account.id}, Error: #{e.message}\n#{e.backtrace.join("\n")}"
          render_request_error(:internal_server_error, 500)
        end
      end

      private

      def load_draft_object
        @item = current_account.attachments.standalone.find_by(id: params[:id].to_i)
        render_request_error(:attachment_not_found, 404) if @item.blank?
      end

      def validate_associate_params
        @validator = Channel::Device42::AttachmentsValidation.new(params)
        render_custom_errors(@validator) unless @validator.valid?
      end
    end
  end
end

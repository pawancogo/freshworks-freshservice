# frozen_string_literal: true

module DocumentGenerator
  module Services
    class DocumentStatusUpdate < ApplicationService
      attr_accessor :document, :status, :file_url, :error_code, :signature_id

      def initialize(document:, status:, meta: {})
        self.document = document
        self.status = status
        self.file_url = meta[:completed_file_url]
        self.error_code = meta[:error_code]
        self.signature_id = meta[:signature_id]
      end

      def call
        case status.to_sym
        when :completed
          fulfill_document
          return Result.success
        when :signature_initiation_failed
          update_error_code
        when :signature_awaiting
          document.signature_request_id = signature_id
        end

        document.status = status
        document.save!
        Result.success
      rescue StandardError => e
        Result::ErrorHandler.call(e, silent: true)
      end

      def update_error_code
        return if error_code.blank?

        document.add_signature_meta(error_code:)
      end

      def fulfill_document
        document.draft_attachments.destroy_all
        User.reset_current # Reset current user before attachment creation so the system user is used to publish RTS, since publishing RTS failed with the current user as Account manager
        create_draft_attachment_from_url(document)
        document.update(signed_at: Time.current)
        DocumentGenerator::PublishUtils.publish_document(document)
      end

      def create_draft_attachment_from_url(document)
        attachment = DocumentGenerator::AttachmentUtils.build_attachment_from_s3_object(file_url, filename: document.generated_file_name)
        attachment.skip_file_type_validation = true
        attachment.attachable = document
        attachment.save!
      end
    end
  end
end

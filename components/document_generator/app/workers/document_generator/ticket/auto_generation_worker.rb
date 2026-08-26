# frozen_string_literal: true

module DocumentGenerator
  module Ticket
    class AutoGenerationWorker < BaseWorker
      include DocumentGenerator::Ticket::CommonMethods

      sidekiq_options queue: :document_generator, retry: 5, backoff: ->(count) { count * 30 * rand(1..5) }

      attr_accessor :requested_item, :service_request, :attachment, :resolved_props

      def perform(args = {})
        requested_item_id = args[:requested_item_id]
        Rails.logger.tagged("AUTO-DOCUMENT-GENERATION:#{Account.current.id}:#{requested_item_id}") do
          begin
            set_current_user(args)
            document_generation_key = Redis::RedisKeys::DOCUMENT_GENERATION % { account_id: @account_id, requested_item_id: requested_item_id }
            BaseRedis.with_lock(document_generation_key, 10.minutes) do
              @requested_item = Account.current.requested_catalog_items.find_by(id: args[:requested_item_id])
              raise Result::Error.new(code: :requested_item_not_found) if @requested_item.blank?
              @service_request = @requested_item.service_request
              handle_document_generation
            end
          rescue BaseRedis::LockAcquiredError
            Rails.logger.error('DOCUMENT-GENERATION-FAILED - Another Auto Generation is in progress')
            raise BaseRedis::LockAcquiredError.new('Another Auto Generation is in progress')
          rescue => e
            begin
              Result::ErrorHandler.call(
                e,
                context: 'DOCUMENT-GENERATION-FAILED ' \
                  "account_id:#{Account.current.id} " \
                  "requested_item_id:#{@requested_item&.id} " \
                  "ticket_id:#{@service_request&.display_id}"
              )
            rescue => inner_e
              raise Sidekiq::JobRetry::Skip, inner_e.message
            end
          end
        end
      end

      private

      # Document auto-send methods

      def handle_document_generation
        @resolved_props = Account.current&.esm_doc_list_view? ?
          document_template_properties(requested_item, service_request, template_key: 'field_name') :
          document_template_properties(requested_item, service_request)

        validation_result = validate_document_generation
        return unless validation_result.success?

        generate_document
        return if attachment.blank?
        # :nocov:
        create_document_reply(requested_item)
        # :nocov:
        update_requested_item
      end

      def validate_document_generation
        result = DocumentGenerator::GenerationValidator.validate(requested_item, resolved_props: resolved_props, skip_auto_gen_check: true)
        return Result.success if result.success?

        service_request.add_to_model_changes(generate_document: result.errors.first.code)
        service_request.save!
        log_validation_error(result.errors.first.code)
        result
      end

      def generate_document
        doc_preview_file = Account.current&.esm_doc_list_view? ?
          document_resolve_placeholder(requested_item, resolved_props[:doc_template_props], nil, template_key: 'field_name') :
          document_resolve_placeholder(requested_item, resolved_props[:doc_template_props])

        if doc_preview_file.preview_response.present?
          doc_response = doc_preview_file.preview_response
          # :nocov:
          args = { attachment_id: doc_response['id'], generator_type: 'pdf', parent_entity: requested_item }
          # :nocov:
          doc_preview_file = DocumentGenerator::GeneratePdf.new(args)
          doc_preview_file.generate_pdf
          @attachment = doc_preview_file.draft_attachment
        else
          Rails.logger.tagged('DOCUMENT-GENERATION-PLACEHOLDER-FAILED') { Rails.logger.error("account_id:#{Account.current.id} requested_item_id:#{requested_item.id} ticket_id:#{service_request.display_id}: Resolving placeholders did not occur") }
        end
      end

      def log_validation_error(error_message)
        Rails.logger.info(
          "DOCUMENT-GENERATION-VALIDATION-FAILED account_id:#{Account.current.id} requested_item_id:#{requested_item.id} " \
          "ticket_id:#{service_request.display_id}: Document generation validation failed: #{error_message}"
        )
      end

      def email_attrs
        {
          from_email: service_request.friendly_reply_email,
          to_emails: service_request.requester.email,
          cc_emails: service_request.cc_email_hash && service_request.cc_email_hash[:cc_emails],
          bcc_emails: service_request.workspace.bcc_email&.split(/[,\s]+/) || []
        }
      end
    end
  end
end

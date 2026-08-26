# frozen_string_literal: true

module ESignature
  class SignatureRequester < BaseWorker
    include ESignature::Utils
    sidekiq_options queue: :document_generator, retry: 1
    attr_reader :esign_req_args, :esign_code

    def perform(args = {})
      @esign_req_args = args[:esign_args].deep_symbolize_keys
      @esign_code = args[:esign_code]
      @requested_item = Account.current.requested_catalog_items.find(@esign_req_args[:requested_item_id])
      @attachment = Account.current.attachments.find_by(id: @esign_req_args[:attachment_id])

      begin
        set_current_user(args)
        generate_pdf if @attachment.content_content_type != 'application/pdf'
        handle_signature_request
      rescue => e
        signature_request_failed
        Rails.logger.tagged('SIGNATURE-REQUESTER') { Rails.logger.error("account_id:#{Account.current.id} requested_item_id:#{@requested_item.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
      end
    end

    private

    def generate_pdf
      args = { attachment_id: esign_req_args[:attachment_id], generator_type: 'pdf', parent_entity: @requested_item }
      doc_preview_file = DocumentGenerator::GeneratePdf.new(args)
      doc_preview_file.generate_pdf
      @esign_req_args[:attachment_id] = doc_preview_file.draft_attachment.id
    end
  end
end

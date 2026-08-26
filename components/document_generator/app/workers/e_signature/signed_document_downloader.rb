# frozen_string_literal: true
=begin
  This class is responsible for downloading signed document from esign provider
  and creating the note in conversion page.
=end
module ESignature
  class SignedDocumentDownloader < BaseWorker
    include DocumentGenerator::Ticket::CommonMethods
    sidekiq_options queue: :document_generator
    attr_reader :service_request, :requested_item, :attachment, :requester_note_body

=begin
  @param [Hash] :args
  @option [Integer] :requested_item_id
  @option [Integer] :sign_request_id
  @option [Integer] :attachment_id
  @option [Hash] :requester_note_meta
  This will perform below actions:
    downloading signed document
    note creation
    update requested_item stage to fullfilled
    destroying the signatures from esign_provder item is fulfilled
=end
    def perform(args = {})
      begin
        @requested_item = Account.current.requested_catalog_items.find(args[:requested_item_id])
        raise Result::Error.new(code: :requested_item_not_found) if requested_item.blank?
        @service_request = requested_item.service_request
        @requested_document = @requested_item.requested_documents.find_by(id: args[:requested_document_id]) if args[:requested_document_id].present?
        @requested_document ||= Helpdesk::Attachment.find_by(id: args[:attachment_id]).attachable # TODO: cleanup after 2 months.
        @requested_document ||= @requested_item.requested_documents.active.last
        @requester_note_meta = args[:requester_note_meta].present? ? args[:requester_note_meta].deep_symbolize_keys! : (@requested_document.signature_meta.try(:deep_symbolize_keys) || {})
        @requester_note_body = @requester_note_meta[:body]
        download_document(args[:sign_request_id], args[:attachment_id])
        create_document_reply(@requested_item)
        update_requested_item
        SidekiqWorker.enqueue(ESignature::SignatureDestroyRequester, { sign_request_ids: [args[:sign_request_id]], action: :destroy }) if requested_item.document_fulfilled?
      rescue => e
        Result::ErrorHandler.call(e, context: "SIGNATURE-REQUESTER-DOWNLOADER-FAILED account_id:#{Account.current.id} requested_item_id:#{requested_item&.id} ticket_id:#{service_request&.display_id} ")
      end
    end

    private

=begin
  @param [String] :sign_request_id
  @param [Integer] :attachment_id
  downloads the signed document
  extracts the pdf content alone from the zip
  generates the draft attachment
=end
    def download_document(sign_request_id, attachment_id)
      response = ESignature.const_get(ESignature::SignatureService.e_signature_provider).new({ meta_data: { sign_request_id: sign_request_id } }).download_file_request
      if response.success?
        zipfile = Zip::File.open_buffer(response.body)
        pdf_file_path = zipfile.first.name
        content = zipfile.read(pdf_file_path)
        doc_generator = ::DocumentGenerator::GeneratePdf.new({ attachment_id: attachment_id, generator_type: 'pdf', parent_entity: requested_item })
        file_name = @requested_document.generated_file_name
        doc_generator.create_temp_file(content, file_name)
        doc_generator.safe_send(:create_draft_attachment)
        @attachment = doc_generator.draft_attachment
        # Clean up old draft attachments (unsigned ones), keeping the newly created signed attachment
        doc_generator.send(:cleanup_old_draft_attachments, @attachment) if Account.current.esm_doc_list_view_m1? && @attachment.present?
      else
        Rails.logger.tagged('SIGNATURE-REQUESTER-DOWNLOADER-FAILED') { Rails.logger.error("Exception Raised While Downloading Signature:#{Account.current.id} #{response.body.inspect}") }
      end
    end

    def email_attrs
      {
        from_email: @requester_note_meta[:from_email],
        to_emails: service_request.requester.email,
        cc_emails: @requester_note_meta[:cc_emails],
        bcc_emails: @requester_note_meta[:bcc_emails]
      }
    end
  end
end

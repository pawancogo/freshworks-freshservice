# frozen_string_literal: true

module DocumentGenerator
  class GeneratePdf < DocumentGenerator::Base
    include DocumentGenerator::Utils

    ATTRS = %i(generator_type attachment preview_code att_s3_path file_content)
    attr_accessor(*ATTRS)

    def initialize(args)
      @attachment = Account.current.attachments.find_by(id: args[:attachment_id])
      @requested_document = attachment.attachable
      @requester_name = args[:requester_name]
      super(args)
    end

    def generate_pdf
      generator_rescue do
        start_time = Time.current
        file_name = @requested_document.generated_file_name(generator_type)
        content_type = ATTACHMENT_WHITELIST[generator_type]
        pdf_attachment = create_dummy_attachment(file_name: file_name, content_type: content_type)

        result = DocumentGenerator::Converters::DocxToPdfAttachment.call(docx_attachment: @attachment, pdf_attachment: pdf_attachment)
        if result[:success]
          cleanup_old_draft_attachments(pdf_attachment)
          @draft_attachment = pdf_attachment
          @json_response = Helpdesk::AttachmentBlueprint.render_as_json(pdf_attachment, view: :public_api)
          @json_response[:active_requested_document_id] = pdf_attachment.attachable_id
        else
          pdf_attachment.destroy
          raise DocumentGenerator::Error.new(code: :fcs_conversion_failure)
        end
        end_time = Time.current
        Rails.logger.info "Time taken to create_draft_attachment: #{end_time - start_time} seconds"

        set_preview_code
      end
    end

    def create_temp_file(content = Base64.decode64(file_content), file_name = @requested_document.generated_file_name(generator_type))
      File.open(temp_path(file_name: file_name), 'wb') do |file|
        file.write(content)
        file
      end
    end

    private

    def create_dummy_attachment(file_name:, content_type:)
      attachment = Account.current.attachments.requested_document.build(
        content_file_name: file_name,
        content_content_type: content_type,
        content_file_size: 0
      )
      # Set attachable_id if needed, as in your current logic
      if @parent_entity_id
        requested_item = Catalog::RequestedItem.find(@parent_entity_id)
        if requested_item
          existing_requested_document = requested_item.requested_documents.active.unpublished.last
          attachment.attachable_id = existing_requested_document&.id
        end
      end
      attachment.skip_virus_detection = true
      attachment.save!(validate: false)
      attachment
    end

    def cleanup_old_draft_attachments(skip_attachment = nil)
      start_time = Time.current
      unpublished_requested_document = if skip_attachment&.attachable_type == 'Catalog::RequestedDocument' && Account.current&.esm_doc_list_view_m1?
        skip_attachment.attachable
                           else
                             @parent_entity.requested_documents.active.unpublished.last
      end

      if unpublished_requested_document.present?
        unpublished_requested_document.draft_attachments.each do |attachment|
          attachment.destroy unless attachment.id == skip_attachment&.id
        end
      end
      end_time = Time.current
      Rails.logger.info "Time taken to delete old attachments: #{end_time - start_time} seconds"
    end

    def att_s3_path
      @att_s3_path ||= Helpdesk::Attachment.s3_path(attachment.id, attachment.content_file_name)
    end
  end
end

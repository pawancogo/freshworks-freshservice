# frozen_string_literal: true

module DocumentGenerator
  class PdfGenerator < BaseWorker
    include DocumentGenerator::TemplateUtils
    include DocumentGenerator::AttachmentUtils
    include DocumentGenerator::Utils

    sidekiq_options queue: :document_generator

    attr_accessor :attachment, :generator_type

    def perform(args = {})
      @attachment = Account.current.itil_attachments.find_by(id: args[:attachment_id])
      @generator_type = 'pdf'
      set_workspace(args[:workspace_id])
      filename = File.basename(attachment.content_file_name, '.*') + '.pdf'
      pdf_attachment = DocumentGenerator::AttachmentUtils.create_dummy_itil_attachment(filename:, content_type: ATTACHMENT_WHITELIST['pdf'])
      result = DocumentGenerator::Converters::DocxToPdfAttachment.call(docx_attachment: attachment, pdf_attachment: pdf_attachment)

      unless result[:success]
        pdf_attachment.destroy
        storage = upload_temp_storage(args[:attachment_id])
        storage.store(:error, true)
        error_code = result[:error_code] || result.dig(:error, :error_code)
        storage.store(:error_code, error_code) if error_code.present?
        raise Result::Error.new(code: :fcs_conversion_failure)
      end

      upload_temp_storage(args[:attachment_id]).store(:pdf_attachment_id, pdf_attachment.id)
      link_to_template(args[:template_id], pdf_attachment) if args[:template_id].present?
    rescue StandardError => e
      upload_temp_storage(args[:attachment_id]).store(:error, true)
      Result::ErrorHandler.call(e)
    end

    private

    def set_workspace(workspace_id)
      Account.current.workspaces.find_by(display_id: workspace_id).make_current
    end

    def link_to_template(template_id, pdf_attachment)
      template = Workspace.current.document_templates.find(template_id)
      template.pdf_attachment = pdf_attachment
      template.save!
    end

    def preview_code
      ''
    end

    def att_s3_path
      attachment.content.path
    end
  end
end

# frozen_string_literal: true

module DocumentGenerator
  class Base
    def initialize(args)
      @generator_type = args[:generator_type]
      @preview_code = args[:preview_code]
      @parent_entity = args[:parent_entity]
      @parent_entity_id = args[:parent_entity]&.id
    end

    def preview_response
      @json_response
    end

    def draft_attachment
      @draft_attachment
    end

    private

    def generator_rescue
      begin
        yield
      rescue => e
        if preview_code.present?
          payload = { status: ::DocumentGenerator::Constants::FAILED }
          payload[:error_code] = e.code.to_s if e.is_a?(Result::Error) && e.code.present?
          BaseRedis.set_key_and_expiry(preview_code, payload.to_json)
        end
        raise e if e.is_a?(Result::Error) && e.code == :previous_signature_cancellation_failed
        Result::ErrorHandler.call(
          e,
          context: "PDF_CONVERSION_FAILED Exception raised while generating #{generator_type.capitalize}"
        )
      end
    end

    def temp_path(file_name: attachment.content_file_name)
      @temp_path ||= "#{generate_folder_path}/#{file_name}"
    end

    def generate_folder_path
      output_dir = "#{Rails.root}/tmp/document_template/#{Account.current.id}/#{@parent_entity_id}/#{attachment.id}/#{generator_type}"
      FileUtils.mkdir_p(output_dir)
      output_dir
    end

    def set_preview_code
      BaseRedis.set_key_and_expiry(preview_code, preview_response.to_json) if preview_code.present?
    end

    def content_mime_type
      ATTACHMENT_WHITELIST[generator_type]
    end

    def create_draft_attachment(tempfile: nil, file_content: nil)
      if tempfile.present?
        @draft_attachment = Account.current.attachments.requested_document.build(file_attrs_from_tempfile(tempfile))
      elsif file_content.present?
        @draft_attachment = Account.current.attachments.requested_document.build(file_attrs_from_file_content(file_content))
      else
        @draft_attachment = Account.current.attachments.requested_document.build(read_file_as_data_url)
      end
      if @parent_entity_id
        requested_item = Catalog::RequestedItem.find(@parent_entity_id)
        if requested_item
          existing_requested_document = requested_item.requested_documents.active.unpublished.last
          @draft_attachment.attachable_id = existing_requested_document&.id
        end
      end
      @draft_attachment.skip_virus_detection = true
      @draft_attachment.skip_file_type_validation = true
      @json_response = Helpdesk::AttachmentBlueprint.render_as_json(@draft_attachment, view: :public_api) if @draft_attachment.save!
      @json_response[:active_requested_document_id] = existing_requested_document&.id
    end

    def file_attrs_from_file_content(file_content)
      decoded_data = Base64.decode64(file_content)
      file_attributes = {
        content: "data:#{content_mime_type};base64,#{file_content}",
        content_updated_at: Time.now.iso8601,
        content_file_name: @requested_document.generated_file_name(generator_type),
        content_file_size: decoded_data.bytesize,
        content_content_type: content_mime_type
      }
      file_attributes
    end

    def file_attrs_from_tempfile(tempfile)
      tempfile.rewind
      file_name = File.basename(tempfile.path)
      file_contents = Base64.strict_encode64(tempfile.read)
      file_attributes = {
        content: "data:#{content_mime_type};base64,#{file_contents}",
        content_updated_at: File.mtime(tempfile.path).iso8601,
        content_file_name: file_name.gsub("#{File.extname(file_name)}", ".#{generator_type}"),
        content_file_size: tempfile.size,
        content_content_type: content_mime_type
      }
      file_attributes
    end

    def read_file_as_data_url
      begin
        file_path = temp_path
        file_name = File.basename(file_path)
        file_contents = Base64.strict_encode64(File.read(file_path))
        file_attributes = {
          content: "data:#{content_mime_type};base64,#{file_contents}",
          content_updated_at: File.mtime(file_path).iso8601,
          content_file_name: file_name.gsub("#{File.extname(file_name)}", ".#{generator_type}"),
          content_file_size: File.size(file_path),
          content_content_type: content_mime_type
        }
        return file_attributes
      ensure
        FileUtils.rm_rf(file_path)
      end
    end
  end
end

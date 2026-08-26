# frozen_string_literal: true

module DocumentGenerator
  module AttachmentUtils
    module_function

    def build_attachment_from_s3_object(s3_key, bucket: S3_CONFIG[:temp_bucket], filename: File.basename(s3_key))
      file_object = CloudAdapter::Storage.get_object(s3_key, bucket)
      build_attachment_from_io_object(file_object.get.body, filename:)
    end

    def build_attachment_from_io_object(io_object, filename: nil)
      io_adapter = Paperclip.io_adapters.for(io_object)
      io_adapter.original_filename = filename
      attachment = Helpdesk::Attachment.new
      attachment.content = io_adapter
      attachment.skip_virus_detection = true
      attachment
    end

    def create_dummy_itil_attachment(filename:, content_type:)
      attachment = Account.current.itil_attachments.build(
        content_file_name: filename,
        content_content_type: content_type,
        content_file_size: 0,
        attachable_type: Helpdesk::Attachment::STANDALONE_ATTACHMENT_TYPE
      )

      attachment.skip_virus_detection = true
      attachment.save!(validate: false)
      attachment
    end
  end
end

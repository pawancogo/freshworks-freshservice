# frozen_string_literal: true

module DocumentGenerator
  module Converters
    # Service to convert a DOCX attachment into a PDF attachment (same attachment class lineage).
    # Chooses multipart strategy in development with public FCS endpoint, otherwise presigned.
    # Returns the raw FileConverter::Service result (augmented with :attachment_id on success).
    class DocxToPdfAttachment
      class << self
        include FileConverter::Constants
        def call(docx_attachment:, pdf_attachment:)
          raise ArgumentError, 'docx_attachment required' unless docx_attachment
          raise ArgumentError, 'pdf_attachment required' unless pdf_attachment
          if multipart_strategy?
            multipart_convert_and_attach(docx_attachment, pdf_attachment)
          else
            presigned_convert_and_update(docx_attachment, pdf_attachment)
          end
        end

        private

        def multipart_strategy?
          Rails.env.development? && FCS_CONFIG[:endpoint]&.include?('fcs-public.freshcmdb.com')
        end

        def multipart_convert_and_attach(docx_attachment, pdf_attachment)
          result = nil
          docx_tempfile(docx_attachment) do |tmp|
            result = FileConverter::Service.new(
              action: :convert,
              from_format: 'docx',
              to_format: 'pdf',
              file_path: tmp.path
            ).call
          end
          return { success: false, error: 'Conversion failed', error_code: result&.dig(:error, :error_code) } unless result&.dig(:success)

          pdf_bytes = result[:data]
          raise 'File Converter did not return PDF bytes' if pdf_bytes.blank?

          attach_pdf_bytes(pdf_attachment, pdf_bytes.force_encoding('BINARY'))
          { success: true }
        end

        def presigned_convert_and_update(docx_attachment, pdf_attachment)
          result = FileConverter::Service.new(
            action: :convert,
            from_format: 'docx',
            to_format: 'pdf',
            file_url: docx_attachment.expiring_url,
            presigned_upload_url: pdf_attachment.presigned_upload_url(expires_in: 600),
            output_file_name: pdf_attachment.content_file_name
          ).call
          return { success: false, error: 'Conversion failed', error_code: result&.dig(:error, :error_code) } unless result&.dig(:success)

          size = result.dig(:data, :file_size)
          raise 'File Converter did not return file size' if size.blank?
          pdf_attachment.update(content_file_size: size)
          { success: true }
        end

        def docx_tempfile(docx_attachment)
          raise ArgumentError, 'block required' unless block_given?
          Tempfile.create([File.basename(docx_attachment.content_file_name, '.*'), '.docx']) do |tf|
            tf.binmode
            CloudAdapter::Storage.download_object_to_disk(docx_attachment.content.path, S3_CONFIG[:bucket], tf.path)
            tf.flush
            yield tf
          end
        end

        def attach_pdf_bytes(pdf_attachment, pdf_bytes)
          io = StringIO.new(pdf_bytes)
          io.class.class_eval { attr_accessor :original_filename, :content_type }
          io.original_filename = pdf_attachment.content_file_name
          io.content_type = pdf_attachment.content_content_type
          adapter = Paperclip.io_adapters.for(io)
          pdf_attachment.content = adapter
          pdf_attachment.content_file_size = pdf_bytes.bytesize
          pdf_attachment.save!(validate: false)
        end
      end
    end
  end
end

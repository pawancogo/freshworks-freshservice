# frozen_string_literal: true

require 'zip_kit'

module DocumentGenerator
  module Services
    class BulkDownloadService < ApplicationService
      TEMP_DIR_PREFIX = 'document_bulk_download'

      attr_reader :document_ids, :job_id

      def initialize(document_ids:, job_id:)
        @document_ids = document_ids
        @job_id = job_id
      end

      def call
        Rails.logger.info("[DocumentBulkDownloadService] started: document_ids=#{document_ids}")
        documents = Account.current.catalog_requested_documents.permissible.includes(:direct_attachment).where(id: document_ids)
        Dir.mktmpdir(TEMP_DIR_PREFIX, Rails.root.join('tmp')) do |temp_dir|
          zip_file_path = create_zip_file(documents, temp_dir)
          s3_path = upload_to_s3(zip_file_path)
          presigned_url = CloudAdapter::Storage.url_for(s3_path, S3_CONFIG[:bucket], expires_in: 7.days.to_i, secure: true)
          send_success_email(presigned_url, documents.size)
          Rails.logger.info("[DocumentBulkDownloadService] completed: documents=#{documents.size} zip_size=#{File.size(zip_file_path)} bytes")
        end
        Result.success
      rescue StandardError => e
        handle_error(e)
      end

      private

      def create_zip_file(documents, temp_dir)
        zip_file_path = File.join(temp_dir, 'archive.zip')
        File.open(zip_file_path, 'wb') do |file|
          ZipKit::Streamer.open(file) do |zip|
            documents.each { |doc| add_document_to_zip(zip, doc) }
          end
        end
        zip_file_path
      end

      def add_document_to_zip(zip, document)
        attachment = document.direct_attachment
        return if attachment.nil? || attachment.content.nil?

        filename = unique_filename(attachment)
        s3_object = CloudAdapter::Storage.get_object(attachment.content.path, S3_CONFIG[:bucket])

        zip.write_deflated_file(filename) do |sink|
          s3_object.get { |chunk| sink << chunk }
        end
      rescue StandardError => e
        Rails.logger.warn("[DocumentBulkDownloadService] Failed to add document_id=#{document.id}: #{e.message}")
        raise e
      end

      def upload_to_s3(zip_file_path)
        s3_path = "data/helpdesk/document_bulk_downloads/#{Rails.env}/#{Account.current.id}/#{job_id}/Documents-#{Time.zone.now.strftime('%B-%d-%Y-%H:%M')}.zip"
        s3_object = CloudAdapter::Storage.get_object(s3_path, S3_CONFIG[:bucket])
        s3_object.upload_file(zip_file_path, multipart_threshold: 5 * 1024 * 1024)
        s3_path
      end

      def unique_filename(attachment)
        filename = attachment.content.path
        ext = File.extname(filename)
        base = File.basename(filename, ext)

        sanitize_filename("#{base[0...230]}_#{attachment.id}#{ext}")
      end

      def sanitize_filename(filename)
        filename.gsub(%r{[/\\?*:<>|"]}, '_')
      end

      def send_success_email(presigned_url, document_count)
        DataExportMailer.document_bulk_download_success(
          user: User.current,
          domain: Account.current.host,
          url: presigned_url,
          document_count: document_count
        ).deliver_custom
      end

      def send_failure_email(error_message)
        DataExportMailer.document_bulk_download_failure(
          user: User.current,
          domain: Account.current.host
        ).deliver_custom
        Rails.logger.warn("[DocumentBulkDownloadService] Failed: #{error_message}")
        Result.failure(error_message)
      end

      def handle_error(error)
        send_failure_email(error.message)
        Result::ErrorHandler.call(error)
      end
    end
  end
end

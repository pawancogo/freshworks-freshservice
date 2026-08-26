# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class AttachmentManager
        include ZoomConstants

        def initialize(meeting_id, logger_context = {})
          @meeting_id = meeting_id
          @logger_context = logger_context
        end

        def create_attachment_from_url(download_url, artifact_id)
          filename = generate_transcript_filename(artifact_id)
          file_downloader = Communication::Channels::Zoom::FileDownloader.new(logger_context)
          file_content = file_downloader.download(download_url)
          return nil unless file_content

          return nil unless validate_file_size(file_content.bytesize, artifact_id)

          attachment = create_attachment_record(filename, file_content.bytesize)
          return nil unless upload_file_to_s3(attachment, file_content, artifact_id)
          attachment
        rescue => e
          log_error('Error creating attachment from URL', artifact_id: artifact_id, error: e.message)
          attachment&.destroy
          nil
        end

        private

        attr_reader :meeting_id, :logger_context

        def generate_transcript_filename(artifact_id)
          # Generate filename with meeting_id and timestamp
          # Sanitize filename components to remove invalid characters
          safe_meeting_id = meeting_id.to_s.gsub(/[^a-zA-Z0-9\-_]/, '_')
          safe_artifact_id = artifact_id.to_s.gsub(/[^a-zA-Z0-9\-_]/, '_')
          "zoom_transcript_#{Account.current.id}_#{safe_meeting_id}_#{safe_artifact_id}.vtt"
        end

        def validate_file_size(file_size, artifact_id)
          if file_size > MAX_ZOOM_TRANSCRIPT_FILE_SIZE
            log_info("Transcript file too large (#{file_size} bytes > #{MAX_ZOOM_TRANSCRIPT_FILE_SIZE} bytes), skipping", artifact_id: artifact_id)
            return false
          end
          true
        end

        def create_attachment_record(filename, file_size)
          Account.current.attachments.create!(
            content_file_name: filename,
            content_content_type: TRANSCRIPT_CONTENT_TYPE,
            content_file_size: file_size,
            attachable_type: ATTACHABLE_TYPE_ACCOUNT,
            attachable_id: Account.current.id
          )
        end

        def upload_file_to_s3(attachment, file_content, artifact_id)
          # Upload file content to attachment S3 using codebase pattern
          s3_path = Helpdesk::Attachment.s3_path(attachment.id, attachment.content_file_name)
          bucket_name = S3_CONFIG[:bucket]

          CloudAdapter::Storage.store(s3_path, file_content, bucket_name, {
            acl: 'private',
            content_type: attachment.content_content_type
          })
          true
        rescue => upload_error
          log_error('S3 upload failed', artifact_id: artifact_id, error: upload_error.message, backtrace: upload_error.backtrace.first(3).join(' | '))
          attachment.destroy
          false
        end

        def log_info(message, artifact_id: nil)
          context_string = build_context_string(artifact_id: artifact_id)
          Rails.logger.info("[AttachmentManager] #{message}#{context_string}")
        end

        def log_error(message, artifact_id: nil, error: nil, backtrace: nil)
          context_string = build_context_string(artifact_id: artifact_id)
          full_message = [message, error].compact.join(', error: ')
          full_message += ", backtrace: #{backtrace}" if backtrace
          Rails.logger.error("[AttachmentManager] #{full_message}#{context_string}")
        end

        def build_context_string(artifact_id: nil)
          parts = []
          parts << "account_id: #{Account.current&.id}" if Account.current&.id
          parts << "ticket_id: #{logger_context[:ticket_id]}" if logger_context[:ticket_id]
          parts << "meeting_id: #{meeting_id}" if meeting_id
          parts << "communication_id: #{logger_context[:communication_id]}" if logger_context[:communication_id]
          parts << "artifact_id: #{artifact_id}" if artifact_id

          parts.any? ? " - #{parts.join(', ')}" : ''
        end
      end
    end
  end
end

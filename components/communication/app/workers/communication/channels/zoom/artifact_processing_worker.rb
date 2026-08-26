# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class ArtifactProcessingWorker < BaseWorker
        include ZoomConstants

        sidekiq_options queue: ARTIFACT_PROCESSING_QUEUE, retry: ARTIFACT_PROCESSING_RETRY_COUNT

        def self.enqueue(args = {})
          SidekiqWorker.enqueue(self, args)
        end

        def perform(args)
          start_time = Time.current
          Rails.logger.info("[ArtifactProcessingWorker] Processing artifacts: #{args.inspect}")

          initialize_job_context(args)

          processing_results = process_recording_files(args[:recording_files])
          finalize_job(processing_results, start_time)
        rescue => e
          handle_job_error(e, start_time, args)
        end

        private

        attr_reader :communication_id, :workspace_id, :meeting_id, :ticket_id, :logger_context

        def initialize_job_context(args)
          args = args.deep_symbolize_keys
          @communication_id = args[:communication_id]
          @workspace_id = args[:workspace_id]
          @meeting_id = args[:meeting_id]

          # Set user context using standard pattern
          set_current_user(args)

          # Get ticket_id for logging
          communication = Communication::CommunicationMessage.find(@communication_id)
          @ticket_id = communication.object_id

          # Set up logger context for service classes
          @logger_context = {
            account_id: Account.current&.id,
            ticket_id: @ticket_id,
            meeting_id: @meeting_id,
            communication_id: @communication_id
          }
        end

        def process_recording_files(recording_files)
          # Single query to get current transcript count - avoid redundant DB calls
          current_transcript_count = get_current_transcript_count

          return { success_count: 0, error_count: 0, already_exists_count: 0, initial_count: current_transcript_count } if transcript_limit_reached?(current_transcript_count)

          files_to_process = determine_files_to_process(recording_files, current_transcript_count)
          results = process_files_batch(files_to_process)
          results[:initial_count] = current_transcript_count
          results
        end

        def get_current_transcript_count
          Communication::CommunicationArtifact.where(
            communication_id: communication_id,
            artifact_type: :transcript
          ).count
        end

        def transcript_limit_reached?(existing_transcript_count)
          if existing_transcript_count >= MAX_ZOOM_TRANSCRIPT_COUNT
            Rails.logger.info("[ArtifactProcessingWorker] Maximum transcript limit reached (#{existing_transcript_count}/#{MAX_ZOOM_TRANSCRIPT_COUNT}) - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}")
            return true
          end
          false
        end

        def determine_files_to_process(recording_files, existing_transcript_count)
          remaining_slots = MAX_ZOOM_TRANSCRIPT_COUNT - existing_transcript_count

          # Sort recording files by recording start time (earliest first) to ensure consistent processing order
          sorted_files = recording_files.sort_by { |file| file['recording_start'] || file[:recording_start] || 0 }
          files_to_process = sorted_files.first(remaining_slots)

          if files_to_process.size < recording_files.size
            skipped_count = recording_files.size - files_to_process.size
            Rails.logger.info("[ArtifactProcessingWorker] Limiting transcripts to #{MAX_ZOOM_TRANSCRIPT_COUNT}, processing #{files_to_process.size}, skipping #{skipped_count} - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}")
          end

          files_to_process
        end

        def process_files_batch(files_to_process)
          success_count = 0
          error_count = 0
          already_exists_count = 0

          files_to_process.each do |recording_file|
            # Ensure recording_file hash uses symbol keys
            recording_file = recording_file.deep_symbolize_keys

            result = process_single_recording_file(recording_file)
            case result
            when :created
              success_count += 1
            when :already_exists
              already_exists_count += 1
            else
              error_count += 1
            end
          end

          { success_count: success_count, error_count: error_count, already_exists_count: already_exists_count }
        end

        def process_single_recording_file(recording_file)
          return false unless validate_recording_file(recording_file)

          artifact_id = recording_file[:transcript_id]
          download_url = recording_file[:download_url]

          Rails.logger.info("[ArtifactProcessingWorker] Processing recording file - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, artifact_id: #{artifact_id}")

          return :already_exists if artifact_exists?(artifact_id)

          if process_artifact_creation(download_url, artifact_id, recording_file)
            :created
          else
            false
          end
        rescue => e
          Rails.logger.error("[ArtifactProcessingWorker] Error processing individual artifact - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, artifact_id: #{recording_file[:transcript_id]}, error: #{e.message}, recording_file: #{recording_file.inspect}")
          Rails.logger.error(e.backtrace.join("\n"))
          false
        end

        def validate_recording_file(recording_file)
          required_fields = [:transcript_id, :download_url]
          missing_fields = required_fields.select { |field| recording_file[field].blank? }

          if missing_fields.any?
            Rails.logger.error("[ArtifactProcessingWorker] Missing required fields in recording file - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, missing_fields: #{missing_fields}, recording_file: #{recording_file}")
            return false
          end
          true
        end

        def process_artifact_creation(download_url, artifact_id, recording_file)
          # Create attachment and copy from S3 URL directly using service class
          attachment_manager = Communication::Channels::Zoom::AttachmentManager.new(meeting_id, logger_context)
          attachment = attachment_manager.create_attachment_from_url(download_url, artifact_id)
          return false unless attachment

          # Create communication artifact record using service class
          artifact_creator = Communication::Channels::Zoom::ArtifactCreator.new(communication_id, workspace_id, logger_context)
          artifact_record = artifact_creator.create(attachment, recording_file)
          if artifact_record
            Rails.logger.info("[ArtifactProcessingWorker] Successfully processed artifact - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, artifact_id: #{artifact_id}")
            true
          else
            false
          end
        end

        def artifact_exists?(artifact_id)
          existing_artifact = Communication::CommunicationArtifact.find_by(
            communication_id: communication_id,
            artifact_id: artifact_id
          )

          if existing_artifact
            Rails.logger.info("[ArtifactProcessingWorker] Artifact already exists - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, artifact_id: #{artifact_id}")
            true
          else
            false
          end
        end

        def finalize_job(processing_results, start_time)
          success_count = processing_results[:success_count]
          error_count = processing_results[:error_count]
          already_exists_count = processing_results[:already_exists_count]
          initial_count = processing_results[:initial_count]

          Rails.logger.info("[ArtifactProcessingWorker] Completed processing: #{success_count} created, #{already_exists_count} already existed, #{error_count} failed - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, meeting_id: #{@meeting_id}, communication_id: #{@communication_id}")

          # Update communication_channels meta_info with total transcript count
          # Pass expected count to avoid redundant query - only count newly created transcripts
          expected_final_count = initial_count + success_count
          update_artifact_count_in_meta_info(expected_final_count)

          # Send RTS event for artifact availability
          send_rts_event if success_count > 0

          log_job_completion(start_time)
        end

        def handle_job_error(error, start_time, args)
          # Calculate and log job completion time even on error
          end_time = Time.current
          duration = end_time - start_time

          Rails.logger.error("[ArtifactProcessingWorker] Fatal error in artifact processing - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, meeting_id: #{@meeting_id}, communication_id: #{@communication_id}, error: #{error.message}, duration: #{duration.round(2)}s, worker_args: #{args.inspect}")
          Rails.logger.error(error.backtrace.join("\n"))
          raise
        end

        def log_job_completion(start_time)
          # Calculate and log job completion time
          end_time = Time.current
          duration = end_time - start_time

          Rails.logger.info("[ArtifactProcessingWorker] Job completed in #{duration.round(2)} seconds (#{(duration * SECONDS_TO_MILLISECONDS_MULTIPLIER).round(2)}ms) - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, meeting_id: #{@meeting_id}, communication_id: #{@communication_id}")
        end

        def update_artifact_count_in_meta_info(expected_count = nil)
          # Find the communication channel record
          channel = Communication::CommunicationChannel.find_by(communication_id: communication_id)
          return unless channel

          # Use expected count if provided to avoid redundant query, otherwise query DB
          total_transcript_count = expected_count || get_current_transcript_count

          # Update meta_info with total transcript count
          # Using 'transcript_count' key to be specific and extensible for future artifact types
          meta_info = channel.meta_info || {}
          meta_info[TRANSCRIPT_COUNT_KEY_NAME] = total_transcript_count

          channel.update!(meta_info: meta_info)
        rescue => e
          Rails.logger.error("[ArtifactProcessingWorker] Error updating transcript count in meta_info - account_id: #{Account.current&.id}, ticket_id: #{@ticket_id}, communication_id: #{@communication_id}, error: #{e.message}")
          # Don't fail the job for this non-critical update
        end

        def send_rts_event
          rts_sender = Communication::Channels::Zoom::RtsEventSender.new(communication_id, meeting_id, logger_context)
          rts_sender.send_artifact_available_event
        end
      end
    end
  end
end

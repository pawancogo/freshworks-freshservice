# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class ArtifactCreator
        include ZoomConstants

        def initialize(communication_id, workspace_id, logger_context = {})
          @communication_id = communication_id
          @workspace_id = workspace_id
          @logger_context = logger_context
        end

        def create(attachment, recording_file)
          artifact_id = recording_file[:transcript_id]
          current_count = get_current_transcript_count

          race_condition_handler = setup_race_condition_handler
          return handle_limit_reached(race_condition_handler, current_count, artifact_id, attachment) if limit_reached_with_protection?(race_condition_handler, current_count)

          create_artifact_with_protection(race_condition_handler, attachment, recording_file, artifact_id)
        rescue => e
          log_error('Error creating artifact record', artifact_id: artifact_id, error: e.message)
          attachment&.destroy
          nil
        end

        private

        attr_reader :communication_id, :workspace_id, :logger_context

        def get_current_transcript_count
          Communication::CommunicationArtifact.where(
            communication_id: communication_id,
            artifact_type: :transcript
          ).count
        end

        def setup_race_condition_handler
          MultiKeyEntityCreationRaceConditionHandler.new(
            redis_key_symbol: REDIS_KEY_ZOOM_TRANSCRIPT_CREATION,
            custom_key_values: [communication_id]
          )
        end

        def limit_reached_with_protection?(race_condition_handler, current_count)
          race_condition_handler.creation_allowed?(MAX_ZOOM_TRANSCRIPT_COUNT, current_count)
        end

        def handle_limit_reached(race_condition_handler, current_count, artifact_id, attachment)
          log_info("Transcript limit reached via race condition handler (#{current_count}/#{MAX_ZOOM_TRANSCRIPT_COUNT})", artifact_id: artifact_id)
          attachment&.destroy
          nil
        end

        def create_artifact_with_protection(race_condition_handler, attachment, recording_file, artifact_id)
          begin
            artifact = create_communication_artifact(recording_file, artifact_id)
            race_condition_handler.decrease_counter
            create_shared_attachment(attachment, artifact)
            artifact
          rescue ActiveRecord::RecordNotUnique
            handle_duplicate_artifact(race_condition_handler, artifact_id, attachment)
          rescue => e
            handle_artifact_creation_error(race_condition_handler, artifact_id, attachment, e)
          end
        end

        def create_communication_artifact(recording_file, artifact_id)
          Communication::CommunicationArtifact.create!(
            communication_id: communication_id,
            account_id: Account.current.id,
            workspace_id: workspace_id,
            artifact_id: artifact_id,
            recording_start_time: Time.at(recording_file[:recording_start].to_i / MILLISECONDS_TO_SECONDS_DIVISOR).utc,
            recording_end_time: Time.at(recording_file[:recording_end].to_i / MILLISECONDS_TO_SECONDS_DIVISOR).utc,
            artifact_type: :transcript
          )
        end

        def create_shared_attachment(attachment, artifact)
          Helpdesk::SharedAttachment.create!(
            attachment: attachment,
            shared_attachable: artifact
          )
        end

        def handle_duplicate_artifact(race_condition_handler, artifact_id, attachment)
          log_info('Duplicate artifact detected, skipping', artifact_id: artifact_id)
          race_condition_handler.decrease_counter
          attachment&.destroy
          nil
        end

        def handle_artifact_creation_error(race_condition_handler, artifact_id, attachment, error)
          log_error('Error creating artifact, cleaning up Redis counter', artifact_id: artifact_id, error: error.message)
          race_condition_handler.decrease_counter
          attachment&.destroy
          raise error
        end

        def log_info(message, artifact_id: nil)
          context_string = build_context_string(artifact_id: artifact_id)
          Rails.logger.info("[ArtifactCreator] #{message}#{context_string}")
        end

        def log_error(message, artifact_id: nil, error: nil)
          context_string = build_context_string(artifact_id: artifact_id)
          full_message = error ? "#{message}, error: #{error}" : message
          Rails.logger.error("[ArtifactCreator] #{full_message}#{context_string}")
        end

        def build_context_string(artifact_id: nil)
          parts = []
          parts << "account_id: #{Account.current&.id}" if Account.current&.id
          parts << "ticket_id: #{logger_context[:ticket_id]}" if logger_context[:ticket_id]
          parts << "communication_id: #{communication_id}" if communication_id
          parts << "artifact_id: #{artifact_id}" if artifact_id

          parts.any? ? " - #{parts.join(', ')}" : ''
        end
      end
    end
  end
end

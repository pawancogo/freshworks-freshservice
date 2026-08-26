# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      module EventHandlers
        class RecordingAvailable
          include ZoomConstants

          def initialize(params:, application:)
            @params = params.deep_symbolize_keys
            @application = application
          end

          def call
            Rails.logger.info("[ZoomRecordingAvailable] Received RECORDING_AVAILABLE event - account_id: #{Account.current&.id}, meeting_id: #{meeting_id}")
            return unless valid_request?

            enqueue_artifact_processing_worker
            log_successful_enqueue

            true
          rescue => e
            log_error(e)
            false
          end

          private

          attr_reader :params

          def enqueue_artifact_processing_worker
            Communication::Channels::Zoom::ArtifactProcessingWorker.enqueue(worker_args)
          end

          def worker_args
            {
              communication_id: communication_id,
              workspace_id: communication_obj.communication.workspace_id,
              meeting_id: meeting_id,
              recording_files: recording_files,
              current_user_id: Account.current.system_user_from_cache&.id
            }
          end

          def communication_id
            @_communication_id ||= communication_obj.communication.id
          end

          def ticket_id
            @_ticket_id ||= communication_obj.communication.object_id
          end

          def log_successful_enqueue
            Rails.logger.info("[ZoomRecordingAvailable] Successfully enqueued ArtifactProcessingWorker - account_id: #{Account.current&.id}, meeting_id: #{meeting_id}, communication_id: #{communication_id}, ticket_id: #{ticket_id}")
          end

          def log_error(error)
            Rails.logger.error("[ZoomRecordingAvailable] Error processing recording available event - account_id: #{Account.current&.id}, meeting_id: #{meeting_id}, error: #{error.message}, event_params: #{params.inspect}")
            Rails.logger.error(error.backtrace.join("\n"))
          end

          def valid_request?
            return false unless basic_params_valid?

            communication_obj_valid_and_active?
          end

          def basic_params_valid?
            meeting_id.present? && recording_files.present?
          end

          def communication_obj_valid_and_active?
            if communication_obj.blank?
              Rails.logger.error("[ZoomRecordingAvailable] Communication object not found - account_id: #{Account.current&.id}, meeting_id: #{meeting_id}, validation_result: false")
              return false
            end

            if communication_obj.is_deleted?
              Rails.logger.info("[ZoomRecordingAvailable] Communication channel is soft-deleted, skipping processing - account_id: #{Account.current&.id}, meeting_id: #{meeting_id}, communication_id: #{communication_obj.communication.id}")
              return false
            end

            true
          end

          def communication_obj
            @_communication_obj ||= Account.current.communication_channels
                                                    .includes(:communication)
                                                    .find_by(remote_integratable_id: meeting_id)
          end

          def meeting_id
            @_meeting_id ||= params.dig(:meeting, :content, :meeting_id)
          end

          def recording_files
            @_recording_files ||= params.dig(:meeting, :content, :recording_files) || []
          end
        end
      end
    end
  end
end

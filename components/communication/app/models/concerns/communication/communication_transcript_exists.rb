# frozen_string_literal: true

module Communication
  module CommunicationTranscriptExists
    extend ActiveSupport::Concern

    def communication_transcript_exists?
      @ticket = get_ticket
      return unless @ticket

      communication = get_communication
      return unless communication

      communication_channel = get_communication_channel
      return unless communication_channel

      @communication_artifacts = get_communication_artifacts(communication_channel)
      render_errors({ message: 'Communication transcript not found for given request', code: :not_found }) if @communication_artifacts.blank?
    end

    private

    def get_ticket
      ticket = current_account.tickets.find_by(display_id: params[cname][:module_id])
      ticket.presence || render_error('Ticket not found')
    end

    def get_communication
      communication = Communication::CommunicationMessage.find_by(id: params[cname][:communication_id])
      communication.presence || render_error('Communication not found')

      if @ticket && communication.object_id != @ticket.display_id
        render_error('Not a valid ticket/communication association')
        return
      end
      communication
    end

    def get_communication_channel
      communication_channel = Communication::CommunicationChannel.find_by(communication_id: params[cname][:communication_id])
      communication_channel.presence || render_error('Communication channel not found')
    end

    def get_communication_artifacts(communication_channel)
      transcript_count = communication_channel.meta_info&.dig(Communication::ZoomConstants::COMMUNICATION_CHANNEL_META_INFO_TRANSCRIPT_COUNT).to_i
      return [] if transcript_count <= 0

      artifacts = Communication::CommunicationArtifact.where(communication_id: communication_channel.communication_id)
      artifacts = artifacts.where(artifact_type: Communication::CommunicationArtifact.artifact_types[params[cname][:type]]) if params[cname][:type].present?

      if artifacts.empty?
        Rails.logger.info("No communication artifacts found for communication_id #{communication_channel.communication_id}")
        return []
      end
      artifacts
    end

    def render_error(message)
      render_errors({ message: message, code: :not_found })
      return
    end
  end
end

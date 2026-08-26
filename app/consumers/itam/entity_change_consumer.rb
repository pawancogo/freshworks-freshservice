# frozen_string_literal: true

module Itam
  class EntityChangeConsumer < ApplicationConsumer
    def consume_message
      return unless Account.current.itam_powered_from_device42?
      return unless allowed_payload_types.include?(@event)
      set_current_user if payload['actor']
      Karafka::Itam::SyncService.call(
        event: @event,
        model: payload_data
      )
    end

    private

    def allowed_payload_types
      # TODO: Add update_events when consuming update events to update to search platform
      Itam::Constants::ITAM_PAYLOAD_TYPES
    end

    def payload_data
      send_whole_payload? ? payload : payload['model_properties']
    end

    def send_whole_payload?
      false # TODO: Implement this when needing entire payload
    end

    def set_current_user
      user = User.find_by(id: payload.dig('actor', 'id'))
      user = Account.current.system_user_from_cache if user.blank?
      user.make_current
    end
  end
end

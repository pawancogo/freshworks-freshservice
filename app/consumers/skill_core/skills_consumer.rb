# frozen_string_literal: true
module SkillCore
  class SkillsConsumer < ApplicationConsumer
    def consume_message
      return unless Account.current.itsm_irp_agent_skills?
      Karafka::SkillCore::SyncService.call(event: @event, payload: payload_data)
    end

    private

    def payload_data
      send_whole_payload? ? payload : payload['model_properties']
    end

    def send_whole_payload?
      @event&.include?('irp_agent_update')
    end
  end
end

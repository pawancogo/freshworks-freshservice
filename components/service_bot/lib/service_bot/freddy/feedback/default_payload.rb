# frozen_string_literal: true

module ServiceBot
  module Freddy
    class Feedback
      module DefaultPayload
        def default_payload
          action_epoch_time = Time.now.utc
          {
            event_timestamp: action_epoch_time.iso8601(3),
            action_epoch: action_epoch_time.to_f,
            event_data: {},
            event_source: @params[:event_source].presence || ServiceBot::EVENT_SOURCE[:portal],
            event_source_data: {},
            product: 'freshservice',
            account_id: @account.id.to_s,
            message_id: @trace_id,
            conversation_id: @params[:conversation_id],
            va_v3_enabled: (@account.virtual_agent_v3? && @account.va_summarize_enabled?) || va_enabled_for_support_portal?
          }
        end

        def va_enabled_for_support_portal?
          @params.dig(:channel_type) == 'support_portal' && @account.virtual_agent_portal_enabled?
        end
      end
    end
  end
end

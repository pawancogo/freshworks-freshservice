# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Unknown
      module CommonMethods
        def intent_type
          case
          when va_auto_incident_creation_enabled?
            'unknown'
          when intent.eql?('unknown')
            nlu_intent
          else
            intent
          end
        end

        def nlu_intent
          @params[:responses].first[:nlu_intent]
        end

        def intent
          @params[:responses].first[:intent_type]
        end

        def va_summarization_enabled_for_bot_not_mentioned?
          @params.dig(:channel_context, :event_type).eql?('message_received') && Account.current.va_summarize_enabled?
        end

        def va_auto_incident_creation_enabled?
          @params.dig(:channel_context, :group_whitelist_state).equal?(1) && Account.current.va_auto_incident_creation? && Account.current.va_summarize_enabled? && auto_incident_creation_setting_enabled?
        end

        def workspace_id
          @params.dig(:channel_context, :channel_unique_id)
        end

        def auto_incident_creation_setting_enabled?
          ServiceBot::Slack::CurrentWorkspace.new(workspace_id: workspace_id).configs.dig('auto_incident_creation')
        end
      end
    end
  end
end

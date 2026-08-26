# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        module EducateUserQuickActionParameters
          module_function

          # JSON string for GChat action `parameters[].value` (embedded via `.to_json` in the card template).
          def parameter_json_for(freddy_params, query_text:)
            p = freddy_params.with_indifferent_access
            ctx = (p[:channel_context] || {}).with_indifferent_access
            {
              query_text: query_text,
              trace_id: p[:message_id],
              conversation_id: p[:conversation_id],
              channel_unique_id: ctx[:channel_unique_id],
              group_id: ctx[:group_id],
              parent_thread_id: ctx[:channel_thread_id] || ctx[:channel_message_id]
            }.compact.to_json
          end

          def template_parameter_values(freddy_params)
            {
              gchat_my_open_tickets_action_parameter_value: parameter_json_for(
                freddy_params,
                query_text: I18n.t('integrations.service_bot.gchat.quick_action_my_open_tickets')
              ),
              gchat_my_approvals_action_parameter_value: parameter_json_for(
                freddy_params,
                query_text: I18n.t('integrations.service_bot.gchat.quick_action_my_approvals')
              )
            }
          end
        end
      end
    end
  end
end

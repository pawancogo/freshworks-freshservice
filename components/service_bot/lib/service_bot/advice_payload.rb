# frozen_string_literal: true
module ServiceBot
  class AdvicePayload
    include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

    def initialize(params:)
      @params = params
    end

    def call
      ask_advice_payload
    end

    private

    def ask_advice_payload
      ServiceBot::FreddyAdvicePayload.new(params: ask_advice_params, channel_context: channel_context).call
    end

    def ask_advice_params
      {
        "message": {
          "content": {
            "payLoad": {
              "freddy_ui_action": payload_values['freddy_ui_action'],
              "excluded_ids": payload_values['excluded_ids'],
              "trace_id": payload_values['trace_id'],
              "query_text": payload_values['query_text'],
              "conversation_id": payload_values['conversation_id']
            }
          }
        },
        "channel_type": channel_type
      }.with_indifferent_access
    end

    def group_id
      payload_values['group_id'] || channel_id
    end

    def channel_message_id
      payload_values['parent_thread_id'] || realm_thread_id
    end

    def payload_values
      @_payload_values ||= @params.dig(:action_block, :payload, :value) || JSON.parse(@params.dig(:action_block, :payload, :actions).first[:value])
    end

    def channel_context
      dm_scope? ? default_channel_context : group_context
    end

    def scope
      (@params.dig(:action_block, :scope).casecmp('GROUP') == 0) ? 'GROUP' : 'DM'
    end

    def default_channel_context
      {
        event_type: payload_values['event_type'],
        scope: scope,
        channel_type: channel_type,
        channel_id: @params[:client][:channel_id],
        markdown_text: payload_values['markdown_text'],
        user_email: email_id
      }
    end

    def group_context
      default_channel_context.merge({ group_id: group_id, channel_message_id: channel_message_id })
    end

    def channel_type
      @params[:channel_type]
    end

    def dm_scope?
      scope.eql?('DM')
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  class VaContextSwitchDataStore
    def initialize(params:)
      @params = params
    end

    def call
      set_context_switch_metadata_in_redis
    end

    private

    def set_context_switch_metadata_in_redis
      BaseRedis.set_key_and_expiry(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: conversation_id }, payload.to_json, 86400)
    end

    def conversation_id
      @params[:conversation_id] || @params[:product_ticket_id]
    end

    def payload
      first_response = Array(@params[:responses]).compact.first
      {
        user_id: User.current.id,
        group_id: @params.dig(:channel_context, :group_id),
        is_summary_response: first_response&.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS),
        query_text: @params[:query_text].to_s[0..500],
        group_thread_id: @params.dig(:channel_context, :channel_thread_id) ||
          @params.dig(:channel_context, :channel_message_id) ||
          @params.dig(:channel_context, :dm_thread_id),
        trace_id: @params[:message_id],
        ext_channel_id: @params.dig(:channel_context, :ext_channel_id) ||
          @params.dig(:channel_context, :external_group_id)
      }
    end
  end
end

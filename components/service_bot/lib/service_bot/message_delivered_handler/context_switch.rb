# frozen_string_literal: true

module ServiceBot
  module MessageDeliveredHandler
    class ContextSwitch
      include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

      def initialize(params:)
        @params = params
      end

      def call
        return unless context_switch_key_exists?

        set_current_user
        set_locale
        if chat_ai_agent_deployed_in_account_level?
          call_a3_context_switch_flow
        else
          call_freddy_context_switch_flow
        end
        append_dm_thread_id_to_context_switch_key
        remove_context_switch_key_from_redis unless keep_redis_key?
      end

      private

      def call_a3_context_switch_flow
        post_continue_in_thread_message_in_dm_thread
        post_context_switch_to_agent_studio
      end

      def call_freddy_context_switch_flow
        post_freddy_context_switch_event
        post_feedback_controls_to_dm_thread
        post_continue_in_thread_message_in_dm_thread
      end

      def append_dm_thread_id_to_context_switch_key
        BaseRedis.set_key_and_expiry(reference_id, context_switch_data.merge(dm_thread_id: thread_id).to_json, 86400)
      end

      def post_freddy_context_switch_event
        SidekiqWorker.enqueue(ServiceBot::FreddyContextSwitchWorker, params: { channel_context: context_switch_params })
      end

      def post_feedback_controls_to_dm_thread
        return unless context_switch_data['is_summary_response']

        ServiceBot::Actions::PostMessage.new(payload: feedback_control_suggestions_payload).call
      end

      def post_continue_in_thread_message_in_dm_thread
        ServiceBot::Actions::PostMessage.new(payload: thread_message_payload).call
      end

      def post_context_switch_to_agent_studio
        IntegrationServices::Services::A3::ContextSwitch.new(payload: agent_studio_context_switch_payload).call
      end

      def thread_message_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: gchat? ? :gchat_simple_message : :simple_message,
          template_params: { message: I18n.t('answer_bot.slack.dm_thread_message') }
        ).dm_payload
      end

      def reference_id
        @params.dig(:item, :reference_id)
      end

      def thread_id
        if gchat?
          item = (@params[:item] || {}).with_indifferent_access
          item[ServiceBot::ChannelConstants::GCHAT_EXT_CH_THREAD_ID_KEY].presence || item[:ext_ch_msg_id]
        else
          @params.dig(:item, :ext_ch_msg_id)
        end
      end

      def gchat?
        @params[:channel_type].to_s.casecmp('GCHAT').zero?
      end

      def keep_redis_key?
        return false if gchat?

        chat_ai_agent_deployed_in_account_level? ||
          (Account.current.slack_dm_thread_support? && Account.current.mee_slack_reactions_write?)
      end

      def conversation_id
        reference_id.split(':')[2]
      end

      def context_switch_params
        {
          account_id: Account.current.id,
          channel_type: @params[:channel_type],
          conversation_id: conversation_id,
          dm_thread_id: thread_id,
          group_id: context_switch_data['group_id'],
          user_id: context_switch_data['user_id']
        }
      end

      def agent_studio_context_switch_payload
        {
          parent_tenant_ticket_id: conversation_id,
          context_switch_tenant_ticket_id: thread_id,
          channel_product: @params[:channel_type],
          user_id: context_switch_data['user_id']
        }
      end

      def channel_context
        {
          user_email: Account.current.users.find_by(id: context_switch_data['user_id']).email,
          channel_type: @params[:channel_type],
          dm_thread_id: thread_id,
          channel_unique_id: @params.dig(:channel_context, :channel_unique_id) || @params.dig(:client, :channel_unique_id)
        }
      end

      def context_switch_data
        JSON.parse(BaseRedis.get_key(reference_id))
      end

      def feedback_control_suggestions_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: :channel_summary_feedback_controls,
          template_params: template_params
        ).dm_payload
      end

      def template_params
        {
          feedback_controls: { show_thumbs_up: true, show_thumbs_down: true, hide_raise_a_ticket: true, v3_raise_ticket: Account.current.virtual_agent_v3? },
          conversation_id: conversation_id,
          group_id: context_switch_data['group_id'],
          parent_thread_id: context_switch_data['group_thread_id'],
          query_text: context_switch_data['query_text'],
          scope: 'DM',
          trace_id: context_switch_data['trace_id'],
          ext_channel_id: context_switch_data['ext_channel_id']
        }
      end

      def remove_context_switch_key_from_redis
        BaseRedis.remove_key(reference_id)
      end

      def context_switch_key_exists?
        BaseRedis.key_exists?(reference_id)
      end

      def set_current_user
        Account.current.users.find_by(id: context_switch_data['user_id']).make_current
      end

      def set_locale
        Helpdesk::Utils::LocaleMethods.set_locale
      end
    end
  end
end

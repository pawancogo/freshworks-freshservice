# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module CreateServiceRequest
        class ConfirmationMessagePrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_freddy_context_switch_event
            post_scope_switch_message
            notify_user
            save_thread_id
            save_slack_meta_info if dm_thread_support? && emoji_support?
            post_ticket_sync_message_in_dm_thread
            handle_context_switch_flow if slack_reactions_write_enabled? && scope_switch_data.present?
          end

          private

          def handle_context_switch_flow
            save_channel_thread_info
            post_emoji_in_channel_thread
            post_ticket_created_confirmation_message_in_group
            BaseRedis.remove_key(reference_id_for_scope_switch)
          end

          def slack_reactions_write_enabled?
            @slack_reactions_write_enabled ||= @account.mee_slack_reactions_write?
          end

          def post_ticket_created_confirmation_message_in_group
            ServiceBot::Actions::PostMessage.new(payload: confirmation_payload_group).call
          end

          def confirmation_payload_group
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params.dig(:channel_context).merge(
                {parent_group_id: scope_switch_data[:group_id],
                 group_thread_id: scope_switch_data[:group_thread_id]}),
              template: :simple_message,
              template_params: {
                message: message
              }
            ).channel_payload
          end

          def message
            I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: "<#{ticket_details.dig(:ticket_link)}|##{ticket_details.dig(:human_display_id)} (#{ticket_details.dig(:subject).truncate(25)})>")
          end

          def reference_id_for_scope_switch
            Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: @params[:conversation_id] }
          end

          def dm_thread_support?
            @dm_thread_support ||= Account.current.slack_dm_thread_support?
          end

          def save_channel_thread_info
            servicebot_thread.update!(meta: updated_meta_data(servicebot_thread.meta))
          end

          def servicebot_thread
            ServicebotThread.non_auto_ticket.find_by!(thread_id: thread_id, scope: "dm_scope")
          end

          def thread_id
            @params.dig(:channel_context, :dm_thread_id)
          end

          def post_emoji_in_channel_thread
            ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: emoji_payload, emoji_name: 'admission_tickets').call
          end

          def emoji_payload
            {
              "slack_channel_id": scope_switch_data[:ext_channel_id],
              "parent_thread_id": scope_switch_data[:group_thread_id],
              "workspace_id": workspace_id
            }
          end

          def workspace_id
            @params.dig('client', 'channel_unique_id') || @params.dig('channel_context', 'channel_unique_id')
          end

          def scope_switch_data
            @scope_switch_data ||= begin
                                     raw_value = fetch_scope_switch_redis_value
                                     raw_value.is_a?(String) ? parse_json_string(raw_value) : nil
                                   end
          end

          def parse_json_string(json_string)
            JSON.parse(json_string, symbolize_names: true)
          rescue JSON::ParserError, ArgumentError => e
            Rails.logger.error("JSON parse error: #{e.message} | Value: #{json_string.inspect}")
            nil
          end

          private

          def fetch_scope_switch_redis_value
            BaseRedis.get_key(reference_id_for_scope_switch)
          end
          def updated_meta_data(meta)
            (meta || {}).merge(
              ext_channel_external_id: scope_switch_data[:ext_channel_id],
              channel_parent_thread_id: scope_switch_data[:group_thread_id]
            )
          end

          def emoji_support?
            @params.dig(:channel_context, :dm_thread_id) && @params.dig(:channel_context, :external_group_id)
          end

          def save_slack_meta_info
            slack_meta_info.update!(meta:{realm_id: @params[:channel_context]['external_group_id'] })
          end

          def slack_meta_info
            ServicebotThread.non_auto_ticket.find_by(thread_id: @params.dig(:channel_context, :dm_thread_id), scope: "#{scope.downcase}_scope")
          end

          def ask_user_to_check_dm_in_channel
            ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(params: @params).call
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled? || dm_scope?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def notify_user
            if slack_streaming_enabled?
              post_or_update_message(sr_created_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: sr_created_payload).call
            end
          end

          def sr_created_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: slack_streaming_enabled? ? channel_context : @params[:channel_context],
              template: :ticket_confirmation_thread,
              template_params: ticket_details
            ).dm_payload
          end

          def slack_streaming_enabled?
            @slack_streaming_enabled ||= @account.mee_slack_streaming?
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && dm_thread_support?
          end

          def post_ticket_sync_message_in_dm_thread
            ServiceBot::Actions::PostMessage.new(payload: dm_thread_message_payload).call if dm_thread_support?
          end

          def dm_thread_message_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context].merge(va_scope_switch_ref_id),
              template: :simple_message,
              template_params: { message: I18n.t('answer_bot.templates.dm_thread_message') }
            ).dm_payload
          end

          def ticket_reference_id
            {
              reference_id: dm_thread_support? ? ServiceBot.thread_unique_ref_id(@params[:ticket].requester_id, @params[:ticket].display_id, 'ticket', 'dm') : nil
            }
          end

          def va_scope_switch_ref_id
            {
              reference_id: dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled? || scope_switch_data.blank?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def save_thread_id
            ServiceBot::MessageDeliveredHandler::Notification.new(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": @params.dig(:channel_context, :dm_thread_id), "reference_id": ticket_reference_id[:reference_id] } }).call if dm_thread_support?
          end

          def post_scope_switch_message
            return unless conversational_support_enabled? && group_scope?
            ServiceBot::Actions::PostMessage.new(payload: scope_switch_payload).call
          end

          def conversational_support_enabled?
            Account.current.conversational_support_in_slack_channel?
          end

          def scope_switch_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :simple_message,
              template_params: { message: context_switch_message }
            ).dm_payload
          end

          def ticket_details
            @_ticket_details ||= @params[:ticket].as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
          end
        end
      end
    end
  end
end

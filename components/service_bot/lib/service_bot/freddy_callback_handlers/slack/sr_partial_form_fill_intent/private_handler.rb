# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrPartialFormFillIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Slack::StreamingMessageHandler
          include ServiceBot::Message::Slack::AutoTicketCreationMethods

          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_freddy_context_switch_event
            set_va_scope_switch_metadata_in_redis
            post_form_fill_response
          end

          private

          def ask_user_to_check_dm_in_channel
            ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(params: @params).call
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled? || dm_scope?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def post_form_fill_response
            if Account.current.mee_slack_streaming?
              post_or_update_message(post_form_fill_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: post_form_fill_payload).call
            end
          end

          def post_form_fill_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: Account.current.mee_slack_streaming? ? channel_context.merge(va_scope_switch_ref_id) : @params[:channel_context].merge(va_scope_switch_ref_id),
              template: :sr_partial_form_fill,
              template_params: template_params.merge(context_switch_message: context_switch_message, va_auto_incident_creation_enabled: va_auto_incident_creation_enabled? && auto_ticket.present?, video_call_link: get_live_help_url, room_name: get_video_link_text)
            ).dm_payload
          end

          def template_params
            ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def va_scope_switch_ref_id
            {
              reference_id: dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && Account.current.slack_dm_thread_support?
          end

          def get_video_link_text
            return unless Account.current.mee_agent_live_handover?
            handover_config = Config.agent_handover_links&.config || {}
            channel = @params[:channel_context][:channel_type].to_sym
            handover_config.dig(channel, :video_link_text)
          end
        end
      end
    end
  end
end

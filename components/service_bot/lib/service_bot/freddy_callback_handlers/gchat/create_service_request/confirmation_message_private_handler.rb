# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module CreateServiceRequest
        class ConfirmationMessagePrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::Gchat::StreamingMessageHandler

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
          end

          private

          def notify_user
            post_or_update_message(sr_created_payload)
          end

          def sr_created_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_simple_message,
              template_params: gchat_ticket_confirmation_params
            ).dm_payload
          end

          def gchat_ticket_confirmation_params
            id = ticket_details.dig(:human_display_id).to_s
            url = ticket_details.dig(:ticket_link).to_s
            # Card text uses HTML for links, not Markdown
            ticket_link = (id.present? && url.present?) ? "<a href=\"#{ERB::Util.html_escape(url)}\">##{ERB::Util.html_escape(id)}</a>" : ""
            message = I18n.t(
              "integrations.service_bot.gchat.ticket_confirmation",
              ticket: "ticket",
              subject: ERB::Util.html_escape(ticket_details.dig(:subject).to_s),
              ticket_link: ticket_link
            )
            { message: message}
          end

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            post_or_update_message(check_dm_in_channel_payload)
          end

          def check_dm_in_channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :gchat_simple_message,
              template_params: {
                message: I18n.t('answer_bot.templates.conversational_sr_dm_message')
              }
            ).channel_payload
          end

          def post_freddy_context_switch_event
            return if dm_thread_support_enabled?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end

          def dm_thread_support_enabled?
            group_scope? && @account.va_summarize_enabled?
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def ticket_reference_id
            {
              reference_id: nil
            }
          end

          def va_scope_switch_ref_id
            {
              reference_id: group_scope? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
            }
          end

          def post_scope_switch_message
            return unless group_scope?
            ServiceBot::Actions::PostMessage.new(payload: scope_switch_payload).call
          end

          def scope_switch_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :gchat_simple_message,
              template_params: { message: context_switch_message }
            ).dm_payload
          end

          def ticket_details
            @_ticket_details ||= @params[:ticket].as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
          end

          def scope
            @params['channel_context']['scope']
          end
        end
      end
    end
  end
end

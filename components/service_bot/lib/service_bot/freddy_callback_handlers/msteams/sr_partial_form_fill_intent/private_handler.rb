# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SrPartialFormFillIntent
        class PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::PayloadTypeResolver

          def initialize(params:)
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_freddy_context_switch_event
            post_form_fill_response
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def post_freddy_context_switch_event
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def post_form_fill_response
            ServiceBot::Actions::PostMessage.new(payload: post_form_fill_payload).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.templates.acl_check_dm_msg'), weight: 'Default' }
            ).teams_channel_payload
          end

          def post_form_fill_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(template: :teams_sr_partial_form_fill, template_params: template_params.merge(context_switch_message: context_switch_message))
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :teams_sr_partial_form_fill,
                template_params: template_params.merge(context_switch_message: context_switch_message)
              ).teams_dm_payload
            end
          end

          def template_params
            ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end
        end
      end
    end
  end
end

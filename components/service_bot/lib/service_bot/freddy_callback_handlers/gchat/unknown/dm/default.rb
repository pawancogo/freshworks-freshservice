# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Unknown
        class Dm
          class Default
            include ServiceBot::FreddyCallbackHandlers::PolicyViolation
            include ServiceBot::FreddyCallbackHandlers::Gchat::Common
            include ServiceBot::Message::Gchat::StreamingMessageHandler

            def initialize(params:)
              @params = params
            end

            def call
              return post_policy_violation_message if responsible_ai_policy_violation?
              post_default_unknown_card
              conv_summary_from_freddy if raise_a_ticket_message?
            end

            private

            def post_default_unknown_card
              post_or_update_message(default_unknown_card_payload)
            end

            def post_policy_violation_message
              post_or_update_message(policy_violation_payload.dm_payload)
            end

            def policy_violation_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :gchat_simple_message,
                template_params: { message: policy_violation_message }
              )
            end

            def default_unknown_card_payload
              base = template_common_values('DM')
              base = base.except(:raise_ticket_portal_url) if hide_feedback_buttons?
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :cant_find_anything_template_gchat,
                template_params: base.merge(message: message, follow_up_required: follow_up_required?)
              ).dm_payload
            end

            def hide_feedback_buttons?
              follow_up_required? || @params[:hide_feedback_buttons].present?
            end

            def message
              case
              when @params[:message].present?
                @params[:message]
              when follow_up_required?
                @params[:responses].first[:message_text]
              else
                I18n.t('answer_bot.templates.raise_a_ticket_message')
              end
            end

            def status
              @_status ||= @params[:responses].first.dig(:intent_meta, :status)
            end

            def follow_up_required?
              status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
            end

            def raise_a_ticket_message?
              [I18n.t('answer_bot.templates.raise_a_ticket_message')].include?(message)
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Unknown
        class Group
          class Default
            include ServiceBot::FreddyCallbackHandlers::PolicyViolation
            include ServiceBot::FreddyCallbackHandlers::Gchat::Common
            include ServiceBot::Message::Gchat::StreamingMessageHandler

            def initialize(params:)
              @params = params
            end

            def call
              return post_policy_violation_message if responsible_ai_policy_violation?
              post_cant_find_anything_in_channel
              conv_summary_from_freddy if raise_a_ticket_message?
            end

            private

            def post_cant_find_anything_in_channel
              post_or_update_message(cant_find_anything_payload)
            end

            def post_policy_violation_message
              post_or_update_message(policy_violation_payload.channel_payload)
            end

            def cant_find_anything_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :cant_find_anything_template_gchat,
                template_params: values
              ).channel_payload
            end

            def values
              base = template_common_values('GROUP')
              base = base.except(:raise_ticket_portal_url) if hide_feedback_buttons?
              base.merge(message: cant_find_anything_message)
            end

            def hide_feedback_buttons?
              follow_up_required? || @params[:hide_feedback_buttons].present?
            end

            def cant_find_anything_message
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
              [I18n.t('answer_bot.templates.raise_a_ticket_message'),   I18n.t('answer_bot.templates.let_human_help')].include?(cant_find_anything_message)
            end
          end
        end
      end
    end
  end
end

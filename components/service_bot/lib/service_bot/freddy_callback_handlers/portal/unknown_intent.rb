# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class UnknownIntent < BaseIntent
        include ServiceBot::FreddyCallbackHandlers::PolicyViolation

        private

        def template_name
          :simple_message
        end

        def template_params
          case
          when responsible_ai_policy_violation?
            { message: policy_violation_message }
          when follow_up_required?
            { message: message_text }
          when @params[:message].present?
            { message: @params[:message] }
          when attachment_found?
            { message: I18n.t('answer_bot.templates.attachment_found_error_message') }
          else
            { message: I18n.t('answer_bot.templates.raise_a_ticket_message'), raise_a_ticket: true }
          end
        end

        def follow_up_required?
          status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
        end

        def attachment_found?
          status.eql?('ATTACHMENT_NOT_SUPPORTED')
        end
      end
    end
  end
end

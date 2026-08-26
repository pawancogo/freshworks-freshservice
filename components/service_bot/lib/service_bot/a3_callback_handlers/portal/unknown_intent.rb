# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class UnknownIntent < BaseIntent

        private

        def template_name
          :simple_message
        end

        def template_params
          case
          when @params[:message].present?
            { message: @params[:message] }
          else
            { message: I18n.t('answer_bot.templates.raise_a_ticket_message'), raise_a_ticket: true }
          end
        end
      end
    end
  end
end

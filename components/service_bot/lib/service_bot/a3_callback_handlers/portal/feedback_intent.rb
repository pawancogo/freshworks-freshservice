# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class FeedbackIntent < BaseIntent
        private

        def template_name
          :simple_message
        end

        def template_params
          { message: message_text, feedback: :feedback_only }
        end
      end
    end
  end
end

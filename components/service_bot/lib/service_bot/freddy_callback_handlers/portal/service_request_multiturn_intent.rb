# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class ServiceRequestMultiturnIntent < BaseIntent
        private

        def template_name
          :simple_message
        end

        def template_params
          { message: message_text }
        end
      end
    end
  end
end

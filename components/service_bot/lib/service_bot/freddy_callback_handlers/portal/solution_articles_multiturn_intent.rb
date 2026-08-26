# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class SolutionArticlesMultiturnIntent < BaseIntent
        private

        def template_name
          :simple_message
        end

        def template_params
          { message: intent_meta[:summarized_content] }
        end
      end
    end
  end
end

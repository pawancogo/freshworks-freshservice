# frozen_string_literal: true

module Va
  module EventHandlers
    # use this EventHandler when you want to check if the value is updated
    # and that the updated value is truthy
    class Modified < RuleEngine::Handlers::EventHandler
      private

      def event_matches?(_from, to)
        !!to
      end
    end
  end
end

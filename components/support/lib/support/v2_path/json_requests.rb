# frozen_string_literal: true

# Constraint class for routing to V2 paths
module Support
  module V2Path
    class JsonRequests
      def matches?(request)
        return request.format.json?
      end
    end
  end
end

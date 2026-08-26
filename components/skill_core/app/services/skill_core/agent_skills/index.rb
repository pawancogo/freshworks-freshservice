# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Index < Base
      private

      def http_method
        :get
      end

      def endpoint
        base = Constants::ENDPOINTS[:index]
        query = params.slice(:page, :per_page, :filter, :search, :agent_id).to_query
        query.empty? ? base : "#{base}?#{query}"
      end
    end
  end
end

# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Disable < Base
      private

      def endpoint
        Constants::ENDPOINTS[:disable]
      end

      def http_method
        :put
      end

      def payload
        { agent_skills: params[:agent_skills] }
      end
    end
  end
end

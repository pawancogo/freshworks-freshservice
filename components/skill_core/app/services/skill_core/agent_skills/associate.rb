# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Associate < Base
      private

      def endpoint
        Constants::ENDPOINTS[:associate]
      end

      def http_method
        :put
      end

      def payload
        {
          agent_skills: params[:agent_skills],
          meta: params[:meta]
        }
      end
    end
  end
end

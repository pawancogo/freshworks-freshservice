# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Update < Base
      private

      def endpoint
        Constants::ENDPOINTS[:update]
      end

      def http_method
        :put
      end

      def payload
        params.slice(:agent_id, :skill_id, :proficiency)
      end
    end
  end
end

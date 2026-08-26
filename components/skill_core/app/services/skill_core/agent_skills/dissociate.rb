# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Dissociate < Base
      private

      def endpoint
        Constants::ENDPOINTS[:dissociate]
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

# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Enable < Base
      private

      def endpoint
        Constants::ENDPOINTS[:enable]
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

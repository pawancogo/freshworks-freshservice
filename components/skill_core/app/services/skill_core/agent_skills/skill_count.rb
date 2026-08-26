# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class SkillCount < Base
      private

      def endpoint
        Constants::ENDPOINTS[:skill_count]
      end

      def http_method
        :post
      end

      def payload
        {agent_ids: params}
      end
    end
  end
end

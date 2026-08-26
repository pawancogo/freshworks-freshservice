# frozen_string_literal: true

module SkillCore
  module AgentSkills
    class Sanitizer
      attr_reader :params, :account, :skill_service

      def initialize(params:, account: Account.current, skill_service: SkillCore::Services::PublicInterface)
        @params = params
        @account = account
        @skill_service = skill_service
      end

      def sanitize!
        return params.merge(meta: {}) if agent_skills.empty?

        params.merge!(
          agent_skills: valid_agent_skills,
          meta: { skills: valid_skills }
        )
      end

      private

      def valid_agent_skills
        @valid_agent_skills ||= agent_skills.select do |agent_skill|
          valid_skill_ids.include?(agent_skill[:skill_id].to_i) &&
            valid_agent_ids.include?(agent_skill[:agent_id].to_i)
        end
      end

      def valid_agent_ids
        @valid_agent_ids ||= begin
          return [] if agent_ids.empty?

          account.agents_from_cache.map(&:user_id) & agent_ids
        end
      end

      def valid_skills
        @valid_skills ||= skill_service.load_skills(skill_ids)
      end

      def valid_skill_ids
        @valid_skill_ids ||= valid_skills.map { |skill| skill[:id].to_i }
      end

      def agent_skills
        @agent_skills ||= Array(params[:agent_skills]).map(&:to_h)
      end

      def agent_ids
        @agent_ids ||= agent_skills.map { |agent_skill| agent_skill[:agent_id].to_i }.uniq
      end

      def skill_ids
        @skill_ids ||= agent_skills.map { |agent_skill| agent_skill[:skill_id].to_i }.uniq
      end
    end
  end
end

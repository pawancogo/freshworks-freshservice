# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class AgentSkillValidation < ::ApiValidation
      attr_reader :agent_skills, :agent_id, :skill_id, :proficiency, :page, :per_page, :filter, :search

      validates :agent_id, presence: true, on: :index

      validates :filter, :search, data_type: { rules: String }, on: :index

      validates :agent_skills, presence: true, data_type: { rules: Array, allow_nil: false }, on: %i[associate dissociate disable enable]

      validate -> { validate_agent_skills_format }, on: %i[associate dissociate disable enable]

      def initialize(request_params)
        super(request_params) if request_params
      end

      private

      def validate_agent_skills_format
        return if agent_skills.blank? || !agent_skills.is_a?(Array)

        agent_skills.each_with_index do |item, index|
          errors.add(:agent_skills, "entry at index #{index} must contain both 'agent_id' and 'skill_id'") unless item['agent_id'].present? && item['skill_id'].present?
        end
      end
    end
  end
end

# frozen_string_literal: true
module SkillCore
  module Services
    class PublicInterface
      class << self
        def load_skills(skill_ids)
          return {} if skill_ids.blank?
          skills = fetch_skills(skill_ids)
          render_response(skills)
        end

        def load_skill(skill_id)
          return nil if skill_id.blank?
          skill = fetch_skill(skill_id)
          return nil if skill.nil?
          render_response(skill)
        end

        def skill_exists?(id, account: Account.current)
          account.skills.where(id: id).exists?
        end

        private

        def fetch_skills(ids)
          Account.current.skills.where(id: ids)
        end

        def fetch_skill(id)
          Account.current.skills.find_by(id: id)
        end

        def render_response(skills)
          SkillCore::SkillBlueprint.render_as_hash(skills, view: :show)
        end
      end
    end
  end
end

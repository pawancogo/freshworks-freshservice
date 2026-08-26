# frozen_string_literal: true
module SkillCore
  class Skill < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = :skills
    self.primary_key = :id

    belongs_to_account

    validates :intent, uniqueness: { scope: [:entities, :account_id] }
    after_commit :clear_cache, on: :create

    central_publishable central_target: :skill, blueprint: SkillCore::SkillBlueprint

    scope :search, ->(keyword) {
      return all if keyword.blank?
      search_terms = keyword.strip.split(/\s+/)
      conditions = search_terms.map.with_index { |_term, index| "name LIKE :term_#{index}" }
      query_params = {}
      search_terms.each.with_index { |term, index| query_params["term_#{index}".to_sym] = "%#{term}%" }

      where(conditions.join(' AND '), query_params)
    }

    private

    def clear_cache
      Account.current.clear_find_skill_by_intent_and_entities(intent, entities)
    end
  end
end

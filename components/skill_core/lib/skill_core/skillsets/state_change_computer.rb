# frozen_string_literal: true

module SkillCore
  module Skillsets
    class StateChangeComputer
      class << self
        def compute(skillset)
          return [state(:new)] if new_skillset?(skillset)
          return [] if published_without_draft?(skillset)

          changes = []

          changes << state(:restored) if restored?(skillset)
          changes << state(:edited) if modified?(skillset)
          changes << state(:archived) if archived?(skillset)
          changes << state(:deleted) if deleted?(skillset)

          changes
        end

        private

        def state(key)
          SkillCore::Skillsets::Constants::STATE_CHANGES[key]
        end

        def published_without_draft?(skillset)
          skillset.published? && skillset.is_latest_version?
        end

        def new_skillset?(skillset)
          skillset.parent_id.nil? && skillset.draft?
        end

        def modified?(skillset)
          return false if deleted?(skillset)

          modified_from_parent?(skillset)
        end

        def restored?(skillset)
          skillset.parent.archived? && skillset.active?
        end

        def archived?(skillset)
          !skillset.parent.archived? && skillset.archived?
        end

        def deleted?(skillset)
          skillset.deleted?
        end

        def modified_from_parent?(skillset)
          name_modified?(skillset) || description_modified?(skillset) || meta_modified?(skillset)
        end

        def name_modified?(skillset)
          skillset.parent.name != skillset.name
        end

        def description_modified?(skillset)
          skillset.parent.description != skillset.description
        end

        def meta_modified?(skillset)
          keywords_modified?(skillset) || sample_ticket_ids_modified?(skillset)
        end

        def keywords_modified?(skillset)
          parent_keywords = Array(skillset.parent.meta&.dig(:keywords))
          draft_keywords  = Array(skillset.meta&.dig(:keywords))

          (parent_keywords - draft_keywords).present? || (draft_keywords - parent_keywords).present?
        end

        def sample_ticket_ids_modified?(skillset)
          parent_ids = Array(skillset.parent.meta[:sample_ticket_ids])
          draft_ids  = Array(skillset.meta[:sample_ticket_ids])

          (parent_ids - draft_ids).present? || (draft_ids - parent_ids).present?
        end
      end
    end
  end
end

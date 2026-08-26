# frozen_string_literal: true

module SkillCore
  module Skillsets
    module Constants
      STATE = {
        active: 0,
        archived: 1,
        deleted: 2
      }.freeze

      STATUS = {
        draft: 0,
        published: 1
      }.freeze

      DEFAULT_SKILLSET_NAME = 'Others'
      DEFAULT_SKILLSET_DESCRIPTION = "For tickets that don't match any other defined skillset"

      KEYWORDS_MAX_COUNT = 30
      SAMPLE_TICKETS_MAX_COUNT = 30
      MAX_SKILL_SETS_PER_WORKSPACE = 100

      INDEX_PERMITTED_PARAMS = [:version, :format, :per_page, :page, :workspace_id, :archived, :latest, :search_term].freeze
      PERMITTED_PARAMS = [:name, :description, :keywords, :sample_ticket_ids, :version].freeze

      GLOBAL_SKILLSET_CONFIG = {
        enabled: false,
        trained: false
      }.freeze

      WS_SKILLSET_CONFIG = {
        published_exists: false,
        ticket: { migration_completed: false, computation_completed: false }
      }.deep_freeze

      MAX_RETRIES = 3

      MIGRATION_LOCK_TTL = 3.minutes.to_i

      STATE_CHANGES = {
        new: 0,
        edited: 1,
        archived: 2,
        restored: 3,
        deleted: 4
      }.freeze
    end
  end
end

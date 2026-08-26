# frozen_string_literal: true
module SkillCore
  module Constants
    BASE_CHANNEL_URL = 'api/_/route-iq/channel/%{path}'

    INDEX_FIELDS = [:agent_id, :filter, :search].freeze

    FILTERABLE_FIELDS = ApiConstants::DEFAULT_INDEX_FIELDS + INDEX_FIELDS

    ENDPOINTS = {
      index: 'agent-skills',
      associate: 'agent-skills/associate',
      dissociate: 'agent-skills/dissociate',
      disable: 'agent-skills/disable',
      enable: 'agent-skills/enable',
      update: 'agent-skills/update',
      skill_count: 'agent-skills/count'
    }.freeze

    # Kafka payload types
    SKILL_PAYLOAD_TYPES = %w[skill_create onboarding_status skill_create_migration computation_complete irp_agent_update].freeze

    PROFICIENCY_LEVELS = {
      1 => 'Beginner',
      2 => 'Intermediate',
      3 => 'Expert'
    }.freeze

    CONFIG_STATE_COMPLETED = 'COMPLETED'
    CONFIG_STATE_IN_PROGRESS = 'IN_PROGRESS'
    CONFIG_STATE_NOT_ELIGIBLE = 'NOT_ELIGIBLE'
  end
end

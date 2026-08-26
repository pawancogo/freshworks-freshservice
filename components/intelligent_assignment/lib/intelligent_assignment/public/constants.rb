# frozen_string_literal: true
module IntelligentAssignment
  module Public
    module Constants
      SYNC_PAYLOAD_TYPES = {
        agent: 'route_iq_agent_sync',
        business_calendar: 'route_iq_business_calendar_sync',
        ticket: 'route_iq_task_sync'
      }.deep_freeze

      MODULE_TYPE = {
        ticket: 1
      }.deep_freeze
      MODULE_TYPES = MODULE_TYPE.stringify_keys.keys
      MAX_CONDITIONS = 50
      MAX_POLICIES = 100

      ACCESSIBLE_FIELDS = [:format, :version, :workspace_id, :module_type, :name, :active, :description, data: [assignment_config: [:availability, :load_score, :skill_score], conditions: [:all, :any]]].deep_freeze

      PATHS = {
        find_agent: 'suggest-agent',
        find_agent_preview: 'suggest-agent-insights'
      }
    end
  end
end

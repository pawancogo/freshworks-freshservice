# frozen_string_literal: true

module Change
  module RiskManagement
    module Constants
      SUPPORTED_MODULES = %w[change requester agent].freeze
      CHANGE = 'change'
      AGENT = 'agent'

      CHANGE_PROPERTIES = 'change_properties'
      CHANGE_PLANNING = 'change_planning'
      CHANGE_CALENDAR = 'change_calendar'

      SUPPORTED_CONTEXT_TYPES = %w[profile policy].freeze
      CONTEXT_TYPE_PROFILE = 'profile'
      CONTEXT_TYPE_POLICY = 'policy'
      DEFAULT_CONTEXT_TYPE = CONTEXT_TYPE_POLICY

      CONTACT_FIELDS = %w[location_id vip_user].freeze

      CATEGORY_PROPERTIES = 'properties'
      CATEGORY_PLANNING = 'planning'
      CATEGORY_CALENDAR = 'calendar'
      CATEGORY_APPROVAL = 'approval'
      CATEGORY_ASSOCIATIONS = 'associations'
      CATEGORY_DEVOPS = 'devops'

      POLICY_CATEGORIES = [
        CATEGORY_PROPERTIES,
        CATEGORY_PLANNING,
        CATEGORY_CALENDAR,
        CATEGORY_APPROVAL,
        CATEGORY_ASSOCIATIONS,
        CATEGORY_DEVOPS
      ].freeze

      NSCNAME = 'change_risk_management'
      I18N_PREFIX = 'change_risk_management'

      UI_SUPPORTED_DOM_TYPES = %w[
        text paragraph choicelist dropdown dropdown_blank nestedlist number date checkbox
        multiselect_choicelist ws_operator_list choicelist_not_empty
      ].freeze

      DOM_TYPE_UI_MAP = {
        'html_paragraph' => 'paragraph',
        'requester' => 'dropdown_blank',
        'decimal' => 'number',
        'content' => 'paragraph'
      }.freeze

      CHANGE_RISK_POLICY_PROPERTY_STANDARD_DENYLIST = %w[
        status risk created_at workspace_id workspace_ids planned_effort change_window_id
        release_id project_id display_id
      ].freeze
      CHANGE_RISK_POLICY_CALENDAR_FIELD_NAMES = %w[
        changes_in_maintenance_window_count wf_maintenance_window_present maintenance_window_breached
        wf_blackout_window
      ].freeze

      CHANGE_RISK_FILTER_PLANNING_FIELD_NAMES = %w[
        change_reason_description change_impact_description change_plan_description backout_plan_description
      ].freeze
      CHANGE_RISK_FILTER_EXCLUDED_PLANNING_NAMES = %w[planned_effort].freeze

      CHANGE_RISK_FILTER_CALENDAR_FIELDS = CHANGE_RISK_POLICY_CALENDAR_FIELD_NAMES.freeze

      CHANGE_RISK_NARROW_POLICY_PROPERTY_ALLOWLIST = %w[
        subject description description_html description_text change_type status priority impact risk
        group_id owner_id requester_id planned_start_date planned_end_date department_id
        category sub_category item_category created_at
      ].freeze
      CHANGE_RISK_NARROW_POLICY_PROPERTY_EXCLUDED = %w[
        workspace_id workspace_ids planned_effort change_window_id release_id project_id display_id
        requester_email attachment_present
      ].freeze
      CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES = %w[
        wf_maintenance_window_present wf_blackout_window
      ].freeze
    end
  end
end

# frozen_string_literal: true
module AuditLog
  module Transformers
    module TransformerConstants
      ACTION_CREATE = :create
      ACTION_UPDATE = :update
      ACTION_DESTROY = :destroy

      CHANGE_IGNORE_KEYS = Set.new(%w[updated_at updated_by created_by created_at item_type api_name id custom_fields])
      CHANGE_KEYS_STARTS_WITH = %w[string_uc text_uc]
      CHANGE_KEYS_CONTAINS = %w[password token]
      NONE = 'None'

      DEPARTMENT_FIELD_REQUIRED_STR = 'to mandatory when submitting the form'
      DEPARTMENT_FIELD_NOT_REQUIRED_STR = 'to not mandatory when submitting the form'

      AUTO_UPDATE_ALERT_PREFIX = 'Auto update based on similar incoming alerts was'
      ENABLED = 'enabled'
      NOT_ENABLED = 'not enabled'
      TURNED_OFF = 'turned off'

      PAYLOAD_TYPE_DEPARTMENT = 'itil_department'
      PAYLOAD_TYPE_CATALOG_ITEM = 'catalog_item'
      PAYLOAD_TYPE_DEPARTMENT_FIELD = 'departmentformfield'
      ASSIGNMENT_POLICY = 'assignment_policy'
      PRIORITY_CONFIGS = [:load_score, :skill_score]
      CONFIG_NAMES = { load_score: 'Load', skill_score: 'Skill' }
      ORDINALS = { 0 => 'second', 1 => 'third' }

      # Journey Phase constants
      TRIGGER_JOURNEY_BEGINS = 'JOURNEY_BEGINS'
      TRIGGER_PHASE_COMPLETION = 'PHASE_COMPLETION'
      TRIGGER_TIME_BASED = 'TIME_BASED_TRIGGER'

      ATTRIBUTE_TRIGGER_ON = 'trigger_on'
      ATTRIBUTE_CONDITIONS_ON = 'conditions_on'
      ATTRIBUTE_NAME = 'name'

      CHANGE_KEYS_ADDED = 'added'
      CHANGE_KEYS_REMOVED = 'removed'
      CHANGE_KEYS_MODIFIED = 'modified'

      TIME_VALUE_KEYS = %i[days operator condition time field_label].freeze
      TRIGGER_CONFIG_KEYS = %i[event_type time_value phase_id phase_title].freeze

      OPERATOR_BEFORE = 'before'
      OPERATOR_AFTER = 'after'
      OPERATOR_ON = 'on'

      EMPTY_OPERATOR_IS_EMPTY = 'is_empty'
      EMPTY_OPERATOR_IS_NOT_EMPTY = 'is_not_empty'

      # Logical operator translation key
      # Located in workflow.text_and section of en.yml
      LOGICAL_OPERATOR_AND_TRANSLATION_KEY = 'workflow.text_and'

      # Operator translation key mapping
      # Maps snake_case operator keys to their I18n translation paths in en.yml
      # These are located in the filter_component.operators section
      OPERATOR_TRANSLATION_KEYS = {
        'is' => 'emp_onboarding.filter_component.operators.is',
        'is_not' => 'emp_onboarding.filter_component.operators.is_not',
        'does_not_include' => 'emp_onboarding.filter_component.operators.does_not_include',
        'is_empty' => 'emp_onboarding.filter_component.operators.is_empty',
        'is_not_empty' => 'emp_onboarding.filter_component.operators.is_not_empty',
        'greater_than' => 'emp_onboarding.filter_component.operators.greater_than',
        'less_than' => 'emp_onboarding.filter_component.operators.less_than',
        'greater_than_or_eql' => 'emp_onboarding.filter_component.operators.greater_than_or_eql',
        'less_than_or_eql' => 'emp_onboarding.filter_component.operators.less_than_or_eql',
        'does_not_contain' => 'emp_onboarding.filter_component.operators.does_not_contain',
        'ends_with' => 'emp_onboarding.filter_component.operators.ends_with',
        'starts_with' => 'emp_onboarding.filter_component.operators.starts_with',
        'includes' => 'emp_onboarding.filter_component.operators.includes',
        'contains' => 'emp_onboarding.filter_component.operators.contains'
      }.freeze

      # Journey Stakeholder constants
      STAKEHOLDER_SOURCE_INITIATOR_FORM = 'INITIATOR_FORM'
      STAKEHOLDER_SOURCE_ACTIVITY_FORM = 'ACTIVITY_FORM' # Legacy value, maps to INITIATOR_FORM
      STAKEHOLDER_SOURCE_USER_FIELD = 'USER_FIELD'
      STAKEHOLDER_SOURCE_GROUP = 'GROUP'

      STAKEHOLDER_SOURCE_DISPLAY_INITIATOR_FORM = 'Initiator Form'
      STAKEHOLDER_SOURCE_DISPLAY_ACTIVITY_FORM = 'Activity Form'
      STAKEHOLDER_SOURCE_DISPLAY_USER_FIELD = 'User Field'
      STAKEHOLDER_SOURCE_DISPLAY_GROUP = 'GROUPS'

      DEFAULT_FORM_NAME = 'Initiator form'

      STAKEHOLDER_SOURCE_MAP = {
        STAKEHOLDER_SOURCE_INITIATOR_FORM => STAKEHOLDER_SOURCE_DISPLAY_INITIATOR_FORM,
        STAKEHOLDER_SOURCE_ACTIVITY_FORM => STAKEHOLDER_SOURCE_DISPLAY_ACTIVITY_FORM,
        STAKEHOLDER_SOURCE_USER_FIELD => STAKEHOLDER_SOURCE_DISPLAY_USER_FIELD,
        STAKEHOLDER_SOURCE_GROUP => STAKEHOLDER_SOURCE_DISPLAY_GROUP
      }.freeze

      # Field names
      FIELD_SOURCE = 'source'
      FIELD_FIELD_LABEL = 'field_label'
      FIELD_FIELD_NAME = 'field_name'
      FIELD_FORM_NAME = 'form_name'
      FIELD_FS_USER_FIELD_ID = 'fs_user_field_id'
      FIELD_STAKEHOLDER_ID = 'stakeholder_id'
      FIELD_TITLE = 'title'
      FIELD_STAKEHOLDER_CONFIG = 'stakeholder_config'
      FIELD_MODEL_CHANGES = 'model_changes'
      FIELD_STAKEHOLDERS = 'stakeholders'

      # Ignore keys
      TEMP_STAKEHOLDER_ID = 'temp_stakeholder_id'
      CUSTOM_FIELDS = 'custom_fields'
      UPDATED_BY = 'updated_by'
      JOURNEY_ID = 'journey_id'

      # Journey status constants
      STATUS_PUBLISHED = 'PUBLISHED'
      STATUS_ARCHIVED = 'ARCHIVED'
      STATUS_DISABLED = 'DISABLED'
      STATUS_DRAFT = 'DRAFT'
      STATUS_DELETED = 'DELETED'
      STATUS_DRAFT_WITH_VERSION_BUMP = 'DRAFT_WITH_VERSION_BUMP'

      # Journey status action mappings
      STATUS_ACTION_MAP = {
        STATUS_PUBLISHED => 'published_the_journey',
        STATUS_ARCHIVED => 'deleted_the_journey',
        STATUS_DISABLED => 'deactivated_the_journey',
        STATUS_DRAFT => 'created_draft_version',
        STATUS_DRAFT_WITH_VERSION_BUMP => 'created_draft_version'
      }.freeze

      # Initiator group type constants
      GROUP_TYPE_ALL_AGENTS = 'ALL_AGENTS'
      GROUP_TYPE_AGENT_GROUPS = 'AGENT_GROUPS'
      GROUP_TYPE_AGENT_WORKSPACES = 'AGENT_WORKSPACES'
      GROUP_TYPE_AGENTS_IN_WORKSPACE = 'AGENTS_IN_WORKSPACE'
      GROUP_TYPE_ALL_REQUESTERS = 'ALL_REQUESTERS'
      GROUP_TYPE_REQUESTER_GROUPS = 'REQUESTER_GROUPS'

      # Field property names
      FIELD_PROPERTY_LABEL = 'label'
      FIELD_PROPERTY_REQUIRED = 'required'
      FIELD_PROPERTY_DATA_SOURCE = 'data_source'
      FIELD_PROPERTY_PLACEHOLDER = 'placeholder'
      FIELD_PROPERTY_CHOICES = 'choices'
      FIELD_PROPERTY_CONDITIONS = 'conditions'
      FIELD_PROPERTY_FIELD_OPTIONS = 'field_options'
      FIELD_PROPERTY_FIELDS = 'fields'
      FIELD_PROPERTY_HINT = 'hint'
      FIELD_PROPERTY_DELETE = 'delete'
      FIELD_PROPERTY_CONTENT_NAME = 'content_name'

      # Field type constants
      FIELD_TYPE_ATTACHMENT = 'attachment'
      FIELD_TYPE_DROPDOWN = 'dropdown'
      FIELD_TYPE_RADIO = 'radio'
      FIELD_TYPE_MULTISELECT = 'multiselect'
      FIELD_TYPE_DEPENDENT = 'dependent'
      CUSTOM_RICH_TEXT = 'custom_static_rich_text'

      # Data source display names
      DATA_SOURCE_ALL_USERS = 'All users'
      DATA_SOURCE_AGENTS = 'Agents'

      # Field names
      FIELD_NAME = 'name'
      FIELD_DESCRIPTION = 'description'
      FIELD_STATUS = 'status'
      FIELD_JOURNEY_SETTINGS = 'journey_settings'
      FIELD_JOURNEY_TYPE_ID = 'journey_type_id'

      # Initiator field names
      FIELD_AGENT_GROUP_TYPE = 'agent_group_type'
      FIELD_AGENT_GROUPS = 'agent_groups'
      FIELD_AGENT_GROUP_WORKSPACES = 'agent_group_workspaces'
      FIELD_REQUESTER_GROUP_TYPE = 'requester_group_type'
      FIELD_REQUESTER_GROUPS = 'requester_groups'
      FIELD_ALLOW_INITIATOR_CANCELLATION = 'allow_initiator_cancellation'

      # Activity type constants
      ACTIVITY_TYPE_TASK = 'TASK'
      ACTIVITY_TYPE_TICKET = 'TICKET'
      ACTIVITY_TYPE_SERVICE_REQUEST = 'SERVICE_REQUEST'
      ACTIVITY_TYPE_EMAIL = 'EMAIL'
      ACTIVITY_TYPE_APPROVAL = 'APPROVAL'
      CHILD_ACTIVITIES = 'child_activities'

      # Activity type display mappings
      ACTIVITY_TYPE_MAP = {
        ACTIVITY_TYPE_TASK => 'Create task',
        ACTIVITY_TYPE_TICKET => 'Create ticket',
        ACTIVITY_TYPE_SERVICE_REQUEST => 'Create service request',
        ACTIVITY_TYPE_EMAIL => 'Schedule email',
        ACTIVITY_TYPE_APPROVAL => 'Create Approval'
      }.freeze

      # Activity field names
      FIELD_ACTIVITY_ID = 'activity_id'
      FIELD_PARENT_ACTIVITY_REF_ID = 'parent_activity_ref_id'
      FIELD_IS_CHILD_ACTIVITY = 'is_child_activity'
      FIELD_IS_MANDATORY = 'is_mandatory'
      FIELD_TRIGGER_ON = 'trigger_on'
      FIELD_CONDITIONS_ON = 'conditions_on'
      FIELD_CONFIGURATION = 'configuration'
      FIELD_SERVICE_REQUEST_CONFIG = 'service_request_config'
      FIELD_EMAIL_CONFIG = 'email_config'
      FIELD_TASK_CONFIG = 'task_config'
      FIELD_APPROVAL_CONFIG = 'approval_config'
      FIELD_TYPE = 'type'

      # Task type constants
      TASK_TYPE_FORM = 'FORM'
      TASK_TYPE_SIMPLE = 'SIMPLE'
      TASK_TYPE_PLAIN = 'PLAIN'

      # Condition type constants
      CONDITION_TYPE_MODIFIED = 'modified'
      CONDITION_TYPE_ADDED = 'added'
      CONDITION_TYPE_REMOVED = 'removed'

      # Logical operator
      LOGICAL_OPERATOR_AND = 'and'
      FIELD_OPTIONS_KEYS = %w[hint show_time_field data_source content_name conditions]
    end
  end
end

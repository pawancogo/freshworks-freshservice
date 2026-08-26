# frozen_string_literal: true

module PostIncidentReportsConfigConstants
  # Approval field configuration
  ALLOWED_APPROVAL_KEYS = [:mandatory].freeze
  DEFAULT_APPROVAL_CONFIG = { mandatory: false }.freeze

  # Config structure keys
  APPROVALS_KEY = :approvals
  CONFIG_KEY = :config

  # Allowed top-level request parameters
  ALLOWED_TOP_LEVEL_KEYS = [
    :workspace_id,     # Query parameter
    :format,           # Rails standard
    :controller,       # Rails standard
    :action,           # Rails standard
    :k,                # Authentication
    :id,               # Authentication
    :version,          # API versioning
    :post_incident_reports_config, # Rails resource name when using collection routes
    CONFIG_KEY         # Allow config for both GET and PUT (Rails ignores it on GET)
  ].freeze

  # Validation error messages
  VALIDATION_MESSAGES = {
    config_required: 'is required',
    config_invalid_type: 'must be a hash',
    approvals_required: 'is required',
    approvals_invalid_type: 'must be a hash',
    mandatory_invalid_type: 'must be a boolean',
    workspace_invalid_format: 'must be an integer',
    workspace_not_found: 'workspace does not exist',
    workspace_not_it: 'Post-incident report approvals are only applicable for IT workspaces'
  }.freeze

  # Default config structure
  DEFAULT_CONFIG = {
    APPROVALS_KEY => DEFAULT_APPROVAL_CONFIG
  }.freeze

  # Error field mappings
  ERROR_FIELDS = {
    config: CONFIG_KEY,
    approvals: "#{CONFIG_KEY}.#{APPROVALS_KEY}",
    mandatory: "#{CONFIG_KEY}.#{APPROVALS_KEY}.mandatory"
  }.freeze
end

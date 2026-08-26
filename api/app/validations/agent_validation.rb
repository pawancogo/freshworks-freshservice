class AgentValidation < ApiValidation
  include Gamification::GamificationUtil
  attr_accessor :first_name, :last_name, :phone, :mobile, :email, :custom_fields, :time_zone, :time_format, :language, :occasional, :signature_html,
                :job_title, :id, :scoreboard_level_id, :department_ids, :department_head, :reporting_manager_id, :location_id,
                :description, :address, :external_id, :vip_user, :department_names, :location_name, :license_type, :api_key_enabled, :belongs_to_workspace_ids, :workload_configs, :work_schedule_id

  CHECK_PARAMS_SET_FIELDS = %w(time_zone language occasional role_ids roles custom_fields scoreboard_level_id observer_of license_type workload_configs work_schedule_id).freeze
  WORKLOAD_CONFIG_FIELDS = %w(load_limit module_name).freeze

  validates :first_name, required: true, if: -> { id ? first_name : true }
  validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: User::FRESHID_V2_FIELD_MAX_LENGTH }, if: -> { Account.current.freshid_org_v2_enabled? }
  validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { Account.current.freshid_org_v2_enabled? }
  validates :job_title, :phone, :mobile, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { Account.current.freshid_org_v2_enabled? }
  validates :job_title, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: User::FRESHID_V2_FIELD_MAX_LENGTH }, if: -> { Account.current.freshid_org_v2_enabled? }
  validates :phone, :mobile, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: User::FRESHID_V2_PHONE_MAX_LENGTH }, if: -> { Account.current.freshid_org_v2_enabled? }
  validates :email, data_type: { rules: String, required: true }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :language, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'language', feature: :multi_language } }, unless: :multi_language_enabled?
  validates :time_zone, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field, message_options: { attribute: 'time_zone', feature: :multi_timezone } }, unless: :multi_timezone_enabled?
  validates :scoreboard_level_id, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'scoreboard_level_id', feature: :gamification } }, unless: -> { gamification_feature?(Account.current) }
  validates :external_id, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :vip_user, :api_key_enabled, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  validates :language, custom_inclusion: { in: ContactConstants::LANGUAGES }
  validates :time_zone, custom_inclusion: { in: ContactConstants::TIMEZONES }
  validates :time_format, data_type: { rules: String }, custom_inclusion: { in: FsTimeFormat::TIME_FORMATS.values }
  validates :occasional, data_type: { rules: 'Boolean' }
  validates :license_type, custom_absence: { message: :license_type_unsupported, code: :inaccessible_field }, unless: -> { Account.current.business_agent_type_addon? }
  validates :license_type, custom_inclusion: { in: Agent::LICENSE_TYPE_REVERSE_MAPPING.keys, allow_nil: false, required: false }, if: -> { Account.current.business_agent_type_addon? }
  validates :department_ids,  data_type: { rules: Array, required: false }
  validates :department_names,  data_type: { rules: Array, allow_nil: true }
  validates :department_head, data_type: { rules: 'Boolean',  ignore_string: :allow_string_param }
  validates :reporting_manager_id, data_type: { rules: Integer, allow_nil: true}
  validates :location_id, data_type: {rules: Integer, allow_nil: true}
  validates :location_name, data_type: {rules: String, allow_nil: true}
  validates :signature_html, data_type: { rules: String, allow_nil: true }
  validates :description, data_type: { rules: String, allow_nil: true }
  validates :address, { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }}
  validates :scoreboard_level_id, inclusion: { in: 1..(ScoreboardLevel::LEVELS_SEED_DATA.length), message: "The scoreboard level should be between 1 to #{ ScoreboardLevel::LEVELS_SEED_DATA.length }" }, allow_nil: true
  validates :belongs_to_workspace_ids, data_type: { rules: Array, required: false }
  validate  :check_agent_limit, if: -> { should_check_limit? || new_it_agent? }
  validate :check_business_agent_limit, if: -> { new_business_team_addon_agent? }
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { Account.current.contact_form.all_custom_non_dropdown_fields },
    required_attribute: :required_for_admin,  # need to change here for added fields
    ignore_string: :allow_string_param
  }}
  validates :workload_configs, { data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: Hash }, hash: {
    module_name: { data_type: { rules: String, allow_nil: false, required: true}, custom_inclusion: { in: UserLoadConfig::MODULE_TYPES_SUPPORTED } },
    load_limit: { data_type: { rules: Integer, allow_nil: false, required: true}, custom_numericality: { only_integer: true, allow_nil: false, greater_than: 0, less_than_or_equal_to: AgentConstants::LOAD_LIMIT_MAX_VALUE } }
  } } }
  validates :work_schedule_id, data_type: { rules: Integer, allow_nil: false }, if: -> { Account.current.route_iq_enabled? && @work_schedule_id_set }
  validate :check_occasional_for_business_agent, if: -> { Account.current.business_agent_type_addon? }
  validate :validate_self_license_type_update, if: -> { Account.current.business_agent_type_addon? }
  validate :business_agent_can_not_assinged_account_level_role, if: -> { Account.current.business_agent_type_addon? }
  validate :validate_workload_config_params, if: -> { Account.current.route_iq_enabled? }

  def initialize(request_params, item = nil, allow_string_param = false)
    @previous_occasional = item.nil? || item.occasional
    @agent = item
    request_params[:occasional] = request_params[:occasional].eql? true if item.nil?
    user = item.user if item
    fill_custom_fields(request_params, item.user.custom_field) if item && item.user.custom_field.present?
    super(request_params, user, allow_string_param)
  end

  def should_check_limit?
    return false if new_business_team_addon_agent?
    # if occasional param set
    # if previously occasional
    # if currently full time
    @occasional_set && @previous_occasional && @occasional == false
  end

  def check_agent_limit
    agent_limit_reached, agent_limit = ApiUserHelper.agent_limit_reached?

    errors.add(:occasional, :max_agents_reached, max_count: agent_limit, code: :incompatible_value) if agent_limit_reached
  end

  def check_business_agent_limit
    return unless ApiUserHelper.business_agent_limit_reached?

    errors.add(:license_type, :max_business_agent_reached, max_count: Account.current.subscribed_business_agent_licenses, code: :incompatible_value)
  end

  def new_business_team_addon_agent?
    return false if Account.current.esm_cloud_type?
    if @agent.nil?
      Agent::LICENSE_TYPE_REVERSE_MAPPING[license_type] == :business_agent
    else
      converted_to_business_agent?
    end
  end

  def converted_to_business_agent?
    return false unless @agent
    @agent.license_type == 'it_agent' && Agent::LICENSE_TYPE_REVERSE_MAPPING[license_type] == :business_agent
  end

  def new_it_agent?
    converted_to_it_agent? && !@agent.occasional?
  end

  def converted_to_it_agent?
    return false unless @agent
    @agent.license_type == 'business_agent' && Agent::LICENSE_TYPE_REVERSE_MAPPING[license_type] == :it_agent
  end

  def agent_assignability_enabled?
    Account.current.features_included?(:agent_assignability)
  end

  def multi_language_enabled?
    Account.current.features_included?(:multi_language)
  end

  def multi_timezone_enabled?
    Account.current.features_included?(:multi_timezone)
  end

  def check_occasional_for_business_agent
    final_occasional = @occasional_set ? occasional : @agent&.occasional || false
    final_license_type = @license_type_set ? license_type : @agent&.wrapped_license_type || Agent::LICENSE_TYPE_MAPPING[:it_agent]
    error_obj = { message: :invalid_occasional_value_for_business_operation, code: :invalid_value }
    errors.add(:occasional, error_obj) if final_license_type.eql?(Agent::LICENSE_TYPE_MAPPING[:business_agent]) && final_occasional.eql?(true)
  end

  def validate_self_license_type_update
    return unless license_type.present? && id && User.current.id == id
    license_type_updated = !@agent.wrapped_license_type.eql?(license_type)
    error_obj = {message: :own_license_type_update_error, code: :inaccessible_field }
    errors.add(:license_type, error_obj) if license_type_updated
  end

  def business_agent_can_not_assinged_account_level_role
    final_license_type = @license_type_set ? license_type : @agent&.wrapped_license_type || Agent::LICENSE_TYPE_MAPPING[:it_agent]
    return unless final_license_type.eql?(Agent::LICENSE_TYPE_MAPPING[:business_agent]) && @roles.present?
    global_role_present = @roles.map.any? { |role| role["workspace_id"] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    error_obj = {message: :account_level_role_error_on_business_agent, code: :invalid_value }
    errors.add(:roles, error_obj) if global_role_present
  end

  def validate_workload_config_params
    return unless @workload_configs
    @workload_configs.each do |config|
      config_keys = config.keys
      unless (config_keys.length == WORKLOAD_CONFIG_FIELDS.length) && (WORKLOAD_CONFIG_FIELDS.all? { |key| config_keys.include?(key) })
        errors.add(:workload_configs, {message: :invalid_hash_keys, valid_keys: WORKLOAD_CONFIG_FIELDS })
        break
      end
    end
  end
end

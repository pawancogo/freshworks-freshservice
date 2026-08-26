class BusinessRule < ApplicationRecord
  include BusinessRules::Constants
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include InstanceConfiguration::Publisher

  self.primary_key = :id
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  handle_record_not_unique(index: 'index_business_rules_mapping_accid_modtype_name', message: { name: :taken })

  xss_sanitize  only: [:name, :description], plain_sanitizer: [:name, :description]

  scope :order_by_position, -> { order(:position) }
  scope :by_module, lambda { |module_type| where(module_type: MODULE_TYPE[module_type] ) }
  scope :by_module_id, lambda { |mod_id| where(module_type: mod_id ) }
  scope :by_status, lambda { |status| where(state: STATE[status] ) }
  scope :by_user, lambda { |status| where(user_type: USER_TYPE[status] ) }
  scope :with_form_flags, ->(mask) {
    where("flags & :mask = :mask", mask: mask)
  }
  validates_presence_of :name, message: I18n.t('change_lifecycle.validation_error_message', field_label: I18n.t('js_translations.business_rules.rule_name'))

  MODULE_TYPES.each do |module_name|
    scope ("#{module_name}_rules_count"), lambda { where(module_type: MODULE_TYPE[module_name.to_sym], state: STATE[:active], rule_type:RULE_TYPE[:both] ).count(:id) }
  end

  validate :max_active_rules, unless: :service_request?
  validate :max_service_request_rules, if: :service_request?
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  validate :invalid_rule_config, if: :invalidate_sr_ws_id?

  alias_attribute :title, :name

  attr_accessor :sandbox_data

  before_save :set_position

  publish_instance_config

  def set_position
    self.position ||= Workspace.current.ws_business_rules.by_module(MODULE_TYPE_BY_KEY[module_type]).maximum(:position).to_i + 1
  end

  def reversible?
    flag_set?(FLAGS[:is_reversible])
  end

  def validation?
    flag_set?(FLAGS[:is_validation])
  end

  def active?
    state == STATE[:active]
  end

  def condition_data
    rule_data['condition_data']
  end

  def action_data
    rule_data['action_data']
  end

  # Sandbox data is getting dumped as string, so even after type_cast the JSON column wont be converted to JSON
  # In regular ActiveRecord Dump it will be dumped as JSON after type cast
  # To handle sandbox data dump, added the reader for JSON column to do JSON parse
  def rule_data
    data = read_attribute(:rule_data)
    data.is_a?(String) ? JSON.parse(data) : data
  end

  def associated_item
    return unless module_type.eql?(MODULE_TYPE[:service_request])
    workspace.catalog_items.find_by(id: item_id)
  end

  def extract_restricted_user_fields_from_bs_rule
    condition_array = condition_data['any'] || condition_data['all'] || []
    restricted_private_fields = Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields
    restricted_placeholder_fields = restricted_private_fields.map(&:name)
    user_fields_in_con = condition_array.map { |condition| condition['name'] }
    user_fields_in_con.select { |field_name| restricted_placeholder_fields.include?(field_name) }.uniq
  end

  def imc_configuration_name
    configuration_name
  end

  def imc_skip_pushing_instance_config?
    module_type_key = MODULE_TYPE_BY_KEY[module_type]
    is_problem_br = Account.current.itsm_problem_business_rule? && module_type_key == :problem
    is_task_br = Account.current.itsm_task_business_rule? && [:ticket_task, :change_task, :problem_task].include?(module_type_key)
    !(is_problem_br || is_task_br)
  end

  private

  def flag_set?(flag)
    return ((self.flags & flag) == flag)
  end

  def max_limit
    br_limit_redis_value = BaseRedis.get_key(Redis::RedisKeys::BUSINESS_RULES_MAX_LIMIT % {account_id: Account.current.id})
    br_limit_redis_value.blank? ? MAX_ACTIVE_RULES : br_limit_redis_value.to_i
  end

  def max_sr_limit
    br_limit_redis_value = BaseRedis.get_key(Redis::RedisKeys::BUSINESS_RULES_MAX_SR_LIMIT % {account_id: Account.current.id, item_id: item_id})
    br_limit_redis_value.blank? ? MAX_ACTIVE_SR_RULES : br_limit_redis_value.to_i
  end

  def max_active_rules
    return if changes['state'].eql?([STATE[:active], STATE[:inactive]]) || (!new_record? && active?)
    total_count = max_limit
    if Workspace.current.present?
      if Workspace.current.global_workspace?
        ws_max_count = Account.current.business_rules.by_module_id(module_type).by_status(:active).where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).group(:workspace_id).count.values.max.to_i
        br_count = Workspace.current.ws_business_rules.by_module_id(module_type).by_status(:active).size + ws_max_count
      else
        br_count = Workspace.current.business_rules.by_module_id(module_type).by_status(:active).size
      end
    else
      br_count = Account.current.business_rules.by_module_id(module_type).by_status(:active).size
    end
    errors.add(:base, I18n.t('js_translations.business_rules.validation_error.max_limit', num: total_count, type: I18n.t('js_translations.business_rules.active_rules'))) if br_count >= total_count;
  end

  def max_service_request_rules
    return if changes['state'].eql?([STATE[:active], STATE[:inactive]]) || (!new_record? && active?)
    total_count = max_sr_limit
    br_count = Workspace.current.business_rules.by_module_id(MODULE_TYPE[:service_request]).where(item_id: item_id).by_status(:active).size
    errors.add(:base, I18n.t('js_translations.business_rules.validation_error.max_limit', num: total_count, type: I18n.t('js_translations.business_rules.active_rules'))) if br_count >= total_count;
  end

  def invalid_rule_config
    errors.add(:base, I18n.t('js_translations.business_rules.validation_error.invalid_workspace'))
  end

  def invalidate_sr_ws_id?
    service_request? && workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def service_request?
    module_type.eql?(MODULE_TYPE[:service_request])
  end

  def config_module_type
    "#{MODULE_TYPE_BY_KEY[module_type].to_s.camelize}BusinessRuleConfiguration".to_sym
  end

  def api_name_scoper
    Account.current.business_rules.where(workspace_id: workspace_id, module_type: module_type)
  end
end

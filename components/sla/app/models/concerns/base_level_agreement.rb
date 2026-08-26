# frozen_string_literal: true
module BaseLevelAgreement
  extend ActiveSupport::Concern
  include BaseLevelAgreement::NotifyHelper

  included do
    include ::UtilityConcerns::CentralService
    self.table_name = 'sla_policies'
    self.primary_key = :id

    serialize :escalations, Hash
    serialize :conditions, Hash

    validates :name, presence: true
    validates :account, presence: true
    validate :check_limit, on: :create

    before_save :standardize_and_validate

    belongs_to_account

    attr_accessor :datatype, :skip_new_format_callbacks
    xss_sanitize only: [:name, :description]

    scope :rule_based, -> { where(is_default: false).order(:position) }
    scope :default, -> { where(is_default: true) }
    scope :non_default, -> { where(is_default: false) }

    scope :active, -> { where(active: true, deleted: false) }
    scope :inactive, -> { where(active: false, deleted: false) }

    scope :all_policies, -> { where(deleted: false).order('is_default, position') }
    alias_attribute :condition_data, :conditions

    self::ESCALATION_LEVELS_OPTIONS = self::ESCALATION_LEVELS.map { |i| i[1] }
    self::ESCALATION_LEVELS_MAX = self::ESCALATION_LEVELS_OPTIONS.last


  end

  POLICY_TYPE_SLA = 0
  POLICY_TYPE_OLA = 1
  USER_PLACE_HOLDER = { agent_assigned: 0,
                        reporting_manager: -1,
                        agent_assigned_in_parent_entity: -2,
                        reporting_manager_of_agent_assigned_in_parent_entity: -3 }.freeze

  LOOKUP_CLASS_MAPPER = {
    group_id: :Group,
    department_id: :"Itil::Department",
    source: :"Helpdesk::TicketSource",
    requested_parent_catalog_category: :"Catalog::Category",
    requested_parent_catalog_item: :"Catalog::Item",
    email: :User,
    responder_id: :User,
    agent_id: :User,
    status: :"Helpdesk::TicketStatus",
    departments: :"Itil::Department",
    locations: :"Cmdb::Location",
    reporting_manager_id: :User,
    owner_id: :User,
    all_users: :User,
    requesters: :User,
    agents: :User,
    assets: :"Cmdb::ConfigItem",
    vendors: :"Itil::Vendor",
    workspace_id: :Workspace
  }

  MAX_LIMIT = 500

  def standardize_and_validate
    standardize_escalations(escalations) if escalations_changed?
    standardize_conditions if conditions_changed? && !cond_v2? && !skip_new_format_callbacks
    unless validate_conditions?
      throw(:abort)
    end
  end

  def can_be_activated?
    activate_rule = !(conditions.blank? || is_default)
    activate_rule && (Workspace.current.try(:display_id) == workspace_id)
  end

  def soft_delete
    self.deleted = true
    self.name = name + Time.zone.now.to_s
    remove_configuration
    self.api_name = nil
    save!
  end

  def cond_v2?
    true
  end

  # For API V2
  def fetch_conditions
    local_cond = conditions
    local_cond = local_cond.to_h if local_cond.respond_to?(:to_h)
    local_cond.each_with_object({}) do |(key, val), conditions_hash|
      cond_key = key.to_sym
      if cond_key == :category
        val['nested_rules'].each { |obj| conditions_hash[obj['name']] = obj['value'] } if val['nested_rules'].present?
        conditions_hash[cond_key] = val['value']
      elsif cond_key == :requested_parent_catalog_item
        conditions_hash[:service_items] = val['ids']
      elsif cond_key == :requested_parent_catalog_category
        conditions_hash[:service_categories] = val
      else
        conditions_hash[cond_key] = val
      end
    end
  end

  # For API V2
  def fetch_escalations
    local_escalation = escalations
    local_escalation = local_escalation.to_h if local_escalation.respond_to?(:to_h)
    local_escalation.each_with_object({}) do |(type_key, type_val), escalations_hash|
      next if type_val.blank?
      escalations_hash[type_key] = [] if type_key.to_sym == :resolution
      type_val.each do |level_key, level_val|
        level_val_hash = {}
        level_val_hash[:level] = level_key
        api_escalations_response(level_val, level_val_hash)
        (type_key.to_sym == :resolution) ? escalations_hash[type_key].push(level_val_hash) : (escalations_hash[type_key] = level_val_hash)
      end
    end
  end

  def matches?(evaluate_on)
    return false if va_conditions.empty?
    return v2_matches?(evaluate_on) if cond_v2?
    va_conditions.all? do |c|
      c.matches(evaluate_on)
    end && (!evaluate_on.service_request? || @item_va_conditions.empty? ||
      (account.features_included?(:service_catalog) ? @item_va_conditions.any? do |c|
        c.matches(evaluate_on)
      end : true))
  end

  private

  def v2_matches?(evaluate_on)
    return false if va_conditions.empty?
    match_type = va_conditions.keys.first
    BaseLevelAgreement::NestedCondition.new(evaluate_on, match_type.to_sym).process_block(va_conditions[match_type])
  end

  def sanitize_conditions(sl_conditions)
    sl_conditions.each do |_match_type, conditions|
      conditions.each do |condition|
        condition['value'] = condition['value'].force_encoding(Encoding::UTF_8) if condition.dig('value').present? && condition.dig('value').is_a?(String)
      end
    end
    sl_conditions.deep_symbolize_keys
  end

  def va_conditions
    return sanitize_conditions(conditions) if cond_v2?
    # Post BH enhancement GA, we can remove deserialize
    @va_conditions ||= deserialize_conditions
  end

  def deserialize_conditions
    to_return = []
    @item_va_conditions = []
    conditions.each_pair do |k, v|
      if k == 'requested_parent_catalog_item'
        @item_va_conditions << (RuleEngine::Condition.new({ name: k, value: v[:ids], operator: 'in' }, account))
      elsif k == 'requested_parent_catalog_category'
        @item_va_conditions << (RuleEngine::Condition.new({ name: k, value: v, operator: 'in' }, account))
      elsif k == 'category'
        to_return << (RuleEngine::Condition.new({ name: k, value: v[:value], operator: 'is', nested_rules: v[:nested_rules] }, account))
      else
        to_return << (RuleEngine::Condition.new({ name: k, value: v, operator: 'in' }, account))
      end
    end if conditions
    to_return
  end

  def escalation_enabled?(ticket)
    sla_details.find_by(priority: ticket.priority).escalation_enabled?
  end

  def escalate_to_agents(escalatable, escalation, type, due_by)
    if escalation[:time].seconds.since(escalatable.safe_send(due_by)) <= Time.zone.now
      agents_id = calculate_agents_to_be_notified(escalation, escalatable)
      if agents_id.present? && (agents = account.users.technicians.visible.where(id: agents_id)).present?
        send_email_to_agents(agents, escalation, type, escalatable)
      end
      return true
    end
    false
  end

  def send_email_to_agents(agents, escalation, type, escalatable)
    # This function should be overridden by individual level agreement models as per their needs
  end

  def standardize_escalations (arg)
    # This function should be overridden by individual level agreement models as per their needs
  end

  def standardize_conditions
    conditions.each_pair do |k, v|
      v.blank? ? (conditions.delete k) : standardize_cond_values(k, v)
    end
  end

  def standardize_cond_values(key, value)
    return if (datatype || {})[key] == 'text'
    if key == 'requested_parent_catalog_item'
      conditions[key][:ids] = value[:ids].map(&:to_i)
    else
      conditions[key] = value.map(&:to_i)
    end
  end

  def validate_conditions?
    !active || (conditions.present? || is_default)
  end
end

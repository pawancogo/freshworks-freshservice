# frozen_string_literal: true

class Helpdesk::OlaPolicy < ApplicationRecord
  include ::OlaPolicy::Constants
  include Workspace::ModelMethods
  include BaseLevelAgreement
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  default_scope -> { where(policy_type: BaseLevelAgreement::POLICY_TYPE_OLA) }

  concerned_with :central_v2_methods
  include ::Helpdesk::OlaPolicy::CentralV2Methods

  has_many :ola_details, class_name: 'Helpdesk::OlaDetail', foreign_key: 'sla_policy_id', dependent: :destroy, inverse_of: :ola_policy
  accepts_nested_attributes_for :ola_details
  before_save :ola_detail_changes
  attr_accessor :reorder_position

  central_publishable central_target: :ola_policy, blueprint: OlaPolicyBlueprint
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  acts_as_list scope: [:account_id, :policy_type, :workspace_id] # need to clean this up - Mohana

  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :ola_policies

  alias_attribute :title, :name

  scope :by_parent_entity_type, -> (parent_entity) {
    where(parent_entity: parent_entity)
  }

  def escalation_enabled?(task)
    task.ola_policy.ola_details.first.escalation_enabled?
  end

  def api_escalations_response(level_val, level_val_hash)
    level_val.each do |prop_key, prop_val|
      if prop_key.to_sym == :time
        fill_escalation_time_value_for_api_response(prop_val, level_val_hash)
      elsif [:agents_id].include? prop_key.to_sym
        fill_agents_value_for_api_response(prop_val, level_val_hash)
      elsif [:ag_list].include? prop_key.to_sym
        fill_groups_value_for_api_response(prop_val, level_val_hash)
      end
    end
  end

  def fill_agents_value_for_api_response(agent_ids, level_val_hash)
    fill_agents_value_for_api_response_set_agent(agent_ids, level_val_hash)
    level_val_hash[API_INDEX_KEY_MAPPING[:agents_id]].push({ id: USER_PLACE_HOLDER[:reporting_manager], name: I18n.t('user.reporting_manager') }) if agent_ids.include? USER_PLACE_HOLDER[:reporting_manager]
    level_val_hash[API_INDEX_KEY_MAPPING[:agents_id]].push({ id: USER_PLACE_HOLDER[:agent_assigned], name: I18n.t('js_translations.ola_policy.assigned_agent') }) if agent_ids.include? USER_PLACE_HOLDER[:agent_assigned]
    level_val_hash[API_INDEX_KEY_MAPPING[:agents_id]].push({ id: USER_PLACE_HOLDER[:agent_assigned_in_parent_entity], name: I18n.t('js_translations.ola_policy.agent_assigned_in_parent_entity', entity: I18n.t('js_translations.workflow_apps.' + parent_entity_key_to_value_mapper)) }) if agent_ids.include? USER_PLACE_HOLDER[:agent_assigned_in_parent_entity]
    level_val_hash[API_INDEX_KEY_MAPPING[:agents_id]].push({ id: USER_PLACE_HOLDER[:reporting_manager_of_agent_assigned_in_parent_entity], name: I18n.t('js_translations.ola_policy.reporting_manager_of_agent_assigned_in_parent_entity', entity: I18n.t('js_translations.workflow_apps.' + parent_entity_key_to_value_mapper)) }) if agent_ids.include? USER_PLACE_HOLDER[:reporting_manager_of_agent_assigned_in_parent_entity]
  end

  def fill_agents_value_for_api_response_set_agent(agent_ids, level_val_hash)
    level_val_hash[API_INDEX_KEY_MAPPING[:agents_id]] = Account.current.users.technicians.visible.where(id: agent_ids - [USER_PLACE_HOLDER[:reporting_manager], USER_PLACE_HOLDER[:agent_assigned]]).collect { |agent| { id: agent.id, name: agent.name } }
  end

  def fill_groups_value_for_api_response(group_ids, level_val_hash)
    filtered_cached_groups = Account.current.groups_from_cache.select { |cached_group| group_ids.include? cached_group.id }
    level_val_hash[API_INDEX_KEY_MAPPING[:ag_list]] = filtered_cached_groups.collect { |filtered_group| { id: filtered_group.id, name: filtered_group.name } }
  end

  def fill_escalation_time_value_for_api_response(time_value, level_val_hash)
    case
    when time_value > 0
      level_val_hash[:escalation_when] = 'after'
    when time_value < 0
      level_val_hash[:escalation_when] = 'before'
    else
      level_val_hash[:escalation_when] = 'immediately'
    end
    level_val_hash[API_INDEX_KEY_MAPPING[:time]] = time_value.to_i.abs
  end

  def parent_entity_key_to_value_mapper
    PARENT_ENTITY_KEY_TO_VALUE_MAP[parent_entity]
  end

  def can_default_policy_be_disabled?
    Account.current.ola_policies.active.where(parent_entity: parent_entity, is_default: false).exists?
  end

  def  ola_detail_changes
    @central_changes ||= {}
    @central_changes[:ola_detail_changes] ||= {}
    @central_changes[:ola_detail_changes] = ola_details.first.changes.except('account_id', 'name', 'priority') if ola_details.first&.changes.present?
  end

  def collect_model_changes_v2
    super()
    @central_changes = @central_changes.slice(:ola_detail_changes, :name, :description, :parent_entity, :conditions, :escalations, :position, :active)
    @central_changes[:position] = reorder_position if reorder_position.present?
    @central_changes.deep_symbolize_keys!
  end

  def escalate_resolution_overdue(task)
    unless escalation_enabled?(task) && escalations.key?(:resolution) && escalations[:resolution].present?
      update_task_to_maximum_possible_escalation_level(task) if task.due_date.to_fs(:db) <= Time.zone.now.to_fs(:db)
      return
    end
    update_escalation_with_levels_on_task_and_notify_listeners(task)
  end

  # For reorder we are doing sneaky save, so we are calling explicitly
  def push_reorder_changes_to_central
    collect_model_changes_v2
    push_to_central_v2
  end

  private

  def update_escalation_with_levels_on_task_and_notify_listeners(task)
    ((task.escalation_level + 1)..ESCALATION_LEVELS_MAX).each do |unescalated_level|
      resolution_escalation_details = escalations.key?(:resolution) && escalations[:resolution][unescalated_level]
      if resolution_escalation_details.blank?
        update_task_to_maximum_possible_escalation_level(task)
        break
      end
      escalated_to_agents = escalate_to_agents(task, resolution_escalation_details, EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION, :due_by)
      escalated_to_agents ? ((unescalated_level == ESCALATION_LEVELS_MAX) ? update_task_to_maximum_possible_escalation_level(task) : task.update_ola_escalation_values(nil, unescalated_level)) : break
    end
  end

  def update_task_to_maximum_possible_escalation_level(task)
    task.update_ola_escalation_values(true, ESCALATION_LEVELS_MAX)
  end

  def send_email_to_agents(agents, resolution_escalation_details, type, task)
    Itil::Notifier.notify_agents_for_task_ola_resolution_overdue(task, agents)
  end

  def calculate_agents_from_agent_list(escalation, task)
    agents_id = super(escalation, task)
    parent_module = task.taskable

    if escalation.is_a?(Hash) && escalation[:agents_id].is_a?(Array)
      escalation[:agents_id].each do |agent|
        case agent
        when USER_PLACE_HOLDER[:agent_assigned_in_parent_entity]
          agents_id << parent_module.responder&.id
        when USER_PLACE_HOLDER[:reporting_manager_of_agent_assigned_in_parent_entity]
          agents_id << parent_module.responder&.reporting_manager_id
        end
      end
    end

    (agents_id - [USER_PLACE_HOLDER[:agent_assigned_in_parent_entity], USER_PLACE_HOLDER[:reporting_manager_of_agent_assigned_in_parent_entity]]).compact
  end

  def config_module_type
    "#{OlaPolicy::Constants::PARENT_ENTITY_KEY_TO_VALUE_MAP[parent_entity].capitalize}OlaPolicyConfiguration".to_sym
  end

  def api_name_scoper
    Account.current.ola_policies.where(workspace_id: workspace_id, parent_entity: parent_entity)
  end

  def check_limit
    return if Workspace.current.ola_policies.all_policies.where(parent_entity: parent_entity).count <= OlaPolicy::Constants::MAX_OLA_POLICY_PER_MODULE
    errors.add(:base, I18n.t(:'maximum_limit_msg', mod: I18n.t('ola_policy.helpcard.title_2')))
    throw(:abort)
  end
end

# frozen_string_literal: true
class OlaDelegator < BaseDelegator
  def initialize(delegator_params, item, controller_action)
    super(item)
    initiate_instance_vars(controller_action, delegator_params)
    calculate_unique_agent_and_group_ids_in_request_params
    calculate_invalid_groups_data
    calculate_invalid_agents_data
  end

  validate :activation_param, if: -> { @active_param == false }
  validate :check_limit, if: -> { @controller_action == :create }
  validate :name_uniqueness, if: -> { @controller_action == :create || @controller_action == :update }

  def sanitize_escalations_params_for_invalid_agent_and_group_data
    escalations_array = get_escalations_array
    escalations_array.each do |escalation_info|
      escalation_info.each do |_level, escalation_data|
        escalation_data[:ag_list] -= @invalid_group_ids if escalation_data[:ag_list].present? && @invalid_group_ids.present?
        escalation_data[:agents_id] -= @invalid_agent_ids if escalation_data[:agents_id].present? && @invalid_agent_ids.present?
      end
    end
  end

  private

  def initiate_instance_vars(controller_action, delegator_params)
    @controller_action = controller_action
    @escalation_params = delegator_params[:escalation]
    @active_param = delegator_params[:active]
    @updated_name = delegator_params[:name]
    @agent_group_ids = []
    @agent_ids = []
  end

  def calculate_unique_agent_and_group_ids_in_request_params
    escalations_array = get_escalations_array
    escalations_array.each do |escalation_info|
      escalation_info.each do |_level, escalation_data|
        @agent_group_ids += (escalation_data[:ag_list] || [])
        @agent_ids += (escalation_data[:agents_id] || [])
      end
    end
    @agent_group_ids.uniq!
    @agent_ids.uniq!
    remove_generic_agent_ids
  end

  def calculate_invalid_groups_data
    return if @agent_group_ids.empty?
    db_group_ids = Account.current.groups_from_cache.collect { |group| group.id }
    @invalid_group_ids = @agent_group_ids - db_group_ids
  end

  def calculate_invalid_agents_data
    return if @agent_ids.empty?
    db_agent_ids = Account.current.users.technicians.visible.where(id: @agent_ids).ids
    @invalid_agent_ids = @agent_ids - db_agent_ids
  end

  def pruning_for_invalid_group_and_agents_possible?
    @controller_action == :update && escalations.present? && ParamsHelper.hash_like?(escalations[:resolution])
  end

  def get_escalations_array
    escalations_array = []
    escalations_array << @escalation_params[:resolution] if @escalation_params.present?
    escalations_array << escalations[:resolution] if pruning_for_invalid_group_and_agents_possible?
    escalations_array
  end

  def remove_generic_agent_ids
    BaseLevelAgreement::USER_PLACE_HOLDER.values.each { |value_id| @agent_ids.delete(value_id) }
  end

  def check_limit
    return if Workspace.current.ola_policies.all_policies.where(parent_entity: parent_entity).count < OlaPolicy::Constants::MAX_OLA_POLICY_PER_MODULE
    errors.add(:ola_policy, message: :ola_maximum_limit_reached, parent_module_name: OlaPolicy::Constants::PARENT_ENTITY_KEY_TO_VALUE_MAP[parent_entity], code: parent_entity)
  end

  def activation_param
    errors.add(:active, message: :ola_deactivation_error, task_policy_type_name: "#{OlaPolicy::Constants::PARENT_ENTITY_KEY_TO_VALUE_MAP[parent_entity]} task OLA") if @controller_action == :update &&
      is_default &&
      Account.current.ola_policies.all_policies.rule_based.active.where(parent_entity: parent_entity).exists?
  end

  def name_uniqueness
    return if @updated_name.blank?
    errors.add(:base, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: @updated_name.strip)) if Workspace.bound_identifier.safe_send('ola_policies').all_policies.where(parent_entity: parent_entity).where.not(id: id).exists?(name: @updated_name.strip)
  end
end

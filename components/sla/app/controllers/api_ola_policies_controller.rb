# frozen_string_literal: true
class ApiOlaPoliciesController < ApiApplicationController
  include OlaPolicy::Constants
  include DefaultLocaleConcern
  include BusinessRules::FilterComponentHelper

  skip_before_action :load_object
  before_action :verify_reorder_params, :delegator_verification_of_reorder_params, only: [:reorder]
  before_action :load_object, only: [:show, :update, :destroy, :load_meta_data_for_ola]
  before_action :initialize_modules, only: [:filter_component_source_data]
  before_action only: [:create] do |c|
    c.requires_feature :customer_olas
  end
  before_action :delegator_validation, only: [:create, :update]

  def index
    super
    render_ola_policy_json(@items, :ola_list_view)
  end

  def show
    render_ola_policy_json(@item, :ola_full_view)
  end

  def create
    @item.ola_details.build(@ola_details)
    run_in_transaction { @item.save }
  end

  def update
    prepare_update_params
    run_in_transaction { @item.update(params[nscname]) }
  end

  def destroy
    is_default_policy = @item.is_default
    unless is_default_policy
      if (@item.soft_delete rescue false)
        render_view(OlaPolicyBlueprint, @item, 204)
      else
        render_errors(@item.errors, { code: :unprocessible_entity })
      end
    else
      render '/response', status: :method_not_allowed
    end
  end

  def reorder
    reorderlist = params[nscname][:reorderlist]
    initial_list = params[nscname][:initial_items_position]
    map_of_id_to_ola_policy_object = scoper.index_by { |ola_policy| ola_policy.id }
    @is_transaction_errored = false
    Helpdesk::OlaPolicy.transaction do
      reorderlist.each do |id, new_position|
        ola_policy = map_of_id_to_ola_policy_object[id.to_i]
        update_ola_policy_position(ola_policy, new_position, initial_list[id])
      end
    end
    # This param will have policy ids, that are changed by the user.
    params[nscname][:reordered_items].each do |policy_id|
      ola_policy = map_of_id_to_ola_policy_object[policy_id]
      ola_policy.push_reorder_changes_to_central if ola_policy.reorder_position
    end
    render_ola_policy_json(scoper, :ola_list_view) unless @is_transaction_errored
  end

  def load_meta_data_for_ola
    load_meta_data
    task_agent_fields
    @response_data = @meta_data
    render '/response'
  end

  def validate_filter_params(additional_fields = [])
    additional_fields = [:workspace_id]
    super(additional_fields)
  end

  private

  def task_agent_fields
    agent_ids = []
    condition_array = @item.condition_data['any'] || @item.condition_data['all'] || []
    condition_array.each { |con| agent_ids.push(*con['value']) if con['name'].eql?('owner_id') }
    @meta_data[:meta].merge!({ owner_id: current_account.agents.where(user_id: agent_ids).pluck(:user_id, :name).to_h }) if agent_ids.present?
  end

  def paginate_items(items)
    params[:per_page].present? ? super(items) : items
  end

  def render_ola_policy_json(item, view, status = 200)
    view_options = (view == :ola_list_view) ? { view: view, root: :ola_policies } : { view: view, root: :ola_policy }
    render_view(OlaPolicyBlueprint, item, status, view_options)
  end

  def initialize_modules
    parent_module_name = params[:modules].first
    task_module_name = "#{parent_module_name}_task_form"
    @modules = [parent_module_name, task_module_name]
    add_msp_modules(@modules)
    @label_hash = @modules.each_with_object({}) do |module_name, label_hash|
      label_hash[module_name] = module_type_task?(module_name) ? I18n.t("js_translations.sandbox.service_form.#{module_name}") : CustomTranslate.by_strategy("itil.field_template.#{module_name}_fields")
    end
    @sub_cond = true
    @top_level_catalog_choices = current_account.service_catalog_enabled?
  end

  def get_fields_by_module(module_name)
    case module_name
    when 'ticket'
      Workspace.current.active_ticket_fields_from_cache
    when 'requester'
      fetch_contact_fields
    when 'workspace'
      fetch_workspace_fields
    when ->(m) { module_type_task?(m) }
      Account.current.safe_send(module_name).active_fields.reject { |field| field.name.eql?('workspace_id') }
    else
      Workspace.current.safe_send("#{module_name}_fields_from_cache")
    end
  end

  def load_cust_choices(field, field_data, module_name)
    nil
  end

  def alter_nested_field_data(nested_fields_data)
    nested_fields_data.each { |nested_field_data| nested_field_data[:field_type] = 'nested_field' }
  end

  def can_current_field_be_ignored?(field, is_current_module_type_task)
    super || (is_current_module_type_task && %w(notify_before status planned_effort).include?(field.name))
  end

  def ignore_loading_field_choices?(field)
    super || field.field_name.eql?('owner_id')
  end

  def can_default_policy_be_activated?
    @item.active && scoper.default.inactive.where(parent_entity: @item.parent_entity).exists?
  end

  def activate_default_policy
    default_policy = scoper.default.where(parent_entity: @item.parent_entity).first
    default_policy.active = true
    default_policy.save
    return unless default_policy.errors.any?
    default_policy_errors = default_policy.errors.to_json
    default_policy.errors.clear
    default_policy.errors.add(:ola_default_policy, message: :ola_activation_error, default_policy_errors: default_policy_errors)
    render_custom_errors(default_policy)
    raise ActiveRecord::Rollback
  end

  # old_position will be different from ola_policy position stored in db.
  def update_ola_policy_position(ola_policy, new_position, old_position)
    ola_policy.reorder_position = [old_position, new_position] if old_position != new_position
    ola_policy.update_columns(position: new_position) if new_position.present? && ola_policy.position != new_position
  end

  def run_in_transaction
    Helpdesk::OlaPolicy.transaction do
      if yield
        activate_default_policy if can_default_policy_be_activated?
        render_ola_policy_json(@item, :ola_full_view, action.eql?(:create) ? 201 : 200)
      else
        render_custom_errors(@item)
      end
    end
  end

  def delegator_validation
    delegator_params = { escalation: @escalation }
    delegator_params = delegator_params.merge({ active: params[nscname][:active] }) unless params[nscname][:active].nil?
    delegator_params.merge!({ name: params[nscname][:name] }) if params[nscname][:name].present?
    ola_delegator = OlaDelegator.new(delegator_params, @item, action)
    ola_delegator.sanitize_escalations_params_for_invalid_agent_and_group_data
    render_errors(ola_delegator.errors, ola_delegator.error_options) unless ola_delegator.valid?
  end

  def accessible_permit_keys
    expected_params = [:name, :description, :parent_entity, :active, { ola_targets: [:business_hours, :escalation_enabled, :resolve_within, :resolution_time_unit] }, :workspace_id, applicable_to: {}]
    if params[:escalation].nil?
      expected_params << :escalation
    else
      expected_params << {escalation: {}}
    end
    expected_params
  end

  def validate_params
    @escalation = params[nscname].delete(:escalation)
    remove_blank_valued_groups_and_agents_from_params(params)
    @ola_policy_validator = ApiOlaPolicyValidation.new(params, action, escalation_nil_passed_in_params?)
    render_errors(@ola_policy_validator.errors, @ola_policy_validator.error_options) unless @ola_policy_validator.valid?
  end

  def verify_reorder_params
    expected_params = [reorderlist:{}, reordered_items:[], initial_items_position:{}]
    params.permit(expected_params, *ApiConstants::DEFAULT_INDEX_FIELDS, {"#{nscname}": {}})
    reorder_validator = ReorderUtilityValidation.new(params, nil, false, true)
    render_errors(reorder_validator.errors, reorder_validator.error_options) unless reorder_validator.valid?
  end

  def delegator_verification_of_reorder_params
    delegator_params = { reorderlist: params[nscname][:reorderlist], initial_items_position: params[nscname][:initial_items_position] }
    ola_policies_reorder_delegator = OlaPoliciesReorderDelegator.new(delegator_params)
    render_errors(ola_policies_reorder_delegator.errors, ola_policies_reorder_delegator.error_options) unless ola_policies_reorder_delegator.valid?
  end

  def remove_blank_valued_groups_and_agents_from_params(params)
    # https://guides.rubyonrails.org/v4.2/security.html#unsafe-query-generation
    # rails 4.x converts params [] to nil, and due to which our validation were failing,
    # hence we had to remove such nil/blank params all together.
    # This function can be removed once rails version gets upgraded to 5.x or more
    # refer new behaviour- https://guides.rubyonrails.org/v5.0/security.html#unsafe-query-generation
    return unless ParamsHelper.hash_like?(params[:escalation]) && params[:escalation][:resolution].is_a?(Array)
    params[:escalation][:resolution].each do |resolution_object|
      resolution_object.delete(:ag_list) if resolution_object[:ag_list].blank?
      resolution_object.delete(:agents_id) if resolution_object[:agents_id].blank?
    end
  end

  def before_build_object
    params[nscname][:policy_type] = BaseLevelAgreement::POLICY_TYPE_OLA
    params[nscname][:parent_entity] = PARENT_ENTITY_VALUE_TO_KEY_MAP[params[nscname][:parent_entity]]
  end

  def prepare_update_params
    params[nscname].delete(:parent_entity)
    params[nscname].delete(:conditions) if @item.is_default
    prepare_ola_details_attributes_for_update
  end

  def prepare_ola_details_attributes_for_update
    params[nscname][:ola_details_attributes] = @ola_details.first.merge({ id: @item.ola_details.first[:id] }) if @ola_details.present?
  end

  def sanitize_params
    sanitize_ola_details if params[nscname].dig('ola_targets').present?
    sanitize_conditions if params[nscname].dig('applicable_to').present?
    @ola_details = params[nscname].delete(:ola_details)
    keys = [:escalation_enabled, :resolution_time_unit, :resolution_time, :override_bhrs]
    @ola_details = [@ola_details.first.permit(keys)] if allowed_permit_action? && @ola_details.present?
    sanitize_escalations
  end

  def sanitize_conditions
    cond_data = params[nscname].delete(:applicable_to)
    cond_data.each do |_match_type, conditions|
      conditions.each do |condition|
        condition['value'] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(condition['value'])) if condition.dig('value').present? && condition.dig('value').is_a?(String)
      end
    end
    params[nscname][:conditions] = cond_data
  end

  def sanitize_ola_details
    ola_detail_param = params[nscname].delete('ola_targets').first
    ola_target = Hash.new
    [:escalation_enabled, :resolution_time_unit].each { |property| ola_target[property] = ola_detail_param[property] }
    ola_target[:resolution_time] = ola_detail_param.delete(:resolve_within)
    ola_target[:override_bhrs] = !ola_detail_param.delete(:business_hours)
    params[nscname][:ola_details] = [ola_target]
  end

  def sanitize_escalations
    if escalation_nil_passed_in_params?
      params[nscname][:escalations] = nil
      return
    end
    escalation_data = @escalation
    escalation_resolution_data = escalation_data[:resolution]
    escalation_data[:resolution] = escalation_resolution_data.index_by { |escalation_level_internal_object| escalation_level_internal_object[:level] }
    transform_resolution_data escalation_data[:resolution]
    params[nscname][:escalations] = escalation_data
  end

  def escalation_nil_passed_in_params?
    @escalation.blank?
  end

  def transform_resolution_data(escalation_resolution_data)
    escalation_resolution_data.each do |_level_key, level_data|
      level_data[:time] = level_data.delete(:escalation_time)
      level_data[:agents_id] = level_data[:agents_id] || []
      level_data[:ag_list] = level_data[:ag_list] || []
    end
  end

  def scoper
    base_scope = Workspace.current.safe_send(scope_name)
    base_scope = base_scope.by_parent_entity_type(OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['ticket']) if Account.current.esm_cloud_type?
    base_scope.all_policies
  end

  def scope_name
    [:index, :show, :load_meta_data_for_ola, :update, :create].exclude?(action) ? 'ws_ola_policies' : 'ola_policies'
  end

  def admin_module
    true
  end
end

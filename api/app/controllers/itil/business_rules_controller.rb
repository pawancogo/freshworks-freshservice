# frozen_string_literal: false
class Itil::BusinessRulesController < ApiApplicationController
  include BusinessRules::Constants
  include BusinessRules::ModelHelper
  include DefaultLocaleConcern
  include MspContentChange
  include BusinessRules::FilterComponentHelper
  include ItilBusinessRule::Utils::FormFlagsHelper

  before_action :requires_feature, except: :filtered_index
  skip_before_action :load_object, only: [:filter_component_source_data, :reorder]
  skip_before_action :check_privilege, :check_user_workspace, only: :filtered_index # since requester login needs business rules for mobile app
  skip_before_action :check_privilege, only: :index
  before_action      :check_privilege, only: :index, unless: :ember_api_call
  before_action      :check_privilege, only: [:create, :update, :show, :destroy, :update_state, :reorder, :filter_component_source_data]
  before_action :initialize_mod, only: [:filter_component_source_data]
  before_action_for_account :add_msp_modules_to_list, mode: :msp, only: [:filter_component_source_data]
  before_action :mobile_request?, :feature_enabled?, only: :filtered_index
  before_action :delegator_validation, only: [:create, :update]

  def show
    load_meta_data
    # Update condition data with filtered conditions
    updated_condition_data = @item.condition_data.transform_values do |conditions|
      next if conditions.blank?
      conditions.each_with_object([]) do |condition, condition_array|
        if !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) && EVALUATE_ON_VALUES.include?(condition['evaluate_on'])
          condition_array << condition unless restricted_field_allowed_condition?(condition)
        else
          condition_array << condition
        end
      end
    end
    @item['rule_data']['condition_data'] = updated_condition_data
    render_view(BusinessRuleBlueprint, @item, 200, {view: :public_api_show, root: :business_rule}.merge!(@meta_data))
  end

  def update
    if @item.update(params[cname])
      render_business_rule_json(@item, :public_api_show)
    else
      render_custom_errors(@item)
    end
  end

  def create
    @item.position = scoper.maximum(:position).to_i + 1
    if @item.save
      render_business_rule_json(@item, :public_api_show)
    else
      render_custom_errors(@item)
    end
  end

  def index
    super
    return list_br_rules if ember_api_call
    render_business_rule_json(@items, :private_api_index)
  end

  # This endpoint is intended only for mobile. Access denied will be thrown for others.
  def filtered_index
    @response_data = mobile_business_rules_with_reversal_logic.merge(fields_data_for_mobile)
    render "/response", status: status
  end

  def update_state
    @item.state = params['state'] ? STATE[:active] : STATE[:inactive]
    if @item.save
      redirect_to action: :index
    else
      render_custom_errors(@item)
    end
  end

  def reorder
    new_pos = params[:reorderlist]
    scoper.each do |reorder_item|
    new_p = new_pos[reorder_item.id.to_s]
    reorder_item.update_columns(position: new_p) if new_p.present? && reorder_item.position != new_p
    end
    @response_data = {success: true, message: "update_success" }
    render '/response'
  end

  def fetch_br_assoc
    (action != :index) ? 'ws_business_rules' : 'business_rules'
  end

  private

  # Helper method to check if a condition is allowed
  def restricted_field_allowed_condition?(condition)
    restricted_fields = (Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields).map(&:name)
    restricted_fields.include?(condition['name'])
  end

  def list_br_rules
    module_type = params[:module_type] || 'ticket'
    cf_name_prefix = params[:cf_name_prefix] || ''
    user_type = USER_TYPE[params[:user_type]&.to_sym].present? ? params[:user_type] : 'agent'
    @response_data = {
      business_rules: business_rules_as_json(module_type.to_sym, params[:form_type] || 'new_form', cf_name_prefix, user_type, business_rules_item_ids),
      user: current_user_details }
    @response_data = @response_data.merge(workspace: current_workspace_data(::Workspace.current)) if params[:include_workspace].present? && params[:include_workspace] == 'true'
    # edit form use case : agent with no edit access to ticket or PCR is able to edit fields using business rules (eg: enable any field via BR)
    # so selecting only 'show' and 'hide' actions if the agent don't have permission edit_ticket_properties, edit_problems, edit_changes and edit_releases
    select_specific_br_actions(action_names: %w(show hide)) if params[:form_type].eql?('edit_form') && need_to_filter_br_actions?(module_type: module_type)
    @response_data.merge!(requester: requester_details(params[:requester])) if params[:requester].present?
    @response_data.merge!(requested_for: requester_details(params[:requested_for])) if params[:requested_for].present?
    render '/response'
  end

  def need_to_filter_br_actions?(module_type:)
    case module_type
    when 'ticket'
      !current_user.privilege?(:edit_ticket_properties, load_module_object(module_type))
    when 'problem', 'change', 'release'
      !current_user.privilege?("edit_#{module_type.pluralize}".to_sym, load_module_object(module_type))
    else # for service request module etc as there is no edit privilege
      false
    end
  end

  def load_module_object(module_type)
    return unless params[:module_id]
    current_account.safe_send(Itil::ApiItilConstants::ASSOCIATION_BY_MODULE_TYPE[module_type]).find_by(display_id: params[:module_id])
  end

  def select_specific_br_actions(action_names:)
    @response_data[:business_rules].each do |rule|
      action_array = rule.dig('action_data', 'action')
      next unless action_array
      rule['action_data']['action'] = action_array.select { |h| action_names.include?(h['property']) }
    end
  end

  def ember_api_call
    params.key?(:ember_api) && params[:ember_api].eql?('true')
  end

  def sanitize_params
    params[cname]['user_type'] = USER_TYPE[params[cname]['user_type']&.to_sym]
    params[cname]['form_type'] = FORM_TYPE[params[cname]['form_type']&.to_sym]
    params[cname]['rule_type'] = RULE_TYPE[params[cname]['rule_type']&.to_sym]
    params[cname]['module_type'] = MODULE_TYPE[params[cname]['module_type']&.to_sym]
    params[cname]['state'] = STATE[params[cname]['state']&.to_sym]
    params[cname]['description'] = sanitize_value(params[cname]['description'])
    params[cname]['name'] = sanitize_value(params[cname]['name'])
    params[cname]['workspace_id'] = Workspace.current.display_id
    cond_data = params[cname]["condition_data"]
    cond_data.each do |key, val|
      if val.present?
        val.each do |arr_ele|
          arr_ele["value"] = sanitize_value(arr_ele["value"]) if arr_ele.dig("value").present? && arr_ele.dig("value").class.eql?(String)
        end
      else
        cond_data[key] = nil
      end
    end

    # Updating the empty arrays in the conditions or options to nil
    action_data = params[cname]["action_data"]
    action_data.each do |arr_ele, arr_val|
      arr_val.each do |val|
        if val["values"].present? && val["values"].is_a?(Array)
          val["values"].each do |ihash|
            next unless ParamsHelper.hash_like?(ihash)
            ihash.each do |ik, iv|
              ihash[ik] = nil if iv.blank?
              # Handling for second level in dependent field
              if iv.is_a?(Array)
                iv.each do |l2_hash|
                  l2_hash.each do |l2_k, l2_v|
                    l2_hash[l2_k] = nil if l2_v.blank?
                    # Handling for third level in dependent field
                    if l2_v.is_a?(Array)
                      l2_v.each do |l3_hash|
                        l3_hash.each do |l3_k, l3_v|
                          l3_hash[l3_k] = nil if l3_v.blank?
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
    set_flags params[cname]
    set_data params[cname]
  end

  def validate_params
    params_list = VALIDATE_PARAMS_WITH_WORKSPACE
    params[cname].permit(params_list)
    business_rules_validation = BusinessRuleValidation.new(params, @item)
    render_errors(business_rules_validation.errors, business_rules_validation.error_options) and return unless business_rules_validation.valid?
  end

  def delegator_validation
     br_delegator = BusinessRuleDelegator.new(@item)
     render_errors(br_delegator.errors, br_delegator.error_options) unless br_delegator.valid?
  end

  def validate_filter_params
    field_list = (action == :index && ember_api_call) ? %W(type ember_api module_type module_id form_type item_id cf_name_prefix requested_for requester workspace_id user_type include_workspace filter_by_move_form_action filter_by_default_form_action) : %W(type workspace_id)
    super(field_list)
  end

  def set_data params
    params['rule_data'] = {}
    params['rule_data']['condition_data'] = params.delete('condition_data')
    params['rule_data']['action_data'] = params.delete('action_data')
  end

  def set_flags params
    flags = NONE
    if params.delete(:is_reversible)
      flags = flags | FLAGS[:is_reversible]
    end
    if params.delete(:is_validation)
      flags = flags | FLAGS[:is_validation]
      flags = compute_form_flags_for_validation_rules(params, flags)
    end
    flags |= compute_form_flags(params[:action_data]) if params[:module_type].in?(MOVE_FORM_ACTION_SUPPORTED_MODULES)
    params['flags'] = flags
  end

  def render_business_rule_json(item, view_name, status=200)
    render_view(BusinessRuleBlueprint, item, status,{view: view_name, root: :business_rule})
  end

  def scoper
    Workspace.current.safe_send(fetch_br_assoc).by_module(:ticket).order_by_position
  end

  def load_objects(items = scoper)
    # This method has been overridden to avoid pagination.
    @items = items
  end

  def requires_feature
    return if current_account.business_rules_enabled?
    render_request_error(:require_feature, 403, feature: :business_rules)
  end

  def check_privilege
    return if params['action'].eql?('index') && ember_api_call
    super
  end

  def initialize_mod
    @modules = params[:modules] || []
    @label_hash = {}
    @modules.each do |mod|
      @label_hash[mod] = get_label(mod)
    end
  end

  def add_msp_modules_to_list
    return unless ::Workspace.current.global_workspace?
    @modules.concat(%w[workspace])
    @label_hash['workspace'] = get_label('workspace')
  end

  def sanitize_value(value)
    CGI.unescapeHTML(RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value)))
  end

  def get_label(mod_name)
    I18n.t("js_translations.business_rules.filter_component.#{mod_name}")
  end

  def mobile_business_rules_with_reversal_logic
    { business_rule: handle_overriding_reversals(mobile_business_rules, :support_v2) }
  end

  def mobile_business_rules
    set_workspace_context
    BusinessRuleBlueprint.render_as_json(mobile_scoper, view: :private_api_filtered_index)
  end

  def set_workspace_context
    # This is only called in mobile while raising a service request, and in params[:item_ids] only one item_id is passed
    # confirmed the same with mobile team for both apps ios and android
    workspace_id = current_account.catalog_items.where(id: params[:item_ids].to_s.split(',')).first&.workspace_id
    set_current_workspace_mobile(workspace_id)
  end

  def mobile_request?
    render_request_error(:access_denied, 403) unless is_native_mobile?
  end

  def feature_enabled?
    # Mobile doens't have plan based capability. Hence returning empty rule for unsupported plans.
    render_business_rule_json([], :private_api_filtered_index) unless current_account.business_rules_enabled?
  end

  def fields_data_for_mobile
    ::Ticket::TicketFieldBlueprint.render_as_hash(
      Account.current.active_ticket_fields_from_cache,
      { view: :form_fields_mobile, root: :ticket_fields }
    )
  end

  def mobile_scoper
    status = params[:status].present? ? params[:status].to_sym : :active
    rules = Workspace.current.business_rules.by_module(br_module_type).by_status(status)
    rules = rules.order({workspace_id: :asc, position: :asc})
    rules = rules.where(user_type: [ USER_TYPE[params[:user_type].to_sym], USER_TYPE[:both] ]) if params[:user_type].present?
    rules = rules.where(form_type: [ FORM_TYPE[params[:form_type].to_sym], FORM_TYPE[:both] ]) if params[:form_type].present?
    rules.order_by_position
  end

  def br_module_type
    :ticket
  end
  def business_rules_item_ids
    return if params[:item_id].blank?
    br_item = current_account.catalog_items.find_by(id: params[:item_id])
    return unless br_item
    br_item_ids = []
    br_item_ids << br_item.id
    br_item_ids.concat(br_item.additional_items.ids) if br_item.package?
    br_item_ids
  end

  private

  def admin_module
    true
  end
  def accessible_permit_keys
    VALIDATE_PARAMS_WITH_WORKSPACE
  end
end

# frozen_string_literal: true
class Admin::AssetWorkflowsController < Admin::WorkflowsController
  include AssetWorkflowUtil
  include GettingStarted::AccountOnboardingConcern
  before_action { |c| c.requires_feature :cmdb }
  before_action :validate_advanced_itam, prepend: true
  before_action :validate_asset_type, only: [:update, :clone_workflow]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  layout false

  private

  def validate_advanced_itam
    redirect_to Rails.application.routes.url_helpers.workspaces_admin_automators_path(workspace_id: params[:workspace_id], workflow_type: Workflow::Constants::EVENT_BASED_WF_TYPE) + '#asset_automators' if Account.current.itam_powered_from_device42?
  end

  def reorder_scoper
    scoper
  end

  def module_type
    instance_variable_defined?(:@overriden_module_type) ? @overriden_module_type : :asset
  end

  def module_scope_name
    'configitem_workflows'
  end

  def scheduled_wf_human_name
    I18n.t('admin.workflow.scheduled_asset_workflow')
  end

  def event_based_wf_human_name
    I18n.t('admin.workflow.asset_workflow')
  end

  def wf_asset_type_id
    @wf_asset_type_id ||= load_workflow.additional_config[:asset_type_id]
  end

  def wf_asset_type_path_ids
    current_account.ci_types.find(wf_asset_type_id).path_ids
  end

  def wf_asset_type_fields
    @wf_asset_type_fields ||= current_account.ci_type_fields.where(ci_type_id: wf_asset_type_path_ids)
  end

  def associate_placeholders
    { asset: [ name: 'asset', value: t('breadcrumb.ci_assets_singular') ] }
  end

  def wf_placeholders
    options = { asset: asset_placeholders(@workflow.additional_config[:asset_type_id]) }
    super(options)
  end

  def add_custom_events(events)
    return if(wf_asset_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID)
    cf = wf_asset_type_fields.event_fields
    return unless cf.present?
    events.push(@@separator_hash)
    cf.each do |field|
      field_type = DOM_TYPE_VS_CF_WF_FIELD_TYPE[field.dom_type]
      event_hash = {
        name:  field.name,
        value: CGI.unescapeHTML("#{field.label} #{t('event.updated')}"),
        domtype: dom_type(field)
      }
      if field_type.in?(CUSTOM_UPDATE_DOM_TYPES)
        event_hash.merge!({choices: nil, type: 0, field_type: field_type})
      else
        event_hash.merge!({choices: choices(field, [any, none]), type: 2})
      end
      event_hash.merge!( nested_fields: nested_fields_by_dbname( field ) ) if field.field_type.eql?( 'nested_field' )
      event_hash.merge!({domtype: 'autocomplete_multiple_select', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, getter: 'lookup_field', field_type: 'custom_lookup', setter: 'update_to_lf', name: field.name}) if current_account.itam_asset_custom_lookup? && field.all_lookup_field?
      events.push(event_hash)
    end
  end

  def add_custom_filters(filters)
    return if(wf_asset_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID)
    cf = wf_asset_type_fields.filter_fields
    return unless cf.present?
    cf.each do |field|
      field_type = DOM_TYPE_VS_CF_WF_FIELD_TYPE[field.dom_type]
      filter_hash = {
        name: field.name,
        getter: 'custom_field',
        value: CGI.unescapeHTML(field.label),
        field_type: field_type,
        domtype: dom_type(field),
        choices: choices(field, [none]),
        operatortype: CF_WF_OPERATOR_TYPES.fetch(field_type, 'text')
      }
      filter_hash.merge!(effective_domtype: dom_type(field)) if field.dom_type.eql?('date')
      filter_hash.merge!(nested_fields: nested_fields_by_dbname(field)) if field.field_type.eql?('nested_field')
      filter_hash.merge!({domtype: 'autocomplete_multiple_select', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, field_type: field.field_type, name: field.name, getter: 'lookup_fields' }) if current_account.itam_asset_custom_lookup? && field.all_lookup_field?
      filters.push(filter_hash)
    end
  end

  def add_custom_actions (actions)
    return if( wf_asset_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID )
    add_disable_discovery_node(actions)
    cf = wf_asset_type_fields.action_fields
    return unless cf.present?
    actions.push(@@separator_hash)
    cf.each do |field|
      field_choices = field.all_lookup_field? ? [] : choices(field, [none])
      field_dom_type = dom_type(field)
      field_type = field.all_lookup_field? ? 'custom_lookup' : DOM_TYPE_VS_CF_WF_FIELD_TYPE[field.dom_type]
      action_hash = {
        name: field.name,
        setter: 'custom_field',
        value: t('set_field_label_as', custom_field_name: CGI.unescapeHTML(field.label)),
        field_type: field_type,
        domtype: field_dom_type,
        choices: field_choices,
        handler: field_dom_type,
        unique_action: true
      }
      action_hash.merge!(effective_domtype: 'date_time') if field.dom_type.eql?('date')
      action_hash.merge!(nested_fields: nested_fields_by_dbname(field)) if field.field_type.eql?('nested_field')
      action_hash.merge!({field_type: field.field_type, domtype: 'dropdown_blank', setter: 'update_to_lf', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, name: field.name}) if current_account.itam_asset_custom_lookup? && field.all_lookup_field?
      actions.push(action_hash)
    end
  end

  def add_disable_discovery_node(actions)
    return if !( wf_asset_type_path_ids.include?(Cmdb::CiType.hardware.id) || wf_asset_type_path_ids.include?(Cmdb::CiType.cloud.id) )
    actions.push(@@separator_hash)
    actions.push({ name: :disable_asset_discovery, value: t('admin.observer_rule.disable_asset_discovery'), unique_action: true, type: 0 })
    actions << { name: :remove_software_associations, value: t('admin.observer_rule.remove_software_associations'), unique_action: true, type: 0 }
  end

  def validate_asset_type
    create_error(I18n.t('admin.workflow.restrict_asset_type_change'))  if params.key?(:asset_type_id) && !( @workflow.additional_config[:asset_type_id] == Admin::WorkflowsHelper::ALL_ASSETS_ID || @workflow.additional_config[:asset_type_id] == params[:asset_type_id].to_i )
  end

  def nested_fields_by_dbname(field)
    nestedfields = { subcategory: '', items: ''}
    field.nested_fields.each do |nested_field|
      nestedfields[(nested_field.level == 2) ? :subcategory : :items] =
        { name: nested_field.name, label: nested_field.label }
    end
    nestedfields
  end

  def dom_type(field)
    case field.dom_type
    when 'bigint', 'integer'
      'number'
    when 'dropdown_blank'
      'nested_field'
    else
      field.dom_type
    end
  end

  def choices(field, special_case = [])
    special_case.delete(none) if field.health_field?
    field.nested_field? ? field.nested_choices_with_special_case_for_workflow(special_case) : (special_case.concat(field.choices_for_workflow(%w(default_product default_vendor).include?(field.field_type) ? {page: 1, per_page: 1000} : {}))) # for now the pagination is fixed(1000 records).  need to incorporate actual pagination
  end

  def wf_params_hash # used in workflow store
    params_hsh = {
      events: events_list,
      actions: actions_list,
      conditions: filter_list,
      associated_dropdown: target_actions,
      placeholders: wf_placeholders,
      placeholder_dropdown: associate_placeholders
    }
    super(params_hsh)
  end
end

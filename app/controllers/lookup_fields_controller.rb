# frozen_string_literal: true

class LookupFieldsController < ApplicationController
  include LookupFields::HandlerMethods
  include Cmdb::LocationsHelper
  include JwtUtil
  include ReadsToSlave
  include JourneyFormHelper

  skip_before_action :check_privilege, only: :choices
  before_action :require_user, only: :choices

  # Endpoint to lookup results for a data source and a query term.
  # next_page_link will be encoded by encodeURIComponent from ui
  def choices
    field_options = load_field_options
    field_options['conditions'] << {'name' => 'workspace_id', 'operator' => 'is', 'value' => params[:workspace_id]} if field_options['data_source'].eql?(DATA_SOURCES_BY_TOKEN[:assets].to_s) && params[:workspace_id].present? && !params[:module].eql?('service_catalog')
    if params[:module].eql?('ticket')
      return render json: { results: [] } unless build_ws_condition(field_options)
    elsif params[:module].eql?('service_catalog')
      return render json: { results: [] } unless build_sr_condition(field_options)
    elsif params[:module].eql?('document_template')
      return render json: { results: [] } unless build_sr_condition(field_options) if field_options['data_source'].present?
    end
    field_options['next_page_link'] = URI::DEFAULT_PARSER.unescape(params[:next_page_link]) unless params[:next_page_link].nil?
    search_results = lookup_datasource(field_options, RailsFullSanitizer.sanitize(params[:q]))
    render json: search_results
  end

  # Endpoint to search lookup field conditions while configuring by admin
  def admin
    render json: {results: filter_choices(params[:datasource], search_term: RailsFullSanitizer.sanitize(params[:q]))}
  end

  # Remove this endpoint once component is written on UI for dynamic dropdown
  def filters
    result = {}
    if params[:type].eql?("business_object")
      result = LookupFields::ViewHandler.business_object_filters(params[:datasource_id], params[:module], params[:item_id], params[:actor_id])
    elsif LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.include?(params[:datasource_id].to_i)
      result = LookupFields::ItamEntitiesHandler.datasource_conditions[params[:datasource_id].to_i] || {}
      enrich_filters_with_choices(result)
    else
      result = LookupFields::ViewHandler.datasource_conditions(params[:module])[params[:datasource_id].to_i] || {}
      enrich_filters_with_choices(result)
    end
    render json: result
  end

  private

  # Returns the field options for a given form field
  # module_id => maps to the form module. whether service catalog item form or ticket form etc
  # object_id => maps to the item_id in case of service item or NULL in case of ticket or PCR forms.
  # field_name => the form_serv field name
  def load_field_options
    case params[:module]
    when 'service_catalog'
      item = fetch_catalog_item
      opts = get_field_options(obj: item)
      add_assets_workspace_condition(item, opts)
      append_user_portal_filter_condition(opts)
      return opts
    when 'employee_onboarding', 'employee_offboarding', 'offboarding_asset', 'offboarding_software'
      actor_form = current_account.safe_send("#{params[:module]}_form").actor_form(params[:item_id].to_i)
      opts = get_field_options(obj: actor_form)
      append_user_portal_filter_condition(opts)
      return opts
    when 'ticket'
      field_options_val = {}
      workspace_id = params[:workspace_id] || params[:belongs_to_workspace_id]
      workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id.to_i] if workspace_id.present?
      if workspace
        field_value = ticket_field_match_across_workspaces(workspace)
      else
        field_value = current_account.ticket_fields_from_cache.detect { |f| field_matches?(f) }
      end
      field_options_val = field_value.field_options || {} if field_value
      return field_options_val
    when 'change'
      return current_account.safe_send("#{params[:module]}_fields_from_cache").detect { |f| f.name == params[:field_name] || f.column_name == params[:field_name] }&.field_options&.deep_stringify_keys! || {}
    when 'journey'
      opts = get_journey_field_options
      append_user_portal_filter_condition(opts)
      return opts
    when 'asset'
      return current_account.ci_type_fields_from_cache.detect { |f| f.name == params[:field_name] }&.field_options&.deep_stringify_keys! || {}
    when 'document_template'
      return {} if params['template_id'].blank?
      return document_template_field_options
    else
      return {}
    end
  end

  def enrich_filters_with_choices(result)
    result[:filters].each do |filter|
      filter['choices'] = filter_choices(filter[:model]) unless filter[:autocomplete]
    end
  end

  def document_template_field_options
    # check if ACL needs to be handled here
    form = DocumentTemplate.find_by(id: params[:template_id])&.form
    return {} if form.blank?

    lookup_field = form.lookup_fields.find { |f| f.id.to_s == params[:field_id].to_s || f.name == params[:field_name] }
    return {} if lookup_field.blank?

    lookup_field.field_options
  end

  def get_journey_field_options
    # Journey ERM Flag check need to be added along with feature check
    return {} unless Account.current.features_included?(:journeys)
    journey_from = get_journey_form(params[:form_id])
    journey_from['fields'].present? ? lookup_fields(journey_from['fields']).flatten.detect { |f| f['name'] == params[:field_name] }&.dig('field_options') || {} : {}
  end

  def lookup_fields(journey_fields)
    journey_fields.map do |field|
      fetch_field(field)
    end
  end

  def fetch_field(field, field_types = ServiceForm::LOOKUP_FIELD_KEYS)
    flat_fields = field_types.include?(field['type']) ? [field] : []
    field['fields'].each do |field|
      flat_fields.concat(fetch_field(field))
    end
    flat_fields
  end

  def fetch_catalog_item
    item_scoper = params[:requested_item_id] ? get_scope_with_privilege : catalog_item_user_scoper(current_user)
    item_scoper && item_scoper.select([:id, :version, :service_form_id, :workspace_id]).find_by(id: params[:item_id])
  end

  def get_scope_with_privilege
    ticket = current_account.requested_catalog_items.find_by(id: params[:requested_item_id]).try(:service_request)
    catalog_item_scoper if ticket && current_user.privilege?(:edit_ticket_properties, ticket)
  end

  def field_matches?(field)
    field.name == params[:field_name] || field.prefered_ff_col == params[:field_name]
  end

  def ticket_field_match_across_workspaces(workspace)
    field = workspace.ticket_fields_from_cache.detect { |f| field_matches?(f) }
    return field if field

    global_workspace = current_account.global_workspace_from_cache
    return nil if global_workspace.blank? || global_workspace.display_id == workspace.display_id

    global_workspace.ticket_fields_from_cache.detect { |f| field_matches?(f) }
  end

  def catalog_item_user_scoper(user)
    user ? catalog_item_scoper.visible_to_user(user) : catalog_item_scoper
  end

  def catalog_item_scoper
    current_account.catalog_items.active
  end

  def get_field_options(obj:)
    return {} unless obj.present?
    obj.all_lookup_fields.detect { |f| f.name == params[:field_name] || (params[:module].eql?("service_catalog") && f.api_name == params[:field_name]) }&.field_options || {}
  end

  def filter_choices(datasource, search_term: nil)
    case datasource
    when 'ci_type'
      Cmdb::CiType.find_from_cache(:all, true).each_with_object({}) { |ci_type, hsh| hsh[ci_type.id] = ci_type.label }
    when 'location'
      locations = location_tree(current_account.cmdb_locations.select('id, name, ancestry').arrange(order: :name))
      locations.unshift({data: I18n.t('filter_options.none'), metadata: {id: nil, level: 0, name: I18n.t('filter_options.none')}})
    when 'department'
      return [] if search_term.blank?
      departments = current_account.departments.where('name like ?', "#{search_term}%").select('id, name').limit(PAGE_LIMIT)
      departments.map { |department| {id: department.id, name: department.name} }
    when 'requester_group'
      fetch_requester_groups
    when 'agent_group'
      current_account.groups_from_cache.each_with_object({}) { |agent_group, hsh| hsh[agent_group.id] = agent_group.name }
    when 'devices_type'
      build_device_metadata(::Itam::Constants::DEVICE_TYPES)
    when 'devices_virtualsubtype'
      build_device_metadata(::Itam::Constants::DEVICE_VIRTUAL_SUBTYPES)
    else
      []
    end
  end

  def fetch_requester_groups
      # if global workspace is passed, returns the global contact groups else returns the global + local contacts groups
      # if workspace is nil, takes the account scope by default
      workspace = current_account.workspaces_from_cache_by_display_ids[params[:workspace_id].to_i] if params[:workspace_id].present?
      req_groups = WorkspaceStrategies::Scoper::Base.new(mod: :requester_groups, workspace: workspace).call
      req_groups.select('id, name').each_with_object({}) { |requester_group, hsh| hsh[requester_group.id] = requester_group.name }
  end

  def require_user
    return if current_user
    return if %w(employee_onboarding service_catalog).include?(params[:module]) && onboarding_public_form?
    render json: { access_denied: true }, status: 401
  end

  def onboarding_public_form?
    request.referer && request.referer.include?(Rails.application.routes.url_helpers.get_details_public_onboarding_index_path(token:'')) && decode_jwt_token(request.referer.partition('token=').last)
  end

  def add_assets_workspace_condition(catalog_item, field_options)
    return unless catalog_item.present? &&
      field_options['data_source'] == DATA_SOURCES_BY_TOKEN[:assets].to_s

    ws_cond = {name: 'workspace_id', operator: 'is', value: catalog_item.workspace_id}
    conds = JSON.parse(field_options['conditions']) rescue {}

    if conds.is_a?(Hash)
      conds['agent'] ||= []
      conds['agent'].push(ws_cond)
      conds['requester'] ||= []
      conds['requester'].push(ws_cond)
    else
      conds.push(ws_cond)
    end

    field_options['conditions'] = conds.to_json
  end

  # Injects workspace-based filtering condition(s) into `field_options` for service request datasources;
  # returns false if filter not applicable, true otherwise.
  def build_sr_condition(field_options)
    return true unless fetch_datasources('ws_level_datasource_ids').include?(field_options['data_source']&.to_i)

    is_user_model = user_model_datasource?(field_options['data_source'])
    workspace_id = determine_workspace_id(is_user_model)
    return false if workspace_id.blank?

    all_ws_ids = Account.current.workspaces_from_cache.map(&:display_id)
    requested_ws_ids = workspace_id.to_s.split(',').map(&:to_i)
    filtered_workspace_ids = requested_ws_ids & all_ws_ids
    return false if filtered_workspace_ids.blank?

    applicable_ws_ids = current_user.agent? ? filtered_workspace_ids : (filtered_workspace_ids & [current_user.tagged_workspace_id])
    return false if applicable_ws_ids.blank?

    sr_workspace_condition(is_user_model, params, field_options, applicable_ws_ids)
    true
  end

  def determine_workspace_id(is_user_model)
    if is_user_model && params[:belongs_to_workspace_id].present?
      params[:belongs_to_workspace_id]
    elsif !is_user_model && params[:workspace_id].present?
      params[:workspace_id]
    else
      current_user.tagged_workspace_id
    end
  end

  # The following method injects workspace-based conditions into field_options for SR datasource filtering.
  # It sets up required workspace id and (optionally) workspace name parameters based on user model type and params.
  def sr_workspace_condition(is_user_model, params, field_options, applicable_ws_ids)
    ws_conditions = [
      { name: is_user_model ? 'belongs_to_workspace_ids' : 'workspace_id', operator: 'in', value: applicable_ws_ids }
      # if need client name search can use this below hash with params[:q]
      # { name: is_user_model ? 'belongs_to_workspace_names' : 'workspace_name', operator: 'is', value: params[:q] }
    ].compact

    conds = JSON.parse(field_options['conditions']) rescue {}

    # Data sources have different condition structures
    # User-related data sources (All Users, Contacts, Agents): Hash with 'agent' and 'requester' keys in the Add conditions
    # Other data sources (Locations, Departments): Simple array it does not have add condition
    # This check handles both cases when appending workspace conditions
    if conds.is_a?(Hash)
      conds['agent'] ||= []
      conds['agent'].concat(ws_conditions)
      conds['requester'] ||= []
      conds['requester'].concat(ws_conditions)
    else
      conds.concat(ws_conditions)
    end
    field_options['conditions'] = conds.to_json
  end

  # Adds workspace specific filtering conditions for lookup choices.
  # This flow handles ws_level_datasource_ids for MSP mode alone. For ITSM, it returns true.
  def build_ws_condition(field_options)
    return true unless fetch_datasources('ws_level_datasource_ids').include?(field_options['data_source']&.to_i)
    # for location lookup, in field options only data_source will be set while creating it. So initialize it to empty array before appending conditions.
    field_options['conditions'] ||= []
    cond_name = user_model_datasource?(field_options['data_source']) ? 'belongs_to_workspace_names' : 'workspace_name'
    build_condition(field_options, cond_name, 'is', params[:q]) if Account.current.msp_ws_multi_select?
    active_ws_ids = Account.current.workspaces_from_cache.active_workspaces.map(&:display_id)
    # Current user can access all active workspaces if they are an agent, else only the workspaces they are a member of.
    # We need to handle for agents when client permissions are considered for agents where they can have access to certain
    # workspaces only and not even have access to MSP client workspace.
    accessible_ws_ids = current_user.agent? ? active_ws_ids : active_ws_ids & current_user.member_workspace_ids
    get_workspace_condition(params, field_options, accessible_ws_ids)
  end

  # Adds a specific workspace filter or a general filter for all active workspaces
  # return empty results if the given workspace is not active
  def get_workspace_condition(params, field_options, active_ws_ids)
    workspace_id = params[:belongs_to_workspace_id] || params[:workspace_id]
    if workspace_id.present?
      workspace_ids = ( current_user.agent? && Account.current.msp_account_with_client_acl? ) ? workspace_id.to_s.split(',').map(&:to_i) & permissible_workspaces : workspace_id.to_s.split(',').map(&:to_i)
      filtered_active_workspace_ids = workspace_ids & active_ws_ids
      return false if filtered_active_workspace_ids.empty?
      field_name = params[:belongs_to_workspace_id].present? ? 'belongs_to_workspace_ids' : 'workspace_id'
      build_condition(field_options, field_name, 'in', filtered_active_workspace_ids.map(&:to_s))
    else
      # if current field datasource is user model datasource, cond_name is belongs_to_workspace_ids
      cond_name = user_model_datasource?(field_options['data_source']) ? 'belongs_to_workspace_ids' : 'workspace_id'
      ws_ids = ( current_user.agent? && Account.current.msp_account_with_client_acl? ) ? active_ws_ids & permissible_workspaces : active_ws_ids
      build_condition(field_options, cond_name, 'in', ws_ids)
    end
    true
  end

  def user_model_datasource?(data_source)
    fetch_datasources('user_model_datasource_ids').include?(data_source&.to_i)
  end

  def build_device_metadata(collection)
    collection.map do |item|
      {
        data: item[:value],
        metadata: {
          id: item[:id],
          name: item[:value]
        }
      }
    end
  end
end

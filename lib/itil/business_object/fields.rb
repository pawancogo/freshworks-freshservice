# frozen_string_literal: true
module Itil::BusinessObject::Fields
  include Itil::BusinessObject::BoConstants
  include Itil::BusinessObject::LegoUtil
  include Lego::Constants
  include Catalog::HelperMethods
  include CustomFields::Constants
  include Cmdb::LocationsHelper

  def list_all_fields
    result = {}
    result.merge!({dropdown: list_all_dropdown_fields})
    result[:lookup] = []
    result[:lookup] << { groupName: :standard_objects, options: BusinessObjectBlueprint.render_as_json(standard_lookup_sources_for_list, view: :list_fields_std_object)}
    result[:lookup] << { groupName: :custom_objects, options: BusinessObjectBlueprint.render_as_json(Workspace.current.business_objects.where({id_field: true}), view: :list_fields_custom_objects) }
    result
  end

  # Returns standard lookup sources with MSP-aware labels (e.g. "Companies" for department when MSP plugin is enabled)
  def standard_lookup_sources_for_list
    existing = ws_lookup_sources.reject { |f| f[:name] == :custom_object }
    return existing unless Account.current.features_included?(:msp_plugin)
    existing.map do |source|
      next source unless source[:name] == :department
      source.merge(label: Itil::Department.translated_key('departments'))
    end
  end

  def list_all_dropdown_fields
    resp = []
    ws_dropdown_sources.each do |source|
      source_res = BusinessObjectBlueprint.render_as_json(source, view: :field_source_type)
      dd_fields = list_dropdown_fields(source[:name])
      dd_fields.empty? ? resp.push(source_res) : resp.push(source_res.merge!(dd_fields))
    end
    resp
  end

  def list_dropdown_fields(source, params = {})
    case source

    when :ticket, :problem, :change, :release then
      all_fields = source.eql?(:ticket) ? Workspace.current.active_ticket_fields_from_cache : Workspace.current.safe_send("#{source}_fields_from_cache")
      selected_fields = all_fields.select do |field|
        ((field.dom_type.eql?('dropdown') || field.dom_type.eql?('dropdown_blank') || field.name.eql?('ticket_type')) && !DROP_DOWN_EXCLUDE_FIELDS.include?(field.field_type))
      end
      BusinessObjectBlueprint.render_as_json(selected_fields, view: :tpcr_dropdown_api, root: :fields)

    when :requester then
      requester_fields = current_account.contact_form.public_contact_fields_from_cache
      selected_fields = requester_fields.select do |field|
        CONTACTS_FIELD_TYPE.include?(field.field_type)
      end
      BusinessObjectBlueprint.render_as_json(selected_fields, view: :requester_dropdown_api, root: :fields)

    when :service_item then
      items = Workspace.current.catalog_items
      BusinessObjectBlueprint.render_as_json(items, view: :list_catalog_items, root: :catalog_items)

    when :service_catalog_shared_fields then
      return { fields: [] } unless Account.current.itsm_custom_object_shared_fields?

      ActiveRecord::Associations::Preloader.new(records: Array(workspace_context), associations: :service_catalog_reference_form).call unless workspace_context.association(:service_catalog_reference_form).loaded?
      reference_form = workspace_context.service_catalog_reference_form
      return { fields: [] } unless reference_form

      fields_scoper = reference_form.fields.select { |f| f.deleted == false && f.type == CUSTOM_FIELD_PROPS[:custom_dropdown][:type] }
      filter_params = ReferenceForm::ServiceObjects::FilterParams.new({filter: :active}).call
      shared_fields = ReferenceForm::ServiceObjects::FilterFields.new(fields_scoper, filter_params).call
      BusinessObjectBlueprint.render_as_json(shared_fields, view: :service_catalog_shared_fields, root: :fields)
    end
  end

  def list_service_catalog_fields(item_id)
    item_id = item_id.to_i
    item_fields = Workspace.current.catalog_items.find(item_id)&.fs_visible_fields
    item_fields.delete_if { |field| !(field.type.eql?(CUSTOM_FIELD_PROPS[:custom_dropdown][:type])) }
    # dynamic section field
    all_fields = []
    item_fields.each do |item_field|
      all_fields.push(item_field)
      if item_field.field_options.key?('section_info')
        item_field.fields.each { |dyn_field| all_fields.push(dyn_field) if dyn_field.type.eql?(CUSTOM_FIELD_PROPS[:custom_dropdown][:type]) }
      end
    end
    BusinessObjectBlueprint.render_as_json(all_fields, view: :service_catalog_fields)
  end

  def choices_for_entity(lego_entity, workspace: Workspace.current, subflow_meta: false)
    lego_entity = JSON.parse(lego_entity.to_json)
    workspace_context(workspace)
    if subflow_meta
      excluded_fields = %w[bo_created_by bo_updated_by bo_created_at bo_updated_at]
      lego_entity['fields'] = lego_entity['fields'].reject { |field| excluded_fields.include?(field['name']) }
    end
    lego_entity['fields'].each do |field|
      process_field(field)
    end
    lego_entity
  end

  def process_field(field)
    if bo_dropdown_field?(field)
      return_val = list_dd_choice(field['field_options'], field)
      field[:meta] = {}
      if !return_val
        field['choices'] = []
        field[:meta][:deleted_field] = true
      else
        field['choices'] = return_val
        field[:meta][:deleted_field] = false
        field[:meta] = label_for_dd(field['field_options'])
        field[:meta] = level_label_dep_dd(field['field_options']) if field['type'].eql?(FIELD_TYPES[:section])
      end
      field[:meta] = { source_name: DD_SOURCE_NAME_BY_ID[field['field_options']['source_id'].to_i] }.merge(field[:meta])
    elsif bo_autocomplete_field?(field) || bo_relationship_field?(field)
      source_id = field['field_options']['source_id'].to_i
      field['choices'] = location_tree(current_account.cmdb_locations.arrange(order: :name)) if source_id.eql?(LOOKUP_ID_BY_NAME[:location])
      field[:meta] = { source_name: LOOKUP_NAME_BY_ID[source_id], is_custom: (LOOKUP_NAME_BY_ID[source_id] == :service_item) }
      if LOOKUP_NAME_BY_ID[source_id].eql?(:custom_object)
        referenced_bo_id = field['field_options']['custom_object_id']
        field[:meta][:deleted_field] = workspace_context.business_objects.find_by(id: referenced_bo_id).blank?
      end
    end
    field
  end

  def bo_dropdown_field?(field)
    field['type'].eql?(FIELD_TYPES[:section]) ||
        ((field['type'].eql?(FIELD_TYPES[:auto_complete]) || field['type'].eql?(FIELD_TYPES[:dropdown])) && (field['field_options']['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:drop_down])))
  end

  def bo_autocomplete_field?(field)
    field['type'].eql?(FIELD_TYPES[:auto_complete]) && field['field_options']['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])
  end

  def bo_relationship_field?(field)
    field['type'].eql?(FIELD_TYPES[:relationship])
  end

  def level_label_dep_dd(field_options)
    entity_source_id = field_options['source_id'].to_i
    entity_field_id = field_options['field_id'].to_i

    case entity_source_id
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      fields = workspace_context.safe_send("#{DD_SOURCE_NAME_BY_ID[entity_source_id]}_fields_from_cache")
      selected_field = fields.detect { |field| field.id.eql?(entity_field_id) && !field.deleted }
      nested_field_def = entity_source_id.eql?(DD_SOURCE_ID_BY_NAME[:ticket]) ? :nested_ticket_fields : :nested_fields
      nested_fields_name = selected_field.safe_send(nested_field_def).select(:label, :level, :name)
      {
          field_name: selected_field.label,
          dep_dd_label: {
            level1: selected_field.label,
            level2: nested_fields_name[0]&.label,
            level3: nested_fields_name[1]&.label
        },
          dep_dd_name: {
            level1: selected_field.name,
            level2: nested_fields_name[0]&.name,
            level3: nested_fields_name[1]&.name
          }
      }
    when DD_SOURCE_ID_BY_NAME[:service_item] then
      item_field = fetch_catalog_item_field(field_options)
      {
        field_name: item_field.label,
        dep_dd_label: {
          level1: item_field.label,
          level2: item_field.fields[0]&.label,
          level3: item_field.fields[0]&.fields[0]&.label
        },
        dep_dd_name: {
            level1: item_field.name,
            level2: item_field.fields[0]&.name,
            level3: item_field.fields[0]&.fields[0]&.name
        }
      }
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] then
      shared_field = ServiceCatalog::ReferenceForm.find_shared_field(field_options['field_id'])
      return {} unless shared_field

      {
        field_name: shared_field.label,
        dep_dd_label: {
          level1: shared_field.label,
          level2: shared_field.fields[0]&.label,
          level3: shared_field.fields[0]&.fields&.first&.label
        },
        dep_dd_name: {
          level1: shared_field.name,
          level2: shared_field.fields[0]&.name,
          level3: shared_field.fields[0]&.fields&.first&.name
        }
      }
    end
  end

  # returns false if field is deleted from freshservice. else returns choices hash.
  def list_dd_choice(field_options, field = nil)
    entity_source_id = field_options['source_id'].to_i
    entity_field_id = field_options['field_id'].to_i

    case entity_source_id
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      tpcr_field_choices(entity_source_id, entity_field_id, field)
    when DD_SOURCE_ID_BY_NAME[:requester] then
      requester_dropdown_choices(entity_field_id, field)
    when DD_SOURCE_ID_BY_NAME[:service_item] then
      selected_field = fetch_catalog_item_field(field_options)
      return false unless selected_field
      service_catalog_choices(selected_field)
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] then
      selected_field = ServiceCatalog::ReferenceForm.find_shared_field(field_options['field_id'])
      return false unless selected_field
      service_catalog_choices(selected_field)
    end
  end

  def service_catalog_choices(field)
    unless field.field_type.eql?(NESTED_FIELD)
      result = []
      field.choices.each { |choice| result.push(id: choice.id, value: choice.value) }
      return result
    end

    catalog_nested_choices(field)
  end

  def catalog_nested_choices(field)
    # nested dropdown
    level2 = field.fields.first
    level3 = level2.fields.first
    field.choices.collect do |c| {
        id: c.id, value: c.value, nested_options: sub_picklist_values(level2, c.dependent_ids[:choice]).collect do
        |sub_c| { id: sub_c.id, value: sub_c.value, nested_options: sub_picklist_values(level3, sub_c.dependent_ids[:choice]).collect  do
        |i_c| { id: i_c.id, value: i_c.value }
        end
        }
        end
    }
    end
  end

  def fetch_item_from_cache(catalog_item_id)
    @catalog_item_cache ||= {}
    catalog_item = nil
    if @catalog_item_cache[catalog_item_id].nil?
      catalog_item = workspace_context.catalog_items.where(id: catalog_item_id, deleted: false )
      catalog_item = catalog_item[0]
      @catalog_item_cache[catalog_item_id] = catalog_item unless catalog_item.nil?
    else
      catalog_item = @catalog_item_cache[catalog_item_id]
    end
    catalog_item
  end

  def fetch_catalog_item_field(field_options)
    catalog_item = fetch_item_from_cache(field_options['catalog_item_id'])
    selected_field = nil
    catalog_item&.fs_visible_fields&.each do |item_field|
      selected_field = item_field if item_field.id.eql?(field_options['field_id'])
      item_field.fields.each { |dyn_field| selected_field = dyn_field if dyn_field.id.eql?(field_options['field_id']) }
    end
    return false if selected_field.nil?
    selected_field
  end

  def sub_picklist_values(field, dep_ids)
    field ? (field.choices.select { |choice| choice.id.in?(dep_ids) }) : []
  end

  def label_for_dd(field_param)
    source = field_param['source_id'].to_i
    case source
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      fields = workspace_context.safe_send("#{DD_SOURCE_NAME_BY_ID[source]}_fields_from_cache")
      field = fields.each.detect { |field| field.id.to_i.eql?(field_param['field_id'].to_i) }
      is_custom_field = source.eql?(DD_SOURCE_ID_BY_NAME[:ticket]) ? !field.default? : !field.is_default_field?
      return { field_name: field.label, is_custom: is_custom_field }
    when DD_SOURCE_ID_BY_NAME[:requester] then
      fields = current_account.contact_form.public_contact_fields_from_cache
      field = fields.each.detect { |field| field.id.to_i.eql?(field_param['field_id'].to_i) }
      return { field_name: field.label, is_custom: (field.field_type == :custom_dropdown) }
    when DD_SOURCE_ID_BY_NAME[:service_item] then
      item_field = fetch_catalog_item_field(field_param)
      { field_name: item_field.label , is_custom: item_field.custom? }
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] then
      shared_field = ServiceCatalog::ReferenceForm.find_shared_field(field_param['field_id'])
      return nil unless shared_field
      { field_name: shared_field.label, is_custom: true }
    end
  end

  def populate_field_additional_info(field, identity_field_name)
    # need to populate these additional details for lookup field and enum dropdwon fields
    if field[:type].eql?(FIELD_TYPES[:relationship])
      field[:relationship_name] = field[:label].parameterize('_')
      field[:child_relationship_name] = 'inv_' + field[:relationship_name]
      field[:field_options]['lego_related_object_type'] = 'NATIVE' unless field[:field_options][:source_id].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])
    elsif field[:type].eql?(FIELD_TYPES[:text]) && field[:label].parameterize('_').eql?(identity_field_name)
      field[:field_options]['_primary'] = 'true'
    elsif field[:type].eql?(FIELD_TYPES[:dropdown])
      field[:choices] = list_dd_choice(field[:field_options]).map { |choice| { value: choice['value'] } }
    end
  end

  def assign_enum_dropdown_choices(lego_entity, param_fields)
    dropdown_hash = lego_entity.fields.each_with_object({}) do |lego_field, lego_choice_hash|
      lego_choice_hash[lego_field.name] = lego_field.choices.map { |choice| { id: choice.id, value: choice.value } } if lego_field.type.eql?('DROPDOWN')
    end
    param_fields['fields'].each do |param_field|
      param_field['choices'] = dropdown_hash[param_field['name']] if param_field['type'].eql?(FIELD_TYPES[:dropdown]) && param_field['name'].present?
      param_field['field_options']['dropdown_mod_name'] = get_dropdown_mod_name(param_field['field_options']) if param_field['field_options']['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:drop_down]) && param_field['visible']
      param_field['fields'].each { |nested_field| nested_field['field_options'] = { 'dropdown_mod_name' => get_dropdown_mod_name(param_field['field_options']) } } if param_field['type'].eql?(FIELD_TYPES[:section]) && param_field['visible']
    end
  end

  private

  def workspace_context(workspace = Workspace.current)
    @workspace_context ||= begin
      workspace || Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
    end
  end

  def business_or_non_itil?
    Workspace.current.business_workspace? || !Account.current.itil_enabled?
  end

  def global_workspace_non_sandbox?
    Workspace.current.global_workspace? && !Account.current.old_sandbox?
  end

  def ws_dropdown_sources
    dropdown_sources = business_or_non_itil? ? DROP_DOWN_SOURCE_FOR_BUSINESS_WS : DROP_DOWN_SOURCE
    dropdown_sources = dropdown_sources.reject { |src| GLOBAL_WORKSPACE_EXCLUDED_SOURCES.include?(src[:name]) } if global_workspace_non_sandbox?
    dropdown_sources = dropdown_sources.reject { |src| src[:name] == :service_catalog_shared_fields } unless Account.current.itsm_custom_object_shared_fields?
    dropdown_sources
  end

  def ws_lookup_sources
    sources = business_or_non_itil? ? LOOKUP_SOURCE_FOR_BUSINESS_WS : LOOKUP_SOURCE
    non_global_allowed_sources = [:asset, :service_item, :group]
    sources = sources.reject do |source|
      (global_workspace_non_sandbox? && non_global_allowed_sources.include?(source[:name])) ||
        (!Account.current.features_included?(:cmdb) && source[:name] == :asset)
    end
    sources
  end

  def tpcr_field_choices(entity_source_id, entity_field_id, field)
    fields = DD_SOURCE_NAME_BY_ID[entity_source_id].eql?(:ticket) ? workspace_context.active_ticket_fields_from_cache : workspace_context.safe_send("#{DD_SOURCE_NAME_BY_ID[entity_source_id]}_fields_from_cache")
    selected_field = fields.detect { |field| field.id.eql?(entity_field_id) && !field.deleted }
    return false unless selected_field
    return selected_field.api_nested_choice_display_id if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(selected_field.field_type)
    choices_hash = selected_field.is_a?(Helpdesk::TicketField) ? selected_field.api_choices(workspace: workspace_context) : selected_field.api_choices
    selected_field.is_default_field? ? BusinessObjectBlueprint.render_as_json(choices_hash, view: :tpcr_default_picklist_values) : BusinessObjectBlueprint.render_as_json(choices_hash, view: :tpcr_custom_picklist_values)
  end

  def requester_dropdown_choices(entity_field_id, field)
    req_field = current_account.contact_fields.where(deleted: false, id: entity_field_id)
    return false if req_field.count.eql?(0)
    result = req_field[0].choices
    view_name = :default_dd_requester_choices # default req dd does not have id. so using name as id since the choices cannot be altered by user
    unless DEFAULT_REQ_DD.include?(req_field[0].name)
      result = result.each { |drp_ch| drp_ch[:value] = CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(drp_ch[:value]))) }
      view_name = :custom_dd_requester_choices
    end
    BusinessObjectBlueprint.render_as_json(result, view: view_name)
  end

  def get_dropdown_mod_name(field_options)
    field_id = field_options['field_id'].to_i
    source_id = field_options['source_id'].to_i

    case source_id
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      fields = Account.current.safe_send("#{DD_SOURCE_NAME_BY_ID[source_id]}_fields_from_cache")
      field = fields.detect { |field| field.id == field_id }
      return '' if field.blank?
      if field.name.eql?('status')
        ANALYTICS_DROPDOWN_NAME["#{DD_SOURCE_NAME_BY_ID[source_id]}_status".to_sym]
      elsif field.name.eql?('source')
        ANALYTICS_DROPDOWN_NAME[:ticket_source]
      elsif field.name.eql?('workspace_id')
        ANALYTICS_DROPDOWN_NAME[:workspace]
      elsif field.field_type.eql?('default_category')
        ANALYTICS_DROPDOWN_NAME[:default_category]
      elsif DD_SOURCE_NAME_BY_ID[source_id].eql?(:ticket)
        ANALYTICS_DROPDOWN_NAME[:ticket]
      else
        ANALYTICS_DROPDOWN_NAME[:itil_pcr]
      end
    when DD_SOURCE_ID_BY_NAME[:requester] then
      ''
    when DD_SOURCE_ID_BY_NAME[:service_item] then
      ANALYTICS_DROPDOWN_NAME[:catalog_item]
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] then
      ''
    end
  end
end

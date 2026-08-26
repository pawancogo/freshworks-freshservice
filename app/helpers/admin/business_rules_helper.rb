# frozen_string_literal: true
module Admin::BusinessRulesHelper
  include BusinessRules::ModelHelper
  include BusinessRules::Constants

  TICKET_FORM_FIELD_NAMES = {
    "agent" => "responder_id",
    "group" => "group_id",
    "department" => "department_id",
    "description" => "description_html"
  }

  LOOKUP_FIELD_TYPES = %w(custom_multi_lookup custom_lookup_bigint custom_lookup)

  # This method will return field default states, current user data, etc., required for validator.
  def compute_states(ticket_fields, user_type, form_type)
    field_states = {}
    requester_portal = (user_type == :requester)
    edit_form = (form_type == :edit_form)
    ticket_fields.each do |field|
      next if WHITELISTED_ATTRIBUTES.include?(field.field_name)
      field_hash = {}
      field_hash[:field_type] = field.field_type

      field_hash[:visible] = true
      field_hash[:editable] = true
      field_hash[:mandatory] = requester_portal ? field.required_in_portal? : field.required
      if field.field_type == 'default_workspace'
        field_hash[:choices] = requester_portal ? Workspace.dropdown_choices_for_portal(@ticket || @item) : field.html_unescaped_choices(@ticket || @item) if preload_choices?(field, user_type)
      else
        field_hash[:choices] = field.html_unescaped_choices(@ticket || @item) if preload_choices?(field, user_type)
      end
      field_hash.merge!(location_choices(field)) if location_dropdown?(field)
      if requester_portal
        field_hash[:editable] = field.editable_in_portal?
        field_hash[:visible] = (field.field_type == "custom_content") ? (field.editable_in_portal?) : (field.visible_in_portal? && field.editable_in_portal?)
        if edit_form
          field_value = field_display_value(field, @current_entity)
          if field.visible_in_portal? && !field.editable_in_portal?
            next unless field_value.present?
            field_hash[:visible] = true
          end
        end
      end
      field_states[field.field_name] = field_hash
    end
    add_associations_default_state(field_states)
    field_states
  end

  def stringify_values(hash)
    hash.update(hash) do |_key, value|
      if value.kind_of?(Array)
        value.map(&:to_s)
      else
        value.is_a?(Numeric) ? value.to_s : value
      end
    end
  end

  def contact_details(user)
    details = {}
    return details unless user.present?
    Account.current.contact_form.contact_fields.each do |field|
      field_name = field.name
      next if USER_WHITELISTED_FIELDS.include?(field_name)
      details[field_name] = user.try(field_name)
    end
    # add role and group under users , add_agent_fields
    details['role_ids'] = user.role_ids
    details['group_ids'] = user.agent? ? user.group_ids : user.requester_group_ids
    details['requester_group_ids'] = user.requester_group_ids
    details['department_ids'] = user.department_ids
    details['reporting_manager_id'] = user.reporting_manager_id
    details['workspace_ids'] = user.workspace_ids
    details
  end

  # This method will return business rules specific to a page and the options required for validator.
  def fetch_business_rules_options(ticket_fields, rules_filters)
    if Workspace.multi_workspace_mode? && @item.present?
      workspace_field = Account.current.safe_send("#{@item.class.name.demodulize.downcase}_fields").where(name: 'workspace_id')
      ticket_fields = ticket_fields + workspace_field
    end
    field_states = compute_states(ticket_fields, rules_filters[:user_type], rules_filters[:form_type])
    # adding current user attributes
    current_user_data = contact_details(current_user)
    options = { currentUserData: stringify_values(current_user_data),
      fieldStates: field_states,
      currentTicket: {"requester": {}},
      systemData: {portal: (Portal.current || Account.current.main_portal_from_cache)&.id.to_s} }
    # adding current ticket attributes and requester data
    # TODO: backend should provide method to get all key-> values as strings only
    send("build_#{@current_entity.class.name.demodulize.downcase}_current_entity", options) if @current_entity
    options
  end

  def show_hide_fields(business_rules)
    br_show_hide_fields = Set.new
    business_rules.each do |rule|
      act_array = rule[:action]['action']
      next if rule[:validation]
      next unless act_array.present?
      act_array.each { |action| br_show_hide_fields.merge(action['name']) if %w(hide show).include?(action['property']) }
    end
    br_show_hide_fields
  end

  def init_business_rules(form_type, user_type)
    return unless current_account.business_rules_enabled?
    init_instance_variables(form_type, user_type, :ticket)
    required_when_closed_rules if @has_business_rules && user_type == :agent
  end

  def required_when_closed_rules
    field_list = current_account.ticket_fields_from_cache.select { |f| !f.required && f.required_for_closure }.map(&:name)
    return unless field_list.any?

    field_list.map! do |field_name|
      TICKET_FORM_FIELD_NAMES.key?(field_name) ? TICKET_FORM_FIELD_NAMES[field_name] : field_name
    end

    rule = DEFAULT_STATUS_RULE_CONDITION.merge(action: {'action' => [{'name' => field_list, 'property' => 'mandate'}]})
    @business_rules.prepend(rule)
  end

  def init_change_business_rules(form_type, user_type)
    return unless current_account.business_rules_enabled?
    init_instance_variables(form_type, user_type, :change)
  end

  def self.fetch_all_business_rules
    modules_hash = Workspace.current.business_rules
    business_rules_by_module(modules_hash)
  end

  def self.fetch_reorder_business_rules
    modules_hash = Workspace.current.ws_business_rules
    business_rules_by_module(modules_hash)
  end

  def self.business_rules_by_module(modules_hash)
    module_data = modules_hash.order_by_position.group_by(&:module_type)
    result = {}
    MODULE_TYPE.each do |k, v|
      result[k] = module_data[v] || []
    end
    result
  end

  def self.catalog_category_list
    list_hash = {}
    list = Account.current.catalog_categories.order(:name)
    list.each do |item|
      list_hash[item.id] = item.name
    end
    list_hash[-1] = I18n.t('catalog.list.title')
    list_hash.to_json.html_safe
  end

  private

  def init_instance_variables(form_type, user_type, module_type)
    @business_rules = fetch_rules(get_rule_filters_hash(form_type, user_type, module_type))
    @br_show_hide_fields = show_hide_fields(@business_rules)
    # NOTE: use this as flag check everywhere...no needs to modify this even after public release
    @has_business_rules = @business_rules.present?
  end

  def get_rule_filters_hash(form_type, user_type, module_type)
    filter = {form_type: form_type, user_type: user_type, module_type: module_type, rule_type: :client_side}
    filter[:workspace_id] = @item.workspace.workspace_condition if @item.present?
    filter[:workspace_id] = @requested_item.item.workspace_id if @requested_item&.item.present?
    filter.tap do |ftr|
      ftr.merge!({ item_id: @br_item_list.map(&:id) }) if @br_item_list.present?
    end
  end

  def add_associations_default_state(field_state)
    field_state.merge!({ 'attachment_ids' => { visible: true, editable: true, mandatory: false },
      'config_item_ids' => { visible: true, editable: true, mandatory: false },
      'approval_request' => { visible: true, editable: true, mandatory: false } })
    # handling for special actions
    if Account.current.br_system_action_enabled?
      Account.current.service_catalog_enabled? ? EXPLICIT_BR_ACTION_VALIDATION.each { |action|  field_state[action] = { visible: true, editable: true, mandatory: false } } : field_state[ADD_CHILD_TICKET] = { visible: true, editable: true, mandatory: false }
    end

    field_state['tags'] = { visible: true, editable: true, mandatory: false }
    field_state
  end

  def build_ticket_current_entity(options)
    current_ticket = @current_entity.attributes.merge(@current_entity.custom_field(:id))
    current_ticket['requested_catalog_items'] = @current_entity.requested_catalog_items.pluck(:item_id)
    current_ticket['department_id'] = @current_entity.department_id
    current_ticket = stringify_values(current_ticket)
    current_ticket['requester'] = stringify_values(contact_details(@current_entity.requester))
    options['currentTicket'] = current_ticket
  end

  def build_change_current_entity(options)
    current_change = @current_entity.attributes.merge(@current_entity.custom_field_values(:id)).merge(@current_entity.planning_data(true)).stringify_keys
    current_change['department_id'] = @current_entity.department_id
    current_change = stringify_values(current_change)
    current_change['requester'] = stringify_values(contact_details(@current_entity.requester))
    options['currentTicket'] = current_change
  end

  def preload_choices?(field, user_type)
    return false if field.try(:type) == 'Itil::ChangeAnalysisField'
    return false unless DROPDOWN_FIELDS.include?(field.field_type) # avoid non dropdown options
    return true if field.is_a?(Itil::ChangeField) # Every dropdowns in Change Field is preloaded
    return true if field.is_default_field? && !field.field_type.eql?('default_category') # default dropdowns are always preloaded, category goes well with componentization.
    return true if field.has_sections? || !current_account.component_pagination? # section fields doesn't follow componentization & componentization enabled dropdowns doesn't need global choices
    return true if user_type.eql?(:requester) # for request er portal, we always need choices.
  end

  def init_service_request_business_rules(form_type, user_type, **options)
    return unless current_account.business_rules_enabled?
    init_service_request_instance_variables(form_type, user_type, :service_request, **options)
  end

  # init_service_request_instance_variables will load all the required items in @br_item_list instance variable that will
  # be used to load the business rules in UI.

  # options[:item_ids] will give us items form employee onboarding forms
  # options[:item_id] will give use the requested item id and requested item being edited in new and edit forms respectively
  # options[:req_item_id] will give the requested catalog item id in edit forms

  def init_service_request_instance_variables(form_type, user_type, module_type, **options)
    return unless (options[:item_id] || options[:item_ids]).present?
    eob_context?(options) ? set_instance_vars_for_eob_context(options[:item_ids]) : set_instance_vars_for_non_eob_context(form_type, options)
    init_instance_variables(form_type, user_type, module_type)
  end

  def set_instance_vars_for_eob_context(item_ids)
    @br_item_list = current_account.catalog_items.where(id: item_ids)
  end

  def set_instance_vars_for_non_eob_context(form_type, options)
    set_requested_or_edited_item_id(options[:item_id])
    set_requested_catalog_item_id(options[:req_item_id]) if form_type.eql?(:edit_form)
    @br_item_list = item_list_by_form_type(form_type, options[:item_id])
  end

  def item_list_by_form_type(form_type, item_id)
    br_item = current_account.catalog_items.find(item_id)

    return [br_item] if form_type.eql?(:edit_form)
    return [br_item].concat(br_item.additional_items) if br_item.package?
    [br_item]
  end

  def service_request_business_rules_options(rules_filters, **options)
    { 'currentUserData' => stringify_values(contact_details(current_user)),
      'fieldStates' => compute_states_for_service_request(rules_filters[:user_type], rules_filters[:form_type]),
      'currentTicket' => stringify_values(current_service_request_details(options)) }
  end

  # states are initialized for fields for each item in a service request
  def compute_states_for_service_request(user_type, form_type)
    requester_portal = user_type.eql?(:requester)
    items_with_rules = @business_rules.map { |rule| rule[:item_id] }.uniq

    @br_item_list.each_with_object({}) do |item, output|
      next unless items_with_rules.include?(item.id)

      field_states = item.fs_visible_fields.each_with_object({}) do |field, states|
        field_hash = catalog_item_field_state(requester_portal, field, form_type).merge(choices_for_dropdown_field(field))
        states[field.field_name] = field_hash

        field.sec_fields_with_content_fields.each do |sec_field|
          field_hash = catalog_item_field_state(requester_portal, sec_field, form_type).merge(choices_for_dropdown_field(sec_field))
          states[sec_field.field_name] = field_hash
        end if field.has_section?
      end

      output[item.id.to_s] = field_states.merge!(item_non_custom_fields(item, form_type))
    end
  end

  def item_non_custom_fields(item, form_type)
    non_custom_fields = {}
    return non_custom_fields unless include_non_custom_fields?(form_type, item.id)

    non_custom_fields.merge!(loaner_item_fields) if item.loaned?
    non_custom_fields.merge!(attachment_field(item)) if item.is_attachment_visible?
    return non_custom_fields unless item.package?
    non_custom_fields.merge!(package_item_fields(item))
  end

  def package_item_fields(item)
    mand_adnl_item_ids = item.mandatory_additional_item_ids(current_user)

    item.additional_items.each_with_object({}) do |adnl_item, output|
      output.merge!(bundleitem_field(adnl_item, mand_adnl_item_ids.include?(adnl_item.id)))
    end
  end

  def loaner_item_fields
    loaner_field_state = { visible: true, editable: true, mandatory: true }
    { 'from_date' => loaner_field_state.merge({field_type: "custom_date"}),
      'to_date' => loaner_field_state.merge({field_type: "custom_date"}),
      'location_id' => loaner_field_state.merge({field_type: "custom_dropdown", mandatory: false}) }
  end

  def attachment_field(item)
    { 'attachment_ids' => { field_type: 'attachment_ids', visible: true, editable: true, mandatory: item.attachment_mandatory } }
  end

  def bundleitem_field(item, is_mand_item)
    { "bundleitem_#{item.id}" => { field_type: 'custom_checkbox', visible: true, editable: !is_mand_item, mandatory: is_mand_item } }
  end

  def field_visible?(field, form_type)
    form_type.eql?(:new_form) ? field.requester_can_edit? : field.field_options[:displayed_to_requester].eql?('true')
  end

  def catalog_item_field_state(requester_portal, field, form_type)
    { field_type: field.field_type,
      visible: requester_portal ? field_visible?(field, form_type) : true,
      editable: requester_portal ? field.requester_can_edit? : true,
      mandatory: field.required }
  end

  def current_service_request_details(options)
    return current_service_request_details_for_edit_form if service_request_edit_form?
    current_service_request_details_for_new_form(eob_context?(options))
  end

  def current_service_request_details_for_new_form(is_eob)
    { 'requester' => stringify_values(contact_details(is_eob ? nil : current_user)),
      'requested_for' => {},
      'requested_item_values' => {} }
  end

  def current_service_request_details_for_edit_form
    { 'requester' => stringify_values(contact_details(@service_request.requester)),
      'requested_for' => stringify_values(contact_details(@service_request.requested_for_user)),
      'requested_item_values' => stringify_values(current_requested_item_values) }
  end

  def current_requested_item_values
    requested_item = @service_request.requested_catalog_items.find(requested_catalog_item_id)

    { requested_item.item.display_id.to_s => stringify_values({
        'quantity' => requested_item.quantity,
        'from_date' => requested_item.from_date,
        'to_date' => requested_item.to_date,
        'location_id' => requested_item.location_id
      }.merge!(transform_req_item_custom_values(requested_item))) }
  end

  def service_request_edit_form?
    @service_request && requested_catalog_item_id
  end

  # do not include non custom fields for employee onboarding forms and edit forms
  def include_non_custom_fields?(form_type, item_id)
    form_type.eql?(:new_form) && !requested_catalog_item_id && item_id.eql?(requested_or_edited_item_id)
  end

  def set_requested_or_edited_item_id(item_id)
    @_br_item_id = item_id
  end

  def set_requested_catalog_item_id(req_cat_item_id)
    @_req_cat_item_id = req_cat_item_id
  end

  def requested_or_edited_item_id
    return unless defined? @_br_item_id
    @_br_item_id
  end

  def requested_catalog_item_id
    return unless defined? @_req_cat_item_id
    @_req_cat_item_id
  end

  def eob_context?(options)
    options[:context].eql?(:employee_onboarding)
  end

  # transforms custom field values to the format expected in UI execution
  def transform_req_item_custom_values(req_cat_item)
    req_cat_item.custom_field_values.each_with_object({}) do |(field_name, value), output|
      output[field_name] = transformed_value_by_class(value)
    end
  end

  def transformed_value_by_class(value)
    return value[:id] if value.is_a?(Hash)
    return value.map { |val| val.is_a?(Hash) ? val[:id] : val }.join(',') if value.is_a?(Array)
    value
  end

  def choices_for_dropdown_field(field)
    return {} unless dropdown_type_field?(field)
    return depdendent_field_choices(field) if field.dependent?
    return location_choices(field) if location_dropdown?(field)
    { choices: field.choices.map { |choice| formatted_dropdown_choice(choice) } }
  end

  def depdendent_field_choices(field)
    { choices: nested_field_choices(field) }
  end

  def location_choices(field)
    { choices: flattened_location_tree(location_choices_tree(field)) }
  end

  def nested_field_choices(field)
    level2field = field.fields.first
    level3field = level2field.fields.first
    field.choices.map do |level1choice|
      formatted_dropdown_choice(level1choice).merge(
        nested_choices: sublevel_choices(field, level1choice, level2field).map do |level2choice|
          formatted_dropdown_choice(level2choice).merge(
            nested_choices: sublevel_choices(level2field, level2choice, level3field).map do |level3choice|
              formatted_dropdown_choice(level3choice)
            end
          )
        end
      )
    end
  end

  def sublevel_choices(field, fieldchoice, subfield)
    field.safe_send(:sub_picklist_values, subfield, fieldchoice.dependent_ids[:choice])
  end

  def location_choices_tree(field)
    field.safe_send(:location_tree_choice, Account.current.cmdb_locations.arrange(order: :name))
  end

  def flattened_location_tree(tree, parent = 0)
    tree.each_with_object([]) do |node, level_nodes|
      level_nodes.push(location_node_data(node, parent))
      next if node[:child].blank?
      level_nodes.concat(flattened_location_tree(node[:child], node[:id]))
    end
  end

  def location_node_data(node, parent)
    { id: node[:id].to_s,
      value: node[:name],
      html_unescaped_value: node[:name],
      depth: node[:depth].to_s,
      parent: parent.to_s,
      children: location_node_children_ids(node) }
  end

  def location_node_children_ids(node)
    return [] if node[:child].blank?
    node[:child].map { |n| n[:id].to_s }
  end

  def formatted_dropdown_choice(choice)
    { id: choice.id,
      value: choice.value,
      html_unescaped_value: CGI.unescapeHTML(choice.value) }
  end

  def dropdown_type_field?(field)
    DROPDOWN_FIELDS.include?(field.field_type) || LOOKUP_FIELD_TYPES.include?(field.field_type)
  end

  def location_dropdown?(field)
    LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].eql?(field.data_source)
  end

  def self.show_service_request_rules?
    # TODO: Remove this once the respective business rules changes are made and use !::Workspace.current.global_workspace? && Account.current.features_included?(:service_catalog)
    WorkspaceStrategies::Helpers::BusinessRule.fetch('show_service_request_rules?') || false
  end
end

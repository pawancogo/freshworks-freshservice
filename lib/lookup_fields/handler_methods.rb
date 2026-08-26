# frozen_string_literal: true
module LookupFields::HandlerMethods
  include LookupFields::Constants
  include Itil::BusinessObject::Helpers
  include Workflow::FunctionalNodesUtil
  include LookupFields::BoLookupHelper
  include Itil::BusinessObject::LegoUtil

  # users.string_uc02 stores the last name of the user if any
  DATA_SOURCES_SELECT = {
    locations: 'id, name',
    assets: 'id, name, display_id',
    requesters: 'users.id, users.name, users.string_uc02',
    agents: 'users.id, users.name, users.string_uc02',
    all_users: 'users.id, users.name, users.string_uc02',
    departments: 'id, name',
    vendors: 'id, name',
    agent_groups: 'id, name',
    requester_groups: 'id, name'
  }

  #  atleast two value should be present in array for each source
  # sepcify the alias attribute after "as"
  DATA_SOURCES_VIEW_SELECT = {
    locations: [:id, :name],
    assets: [:id, :name, :display_id],
    requesters: [:id, 'users.name as first_name', 'users.string_uc02 as last_name', :email, :mobile, :phone],
    agents: [:id, 'users.name as first_name', 'users.string_uc02 as last_name', :email, :mobile, :phone],
    all_users: [:id, 'users.name as first_name', 'users.string_uc02 as last_name', :email, :mobile, :phone],
    departments: [:id, :name, :description],
    vendors: [:id, :name],
    agent_groups: [:id, :name],
    requester_groups: [:id, :name]
  }.deep_freeze

  # Returns choices for lookup_fields
  def lookup_datasource(field_options, search_term)
    return business_object_choices(field_options, search_term, false, false) if bo_lookup_datasource?(field_options["data_source"])
    render_choices(field_options, search_term, false, false)
  end

  # Validates if selected value matches conditions given in Lookup field config
  def validate_lookup_field_value(field, value, attributes = nil, options = {})
    return false if lookup_value_validation(field, value)
    return true if value.nil?
    field_options = field.is_a?(Itil::ChangeField) ? field.field_options&.deep_stringify_keys! : field.field_options
    Sharding.run_on_replica do
      return validate_value(field_options, false, value, true, {}, attributes, options)
    end
  end

  def lookup_value_validation(field, value)
    return false unless field.is_a?(Helpdesk::TicketField) || field.is_a?(Itil::ChangeField) || field.is_a?(Cmdb::CiTypeField)
    field&.all_lookup_field? && (value == -1 || (value.is_a?(Array) && value.include?(-1)))
  end

  # eg conditions: [{"name"=>"location_id", "operator"=>"is", "value"=>"13"}, {"name"=>"ci_type_id", "operator"=>"is", "value"=>"3"}]
  def render_choices(field_options, search_term, value, validate, alternate_attribute_sources = {}, attributes = nil, options = {})
    return business_object_choices(field_options, search_term, true, value, attributes || {}) if validate && bo_lookup_datasource?(field_options["data_source"])
    datasource = DATA_SOURCES_TOKEN_BY_KEY[field_options['data_source']&.to_i] || ITAM_DATA_SOURCES_TOKEN_BY_KEY[field_options['data_source']&.to_i]
    if datasource.nil?
      return validate ? false : {results: []}
    end
    conditions = prepare_conditions(field_options)
    datasource_class = (DATA_SOURCE_CLASSES[field_options['data_source']&.to_i] || ITAM_DATA_SOURCE_CLASSES[field_options['data_source']&.to_i])&.constantize
    column = alternate_attribute_sources[datasource].to_s if alternate_attribute_sources.any?
    validate ? datasource_class.validate_lookup_value(value, conditions, datasource, column, options) : {results: datasource_class.lookup_choices_for(search_term, conditions, datasource, params[:include_workspace] == 'true')}
  end
  alias :validate_value :render_choices

  def prepare_conditions(field_options)
    conditions = parse_conditions(field_options['conditions']) || []
    extract_and_modify_ci_type_conditions(conditions) unless ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(field_options['data_source']&.to_i)
    conditions = User.current&.agent? ? conditions.dig('agent') : conditions.dig('requester') if conditions.is_a?(Hash)
    conditions
  end

  def append_user_portal_filter_condition(field_options)
    return unless portal_scoped_users_search?(field_options)

    portal_condition = { "name" => "portal_ids", "operator" => "is", "value" => ::Portal.current_or_main.id }
    append_user_condition(field_options, portal_condition)
  end

  # eg datasource_value_hash: {:locations=>{"cf_lookup_location_1"=>11, "cf_lookup2_location_1"=>12}, :requesters=>{"cf_lookup3_requester_1"=>18}}
  # eg result_hash: {"cf_lookup_location_1"=>{id: 11, name: "India"}, "cf_lookup_assets_1"=>{id: 3, name: "Laptop", display_id: 2}}
  def get_source_values(datasource_value_hash, options = {})
    result_hash = {}
    datasource_value_hash.each do |datasource, value_hash|
      items = fetch_options_list(datasource, value_hash.values.flatten)
      value_hash.each do |field_name, value_id|
        next unless value_id
        if LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.key?(datasource)
          if value_id.is_a?(Array)
            value_list = generate_itam_value_hash(items, value_id, options)
            result_hash[field_name] = value_list
          else
            result_hash[field_name] = fetch_itam_choice_item(items, value_id, options)
          end
        else
          if value_id.is_a?(Array)
            value_list = generate_value_hash(items, value_id, options)
            result_hash[field_name] = value_list
          else
            result_hash[field_name] = fetch_choice_item(items, value_id, options)
          end
        end

      end
    end
    result_hash
  end

  def get_lookup_source_values(datasource_value_hash, options = {})
    result_hash = {}
    datasource_value_hash.each do |datasource, value_hash|
      items = []
      lookup_data = requestable.public_send('lookup_attribute') if defined?(requestable) && requestable.respond_to?('lookup_attribute')
      if lookup_data.present?
        value_hash.keys.each do |value_key|
          items << lookup_data[value_key] if lookup_data[value_key].present?
        end
        items = items.compact
        # eg [[#<User id: 6, name: "Pavan"...>], [#<User id: 9, name: "Jack"...>]]
      end
      result_hash = construct_result_hash(datasource, value_hash, options, items, result_hash, lookup_data)
    end
    result_hash
  end

  def construct_result_hash(datasource, value_hash, options, items, result_hash, lookup_data)
    # below line is for placholders resolution during creation of the request when lookup_data will be blank.
    items = fetch_options_list(datasource, value_hash.values.flatten) if lookup_data.blank? && items.blank?
    # eg #<ActiveRecord::Relation [#<User id: 6, name: "Pavan"...>, #<User id: 9, name: "Jack"...>]>
    value_hash.each do |field_name, value_id|
      next unless value_id
      if value_id.is_a?(Array)
        value_list = generate_lookup_value_hash(items, value_id, options)
        result_hash[field_name] = value_list
      else
        result_hash[field_name] = fetch_lookup_choice_item(items, value_id, options)
      end
    end
    result_hash
  end

  def generate_value_hash(items, value_id, options)
    value_id.map do |val|
      item = items.detect { |item| item.id == val }
      next unless item

      construct_value_hash(item, val, options)
    end.compact
  end

  def generate_itam_value_hash(items, value_id, options)
    value_id.filter_map do |val|
      pair = items.detect { |id, _name| id.to_i == val }
      construct_itam_value_hash(pair[1], val) if pair
    end
  end

  def generate_lookup_value_hash(items, value_id, options)
    value_id.map do |val|
      # below line is for placholders resolution during creation of the request, where items will be array of ActiveRecords
      next (items.detect { |item| item.id == val }&.then { |item| construct_value_hash(item, val, options) }) if items.is_a?(ActiveRecord::Relation)
      # in show that items would be array of arrays and the array will have ActiveRecords
      resultant_item = nil
      items.each do |item_array|
        item_array.compact.each do |item|
          resultant_item = item if item.id == val
        end
      end
      next unless resultant_item

      construct_value_hash(resultant_item, val, options)
    end.compact
  end

  def construct_value_hash(item, val, options)
    { id: val, value: item.class.format_lookup_display(item, options) }
  end

  def construct_itam_value_hash(name, val)
    { id: val, value: CGI.unescapeHTML(name) }
  end

  def fetch_choice_item(items, value_id, options = {})
    item = items.detect { |item| item.id == value_id }
    construct_choice_item(item, value_id, options)
  end

  def fetch_itam_choice_item(items, value_id, options = {})
    pair = items.detect { |id, _name| id.to_i == value_id.to_i }
    return unless pair
    construct_itam_choice_item(pair[1], value_id, options)
  end

  def construct_itam_choice_item(name, value_id, options = {})
    return { id: value_id, value: CGI.unescapeHTML(name) } if item
    return {id: +"#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}", value: Search::Utils::UNASSIGNED_VALUE} if item.blank? && RequestStore.store[:search_results].present?
    invalid_value if Thread.current[:lookup_validation]
  end

  def fetch_lookup_choice_item(items, value_id, options = {})
    # below line is for placholders resolution during creation of the request, where items will be array of ActiveRecords
    return construct_choice_item(items.detect { |item| item.id == value_id }, value_id, options) if items.is_a?(ActiveRecord::Relation)
    # in show that items would be array of arrays and the array will have ActiveRecords
    resultant_item = nil
    items.each do |item_array|
      item_array.compact.each do |item|
        resultant_item = item if item.id == value_id
      end
    end
    construct_choice_item(resultant_item, value_id, options)
  end

  def construct_choice_item(item, value_id, options = {})
    return { id: value_id, value: CGI.unescapeHTML(item.class.format_lookup_display(item, options)) } if item
    return {id: +"#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}", value: Search::Utils::UNASSIGNED_VALUE} if item.blank? && RequestStore.store[:search_results].present?
    invalid_value if Thread.current[:lookup_validation]
  end

  # To handle multi value lookup choices
  def get_source_values_for_multi_choices(datasource_value_hash)
    result_hash = {}
    datasource_value_hash.each do |datasource, value_hash|
      items = fetch_options_list(datasource, value_hash.values.flatten)
      value_hash.each do |field_name, options_list|
        next unless options_list
        resolved_data = []
        options_list.each do |option|
          value = fetch_choice_item(items, option)
          resolved_data << value if value
        end
        result_hash[field_name] = resolved_data
      end
    end
    result_hash
  end

  def invalid_value
    {id: -1, value: "INVALID_CHOICE" }
  end

  def fetch_options_list(datasource, values)
    datasource_token = DATA_SOURCES_BY_TOKEN[datasource] || ITAM_DATA_SOURCES_BY_TOKEN[datasource]
    datasource_class = (DATA_SOURCE_CLASSES[datasource_token] || ITAM_DATA_SOURCE_CLASSES[datasource_token])&.constantize
    datasource_class.lookup_datasource_objects(values, datasource)
  end

  def get_api_source_values(datasource_value_hash, lookup_from_cache = false)
    result_hash = {}
    datasource_value_hash.each do |datasource, value_hash|
      meta_info = get_view_meta_info(datasource)
      value_array = construct_value_array(lookup_from_cache, datasource, value_hash, meta_info)
      next if value_array.blank?
      result_array = value_array.map { |item| Hash[meta_info.zip(item)] }
      value_hash.each do |field_name, value_id|
        if value_id.is_a?(Array)
          values = []
          value_id.each { |value| values << result_array.detect { |f| f[:id] == value } }
          result_hash[field_name] = values
        else
          result_hash[field_name] = result_array.detect { |f| f[:id] == value_id }
        end
      end
    end
    result_hash
  end

  def construct_value_array(lookup_from_cache, datasource, value_hash, meta_info)
    if lookup_from_cache
      lookup_data = requestable.public_send('lookup_attribute') if defined?(requestable) && requestable.respond_to?('lookup_attribute')
      value_array = construct_lookup_value_array(lookup_data, datasource, value_hash, meta_info)
    else
      value_array = Account.current.send(ACCOUNT_ASSOCIATIONS[datasource]).where(id: value_hash.values.flatten).pluck(*get_api_view_hash[datasource])
    end
    value_array
  end

  # In case of lookup attribute present for a request, we need to form the value array using lookup attribute
  def construct_lookup_value_array(lookup_data, datasource, value_hash, meta_info)
    return Account.current.send(ACCOUNT_ASSOCIATIONS[datasource]).where(id: value_hash.values.flatten).pluck(*get_api_view_hash[datasource]) if lookup_data.blank?
    value_array = []
    datasource_results = []
    value_hash.keys.each do |value_key|
      datasource_results << lookup_data[value_key] if lookup_data[value_key].present?
    end
    datasource_results.flatten.uniq.each do |result|
      result_array = []
      meta_info.each do |attribute|
        result_array << result&.public_send(attribute)
      end
      value_array << result_array
    end
    value_array
  end

  def business_object_choices(field_options, search_term, is_validation, field_value, attributes = {})
    @is_bo_lookup_validation = is_validation
    @bo_lookup_field_options = field_options
    @bo_lookup_parent_form_attributes = attributes

    # field_value is false in some cases
    @bo_lookup_value_array = field_value.is_a?(Array) ? field_value.map(&:to_i) : (field_value || nil).to_s.split(',').map(&:to_i)

    records_data = fetch_co_choices(
      field_options,
      bo_lookup_parent_form_data,
      bo_lookup_conditions,
      bo_lookup_parent_form_id,
      bo_lookup_parent_form_module,
      search_term
    )

    result_hash = { results: records_data }
    result_hash[:next_page_link] = @link if @link
    return result_hash if !is_validation

    arrays_equal?(@bo_lookup_value_array, records_data.map { |x| x[:id] })
  end

  def service_item_id
    if @item.present?
      @item.is_a?(Catalog::Item) ? @item.id.to_s : @item.item_id.to_s
    elsif @requested_item.present?
      @requested_item.item_id.to_s
    end
  end

  def field_values_hash(validate, attributes = {})
    if validate
      attributes.present? ? attributes : params.dig("catalog_requested_item", "requested_item_value_attributes") || params.dig("requested_item_values", service_item_id, "requested_item_value_attributes")
    else
      params["field_hash"]
    end
  end

  private

  # override this method to use your custom_view hash
  def get_api_view_hash
    DATA_SOURCES_VIEW_SELECT
  end

  def get_view_meta_info(datasource)
    get_api_view_hash[datasource].map { |f|  f.is_a?(String) ? f.split(/\bas\b/)[-1].strip.to_sym : f }
  end

  def bo_id_from_datasource(data_source)
    data_source.to_s.split('_').last
  end

  def bo_lookup_datasource?(data_source)
    data_source.to_s&.starts_with?('bo_')
  end

  def bo_lookup_conditions
    return [] if !@is_bo_lookup_validation && params['source'].eql?('automator') && !params['module'].eql?('ticket')

    conditions_hash = parse_conditions(@bo_lookup_field_options['conditions']) || {}
    if conditions_hash.is_a?(Array)
      conditions = conditions_hash
    else
      conditions = User.current&.agent? ? conditions_hash.fetch('agent', []) : conditions_hash.fetch('requester', [])
    end

    if @is_bo_lookup_validation && @bo_lookup_value_array.present?
      conditions.push(
        {
          name: 'bo_display_id',
          value: @bo_lookup_value_array
        }
      )
    end

    conditions
  end

  def bo_lookup_parent_form_id
    return FormService::EmpOnboardingConstants::INITIATOR if bo_lookup_eob_context?

    case @module_record&.module_type || params['module']
    when 'ticket'
      'ticket'
    when 'change'
      'change'
    else
      service_item_id || params['item_id']
    end
  end

  def bo_lookup_parent_form_module
    if bo_lookup_eob_context?
      'employee_onboarding'
    elsif @module_record&.module_type.eql?('ticket')
      'ticket'
    elsif @module_record&.module_type.eql?('change')
      'change'
    else
      params['module']
    end
  end

  def bo_lookup_parent_form_data
    form_data =
      case
      when bo_lookup_eob_api_validation? then @values
      when bo_lookup_eob_import? then @form_field_values
      else field_values_hash(@is_bo_lookup_validation, @bo_lookup_parent_form_attributes)
      end

    form_data || {}
  end

  def bo_lookup_eob_context?
    bo_lookup_eob_api_validation? || bo_lookup_eob_import?
  end

  def bo_lookup_eob_api_validation?
    is_a?(FormFieldValidator) && @current_field.is_a?(ServiceFormField) && @current_field.eob_form.present?
  end

  def bo_lookup_eob_import?
    is_a?(Import::EmployeeOnboarding) && @params_hash&.key?(:employee_onboarding)
  end

  # This method extracts conditions and modify ci_type condition to ci_type_ref_id.
  #
  # INPUT :
  # Array type :
  # conditions: [{"name"=>"ci_type_id", "operator"=>"is", "value"=>"3"}]
  #
  # Hash type :
  # conditions: {
  #  "agent" => [{"name"=>"ci_type_id", "operator"=>"is", "value"=>"3"}],
  #  "requester" => [{"name"=>"ci_type_id", "operator"=>"is", "value"=>"3"}]
  # }
  # OUTPUT :
  # Array type :
  # conditions: [{"name"=>"ci_type_ref_id", "operator"=>"is_greater_than_or_equal", "value"=>"115000000000000"}, {"name" => "ci_type_ref_id", "operator" => "is_less_than_or_equal", "value" => 115999999999999}]
  #
  # Hash type :
  # conditions: {
  #  "agent" => [{"name"=>"ci_type_ref_id", "operator"=>"is_greater_than_or_equal", "value"=>"115000000000000"}, {"name" => "ci_type_ref_id", "operator" => "is_less_than_or_equal", "value" => 115999999999999}],
  #  "requester" => [{"name"=>"ci_type_ref_id", "operator"=>"is_greater_than_or_equal", "value"=>"115000000000000"}, {"name" => "ci_type_ref_id", "operator" => "is_less_than_or_equal", "value" => 115999999999999}]
  # }
  def extract_and_modify_ci_type_conditions(conditions)
    if conditions.is_a?(Hash)
      %w[agent requester].each do |type|
        conditions[type] = Array(conditions[type])
        modify_ci_type_conditions(conditions[type])
      end
    else
      conditions = Array(conditions)
      modify_ci_type_conditions(conditions)
    end

    conditions
  end

  def modify_ci_type_conditions(conditions_array)
    ci_type_conditions = conditions_array.select { |hash| hash["name"] == "ci_type_id" }
    return unless ci_type_conditions.any?

    conditions_array.reject! { |hash| hash["name"] == "ci_type_id" }
    conditions_array.concat(Cmdb::CiType.find(ci_type_conditions.first["value"]).ref_id_fql_conditions)
  end

  # if a single workspace id is passed then below will build condition with single ws id and operator - is
  # if array of workspace ids are passed then below will build condition with multiple ws ids and operator - in
  def build_condition(field_options, name, operator, value)
    field_options['conditions'] << { 'name' => name, 'operator' => operator, 'value' => value }
  end

  def permissible_workspaces
    WorkspaceStrategies::Helpers::User.fetch(:all_accessible_workspaces, current_user)
  end

  def append_user_condition(field_options, condition)
    conditions = parse_conditions(field_options['conditions']) || []
    user_type = User.current&.agent? ? 'agent' : 'requester'
    if conditions.is_a?(Hash)
      conditions[user_type] = (conditions[user_type] || []) << condition
    else
      conditions << condition
    end
    field_options['conditions'] = conditions.to_json
  end

  def portal_scoped_users_search?(field_options)
    Account.current.multiple_portals_itsm_enabled? && users_search?(field_options['data_source'].to_i) && support_portal_request? && ::Portal.current_or_main.login_config.login_type_specific?
  end

  def users_search?(data_source)
    data_source.in?([
      ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters],
      ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents],
      ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]
    ])
  end
end

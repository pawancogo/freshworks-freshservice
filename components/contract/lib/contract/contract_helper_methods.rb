module Contract::ContractHelperMethods

  include Contract::ContractConstants

  def fetch_contract_types
    @contract_types_hash ||= Hash[current_account.cmdb_contract_types_from_cache.map { |type| [ type.name, type.contract_type_id ] }]
  end

  def get_expiry(contract)
    return I18n.t('cmdb.contract.expired') if contract.status == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired]
    return I18n.t('cmdb.contract.not_applicable') if contract.end_date.nil?
    end_date = contract.end_date.to_date
    current_date = Time.zone.now.to_date
    days_count = (end_date - current_date)
    if days_count == 0
      return I18n.t('cmdb.contract.expires_today')
    elsif days_count <= 7
      return "#{I18n.t('cmdb.contract.within')} #{I18n.t('cmdb.contract.7_days')}"
    elsif days_count <= 30
      return "#{I18n.t('cmdb.contract.within')} #{I18n.t('cmdb.contract.30_days')}"
    elsif days_count <= 60
      return "#{I18n.t('cmdb.contract.within')} #{I18n.t('cmdb.contract.60_days')}"
    else
      return formated_date(end_date,{:format => :short_day_separated, :include_year => true})
    end
  end

  def status_class(contract)
    internal_status = Contract::ContractConstants::STATUS_TOKENS_BY_KEY[contract.status]
    if internal_status.in?(Contract::ContractConstants::RED_STATUS)
      :expired
    elsif internal_status.in?(Contract::ContractConstants::GREEN_STATUS)
      :active
    else
      :draft
    end
  end

  def get_none_option
    return @none_option ||= [I18n.t(NONE_OPTION[0]), NONE_OPTION[1]]
  end

  def show_filter_fields(contract_type = nil)
    @show_options ||= populate_default_fields(contract_type) + custom_contract_fields(contract_type)
  end

  def populate_default_fields(contract_type)
    defs = []
    def_cols = Contract::ContractConstants.default_filter_fields + [COMMON_FILTER_FIELD] + ( contract_type.present? ? ((contract_type.contract_type_id == TYPE_KEYS_BY_TOKEN[:software]) ? [ Account.current.itam_powered_from_device42? ? D42_SOFTWARE_FIELD : SOFTWARE_FIELD] : []) : [])
    def_cols.each do |token|
      name = I18n.t(DEFAULT_COLUMNS_KEYS_BY_TOKEN[token])
      container = DEFAULT_COLUMNS_CONTAINER_BY_TOKEN[token]
      defs << {
                  condition: token,
                  name: name,
                  container: container,
                  operator: get_op_list(container),
                  options: get_field_choices({ criteria_key: token}),
                  ff_name: 'default'  }
    end
    defs
  end

  def custom_contract_fields(contract_type)
    return [] if contract_type.nil?
    defs = []
    all_fields = get_all_custom_fields(contract_type, true)
    all_fields.each do |f|
      token = "#{CUSTOM_FIELD_DATA_TABLE}.#{f.column_name}".to_sym
      container = FIELD_DOM_TYPE_TO_FILTER_CONTAINER[f.dom_type]
      defs << {
                  condition: token,
                  name: f.label,
                  container: container,
                  operator: get_op_list(container),
                  options: get_field_choices({ field: f}),
                  ff_name: 'custom'  }
    end
    defs
  end

  def get_all_custom_fields(contract_type, with_choices = false)
    custom_fields = contract_type.custom_contract_type_fields.select { |field| FILTERABLE_CUSTOM_FIELD_TYPES.include?(field.type) }
    construct_dropdown_choices(custom_fields) if with_choices
    custom_fields
  end

  def construct_dropdown_choices(custom_fields)
    @choices = custom_fields.each_with_object({}) { |x, v| v[x.id] = x.custom_field_choices.map { |x| [x.value, x.value] } if x.custom_field_choices.length > 0 } # creates a hash with key as custom contract field id  and value as array of its choices
  end

  def get_field_choices(args = {})
    if args[:criteria_key]
      return current_account.groups_from_cache.collect { | g | [g.id, g.name] } if args[:criteria_key] == :group_id
      return current_account.itil_vendors.collect { | v | [v.id, v.name] } if args[:criteria_key] == :vendor_id
      return Cmdb::CmdbHelper::EXPIRY_RANGE_VALUES.map { | opt | [opt[2], I18n.t(opt[1])] } if args[:criteria_key] == :"cmdb_contract_renewals.end_date"
      return Contract::ContractConstants.status_for_filter_options if args[:criteria_key] == :"cmdb_contract_renewals.status"
    elsif args[:field]
      return @choices[args[:field].id] if args[:field].dom_type == :dropdown_blank
      return Cmdb::CmdbHelper::EXPIRY_RANGE_VALUES.map { | opt | [opt[2], I18n.t(opt[1])] } if args[:field].dom_type == :date
    end
  end

  def get_op_list(name)
    containers = Wf::Config.data_types[:contract_filters][name]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators.first
  end

  def get_all_operators_for(container)
    containers = Wf::Config.data_types[:contract_filters][container]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators
  end

  def numeric_filter_options
    options = {'equal' => 'is',  'greater_than' => 'is_greater_than', 'greater_than_or_eql' => 'is_greater_than_or_equal', 'less_than' => 'is_less_than', 'less_than_or_eql' => 'is_less_than_or_equal'}
    options_for_select options.map { |k, v| [I18n.t("custom_reports.operator.comparison.#{k}"), v] }
  end

  def workspaces_choices_for_filter
    Workspace.dropdown_choices_by_privilege(:view_contracts).unshift(
      [
        I18n.t('js_translations.workspace.all_workspaces'),
        '',
        'data-logo-url' => AssetHelper.cdn_url('workspace/all-workspaces.svg'), 'data-logo-present' => 'true', 'data-logo-id' => ''
      ]
    )
  end

  def group_choices_by_ws(ws_id, **options)
    grps = Workspace.current_workspace(ws_id).groups.collect { |g| [CGI.unescapeHTML(g.name), g.id] }
    grps.unshift(['...', '']) if options[:blank_ellipsis].present?
    grps
  end
end

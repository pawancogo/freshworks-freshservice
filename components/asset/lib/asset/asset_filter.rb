module Asset::AssetFilter
  include Asset::CiTypeToAssetType
  include Asset::Filters::Constants
  include CurrencyMethods
  include MspContentChange
  include Cmdb::CmdbHelper

  ASSET_LIST_BLANK_VALUE = "--".freeze

  ALL_ASSETS_VIEW_COLUMNS_ESM.each do |f|
    if f[:association].present?
      association = Cmdb::ConfigItem.new.association(f[:association]).reflection
      sec_table = association.klass.table_name
      sec_table_id = f[:association_key] ? f[:association_key] : :id
      fk = association.foreign_key
      define_method("#{f[:join]}_join") do |existing_join=nil, join_type="LEFT"|
        if f[:join].eql?("agents")
          " #{join_type} JOIN #{sec_table} as agents on cmdb_config_items.account_id=agents.account_id and cmdb_config_items.#{fk}=agents.id AND agents.helpdesk_agent=true"  if existing_join.blank? || !existing_join.downcase.include?("join #{sec_table} as agents on")
        else
          " #{join_type} JOIN `#{sec_table}` on cmdb_config_items.account_id=`#{sec_table}`.account_id and cmdb_config_items.#{fk}=`#{sec_table}`.`#{sec_table_id}`" if existing_join.blank? || !existing_join.downcase.include?("join #{sec_table} on") || !existing_join.downcase.include?("join `#{sec_table}` on")
        end
        
      end
      define_method("#{f[:column]}_select") do
        if f[:column].eql?("agent_name")
          "agents.name as #{f[:column]}"
        elsif f[:column].eql?(:ci_type_name)
          "#{sec_table}.label as #{f[:column]}"
        else
           "`#{sec_table}`.name as #{f[:column]}"
         end
      end
    end
  end  

  (0..4).each do |level|
    define_method("cmdb_ci_level_#{level}_fields_join") do |existing_join=nil, join_type="LEFT"|
      " #{join_type} JOIN cmdb_ci_level_#{level}_fields ON cmdb_ci_level_#{level}_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_#{level}_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_#{level}_fields on")
    end
  end

  def aws_account_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_1_fields ON cmdb_ci_level_1_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_1_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_1_fields on")
    "#{j} #{join_type} JOIN cloud_services as aws_accounts ON aws_accounts.id = cmdb_ci_level_1_fields.bigint_ci_01 AND aws_accounts.account_id = cmdb_ci_level_1_fields.account_id AND aws_accounts.service_type=#{Integrations::CloudService::SERVICE_TYPE[:aws]}"
  end

  def aws_account_name_select
    "aws_accounts.name as asset_aws_account_name"
  end

  def installed_machine_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_0_fields on")
    "#{j} #{join_type} JOIN cmdb_config_items as installed_machines ON installed_machines.id = cmdb_ci_level_0_fields.bigint_ci_03 AND installed_machines.account_id = cmdb_ci_level_0_fields.account_id "
  end

  def installed_machine_name_select
    "installed_machines.name as asset_installed_machine_name"
  end

  def asset_state_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_0_fields on")
    "#{j} #{join_type} JOIN cmdb_ci_type_field_values as asset_states ON asset_states.state_id = cmdb_ci_level_0_fields.integer_ci_01 AND asset_states.account_id = cmdb_ci_level_0_fields.account_id "
  end

  def asset_state_name_select
    "asset_states.name as asset_asset_state_name"
  end

  def product_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_0_fields on")
    "#{j} #{join_type} JOIN itil_products ON itil_products.id = cmdb_ci_level_0_fields.bigint_ci_01 AND itil_products.account_id = cmdb_ci_level_0_fields.account_id "
  end

  def product_name_select
    "itil_products.name as asset_product_name, itil_products.id as asset_product_id"
  end

  %w(created_user last_updated_user).each do |user_type|
    define_method("#{user_type}_join") do |_existing_join = nil, join_type = "LEFT" |
      column = ( user_type == 'created_user' ) ? 'author_id' : 'last_updated_source_id'
      " #{join_type} JOIN users as #{user_type} on cmdb_config_items.account_id=#{user_type}.account_id and cmdb_config_items.#{column}=#{user_type}.id"
    end

    define_method("#{user_type}_name_select") do
      "#{user_type}.name as #{user_type}_name"
    end
  end

  def sources_sub_query(values)
    source_ids = Cmdb::ConfigItemSource.where(value: values.split(',')).map(&:choice_id)
    "cmdb_config_items.id IN (SELECT DISTINCT(item_id) FROM cmdb_source_mappings WHERE cmdb_source_mappings.source_id IN (#{source_ids.join(',')}) AND cmdb_source_mappings.account_id = #{Account.current.id} AND cmdb_source_mappings.item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:config_item]})"
  end

  def vendor_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_0_fields on")
    "#{j} #{join_type} JOIN itil_vendors ON itil_vendors.id = cmdb_ci_level_0_fields.bigint_ci_02 AND itil_vendors.account_id = cmdb_ci_level_0_fields.account_id "
  end

  def vendor_name_select
    "itil_vendors.name as asset_vendor_name, itil_vendors.id as asset_vendor_id"
  end

  def domain_join(existing_join=nil, join_type="LEFT")
    j = " #{join_type} JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id " if existing_join.blank? || !existing_join.downcase.include?("join cmdb_ci_level_0_fields on")
    "#{j} #{join_type} JOIN itil_domains ON itil_domains.id = cmdb_ci_level_0_fields.bigint_ci_03 AND itil_domains.account_id = cmdb_ci_level_0_fields.account_id "
  end

  def domain_name_select
    "itil_domains.name as asset_domain_name"
  end

  def all_assets_column_list(to_query=false, personalised_field_names=[])
    if to_query
      all_asset_view_column = all_assets_view_columns
      return Hash[all_asset_view_column.map { |c| [c[:name], c.merge({label: I18n.t(c[:label])})] if personalised_field_names.include? c[:name] }.compact] if personalised_field_names.present?
      Hash[all_asset_view_column.map { |c| [c[:name], c.merge({label: I18n.t(c[:label])})] if c[:selected] }.compact]
    else
      Hash[all_assets_view_ui.map { |c| [c[:name], c.merge(label: label_by_column(c))] }]
    end
  end

  def label_by_column(col)
    if col[:name].eql?('department_name') && msp_enabled?
      I18n.t('cmdb.labels.company')
    elsif col[:name].eql?('ci_type_name')
      I18n.t(ci_type_to_asset_type(col[:label].dup))
    else
      I18n.t(col[:label])
    end
  end

  def add_asset_type_fields_to_query(personalised_field_names, fields_hash={}, ci_type = nil)
    if ci_type
      position_itr = fields_hash.length
      ci_type.path_field_objs.each do |field| 
        next if !personalised_field_names.include?(field.name)
        nested_fields = field.nested_fields if field.field_type.eql?('nested_field')
        nested_fields.each do |nf|
          prop = {:name => nf.name, :association => nf.table_name.chop, :join => nf.table_name, :column => "#{nf.table_name}.#{nf.column_name}", :col_type => 'dropdown' }
          fields_hash[nf.name] = prop
        end if nested_fields
        
        prop = { :name => field.name, :association => field.table_name.chop, :join => field.table_name, :column => "#{field.table_name}.#{field.column_name}", :col_type => field.col_type, :field_type => field.field_type }
        if REFERENCED_LEVEL_FIELDS.include? field.field_type
          field_type = field.field_type.sub("default_","")
          prop.merge!({:join => field_type, :column => "#{field_type}_name", :association => nil})
        elsif field.field_type == 'custom_lookup'
          prop[:field_options] = field.field_options
        end
        fields_hash[field.name] = prop
      end
    end
    fields_hash
  end

  def add_asset_type_fields(fields_hash={}, ci_type = nil)
    if ci_type
      position_itr = fields_hash.length
      ci_type.path_field_objs.each do |field| 
        position_itr += 1
        prop = { name: field.name, label: field.label, position: position_itr, selected: false, field_type: field.field_type }
        fields_hash[field.name] = prop
        nested_fields = field.nested_fields if field.field_type.eql?('nested_field')

        if nested_fields
          nested_fields_list = []
          nested_fields.each do |nf|
            nested_fields_list << { :name => nf.name, :label => nf.label}
          end 
          prop.merge!({:nested_fields => nested_fields_list})
        end
      end
    end
    fields_hash
  end

  def personalised_fields(view,ci_type)
    ( view.present? && !trashed_view?(view) ) ? view.columns_list(ci_type, true) : all_assets_column_list(true).values
  end

  def trashed_view?(view)
    view.filter_id == Asset::Filters::Constants::DEFAULT_ASSET_FILTERS_BY_NAME['trash'][:id]
  end

  def column_to_sort_and_order(view)
    [view.data_set["sort"]["column_name"], view.data_set["sort"]["order"]] if view.present? && view.data_set["sort"].present?
  end

  def build_assets_datatable_array config_items, account,selected_fields=nil, from_search=false
    ci_dt_array = []
    if selected_fields
      config_items.each do |ci|
        ci_dt_array.push(asset_details(ci, selected_fields))
      end
    else
      installed_machine_hash = installed_machine_hash(config_items, account)
      config_items.each do |ci|
          ci_dt_array.push({
            "id" => ci.display_id,
            "Display Name" => {"name" => ci.name,"title" => (installed_machine_hash[ci.id].blank? ? ci.name : "#{ci.name} - #{installed_machine_hash[ci.id]}")}, #Installed machine name is suffixed with CI's Title(ToolTip). Temporary change. Need to remove, when adding custom headers feature for Datatable in CMDB.
            "CI Types" => ci.ci_type.label,
            "Location" => ci.location.nil? ? "None" : ci.location.name,
            "Used By" => ci.user.nil? ? "None" : ci.user.deactivated_name,
            "Department" => ci.department.nil? ? "NA" : ci.department.name,
            "Managed By" => ci.agent.nil? ? "None" : ci.agent.name
        })
      end
    end
    ci_dt_array
  end

  def asset_details(ci,selected_fields)
    result = {"id" => ci.display_id}
    default_field_values = Asset::Services::AssetData.new({asset: ci, fields: Asset::FieldsWrapper.new.asset_data_table_fields, is_translate: true, date_only_format: { format: :short_day_separated, include_year: true, translate: true }, date_format: { include_year: true, translate: true }, source: 'data_table' }).call
    selected_fields.each do |field|
      result[field[:name]] = default_field_values[field[:name]] and next if default_field_values.key?(field[:name])
      if(field[:name] == 'workspace')
        field_value = fetch_workspace_field_value(ci)
      elsif field[:association] && field[:association].match(/cmdb_ci_level_(\d)_field/i) # level fields
        field_value = ci.send("#{field[:association]}").send(field[:column].gsub("#{field[:association]}s.","")) rescue nil
      elsif (field[:column].present?) # product,vendor, asset state, ci_type_name, location_name
        field_value = get_value_by_column(ci, field)
      elsif field[:constant_method].present? # business impact
        field_value = ci.send(field[:constant_method])
      else # name
        field_value = ci.send(field[:name])
      end
      field[:col_type] = "date_only" if field[:name] == "end_of_life"
      case field[:col_type]
        when "date"
          result[field[:name]] = formated_date(field_value, {include_year: true, translate: true})
        when "date_only"
          result[field[:name]] = formated_date(field_value, {format: :short_day_separated, include_year: true, translate: true})
        when "checkbox"
          result[field[:name]] =  field_value ? I18n.t("common_values.yes") : I18n.t("common_values.no")
        else
          case field[:field_type]
            when "default_warranty"
              field_value = Cmdb::CmdbHelper.warranty_display_value(field_value)
            when "default_cost"
              field_value = field_value.present? ? cost_currency(field_value) : ASSET_LIST_BLANK_VALUE
            when "default_aws_region"
              field_value = field_value.present? ? Itil::AwsConstants::REGION_NAMES_BY_ID[field_value.to_i] : ASSET_LIST_BLANK_VALUE
            when "default_health"
              field_value = field_value.presence ? Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[field_value] : Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational]
              field_value = I18n.t("ci_type_fields.health.#{field_value}")
            when "custom_lookup"
              field_value = field_value.present? ? get_value_by_lookup_field_name(field[:name], field_value)&.dig(:value) : ASSET_LIST_BLANK_VALUE
          end
          result[field[:name]] =  field_value.present? ? (field_value.is_a?(Array) ? field_value : field_value.to_s) : ASSET_LIST_BLANK_VALUE
      end
    end
    result
  end

  def get_value_by_column ci, field
    if (REFERENCED_LEVEL_FIELDS.include?("default_#{field[:column].gsub("_name","")}"))
      field_id = ci.send("asset_#{field[:column]}".gsub("name","id")) if [:product_name,:vendor_name].include?(field[:column].to_sym)
      field_name = ci.send("asset_#{field[:column]}")
    else
      field_id = ci.send("#{field[:association]}")&.id if (field[:association].present? && LINKABLE_MODELS.include?(field[:association]))
      field_name =  ci.send("#{field[:column]}")
    end
    (!is_native_mobile? && field_id.present?) ? [field_id, field_name] : field_name
  end
  
  #Costly Operation - Temporary method to fetch installed machine names of Software CIs from the fetched config items. Need to remove, when adding custom headers feature for Datatable in CMDB. 
  def installed_machine_hash config_items, account
    display_id_mapper_hash, ci_id_mapper_hash, result_mapper_hash = {}, {}, {} #For all the Hashes key will be Software Config Item's ID. For display_id_mapper_hash value is Installed machine's display id, for ci_id_mapper_hash value is installed machine's CI id, for result_mapper_hash value is installed machine CI Name
    config_items.each do |ci|
      if ci.software?
        display_id = ci.installed_machine_display_id #fetches installed machine's display id from alias name. In most of the cases display id can be fetched from alias_name itself, if alias_name is proper.
        display_id == 0 ? next : (display_id.blank? ? nil : (display_id_mapper_hash[ci.id] = display_id) && next) #Proceed with next CI if display_id is 0(No Installed Machine), else if display_id id is nil(Not sure about installed machine display id, but can be present) proceed next line.If display_id is not nil && not equal to 0, then push display id in display_id_mapper_hash with CI id and proceed with.
        ci_id = ci.installed_machine_id #Additional case, to find installed machine, if there is some problem with alias name, or account id and installed machine display id is same. Will trigger query to fetch Installed machine from level field.
        ci_id_mapper_hash[ci.id] = ci_id unless ci_id.blank?
      end 
    end
    display_ids, ci_ids, display_ids_blank  = display_id_mapper_hash.values.uniq, ci_id_mapper_hash.values.uniq, display_id_mapper_hash.blank? 
    id_conditions = (display_ids_blank == ci_ids.blank?) ? (display_ids_blank ? nil : ["display_id IN (?) OR id IN (?)",display_ids,ci_ids])
                                                         : (display_ids_blank ? ["id IN (?)",ci_ids] : ["display_id IN (?)",display_ids])
    account.config_items.active.select("id, name, display_id").where(id_conditions).each do |ci|
      display_id_mapper_hash.keys.select{ |key| display_id_mapper_hash[key] == ci.display_id }.each{|id| result_mapper_hash[id] = ci.name}
      ci_id_mapper_hash.keys.select{ |key| ci_id_mapper_hash[key] == ci.id }.each{ |id| result_mapper_hash[id] = ci.name } 
    end unless id_conditions.blank?
    result_mapper_hash
  end

  def fetch_workspace_field_value(asset)
    workspace = asset.workspace
    return '{}' if workspace.nil?
    return WorkspaceBlueprint.render(workspace, { view: :legacy_workspace_dropdown })
  end
end

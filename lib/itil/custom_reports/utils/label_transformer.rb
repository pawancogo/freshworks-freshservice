module Itil::CustomReports::Utils::LabelTransformer

  include Itil::CustomReports::Utils::ModuleFieldsFetcher
  include Asset::CiTypeToAssetType

  LABEL_TRANSFORM_FIELDS  = [:ci_type_id, :department_id]
  LABEL_TRANSFORM_ASSETS  = [:ci_type_id, :display_id]
  LABEL_TRANSFORM_MSP     = [:department_id, :requester_id, :req_location_id, :req_email,:requester]

  def field_translator field_hash,key=nil,result_hash={}
    return result_hash if field_hash.empty?
    field_hash.each{|key,value| result_hash[key] = I18n.t(value)}
    result_hash
  end

  def i18n_key_transform field
    if msp? && LABEL_TRANSFORM_MSP.include?(field.to_sym) 
      "#{field}_msp"
    elsif defined?(module_type) && (module_type == 5) && is_assets_enabled? && LABEL_TRANSFORM_ASSETS.include?(field.to_sym)
      "#{field}_assets"
    else
      field
    end
  end

  def msp?
    defined?(@is_msp) ? @is_msp : @is_msp = Account.current.try(:features_included?, :msp_plugin)
  end

  def translate_change_table_headers table_headers
    default_fields = Itil::CustomReports::Constants::ChangeConstants::NATIVE_FIELDS_BY_ETL_FIELDS
    group_by = table_headers[:group_by]
    table_headers[:attr_list].each do |field|
      field[:label] = I18n.t("custom_reports.changes.#{i18n_key_transform(field[:name])}") if default_fields.has_value?(field[:name].to_sym)
    end
    if group_by.present? && default_fields.has_value?(group_by[:name].to_sym)
      group_by[:label] = I18n.t("custom_reports.changes.#{i18n_key_transform(group_by[:name])}")
    end
    table_headers
  end

  def translate_cmdb_table_headers table_headers
    default_fields = Itil::CustomReports::Constants::CmdbConstants::NATIVE_FIELDS_BY_ETL_FIELDS
    group_by = table_headers[:group_by]
    ci_type_fields = cmdb_ci_type_fields
    table_headers[:attr_list].each do |field|
      field[:name] = "asset_tag" if field[:field_type].eql?("default_asset_tag")
      field_name = field[:name]
      if default_fields.has_value?(field_name.to_sym) || field_name.eql?('name')
        field[:label] = I18n.t("custom_reports.cmdb.field.#{i18n_key_transform(field_name)}") 
      else
        field_obj = ci_type_fields.detect{|i| i[:name].eql?(field_name)}
        field[:label] = field_obj.try(:label)
      end
    end
    if group_by.present? && default_fields.has_value?(group_by[:name].to_sym)
      group_by[:label] = I18n.t("custom_reports.cmdb.field.#{i18n_key_transform(group_by[:name])}") 
    end
    table_headers
  end

  def get_custom_label custom_fields
    return {} if custom_fields.blank?
    custom_fields.each_with_object({}) { |a_r, h|  
      h[a_r.name.to_sym] = a_r.label
    }
  end

  def selected_item_custom_fields(item) 
   @selected_item_custom_fields ||= Account.current.catalog_item_fields.where("item_id = ?",item).includes(:nested_fields)
   nested_item_fields = @selected_item_custom_fields.select {|i| i[:field_type] == "nested_field" }
   nested_item_fields.map { |item_field| @selected_item_custom_fields |= item_field.nested_fields }
   @item_custom_map ||= get_custom_label(@selected_item_custom_fields)
  end

  def translate_ticket_table_headers table_headers
    custom_fields = Account.current.ticket_fields.custom_and_non_filterable_fields.includes([:nested_ticket_fields])
    custom_fields << Account.current.ticket_fields.category_field if Account.current.features_included?(:default_category)
    nested_fields = custom_fields.select { |item| Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(item.field_type)}
    nested_fields.map { |item| custom_fields.concat(item.nested_ticket_fields) }
    cf_fields = get_custom_label(custom_fields) 
    default_fields = Itil::CustomReports::Constants::TicketConstants::NATIVE_FIELDS_BY_ETL_FIELDS
    user_fields = Itil::CustomReports::Constants::TicketConstants::USER_NATIVE_FIELDS_BY_ETL_FIELDS
    sr_default_fields = Itil::CustomReports::Constants::TicketConstants::SR_DEFAULT_FIELDS_BY_ETL_FIELDS
    group_by = table_headers[:group_by]
    table_headers[:attr_list].each do |field|
      field_name = field[:name]
      if default_fields.has_key?(field_name.to_sym) || field_name.eql?('display_id') || sr_default_fields.key?(field_name.to_sym) || 
                                                        user_fields.key?(field_name.to_sym)
        field[:label] = I18n.t("custom_reports.ticket.field.#{i18n_key_transform(field_name)}") 
      elsif field.key?(:sr_item_id) # SR Custom Fields
        selected_item_custom_fields(field[:sr_item_id])
        field[:label] = @item_custom_map[field_name.to_sym]
      else #ticket custom fields
        field[:label] = cf_fields[field_name.to_sym]  
        if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?field[:field_type]
          field[:nested_fields].each do | nf |          
            nf[:label] = cf_fields[nf[:name].to_sym]
          end
        end
      end
    end

    group_by_name = group_by[:name]
    if group_by.present?
      if default_fields.has_key?(group_by_name.to_sym) || sr_default_fields.key?(group_by_name.to_sym) ||
                                                 user_fields.key?(group_by_name.to_sym)
        group_by[:label] = I18n.t("custom_reports.ticket.field.#{i18n_key_transform(group_by_name)}")
      elsif group_by.key?(:sr_item_id)
        selected_item_custom_fields(group_by[:sr_item_id])
        group_by[:label] = @item_custom_map[group_by_name.to_sym]
      else
        group_by[:label] = cf_fields[group_by_name.to_sym]  
      end
    end
    table_headers
  end

  def translate_contract_table_headers table_headers
    default_fields = Itil::CustomReports::Constants::ContractConstants::NATIVE_FIELDS_BY_ETL_FIELDS
    group_by = table_headers[:group_by]
    table_headers[:attr_list].each do |field|
      field[:label] = I18n.t("custom_reports.contract.field.#{field[:name]}") if default_fields.has_value?(field[:name].to_sym)
    end
    if group_by.present? && default_fields.has_value?(group_by[:name].to_sym)
      group_by[:label] = I18n.t("custom_reports.contract.field.#{group_by[:name]}")
    end
    table_headers
  end

end

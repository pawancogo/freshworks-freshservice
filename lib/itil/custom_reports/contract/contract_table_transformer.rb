class Itil::CustomReports::Contract::ContractTableTransformer  < Itil::CustomReports::TableTransformer 
  
  include Itil::CustomReports::Contract::ContractPostTransform
  include Itil::CustomReports::Contract::TransformerHelper
  include Itil::CustomReports::Constants::ContractConstants
  include Contract::ContractConstants

  attr_reader :default_filter_map, :default_field_map, :default_date_filters, :etl_hits, :properties_map, :ci_filters, :contract_filters, :final_filters

  def initialize(args)
    args[:sub_module_type] = "slm"
    args[:eager_load] = false
    super(args)
    @etl_hits = {}
    @properties_map = {}
    @default_filter_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
    @default_date_filters = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
    @default_field_map    = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
    @ci_filters           = []
    @contract_filters     = []
    @final_filters        = []

  end

  def get_readable_report report_hash, result_arr = []
    # get_record_values report_hash
    date_columns  = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
    default_fields  = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)

    product_ids = get_item_ids(report_hash,:product_id)
    @product_map = mapped_product_hash(product_ids)
    # vendor_ids = get_item_ids(report_hash,:vendor_id)
    # @vendor_map = mapped_product_hash(vendor_ids)

    report_hash.each do |record|
      per_record = {}
      record.each do |key,value|
        if default_fields.has_key?(key) 
          transformed_key = default_fields[key]
          if [:product_id].include?(key)
            per_record[:product_link_to] = value.to_i
            per_record[transformed_key] = fetch_equivalents(transformed_key,value)
          elsif [:compliance_status].include?(key)
            per_record[transformed_key] = fetch_equivalents(transformed_key,value)
            per_record[:compliance] = value.to_i
          # elsif [:vendor_id].include?(key)
          #   per_record[transformed_key] = fetch_equivalents(transformed_key,value)
          elsif [:purchased, :available].include?(key)
            per_record[transformed_key] = (record[:license_type].eql?(LICENSE_TYPE_TOKEN_OPTIONS[:volume].to_s) && record[:compliance_status].to_i != 4) ? value  : "--"
          else
            per_record[transformed_key] = value
          end
          per_record[transformed_key] = formated_date(Time.parse("#{value} UTC"),{:include_year=>true,:format => :short_day_with_time}) if date_columns.include?(key) && value.present?
        end
      end
      result_arr << per_record
    end # End of report_hash loop
    table_group_by.present? ? group_by_format(result_arr) : result_arr
  end


  def fetch_display_filter tranformed_arr =[]
    filter_hash.each do |c_filter|
      cf_name = c_filter[:name].to_sym
      operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(c_filter[:operator].to_sym)

      if default_filter_map.has_key?(cf_name)
        if DATE_FILTERS.include?(cf_name)
          filter_name = I18n.t("custom_reports.contract.filter.filter_date.#{cf_name}")
          value = c_filter[:value]
        else
          filter_name = I18n.t("custom_reports.contract.filter.#{cf_name}")
          value = c_filter[:value].eql?("-1") ? nil : fetch_filter_value(cf_name,c_filter)
        end
        display_name = "#{filter_name} #{operator_suffix}"
        tranformed_arr << {
          :name     => display_name,
          :operator => c_filter[:operator],
          :value    => value || I18n.t('none'),
          :is_date  => default_date_filters.include?(cf_name)
        }
      end 
    end
    tranformed_arr
  end

  def fetch_filter_value cf_name, filter
    if filter[:value].is_a?(Array)
      filter[:value].collect{|i| i.eql?("-1") ? I18n.t('none') : fetch_equivalents(cf_name,i)}.compact.join(",")
    else
      fetch_equivalents(cf_name,filter[:value])
    end
  end



  def transform_field
    query_param[:request_params][:table_columns] = {}
    query_param[:request_params][:table_columns][:etl_hits] = fetch_eager_load_fields
  end

end

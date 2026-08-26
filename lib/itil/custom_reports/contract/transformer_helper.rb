module Itil::CustomReports::Contract::TransformerHelper

	include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::Constants::ContractConstants
	
  def transform_filter
    remove_default_date_filter
    filter_hash.each do |c_filter|
      cf_name = c_filter[:name].to_sym
      if default_filter_map.has_key?(cf_name)
        etl_col_name = default_filter_map[cf_name]
        c_filter[:name] = etl_col_name
        transform_time_filter(c_filter) if default_date_filters.include?(cf_name)
        if (CONTRACT_FILTERS.include?(cf_name))
          @contract_filters << c_filter
        elsif (CONFIG_ITEM_FILTERS.include?(cf_name))
          @ci_filters << c_filter
        elsif (FINAL_FILTERS.include?(cf_name))
          @final_filters << c_filter
        end
      end
      query_param[:request_params][:ci_filters] = @ci_filters
      query_param[:request_params][:contract_filters] = @contract_filters
      query_param[:request_params][:final_filters] = @final_filters
    end
  end

  def transform_time_filter filter
    if DATE_OPERATORS.has_key?(filter[:operator].to_sym)            
        date_hash = fetch_date_range(filter)
        filter[:start_date] = date_hash[:start_date]
        filter[:end_date]   = date_hash[:end_date]
    end
  end

end
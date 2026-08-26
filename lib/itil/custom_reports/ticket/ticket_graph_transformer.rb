class Itil::CustomReports::Ticket::TicketGraphTransformer < Itil::CustomReports::GraphTransformer

  include Itil::CustomReports::Ticket::TicketPostTransform
  include Itil::CustomReports::Ticket::TransformerHelper

  attr_reader :custom_fields,:default_filter_map,:default_date_filters,:default_field_map,
              :grp_by_cust_dropdown,:etl_hits,:untransformed_group_by,:sr_filter_map,:sr_custom_fields,
              :sr_field_map,:dimension_data

  def initialize (args)
    @custom_fields = Account.current.ticket_fields.custom_fields
    @sr_custom_fields = Account.current.catalog_item_fields.visible.includes([:nested_fields])
    @custom_fields << Account.current.ticket_fields.category_field if Account.current.features_included?(:default_category)
    super(args)
    @etl_hits = {}
    @dimension_data = {}
    @default_filter_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
    @default_date_filters = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
    @default_field_map    = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
    @sr_filter_map = SR_FILTER_TO_ETL_MAPPING
    @sr_field_map = SR_CHART_NATIVE_FIELDS_BY_ETL_FIELDS
    init_dimension_data
  end

  def field_display_names
    default_fields.keys + Itil::CustomReports::Ticket::TicketChartMetrics::AGGREGATE + sr_field_map.keys  + dimension_data[:user_field_map].keys
  end

  def transform_chart_metrics
    extract_chart_metrics
    @untransformed_group_by = group_by.to_sym
    query_param[:request_params][:chart_clause] = {}
    @all_custom_fields = custom_fields_name_vs_col_name
    @custom_var = @all_custom_fields[:ticket]
    @sr_custom_var = @all_custom_fields[:service_request_items]
    {:group_by => group_by,:time_line => time_line, :aggregate_on => aggregate_on}.each do |key,value|
      if value
        value_sym = value.to_sym 
        transformed_value = nil
        if default_fields.include?(value_sym) 
          transformed_value = default_fields[value_sym] 
        elsif dimension_data[:user_field_map].key?(value_sym)
          transformed_value = dimension_data[:user_field_map][value_sym]
        elsif sr_field_map.has_key?(value_sym)
          transformed_value = sr_field_map[value_sym]
        elsif @sr_custom_var[value].present?
          transformed_value = @sr_custom_var[value][:column_name]
          query_param[:request_params][:chart_clause][:grp_by_field_type] = @sr_custom_var[value][:field_type]  if key.eql?(:group_by)
        else
          if @custom_var[value].present?
            transformed_value = @custom_var[value]
            query_param[:request_params][:chart_clause][:grp_by_field_type] = @custom_var[value][:field_type]  if key.eql?(:group_by)
          end
          transformed_value = @custom_var[value].present? ?  @custom_var[value][:column_name] : nil
        end
        eval("@#{key.to_s} = transformed_value") if transformed_value
      end
    end
    query_param[:request_params][:chart_clause].merge!(fetch_transformed_clause)
  end

  def custom_fields_name_vs_col_name 
    custom_hash = {}
    sr_custom_hash = {}
    sr_item_id = get_item_id_from_filter_hash
    checkbox_fields = [:fr_escalated,:is_escalated,:first_response_status,:resolution_status]
    if checkbox_fields.include?(group_by.to_sym)
      query_param[:request_params][:chart_clause][:grp_by_field_type] = "custom_checkbox" 
    end
    chart_etl_cols = []
    sr_chart_etl_cols = []
    user_etl_cols = []
    [group_by,time_line,aggregate_on].each do |item|
        if item
          item_name = item.to_sym
          if default_field_map.has_key?(item_name)
            chart_etl_cols << default_field_map[item_name]
          elsif sr_field_map.has_key?(item_name) 
            sr_chart_etl_cols << sr_field_map[item_name]
          elsif dimension_data[:user_field_map].key?(item_name)
            user_etl_cols << dimension_data[:user_field_map][item_name]
          else
            selected_val = custom_fields.select{|i| i.name == item}.first #ticket custom fields
            if selected_val.present?
                col_name = selected_val.flexifield_def_entry.flexifield_name
                chart_etl_cols << col_name
                custom_hash[item] = {
                                :actual_name => group_by.to_sym,
                                :column_name => col_name.to_sym,
                                :label => selected_val.label,
                                :field_type => selected_val.field_type
                                }
                @grp_by_cust_dropdown = selected_val if selected_val.field_type.eql?("custom_dropdown")
            elsif (selected_item_obj = sr_custom_fields.detect { |i| i.name == item && (!sr_item_id || sr_item_id == i.item_id) }).present?
              col_name = selected_item_obj.column_name
              sr_chart_etl_cols << col_name
              sr_custom_hash[item] = {
                                  :actual_name => item.to_sym,
                                  :column_name => col_name.to_sym,
                                  :label => selected_item_obj.label,
                                  :field_type => selected_item_obj.field_type                          
                                  }
              @grp_by_cust_dropdown = selected_item_obj if selected_item_obj.field_type.eql?("custom_dropdown")
            end
          end
        end
    end
    etl_hits[:grouping_cols] = chart_etl_cols  
    etl_hits[:sr_grouping_cols] = sr_chart_etl_cols 
    etl_hits[:user_grouping_cols] = user_etl_cols
    query_param[:request_params][:chart_etl_hits] = etl_hits
    { :ticket => custom_hash , :service_request_items => sr_custom_hash } 
  end

  def group_by_date_check group_by_on
    @is_group_by_date = chart_type.eql?(:line_chart) || default_date_filters.has_key?(group_by_on.to_sym) || ((group_by_on =~ /^ff_date/) == 0) || ((group_by_on =~ /^datetime_ri/) == 0)
  end

  def title_translate operator
    default_field_name = field_display_names
    value = operator.eql?(:group_by) ? untransformed_group_by : "#{eval(operator.to_s)}".to_sym
    if default_field_name.include?(value.to_sym)
      value = untransformed_group_by if operator.eql?(:group_by) 
      return  I18n.t("custom_reports.graph.#{module_type.pluralize}.#{operator}.#{i18n_key_transform(value)}")
    else
      comparison_key = operator.eql?(:group_by) ? :actual_name : :column_name
      cust_value = @custom_var.values.find{|i| i[comparison_key] == value}
      cust_value ||= @sr_custom_var.values.find{|i| i[comparison_key] == value}
      return cust_value[:label] if cust_value.present?
    end
  end


  def get_chart_readable_report group_by,data_series, attr_map = {}
    group_by_attr   =  group_by.to_sym
    init_record_hash(data_series) if AFTER_FETCH_HITS.include?(untransformed_group_by) || grp_by_cust_dropdown.present? 
    data_series.delete_if do |item|
        flag = false
        if item[:name].eql?("-1")
            item[:name] = I18n.t('custom_reports.others')
        elsif item.has_key?(:nameless)
            item[:name] = I18n.t("none")
            item.delete(:nameless)
        else
            attr_name = item[:name]
            if attr_name.present?
                if default_field_map.has_key?(untransformed_group_by) || sr_field_map.has_key?(untransformed_group_by) ||
                                               dimension_data[:user_field_map].has_key?(untransformed_group_by)
                    attr_value = fetch_equivalents(untransformed_group_by,attr_name)
                    # color_param = fetch_item_color(attr_value) || nil
                    item[:color] = nil 
                    attr_map[attr_value] = attr_name.to_i  if attr_value.present? and !default_date_filters.include?(group_by_attr)
                else #Custom Fields
                    column_hash = @custom_var.values.find{|i| i[:column_name].to_sym.eql?(group_by_attr)}
                    column_hash ||= @sr_custom_var.values.find{|i| i[:column_name].to_sym.eql?(group_by_attr)}
                    if column_hash.present? 
                        case column_hash[:field_type].to_sym
                        when :custom_dropdown
                            attr_value = @properties_map[:picklist_map][attr_name.to_i]
                        when :custom_checkbox
                            attr_value = attr_name.eql?("t") || attr_name.to_i > 0 ? I18n.t('custom_reports.checkbox.selected') : I18n.t('custom_reports.checkbox.not_selected')
                        end
                    end
                end
                attr_value.present? ? item[:name] = attr_value : flag = true
            end
        end
        flag
    end
    data_series
  end

  def init_record_hash data_series
      @properties_map={}
      prop_ids = data_series.collect{|i| i[:name].to_i}.compact
      case untransformed_group_by
          when :status
              @properties_map[:status_map] = mapped_status_hash
          when :group_id
              @properties_map[:group_map] = mapped_group_hash(prop_ids)
          when :agent_id
              @properties_map[:agent_map] = mapped_agent_hash(prop_ids)
          when :department_id
              @properties_map[:department_map]  = mapped_department_hash(prop_ids) 
          when :survey_result
              @properties_map[:survey_result_map] = mapped_survey_result_hash
          # when :req_location_id
          #     @properties_map[:req_location_map] = mapped_location_hash(prop_ids)
      end
      @properties_map[:picklist_map] = grp_by_cust_dropdown.picklist_values.collect{|i| [i.id,i.value]}.to_h if grp_by_cust_dropdown.present?
  end

  private

  def get_item_id_from_filter_hash
    item = nil
    if filter_hash
      begin
        item = filter_hash.find { |filter|  filter[:fieldtype] == "sr_service_item" && filter[:operator] == "is" }
      rescue
        item = nil
      end
    end
    return item ? item[:value]&.to_i : item
  end

end
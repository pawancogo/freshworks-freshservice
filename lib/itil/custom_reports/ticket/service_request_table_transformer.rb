module Itil::CustomReports::Ticket::ServiceRequestTableTransformer

  include Itil::CustomReports::Constants::TicketConstants

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def fetch_service_request_items_display_filter(c_filter, tranformed_arr, item_id = nil)
    return unless c_filter
    cf_name = c_filter[:name].to_sym
    operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(c_filter[:operator].to_sym)
    if sr_filter_map.key?(cf_name)  #default fields
      filter_name = I18n.t("custom_reports.ticket.filter.#{i18n_key_transform(cf_name)}")
      value = c_filter[:value].eql?("-1") ? nil : fetch_equivalents(cf_name,c_filter[:value])
      if value.present? && c_filter[:value].is_a?(Array) 
        value << I18n.t('none') if c_filter[:value].include?("-1")
        value = value.join(',')
      end
      display_name = "#{filter_name} #{operator_suffix}"
      tranformed_arr << {
        :name     => display_name,
        :operator => c_filter[:operator],
        :value    => value || I18n.t('none'),
        :is_date  => false
      }
    elsif (field_obj = (item_id ? sr_custom_fields.where("item_id=?", item_id) : sr_custom_fields).find { |f| f.name == c_filter[:name] && f.field_type == c_filter[:fieldtype] }).present?
      value = custom_filter_value(c_filter,field_obj)
      tranformed_arr << {
        :name       => operator_suffix.present? ? "#{field_obj.label} #{operator_suffix}" : field_obj.label,
        :operator   => c_filter[:operator],
        :value      => value || I18n.t('none'),
        :is_date    => field_obj.field_type.eql?("custom_date"),
        :nested_fields => c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {}
      }
    end
    
    if c_filter.key?(:subconditions)
      sub_condts = c_filter[:subconditions]
      if sub_condts 
        sub_condts.each do |item_id,item_filters|        
          item_filters.each do |sub_filter|
            fetch_service_request_items_display_filter(sub_filter, tranformed_arr, item_id)
          end
        end
      end
    end
    
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def fetch_service_item_data tkt = nil
    return [] if @sr_field_hash.blank?
    service_item_fields = []
    
    tkt.requested_catalog_items.each do |r_item|
      next unless @tkt_to_r_item_map[tkt.id].include?(r_item.try(:id))
      sr_item = {}
      @sr_field_hash.each do |field|

        if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type]) && 
                        table_group_by[:actual_name].eql?(field[:actual_name]) && !is_group_by_ticket_field
            name = table_group_by[:actual_name].to_sym
        else 
            name = field[:name].to_sym
        end
        if SR_NATIVE_HITS.key?(name)
          value = r_item.send(SR_NATIVE_HITS[name])
          sr_item[name] = fetch_equivalents(name,value,r_item)
        elsif C_ITEM_NATIVE_HITS.key?(name)
          c_item = r_item.item
          value = c_item.send(C_ITEM_NATIVE_HITS[name]) if c_item
          value = value.to_s('F') if value.is_a?(BigDecimal)
          sr_item[name] = fetch_equivalents(name,value,c_item) 
        else#Custom Fields
          field_type = field[:field_type].to_sym
          if ALLOWED_C_FIELDS_FOR_TABLE.include?(field_type)  
            sr_item[name] = fetch_custom_equivalents(name, field_type, r_item) 
            if field[:field_type].eql?("nested_field")
              field[:nested_fields].each do |nf|
                nf.respond_to?(:symbolize_keys!) ? nf.symbolize_keys! : nf
                sr_item[nf[:name].to_sym] = fetch_custom_equivalents(nf[:name].to_sym, nil, r_item)
              end 
            end
          end
        end
      end # end of field hash loop
      service_item_fields << sr_item
    end # end of item loop
    service_item_fields
  end

  def pre_process_field_hash 
    @sr_field_hash = []
    field_hash.delete_if do |field|
      name = (field[:actual_name] || field[:name]).to_sym
      flag = false
      if @sr_default_fields.key?(name) || field.key?(:sr_item_id)
        @sr_field_hash << field
        flag = true
      end
      flag
    end
  end

  def get_sr_custom_map(custom_name_vs_type)
    fields_map = {}
    fields_map [:date_only_arr] = Array.new
    custom_name_vs_type.each do |custom|
      obj = sr_custom_fields.detect {|i| i[:field_type].eql?(custom[:field_type]) && i[:name].eql?(custom[:name].to_s) && i[:item_id].eql?(custom[:item_id]) }
      if obj.present?
        fields_map[:date_only_arr] << obj.name.to_sym if obj.is_date_only?
        fields_map[obj.name.to_sym] = obj.column_name.to_sym 
        if obj.field_type.eql?("nested_field")
          nested_set =  obj.nested_fields 
          nested_set.each do |nf|
            fields_map[nf.name.to_sym] = nf.column_name.to_sym
          end
        end  
      end
    end
    fields_map
  end

  def fetch_data_from_local_db report_hash, result_set = []
    ticket_ids = []
    @tkt_to_r_item_map = {}
    report_hash.delete_if do |i|
      flag = false
      if @tkt_to_r_item_map.key?(i[:ticket_id].to_i)
        flag = true
        @tkt_to_r_item_map[i[:ticket_id].to_i] << i[:requested_item_id].to_i
      else
        ticket_ids << i[:ticket_id]
        @tkt_to_r_item_map[i[:ticket_id].to_i] = [i[:requested_item_id].to_i]
      end
      flag
    end
    if ticket_ids.any?
      field_set = extract_field_hash(report_hash)
      perform_hits(report_hash,field_set,ticket_ids)
      pre_process_field_hash
      @items.each do |item|
        record = {}
        field_hash.each do |field|
          if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type]) && is_group_by_ticket_field
            name = table_group_by[:actual_name].to_sym
          else 
            name = field[:name].to_sym
          end
          field_type = field[:field_type].to_sym
          if ALLOWED_C_FIELDS_FOR_TABLE.include?(field_type)  
            record[name] = fetch_custom_equivalents(name, field_type, item) 
            if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?field[:field_type]
              field[:nested_fields].each do |nf|
                nf.respond_to?(:symbolize_keys!) ? nf.symbolize_keys! : nf
                record[nf[:name].to_sym] = fetch_custom_equivalents(nf[:name].to_sym, nil, item)
              end 
            end
          else 
            etl_column_name = NATIVE_FIELDS_BY_ETL_FIELDS[name]
            if VIRTUAL_HITS.include?(name)
              record[name] = formulate_virtual_field(item,field)
            elsif NATIVE_HITS.has_key?(name)
              value = item.send(NATIVE_HITS[name])
              record[name] =  name.eql?(:ticket_type) ? value : fetch_equivalents(name,value,item)
              if name.eql?(:display_id) && (data = fetch_service_item_data(item)).present? 
                record.store(:service_item_fields,data)
              end  
            elsif ASSOC_HITS.include?(name)
              value = associated_col_value(item,name)
              record[name] = fetch_equivalents(name, value, item) 
            elsif EAGER_LOAD_FIELDS.include?(name)
              rs_row = report_hash.find{|i|  i[:ticket_id].to_i == item.id} || {}
              value = rs_row[etl_column_name] 
              record[name] = eager_load_col_value(rs_row,item,etl_column_name)
            end # End of native hits check
          end # End of Custom Fields check
        end #End of field check
        record[:human_display_label] = item.human_display_id
        result_set << record
      end #End of @item loop
    end
    table_group_by.present? ? fetch_group_by_format(result_set) : result_set
  end

  def fetch_item_based_group_by result_set, formatted_hash
    result_set.each do |rec|
      groupings = rec.delete(:item_grouping)
      next unless groupings
      groupings.each do |group|
        formatted_hash.key?(group) ? formatted_hash[group] << rec : formatted_hash[group] = [rec]
      end
    end
  end

  def is_group_by_ticket_field
    group_by_name = table_group_by[:actual_name].to_sym
    return (!sr_default_fields.key?(group_by_name) && !table_group_by.key?(:sr_item_id))
  end

  def fetch_group_by_format result_set
    formatted_hash = {}
    formatted_arr = [] 
    group_by_name = table_group_by[:actual_name].to_sym
    is_group_by_date = group_by_date_check
    result_set.each do | rec |   
      if is_group_by_ticket_field# ticket field group by
        value = rec[group_by_name]
        obtained_value = is_group_by_date && value.present?  ? formated_date(value,{:include_year=>true,:format => :short_day_with_week},false) : value
        rec.delete(group_by_name)
        formatted_hash.has_key?(obtained_value) ? formatted_hash[obtained_value] << rec : formatted_hash[obtained_value] = [rec]
      else # item field group by
        rec[:service_item_fields].delete_if do |r_item|  # group item level and add possible groups for each ticket
          flag = false
          value = r_item[group_by_name]
          obtained_value = is_group_by_date && value.present?  ? formated_date(value,{:include_year=>true,:format => :short_day_with_week},false) : value
          r_item.delete(group_by_name)
          rec.has_key?(:item_grouping) ? rec[:item_grouping] << obtained_value : rec[:item_grouping] = [obtained_value]
          if r_item.blank?
            flag = true
          end
          flag
        end
        rec[:item_grouping].uniq!
      end
    end
    fetch_item_based_group_by(result_set,formatted_hash) if formatted_hash.blank? #arrange tickets based on possbile groups
    formatted_hash.each do |key,value_arr|
      formatted_arr << {
        group_by_name => key,
        :elements     => value_arr
      }
    end
    formatted_arr
  end 
  
end
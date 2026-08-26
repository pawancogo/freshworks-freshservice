class Itil::CustomReports::Ticket::TicketTableTransformer  < Itil::CustomReports::TableTransformer 

  include Itil::CustomReports::Constants::TicketConstants
  include Itil::CustomReports::Ticket::TicketPostTransform
  include Itil::CustomReports::Ticket::TransformerHelper
  include Itil::CustomReports::Ticket::ServiceRequestTableTransformer

  attr_reader :default_filter_map, :default_date_filters,
              :default_field_map, :etl_hits, :sr_filter_map, :sr_custom_fields,
              :sr_default_fields, :service_request_display,:dimension_data

  def initialize(args)
    @custom_fields = Account.current.ticket_fields.custom_and_non_filterable_fields.includes([:flexifield_def_entry, :nested_ticket_fields, :picklist_values])
    @sr_custom_fields = Account.current.catalog_item_fields.visible.includes([:nested_fields])
    @custom_fields << Account.current.ticket_fields.category_field if Account.current.features_included?(:default_category)
    super(args)
    @etl_hits = {}
    @dimension_data = {}
    @properties_map = {}
    @default_filter_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
    @default_date_filters = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
    @default_field_map    = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
    @sr_filter_map = SR_FILTER_TO_ETL_MAPPING
    @sr_default_fields = SR_DEFAULT_FIELDS_BY_ETL_FIELDS
    service_request_display
    init_dimension_data
  end

  def service_request_display
    #Feature Check to be Added
    service_request_id = Account.current.ticket_types_from_cache.find{|i| i[:value].eql?('Service Request')}.try(:id)
    tkt_type_filter = @filter_hash.find{|i| i[:name] == "ticket_type"}
    @service_request_display = tkt_type_filter ? tkt_type_filter[:value].eql?(service_request_id.to_s) : false
  end
  
  def fetch_eager_load_fields 
    table_etl_hits = []
    field_hash.each do |field|
      field_name = field[:name].to_sym
      if EAGER_LOAD_FIELDS.include?(field_name)
        table_etl_hits << NATIVE_FIELDS_BY_ETL_FIELDS[field_name]
      end
    end
    @etl_hits[:table_cols] = table_etl_hits
    @etl_hits
  end
  
  
  def fetch_display_filter tranformed_arr =[]
    filter_hash.each do |c_filter|
      cf_name = c_filter[:name].to_sym
      operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(c_filter[:operator].to_sym)

      if default_filter_map.has_key?(cf_name) || dimension_data[:user_filter_map].key?(cf_name)
        if DATE_FILTERS.include?(cf_name)
          if DEFAULT_DATE_FILTERS.include?(cf_name)
            filter_name = I18n.t("custom_reports.ticket.filter.filter_date.#{cf_name}")
          else
            filter_name = I18n.t("custom_reports.ticket.filter.#{cf_name}")
          end
          value = display_date_filters(c_filter)
        else
          filter_name = I18n.t("custom_reports.ticket.filter.#{i18n_key_transform(cf_name)}")
          value = c_filter[:value].eql?("-1") ? nil : fetch_equivalents(cf_name,c_filter[:value])
          if value.present? && c_filter[:value].is_a?(Array) 
            value << I18n.t('none') if c_filter[:value].include?("-1")
            value = value.join(',')
          end
        end
        display_name = "#{filter_name} #{operator_suffix}"
        tranformed_arr << {
          :name     => display_name,
          :operator => c_filter[:operator],
          :value    => value || I18n.t('none'),
          :is_date  => default_date_filters.include?(cf_name)
        }
      elsif @sr_filter_map.key?(cf_name)
        fetch_service_request_items_display_filter(c_filter, tranformed_arr)
      else #Custom Filters
        field_obj = custom_fields.detect{|i| i.name == c_filter[:name]}
        if field_obj.present?
          value = custom_filter_value(c_filter,field_obj)
          tranformed_arr << {
            :name       => operator_suffix.present? ? "#{field_obj.label} #{operator_suffix}" : field_obj.label,
            :operator   => c_filter[:operator],
            :value      => value || I18n.t('none'),
            :is_date    => field_obj.field_type.eql?("custom_date"),
           :nested_fields => c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {}
          }
        end
      end 
    end
    tranformed_arr
  end

  def module_nested_fields field_obj
    field_obj.respond_to?(:nested_ticket_fields) ? field_obj.nested_ticket_fields : field_obj.nested_fields
  end

  def nested_child_value_exists?(value)
    value.present?
  end

  def pick_val_display filter
    filter[:pick_val].is_a?(Array) ? filter[:pick_val].join(",") : filter[:pick_val]
  end
  
  def custom_filter_value filter,field_obj
    display_val = filter[:value].dup if filter[:value]
    case filter[:fieldtype].to_sym
        when :custom_checkbox
          I18n.t("custom_reports.checkbox.#{filter[:operator]}")
        when :nested_field, :default_category
          filter[:pick_val].is_a?(Array) ? filter[:pick_val].join(",") : filter[:pick_val]
        when :custom_dropdown
          if field_obj # Added in case update worker fails
            cus_field = filter[:value].is_a?(Array) ? filter[:value].collect{|i| i.eql?("-1") ? I18n.t("none") : i } : filter[:value].eql?("-1") ? I18n.t('none') : filter[:value]
            display_val = field_obj.picklist_values.where(id: cus_field).select("value").collect { |i| i.value }
            display_val << I18n.t('none') if filter[:value].include?("-1")
            display_val.join(',')
          end
          else # custom_date
            display_val
    end   
  end
  
  def fetch_from_local_db report_hash, result_set = []
    return fetch_data_from_local_db(report_hash) if @service_request_display
    item_ids = get_item_ids(report_hash)
    if item_ids.any?
      field_set = extract_field_hash(report_hash)
      perform_hits(report_hash, field_set, item_ids) 
      @items.each do |item|
        record = {}
        field_hash.each do |field|
          if field.key?(:actual_name) && table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type])   
            name = field[:actual_name].eql?(table_group_by[:actual_name]) ? table_group_by[:actual_name].to_sym : field[:name].to_sym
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
    end # End of item_ids check
    table_group_by.present? ? group_by_format(result_set) : result_set
  end

  def eager_load_col_value rs_row, item_obj, col_name
    return (rs_row[col_name] || 0) unless SC_EAGER_LOAD_FIELDS.include?(col_name)
    item_obj.ticket_type.eql?("Service Request") ? rs_row[col_name] : nil
  end

  def associated_col_value item_obj,field_name
    if DERIVED_COLS.include?(field_name)
      value = item_obj.send(field_name)
    else
      assoc_obj = item_obj.send(ASSOC_HITS[field_name])
      value = assoc_obj.send(ASSOC_HITS_COLS[field_name]) if assoc_obj
    end
    value
  end
   
  def perform_hits report_hash, field_set, item_ids
    @items = Account.current.tickets.visible.where(id: item_ids).select(field_set[:native_hits].join(",")).includes(field_set[:assoc_hits]).order(Arel.sql("field(id,#{item_ids.join(',')})"))
    if @items[0]
      requestor_ids = [] #Used for requested_id,requested_for
      change_ids = []    #Used for associated_change,change_cause
      item_ids = []
      category_ids = []
      field_set[:after_fetch_hits].each do |field|
        case field
          when :status #Status from Cache
            @properties_map[:status_map] = mapped_status_hash 
          when :agent_id #Agent from Cache
            prop_ids  = @items.collect{|i| i.responder_id}.uniq.compact
            @properties_map[:agent_map] = mapped_agent_hash(prop_ids) if prop_ids.present?
          when :group_id #Group from Cache
            prop_ids  = @items.collect{|i| i.group_id}.uniq.compact
            @properties_map[:group_map] = mapped_group_hash(prop_ids) if prop_ids.present?
          when :department_id
            prop_ids = @items.collect{|i| i.department_id}.uniq.compact
            @properties_map[:department_map] = mapped_department_hash(prop_ids) if prop_ids.present?
          when :requester_id,:requested_for
            requestor_ids += @items.collect{|i| i.send(field)}.uniq.compact
          when :req_email
            requestor_ids += @items.collect{|i| i.send(:requester_id)}.uniq.compact
          when :req_location_id
            prop_ids = @items.collect{|i| i.requester.location_id}.uniq.compact
            @properties_map[:req_location_map] = mapped_location_hash(prop_ids) if prop_ids.present?
          when :associated_problem
            prop_ids = @items.collect{|i| i.itil_ticket.problem_id}.uniq.compact
            @properties_map[:problem_map] = mapped_problem_hash(prop_ids) if prop_ids.present?
          when :associated_change,:change_cause
            column_name = ASSOC_HITS_COLS[field]
            change_ids += @items.collect{|i| i.itil_ticket.send(column_name)}.uniq.compact
          when :parent_ticket_id
            prop_ids =  @items.collect{|i| i.major_tickets_association.try(:major_ticket_id)}.uniq.compact
            @properties_map[:parent_ticket_map] = mapped_parent_ticket_hash(prop_ids).to_h
          when :survey_result
            @properties_map[:survey_result_map] = mapped_survey_result_hash
          when :service_item
            @items.collect { |r| r.requested_catalog_items.map  { |i| item_ids << i.item_id } }
            @properties_map[:service_item] = mapped_service_item_hash(item_ids.uniq)
          when :service_category
            @items.collect { |t| t.requested_catalog_items.map { |r| category_ids << r.item.category_id }}
            @properties_map[:service_category] = mapped_service_category_hash(category_ids.uniq)
          when :item_stage
            @properties_map[:item_stage] = Catalog::RequestedItem.requested_item_stage_names_by_key
        end
      end
      if requestor_ids.any?
        mapped_requester_name_email_hash(requestor_ids.uniq.compact,field_set[:after_fetch_hits]) 
      end
      @properties_map[:change_map] = mapped_change_hash(change_ids.uniq.compact) if change_ids.any?
    
      @properties_map[:custom_map] = get_custom_map(field_set[:custom_name_vs_type], field_set[:defult_nested_field])
      @properties_map[:sr_custom_map] = get_sr_custom_map(field_set[:sr_custom_name_vs_type])
    end
  end

  def get_custom_map(custom_name_vs_type, defult_nested_field = [])
    fields_map = {}
    (defult_nested_field+custom_name_vs_type).each do |custom|
      obj = custom_fields.detect {|i| i[:field_type].eql?(custom[:field_type]) && i.name.eql?(custom[:name].to_s) }
      if obj.present?
        get_column_name(obj, fields_map)
        if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?obj.field_type
          nested_set = obj.nested_ticket_fields
          nested_set.each do |nf|
            #to check if it Triggers n+1.  To check (nf.flexifield_def_entry)
            get_column_name(nf, fields_map)
          end
        end  
      end
    end
    fields_map
  end

  def get_column_name(field, fields_map)
    if category_field?(field)
      col_name = field.name.to_sym
    else
      col_name = field.column_name&.to_sym
    end
    fields_map[field.name.to_sym] = col_name
  end
    
  def extract_nested_fields(field = [],values = [])
    field[:nested_fields].each do |nf|
      values << {:name => nf[:name], :field_type => :nested_child} 
    end
  end
    
  def extract_field_hash report_hash
    selected_custom = []
    select_fields = []
    inclusions = []
    after_fetchs = []
    sr_selected_custom = []
    defult_nested_field = []
    field_hash.each do |field|
      name = field[:name].to_sym
      if ALLOWED_C_FIELDS_FOR_TABLE.include?(field[:field_type].to_sym)
        if field.key?(:sr_item_id) # SR Custom Fields
          name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by.key?(:sr_item_id) && 
                        table_group_by[:field_type].eql?(field[:field_type]) && table_group_by[:actual_name].eql?(field[:actual_name])
          inclusions << { :requested_catalog_items => :requested_item_value }
          sr_selected_custom << {:name => name, :field_type => field[:field_type], :item_id => field[:sr_item_id]}
          extract_nested_fields(field,sr_selected_custom) if field[:field_type].eql?("nested_field")
        else #Ticket Custom Fields
          name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type]) && 
                                                            table_group_by[:actual_name].eql?(field[:actual_name])
          inclusions << :flexifield << :non_filterable_data
          if DEFAULT_NESTED_FIELDS.include?(field[:field_type].to_sym)
            select_fields << name
            defult_nested_field << { :name => name, :field_type => field[:field_type] }
            field[:nested_fields].each do |nf|
              select_fields << (nf[:name] || nf["name"])
            end
          else
            selected_custom << { :name => name, :field_type => field[:field_type] }
            extract_nested_fields(field,selected_custom) if field[:field_type].eql?("nested_field")
          end
        end
      else #Default Fields / Redshift fields 
        name = table_group_by[:actual_name].to_sym if table_group_by.present? && field[:field_type].eql?(table_group_by[:field_type]) && 
                                                            table_group_by[:actual_name].eql?(field[:actual_name])      
        select_fields << NATIVE_HITS[name] if NATIVE_HITS[name].present?
        select_fields += DERIVED_COLS[name] if DERIVED_COLS.include?(name)
        inclusions    << ASSOC_HITS[name]  if ASSOC_HITS[name].present?
        after_fetchs << name if AFTER_FETCH_HITS.include?(name)
        select_fields << AFTER_FETCH_HIT_REFERENCES[name] if AFTER_FETCH_HIT_REFERENCES.key?(name)
      end
    end
    select_fields += [:id,:ticket_type]
    {:native_hits => select_fields.uniq, :assoc_hits => inclusions.uniq, :custom_name_vs_type => selected_custom, 
    :after_fetch_hits => after_fetchs, :sr_custom_name_vs_type => sr_selected_custom, :defult_nested_field => defult_nested_field }
  end

  def fetch_custom_equivalents name,field_type,item
    value = nil
    if item.is_a?(Catalog::RequestedItem)
      column_name = @properties_map[:sr_custom_map][name.to_sym]
      value = item.requested_item_value.field_value(column_name, @properties_map[:sr_custom_map][:date_only_arr].include?(name.to_sym))  if column_name
    else
      column_name = @properties_map[:custom_map][name.to_sym]
      if column_name
        value = DEFAULT_NESTED_COLUMNS.include?(column_name) ? item.send(column_name) : item.flexifield.send(column_name)
      else
        value = item.custom_field_value(name)
      end
    end
    case field_type
      when :custom_date
        formated_date(value,{:include_year=>true,:format => :short_day_with_week},false) if value.present?
      when :custom_checkbox
        value ? I18n.t('custom_reports.checkbox.selected') : I18n.t('custom_reports.checkbox.not_selected') 
      else 
        value
    end
  end

  def group_by_date_check
    default_date_filters.include?(table_group_by[:name].to_sym) || table_group_by[:field_type].eql?('custom_date')
  end

end
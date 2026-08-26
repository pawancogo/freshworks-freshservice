module Itil::CustomReports::Ticket::ServiceRequestItemMethods

  include Itil::CustomReports::Constants::ReportConstants
  
  def edit_subconditions_data(filter_data)
    return if filter_data.blank?
    filter_data.select { |f| f[:subconditions].present? }.each do |filter|
    selected_item_ids = Account.current.catalog_items.where(id: filter[:subconditions].keys).select(:id).map{ |i| "#{i.id}" }
    subconditions = custom_fields_for_items(selected_item_ids)
    selected_item_ids.each { |key|
      subconditions[key] = {
        'edit_data' => filter[:subconditions][key],
        'choices' => default_item_filters + add_itil_custom_filters(subconditions[key]|| [])
      }
    }
    filter.merge!({:subconditions => subconditions})
    end
  end

  def custom_fields_for_items(item_ids)
    fields = Account.current.catalog_item_fields.visible.where(item_id: item_ids).includes(
            :picklist_values).order(:position) 
    fields.each_with_object({}) { |field, sc| 
      (sc["#{field.item_id}"] ||= []) << field 
    }
  end 
  
  def default_item_filters
  [
        { :name => -2, :value => I18n.t('click_to_select_filter') },
        { :name => "item_quantity", :value => t('custom_reports.ticket.filter.item_quantity'), :domtype => "number", 
          :operatortype => 'comparison', :fieldtype => "sr_item_quantity" }
  ]
  end
        
  def custom_item_filters c_item_id
    item = Account.current.catalog_items.find_by(id: c_item_id) if c_item_id
    custom_fields = item.catalog_item_fields.visible 
    add_itil_custom_filters(custom_fields)         
  end

  #Re-declared to use in controller (invoked for AJAX)
  def add_itil_custom_filters custom_fields=[]
      custom_field_types = ALLOWED_C_FIELDS_FOR_FILTER
      requested_item_value_columns = Catalog::RequestedItemValue.column_names
      has_additional_table = Account.current.catalog_extra_fields?
      f_data = []
      unless custom_fields.blank?
        f_data.push({ :name => -1,
                      :value => "---------------------"
                    })
        custom_fields.each do |field|
          if custom_field_types.include?(field.field_type.to_sym) && (!has_additional_table || 
                (has_additional_table && requested_item_value_columns.include?(field.column_name)))
              filter = {
                :id => field.id,
                :name => field.name,
                :value => field.label,
                :fieldtype => field.field_type,
                :domtype => FIELD_TYPE_BY_REP_DOM_TYPE[field.field_type.to_sym],
                :choices =>  filter_choices(field),
                :action => "set_custom_field",
                :operatortype => FIELD_TYPE_BY_OPERATOR_TYPE.fetch(field.field_type.to_sym, "text"),
                :nested_fields => itil_nested_fields(field,"field_name"),
                :column_name => field.column_name
              }
            filter.merge!({:default_date_range => max_filter_date_range}) if field.field_type.eql?("custom_date")
            f_data << filter
          end
        end
      end
      f_data
  end

  def filter_choices field 
    special_case = [['-1', I18n.t('none')]]
    case field.field_type.to_sym
      when :nested_field
        field.nested_choices_for_reports([['-1', I18n.t('none')]])
      when :custom_dropdown
        special_case + field.picklist_values.collect { |c| [c.id, c.value ] }
      when :custom_date 
        populate_date_choices(default_date_choice)    
    end
  end
  
   def max_filter_date_range
      "#{1.month.ago.strftime("%d %b %Y")} - #{Time.zone.now.strftime("%d %b %Y")}"
   end
   
   def default_date_choice 
      DEFAULT_TIME_PERIOD
   end

  def populate_date_choices date_map,add_future = false,date_choices = []
    date_map.each do |i| 
        add_future ? date_choices << {:name => i[0], :value => I18n.t(i[2]) } : (date_choices << {:name => i[0], :value => I18n.t(i[2])} if !i[3]) 
    end
    date_choices
  end
  
  #Re-declared to use in controller (invoked for AJAX)
  def itil_nested_fields(model_field,name)
      nestedfields = {}
      if model_field.field_type == "nested_field"
        nestedfields = { :subcategory => "", :items => "" }
        nested_records = model_field.nested_fields 
        nested_records.each do |field|
          nestedfields[(field.level == 2) ? :subcategory : :items] = nested_child_format(field)
        end
      end
      nestedfields
  end

  #Re-declared to use in controller (invoked for AJAX) 
  def nested_child_format field,add_colname = true
    nf_format = { :name => field.name, :label => field.label}
    nf_format[:column_name] = field.column_name if add_colname
    nf_format
  end
  
end
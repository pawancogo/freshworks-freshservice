class Itil::CustomReports::ReportProperties

  NON_CUSTOM_REPORTS_FIELDS = [:custom_text, :custom_paragraph, :custom_multi_select_dropdown]
	attr_accessor :module_list,:module_type,:filter_data,:date_filter,:op_types,:op_list,:field_data,:chart_data,:custom_fields,:group_by_list,:soln_article

  include Itil::CustomReports::Utils::LabelTransformer
  include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::PropertiesHelper

	def initialize(args)
    @custom_fields = Account.current.send("#{args[:module_type]}_fields_from_cache") unless ["cmdb", "contract"].include? args[:module_type] #biv TODO check with - TableTransformer
		@module_type = args[:module_type]
	end

	def fetch_properties args={}
			fetch_filters
			fetch_fields
			fetch_chart_metrics
      fetch_group_by_list
      fetch_solution_article
	end

	#START of Filter methods
	def fetch_filters
		@date_filter = fetch_date_filter(true)
		@filter_data = send("#{module_type}_filters") + fetch_date_filter
		add_itil_custom_filters
		@op_types = REPORTS_OPERATOR_TYPES
		@op_list  = field_translator(REPORTS_OPERATOR_LIST)
	end

	def fetch_date_filter is_default = false,date_choices=[]
    default_date_set = Itil::CustomReports::ConstantFactory.get_properties_class(module_type)::DEFAULT_DATES 
    rest_date_set    = Itil::CustomReports::ConstantFactory.get_properties_class(module_type)::ADDITIONAL_DATES
    date_set = is_default ? (default_date_set + rest_date_set) : rest_date_set
    get_date_filters_properties(date_set)
  end


   def get_date_filters_properties date_set =[],filter=[]
      future_date_fields = Itil::CustomReports::ConstantFactory.get_future_date_fields(module_type)
      (date_set).each do |i| 
        filter << { :name               => i[0].to_s,
                    :value              => I18n.t(i[1]), 
                    :fieldtype          => i[2].to_s,
                    :domtype            => "date_range",
                    :operatortype       => "date_comparison",
                    :default_date_range => max_filter_date_range,
                    :choices            => future_date_fields.include?(i[0]) ? populate_date_choices(default_date_choice,true) : populate_date_choices(default_date_choice) 
                    } 
      end
      filter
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

   def redshift_fields field=[]
      rs_fields =Itil::CustomReports::ConstantFactory.get_properties_class(module_type)::REDSHIFT_FIELDS
      rs_fields.each{|i| field << {:name => i[0].to_s, :label => I18n.t(i[1]), :field_type => i[2].to_s}}
      field
   end


  def add_itil_custom_filters
      custom_field_types = ALLOWED_C_FIELDS_FOR_FILTER + DEFAULT_NESTED_FIELDS
      unless custom_fields.blank?
        filter_data.push({ :name => -1,
                          :value => "---------------------"
                          })
        custom_fields.each do |field|
          if custom_field_types.include?(field.field_type.to_sym)
              filter = {
                :id => field.id,
                :name => field.name,
                :value => field.label,
                :fieldtype => field.field_type,
                :domtype => FIELD_TYPE_BY_REP_DOM_TYPE[field.field_type.to_sym],
                :choices =>  filter_choices(field),
                :action => "set_custom_field",
                :operatortype => FIELD_TYPE_BY_OPERATOR_TYPE.fetch(field.field_type.to_sym, "text"),
                :nested_fields => itil_nested_fields(field,"field_name")
              }
            filter.merge!({:default_date_range => max_filter_date_range}) if field.field_type.eql?("custom_date")
            if module_type.eql?('ticket') and DEFAULT_NESTED_FIELDS.exclude?(field.field_type.to_sym)
              filter[:column_name] = field.flexifield_def_entry.flexifield_name
            end
            filter_data << filter
          end
        end
      end
      filter_data
  end

  def filter_choices field 
    special_case = [['-1', I18n.t('none')]]
    case field.field_type.to_sym
      when :nested_field
        field.nested_choices_with_special_case([['', I18n.t('none')]])
      when :custom_dropdown
        special_case + field.picklist_values.collect { |c| [c.value, c.value ] }
      when :custom_date 
        populate_date_choices(default_date_choice)   
      when :default_category 
        field.nested_choices_with_special_case([['', I18n.t('none')]]) 
    end
  end

  def itil_nested_fields(model_field,name)
      nestedfields = {}
      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include? model_field.field_type
        add_column_name = category_field?(model_field) ? false : true 
        nestedfields = { :subcategory => {}, :items => {} }
        nested_records = module_type.eql?("ticket") ? model_field.nested_ticket_fields  : model_field.nested_fields 
        nested_records.each do |field|
          nestedfields[(field.level == 2) ? :subcategory : :items] = nested_child_format(field, add_column_name)
        end
        if category_field? model_field
          nestedfields[:subcategory][:column_name] = "sub_category"
          nestedfields[:items][:column_name] = "item_category"
        end
      end
      nestedfields
  end

  def nested_child_format field, add_colname=false
    { :name => field.name, :label => field.label}
  end

  def get_status_from_cache
     Itil::Status.itil_status_names_from_cache(Account.current, module_type).collect{|i| i.reverse}
  end

  def get_agents_from_cache
   		[["-1", I18n.t('none')]].concat Account.current.agents_from_cache.collect{|i| [i.user_id,i.name]}
  end

  def get_groups_from_cache
   		[["-1", I18n.t('none')]].concat Account.current.groups_from_cache.collect{|i| [i.id,i.name]}
  end

  #END of Filter methods

  #START of Field methods
  def fetch_fields
   		@field_data = module_fields + redshift_fields # Adding default fields and redshisft fields
   		pre_selects = Itil::CustomReports::ConstantFactory.get_preselected_fields(module_type)
   		@field_data.each{|field| field[:selected] = true if pre_selects.include?(field[:name]) }
  end

  def module_fields 
	    new_fields = []
	    custom_fields.each do |field|
        field_type = field.field_type.to_sym
	     	if !NON_CUSTOM_REPORTS_FIELDS.include?(field_type)
            field_label = ALLOWED_C_FIELDS_FOR_TABLE.include?(field_type) ? field.label : I18n.t("custom_reports.#{module_type.pluralize}.#{i18n_key_transform(field.name)}",field.label)
		      	field_hash = {
		      		:name 	=> field.name,
		      		:label 	=> field_label,
		      		:field_type => field.field_type, 
		      		:nested_fields => Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? module_nested_fields(field) : []
		      	} 
		      	new_fields << field_hash
	  		end
	    end
	    new_fields
 	end

 	def module_nested_fields field, nested_fields_array = []
	    all_fields = field.nested_fields
	    all_fields.each do |n_field|
	       new_nested_hash = {:name => n_field.name ,:label =>n_field.label}
	       nested_fields_array << new_nested_hash
	     end
	     nested_fields_array
  end
  #END of Field methods

  #START of Chart Metrics methods
  def fetch_chart_metrics
   		@chart_data = send("#{module_type}_chart_hash",custom_fields)
  end
  #END of Chart Metrics methods

  def fetch_solution_article
      @soln_article = SOLUTION_ARTICLE[module_type.to_sym]
  end

end
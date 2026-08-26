module Itil::CustomReports::Change::ChangeChartMetrics
	include Itil::CustomReports::Constants::ReportConstants
	include Itil::CustomReports::Utils::LabelTransformer
	#NOTE:- Group By includes (Custom Dropdown,Custom Date) ,
	# 		Timeline includes (Custom Date), 
	#       Metrics such as SUM and AVG includes (Custom Number,Custom Decimal) 

	GROUP_BY_FIELD_TYPES  = [:custom_dropdown,:custom_checkbox]
	TIME_LINE_FIELD_TYPES = [:custom_date]
	METRIC_FIELD_TYPES    = [:custom_decimal,:custom_number]

	AGGREGATE = {
		:count 	 => 'custom_reports.graph.changes.aggregate_function.count',
		:sum 	 => 'custom_reports.graph.changes.aggregate_function.sum',
		:avg 	 => 'custom_reports.graph.changes.aggregate_function.avg'
	}

	GROUP_BY = {
		:priority 				=> 'custom_reports.changes.priority',
		:impact 				=> 'custom_reports.changes.impact',
		:status 				=> 'custom_reports.changes.status',
		:risk 					=> 'custom_reports.changes.risk',
		:change_type 			=> 'custom_reports.changes.change_type',
		:approval_status 		=> 'custom_reports.changes.approval_status',
		:group_id				=> 'custom_reports.changes.group',
		:owner_id 				=> 'custom_reports.changes.agent'
	}


	METRIC ={
		# :emergency_change_percent 	=> "% of Emergency Changes",
		# :change_success_rate 			=> "Change Success Rate",
		# :backlogged_ticket_percent 	=> "% Backlogged Tickets",
		# :change_queue_rate 			=> "Change Queue Rate"
	}

	
	TIME_LINE = {  
		:created_at 			=> 'custom_reports.graph.changes.time_line.created_at',
		:assigned_at 			=> 'custom_reports.graph.changes.time_line.assigned_at',
		:closed_at				=> 'custom_reports.graph.changes.time_line.closed_at',
		:planned_start_date		=> 'custom_reports.graph.changes.time_line.planned_start_date',
		:planned_end_date		=> 'custom_reports.graph.changes.time_line.planned_end_date' 
	}

	COUNT_AGGR = {
		:change_id => 'custom_reports.changes.display_id'
	}

	SUM_AGGR = {
		:associated_problems_count        	      =>  'custom_reports.graph.changes.aggregate_on.associated_problems_count',
		:associated_incidents_initiating_count    =>  'custom_reports.graph.changes.aggregate_on.associated_incidents_initiating_count',
		:associated_incidents_caused_due_to_count =>  'custom_reports.graph.changes.aggregate_on.associated_incidents_caused_due_to_count',
		:associated_ci_count 		              =>  'custom_reports.graph.changes.aggregate_on.associated_ci_count'
	}

	AVG_AGGR = {
		:associated_problems_count 				   => 'custom_reports.graph.changes.aggregate_on.associated_problems_count',
		:associated_incidents_initiating_count     => 'custom_reports.graph.changes.aggregate_on.associated_incidents_initiating_count',
		:associated_incidents_caused_due_to_count  => 'custom_reports.graph.changes.aggregate_on.associated_incidents_caused_due_to_count',
		:associated_ci_count 					   => 'custom_reports.graph.changes.aggregate_on.associated_ci_count',
		:time_to_close_in_chrs 			   		   => 'custom_reports.graph.changes.aggregate_on.time_to_close_in_chrs'
	}
	
	def change_chart_axes custom_fields, field_types =[]
		FIELD_TYPE.each do |k,v| 
				field_hash = "Itil::CustomReports::Change::ChangeChartMetrics::#{k.to_s.upcase}".constantize
				fields = field_translator(field_hash)
				fields = fields.merge(custom_fields[:c_group_by_arr]) if k.eql?(:group_by)
				fields = fields.merge(custom_fields[:c_timeline_arr]) if k.eql?(:time_line)
				fields = format_aggregate(fields) 							
			field_types.push({:field_type => v,:fields => fields})
		end
		field_types
	end

	def custom_graph_fields cust_fields,c_group_by={},c_timeline={},c_metric={},c_group_by_options_hash = {}
		cust_fields.each do |c_field| 
			field_type = c_field[:field_type].to_sym
			field_name = c_field[:name].to_sym
			field_label= c_field[:label]

			if GROUP_BY_FIELD_TYPES.include?(field_type)
				c_group_by[field_name] = field_label
				c_group_by_options_hash[field_name] = {
						:value   => field_label,
						:choices => fetch_groupby_attr_options(c_field,field_type)
				}
			end
			c_timeline[field_name] = field_label if TIME_LINE_FIELD_TYPES.include?(field_type)
			c_metric[field_name]   = field_label if  METRIC_FIELD_TYPES.include?(field_type)
		end 

		{:c_group_by_arr => c_group_by,:c_timeline_arr => c_timeline, 
		 :c_metric_arr => c_metric,   :c_group_by_options_hash => c_group_by_options_hash}
	end
	
	def fetch_groupby_attr_options field,field_type
		field_type.eql?(:custom_checkbox) ? CHECKBOX_OPTIONS.collect{|i| [i[0],I18n.t("custom_reports.checkbox.#{i[1]}")]} :
										    field.picklist_values.collect{|i| [i[:id],i[:value]]}
	end

	def change_chart_hash cust_fields
		formatted_cust_fields = custom_graph_fields(cust_fields)
		sum_of_fields = field_translator(SUM_AGGR)
		avg_of_fields = field_translator(AVG_AGGR)
		custom_metric = formatted_cust_fields[:c_metric_arr]
		{
			:chart_type_hash	=> CHART_TYPE_SYM_BY_ID,
			:field_type_hash 	=> FIELD_TYPE,
			:axes_hash 			=> change_chart_axes(formatted_cust_fields),
			:sum_aggr 			=> custom_metric.present? ? format_aggregate(sum_of_fields.merge(custom_metric)) :  format_aggregate(sum_of_fields),
			:count_aggr 		=> format_aggregate(field_translator(COUNT_AGGR)),
			:average_aggr 		=> custom_metric.present? ? format_aggregate(avg_of_fields.merge(custom_metric)) :  format_aggregate(avg_of_fields),
			:aggregates 		=> field_translator(AGGREGATE),
			:attributes_for_groupby_option => {
				"status" => { :value => t('ticket.status'),:choices =>Itil::Status.statuses_list(Account.current,"change").collect{|x| x.reverse} },
				"priority" => {:value => t('ticket.priority'),:choices => Itil::ChangeConstants.priorities_list_name },
				"impact" => {:value => t('admin.observer_rule.impact'),:choices => Itil::ChangeConstants.impact_list_name }, 
				"risk" => {:value => t('admin.observer_rule.risk'), :choices =>Itil::ChangeConstants.risk_list_name },
				"change_type" => {:value => t('admin.observer_rule.change_type'), :choices => Itil::ChangeTypeUtils.change_types_for_filter },
				"approval_status" => {:value => t('admin.observer_rule.approval_status'), :choices => Itil::ChangeConstants.approval_status_list_name },
				"owner_id" => {:value => I18n.t('ticket.agent'), :choices => Account.current.agents_from_cache.collect{|i| [i.id,i.name]} },
				"group_id" => {:value => I18n.t('ticket.group'), :choices => Account.current.groups_from_cache.collect{|i| [i.id,i.name]} }				
			}.merge!(formatted_cust_fields[:c_group_by_options_hash])
		}
	end

	TABLE_GROUP_BY = [:priority,:impact,:status,:risk,:change_type,:approval_status,:group,:agent,:requester] 

	def get_group_by_list list=[]
		list << {:name => -1, :label => I18n.t('none')}
		TABLE_GROUP_BY.each{|i| list << {:name => i, :label => I18n.t("custom_reports.changes.#{i18n_key_transform(i)}"),:field_type => "default_fields" } }
		TIME_LINE.each{|k,v| list << {:name => k, :label => I18n.t(v), :field_type => "default_fields" }}
		list
	end

	def format_aggregate aggr
		[{ :name => "default_elements", :elements => aggr}]
	end

end
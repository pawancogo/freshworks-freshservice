class Itil::CustomReports::Chart::Base

	include Itil::CustomReports::Constants::ReportConstants

	attr_reader :redshift_result,:special_fields,:aggregate_on,:time_line,:group_by,:custom_var,
				:aggregate_function,:module_type,:default_fields,:is_group_by_date,:start_date,:end_date

	attr_accessor :chart_type,:ch_start_date,:ch_end_date

	def initialize(args)
		@redshift_result  	= args[:redshift_result]
		@chart_type       	= args[:chart_type]
		@module_type		= args[:module_type]
		@default_fields		= args[:default_fields]
		@aggregate_on	  	= args[:aggregate_on]
		@aggregate_function = args[:aggregate_function]
		@time_line		  	= args[:time_line]
		@group_by 		  	= args[:group_by]
		@custom_var	  	   = args[:custom_var]
		@is_group_by_date   = args[:is_group_by_date]
		@start_date			= args[:start_date]
		@end_date			= args[:end_date]

 	end

	def fetch_chart_data_hash chart_labels,result_hash={}
		result_hash = send("get_#{chart_type}_data_hash",chart_labels)
		result_hash.store(:chart_id,"#{chart_type}_container")
		result_hash.store(:tooltip,chart_labels[:tooltip])
		result_hash.store(:is_group_by_date, is_group_by_date)
		{ :title => chart_labels[:title] ,:formatted_graph => result_hash}
	end


	def get_x_axis_label trend, point, year
		case trend
			when :doy #point refers to day of year
				return Date.parse(point).strftime('%d %b, %Y')
			when :w #point refers start of the week 
				return Date.parse(point).strftime('%d %b, %Y')
			when :mon #point refers to month_no
				return Date.parse(point).strftime("%b, %Y")
			when :qtr #point refers to week_no
				return  "#{Date::ABBR_MONTHNAMES[((point.to_i - 1)*3 )+ 1]}, #{year}" 
		end		
	end

	def obtain_section_set trend, section_set=[]
		grouping_func = METRIC_LABEL_BY_FUNC[trend]
		section_set   = trend.eql?(:doy) ? (Date.parse(ch_start_date.to_s)..Date.parse(ch_end_date.to_s)).collect{|date| date} :
										   (Date.parse(ch_start_date.to_s)..Date.parse(ch_end_date.to_s)).group_by(&grouping_func).keys
		
		trend.eql?(:mon) ?  section_set.map { |date| date.strftime("%b, %Y") } : section_set.map { |date| date.strftime("%d %b,%y") }
	end

	def depict_chart_min_max
		start_item = redshift_result.find { |x| x[:doy].present? }
		end_item   = redshift_result.reverse.find { |x| !x[:doy].blank? }
		@ch_start_date = Date.parse(start_item[:doy]) if start_item.present?
		@ch_end_date   = Date.parse(end_item[:doy]) if end_item.present?
	end

	def to_f_or_i_or_s(v)  
		((float = Float(v)) && (float % 1.0 == 0) ? float.to_i : float)
	end

end
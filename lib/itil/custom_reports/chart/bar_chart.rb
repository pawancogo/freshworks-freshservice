class Itil::CustomReports::Chart::BarChart < Itil::CustomReports::Chart::Base

	attr_accessor :ch_start_date,:ch_end_date,:ch_bar_type

	def initialize(args)
		super(args)
		depict_chart_min_max if is_group_by_date
	end

	%w(vertical_bar horizontal_bar).each_with_index do |bar_type,index|
		define_method("get_#{bar_type}_data_hash") do |chart_labels|
			chart_hash = {}
			chart_hash.store(:x_axis_label,chart_labels[:x_axis_label])
			chart_hash.store(:y_axis_label,chart_labels[:y_axis_label])
			chart_info  = is_group_by_date ?  fetch_group_by_date_data_series :  fetch_bar_data_series
			chart_hash.store(:chart_type, is_group_by_date ?  ch_bar_type : (chart_info.count > BARS_PER_AXIS ? BAR_CHART_TYPES[:horizontal_bar] : BAR_CHART_TYPES[bar_type.to_sym]))
			chart_hash.store(:data_series,chart_info)
			return chart_hash
		end
	end

	def fetch_bar_data_series is_timeline=false, group_by_month=false,bar_data = []
		redshift_result.each do |item|
			name = item[group_by.to_sym]
			data = item[aggregate_function.to_sym]
			if data.present?
				temp = {
					:name => is_timeline  ?  (Time.parse(name).strftime("%d.%b"))  : name,
					:data => [data.to_f]
					}
				temp.merge!({:nameless => true}) unless name
				bar_data.push(temp)
			end
		end
		bar_data
	end

	def fetch_group_by_date_hash result_hash = {}
		return {} if !redshift_result.present?
		redshift_result.each do |item|
			year  = item[:y].to_i
			count = item[aggregate_function.to_sym].to_f 
			item.each do |trend,value|
				if value.present?
					metric_label = get_x_axis_label(trend,value,year)
					if metric_label
						result_hash[trend.to_sym] = result_hash[trend.to_sym] || {}			
						result_hash[trend.to_sym].has_key?(metric_label) ? result_hash[trend.to_sym][metric_label] += count : 
															       	       result_hash[trend.to_sym][metric_label]  = count 
					end
				else
					unless trend.eql?(:y) #Remove when year is taken up
						metric_label = "not_assigned"
						result_hash[trend.to_sym] = result_hash[trend.to_sym] || {}			
						result_hash[trend.to_sym].has_key?(metric_label) ? result_hash[trend.to_sym][metric_label] += count : 
															       	       result_hash[trend.to_sym][metric_label]  = count
					end
				end
			end
		end
		result_hash
	end

	def fetch_group_by_date_data_series  group_by_data_series = {}
		@ch_bar_type = BAR_CHART_TYPES[chart_type]
		raw_result = fetch_group_by_date_hash
		raw_result.each do |trend,raw_data|
			factored_label = METRIC_BY_LABEL[trend]
			plot_points  =  obtain_section_set(trend) if ch_start_date.present? && ch_end_date.present?
			if (ch_start_date.nil? && ch_end_date.nil?) || (trend.eql?(:qtr) ||  (plot_points && plot_points.count <= BAR_CHART_THRESHOLD))
				if plot_points && plot_points.count > BARS_PER_AXIS
					@ch_bar_type    = BAR_CHART_TYPES[:horizontal_bar]
					@chart_type     = :horizontal_bar
				end 
				padded_result  = padding_bar_data_series(trend,plot_points,raw_data)
				group_by_data_series[factored_label]= { :labels =>  padded_result.keys, :data => padded_result.values}
			else
				group_by_data_series[factored_label]= {}
			end
		end
		group_by_data_series
	end

	def padding_bar_data_series trend,section_set,raw_data,padded_result={}
		section_set.each do |section|
			section_str = Date.parse(section).to_s
			flag=true
			key_label = trend.eql?(:qtr) ? get_quarter_range(section) : section
			raw_data.each do |key,value|
				unless key.eql?"not_assigned" #unasssigned
					if section_str.eql?(Date.parse(key).to_s)
						flag=false
						padded_result.merge!({ key_label => value})
					end
				end #unasssigned
			end
			padded_result.merge!({ key_label  => 0 }) if flag
		end 
		padded_result.merge!({  I18n.t("unassigned")  =>  raw_data["not_assigned"] }) if  raw_data["not_assigned"]
		padded_result
	end

	def get_quarter_range section
		quarter = Date.parse(section)
		"#{Date::ABBR_MONTHNAMES[quarter.month]} - #{Date::ABBR_MONTHNAMES[(quarter + 2.months).month]},#{quarter.year}"
	end

end
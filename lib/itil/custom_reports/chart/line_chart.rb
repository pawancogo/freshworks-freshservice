class Itil::CustomReports::Chart::LineChart < Itil::CustomReports::Chart::Base	

	def initialize(args)
		super(args)
		depict_chart_min_max
	end

	def get_line_chart_data_hash chart_labels={},chart_hash={}
		chart_hash.store(:x_axis_label,chart_labels[:x_axis_label])
   		chart_hash.store(:y_axis_label,chart_labels[:y_axis_label])
   		data_series = ch_start_date && ch_end_date ? fetch_trend_data_series : {}
   		chart_hash.store(:data_series, data_series )
		return chart_hash
	end

	def fetch_trend_data_series group_by_data_series={}
		factored_labels = METRIC_BY_LABEL
		factored_labels.each do |trend,trend_label|
			plot_points = obtain_section_set(trend)
			if plot_points.count <= LINE_CHART_THRESHOLD
				result_hash = fetch_line_chart_group_by_date_hash(trend)
				group_by_data_series[trend_label] =  prepare_group_by_line_data_series(trend,plot_points,result_hash)
			else
				group_by_data_series[trend_label] = []
			end
		end
		group_by_data_series
	end

	#FORMAT => {"3"=>{"16 Feb, 2016"=>3}, "9"=>{"16 Feb, 2016"=>2}, "30"=>{"16 Feb, 2016"=>2}, "57"=>{"16 Feb, 2016"=>1}, "58"=>{"16 Feb, 2016"=>1}}
	def fetch_line_chart_group_by_date_hash trend, result_set={}
		redshift_result.each do |item| 	
			fetcher = item[group_by.to_sym] ? item[group_by.to_sym] : "not_classified"
			if item[trend].present? && fetcher.present?
				parsed_date = get_x_axis_label(trend,item[trend],item[:y].to_i)
				count = to_f_or_i_or_s(item[@aggregate_function.to_sym])

				if result_set.has_key?(fetcher)
				   sub_set  = result_set[fetcher]
				   sub_set.has_key?(parsed_date) ? sub_set[parsed_date] += count : sub_set[parsed_date] = count
				else
					result_set[fetcher] = { parsed_date =>  count}
				end
			end
		end
		result_set
	end


	def prepare_group_by_line_data_series trend,plot_points,result_hash, data_series=[]
		result_hash.each do |key,data_set|
			temp = {
				:name => key,
				:type => "line",
				:data => trend.eql?(:doy) ? padding_date_data_series(data_set) : padding_data_series(trend,plot_points,data_set)
			}
			temp.merge!({:nameless => true}) if key.eql?("not_classified")
			data_series << temp
		end
		data_series
	end

	def padding_data_series trend,section_set,data_set,val_hash=[]
		section_set.each do |sector|
			this_sector_in_millies = Time.parse(sector.to_s).to_i*1000
			sector_str = Date.parse(sector).to_s
			flag = true
			data_set.each do |obtained_sector,count|
				if Date.parse(obtained_sector).to_s.eql?(sector_str)
					flag = false
					val_hash.push([this_sector_in_millies,count.to_f])
				end
			end
			val_hash.push([this_sector_in_millies, 0]) if flag
		end
		val_hash
	end

	def padding_date_data_series data_set, val_hash=[]
 		this_date, report_end_date = Time.parse(ch_start_date.to_s).beginning_of_day, Time.parse(ch_end_date.to_s).beginning_of_day
	    until this_date >= (report_end_date.since 1.day)
		      this_date_in_millies = this_date.to_i*1000
		      flag = true
				data_set.each do |raw_date,count|
					current_time_stamp = Time.parse(raw_date) # Already zone conversion done in redshift
					current_date_str = current_time_stamp.to_date.to_s
					if current_date_str.eql?(this_date.to_date.to_s)
						flag = false		      		      				
						val_hash.push([current_time_stamp.to_i * 1000, count.to_f])
					end
				end
		      	val_hash.push([this_date_in_millies,0]) if flag
		      	this_date = this_date.since 1.day
		end
		val_hash
	end
	
end
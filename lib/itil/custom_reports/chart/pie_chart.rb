class Itil::CustomReports::Chart::PieChart < Itil::CustomReports::Chart::Base

	def initialize(args)
		super(args)
	end

	def get_pie_chart_data_hash chart_labels={},chart_hash={}
      chart_hash.store(:label,"#{aggregate_function}".capitalize + " of #{aggregate_on} by " + "#{group_by}".capitalize)		
		  total_count = fetch_total_count.to_f
		  chart_hash.store(:data_series,total_count == 0 ? {} : fetch_pie_chart_data)     	
      chart_hash
	end

	def fetch_pie_chart_data data = []
      total_count = fetch_total_count.to_f
         @redshift_result.each do |item|
            name = item[group_by.to_sym]
            count = item[aggregate_function.to_sym]
            if count.present?
            	chart_hash = {}
	            chart_hash[:count] = item[aggregate_function.to_sym]
	            chart_hash[:name]  = name
              chart_hash[:nameless] = true unless name
	            val_per = item[aggregate_function.to_sym].present? ? (item[aggregate_function.to_sym].to_f/total_count) * 100 : 0
	            chart_hash[:y] = sprintf( "%0.02f", val_per).to_f
        		data.push(chart_hash)
        	end
         end
      data
   end

   def fetch_total_count total = 0
      @redshift_result.each{|i| total+=i[aggregate_function.to_sym].to_f}
      total
   end
end
class Cmdb::DepreciationCalculator

	def self.get_declining_balance_depreciation(cost,salvage,eff_date,duration,depreciation = 0,acc_depreciation=0)
		current_month_end = Time.zone.now.to_date.end_of_month
		months_completed = ((current_month_end - eff_date)*12.to_f/365).round
	    months_completed = months_completed > duration ? duration : months_completed
	    return cost if months_completed <= 0
	    # return salvage if months_completed >= duration && salvage > 0
	    asset_cost = cost
	    eol_date = eff_date+duration.months
	    year_end = eol_date > eff_date.end_of_year ? eff_date.end_of_year : eol_date
	    year_end = year_end > current_month_end ? current_month_end : year_end
	    while months_completed > 0
	      actual_duration = ((year_end - eff_date)*12.to_f/365).round
	      depreciation = cost * actual_duration / duration.to_f
	      depreciation = (depreciation >= cost) ? (cost-salvage) : depreciation
	      acc_depreciation += depreciation
	      current_book_val = (asset_cost - acc_depreciation).round(2)
	      cost -= depreciation
	      months_completed -= actual_duration
	      eff_date = year_end + 1
	      if months_completed > 12
	        year_end = year_end + 1.year
	      else
	        year_end = year_end + months_completed.months
	      end
	    end
	    current_book_val < salvage ? salvage : current_book_val.round(2)
	end

	def self.get_straight_line_depreciation(cost,salvage,eff_date,duration)
	    current_month_end = Time.zone.now.to_date.end_of_month
	    months_completed = ((current_month_end - eff_date)*12.to_f/365).round
	    return cost if months_completed <= 0
	    return salvage if months_completed >= duration
	    depreciation = ((cost-salvage)*months_completed)/duration.to_f
	    current_book_val = (cost-depreciation).round(2)
	    (current_book_val < salvage) ? salvage : current_book_val
	end

	def self.get_sum_of_years_digit_depreciation(cost,salvage,eff_date,duration,depreciation = 0)
		duration/=12
	    current_month_end = Time.zone.now.to_date.end_of_month
	    months_completed = ((current_month_end - eff_date)*12.to_f/365).round
	    return cost if months_completed <= 0
	    return salvage if months_completed >= (duration*12)
	    constant = (duration*(duration+1))/2
	    while months_completed > 0
	      depreciation +=  months_completed > 12 ? (((cost-salvage) * duration )/ constant) : (((cost-salvage) * duration * months_completed )/ (12 * constant) )
	      months_completed -= 12
	      duration = duration.pred
	    end
	    current_book_val = cost - depreciation
	    current_book_val < salvage ? salvage : current_book_val
	end

end
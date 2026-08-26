module Itil::CustomReports::DateConverter
	include Itil::CustomReports::Constants::ReportConstants

	#Converts Date from UI to UTC - Used while saving to DB
	def fetch_range date_filter
        if date_filter.present?
          case DATE_OPERATORS.key(date_filter[:operator])         
            when :date_range
                date_arr   = date_filter[:value].split("-")
                start_date = Time.zone.parse(date_arr[0]).beginning_of_day.utc             
                end_date   = Time.zone.parse(date_arr[1]).end_of_day.utc
                return "#{start_date.to_fs(:db)} - #{end_date.to_fs(:db)}"
            when :greater_date
            	return (Time.zone.parse(date_filter[:value]) + 1.day).beginning_of_day.utc.to_fs(:db)
            when :lesser_date
				return (Time.zone.parse(date_filter[:value]) - 1.day).end_of_day.utc.to_fs(:db)
			when :on_date
				return Time.zone.parse(date_filter[:value]).utc.to_fs(:db)
          end
        end   
    end

    #Converts UTC to User Time Zone - Used while (display_filters in show and during edit case)
	def transform_date(operator,value,headless=false)
		case DATE_OPERATORS.key(operator)
			when :time_period				
				case DEFAULT_TIME_PERIOD_BY_KEY.key(value.to_i)
					when :last_7_days
						end_date   = Time.zone.now
						start_date = (end_date - 6.days)
					when :last_30_days
						end_date   = Time.zone.now
						start_date = (end_date - 29.days)
					when :last_90_days
						end_date   = Time.zone.now
						start_date = (end_date - 89.days)
					when :next_7_days
						start_date = Time.zone.now
						end_date   = (start_date + 6.days)
					when :next_30_days
						start_date = Time.zone.now
						end_date   = (start_date + 29.days)
					when :next_90_days
						start_date = Time.zone.now
						end_date   = (start_date + 89.days)		
				end
				return DEFAULT_TIME_PERIOD_BY_KEY.key(value.to_i).eql?(:any_time) ? I18n.t('custom_reports.date_ranges.any_time') : date_range_val(Time.zone.parse(start_date.to_fs(:db)),Time.zone.parse(end_date.to_fs(:db)),{:headless => headless}) 
			when :date_range
				date_arr = value.split(" - ")
				return date_range_val(Time.zone.parse(date_arr[0] + ' UTC'),Time.zone.parse(date_arr[1] + ' UTC'),{:headless => headless}) 
			when :greater_date
				formated_date(Time.zone.parse(value + ' UTC') - 1.day, {:format=>:short_day,:headless => headless})
			when :lesser_date
				formated_date(Time.zone.parse(value + ' UTC') + 1.day, {:format=>:short_day,:headless => headless})
			when :on_date
				formated_date(Time.zone.parse(value + ' UTC'), {:format=>:short_day,:headless => headless})
			else 
				value
		end
	end

	def edit_date_display filter
		case DATE_OPERATORS.key(filter[:operator])
			when :date_range
				date_arr = filter[:value].split(" - ")
            	return "#{(Time.zone.parse(date_arr[0].concat(' UTC'))).strftime('%d %b %Y')} - #{(Time.zone.parse(date_arr[1].concat(' UTC'))).strftime('%d %b %Y')} "
			when :greater_date
				return "#{(Time.zone.parse(filter[:value].concat(' UTC')) - 1.day).strftime('%d %b %Y')}"
			when :lesser_date
				return "#{(Time.zone.parse(filter[:value].concat(' UTC')) + 1.day).strftime('%d %b %Y')}"	
			when :on_date
				return "#{(Time.zone.parse(filter[:value].concat(' UTC'))).strftime('%d %b %Y')}"
				
		end
	end
end
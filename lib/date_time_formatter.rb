module DateTimeFormatter
    def formated_date(date_time, options={})
      return "--" if date_time.nil?
      default_options = {
        :format => :short_day_with_time,
        :include_year => false,
        :translate => true
      }
      options = default_options.merge(options)
      time_format = Account.current.date_type(options[:format]) if Account.current
      time_format = current_account.date_type(options[:format]) if time_format.blank? && defined?(current_account) && current_account
      time_format = "%a, %-d %b, %Y #{FsTimeFormat.time_format_mappings[:strftime]}" unless time_format

      # if options[:headless]
      #   time_format = (Account.current.date_type(options[:format]) if Account.current ) || "%a, %-d %b, %Y %l:%M %p"
      # else
      #   time_format = (current_account.date_type(options[:format]) if (defined? current_account and current_account)) || "%a, %-d %b, %Y %l:%M %p"
      # end

      unless options[:include_year]
        time_format = time_format.gsub(/,\s.\b[%Yy]\b/, "") if (date_time.year == Time.now.year)
      end
      final_date = options[:translate] ? (I18n.l date_time , :format => time_format) : (date_time.strftime(time_format))
    end

    def date_range_val(start_date,end_date,additional_options={})
      options = {
        :format => :short_day_separated,
        :include_year => true,
        :translate => false
      }
      options = options.merge(additional_options)
      if additional_options[:headless] #to support headless rendering for itil reports
        "#{formated_date(start_date,options)} - #{formated_date(end_date,options)}"
      else
        params[:date_range].blank? ? "#{formated_date(start_date,options)} - #{formated_date(end_date,options)}" :  h(params[:date_range])
      end
    end

    def date_from_date_string(value)
      date = value.to_date rescue false
      date if date && (date.to_s.eql?value)
    end

  def self.included(base_class)
    base_class.extend(DateTimeFormatter)
  end
end
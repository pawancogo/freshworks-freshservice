
module FormatDates

  private

    def form_dates
        self.planned_start_date = parse_date(@planned_start_date_date, @planned_start_date_time) if @planned_start_date_date.present? or !@planned_start_date_date.nil?  
        self.planned_end_date = parse_date(@planned_end_date_date, @planned_end_date_time) if @planned_end_date_date.present? or !@planned_end_date_date.nil?
        if self.is_a?(Itil::Release)
            self.work_start_date = @work_start_date_date.blank? ? self.planned_start_date : parse_date(@work_start_date_date, @work_start_date_time)
            self.work_end_date = @work_end_date_date.blank? ? self.planned_end_date : parse_date(@work_end_date_date, @work_end_date_time)
        end
    end

    def date_validation
        if planned_start_date && planned_end_date && planned_end_date <= planned_start_date
            if Account.current.change_fields_rename?
                errors.add(Itil::ChangeField.change_fields_custom_labels[:planned_end_date], I18n.t("itil.release.fields.proper_custom_end_date", start_date: Itil::ChangeField.change_fields_custom_labels[:planned_start_date]).html_safe)
            else
                errors.add(:planned_end_date, I18n.t("itil.release.fields.proper_end_date")) if planned_end_date <= planned_start_date
            end
        end
        if self.is_a?(Itil::Release) && self.work_start_date && self.work_end_date
            self.errors.add(:work_end_date, I18n.t("itil.release.fields.proper_end_date").html_safe) if self.closed? && (self.work_end_date < self.work_start_date)
        end
    end

    def set_default_start_date
        self.planned_start_date ||= Time.zone.now
    end
    
	def valid_fields_hash(attr)
        attr.keys.grep(/(_date$)|(_time$)/).sort.each_slice(2).each_with_object(attr) do |datepair, result|
            break unless (datepair.size == 2)
            key = datepair[0].match(/(.+)_date$/)[1]
            result[key] = parse_date(result.delete(datepair[0]), result.delete(datepair[1]))
        end
    end

	def default_date_format(date)
        return "" if date.blank?
        curr_account = Account.current
        default_format = curr_account.date_type(:default_system_format)
        return date.strftime(default_format) if date.is_a?(Date)
        account_format = curr_account.date_type(:short_account_date)
        begin
            Date.strptime(date, account_format).strftime(default_format)
        rescue ArgumentError
            return date if (date.to_date rescue false) #Apis and mobile send dates in std format
            
            # handle rare use-case of users updating date fields in a format that was recently changed
            AccountConstants::DATEFORMATS_TYPES.keys.each do |k|
                format = AccountConstants::DATEFORMATS_TYPES.dig(k, :short_account_date, FsTimeFormat.find_time_format)
                unless format == account_format
                    new_date = Date.strptime(date, format) rescue nil
                    return new_date.strftime(default_format) if new_date
                end
            end
            return ""
        end
  	end

    # parse dates from the client(account set) format to default db format before save
    #utc_format - Time.zone.parse parses date in utc value. Helps in setting directly inside a non datetime column
    def parse_date(date, time="", utc_format = false)
        date = default_date_format(date)
        if date.present? || time.present?
            date_str = "#{date} #{time}"
            (utc_format ? Time.zone.parse(date_str) : Time.parse(date_str)).to_fs(:db)
        end
    end

    def parse_date_time_format(date, time = "")
        date = default_date_format(date)
        return unless date.present? || time.present?
        date_str = "#{date} #{time}"
        time_parse = time.present? ? Time.zone.parse(date_str).to_s : date_str
        DateTime.parse(time_parse).to_s
    end

    # Merges parallel `*_date` / `*_time` keys into one key for catalog formula handling (#parse_date_time_format output for evalserv).
    def combine_date_time_params_for_formula(attributes)
      attributes.keys.grep(/(_date$)/).each do |datefield|
        key = datefield.match(/(.+)_date$/)[1]
        date_value = attributes.delete(datefield)
        time_value = attributes.delete("#{key}_time")
        attributes[key] = parse_date_time_format(date_value, time_value) if date_value.present? || time_value.present?
      end
    end

    def date_in_account_format(date, format = :short_day_with_time)
        return "" unless date
        curr_account = Account.current
        date.strftime(curr_account.date_type(format))
    end

    def export_datetime_format(datetime)
        return "" if datetime.blank?
        return datetime.strftime("%F") if datetime.class == Date
        datetime.strftime("%F %T")
    end
    
    #Added for employee onboarding.
    def format_field(field,del_options=false)
      case field[:type]
      when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
        date_only = field[:options] == "date_only".freeze
        field[:value_time] = FsTimeFormat.time_format_mappings[:set_midnight] if date_only && field[:value_date].present?
        field[:value] = parse_date(field[:value_date],field[:value_time],!date_only) unless field[:skip_parse]
        field.except!(:skip_parse, :value_date, :value_time) if del_options
      end
      field
    end
    
end
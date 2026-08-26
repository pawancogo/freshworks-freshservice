class Va::Handlers::DateTime < RuleEngine::Handlers::RuleHandler

  private
    def during(evaluated_on_value) #possible values are business_hours, non_business_hours & holidays
      send(value, evaluated_on_value)
    end

    def business_hours(evaluated_on_value)
      bhrs = fetch_business_hours
      evaluated_to = in_bhrs(bhrs) { Time.working_hours?(evaluated_on_value.in_time_zone(Time.zone), bhrs) }
      Rails.logger.info "Inside Business hours condition => Attributes Id: #{bhrs&.id}, Business Hrs Time_zone: #{bhrs&.time_zone} - #{DateTime.now.in_time_zone(bhrs&.time_zone)}, Account time_zone: #{Account.current.time_zone} - #{DateTime.now.in_time_zone(Account.current.time_zone)}, Value Evaluated: #{evaluated_to}"
      evaluated_to
    end

    def non_business_hours(evaluated_on_value)
      bhrs = fetch_business_hours
      evaluated_to = in_bhrs(bhrs) { !Time.workday?(evaluated_on_value.in_time_zone(Time.zone), bhrs) || !Time.working_hours?(evaluated_on_value.in_time_zone(Time.zone), bhrs) }
      Rails.logger.info "Inside Non Business hours condition => Attributes Id: #{bhrs&.id}, Business Hrs Time_zone: #{bhrs&.time_zone} - #{DateTime.now.in_time_zone(bhrs&.time_zone)}, Account time_zone: #{Account.current.time_zone} - #{DateTime.now.in_time_zone(Account.current.time_zone)}, Value Evaluated: #{evaluated_to}"
      evaluated_to
    end

    def holidays(evaluated_on_value)
      bhrs = fetch_business_hours
      evaluated_to = in_bhrs(bhrs) { !Time.workday?(evaluated_on_value.in_time_zone(Time.zone), bhrs) }
      Rails.logger.info "Inside holiday condition => Attributes Id: #{bhrs&.id}, Business Hrs Time_zone: #{bhrs&.time_zone} - #{DateTime.now.in_time_zone(bhrs&.time_zone)}, Account time_zone: #{Account.current.time_zone} - #{DateTime.now.in_time_zone(Account.current.time_zone)}, Holidays: #{bhrs&.holidays}, Value Evaluated: #{evaluated_to}"
      evaluated_to
    end

    def fetch_business_hours
      if Account.current.features_included?(:multiple_business_hours) and sub_value
        Account.current.business_calendar.find_by(id: sub_value)
      end
    end

    def sub_value
      rule_hash[:business_hours_id] || BusinessCalendar.config.id
    end

    def in_bhrs(bhrs) 
      zone = bhrs.nil? ? Time.zone : bhrs.time_zone
      Time.use_zone(zone) {
        yield
      }
    end

    def filter_query_is
      [ "round((unix_timestamp(UTC_TIMESTAMP()) - unix_timestamp(#{condition.db_column}))/3600) = ?",
        value.to_i ]
    end
    
    def filter_query_less_than
      [ "#{condition.db_column} > ?", value.to_i.hours.ago.to_fs(:db) ]
    end
    
    def filter_query_greater_than
      [ "#{condition.db_column} < ?", value.to_i.hours.ago.to_fs(:db) ]
    end

  def date_value(val)
    val.to_fs(:db) if val
  end

  def greater_than(evaluated_on_value)
    return false if date_value(value).nil? || date_value(evaluated_on_value).nil?
    date_value(evaluated_on_value) < date_value(value)
  end

  def less_than(evaluated_on_value)
    return false if date_value(value).nil? || date_value(evaluated_on_value).nil?
    date_value(evaluated_on_value) > date_value(value)
  end

  def in_the_range?(evaluated_on_value)
    check_for_range(evaluated_on_value, value)
  end
  alias_method :is_in_the_range, :in_the_range?

  def check_for_range(evaluated_on_value, value)
    raise 'invalid_value_in_rule' unless value.is_a?(Array)
    return false if evaluated_on_value.blank?
    (date_value(evaluated_on_value) >= date_value(value.first)) && (date_value(evaluated_on_value) <= date_value(value.last))
  end
end

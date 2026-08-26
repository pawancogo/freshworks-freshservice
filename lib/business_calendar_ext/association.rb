module BusinessCalendarExt::Association

  def self.included(base)
    base.extend(ClassMethods)
  end

  def current_business_calendar
    self.business_calendar ? self.business_calendar : self.class.business_calendar_default
  end

  module ClassMethods

    def business_calendar_default
      key = ::MemcacheKeys::DEFAULT_BUSINESS_CALENDAR % {:account_id => ::Account.current.id}
      MemcacheKeys.fetch(key) do
        BusinessCalendar.where(account_id: ::Account.current.id).default.first
      end
    end

    def default_business_calendar(caller=nil)
      if caller && caller.account.features_included?(:multiple_business_hours)
        caller.current_business_calendar
      elsif ::Account.current
        business_calendar_default
      else
        ::BusinessTime::Config
      end
    end

    alias_method :business_calendar_from_group, :default_business_calendar
  end
end

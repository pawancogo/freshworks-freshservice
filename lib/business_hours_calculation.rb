module BusinessHoursCalculation
  
  def action_occured_in_bhrs?(action_time, group, evaluate_on = nil)
    if evaluate_on.present? && evaluate_on.is_a?(Helpdesk::Ticket)
      business_calendar_config = evaluate_on.business_hour
    else
      business_calendar_config = Group.default_business_calendar(group)
    end
    in_bhrs = Time.working_hours?(action_time,business_calendar_config)
  end
  
  def calculate_time_in_bhrs(previous_action_time, action_time, group, evaluate_on = nil)
    if evaluate_on.present? && evaluate_on.is_a?(Helpdesk::Ticket)
      business_calendar_config = evaluate_on.business_hour
    else
      business_calendar_config = Group.default_business_calendar(group)
    end
    time_in_bhrs = Time.zone.parse(previous_action_time.to_s).
                         business_time_until(Time.zone.parse(action_time.to_s),business_calendar_config)
    
  end

  def calculate_time_in_bhrs_eob(previous_action_time, action_time, evaluate_on = nil)
    return if evaluate_on.blank? || !(evaluate_on.is_a?(OnboardingRequest) || evaluate_on.is_a?(Offboarding::OffboardingRequest))
    business_calendar_config = Account.current.default_business_calendar
    Time.zone.parse(previous_action_time.to_s).business_time_until(Time.zone.parse(action_time.to_s), business_calendar_config)
  end
end

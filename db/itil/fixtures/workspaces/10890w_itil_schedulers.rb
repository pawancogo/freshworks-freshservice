def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.template_type
  Current.workspace_creation_seeding[:template_type]
end

def self.account
  Account.current
end

def self.system_user
  account.system_user_from_cache
end

def self.default_schedule_data
  time_zone = system_user ? system_user.time_zone : account.time_zone
  user_time = Time.zone.now.in_time_zone(time_zone)
  start_date = user_time.strftime(account.date_type(:short_day_separated))
  {
    on_date: '1',
    start_date: start_date,
    every: '1',
    hour: '12',
    min: '00',
    schedule_ends: '2',
    monthly_schedule_type: 'specific_day',
    one_time_schedule_date: ''
  }
end

def self.default_handler_data(subject:, ticket_type:, extra_fields: {}, description: nil)
  {
    helpdesk_ticket: {
      email: Helpdesk::EMAIL[:default_requester_email],
      requester_id: '',
      subject: subject,
      ticket_type: ticket_type,
      status: ::Ticket::TicketField::TicketStatus::OPEN,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    }.merge(extra_fields),
    cc_emails: ''
  }.tap do |h|
    h[:helpdesk_ticket][:description] = description if description
  end
end

def self.seed_hr_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "Headcount KPI check"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(subject: 'Headcount KPI check', ticket_type: 'Case'),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Please review the Headcount KPI figures</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

def self.seed_facilities_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "HVAC Preventive Maintenance Check"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(subject: 'HVAC Preventive Maintenance Check', ticket_type: 'Case'),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Monthly Preventive Maintenance Check. Please report if any problems are noticed.</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

def self.seed_legal_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "Review Legal Hold on records"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(subject: 'Review Legal Hold on records', ticket_type: 'Service Request'),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Monthly review of the legal hold status of users and their content.</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

def self.seed_finance_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "Payroll Reporting - Quarterly"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(
        subject: 'Payroll Reporting - Quarterly',
        ticket_type: 'Issue',
        extra_fields: { group_id: '', responder_id: '', department_id: '' }
      ),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Generate the required payroll summary reports for the previous three months and file them with government agencies.</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

def self.seed_it_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "MSSQL Server Disk Space Checking"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(
        subject: 'Please Check MSSQL Server Disk Space',
        ticket_type: 'Incident',
        extra_fields: {
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
          group_id: '', responder_id: '', department_id: ''
        }
      ),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Please check MSSQL Server Disk space and report to Database team if the the disk space exceeds 80%</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

def self.seed_all_purpose_sch_ws_data
  Itil::Schedule.seed(:account_id, :workspace_id, :name) do |s|
    s.account_id = account.id
    s.workspace_id = workspace_id
    s.name = "Equipment Preventive Maintenance Check"
    s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
    s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
    s.user = system_user
    s.period_attributes = { schedule_data: default_schedule_data }
    s.handler_attributes = {
      handler_data: default_handler_data(
        subject: 'Equipment Preventive Maintenance Check',
        ticket_type: 'Service Request',
        description: 'Monthly Preventive Maintenance Check. Please report if any problems are noticed.'
      ),
      description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"> Monthly Preventive Maintenance Check. Please report if any problems are noticed.</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
    }
  end
end

self.send("seed_#{template_type}_sch_ws_data")

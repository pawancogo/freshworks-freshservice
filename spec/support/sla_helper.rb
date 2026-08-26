module SlaHelper
  TIME_ZONE = "Chennai"
  def ticket_params_hash(type,options={})
    # cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @business_calender = send("create_business_calendar_#{type}")
    group = create_group(@account, business_calendar_id: @business_calender.id)
    { email: email, description: description, subject: subject,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], status: ::Ticket::TicketField::TicketStatus::OPEN,
      type: 'Incident', responder_id: @agent.id, source: (options[:source] || 1), group_id: group.id
    }
  end

  def sla_policy_in_minutes(base_time_in_minutes,options={})
    minute_unit = Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60]
    time_in_seconds = base_time_in_minutes * 60
    conditions = options[:conditions] || { 'ticket_type' => ['Incident'] }
    resolution_time = [time_in_seconds*2, time_in_seconds*3, time_in_seconds*4, time_in_seconds*4] # [urgent, high, medium, low]
    response_time = [time_in_seconds, time_in_seconds*2, time_in_seconds*3, time_in_seconds]
    create_sla_policy_with_details(true, conditions, {}, {}, resolution_time: resolution_time, response_time: response_time, response_time_unit: minute_unit, resolution_time_unit: minute_unit)
  end

  def sla_policy_in_hours(base_time_in_hour,options={})
    hour_unit = Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[Helpdesk::SlaDetail::RESOLUTIONTIME_KEYS_BY_TOKEN[:one]]
    time_in_seconds = base_time_in_hour * 60 * 60
    conditions = options[:conditions] || { 'ticket_type' => ['Incident'] }
    resolution_time = [time_in_seconds*2, time_in_seconds*3, time_in_seconds*4, time_in_seconds*4] # [urgent, high, medium, low]
    response_time = [time_in_seconds, time_in_seconds*2, time_in_seconds*3, time_in_seconds*3]
    create_sla_policy_with_details(true, conditions, {}, {}, resolution_time: resolution_time, response_time: response_time, response_time_unit: hour_unit, resolution_time_unit: hour_unit, account_id: options[:account_id], workspace_id: options[:workspace_id])
  end

  def sla_policy_in_days(base_date,options={})
    day_unit = Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[Helpdesk::SlaDetail::RESOLUTIONTIME_KEYS_BY_TOKEN[:day]]
    time_in_seconds = base_date * 24 * 60 * 60
    conditions = options[:conditions] || { 'ticket_type' => ['Incident'] }
    resolution_time = [time_in_seconds*2, time_in_seconds*3, time_in_seconds*2, time_in_seconds*2] # [urgent, high, medium, low]
    response_time = [time_in_seconds, time_in_seconds*2, time_in_seconds, time_in_seconds]
    create_sla_policy_with_details(true, conditions, {}, {}, resolution_time: resolution_time, response_time: response_time, response_time_unit: day_unit, resolution_time_unit: day_unit )
  end

  def create_sla_policy_with_details(is_active = true, conditions = {}, response_rule = '', resolution_rule = '', options = {})
    sla_policy = FactoryBot.build(
        :sla_policies,
        name: options[:name] || Faker::Lorem.words(number: 5).join,
        description: options[:description] || Faker::Lorem.paragraph,
        account_id: options[:account_id] || @account.id,
        conditions: conditions,
        datatype: {
            'ticket_type' => 'text'
        },
        active: is_active,
        escalations: {
            'response' => response_rule,
            'resolution' => resolution_rule
        },
        workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    )
    sla_policy.save
    create_sla_details(sla_policy.id, options[:response_time] || [], options[:resolution_time] || [], options[:override_bhrs] || [], options[:response_time_unit], options[:resolution_time_unit], options[:account_id])
    sla_policy
  end

  def create_sla_details(sla_policy_id, response_time = [], resolution_time = [], override_bhrs = [], response_time_unit = nil, resolution_time_unit = nil, account_id = nil)
    details = {
        '0' => { level: 'urgent', priority: '4' },
        '1' => { level: 'high', priority: '3' },
        '2' => { level: 'medium', priority: '2' },
        '3' => { level: 'low', priority: '1' }
    }
    details.each_pair do |key, value|
      sla_details = FactoryBot.build(:sla_details, name: "SLA for #{value[:level]} priority",
                                      priority: value[:priority], response_time: (response_time[key.to_i] || '900'),
                                      resolution_time: (resolution_time[key.to_i] || '900'), account_id: account_id || @account.id,
                                      override_bhrs: override_bhrs[key.to_i] || false, escalation_enabled: '1', sla_policy_id: sla_policy_id,
                                      response_time_unit: response_time_unit, resolution_time_unit: resolution_time_unit)
      sla_details.save
    end
  end

  def create_business_calendar_with_holiday
    @account.business_calendar.destroy_all
    param = {:business_time_data=>{:weekdays=>[1, 2, 3, 4, 5],
                                   :working_hours=>{1=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    2=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    3=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    4=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    5=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"}},
                                   :fullweek=>false}, :account_id=>@account.id,
             :holiday_data=>[["Jan 1", "New Year's Day"], ["Apr 13", "Leilat al-Meiraj (The Prophet's Ascension)"],
                             ["May 16", "Ramadan Start"], ["Jun 14", "Eid al-Fitr Holiday 1"], ["Jun 15", "Eid al-Fitr"],
                             ["Jun 16", "Eid al-Fitr Holiday 2"], ["Aug 13", "Hajj season begins"], ["Aug 20", "Arafat (Hajj) Day"],
                             ["Aug 21", "Eid al-Adha (Feast of Sacrifice)"], ["Aug 22", "Eid al-Adha Holiday 1"],
                             ["Aug 23", "Eid al-Adha Holiday 2"], ["Sep 13", "Al-Hijra (Islamic New Year)"],
                             ["Nov 20", "Mouloud (The Prophet's Birthday)"], ["Nov 30", "Commemoration Day"],
                             ["Dec 2", "National Day"], ["Dec 3", "National Day Holiday"], ["Dec 31", "New Year's Eve"]],
             :version=>2, :name=>"testing with holiday", :description=>"bbbbb D1", :time_zone=>TIME_ZONE, :is_default=>true}
    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_calendar_only_weekend_no_holiday
    @account.business_calendar.destroy_all
    param = {:business_time_data=>{:weekdays=>[1, 2, 3, 4, 5],
                                   :working_hours=>{1=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    2=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    3=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    4=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"},
                                                    5=>{:beginning_of_workday=>"8:00 am", :end_of_workday=>"5:00 pm"}},
                                   :fullweek=>false}, :account_id=>@account.id,
             :holiday_data=>[],
             :version=>2, :name=>Faker::Lorem.words(number: 1).join, :description=>"bbbbb D1", :time_zone=>TIME_ZONE, :is_default=>true}
    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_calendar_only_weekend_no_holiday_round_clock
    @account.business_calendar.destroy_all
    param = {:business_time_data=>{:weekdays=>[1, 2, 3, 4, 5],
                                   :working_hours=>{1=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    2=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    3=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    4=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    5=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"}},
                                   :fullweek=>false}, :account_id=>@account.id,
             :holiday_data=>[],
             :version=>2, :name=>Faker::Lorem.words(number: 1).join, :description=>"bbbbb D1", :time_zone=>TIME_ZONE, :is_default=>true}
    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_calendar_all_days
    @account.business_calendar.destroy_all
    param = {:business_time_data=>{:weekdays=>[0, 1, 2, 3, 4, 5, 6],
                                   :working_hours=>{1=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    2=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    3=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    4=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    5=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    0=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    6=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"}},
                                   :fullweek=>true},
             :holiday_data=>[],
             :version=>2, :name=>Faker::Lorem.words(number: 1).join, :description=>"tt", :time_zone=>TIME_ZONE, :is_default=>true}

    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_calendar_no_weekend_only_holiday
    @account.business_calendar.destroy_all
    param = {:business_time_data=>{:weekdays=>[0, 1, 2, 3, 4, 5, 6],
                                   :working_hours=>{1=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    2=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    3=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    4=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    5=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    0=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"},
                                                    6=>{:beginning_of_workday=>"00:00:00 am", :end_of_workday=>"11:59:59 pm"}},
                                   :fullweek=>true},
             :holiday_data=>[["Jan 1", "New Year's Day"], ["Apr 13", "Leilat al-Meiraj (The Prophet's Ascension)"],
                             ["May 16", "Ramadan Start"], ["Jun 14", "Eid al-Fitr Holiday 1"], ["Jun 15", "Eid al-Fitr"],
                             ["Jun 16", "Eid al-Fitr Holiday 2"], ["Aug 13", "Hajj season begins"], ["Aug 20", "Arafat (Hajj) Day"],
                             ["Aug 21", "Eid al-Adha (Feast of Sacrifice)"], ["Aug 22", "Eid al-Adha Holiday 1"],
                             ["Aug 23", "Eid al-Adha Holiday 2"], ["Sep 13", "Al-Hijra (Islamic New Year)"],
                             ["Nov 20", "Mouloud (The Prophet's Birthday)"], ["Nov 30", "Commemoration Day"],
                             ["Dec 2", "National Day"], ["Dec 3", "National Day Holiday"], ["Dec 31", "New Year's Eve"]],
             :version=>2, :name=>Faker::Lorem.words(number: 1).join, :description=>"tt", :time_zone=>TIME_ZONE, :is_default=>true}

    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def update_ticket_status(time, ticket_id, status)
    freeze_time(time) do
      params_hash = { status: status }
      put :update, params: { :id => ticket_id,
          :helpdesk_ticket => params_hash }
    end
  end

  def validate_sla_time_for_pending_state(create_time, update_time, output)
    params = ticket_params_hash("with_holiday")
    freeze_time(create_time) do
      post :create, params: { :helpdesk_ticket => params }
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket_status(update_time,ticket.display_id, ::Ticket::TicketField::TicketStatus::PENDING)
    assert_equal ticket.ticket_states.resolution_time_by_bhrs, output
  end


  def validate_sla_time_for_closed(create_time, update_time, closed_time, output)
    params = ticket_params_hash("with_holiday")
    freeze_time(create_time) do
      post :create, params: { :helpdesk_ticket => params }
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket_status(update_time,ticket.display_id, ::Ticket::TicketField::TicketStatus::PENDING)

    update_ticket_status(closed_time, ticket.display_id, ::Ticket::TicketField::TicketStatus::RESOLVED)

    assert_equal ticket.ticket_states.resolution_time_by_bhrs, output
  end

  def validate_sla_time_for_reopen_closed(create_time, update_time, repoen_time, closed_time, output)
    params = ticket_params_hash("with_holiday")
    freeze_time(create_time) do
      post :create, params: { :helpdesk_ticket => params }
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket_status(update_time,ticket.display_id, ::Ticket::TicketField::TicketStatus::PENDING)

    update_ticket_status(repoen_time,ticket.display_id, ::Ticket::TicketField::TicketStatus::OPEN)

    update_ticket_status(closed_time, ticket.display_id, ::Ticket::TicketField::TicketStatus::RESOLVED)

    assert_equal ticket.ticket_states.resolution_time_by_bhrs, output
  end

  def validate_due_date(create_time, fr_due, due_by, type = nil,options={})
    type = "with_holiday" if type.nil?
    params = ticket_params_hash(type,options)
    freeze_time(create_time) do
      post :create, params: { helpdesk_ticket: params }
      ticket = @account.tickets.where(subject: params[:subject]).last
      if options[:sla_policy_id]
        ticket.sla_policy_id = options[:sla_policy_id]
        ticket.save!
      end
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    assert_equal fr_due, ticket.frDueBy
    assert_equal due_by, ticket.due_by
  end

  def freeze_time(time)
    Time.zone = TIME_ZONE
    Timecop.freeze(time)
    yield
    Timecop.return
    Time.zone = TIME_ZONE 
  end

  def get_datetime(time, day)
    Time.zone = TIME_ZONE
    date = Date.parse(day)
    Time.zone.parse("#{date} #{time}")
  end
end
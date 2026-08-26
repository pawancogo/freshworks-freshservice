# frozen_string_literal: true
# sla due_by v2 test cases

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket do
  include TicketHelper
  include NoteHelper
  include WorkspaceHelper
  include SlaHelper
  include GroupHelper
  include BusinessCalendarPolicyHelper

  it 'flag itsm_fr_dueby_calc_v2(set): ticket open -> pending -> add fr -> open; verify fr dueby gets recalculated' do
    Account.current.enable_itsm_fr_dueby_calc_v2!
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('6:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('08:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end


  it 'flag itsm_fr_dueby_calc_v2(set): ticket open -> pending -> add fr -> closed; verify fr dueby gets recalculated' do
    Account.current.enable_itsm_fr_dueby_calc_v2!
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('6:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::CLOSED})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('08:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end


  it 'flag itsm_fr_dueby_calc_v2(set): ticket open -> (fr already overdue)pending -> add fr -> open; verify no fr dueby gets recalculated' do
    Account.current.enable_itsm_fr_dueby_calc_v2!
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('7:01', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now (already overdue) and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:31', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('07:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end

  it 'flag itsm_fr_dueby_calc_v2(not set): ticket open -> (fr already overdue)pending -> add fr -> open; verify no fr dueby gets recalculated' do
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('7:01', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now (already overdue) and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:31', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('07:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end

  it 'flag itsm_fr_dueby_calc_v2(set): ticket open -> (fr already overdue)pending -> add fr -> closed; verify no fr dueby gets recalculated' do
    Account.current.enable_itsm_fr_dueby_calc_v2!
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('7:01', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now (already overdue) and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:31', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::CLOSED})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('07:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end

  it 'flag itsm_fr_dueby_calc_v2(not set): ticket open -> (fr already overdue)pending -> add fr -> closed; verify no fr dueby gets recalculated' do
    TIME_ZONE = 'Chennai'
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    sla_policy_in_minutes(60)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
               priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
               type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('6:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('6:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('7:01', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    # fr due by is 7:00 now (already overdue) and reply added at 7:05
    freeze_time(get_datetime('07:05', '29 July 2024')) do
      create_note({source: 0,
                   ticket_id: ticket.id,
                   body: Faker::Lorem.paragraph,
                   user_id: @agent.id})
    end
    ticket.reload
    update_ticket(ticket, get_datetime('7:31', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::CLOSED})
    ticket.reload
    expect(ticket.frDueBy).to be_eql(get_datetime('07:00', '29 July 2024'))
    expect(ticket.ticket_states.first_response_time).to be_eql(get_datetime('07:05', '29 July 2024'))
  end

  it 'create a new ticket and verify dueby with mulitple group worked' do
    TIME_ZONE = 'Chennai'
    Account.current.enable_csk_l2_logs!
    night_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    day_shift_calendar = create_business_calendar_with_day_shift_and_holiday
    night_shift_group = create_group(@account, business_calendar_id: night_shift_calendar.id)
    day_shift_group = create_group(@account, business_calendar_id: day_shift_calendar.id)
    create_business_cal_policy(night_shift_group.id, night_shift_calendar.id)
    create_business_cal_policy(day_shift_group.id, day_shift_calendar.id)
    sla_policy_in_minutes(30)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], status: ::Ticket::TicketField::TicketStatus::OPEN,
      type: 'Incident', source: 1, group_id: night_shift_group.id
    }
    freeze_time(get_datetime('7:00', '29 July 2024')) do
      ticket = create_ticket(params, night_shift_group)
      update_ticket(ticket, get_datetime('7:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    update_ticket(ticket, get_datetime('7:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    update_ticket(ticket, get_datetime('10:00', '29 July 2024'), {group_id: day_shift_group.id})
    update_ticket(ticket, get_datetime('10:00', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    update_ticket(ticket, get_datetime('11:00', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    update_ticket(ticket, get_datetime('11:30', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    expect(ticket.due_by).to be_eql(get_datetime('10:30', '29 July 2024'))
  end

  it 'create a new ticket and verify dueby with mulitple time zones' do
    TIME_ZONE = 'Chennai'
    sla_policy_in_minutes(30)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params = { email: email, description: description, subject: subject,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], status: ::Ticket::TicketField::TicketStatus::OPEN,
      type: 'Incident', source: 1
    }
    freeze_time(get_datetime('7:00', '29 July 2024')) do
      ticket = create_ticket(params)
      update_ticket(ticket, get_datetime('7:00', '29 July 2024'), {priority: 4})
    end
    ticket = @account.tickets.where(subject: params[:subject]).last
    TIME_ZONE = 'Berlin'
    berlin_shift_calendar = create_business_calendar_with_night_shift_and_holiday
    berlin_shift_group = create_group(@account, business_calendar_id: berlin_shift_calendar.id)
    create_business_cal_policy(berlin_shift_group.id, berlin_shift_calendar.id)
    update_ticket(ticket, get_datetime('7:01', '29 July 2024'), {group_id: berlin_shift_group.id})
    update_ticket(ticket, get_datetime('7:06', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    update_ticket(ticket, get_datetime('7:36', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::OPEN})
    update_ticket(ticket, get_datetime('7:56', '29 July 2024'), {status: ::Ticket::TicketField::TicketStatus::PENDING})
    update_ticket(ticket, get_datetime('7:56', '29 July 2024'), {status: Ticket::TicketField::TicketStatus::RESOLVED})
    expect(ticket.resolution_time_by_bhrs / 60).to be_eql(25)
  end

  private

  def update_ticket(ticket, time, params)
    freeze_time(time) do
      ticket.update!(params)
    end
  end

  def create_business_calendar_with_night_shift_and_holiday
    param = {business_time_data: {weekdays: [1, 2, 3, 4, 5],
                                   working_hours: {1 => {beginning_of_workday: '1:00 am', end_of_workday: '9:00 am'},
                                                    2 => {beginning_of_workday: '1:00 am', end_of_workday: '9:00 am'},
                                                    3 => {beginning_of_workday: '1:00 am', end_of_workday: '9:00 am'},
                                                    4 => {beginning_of_workday: '1:00 am', end_of_workday: '9:00 am'},
                                                    5 => {beginning_of_workday: '1:00 am', end_of_workday: '9:00 am'}},
                                   fullweek: false}, account_id: @account.id,
             holiday_data: [['Jan 1', 'New Year'], ['Apr 13', 'Leilat al-Meiraj (The Prophet Ascension)'],
                             ['May 16', 'Ramadan Start'], ['Jun 14', 'Eid al-Fitr Holiday 1'], ['Jun 15', 'Eid al-Fitr'],
                             ['Jun 16', 'Eid al-Fitr Holiday 2'], ['Aug 13', 'Hajj season begins'], ['Aug 20', 'Arafat (Hajj) Day'],
                             ['Aug 21', 'Eid al-Adha (Feast of Sacrifice)'], ['Aug 22', 'Eid al-Adha Holiday 1'],
                             ['Aug 23', 'Eid al-Adha Holiday 2'], ['Sep 13', 'Al-Hijra (Islamic New Year)'],
                             ['Nov 20', 'Mouloud (The Prophet Birthday)'], ['Nov 30', 'Commemoration Day'],
                             ['Dec 2', 'National Day'], ['Dec 3', 'National Day Holiday'], ['Dec 31', 'New Year Eve']],
             version: 2, name: 'testing with holiday and morning shift', description: 'day shift', time_zone: TIME_ZONE, is_default: false}
    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_calendar_with_day_shift_and_holiday
    param = {business_time_data: {weekdays: [1, 2, 3, 4, 5],
                                   working_hours: {1 => {beginning_of_workday: '10:00 am', end_of_workday: '6:00 pm'},
                                                    2 => {beginning_of_workday: '10:00 am', end_of_workday: '6:00 pm'},
                                                    3 => {beginning_of_workday: '10:00 am', end_of_workday: '6:00 pm'},
                                                    4 => {beginning_of_workday: '10:00 am', end_of_workday: '6:00 pm'},
                                                    5 => {beginning_of_workday: '10:00 am', end_of_workday: '6:00 pm'}},
                                   fullweek: false}, account_id: @account.id,
             holiday_data: [['Jan 1', 'New Year'], ['Apr 13', 'Leilat al-Meiraj (The Prophet Ascension)'],
                             ['May 16', 'Ramadan Start'], ['Jun 14', 'Eid al-Fitr Holiday 1'], ['Jun 15', 'Eid al-Fitr'],
                             ['Jun 16', 'Eid al-Fitr Holiday 2'], ['Aug 13', 'Hajj season begins'], ['Aug 20', 'Arafat (Hajj) Day'],
                             ['Aug 21', 'Eid al-Adha (Feast of Sacrifice)'], ['Aug 22', 'Eid al-Adha Holiday 1'],
                             ['Aug 23', 'Eid al-Adha Holiday 2'], ['Sep 13', 'Al-Hijra (Islamic New Year)'],
                             ['Nov 20', 'Mouloud (The Prophet Birthday)'], ['Nov 30', 'Commemoration Day'],
                             ['Dec 2', 'National Day'], ['Dec 3', 'National Day Holiday'], ['Dec 31', 'New Year Eve']],
             version: 2, name: 'testing with holiday and evening shift', description: 'night shift', time_zone: TIME_ZONE, is_default: false}
    calendar = FactoryBot.build(:business_calendars, param)
    calendar.save
    calendar
  end

  def create_business_cal_policy(group_id, business_calendar_id)
    params = {  conditions: { all: [ {
                                      "name": 'group_id',
                                      "value": group_id,
                                      "operator": 'is',
                                      "evaluate_on": 'ticket'
                                    }
                                  ]
                            },
                business_calendar_id: business_calendar_id
              }
    create_business_calendar_policy(business_calendar_policy_param(params))
  end
end

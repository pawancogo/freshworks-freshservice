# frozen_string_literal: true

# Integration tests: avg_agent_response_time_by_bhrs — business hours calendar scenarios.
# See avg_agent_response_time_by_bhrs_spec.rb for core/channel/edge coverage.
# Reference PR: https://github.com/freshdesk/itildesk/pull/39451/

require_relative '../../integration_spec_helper'

RSpec.describe 'Avg agent response time by BH — business hours calendar', type: :request do
  include_context 'avg agent response time by bhrs'

  # ════════════════════════════════════════════════════════════════════════════
  #  BH SCENARIOS
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Business hours scenarios' do
    it 'BH ticket with replies in both business and off hours',
       testID: 'TC-61820949' do

      update_default_calendar(working_hours: bh_weekday_hours('9:00 am', '5:00 pm'))

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'BH mixed hours')

      travel_to base_monday.change(hour: 16, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 4 PM')

      travel_to base_monday.change(hour: 20, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 8 PM')

      travel_to (base_monday + 1.day).change(hour: 10, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Reply next day 10 AM')

      # Note 1: 10 AM → 4 PM (BH 9-5) = 6h = 21600s
      # Note 2: 4 PM → 8 PM (BH 9-5) = 4-5 PM only = 1h = 3600s
      # Note 3 (reply): 8 PM Mon → 10 AM Tue (BH 9-5) = 9-10 AM Tue = 1h = 3600s
      # avg = (21600 + 3600 + 3600) / 3 = 9600
      expect(reload_metric(ticket)).to eq(9_600.0)
    end

    it 'BH ticket with all replies in off hours',
       testID: 'TC-61820950' do

      update_default_calendar(working_hours: bh_weekday_hours('9:00 am', '5:00 pm'))

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'BH all off-hour replies')

      travel_to base_monday.change(hour: 18, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 6 PM')

      travel_to base_monday.change(hour: 20, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 8 PM')

      travel_to (base_monday + 1.day).change(hour: 5, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply next day 5 AM')

      # Note 1: 10 AM → 6 PM (BH 9-5) = 10 AM-5 PM = 7h = 25200s
      # Note 2: 6 PM → 8 PM (off hours) = 0s
      # Note 3: 8 PM Mon → 5 AM Tue (off hours) = 0s
      # avg = (25200 + 0 + 0) / 3 = 8400
      expect(reload_metric(ticket)).to eq(8_400.0)
    end

    it 'ticket created off hours with all replies in off hours',
       testID: 'TC-61820951' do

      update_default_calendar(working_hours: bh_weekday_hours('9:00 am', '5:00 pm'))

      travel_to base_monday.change(hour: 17, min: 30, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'BH created off hours')

      travel_to base_monday.change(hour: 18, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 6 PM')

      travel_to base_monday.change(hour: 20, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 8 PM')

      travel_to (base_monday + 1.day).change(hour: 5, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply next day 5 AM')

      # All intervals are entirely outside 9-5 BH = 0
      expect(reload_metric(ticket)).to eq(0.0)
    end

    it 'calendar hours SLA counts all wall-clock seconds',
       testID: 'TC-61820952' do

      full_day_hours = (0..6).index_with { { beginning_of_workday: '12:00 am', end_of_workday: '11:59 pm' } }
      update_default_calendar(working_hours: full_day_hours, full_week: true)

      # All events within a single day to avoid midnight gap in 12 AM - 11:59 PM calendar
      travel_to base_monday.change(hour: 6, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Calendar hours SLA')

      travel_to base_monday.change(hour: 6, min: 30, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 6:30 AM')

      travel_to base_monday.change(hour: 8, min: 30, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Reply at 8:30 AM')

      travel_to base_monday.change(hour: 17, min: 30, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply at 5:30 PM')

      # Note 1: 6:00 AM → 6:30 AM = 30m = 1800s
      # Note 2 (reply): 6:30 AM → 8:30 AM = 2h = 7200s
      # Note 3: 8:30 AM → 5:30 PM = 9h = 32400s
      # avg = (1800 + 7200 + 32400) / 3 = 13800
      expect(reload_metric(ticket)).to eq(13_800.0)
    end

    it 'BH calendar changes mid-lifecycle via priority change',
       testID: 'TC-61820953' do

      update_default_calendar(working_hours: bh_weekday_hours('9:00 am', '5:00 pm'))

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'BH mid-lifecycle change')

      travel_to base_monday.change(hour: 16, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply 1 at 4 PM')

      travel_to base_monday.change(hour: 18, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Reply 2 at 6 PM')

      update_default_calendar(working_hours: bh_weekday_hours('9:00 am', '10:00 pm'))

      travel_to base_monday.change(hour: 19, min: 0, sec: 0)
      make_account_current
      Sidekiq::Testing.inline! do
        update_ticket(ticket_id: ticket_id, headers: api_headers, priority: 3)
      end

      travel_to base_monday.change(hour: 20, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Reply 3 at 8 PM')

      # Note 1: 10 AM → 4 PM (BH 9-5) = 6h = 21600s
      # Note 2: 4 PM → 6 PM (BH 9-5) = 4-5 PM = 1h = 3600s
      # Note 3: 6 PM → 8 PM (BH 9-10 PM) = 2h = 7200s
      # avg = (21600 + 3600 + 7200) / 3 = 10800
      expect(reload_metric(ticket)).to eq(10_800.0)
    end
  end
end

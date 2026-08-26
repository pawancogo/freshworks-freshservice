# frozen_string_literal: true
require_relative '../helpers/work_schedule_helper'

RSpec.describe SyncWorkSchedulesWithDefaultCalendar, type: :worker do

  include WorkScheduleHelper
  context 'When account is downgraded to starter' do
    it 'should sync all workschedules to default business calendar' do
      2.times do
        create_work_schedule
      end
      SyncWorkSchedulesWithDefaultCalendar.new.perform({})
      Account.current.work_schedules.each do |wrk_schedule|
        expect(wrk_schedule.business_calendar_id).to eql(Account.current.default_business_calendar.id)
      end
    end
  end
end

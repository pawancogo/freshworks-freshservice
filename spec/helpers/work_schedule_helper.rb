# frozen_string_literal: true
module WorkScheduleHelper
  include BusinessCalendarsHelper

  def create_work_schedule(params = {})
    work_schedule = build_work_schedule(params)
    work_schedule.save
    work_schedule
  end

  def build_work_schedule(params = {})
    FactoryBot.build(:work_schedule, work_schedule_params(params))
  end

  def work_schedule_params(params = {})
    {}.tap do |hash|
      hash[:name] = params[:name] || "created by #{Faker::Name.name}"
      hash[:description] = params[:description] || Faker::Lorem.sentence(word_count: 2)
      hash[:business_calendar_id] = params[:business_calendar_id] || create_business_calendar.id
      hash[:account_id] = params[:account_id] || @account.id
    end
  end
end

# frozen_string_literal: true

module Ocs
  class BusinessCalendarService
    attr_reader :schedule_id, :action, :business_calendar_id

    # BusinessCalendarService will be invoked from Ocs::Worker::BusinessCalendarWorker in two scenarios
    # 1. business_calendar #{action} : params: {action: action, business_calendar_id: id}
    # 2. group_update : params: {schedule_id: ocs_schedule_id, business_calendar_id: business_calendar.id})
    def initialize(params)
      @schedule_id = params[:schedule_id]
      @action = params[:action]
      @business_calendar_id = params[:business_calendar_id]
    end

    def process
      # these two params are mutually exclusive
      add_calendar if schedule_id.present? # add calendar wrt changes at group level
      safe_send(action) if action.present? # sync calendar wrt business calendar update or destroy
    end

    private

    # business hour can never be removed from group page, only can be updated or added
    # remove will be called directly from business hour page
    def add_calendar
      Oncall::Api::Schedule.add_calendar(schedule_params)
    end

    def destroy
      Oncall::Api::BusinessCalendar.delete(calendar_params)
    end

    def update
      Oncall::Api::BusinessCalendar.update(calendar_update_params)
    end

    def schedule_params
      { schedule_id: schedule_id, account_id: Account.current.id, business_calendar: rendered_business_calendar }
    end

    def calendar_params
      { calendar_id: business_calendar_id, account_id: Account.current.id }
    end

    def calendar_update_params
      calendar_params.merge(business_calendar: rendered_business_calendar)
    end

    def rendered_business_calendar
      BusinessCalendarBlueprint.render_as_hash(find_business_calendar, view: :public_api)
    end

    def find_business_calendar
      BusinessCalendar.find(business_calendar_id)
    end
  end
end

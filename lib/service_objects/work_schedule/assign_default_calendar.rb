# frozen_string_literal: true
module ServiceObjects
  module WorkSchedule
    class AssignDefaultCalendar < ApplicationService
      attr_reader :account, :business_calendar_ids

      def initialize(account: ::Account.current, business_calendar_ids: nil )
        @account = account
        @business_calendar_ids = business_calendar_ids
      end

      def perform
        work_schedules_with_custom_calendar.find_each do |work_schedule|
          assign_default_calendar(work_schedule)
        end
      end

      private

      def work_schedules_with_custom_calendar
        account.work_schedules.where(business_calendar_id: custom_calendar_ids)
      end

      def assign_default_calendar(work_schedule)
        work_schedule.update!(business_calendar_id: default_business_calendar_id)
      end

      def custom_calendar_ids
        business_calendar_ids || non_default_calendar_ids
      end

      def non_default_calendar_ids
        account.business_calendar.where.not(id: default_business_calendar_id).ids
      end

      def default_business_calendar_id
        @_default_business_calendar_id ||= account.default_business_calendar.id
      end
    end
  end
end

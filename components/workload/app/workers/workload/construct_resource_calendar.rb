# frozen_string_literal: true

module Workload
  class ConstructResourceCalendar < BaseWorker
    sidekiq_options queue: :construct_resource_calendar

    include Workload::Constants
    include Workload::WlmEntityHelper

    def perform(args)
      begin
        @account = Account.current
        parse_planning_attributes(args)
        return unless required_attributes_present? && initialize_owner
        @planned_start_date = @planned_start_date&.in_time_zone(@owner.time_zone)
        @planned_end_date = @planned_end_date&.in_time_zone(@owner.time_zone)
        insert_into_resource_calendar(construct_sql_query)
      rescue => e
        Rails.logger.error "Error while constructing resource calendar data for wlm entity - entity_type: #{@entity_type}, id: #{@entity_id} - #{e.inspect}"
      end
    end

    def sql_row_values(day, effort_per_day)
      "(#{@account.id},#{@owner_id},'#{day}','#{@entity_type}',#{@entity_id},#{effort_per_day},UTC_TIMESTAMP(),UTC_TIMESTAMP())"
    end

    private

    def construct_sql_query
      new_resource_calendar = []
      business_calendar = @owner.business_calendar || Account.current.default_business_calendar
      if @planned_start_date.present? && @planned_end_date.present?
        days = Date.parse(@planned_start_date.to_s).business_dates_until(Date.parse(@planned_end_date.to_s), true, business_calendar)
        return [] if days.blank?
        effort = effort_per_day(days)
        days.each do |day|
          new_resource_calendar << sql_row_values(day, effort)
        end
      else
        day = @planned_start_date || @planned_end_date
        new_resource_calendar << sql_row_values(day.to_date, @effort.to_i)
      end
      new_resource_calendar
    end

    def required_attributes_present?
      @owner_id.present? && (@planned_start_date.present? || @planned_end_date.present?)
    end

    def parse_planning_attributes(args)
      initialize_entity(args)
      initialize_planning_attributes(args)
    end

    def effort_per_day(days)
      return @effort / days.size if @effort.present?
      0
    end

    def initialize_planning_attributes(args)
      @planned_start_date = @entity&.planned_start_date || args[:planned_start_date]&.to_datetime
      @planned_end_date = @entity&.planned_end_date || args[:planned_end_date]&.to_datetime
      @effort = @entity&.planned_effort_in_minutes || args[:effort]
    end

    def initialize_owner
      @owner = User.find_by(id: @owner_id)
      return false if @owner.blank?
      @owner
    end

    def insert_into_resource_calendar(new_resource_calendar)
      new_resource_calendar.each_slice(1000) do |workload_data|
        query = ActiveRecord::Base.send(:sanitize_sql_array, ["INSERT INTO `resource_calendar` VALUES #{workload_data.join(',')} ON DUPLICATE KEY UPDATE `user_id`=VALUES(`user_id`),`effort`=VALUES(`effort`),`updated_at`=UTC_TIMESTAMP(),`created_at`=UTC_TIMESTAMP()"])
        ActiveRecord::Base.connection.execute(query)
      end
    end
  end
end

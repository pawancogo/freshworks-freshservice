# frozen_string_literal: true
module AuditLog
  module Transformers
    class BusinessCalendar < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      TIME_FORMAT = {
        "12h" => "%I:%M %p",
        "24h" => "%H:%M"
      }

      def humanize_state_changes(action, changes)
        humanized_changes = []
        action = action.to_sym
        @business_time_data = changes[:business_time_data] || {}
        @holiday_data = changes[:holiday_data] || []
        @description_changes = changes[:description] || []
        @timezone_changes = changes[:time_zone] || []
        @name_changes = changes[:name] || []
        @is_desk_hours_changed = false
        @is_fullweek = false
        if action == TransformerConstants::ACTION_DESTROY
          humanize_destroy(humanized_changes)
        else
          humanize_create_or_update(action, humanized_changes)
        end
        humanized_changes
      end

      private

      def humanize_create_or_update(action, humanized_changes)
        humanize_create(humanized_changes) if action == TransformerConstants::ACTION_CREATE
        update_name(humanized_changes)
        update_description(humanized_changes)
        update_time_zone(humanized_changes)
        add_new_working_hours(humanized_changes)
        add_new_holidays(humanized_changes)
        humanized_changes.unshift(I18n.t('audit_log.business_calendar.description_audit_enhanced.updated_business_hour',  name: @name )) if humanized_changes.length > 1 and action == TransformerConstants::ACTION_UPDATE
      end

      def update_name(humanized_changes)
        return if @name_changes.empty?
        old_name = @name_changes[0] || ""
        new_name = @name_changes[1] || ""
        return if old_name.empty? and new_name.empty?
        if old_name.empty?
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.added_name',  business_hour: new_name )
        else
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.updated_name',  business_hour: new_name, old_business_hour: old_name )
        end
      end

      def humanize_destroy(humanized_changes)
        name = @entry.dig(:content, :changes, :name)&.first
        return unless name
        @name = name
        humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.deleted_business_hour',  business_hour: name )
      end

      def get_formatted_offset(time_zone)
        formatted_offset = Time.now.in_time_zone(time_zone).formatted_offset
        "(GMT#{formatted_offset}) #{time_zone}"
      end

      def update_time_zone(humanized_changes)
        return if @timezone_changes.empty?
        old_time_zone = @timezone_changes[0] || ""
        new_time_zone = @timezone_changes[1] || ""
        return if old_time_zone.empty? and new_time_zone.empty?
        new_time_with_offset = get_formatted_offset(new_time_zone)
        if old_time_zone.empty?
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.added_time_zone',  time_zone: new_time_with_offset )
        else
          old_time_with_offset = get_formatted_offset(old_time_zone)
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.update_time_zone',  old_time_zone: old_time_with_offset, new_time_zone: new_time_with_offset )
        end
      end

      def update_description(humanized_changes)
        return if @description_changes.empty?
        old_description = @description_changes[0] || ""
        new_description = @description_changes[1] || ""
        if old_description.empty? and !new_description.empty?
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.added_description',  description: new_description )
        elsif !old_description.empty? and !new_description.empty?
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.update_description',  old_description: old_description, new_description: new_description )
        end
      end

      def update_fullweek_changes(humanized_changes)
        old_full_week = @business_time_data[0][:fullweek] if @business_time_data[0].present?
        new_full_week = @business_time_data[1][:fullweek]
        return false if old_full_week == new_full_week

        @is_desk_hours_changed = true

        set_service_desk_hours(humanized_changes, old_full_week, new_full_week)
        true
      end

      def set_service_desk_hours(humanized_changes, old_full_week, new_full_week)
        if old_full_week.nil?
          if new_full_week
            @is_fullweek = true
            humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.full_week')
          else
            humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.service_desk_hours')
          end
        else
          if new_full_week
            @is_fullweek = true
            humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.updated_as_full_week')
          else
            humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.updated_as_service_desk_hours')
          end
        end
      end

      def add_new_holidays(humanized_changes)
        return if @holiday_data.empty?
        old_holidays = @holiday_data[0] || []
        new_holidays = @holiday_data[1] || []
        return if new_holidays.empty? and old_holidays.empty?
        add_or_remove_holiday(humanized_changes, old_holidays, new_holidays)
      end

      def add_or_remove_holiday(humanized_changes, old_holidays, new_holidays)
        old_holidays_minified = old_holidays.map { |date, desc| date + ", " + desc }.sort
        new_holidays_minified = new_holidays.map { |date, desc| date + ", " + desc }.sort

        new_holidays = new_holidays_minified - old_holidays_minified
        new_holidays.each do |holiday|
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.added_new_holiday',  holiday: holiday )
        end

        removed_holidays = old_holidays_minified - new_holidays_minified
        removed_holidays.each do |holiday|
          humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.removed_holiday',  holiday: holiday )
        end
      end

      def add_new_working_hours(humanized_changes)
        old_working_hours = @business_time_data[0]&.dig(:working_hours) || {}
        new_working_hours = @business_time_data[1]&.dig(:working_hours) || {}
        return if new_working_hours.empty? and old_working_hours.empty?
        update_fullweek_changes(humanized_changes)

        add_working_hours(humanized_changes, old_working_hours, new_working_hours)
      end

      def add_working_day(humanized_changes, day_str, day, new_working_hours)
        humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.add_working_hours',  day: day_str.capitalize, beginning_of_workday: new_working_hours[day][:beginning_of_workday], end_of_workday: new_working_hours[day][:end_of_workday] )
      end

      def remove_working_day(humanized_changes, day_str, day, old_working_hours)
        humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.remove_working_hours',  day: day_str.capitalize, beginning_of_workday: old_working_hours[day][:beginning_of_workday], end_of_workday: old_working_hours[day][:end_of_workday] )
      end

      def update_working_day(humanized_changes, day_str, day, old_working_hours, new_working_hours)
        humanized_changes << I18n.t('audit_log.business_calendar.description_audit_enhanced.update_working_hours',  day: day_str.capitalize, beginning_of_workday: old_working_hours[day][:beginning_of_workday], end_of_workday: old_working_hours[day][:end_of_workday], new_beginning_workday: new_working_hours[day][:beginning_of_workday], new_end_workday: new_working_hours[day][:end_of_workday] )
      end

      def add_working_hours(humanized_changes, old_working_hours, new_working_hours)
        old_working_hours = convert_to_account_time_format(old_working_hours)
        new_working_hours = convert_to_account_time_format(new_working_hours)
        ::BusinessCalendar::WEEKDAY_HUMAN_LIST.each_with_index do |day_str, index|
          day = index.to_s.to_sym
          if @is_desk_hours_changed and not @is_fullweek
            add_working_day(humanized_changes, day_str, day, new_working_hours) if new_working_hours.include? day
          elsif not @is_desk_hours_changed
            process_working_hours(humanized_changes, day_str, day, old_working_hours, new_working_hours)
          end
        end
      end

      def convert_to_account_time_format(working_hours)
        time_format = TIME_FORMAT[::Account.current.time_format]
        working_hours.each do |_, hours|
          hours[:beginning_of_workday] = Time.zone.parse(hours[:beginning_of_workday]).strftime(time_format)
          hours[:end_of_workday] = Time.zone.parse(hours[:end_of_workday]).strftime(time_format)
        end
        working_hours
      end

      def process_working_hours(humanized_changes, day_str, day, old_working_hours, new_working_hours)
        if old_working_hours.include? day
          if new_working_hours.include? day
            update_working_day(humanized_changes, day_str, day, old_working_hours, new_working_hours) if working_hours_changed?(old_working_hours, new_working_hours, day)
          else
            remove_working_day(humanized_changes, day_str, day, old_working_hours)
          end
        else
          add_working_day(humanized_changes, day_str, day, new_working_hours) if new_working_hours.include? day
        end
      end

      def working_hours_changed?(old_working_hours, new_working_hours, day)
        old_working_hours[day][:beginning_of_workday] != new_working_hours[day][:beginning_of_workday] or
          old_working_hours[day][:end_of_workday] != new_working_hours[day][:end_of_workday]
      end
    end
  end
end

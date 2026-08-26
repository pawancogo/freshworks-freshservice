# frozen_string_literal: true

class Export::CustomReports::RequestObjects::Schedule < Blueprinter::Base
  view :base do
    field :isActive do |schedule, _options|
      !!(schedule[:schedule].present? ? schedule[:schedule][:isActive] : false)
    end
  end

  view :create do
    include_view :base
    association :createdBy, blueprint: Export::CustomReports::RequestObjects::User do |schedule, _options|
      schedule[:schedule].user
    end

    # field :lastModifiedBy do |_schedule, _options|
    #   nil
    # end

    field :module do |_schedule, _options|
      'REPORT'
    end

    field :frequency do |schedule, _options|
      shedule_obj = schedule[:schedule]
      hour = shedule_obj.minute_of_day / 60
      minute = shedule_obj.minute_of_day % 60
      suffix = ''
      if _options[:time_format] == '12h'
        if hour > 12
          hour = hour % 12
          suffix = ' PM'
        else
          suffix = ' AM'
        end
      end
      time = "#{format('%02d', hour)}:#{format('%02d', minute)}#{suffix}"
      freq = [Export::CustomReports::Constants::Common::SCHEDULE_WEEKLY_FREQUENCY_DAY_MAPPING[shedule_obj.day_of_frequency].to_s]
      freq2 = (shedule_obj.day_of_frequency == 31) ? 'last' : shedule_obj.day_of_frequency.to_s

      schedule_options = []
      schedule_options.append({ "name": 'on', "value": freq }) if shedule_obj.frequency == Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:weekly] # for weekly reports this option is required to specify the day_of_month or day_of_week respectively
      schedule_options.append({ "name": 'on', "value": freq2 }) if shedule_obj.frequency == Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule] # for monthly , weekly reports this option is required to specify the day_of_month or day_of_week respectively
      schedule_options.append({ "name": 'at', "value": time.to_s })
      frequency = {
        "type": "#{Helpdesk::ScheduledTask::FREQUENCY_TOKEN_TO_NAME[shedule_obj.frequency]}",
        "options": schedule_options,
        "timezone": Export::CustomReports::Helpers::TimeZoneHelper.analytics_time_zone(shedule_obj.user),
      }
      frequency
    end

    field :emailSubject do |schedule, _options|
      shedule_obj = schedule[:schedule]
      shedule_obj.schedule_configurations.first.config_data[:subject]
    end

    field :emailDescription do |schedule, _options|
      shedule_obj = schedule[:schedule]
      shedule_obj.schedule_configurations.first.description
    end

    field :emailRecipients do |schedule, _options|
      shedule_obj = schedule[:schedule]
      shedule_obj.schedule_configurations.first.config_data[:emails]
    end

    field :exportFormat do |schedule, _options|
      # schedule.schedule_configurations.first.config_data[:export_format].upcase # "PDF",
      shedule_obj = schedule[:schedule]
      chart_type = schedule[:schedule_type_format]
      schedule_export_format = shedule_obj.schedule_configurations.first.config_data[:export_format]
      # Rails.logger.info("\n\n\n\n CHART TYPE schedule : #{export_format}")
      format = 'CSV'
      if 'tabular'.eql?(chart_type)
        if 'pdf'.eql?(schedule_export_format)
          format = 'TABULAR_PDF'
        else
          format = 'CSV'
        end
      else
        if 'pdf'.eql?(schedule_export_format)
          format = 'PDF'
        else
          format = 'GRAPH_CSV'
        end
      end
      format
    end

    field :isSubscribe do |_schedule, _options|
      false
    end

    field :discriminatorMap do |_schedule, _options|
      nil
    end
  end

  view :edit do
    include_view :base
  end
end

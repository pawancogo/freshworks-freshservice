# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration
  class ScheduleActivator < ScheduleMigrationBase
    def initialize(args)
      super(args)
      @activation_data = {}
      @total_schedules = 0
      @s3_path = args[:s3_path]
      @bucket_name = args[:s3_bucket]
      @final_data = {}
      @migration_success_data = get_success_schedule_data_from_s3
    end

    def perform_activation
      begin
        populate_activation_data
        merge_s3_data
        migrated_response = activate_schedules
        @final_data = push_data_to_s3(migrated_response)
      rescue => e
        Rails.logger.error("#{Account.current.id} - An error occurred #{e} #{e.backtrace}")
      ensure
        Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
      end
    end

    def activation_completed?
      @final_data[:success].length == @total_schedules
    end

    protected

    attr_accessor :activation_data

    # data format of every entry in total response array.
    # {
    #   analytic_report_id,
    #   custom_report_id,
    #   widget_schedules: [
    #     {
    #       widget_type,
    #       widget_id,
    #       response
    #     }
    #   ]
    # }
    def activate_schedules
      total_migration_response_array = []
      activation_data.each do |analytic_report_id, values|
        obj = {}
        obj[:analytic_report_id] = analytic_report_id
        obj[:custom_report_id] = values[:custom_report_id]
        obj[:widget_schedules] = []
        values[:widget_info].each do |key, value|
          obj[:widget_schedules] << migrate(analytic_report_id, key, value[:schedule_data], value[:widget_type])
        end
        total_migration_response_array << obj
      end
      total_migration_response_array
    end

    def file_name_prefix
      "schedule_activation"
    end

    def populate_activation_data
      @migration_success_data.each do |schedule|
        next if @custom_report_ids.present? && @custom_report_ids.include?(schedule[:custom_report_id])
        populate_data(schedule[:analytic_report_id], schedule[:widget_id], schedule[:widget_type], schedule[:custom_report_id], schedule[:analytic_schedule], schedule[:report_schedule_id])
      end
    end

    # {
    #   analyitc_report_id,
    #   custom_report_id,
    #   widget_info: [
    #     <widget_id>: {
    #       <widget_type>,
    #       schedule_data: [
    #          <schedule payload>
    #       ]
    #     }
    #   ]
    # }
    # rubocop:disable MCop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def populate_data(analytic_report_id, widget_id, widget_type, custom_report_id, schedule, report_schedule_id)
      @total_schedules += 1
      Rails.logger.info("#{Account.current.id} - populating activation data for analytic_id:#{analytic_report_id} for widget:#{widget_id} corresponding to schedule: #{report_schedule_id}")
      activation_data["#{analytic_report_id}"] ||= {}
      activation_data["#{analytic_report_id}"][:custom_report_id] = custom_report_id
      activation_data["#{analytic_report_id}"][:widget_info] ||= {}
      activation_data["#{analytic_report_id}"][:widget_info]["#{widget_id}"] ||= {}
      activation_data["#{analytic_report_id}"][:widget_info]["#{widget_id}"][:widget_type] = widget_type
      activation_data["#{analytic_report_id}"][:widget_info]["#{widget_id}"][:schedule_data] ||= []
      schedule[:isActive] = true
      schedule[:createdBy][:newParentUserId] = schedule[:createdBy][:existingParentUserId] if schedule[:createdBy].present?
      schedule[:lastModifiedBy][:newParentUserId] = schedule[:lastModifiedBy][:existingParentUserId] if schedule[:lastModifiedBy].present?
      schedule.delete(:createdDate) if schedule.key?(:createdDate)
      schedule.delete(:lastModifiedDate) if schedule.key?(:lastModifiedDate)
      check_and_convert_schedule_frequency(schedule[:frequency])
      activation_data["#{analytic_report_id}"][:widget_info]["#{widget_id}"][:schedule_data] << schedule
      if widget_type == 'chart'
        chart_map["#{analytic_report_id}_#{widget_id}_#{schedule[:createdBy][:existingParentUserId]}"] = report_schedule_id
      else
        table_map["#{analytic_report_id}_#{widget_id}_#{schedule[:createdBy][:existingParentUserId]}"] = report_schedule_id
      end
    end

    def merge_s3_data
      return unless @s3_path.present? && @bucket_name.present?
      data = get_schedule_ids_info
      if data.blank?
        Rails.logger.info("#{Account.current.id} - no schedules migrated with reports for activation, hence skipping activation of those")
        return
      end
      migrated_success_data = get_migrated_success_data
      migrated_success_data[:reports_meta].each do |migrated_report|
        next if migrated_report[:migrated_schedules].blank?
        migrated_schedule_data = data["#{migrated_report[:existingId]}"]
        next unless migrated_schedule_data.present? && valid_schedule_data?(migrated_report[:migrated_schedules])
        report_creation_time = migrated_report[:analytics_creation_time] / 1000.0
        widget_ids = migrated_report[:widgets].sort
        schedules = get_schedules(migrated_report[:existingId], widget_ids[0], migrated_schedule_data["#{widget_ids[0]}"])
        schedules.each do |schedule|
          schedule_creation_time = schedule[:createdDate]
          # This is to check if the schedule we get from analytics is the schedule that we created during the reports migration time.
          next unless same_time?(schedule_creation_time, report_creation_time)
          populate_data(migrated_report[:existingId], widget_ids[0], 'chart', migrated_report[:itil_custom_reports_id], schedule, migrated_report[:migrated_schedules][0])
        end
        schedules = get_schedules(migrated_report[:existingId], widget_ids[1], migrated_schedule_data["#{widget_ids[1]}"])
        schedules.each do |schedule|
          schedule_creation_time = schedule[:createdDate]
          next unless same_time?(schedule_creation_time, report_creation_time)
          populate_data(migrated_report[:existingId], widget_ids[1], 'tabular', migrated_report[:itil_custom_reports_id], schedule, migrated_report[:migrated_schedules][0])
        end
      end
      sleep(1)
    end
    # rubocop:enable MCop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

    def get_schedules(analytic_report_id, widget_id, scheduled_ids)
      options = {
        report_id: analytic_report_id,
        widget_id: widget_id,
        limit:25
      }
      offset = 0
      result = []
      loop do
        options[:offset] = offset
        response = perform_schedule_action({options: options, action: :get, type: 'widget', payload: nil})
        length = response["totalSchedules"]
        schedules = { result: response["schedulesMeta"].select { |schedules| scheduled_ids.include?(schedules['id']) }}.deep_symbolize_keys!
        result += schedules[:result]
        offset += 25
        break if offset >= length
      end
      result
    end

    def get_schedule_ids_info
      data = s3_helper.send('read_from_s3_path', @s3_path, @bucket_name)
      return [] if data.blank?
      # {
      #   "151641":{ #account id
      #              "30912":{ # analytic report id
      #                        "191423":[5439], # widget_id: [schedule ids]
      #                        "191422":[5438]  # widget_id: [schedule ids]
      #              }
      data = JSON.parse(data)
      data["#{@account_id}"]
    end

    def check_and_convert_schedule_frequency(frequency)
      return if Account.current.system_user_from_cache.time_format == '12h'
      frequency[:options].each do |option|
        begin
          option[:value] = Time.strptime(option[:value], '%I:%M %P').strftime("%H:%M")
        rescue => e
          Rails.logger.debug("#{Account.current.id} An error occured while frequency time conversion -#{option} #{e.inspect} #{e.backtrace}")
        end
      end
    end

    def same_time?(time1, time2)
      first_time = Time.zone.at(time1).to_datetime
      secondtime = Time.zone.at(time2).to_datetime
      ((secondtime - first_time) * 24 * 60 * 60).to_i < 60
    end

    def valid_schedule_data?(schedule_data)
      schedule_data.present? && Account.current.scheduled_tasks.by_schedulable_type('Itil::CustomReport').find_by(id: schedule_data[0]).present?
    end
  end
end

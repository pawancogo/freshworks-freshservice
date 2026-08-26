# frozen_string_literal: true

module ActivitiesLog::Transformers::Modules::Timesheet
	DEFAULT_ADDITIONAL_FIELDS = %i(billable work_type status end_time)

	def timesheet_transformer(activity)
		advanced_time_entries_prefix = Account.current.advanced_time_tracking? ? 'adv_' : ''
		transformed_data = {}
		timesheet_property_transformer_data = []
		timesheet_object_changes = activity[:content][:changes] || {}
		object_type = activity.dig(:object, :type)
		user_id = activity[:content][:child_user_id]
		user_name = activity[:content][:child_user_name]
		user_link = user_id && user_name ? generate_link({ type: :user, id: user_id, name: user_name }) : ''
		executed_time = activity[:content][:child_executed_at] || timesheet_object_changes[:executed_at]
		executed_at = executed_time ? account_format_date_in_user_time_zone(executed_time, {format: :short_day_with_time}) : ''
		task_path = (object_type&.to_sym == :ticket) ? :task : "#{object_type}_task".to_sym

		case activity[:action].to_sym
		when :timesheet_delete, :timesheet_destroy
			 timesheet_property_transformer_data << I18n.t("activities_log.#{advanced_time_entries_prefix}timesheet_delete_datetime",  user: user_link, date: executed_at )
		when :timesheet_update
			if timesheet_object_changes.has_key?(:timer_running)
				timesheet_property_transformer_data << I18n.t("activities_log.timesheet_update.#{advanced_time_entries_prefix}timer_#{timesheet_object_changes[:timer_running][1]}_datetime", user: user_link, date: I18n.t("activities_log.timesheet_update.executed_at_datetime", date: executed_at))
			else
				timesheet_update = []
				timesheet_update << I18n.t("activities_log.timesheet_update.#{advanced_time_entries_prefix}text",  content: "" )
				timesheet_update << I18n.t("activities_log.timesheet_update.executed_at_datetime",  date: executed_at ) if executed_at.present?
				if timesheet_object_changes.key?(:hours)
						timer_changes = timesheet_object_changes[:hours].is_a?(Array) ? timesheet_object_changes[:hours].last : timesheet_object_changes[:hours]
						timesheet_update << I18n.t("activities_log.timesheet_update.hours_datetime",  time: timer_changes )
				end
				timesheet_additional_fields(timesheet_object_changes, transformed_data)
				timesheet_update << I18n.t("activities_log.timesheet_create.user_datetime",  user: user_link ) if user_link.present?
				timesheet_property_transformer_data << timesheet_update.join(' ')
				transform_task_related_data(timesheet_object_changes, transformed_data, { type: task_path, task_id: activity[:object][:id] })
			end
		when :timesheet_create
			timesheet_create_info = I18n.t("activities_log.timesheet_create.#{advanced_time_entries_prefix}text")
			timesheet_create_info << I18n.t("activities_log.timesheet_update.executed_at_datetime",  date: executed_at ) if executed_at.present?
			if timesheet_object_changes[:hours]
				timer_changes = timesheet_object_changes[:hours].is_a?(Array) ? timesheet_object_changes[:hours].last : timesheet_object_changes[:hours]
				timesheet_create_info << I18n.t("activities_log.timesheet_create.time_datetime",  time: timer_changes )
			end
			timesheet_additional_fields(timesheet_object_changes, transformed_data)
			timesheet_create_info << I18n.t("activities_log.timesheet_create.user_datetime",  user: user_link ) if user_link.present?

			timesheet_property_transformer_data << timesheet_create_info
			transform_task_related_data(timesheet_object_changes, transformed_data, { type: task_path, task_id: activity[:object][:id] })
		end
		transformed_data[:content] = timesheet_property_transformer_data.join(", ")
		transformed_data
	end

	def transform_task_related_data(timesheet_object_changes, transformed_data, task_related_data)
		return unless timesheet_object_changes[:it_task_id] || timesheet_object_changes.key?(:task_name)
		task_display_id = timesheet_object_changes[:task_display_id].is_a?(Array) ? timesheet_object_changes[:task_display_id].last : timesheet_object_changes[:task_display_id]
		task_name = timesheet_object_changes[:task_name].is_a?(Array) ? timesheet_object_changes[:task_name].last : timesheet_object_changes[:task_name]
		transformed_data[:task_related_activity] = []
		transformed_data[:task_related_activity] << I18n.t("activities_log.timesheet_create.adv_task",  task: generate_link({ type: task_related_data[:type], id: task_related_data[:task_id], task_display_id: task_display_id, name: task_name }) )
	end

	def timesheet_additional_fields(timesheet_object_changes, transformed_data)
		transformed_data.merge!(custom_fields: [], modified_fields: [])
		DEFAULT_ADDITIONAL_FIELDS.each do |second_level_default_field|
			next unless timesheet_object_changes.key?(second_level_default_field)
			value = timesheet_object_changes[second_level_default_field].last
			value = handle_status_value(value) if second_level_default_field == :status
			value = account_format_date_in_user_time_zone(value, {format: :short_day_with_time}) if is_valid_date?(value)
			transformed_data[:custom_fields] << I18n.t("activities_log.timesheet_update.#{second_level_default_field}", value: bold_tag(value))
		end
		transformed_data[:modified_fields] << bold_tag(I18n.t('activities_log.timesheet_update.note')) if timesheet_object_changes.key?(:note)
		return unless timesheet_object_changes.key?(:custom_fields)
		timesheet_object_changes[:custom_fields].each do |custom_field_name, custom_field_value|
			if custom_field_value.last.to_s.eql?(Enrichment::Constant::MODIFIED_FIELD)
				transformed_data[:modified_fields] << bold_tag(custom_field_name)
			else
				value =  custom_field_value.last.to_s
				value =  account_format_date_in_user_time_zone(value, { include_year: true }) if is_valid_date?(value)
				transformed_data[:custom_fields] << I18n.t('ticket_activities.custom_field_name', field_name: custom_field_name.to_s, content: value)
			end
		end
	end

	def transform_timesheets_content(activity, transformed_objects, transformed_data)
		timesheet_changes = timesheet_transformer(activity)
		transformed_objects << timesheet_changes[:content] if timesheet_changes[:content].present?
		sub_contents = []
		sub_contents << timesheet_changes[:task_related_activity].to_sentence if timesheet_changes[:task_related_activity].present?
		sub_contents << timesheet_changes[:custom_fields].to_sentence if timesheet_changes[:custom_fields].present?
		sub_contents << I18n.t('ticket_activities.modified_custom_fields_titlize', content: timesheet_changes[:modified_fields].to_sentence) if timesheet_changes[:modified_fields].present?
		transformed_data[:sub_contents] = sub_contents
		transformed_data
	end

	private

	def handle_status_value(value)
		value = value.is_a?(Integer) ? ::TimeTracking::Constants::TimeEntry::STATUS_MAP[value] : value
		translation_key = value.downcase.gsub(/\s+/, '_')
		I18n.t("helpdesk.time_sheets.form.status.#{translation_key}")
	end
end

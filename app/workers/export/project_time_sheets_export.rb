class Export::ProjectTimeSheetsExport < BaseWorker

	sidekiq_options queue: :project_time_sheets_queue

	include ExportCsvUtil
	include Export::Util
	include FormatDates
	include ApplicationHelper

	DATE_TIME_PARSE = [:created_at, :executed_at]
	CONVERT_TO_HOURS = [:running_time]


	def perform(export_params=nil)
		begin
			@export_params = export_params.symbolize_keys!
			set_current_user
			check_and_create_export :project_time_sheets
			file_string = Sharding.run_on_replica { csv_export }
			options = {:user => User.current,
	               :domain => export_params[:portal_url],
	               :portal_name => export_params[:portal_name]}
	    	if @no_records
	    		@data_export.destroy
			else
				build_file(file_string, "project_time_sheets")
				options.merge!({:export_params => export_params, :url => hash_url(export_params[:portal_url]), :title => @project["title"]})
			end
			DataExportMailer.project_time_sheets_export(options, @no_records).deliver_custom
		rescue => e
			NewRelic::Agent.notice_error(e)
     		puts "Error  ::#{e.message}\n#{e.backtrace.join("\n")}"
      		@data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
		end
	end
  
  private

	def set_current_user
		user = Account.current.users.find(@export_params[:current_user_id])
		user.make_current
		TimeZone.set_time_zone
	end

	def csv_headers
		 {
			I18n.t("export_data.fields.project_id") =>  "display_id",
			I18n.t("export_data.fields.project_name") => "title",
			I18n.t("export_data.fields.task_id") => "task_display_id",
			I18n.t("export_data.fields.task_name") => "task_title",
			I18n.t("export_data.fields.user_name") => "agent_name",
			I18n.t("export_data.fields.billable") => "billable",
			I18n.t("export_data.fields.created_at") => "created_at",
			I18n.t("export_data.fields.executed_at") => "executed_at",
			I18n.t("export_data.fields.hours") => "running_time",
			I18n.t("export_data.fields.module") => "workable_type",
			I18n.t("export_data.fields.note") => "note"
		}
	end

	def csv_export
		headers = csv_headers.keys
		csv_string = CSVBridge.generate do |csv|
			csv << headers
			time_entry_data(csv)
		end
		csv_string 
	end

	def time_entry_data(csv)
		@project = @export_params[:project]
		@time_entry_ids = @export_params[:time_entry_ids]
		@no_records = @time_entry_ids.empty? 
		fields = csv_headers.values
		unless @no_records
			Helpdesk::TimeSheet.where(id: @time_entry_ids).includes(:it_task, :user).find_in_batches do |time_entries|
				time_entries.each do |time_entry|
					record = []
					fields.each do |field|
						if time_entry.respond_to?(field)
							value = time_entry.send(field)
						else
							value = @project[field]
						end
						value = export_datetime_format(value) if (DATE_TIME_PARSE.include?(field.to_sym))
						value = get_time_in_hours(value) if (CONVERT_TO_HOURS.include?(field.to_sym))
						value = value ? I18n.t('helpdesk.time_sheets.billable') : I18n.t('helpdesk.time_sheets.non_billable') if field.to_sym == :billable
						record << strip_formula_injection(value)
					end
					csv << record
				end
			end
	    end
	end
end
# frozen_string_literal: true

class Itil::ActivityExport < BaseWorker

	sidekiq_options queue: :itilExportQueue, retry: 3, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

	include Helpdesk::Utils::LocaleMethods
	include ExportCsvUtil

	def perform(export_params)
		set_current_user export_params
		set_locale
		export_params[:module_name] ||= 'change' #can be removed after initial deployment as we will send module_name
		get_activities export_params
		file_string = csv_export(export_params[:record_headers])
		module_name =  export_params.delete(:module_name)
		build_file(file_string, "#{module_name}_activity", "csv", export_params[:human_display_id]) 
		arg_hash = {user: User.current, human_display_id: export_params[:human_display_id], 
			portal_name: Portal.current&.name, file_path: @file_path, module_name: module_name}
		DataExportMailer.activities_export(arg_hash).deliver_custom
		FileUtils.rm_f @file_path
	end

	protected

	def build_file file_string, type, file_format, human_display_id
		output_dir = "#{Rails.root}/tmp/export/#{Account.current.id}/#{type}" 
		FileUtils.mkdir_p output_dir
		@file_path = "#{output_dir}/#{type.pluralize}_##{human_display_id}-#{Time.now.strftime("%B-%d-%Y-%H:%M")}.#{file_format}"
		File.open(@file_path , "wb") do |f|
			f.write(file_string)
		end
	end

	def get_activities export_params
		start_token = nil
		@all_activities = []
		module_name = export_params[:module_name].to_sym
		while(true) do
			args = {
				object_type: module_name,
				object_id: export_params[:display_id],
				account_id: Account.current.id,
				since: export_params[:since],
				before: export_params[:before],
				start_token: start_token,
				sort_order: export_params[:sort_order],
				api_v2: false,
				private_api: false
			}
			args = asset_filter_params(args, export_params) if module_name == :asset && Account.current.asset_activity_filter?
			activities = FreshpipeServices::BaseService.new().from_consumer(:activity_serv, module_name, args)
			raise StandardError.new("Error fetching data from hypertrail") if activities.nil?   #in case from consumer returned nil
			@all_activities.concat(activities) unless empty_activities_with_start_token?(activities)
			start_token = activities.last[:start_token]
			break if start_token.empty?
		end
	end

	def asset_filter_params(args, export_params)
		args[:actor] = export_params[:actor]
		args[:cond] = export_params[:cond] if export_params[:cond]
		args[:filtered_activity] = export_params[:filtered_activity]
		args
	end

  def empty_activities_with_start_token?(activities)
    activities[0] && activities[0].except(:before_time, :start_token).empty?
  end

	def csv_export(record_headers)
		record_headers ||= %w[Name Time Content Subcontent]
		csv_string = CSVBridge.generate do |csv|
			csv << record_headers
			activity_data(csv)
		end	
		csv_string 
	end

	def activity_data(records=[])
		@records = records
		@all_activities.each do |activity|
			assumed_actor_name = activity[:actor][:name]
			actor_name = activity[:actor][:original_id] ? I18n.t("activities_log.assumed_user", assumed_user: assumed_actor_name, original_user: activity[:actor][:original_name]) : assumed_actor_name
			act_arr = [strip_formula_injection(actor_name), activity[:created_at], strip_formula_injection(RailsFullSanitizer.sanitize(activity[:content]))]
			if activity[:sub_contents].nil?
				@records << act_arr
			else
				subactivity = []
				activity[:sub_contents].each do |subact|
					if subact.is_a?(Array)
						subactivity.push(RailsFullSanitizer.sanitize(subact.join(', ')))
					else
						subactivity.push(RailsFullSanitizer.sanitize(+subact))
					end
				end
				@records << act_arr.push(strip_formula_injection(subactivity.join("\n")))
			end
		end
	end
end

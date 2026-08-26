# frozen_string_literal: true

module AuditLog::Export
	include Export::Util
	AUDIT_OBJECTS = AuditLog::Transformer::OBJECT_TYPE_VS_TRANSFORMER
	HEADERS = %w[time what_changed name action performed_by details ip workspace].freeze

	def process
		begin
			# logger for @args
			Rails.logger.info "process log args #{@args}"
			init_process(@args, @args[:webhook] ? @args[:data][:export_url] : @response[:data][:export_url])
			DataExportMailer.audit_log_export({
				user: User.current,
				file_path: @csv_file_path,
				status: true,
				portal: @args[:portal],
				title: @args[:title]
			}).deliver_custom
			delete_files
		rescue => e
			Rails.logger.tagged("AUDITLOG-EXPORT") { Rails.logger.info "AuditLog export failed while sending email #{e&.message} and backtrace #{e&.backtrace}" }
		end
	end

	def delete_files
		FileUtils.rm_rf(@current_job_folder_path)
		FileUtils.rm_f(@current_job_tar_path)
	end

	def transform(file)
		transformed_data = []
		freshworks_agent_ids = Account.current && Account.current.agents.freshworks_support_agents.pluck(:user_id)
		file.each_line do |line|
			line = JSON.parse(line).deep_symbolize_keys!
			type = line[:content][:type].to_sym
			data = AUDIT_OBJECTS[type].new(line, { freshworks_agent_ids: freshworks_agent_ids }).transform if AUDIT_OBJECTS[type]
			next if data.blank?
			transformed_data << data
		end
		transformed_data
	end

	def populate_csv(transformed_data, file_name, path)
		@csv_file_path = File.join(path, %(#{file_name}.csv))

		CSV.open(@csv_file_path, 'ab') do |csv|
			# write headers
			csv << get_headers
			# write body
			unless transformed_data.empty?
				transformed_data.each do |log|
					changes = RailsFullSanitizer.sanitize(log[:changes].join(', '))
					next if changes.blank?
					row = []
					row << log[:time]
					row << I18n.t("js_translations.audit_logs.transformer.object_type.#{log[:object_type]}")
					row << escape_csv_injection(log[:object_name])
					row << log[:action]
					row << escape_csv_injection(get_actor_name(log))
					row << changes
					row << log[:ip_address]
					row << escape_csv_injection(log.dig(:workspace, :workspace_name)) if Workspace.multi_workspace_mode?
					csv << row
				end
			end
		end
	end

	def get_headers
		headers = HEADERS.map do |head|
			next if head.eql?('workspace') && Workspace.single_workspace_mode
			I18n.t("admin.audit_logs.table.header.#{head}")
		end
		headers.compact()
	end

	def transform_and_generate_csv_zip(path)
		Dir.foreach(path) do |file|
			# skip . and .. when iterating
			next if file == '.' || file == '..'
			file = File.open(Rails.root.join(path, file), 'r')
			next if File.size(file) == 0
			# process
			context = User.current || Account.current
			I18n.with_locale(context.language) do
				transformed_data = transform(file)
				populate_csv(transformed_data, 'audit_export', path)
			end
		end

		# zip file to be used for archived export
		# @zip_file_path = File.join("#{path}", "#{@account_id}.zip")
		# zip_files(@zip_file_path, Dir.glob(File.join("#{path}/*.csv")))
	end

	def init_process(params, url)
		random_id = UUIDTools::UUID.timestamp_create.hexdigest
		@account_id = Account.current.id
		# path to current user audit export folder
		current_user_folder_path = "#{Rails.root}/tmp/export/#{@account_id}/audit/#{params[:current_user_id]}"
		# path to job id folder
		@current_job_folder_path = "#{current_user_folder_path}/#{random_id}"
		# path to download file
		@current_job_tar_path = "#{current_user_folder_path}/#{random_id}.tar.gz"
		# make a folder with job id
		FileUtils.mkdir_p @current_job_folder_path
		write_file_from_remote(url, @current_job_tar_path)
		# extract
		system("tar -xzf #{@current_job_tar_path} -C #{@current_job_folder_path}")
		transform_and_generate_csv_zip(@current_job_folder_path)
		# logger for params
		Rails.logger.info "export params #{params}"
	end

	def get_actor_name(params)
		if params[:ori_actor_name].present? && 'user'.eql?(params[:object_type])
			params[:actor_name]&.concat(" (#{I18n.t("js_translations.audit_logs.assumed_by", agent_name: params[:ori_actor_name])})")
		elsif params[:freshworks_support_label].present?
			"#{params[:actor_name]} (#{params[:freshworks_support_label]})"
		else
			params[:actor_name]
		end
	end
end

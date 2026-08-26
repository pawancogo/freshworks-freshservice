# frozen_string_literal: true

class ExportAudit < BaseWorker
	sidekiq_options queue: :itilExportQueue, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

	include Export::Util
	include AuditLog::Export

	def perform(args)
		@args = args.deep_symbolize_keys!
		set_current_user(@args)

		# as of now only doing webhook case and not doing polling
		if @args[:webhook]
			process
		# else
		# 	@response = FreshpipeServices::BaseService.new().from_consumer_raw(
		# 		:audit_log_service,
		# 		@args.merge!({ sub_type: :file_export, job_id: @args[:job_id], account_id: Account.current.id })
		# 	)

		# 	if @response && @response[:status].to_i == 2000 # export success
		# 		process
		# 	elsif @response && @response[:status].to_i == 4000 # export failed
		# 		DataExportMailer.audit_log_export({ 
		# 			user: User.current, 
		# 			file_path: nil, 
		# 			status: false,
		# 			portal: @args[:portal]
		# 		}).deliver_custom
		# 	else # (1001, 1002, 2001) export queued, export processing, webhook
		# 		Rails.logger.debug { "worker audit export - #{@args}" }
		# 	end
		end
	end
end
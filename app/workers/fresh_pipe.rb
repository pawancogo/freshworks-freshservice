class FreshPipe < BaseWorker

	sidekiq_options queue: :to_fresh_pipe

	# sidekiq_retry_in do |count|
	# 	case count
	# 	when 0
	# 		20
	# 	when 1
	# 		45
	# 	when 2
	# 		120
	# 	end
	# end

	sidekiq_retries_exhausted do |job, exception|
		sidekiq_retry_handler(job, exception)
	end

	def perform(args)
		custom_payload_type = args[:custom_payload_type]
		params = args[:params].deep_symbolize_keys!
		FreshpipeServices::PushToCentral.new(custom_payload_type).perform(params)
	end

	def job_tag(args)
	   (args&.is_a?(Hash) && (args[:custom_payload_type] || args.dig(:params, 'payload_type'))) || :central_v2
	end
end

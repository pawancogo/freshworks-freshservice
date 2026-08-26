class FreshpipeServices::BaseService
	include Fdadmin::ApiCallConstants
	include Enrichment::Constant

	def from_consumer(consumer_type,model_name,args)
		activities = []
		consumer = Enrichment::ConsumerFactory.build(consumer_type)
		service_handler = get_service_handler(consumer_type,args,consumer.get_required_url(args))
		service_handler.query_params = consumer.get_query_params(args)
		begin
			response = service_handler.make_request
			response_content = response.parsed_response
			if consumer.is_model_supported?(model_name)
				post_enricher = consumer.post_enricher
				post_enricher.enrich(response_content,args)
			else
				FreshpipeServices::Errors::ModelTypeNotSupported.new(model_name, consumer_type)
			end
		rescue => e
			Rails.logger.tagged("AUDITLOG-EXPORT") { Rails.logger.info "AuditLog export on calling hypertail #{e&.message} and backtrace #{e&.backtrace}" }
			response_code = response.code rescue nil
			NewRelic::Agent.notice_error(e, { message: "Error Retriving the Data from the Consumer - #{consumer_type} - response_code:#{response_code}" })
			return nil
		end
	end

	def from_consumer_raw(consumer_type, args)
		consumer = Enrichment::ConsumerFactory.build(consumer_type)
		service_handler = get_service_handler(consumer_type, args, consumer.get_required_url(args))
		begin
			response = service_handler.make_request
			response.parsed_response.deep_symbolize_keys!
		rescue => e
			Rails.logger.tagged("AUDITLOG-EXPORT") { Rails.logger.info "AuditLog export on calling hypertail #{e&.message} and backtrace #{e&.backtrace}" }
			response_code = response.code rescue nil
			NewRelic::Agent.notice_error(e, { message: "Error Retriving the Data from Non Enrichment Consumer - #{consumer_type} - response_code:#{response_code}" })
			return nil
		end
	end

	def get_service_handler(handler_type, args, required_url = nil)
		service_handler = FreshpipeServices::ServiceHandler.new(required_url)
		service_config = nil
		case handler_type
			when :central_v2
				service_config = FreshpipeServiceConfig[handler_type]
			when :audit_log_service
				service_config = FreshpipeServiceConfig[:consumers][handler_type]
				sub_type = args.delete(:sub_type)
				if sub_type == :filtered_export || sub_type == :file_export
					service_handler.request_type = HTTP_METHOD_TO_CLASS_MAPPING[FreshpipeServiceConfig[:consumers][handler_type][sub_type][:request_type]]
				end
			else
				service_config = FreshpipeServiceConfig[:consumers][handler_type] 
		end
		service_handler.handler_type = handler_type
		service_handler.request_url ||= service_config[:url]
		service_handler.request_type ||= HTTP_METHOD_TO_CLASS_MAPPING[service_config[:request_type]]
		service_handler.headers = generate_headers(handler_type,service_config)
		if service_handler.request_type == Net::HTTP::Get
			service_handler.query_params = args
		elsif args.is_a?(String)
			service_handler.body = args
		else
			service_handler.body = args.to_json
		end
		service_handler
	end

	private

		def generate_headers(handler_type,config)
			case handler_type
				when :central_v2
					{
						"service" => config[:token],
						"Content-Type" => config[:content_type]
					}
				when :activity_serv, :audit_log_service
					{
						"Authorization" => "Basic #{config[:token]}",
						"Content-Type" => config[:content_type]
					}
				else
			end	
		end


end

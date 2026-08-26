class Integrations::OperationsHandlerWorker

	class IntegrationCaller < BaseWorker
		def perform(options={})
	 		begin
	 			Integrations::IntegrationOperationsHandler.new.send(options[:operation_name], options)
	 		rescue => error
			  NewRelic::Agent.notice_error(error)
			end
	 	end
	end

	class GoogleCalendar < IntegrationCaller

	  sidekiq_options queue: :calendar_integration
	end

	class OfficeCalendar < IntegrationCaller

	  sidekiq_options queue: :calendar_integration
	end

	class SlackWorker < IntegrationCaller

	  sidekiq_options queue: :slack_integration
	end
end

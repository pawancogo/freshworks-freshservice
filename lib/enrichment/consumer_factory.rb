class Enrichment::ConsumerFactory
	
	include Enrichment::Constant

	def self.build(consumer_type)
		case consumer_type
			when :activity_serv
				Enrichment::ActivityServices::Consumer.new()
			when :ML
				Enrichment::Sas::Consumer.new()	
			when :audit_log_service
				Enrichment::AuditLogService::Consumer.new()
			else
				raise Enrichment::Errors::InvalidConsumerType.new(consumer_type)
		end

	end

end
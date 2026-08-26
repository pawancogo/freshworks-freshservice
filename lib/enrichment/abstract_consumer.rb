class Enrichment::AbstractConsumer
	
	include Enrichment::Constant

	# Override in sub-class
	def type
		raise Enrichment::Errors::ConsumerTypeNotDefined.new()
	end

	def get_supported_models
		return [] if EnrichmentConfig[type].nil?
		EnrichmentConfig[type].keys
	end


	def is_model_supported?(model_name)
		get_supported_models.include?(model_name)
	end


	def get_model
		raise Enrichment::Errors::ModelGetterNotDefined.new()
	end


	def post_enricher
		self.class::PostEnricher.new()
	end

	def is_enabled?(current_account_id=0)
		raise Enrichment::Errors::MethodNotImplemented(:is_enabled,self.class)
	end

	def get_required_url(args)
		service_config = FreshpipeServiceConfig[:consumers][type]
		service_config[:url]
	end

	class PostEnricher
		def enrich(response)
			raise Enrichment::Errors::MethodNotImplemented(:enrich,self.class)
		end
	end


end

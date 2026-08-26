class Enrichment::AbstractModel
	
	def pre_enricher
		self.class::PreEnricher.new(self)
	end


	def name
		raise Enrichment::Errors::ModelNameNotDefined.new(self.class)
	end

end
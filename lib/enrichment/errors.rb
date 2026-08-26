class Enrichment::Errors

	class ModelGetterNotDefined < NotImplementedError
		def initialize
			super("Should implement the get model using the model factory. Refer Base Consumer Class.")
		end
	end

	class InvalidModelType < TypeError
		def initialize(model_type)
			super("Invalid Model Type - #{model_type}")
		end
	end


	class InvalidConsumerType < TypeError
		def initialize(consumer_type)
			super("Invalid Consumer Type - #{consumer_type}")
		end
	end

	class ModelNameNotDefined < NotImplementedError
		def initialize(klass)
			super("Model Name not defined by the class - #{klass}")
		end
	end
	
end
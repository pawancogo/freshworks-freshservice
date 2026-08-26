class FreshpipeServices::Errors
	class InvalidEventType < TypeError
		def initialize(event_type)
			super("Invalid Event Type - #{event_type}")
		end
	end

	class ModelTypeNotSupported < TypeError
		def initialize(model_name,consumer_type)
			super("Model - #{model_name} is not supported by the consumer #{consumer_type}")
		end
	end
end
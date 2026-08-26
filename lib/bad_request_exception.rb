class BadRequestException < StandardError

	attr_accessor :options

	def initialize(opts={})
		msg = opts.delete(:msg)
		@options = opts
		super(msg)
	end

	def fallback_location
		@options[:fallback_location]
	end

end
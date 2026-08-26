# frozen_string_literal: true

class FreshpipeServices::ServiceHandler

	attr_accessor :request_url, :request_type, :headers, :body, :query_params, :handler_type

	# Initializing the service handler.
	def initialize request_url=nil, request_type=nil, headers=nil, body=nil, query_params=nil
		self.request_url = request_url
		self.request_type = request_type
		self.headers = headers
		self.body = body
		self.query_params = query_params
	end

	# Trying with the api call.
	def make_request
		self.class.circuit(handler_type).run do
			params = {headers: headers}
			# since httparty sets same timeout for both opening connection and reading data based on timeout, i am setting it to read timeout
			params[:timeout] =  CircuitConstants.get_config[:central][:read_timeout] 
			
			if request_type.equal?(Net::HTTP::Post)
				params[:body] = body
			else
				params[:query] = query_params
			end
			HTTParty::Request.new(self.request_type, self.request_url, params).perform
		end
	end

	def handler_type=(type)
		@handler_type = type.eql?(:central_v2) ? :central_service : type
	end

	def self.open?(_type)
		circuit(_type).open?
	end

	private 

	def self.circuit(_type)
		Circuitbox.circuit(_type, CircuitConstants.get_config[:central])
	end
end

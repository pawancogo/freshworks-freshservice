class FreshpipeServices::Sanitizer


	# Removes all keys with nil as value.
	def self.sanitize_payload(payload)
		if payload.kind_of?(Hash)
			sanitize_hash(payload)
		elsif payload.kind_of?(Array)
			sanitize_array(payload)
		end
		payload		
	end


	def self.sanitize_hash(payload)
		payload.keys.each do |key|
			payload.delete(key) if payload[key].nil?
			if payload[key].kind_of?(Hash)
				sanitize_hash(payload[key])
			elsif payload[key].kind_of?(Array)
				sanitize_array(payload[key])
			end
		end
	end


	def self.sanitize_array(payload)
		payload.each do |item|
			if item.kind_of?(Hash)
				sanitize_hash(item)
			elsif item.kind_of?(Array)
				sanitize_array(item)
			end
		end

	end


	private_class_method :sanitize_hash, :sanitize_array
end
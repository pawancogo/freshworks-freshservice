class CircuitConstants
	def self.get_config
		class_variable_defined?(:@@circuit_config) ? class_variable_get(:@@circuit_config) : class_variable_set(:@@circuit_config, get_circuitconfig)
	end

	def self.get_circuitconfig
		config = YAML.load_file("#{Rails.root}/config/circuit_breaker.yml")[Rails.env]
		# this needs to be with_indifferent_access for circuits to work.
		circuit_config = config.symbolize_keys!.with_indifferent_access
		
		circuit_config.each do |service_name,service_config|
			# circuit breaker expects exception list in the class form like Timeout::Error. So we need to constantize
			service_config[:exceptions] = service_config[:exceptions].keys.map! {|ex| Kernel.const_get(ex) }
		end
		circuit_config
	end
end
module Software::SamHelper

	def self.included(base)
		base.extend(ClassMethods)
	end

	module ClassMethods
		def trim(str,limit_by)
			str[0..limit_by-1]
		end

		def sanitize_array(field, params)
			if params.key?(field)
				sanitized_array = Array.wrap(params[field]).map! { |x| RailsFullSanitizer.sanitize(x.to_s.strip) }.uniq.reject(&:blank?)
				params[field] = sanitized_array
			end
		end
	end
end

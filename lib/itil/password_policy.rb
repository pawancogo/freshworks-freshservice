module Itil::PasswordPolicy

	module InstanceMethods
		
		def password_expired?
			false
		end

		def require_password_changed?
			false
		end

		def update_old_passwords
			nil
		end

		def update_password_expiry_date
			nil
		end
	end
	
	def self.included(base)
		base.send :include, InstanceMethods
	end
end
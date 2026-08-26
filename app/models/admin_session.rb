class AdminSession < Authlogic::Session::Base
	before_create  :reset_persistence_token
  	before_destroy :reset_persistence_token
	authenticate_with AdminUser
	logout_on_timeout true
	attr_accessor :email, :password, :match
	generalize_credentials_error_messages true

	def reset_persistence_token
      self.attempted_record.reset_persistence_token 
    end

end

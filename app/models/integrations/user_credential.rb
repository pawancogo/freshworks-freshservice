class Integrations::UserCredential < ApplicationRecord
  self.primary_key = :id
	include Integrations::AppsUtil
	belongs_to :installed_application, :class_name => 'Integrations::InstalledApplication'
	belongs_to :user
	belongs_to_account
	serialize :auth_info, Hash

	before_save :auth_config

	self.table_name =  "integrations_user_credentials"

	scope :with_conditions, lambda { |conditions| where(conditions) }

	def self.add_or_update(installed_application, user_id, parameters = {})
		user_credential = installed_application.user_credentials.find_by(user_id: user_id)
		unless user_credential
			user_credential = installed_application.user_credentials.build
			user_credential.user_id = user_id
		end
		user_credential.auth_info = parameters
		user_credential.account_id = installed_application.account_id
		user_credential.save!
	end

	def auth_config
		return if installed_application.application.options[:auth_config].blank?
		ac = installed_application.application.options[:auth_config]
		unless ac.blank?
			execute(ac[:clazz], ac[:method], self)
		end		
	end
	  
end

# frozen_string_literal: true
module Channel
module Phone
class SettingDecorator < ::ApiDecorator
	include ::Phone::ApiHelper
	
	delegate :configs,:id, to: :record

	def initialize(record, options)
		super(record)
	end

	def fetch_users
		record.user_credentials.includes(user: :avatar)
	end

	def get_licence_count
		licence_details = fetch_licence_count
		licence_details.users_limit - licence_details.active_users_count
	 rescue => e
        Rails.logger.info "Exception here unable to fetch licence details #{e.message}"
        return -1
	end

end
end
end

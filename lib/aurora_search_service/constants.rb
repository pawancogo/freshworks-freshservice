# frozen_string_literal: true
# frozen_string_literal :true
module AuroraSearchService
  module Constants
    JWT_TOKEN_EXPIRE_TIME = 600 # 10 mins in seconds
    SEARCH_PATH = "#{AURORA_SEARCH_CONFIG[:esv2_service_host]}/#{AURORA_SEARCH_CONFIG[:product_name]}/%{account_id}/%{module_name}/search"
    ONBOARD_PATH = "#{AURORA_SEARCH_CONFIG[:esv2_service_host]}/#{AURORA_SEARCH_CONFIG[:product_name]}/account"
    OFFBOARD_PATH = "#{AURORA_SEARCH_CONFIG[:esv2_service_host]}/#{AURORA_SEARCH_CONFIG[:product_name]}/account/%{account_id}"
  end
end

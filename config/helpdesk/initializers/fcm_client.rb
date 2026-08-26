# frozen_string_literal: true
Fcm.configure do |config|
  config.host = AppConfig['fcm_url']
  config.timeout = 20
end
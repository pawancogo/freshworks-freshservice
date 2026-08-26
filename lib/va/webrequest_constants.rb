# frozen_string_literal: true

module Va::WebrequestConstants
  AUTH_TYPES = { 1 => 'api_key', 2 => 'basic_auth', 3 => 'no_auth', 4 => 'OAuth 2.0'}
  AUTH_TYPE_KEYS = {'key_api_key' => :key, 'key_basic_auth' => :username, 'value_api_key' => :value, 'value_basic_auth' => :password }
  WEBREQUEST_TEST_PARAMS_KEYS = %I(authentication params)
end

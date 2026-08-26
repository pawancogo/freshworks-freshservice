module ApplicationsHelper

	# Function Needs to removed as due to function name duplicated in a another module CMDB.
	def redis_key(provider)
		key_options = { :account_id => @account.id, :provider => provider}
    	Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
	end

	def set_redis_key(provider, config_params)	
		key_options = { :account_id => @account.id, :provider => provider}
    	key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)	
		kv_store = Redis::KeyValueStore.new(key_spec, config_params, {:group => :integration, :expire => 3000})
    	kv_store.set_key
	end

	def get_redis_key(provider)
		key_options = { :account_id => @account.id,:provider => provider}			
	    kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options))
	    kv_store.group= :integration
	    puts "max " + kv_store.get_key.to_s
	    kv_store.get_key
	end

	def surveymonkey_params(provider)
		"{\"app_name\":\"#{provider}\", 
			\"oauth_token\":\"5f21246b-78d7-4b48-a700-edc3b70185f7\", 
      \"uid\":\"sample@freshdesk.com\"}"
	end

	def salesforce_params(provider)
		"{\"app_name\":\"#{provider}\", 
			\"oauth_token\":\"00DE0000000aCv7!\", 
      \"uid\":\"sample@freshdesk.com\",
      \"instance_url\":\"https://ap1.salesforce.com\" }"
	end

  def slack_params(provider)
    "{\"app_name\":\"slack\",\"refresh_token\":\"\",
    \"oauth_token\":\"dummytoken\"}"
  end

  def google_contacts_params(provider, iapp_id)
  	"{\"app_name\":\"#{provider}\",\"refresh_token\":\"123\",\"oauth_token\":\"123\",\"info\":{\"email\":\"support@freshdesk.com\",\"first_name\":\"Support\",\"last_name\":\"freshdesk\",\"name\":\"freshdesk\"},\"iapp_id\":\"#{iapp_id}\"}"
  end

end
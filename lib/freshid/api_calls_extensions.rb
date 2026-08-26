module Freshid::ApiCallsExtensions
  def self.prepended(base)
    class << base
      prepend ClassMethods
    end  
  end

  module ClassMethods
    include Redis::RedisKeys
    include Redis::OthersRedis

    def get_client_credential_token_from_cache
      ###### Overridden ######
      get_others_redis_key(FRESHID_CLIENT_CREDS_TOKEN_KEY)
    end

    def cache_client_credential_token(token, key_expiry_time)
      ###### Overridden ######
      set_others_redis_key(FRESHID_CLIENT_CREDS_TOKEN_KEY,token,key_expiry_time)
    end
  end
end
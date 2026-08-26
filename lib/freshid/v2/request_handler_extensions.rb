module Freshid::V2::RequestHandlerExtensions
  include Redis::RedisKeys
  include Redis::OthersRedis

  def get_client_credential_token_from_cache
    ###### Overridden ######
    get_others_redis_key(FRESHID_V2_CLIENT_CREDS_TOKEN_KEY)
  end

  def cache_client_credential_token(token, key_expiry_time)
    ###### Overridden ######
    set_others_redis_key(FRESHID_V2_CLIENT_CREDS_TOKEN_KEY, token, key_expiry_time)
  end

  def get_client_cred_with_domain_token_from_cache(org_domain = nil)
    ###### Overridden ######
    org_domain ||= Account.current.organisation_domain
    key = Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % {organisation_domain: org_domain}
    req_token = RequestStore.read(key)
    return req_token if req_token.present?
    RequestStore.store[key] = get_others_redis_key(key)
  end

  def cache_client_cred_with_domain_token(token, key_expiry_time, org_domain = nil)
    ###### Overridden ######
    org_domain ||= Account.current.organisation_domain
    key = Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % {organisation_domain: org_domain}
    RequestStore.store[key] = token
    set_others_redis_key(key, token, key_expiry_time)
  end
end


module Itil::ServiceAuth
  private

  def check_auth_from_jwt(encoded_key = params[:access_key])
    begin
      payload = JSON.parse(jwt_decode64(encoded_key.split('.')[1]))
      @payload_id = payload['id']
      JWT.decode encoded_key, service_authentication_from_cache[:secret]
    rescue => e
      Rails.logger.error("Error while authenticating - #{e.message} for account id:#{Account.current.id}")
      return false
    end
	end

  def jwt_decode64(str)
    # code copied from https://github.com/jwt/ruby-jwt/blob/master/lib/jwt.rb #base64url_decode
    str += '=' * (4 - str.length.modulo(4))
    Base64.decode64(str.tr('-_', '+/'))
  end

  def service_authentication_from_cache
    key = MemcacheKeys::SERVICE_AUTHENTICATION % {account_id: Account.current.id, service_authentication_id: @payload_id}
    MemcacheKeys.fetch(key) do
      account = Account.current
      begin
        service = account.service_authentications.find(@payload_id)
      rescue
        raise "not able to find service_authentication with id:#{@payload_id}"
      end
      {secret: service.secret, service_id: service.service_id}
    end
  end
end

def retrieve_fid_secret_from_cache(kid)
  key = MemcacheKeys::KEY_HASH[:mkp_fid_secret_hash]
  MemcacheKeys.fetch(key) do
    begin
      secret = get_secret_from_fid(kid)
    rescue
      raise "Exception while calling the FreshId API to retrieve the pub cert"
    end
    secret[:secret]
  end
end

def retrieve_fid_oauth_secret_from_cache(kid)
  begin
    key = fid_oauth_secret_cache_key
    unless BaseRedis.hexists(key, kid)
      secret_resp = get_secret_from_fid(kid, true)
      cache_oauth_secret(key, secret_resp)
    end
    cache_val = BaseRedis.get_value_from_hash_key(key, kid)
    return nil if cache_val.blank?
    JSON.parse(cache_val)
  rescue => e
    raise "FID Oauth Exception while calling the FreshId API to retrieve the pub cert, msg: #{e.message}"
  end
end

def get_secret_from_fid(kid, oauth = false)
  auth = {username: FRESH_ID_V2_CONFIG[:client_id], password: FRESH_ID_V2_CONFIG[:client_secret]}
  response = HTTParty.get(get_cert_domain(oauth) + FRESH_ID_V2_CONFIG[:cert_endpoint], auth)
  Rails.logger.info("Response received from freshId for public cert :: #{oauth} :: #{response&.inspect}")
  return unless  response && response.code == 200
  if oauth
    BaseRedis.remove_key(fid_oauth_secret_cache_key)
    response.parsed_response["keys"]
  else
    response.parsed_response["keys"].each do |item|
      return {secret: item} if item["kid"] == kid
    end
  end
end

def get_cert_domain(oauth)
  oauth ? "https://#{Account.current.organisation_domain}" : FRESH_ID_V2_CONFIG[:cert_default_domain]
end

def cache_oauth_secret(key, secret_resp)
  secret_resp.each do |item|
    BaseRedis.add_to_hash(key, item["kid"], item.to_json)
  end
  BaseRedis.set_expiry(key, 1.day.to_i)
end

def fid_oauth_secret_cache_key
  Redis::RedisKeys::FID_OAUTH_SECRET % { account_id: Account.current.id, org_uid: Account.current.organisation_from_cache&.org_uid }
end

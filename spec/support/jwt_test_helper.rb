module JwtTestHelper

  config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  SERVICE_CONFIGS = config[:service_configs]

  def generate_jwt_token(user_id, account_id, jti, iat, algorithm = 'HS256')
    payload = {:jti => jti, :iat => iat,
               :user_id => user_id, :account_id => account_id}
    single_access_token = @account.users.find_by(id: payload[:user_id]).single_access_token
    JWT.encode payload, single_access_token, algorithm
  end

  def generate_jwt_for_run_as_user
	jwt = JWT.encode({"iss": "ml", "exp": "32434543233"}, SERVICE_CONFIGS['ml'.to_sym])
  end

  def generate_fid_jwt
    rsa = OpenSSL::PKey::RSA.generate(2048)
    kid_hash = retrieve_fid_secret_from_cache('92595710205972640')
    JWT.encode({
                       user_id: '469126277518344551',
                       module_type: 'DEFAULT',
                       email: @agent.email,
                       session_scope: 'UNACTIVATED',
                       iss: 'logeshnarayanan.myfreshworks.dev',
                       organsiation_domain: 'logeshnarayanan.myfreshworks.dev',
                       redirect_uri: 'https://localhost.freshservice-dev.com:3000',
                       exp: 1669837932,
                       iat: 1669060407,
                       jti: 'e3f118de-0d2b-421a-916d-c509de0f9968'
                     }, rsa.to_pem, 'HS256', {"kid": kid_hash["kid"]})
  end

  def generate_fid_oauth_jwt(oauth = true)
    rsa = OpenSSL::PKey::RSA.generate(2048)
    kid_hash = retrieve_fid_oauth_secret_from_cache('558597266701175193')
    kid = kid_hash&.dig('kid') || '558597266701175193'
    payload_hash = {
      "jti": 324324902935454,
      "user_email": "sample@freshservice.com",
      "organisation_id": 324324902935453,
      "account_id":122,
      "bundle_id": 4567,
      "organisation_domain": "xyz.myfreshorks.com",
      "scope": %w[freshservice.tickets.read freshdesk.tickets.write freshchat.converstation.read],
      "app_id": 1271198,
      "iat": 1671429133,
      "exp": 1671429133,
      "sub": 1
    }.transform_keys(&:to_s)
    JWT.encode(payload_hash, rsa.to_pem, 'HS256', {"kid": kid, "ext_oauth": oauth})
  end
end

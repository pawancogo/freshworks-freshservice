module Sharepoint
  class OauthUrl
    def initialize(request:)
      @account = Account.current
      @current_user = User.current
      @request = request
    end

    def call
      "https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=#{client_id}&response_type=code&redirect_uri=#{redirect_uri}&response_mode=query&scope=#{scope}&state=#{state}&prompt=consent"
    end

    private

    def redirect_uri
      SHAREPOINT_CONFIG[:redirect_uri]
    end

    def client_id
      SHAREPOINT_CONFIG[:client_id]
    end

    def scope
      URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default offline_access')
    end

    def state
      state_token = SecureRandom.hex(10)
      BaseRedis.set_key_and_expiry("SHAREPOINT_STATE_#{state_token}", { account_id: @account.id, request_host: @request.host, user_id: @current_user.id }.to_json, 10.minutes.to_i)
      state_token
    end
  end
end

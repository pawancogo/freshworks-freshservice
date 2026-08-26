module Integrations::Quickbooks::Constant

	ACCESS_TOKEN_RENEWAL_URI = "https://oauth.platform.intuit.com/oauth2/v1/tokens/bearer"

	DISCONNECT_URI = "https://developer.api.intuit.com/v2/oauth2/tokens/revoke"

 	OPENID_URL = "https://openid.intuit.com/openid/xrds"
	# renew the access token after 150 days
	TOKEN_RENEWAL_DAYS = 1

end
const APP_NAME = 'logmein';

const OPTIONS = {
	app_name: APP_NAME,
	use_server_password: true,
	ssl_enabled: true,
	domain: 'https://secure.logmeinrescue.com',
	auth_type: 'NoAuth'
}

const URL_ENDPOINTS = {
	generateAuthCode: {
		rest_url: `API/requestAuthCodeSSO.aspx?ssoid={sso_id}&pwd={password}&company={company_id}`,
	},
	updateAuthCode: `{domain}/integrations/user_credentials?id=logmein`,
	generatePinCode: {
		rest_url: `API/requestPINCode.aspx?cfield0={reqName}&tracking0=INTEGRATIONS_LOGMEIN:{account}:{ticket}:{agent}:{secret}&notechconsole=1&authcode={authcode}`,
	},
	techConsole: {
		rest_url: `SSO/GetLoginTicket.aspx?ssoid={sso_id}&Password={password}&CompanyID={company_id}`
	},
	updatePinCode: `{domain}/integrations/logmein/update_pincode`
};

export {
	APP_NAME,
	OPTIONS,
	URL_ENDPOINTS
};
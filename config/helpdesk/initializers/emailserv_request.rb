# frozen_string_literal: true
Rails.application.reloader.to_prepare do
EmailServRequest::Configuration.configure({
	host: EMAIL_SERVICE_CONFIG[:host],
	path: EMAIL_SERVICE_CONFIG[:antivirus_urlpath],
	authorization: EMAIL_SERVICE_CONFIG[:token],
	read_timeout: EMAIL_SERVICE_CONFIG[:timeout],
	circuit_breaker: Circuitbox.circuit(:custom_mailbox, CircuitConstants.get_config[:custom_mailbox])
})
end

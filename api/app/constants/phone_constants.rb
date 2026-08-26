module PhoneConstants
	INTEGRATION_ACTIONS = [:link_account,:signup_account]

	ERROR_MESSAGE_MAP = {
       empty_domain: "domain is empty",
       empty_email: "email is empty",
       empty_password: "password is empty", # pragma: allowlist secret
    }.deep_freeze

    WEBHOOK_EVENTS = ["call_updated", "recording_updated", "add_ticket", "call_notes"].freeze

    ALLOWED_CALL_STATUSES = ["voicemail_inprogress", "voicemail", "abandoned", "completed"].freeze

end

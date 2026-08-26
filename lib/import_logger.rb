# frozen_string_literal: true
class ImportLogger < Logger
	def format_message(severity, timestamp, progname, msg)
		message = "account_id::#{Account.current.try(:id)} : #{timestamp.to_formatted_s(:db)} #{msg}\n"
		"[#{RequestStore.read(:jid)}] #{message}"
	end
end

class CustomLogger < Logger

	def format_message(severity, timestamp, progname, msg)
		truncated_msg = msg.to_s[0...Helpkit::MAX_LOG_CHARACHTER]
		"#{timestamp.to_formatted_s(:db)} #{truncated_msg}\n"
	end

end

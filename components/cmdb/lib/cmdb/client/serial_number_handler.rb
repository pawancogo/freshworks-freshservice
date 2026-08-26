module Cmdb::Client::SerialNumberHandler

	INVALID_SERIAL_NUMBERS = ["SNMP No-Such-Object", "SERIAL#", "To Be Filled By O.E.M.", "SERIALNUMBER", "1234567890", "OEM", "System Serial Number", "Default string", "SNMP No-Such-Instance"].map { |s| s.downcase.delete(" ") }

	def filter_serial_number serial_number
		(serial_number.blank? || INVALID_SERIAL_NUMBERS.include?(serial_number.downcase.delete(" ")) || config_serial_numbers.include?(serial_number)) ? nil : serial_number
	end 

	def config_serial_numbers
		Config.discovery_serial_number_config.try(:[], :serial_numbers) || []
	end
end

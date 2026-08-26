# frozen_string_literal: true
FactoryBot.define do
	factory :itil_status, class: Itil::Status do
		# Unique on (account_id, name, custom_field_type) and (account_id, custom_field_type, api_name).
		name { "ItilStatus-#{SecureRandom.hex(8)}" }
	end
end

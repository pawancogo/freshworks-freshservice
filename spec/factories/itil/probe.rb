# frozen_string_literal: true
FactoryBot.define do
	factory :itil_probe, class: Itil::Probe do
		host_name { SecureRandom.hex(6) }
		host_os { Faker::Lorem.characters(number: 30) }
		ip_address { Faker::Internet.ip_v4_address }
		serial_number { SecureRandom.hex(6) }
		version { "5.2.0" }
		configuration_type { 0 }
	end

	factory :itil_ad_user, class: Itil::AdUser do
		login_name { "#{Faker::Name.name}-#{SecureRandom.uuid}" }
		itil_domain { |ad| ad.association(:itil_domain) }
		guid { SecureRandom.uuid }
		user { |ad| ad.association(:user)  } # should not be harcoded like this
	end

	factory :itil_domain, class: Itil::Domain do
		sequence(:name) { |d| "#{Faker::Lorem.words(number: 1).join}-#{SecureRandom.uuid}-#{d}" }
	end

	factory :itil_scan_agent, class: Itil::ScanAgent do |scan_agent|
		scan_agent.probe { |scan_agnt| scan_agnt.association(:itil_probe) }
		scan_agent.config_item { |scan_agnt| scan_agnt.association(:cmdb_config_item) }
		scan_agent.uninstalled { false }
		scan_agent.disabled { false }
		scan_agent.version { "3.4.0" }
		scan_agent.serial_number { SecureRandom.hex(6) }
	end
end

# frozen_string_literal: true
FactoryBot.define do
	factory :itil_portal, class: Portal do
		language { "en" }
		main_portal { false }
		ssl_enabled { false }
	end

	factory :helpdesk_attachment, class: Helpdesk::Attachment do
		attachable_type { "Portal" }
		content_updated_at { Time.zone.now }
	end
end

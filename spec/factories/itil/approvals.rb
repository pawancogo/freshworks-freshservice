# frozen_string_literal: true
FactoryBot.define do
	factory :itil_approvals, class: Itil::Approval do
		user { FactoryBot.create(:user) }
		approval_status { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }
		approvable_type { 'Itil::Change' }
		approvable_id { |a| a.association(:itil_change).id }
	end

	factory :service_request_approvals, class: Itil::Approval do
		user { FactoryBot.create(:user) }
		approval_status { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }
		approvable_type { 'Helpdesk::Ticket' }
		approvable_id { |a| a.association(:helpdesk_ticket).id }
	end
end

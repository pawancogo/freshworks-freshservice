require_relative '../../spec_helper'

describe Itil::ChangeImpact do
	include Itil::ChangeHelper
	include Change::ChangesTestHelper

	describe "accessible attributes" do

		subject { Itil::ChangeImpact }

		@attr_protected = %W(account_id change_id attachments)

		@attr_accessible = %W(user_id description description_html)

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	describe "activites" do 
		
		@supported_actions = {
			:initial => true,
			:destroyed => true
		}

		let(:description) { 
			{ 
				:initial => 'itil.activities.change_impact.new_impact.long',
				:destroyed => 'itil.activities.change_impact.deleted.long'
			}
		}

		let(:notable) { create_change } 
			
		subject { notable.build_change_impact(:description_html => Faker::Lorem.paragraph, :user_id => notable.requester_id) }

		before(:each) { notable.requester.make_current }

		it_should_behave_like :ActivitiesSpecs, @supported_actions

	end

	describe 'itam service impacts' do
		it 'should be persisted when device42_setter is invoked' do
			@account.enable_itam_powered_from_device42!
			change_window = create_change_window({ workspace_id: Workspace.current.display_id })
			change = create_change({ change_window_id: change_window.id })
			attrs = {
				type: Itam::Cmdb::Request::ITEM_TYPE[:business_services],
				businessapp_ids: '1, 2, 3, 4',
				added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser],
				delete_stale_impacts: false
			}
			change.update!(device42_cmdb_requests_attributes: attrs)
			expect(change.impacted_itam_services.count).to be(4)
		end
	end

end
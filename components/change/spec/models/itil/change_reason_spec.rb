require_relative '../../spec_helper'

describe Itil::ChangeReason do
	include Itil::ChangeHelper

	describe "accessible attributes" do

		subject { Itil::ChangeReason }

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
				:initial => 'itil.activities.change_reason.new_reason.long',
				:destroyed => 'itil.activities.change_reason.deleted.long'
			}
		}

		let(:notable) { create_change } 
			
		subject { notable.build_change_reason(:description_html => Faker::Lorem.paragraph, :user_id => notable.requester_id) }

		before(:each) { notable.requester.make_current }

		it_should_behave_like :ActivitiesSpecs, @supported_actions

	end

end
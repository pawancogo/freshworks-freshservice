require_relative '../../spec_helper'

describe Itil::ProblemSymptom do
	include Itil::ProblemHelper
	include PushToCentralHelper

	describe "accessible attributes" do

		subject { Itil::ProblemSymptom }

		@attr_protected = %W(account_id problem_id attachments)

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
				:initial => 'itil.activities.problem_symptom.new_symptom.long',
				:destroyed => 'itil.activities.problem_symptom.deleted.long'
			}
		}

		let(:notable) { create_problem } 
			
		subject { notable.build_problem_symptom(:description_html => Faker::Lorem.paragraph, :user_id => notable.requester_id) }

		before(:each) { notable.requester.make_current }

		it_should_behave_like :ActivitiesSpecs, @supported_actions

	end

	describe 'Problem Symptom' do
		context 'create/update problem symptom' do
			it 'should have same uuid for search and central' do
				problem = create_problem
				generate_problem_symptoms(problem)
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					problem.problem_symptom.description = 'Updated description here'
					problem.save
					problem_update_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
					problem_update_central_payload = central_v2_payload('problem_update')[:payload]
					expect(problem_update_central_payload[:uuid]).to eq(problem_update_search_uuid)
				end
			end
		end
	end
end
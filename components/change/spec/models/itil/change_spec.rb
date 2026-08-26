require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Itil::Change do

  before { @agent.make_current }

	include TicketHelper
	include Itil::ChangeHelper
	include Itil::AdminHelper
	include Itil::ItilModuleHelper
	include Itil::StatusHelper
	include Itil::ProblemHelper
	include Itil::ReleaseHelper
	include StateFlowHelper
	include Itil::ApprovalHelperMethods
	include Itil::ApprovalHelper
	include ApiChangeManagementHelper
	include Itil::ModulesAssociationHelper
  include EmailConfigsHelper
	include WorkloadHelper
  include Change::ChangesTestHelper
	include Itil::ApprovalsMicroserviceHelper
	include Cmdb::CmdbTestHelper
	include WorkspaceTestHelper
	include Cmdb::ProductHelper

	#61 examples as of now

	before_all do
    	ActsAsTenant.current_tenant = @account
		@requester = add_new_user(@account)
			set_state_flow_status
	end

	def set_state_flow_status(status: :inactive)
		@account.stateflows.each do |stateflow|
			stateflow.status = StateMachine::StateFlow::STATES[status]
			stateflow.save!
		end
	end

	describe "accessible attributes" do

		subject { Itil::Change }

		@attr_protected = %W(attachments account_id display_id)

		@attr_accessible = %W(requester_id owner_id group_id release_id priority impact status risk change_type approval_status deleted subject cc_email planned_start_date planned_end_date import_id category sub_category item_category)

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	describe "validation" do

		describe "requester_id" do

			it "should not save when requester_id is not present" do
				begin
					# stubbing the method below as it expects a requester to always be present.
					# TODO - remove this case if not necessary
					allow_any_instance_of(described_class).to receive(:set_department_params).and_return(true)
					change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change))
					change.save.should be false
					expect(change.errors['requester_id']).to include('should be a valid email address')
				end
			end

			it 'should save when requester_id is valid' do
				change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: @requester.id))
				change.save.should be true
				Itil::Change.find_by(id: change.id).should_not be_nil
			end

		end

		describe '#description_text' do
			it 'can normalize space characters' do
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change, requester_id: @requester.id)
				)
				change.build_change_body(
					description: '<div style="font-family: -apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif; font-size: 14px;"><p dir="ltr">Test Change&nbsp;&nbsp;</p></div>'
				)
				expect(change.save).to be true
				normalized = change.description_text.tr("\u00A0", ' ')
				expect(normalized).to eq("Test Change  ")
			end

			it 'updates change description and update change.updated_at if description changed' do
				change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: @requester.id, updated_at: 2.days.ago, created_at: 2.days.ago))
				change.save.should be true

				updated_description = "<div>Updated description</div>"
				expect do
					change.build_change_body(description: updated_description)
					change.save_itil_module
					change.reload
				end.to change { change.updated_at }
			end

			it "does NOT update change.updated_at if description is unchanged" do
				change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: @requester.id))
				change.save.should be true

				# Set description
				test_description = "<div>Original description</div>"
				change.build_change_body(description: test_description)
				change.save_itil_module
				change.reload

				# Re-assign same description — no real change
				expect do
					change.change_body.description = test_description
					change.save_itil_module
					change.reload
				end.not_to change { change.updated_at }
				expect(change.change_body.description).to eq(test_description)
			end
		end

		describe "date" do

			let(:create_change_with_planned_dates) {
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change,
						requester_id: @requester.id,
						subject: Faker::Lorem.sentence,
						planned_start_date: @planned_start_date,
						planned_end_date: @planned_end_date))
				change.save
				change
			}

			it "should not save object when planned start date is greater than planned end date" do 
				@planned_end_date = DateTime.now
				@planned_start_date = @planned_end_date + 1.days
				create_change_with_planned_dates.errors["planned_end_date"].should be_eql [I18n.t("itil.release.fields.proper_end_date")]
			end

			it "should save the object when planned dates are valid" do 
				@planned_start_date = DateTime.now
				@planned_end_date = @planned_start_date + 1.days
				Itil::Change.find_by(id: create_change_with_planned_dates.id).should_not be_nil
			end
		end
        
        describe "#view_previlege_key" do

			it "should contains the key for view previlege" do 
				change = create_change
				change.save.should be true
				chng=change.view_privilege_key
				chng.should be_eql :view_changes
			end
		end

		describe "#edit_previlege_key" do

			it "should contains the required problem value in esv2 json" do 
				change = create_change
				change.save.should be true
				chng=change.edit_privilege_key
				chng.should be_eql :edit_changes
			end
		end

		describe "active" do

			it "should be active" do
                change = create_change
                change.active?.should be true
		    end
		end

        describe "#to_esv2_json" do

			it "should contains the required change value in indexed json" do 
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change,
						requester_id: @requester.id,
						change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.first))
				change.save.should be true
				chng={}
				chng=change.to_esv2_json
				chng.should include change[:subject]
				chng.should include change[:display_id].to_s
			end
		end

		describe '#to_search_count_es_json' do
			it 'should contain required change value in indexed json' do
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change,
						requester_id: @requester.id,
						change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.first))
				change.save.should be true
				chng = change.to_search_count_es_json
				chng.should include change[:display_id].to_s
			end

			it 'should contain required change value in indexed json with change search reindex enabled' do
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change,
						requester_id: @requester.id,
						change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.first))
				change.save.should be true
				chng = change.to_search_count_es_json
				chng.should include change[:subject]
				chng.should include change[:display_id].to_s
			end
		end

		describe "#to_liquid" do

			it 'should contains the required change value in liquid json' do
				change = @account.itil_changes.new(
					FactoryBot.attributes_for(:itil_change,
						requester_id: @requester.id,
						change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.first))
				change.save.should be true
				chng = change.to_liquid
				expect(chng.subject).to eq(change.subject)
				expect(chng.id).to eq(change.human_display_id)
			end

		end

		describe "inclusions validations" do 

			describe "priority" do 

				it "should not save the object when invalid priority is given" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							priority: Itil::Change::PRIORITY_TOKEN_BY_KEY.keys.max + 1))
					change.save.should be false
					expect(change.errors['priority']).to include('should be a valid priority')
				end

				it "should save the object when priority is valid" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							priority: Itil::Change::PRIORITY_TOKEN_BY_KEY.keys.first))
					change.save.should be true
					Itil::Change.find_by(id: change.id).should_not be_nil
				end

			end
            
            describe "display id" do

            	it "should be valid for human display id" do
            		change = create_change
            		change.reload
                    change.human_display_id.eql? "CHN-#{change.display_id}"
                end

                it "should be valid for encode display id" do 
                	change = create_change
            		change.reload
                    change.encode_display_id.eql? "[CHN-#{change.display_id}]"
                end
             end

			describe "change_type" do 

				it "should not save the object when invalid change_type is given" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.max + 1))
					change.save.should be false
					expect(change.errors['change_type']).to include('should be a valid change type')
				end

				it "should save the object when change_type is valid" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							change_type: Itil::Change::TYPE_NAMES_BY_KEY.keys.first))
					change.save.should be true
					Itil::Change.find_by(id: change.id).should_not be_nil
				end

			end

			describe "impact" do 

				it "should not save the object when invalid impact is given" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							impact: Itil::Change::IMPACT_NAMES_BY_KEY.keys.max + 1))
					change.save.should be false
					expect(change.errors['impact']).to include('should be a valid impact')
				end

				it "should save the object when impact is valid" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							impact: Itil::Change::IMPACT_NAMES_BY_KEY.keys.first))
					change.save.should be true
					Itil::Change.find_by(id: change.id).should_not be_nil
				end

			end

			describe "risk" do 

				it "should not save the object when invalid risk is given" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							risk: Itil::Change::RISK_TOKEN_BY_KEY.keys.max + 1))
					change.save.should be false
					expect(change.errors['risk']).to include('should be a valid risk')
				end

				it "should save the object when risk is valid" do 
					change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
							requester_id: @requester.id,
							risk: Itil::Change::RISK_TOKEN_BY_KEY.keys.first))
					change.save.should be true
					Itil::Change.find_by(id: change.id).should_not be_nil
				end

			end

		end

		describe "#populate_requester" do

			subject { @account.itil_changes.new(FactoryBot.attributes_for(:itil_change)) }

			it_should_behave_like :PopulateRequester

		end

		describe "#set_default_values" do

			describe "subject,priority,impact,change_type,risk" do

				before_all do
					@change = @account.itil_changes.new(
						FactoryBot.attributes_for(:itil_change,
						:requester_id => @requester.id))
					@change.subject = @change.priority = @change.impact = @change.change_type = @change.risk = nil
					@change.save.should be true
				end

				it "should set subject to empty when subject is nil" do
					@change.subject.should be_eql ""
				end

				it "should set priority to low when priority is nil" do 
					@change.priority.should be_eql Itil::Change::PRIORITY_KEYS_BY_TOKEN[:low]
				end

				it "should set impact to low when impact is nil" do 
					@change.impact.should be_eql Itil::Change::IMPACT_KEYS_BY_TOKEN[:low]
				end

				it "should set change_type to minor when change_type is nil" do 
					@change.change_type.should be_eql Itil::Change::TYPE_KEYS_BY_TOKEN[:minor]
				end

				it "should set risk to low when risk is nil" do 
					@change.risk.should be_eql Itil::Change::RISK_KEYS_BY_TOKEN[:low]
				end

			end

		end
	end

	describe "link and unlink release" do

        it "should link a release to a change" do
        	change = @account.itil_changes.new(
				FactoryBot.attributes_for(:itil_change,
					:requester_id => @requester.id))
          change.build_change_body(description: Faker::Lorem.paragraph)
        	change.save.should be true
        	release = create_release
        	change.link_release(release.id).should be true
        	change.reload.release_id.should be_eql release.id
        end

        it "should unlink a release from a change" do
        	change = @account.itil_changes.new(
				FactoryBot.attributes_for(:itil_change,
					:requester_id => @requester.id,
					:release_id => (release = create_release).id))
					change.build_change_body(description: Faker::Lorem.paragraph)
            change.save.should be true
            change.release_id.should be_eql release.id
            change.unlink_release
            change.reload.release_id.should be_nil
        end 

    end

  	describe "#check approval_level and inverse association between approvable and approvals" do
  		let(:approvable) { create_change() }
    	let(:first_level_approvals) do
    		 create_approval(
	    			approvable: approvable,
	    			status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
	    			level_id: triggerable_approval_level(approvable))
	    end
	    let(:secound_level_approvals) do
	    		 create_approval(
	    			approvable: approvable,
	    			status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
	    			level_id: triggerable_approval_level(approvable))
	    end

	    it "should not return memoized value when new instance of approvable calls approval_level" do
	    	first_level_approvals
		    	approvable.remove_instance_variable(:@approval_level)
			level = approvable.approval_level
			approvable.update('approval_status' => 1)
			secound_level_approvals
			expect(level).to_not eql(approvable.approvals.first.approvable.approval_level)
	    end

	 # to check if the inverse association between approvable and approval is disabled.
		it "should check if new instance is created inverse association is disabled" do
			first_level_approvals
			expect(approvable.object_id).to_not eql(approvable.approvals.first.approvable.object_id)
	    end

		# to check if inverse association allows you to access associated records from both sides of the association without requiring additional database queries.
		it "should check if the instance is same if inverse association is enabled" do
			module ApprovableApprovalAssociation
  				def self.included(base)
  			 		base.class_eval do
    						has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy
    					end
    				end
   end
  			Itil::Change.send :include, ApprovableApprovalAssociation
  			first_level_approvals
			expect(approvable.object_id).to eq(approvable.approvals.first.approvable.object_id)
		end
  	end

    describe "#cancel_approvals" do

    	let(:approvable) { create_change }

    	let(:approvals) {
    		(0..1).inject([]) { |result| 
	    		result << create_approval(
	    			:approvable => approvable, 
	    			:status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])  
	    	}
    	}

    	before(:each) { approvals }

    	it("should cancel requested approvals when status is closed") { approvable.status = Itil::Change::CLOSED }

	    it("should cancel requested approvals when change is deleted") { approvable.deleted = true }

	    after :each do
				approvable.remove_instance_variable(:@approval_level)
	    	approvable.save.should be true
				approvals.each { |approval| approval.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]  }
	    end

    end

    describe "#set_change_state" do

    	it "should set change_state assigned_at to current_time when there is a owner" do
        change = create_change(owner_id: @agent.id)
				change.change_state.assigned_at.should_not be_nil
    		change.change_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_state planning_at to current_time when the status is planning" do
				change = create_change(status: Itil::Change::PLANNING)
    		change.change_state.planning_at.should_not be_nil
    		change.change_state.planning_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_state approval_at to current_time when the status is awaiting_approval" do
				change = create_change(status: Itil::Change::APPROVAL)
    		change.change_state.approval_at.should_not be_nil
    		change.change_state.approval_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_state pending_release_at to current_time when the status is pending_release" do
				change = create_change(status: Itil::Change::PENDING_RELEASE)
    		change.change_state.pending_release_at.should_not be_nil
    		change.change_state.pending_release_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_state pending_review_at to current_time when the status is pending_review" do 
				change = create_change(status: Itil::Change::PENDING_REVIEW)
    		change.change_state.pending_review_at.should_not be_nil
    		change.change_state.pending_review_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_state closed_at to current_time when the status is closed" do 
				change = create_change(status: Itil::Change::CLOSED)
    		change.change_state.closed_at.should_not be_nil
    		change.change_state.closed_at.should be_an_instance_of ActiveSupport::TimeWithZone
    		change.change_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end
	end

	describe "#update_change_state" do

		let(:change) { create_change(:status => @status, :owner_id => @owner) } 

		describe "update the owner" do 

			it "should update assigned_at when owner is assigned" do 
				change
				change.change_state.assigned_at.should be_nil
				change.owner_id = @agent.id
				change.save.should be true
				change.change_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change.change_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

		end

		describe "update the status" do

			let(:set_state) do 
				@status = Itil::Change::CLOSED
				update_change_state(
					:change => change,
					:planning_at => Time.zone.now,
					:pending_release_at => Time.zone.now,
					:approval_at => Time.zone.now,
					:pending_review_at => Time.zone.now)
			end

			it "#reopened_now?" do 
				set_state
				change.status = Itil::Change::OPEN
				change.save.should be true
				(change_state = change.change_state).closed_at.should be_nil
				change_state.pending_review_at.should be_nil
				change_state.pending_release_at.should be_nil
				change_state.approval_at.should be_nil
				change_state.planning_at.should be_nil
				change_state.resolution_time_by_bhrs.should be_nil
			end

			it "#back_to_planning?" do 
				set_state
				change.status = Itil::Change::PLANNING
				change.save.should be true
				(change_state = change.change_state).planning_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.pending_review_at.should be_nil
				change_state.pending_release_at.should be_nil
				change_state.approval_at.should be_nil
				change_state.closed_at.should be_nil
				change_state.resolution_time_by_bhrs.should be_nil
			end

			it "#back_to_approval?" do 
				set_state
				change.status = Itil::Change::APPROVAL
				change.save.should be true
				(change_state = change.change_state).closed_at.should be_nil
				change_state.planning_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.approval_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.closed_at.should be_nil
				change_state.pending_review_at.should be_nil
				change_state.pending_release_at.should be_nil
				change_state.resolution_time_by_bhrs.should be_nil
			end

			it "#back_to_pending_release?" do
				set_state
				change.status = Itil::Change::PENDING_RELEASE
				change.save.should be true
				(change_state = change.change_state).planning_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.approval_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.pending_release_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.closed_at.should be_nil
				change_state.pending_review_at.should be_nil
				change_state.resolution_time_by_bhrs.should be_nil
			end

			it "#back_to_pending_review?" do 
				set_state
				change.status = Itil::Change::PENDING_REVIEW
				change.save.should be true
				(change_state = change.change_state).planning_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.approval_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.pending_release_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.pending_review_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.closed_at.should be_nil
				change_state.resolution_time_by_bhrs.should be_nil
			end

			it "closed?" do 
				@status =  Itil::Change::OPEN
				change_state = change.change_state
				change.status = Itil::Change::CLOSED
				change.save.should be true
				change_state.closed_at.should be_an_instance_of ActiveSupport::TimeWithZone
				change_state.resolution_time_by_bhrs.should be_an_instance_of Integer
			end

			it 'should turn off the timer if change is closed' do
				change_item = change
				time_sheet = create_time_sheet({workable_id: change_item.id, workable_type: send("change").class.name})
				time_sheet.timer_running = true
				time_sheet.save
				change_item.status = Itil::Change::CLOSED
				change_item.save.should be true
				time_sheet.reload.timer_running.should be false
			end

		end

	end

	describe '#detach_incidents' do

		let(:change) { create_change }

		it 'should detach change incidents' do
			tickets = (0..1).each_with_object([]) do |_, arr|
				ticket = create_ticket
				arr << ticket
				map_itil_records(ticket, change.id, :change, :link)
			end
			change.deleted = true
			change.save.should be true
			tickets.each { |ticket| ticket.reload.changes_attribute_for_getter.should be_empty }
		end 

		it 'should detach change_cause incidents' do
			tickets = (0..1).each_with_object([]) do |_, arr|
				ticket = create_ticket
				arr << ticket
				map_itil_records(ticket, change.id, :change_cause, :link)
			end
			change.deleted = true
			change.save.should be true
			tickets.each { |ticket| ticket.reload.change_causes_attribute_for_getter.should be_empty }
		end

	end

	describe '#detach_problems' do

		let(:change) { create_change }

		it 'should detach problems' do
			problems = (0..1).each_with_object([]) do |_, arr|
				problem = create_problem
				arr << problem
				map_itil_records(change, problem.id, :problem, :link)
			end
			change.deleted = true
			change.save.should be true
			allow_any_instance_of(Account).to receive(:ember_problem?).and_return(true)
			problems.each { |problem| problem.reload.changes_attribute_for_getter.should be_blank }
		end

	end

	describe 'call old change association methods' do
		let(:change) { create_change }

		it 'incidents, incidents_caused, problems' do
			change.incidents
			change.incidents_caused
			change.problems
		end
	end

	describe "Check Mandatory fields" do
		before do
			Account.current.reload
    end

        before_all do
            @account.change_fields.custom_fields.destroy_all
            ActsAsTenant.current_tenant = @account
						set_state_flow_status(status: :active)
            state_flow = @account.stateflows.find_by(name: 'Minor Change')
            @state_transition = state_flow.state_transitions.first
				end

        def clear_cache_for_change_fields
					Account.current.remove_instance_variable(:@cached_change_fields) if Account.current.instance_variable_defined?(:@cached_change_fields)
				end

        it "Not Filling - dropdown field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_dropdown".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
            expect(change.errors.messages.keys&.first).to match(custom_field.label)
        end

        it "Filling - dropdown field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_dropdown".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=","Dropdown Value".freeze)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - text field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_text".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
        end

        it "Filling - text field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_text".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=","Sample Text".freeze)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - paragraph field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_paragraph".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
        end

        it "Filling - paragraph field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_paragraph".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=","This is sample line".freeze)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - Date Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_date".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
        end

        it "Filling - Date Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_date".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=",DateTime.now.to_s)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - CheckBox Field" do
        	custom_field = create_custom_field("change".freeze,{ field_type: "custom_checkbox".freeze})
        	@state_transition.entry_criteria = [{
        		:fields => {
	        		custom_field.id => {
	        			name: custom_field.name,
	        			value: "",
	        			operator: "selected",
	        			type: :boolean,
	        			custom_field: true
	        		}
	        	}
        	}]
        	expect(@state_transition.save).to eql(true)
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
        end

        it "Filling - CheckBox Field" do
        	custom_field = create_custom_field("change".freeze,{ field_type: "custom_checkbox".freeze})
        	@state_transition.entry_criteria = [{
        		:fields => {
	        		custom_field.id => {
	        			name: custom_field.name,
	        			value: "",
	        			operator: "selected",
	        			type: :boolean,
	        			custom_field: true
	        		}
	        	}
        	}]
        	expect(@state_transition.save).to eql(true)
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=",true)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - Number Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_number".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
				end

        it "Filling - Number Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_number".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=",123456)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - Decimel Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_decimal".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
          	expect(change.errors.messages.keys&.first).to match(custom_field.label)
				end

        it "Filling - Decimel Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "custom_decimal".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=",123456.34342)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Not Filling - Nested Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "nested_field".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            expect(change.update({status: @state_transition.to_state})).to be(false)
						expect(change.errors.messages.keys&.first).to match(custom_field.label)
				end

        it "Filling - Nested Field" do
        	custom_field = create_and_add_custom_field_as_mandatory({
        		:field_type => "nested_field".freeze,
        		:state_transition => @state_transition
        	})
					clear_cache_for_change_fields
            change = create_change
            change.reload
            change.send("#{custom_field.name}=","test text".freeze)
            expect(change.update({status: @state_transition.to_state})).to be(true)
        end

        it "Create Change - update state_traversal with initial status" do
        	change = create_change
        	expect(change.state_traversal).to eql([change.status])
        end

        it "Update state traversal - No status change - No Update on state traversal" do
        	change = create_change
        	change.update_attribute(:priority,Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        	expect(change.state_traversal).to eql([change.status])
        end

        it "Update state traversal - On status change and state_flow_id  present - Update state_traversal" do
        	change = create_change
        	initial_status = change.status
        	next_status = change.possible_states.last
        	change.update_attribute(:status, next_status)
        	expect(change.state_traversal).to eql([initial_status,next_status])
        end

        it "Update state traversal - On status change and state_flow_id absence - Dont Update state_traversal" do
        	change = create_change
        	change.update_attribute(:state_flow_id,nil)
        	initial_status = change.status
        	change.update({priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high],status: Itil::ChangeConstants::PLANNING})
        	expect(change.state_traversal).to eql([initial_status])
        end

        it "Check translated error on status update" do
          custom_field = create_custom_field("change".freeze,{field_type: "custom_number"})
          change_fields = @account.change_fields
          department_field = change_fields.detect { |field| field.name == "department" }
          agent_field = change_fields.detect { |field| field.name == "agent" }  
          @state_transition.entry_criteria = [
              {
                name: "itil_tasks::status",
                value: 3,
                operator: "is"
              },
              {
                fields: {
                    custom_field.id => {
                        name: custom_field.name,
                        value: "",
                        operator: "is_not",
                        custom_field: true
                    },
                    department_field.id => {
                        name: department_field.name,
                        value: "",
                        operator: "is_not"
                    },
                    agent_field.id => {
                      name: 'owner_id',
                      value: "",
                      operator: "is_not"
                    }
                }
              }
          ]
          expect(@state_transition.save!).to eql(true)
					clear_cache_for_change_fields
          change = create_change
          change.department_id = nil
          change.owner_id = nil
          change.status = @state_transition.to_state
          status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
		  task = create_task ({
		  	owner_id: @agent.id, 
		  	taskable_type: "Itil::Change", 
		  	taskable_id: change.id,
		    status: status, 
		    taskable_display_id: change.display_id
		  })
		  expect(change.save).to eql(false)
		  expect(change.errors.full_messages.include?(I18n.t('change_lifecycle.validation_error_message', field_label: I18n.t('change_fields.fields.agent')) + " ")).to eql(true)
		  expect(change.errors.full_messages.include?(I18n.t('change_lifecycle.validation_error_message', field_label: I18n.t('change_fields.fields.department')) + " ")).to eql(true)
      expect(change.errors.full_messages.include?(I18n.t('change_lifecycle.validation_error_message', field_label: custom_field.label.humanize) + " ")).to eql(true)
		  check_task_error = change.errors.full_messages.detect { |error| (error =~ /#{I18n.t('js_translations.change_lifecycle.complete_pending_tasks')}/).present?}
		  expect(check_task_error.nil?).to eql(false)
        end
	end

  describe "Resource Calendar" do
    before do
      @account.reload
      enable_workload_management
    end

    before(:each) do
			disable_workload_management
      allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
    end

    let(:planned_change) do
      change = @account.itil_changes.new(
        FactoryBot.attributes_for(:itil_change,
          requester_id: @requester.id,
          owner_id: @requester.id,
          subject: Faker::Lorem.sentence,
          planned_start_date: Time.zone.now,
          planned_end_date: 7.business_days.from_now,
          planned_effort: 100))
      change.sync_wlm = true
      change.save
      change
    end

    let(:planned_change_async_wlm) do
      change = @account.itil_changes.new(
        FactoryBot.attributes_for(:itil_change,
          requester_id: @requester.id,
          owner_id: @requester.id,
          subject: Faker::Lorem.sentence,
          planned_start_date: Time.zone.now,
          planned_end_date: 7.business_days.from_now,
          planned_effort: 100))
      change.save
      change
    end

    let(:module_class) { 'Itil::Change' }

    let(:taskable_change) { send("create_change") }

    let(:planned_task) { create_task(taskable_id: taskable_change.id, taskable_type: module_class, user_id: @requester.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true, skip_validation: true) }

    it "should create resource calendar data when change is created with planning data" do
      change = planned_change
      expect(change.workload_data.present?).to be(true)
    end

    it "should delete resource calendar data when change destroyed" do
      change = planned_change
      expect(change.workload_data.present?).to be(true)
      change.destroy
      expect(ResourceCalendar.where(entity_type: "Itil::Change", entity_id: change.id).present?).to be(false)
    end

    it "should delete resource calendar data of associated tasks when change is soft deleted" do
      task = planned_task
      change = task.taskable
      expect(task.workload_data.present?).to be(true)
      Sidekiq::Testing.fake! do
        change.update(deleted: true)
        expect(Sidekiq::Queues.jobs_by_worker["Workload::DestroyItilTasksWorkloadWorker"].first["args"].first["entity_id"]).to eql(change.id)
      end
    end

    it "should delete resource calendar data of associated tasks when change is destroyed" do
      task = planned_task
      change = task.taskable
      expect(task.workload_data.present?).to be(true)
      change.destroy
      expect(ResourceCalendar.where(entity_type: "Itil::ItTask", entity_id: task.id).present?).to be(false)
    end

    it "should restore resource calendar data of associated tasks when change is restored" do
      task = planned_task
      change = task.taskable
      change.update(deleted: true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change.update(deleted: false)
        expect(Sidekiq::Queues.jobs_by_worker["Workload::RestoreItilTasksWorkloadWorker"].first["args"].first["entity_id"]).to eql(change.id)
      end
    end

    it "should enqueue resource calendar worker when change created with sync_wlm is not true" do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = planned_change_async_wlm
        expect(Sidekiq::Queues.jobs_by_worker["Workload::ConstructResourceCalendar"].first["args"].first["entity_id"]).to eql(change.id)
      end
    end
  end

  describe '#priority_name' do
		let(:priority_field) do
      Itil::ChangeField.new(name: 'priority', label: '&amp; Priority',
                            description: 'Change priority', field_type: :default_priority,
                            field_options: { 'meta' => { 'label_changed' => true },
                                             'choices' => [{'value' => '&amp; Low',
                                                            'enabled' => true, 'option_id' => 1}] })
    end
    let(:new_change) { Itil::Change.new(priority: 1) }
    before { RequestStore.clear! }

    it 'return escaped name' do
			allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
      expect(new_change.priority_name).to eq('&amp; Low')
    end

		it 'return unescaped name' do
			allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
			expect(new_change.priority_name(true)).to eq('& Low')
		end
  end

	it 'should get workspace specific state flow query' do
		result = matching_ws_lifecycle_query(2, 1)
		expect(result).to eq("select * from state_flows where account_id = #{Account.current.id} AND status = 3 AND JSON_EXTRACT(`condition_data`, '$[0].name') = 'change_type' AND JSON_EXTRACT(`condition_data`, '$[0].value') = 1 AND workspace_id = 2 order by id limit 1" )
		change = create_change
    change.reload
		state_flow = Account.current.stateflows.first
		state_flow.workspace_id = 2
		state_flow.save
		result = change.safe_send(:handle_ws_lifecycle, 2, {})
		expect(result.key?(:state_flow_id)).to be(true)
		state_flow.workspace_id = nil
		state_flow.save
	end

	describe '#status_name' do
		let(:status_field) do
			Itil::ChangeField.new(name: 'status', label: '&amp; Status',
														description: 'Change Status', field_type: :default_status,
														field_options: { 'meta' => { 'label_changed' => true } })
    end

    let(:status_choice) { Itil::Status.new(name: '&amp; Low', deleted: 0, status_id: 14) }

		let(:new_change) { Itil::Change.new(status: 1) }
		before { RequestStore.clear! }

		it 'return escaped name' do
			allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([status_field])
			allow_any_instance_of(Itil::Change).to receive(:itil_module_status).and_return(status_choice)
			expect(new_change.status_name).to eq('&amp; Low')
		end

		it 'return unescaped name' do
			allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([status_field])
			allow_any_instance_of(Itil::Change).to receive(:itil_module_status).and_return(status_choice)
			expect(new_change.status_name(false, true)).to eq('& Low')
		end
  end

  describe '#set_approval_status' do
		let(:approvable) { create_change() }

    	context 'if approval is created through workflow' do
			before_all { Thread.current[:is_workflow_triggered_approval] = true }

			it 'should update approval status if existing status is different and call update_es_on_update' do
				allow_any_instance_of(Itil::Change).to receive(:update_es_on_update)
				new_approval = approvable.approvals.build(user_id: User.first.id, member_id: User.last.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				approvable.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], new_approval)
				expect(approvable.approval_status).to be(0)
			end

			it 'should not call update_es_on_update if approval_status is not present in model_changes' do
				allow_any_instance_of(Itil::Change).to receive(:update)
				expect(approvable).not_to receive(:update_es_on_update)
				new_approval = approvable.approvals.build(user_id: User.first.id, member_id: User.last.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				approvable.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], new_approval)
			end

			it 'should update approval status and call update_es_on_update twice if new approval is created' do
				allow_any_instance_of(Itil::Change).to receive(:update_es_on_update).twice
				create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 1)
				approvable.reload
				expect(approvable.approval_status).to eq(0)
			end
    	end

    	context 'if approval is not created through workflow' do
    	end
  end

	describe 'sla policy attributes' do

		let(:change) { create_change }

		it 'should be able to add due_by to change' do
			change.due_by = Time.zone.now
			expect(change.save).to be(true)
			expect(change.due_by).to be_an_instance_of ActiveSupport::TimeWithZone
		end

		it 'should be able to add is_escalated to change' do
			change.is_escalated = true
			expect(change.save).to be(true)
			expect(change.is_escalated).to be(true)
		end

		it 'should be able to add resolution_time_updated_at to change state' do
			change.change_state.resolution_time_updated_at = Time.zone.now
			expect(change.save).to be(true)
			expect(change.change_state.resolution_time_updated_at).to be_an_instance_of ActiveSupport::TimeWithZone
		end

		[:sla_policy_id, :business_calendar_id].each do |attribute|
			it "should read and write the attribute #{attribute} from change" do
				value = Faker::Number.number(digits: 2).to_i
				change.send("#{attribute}=", value)
				expect(change.send(attribute)).to eq(value)
			end
		end

		it 'should read and write the attribute escalation_level' do
			value = rand(1..4)
			change.escalation_level = value
			expect(change.escalation_level).to eq(value)
		end

		it 'should read and write the attribute manual_dueby' do
			change.manual_dueby = true
			expect(change.manual_dueby).to eq(true)
		end
	end

	describe 'change_states' do
		let(:change) { create_change }
		it 'should update resolution_time_updated_at when change_state is updated' do
			change.change_state.resolution_time_updated_at = Time.zone.now
			expect(change.save).to be(true)
			expect(change.change_state.resolution_time_updated_at).to be_an_instance_of ActiveSupport::TimeWithZone
		end

		it 'should update sla_timer_stopped_at' do
			change.change_state.sla_timer_stopped_at = Time.zone.now
			expect(change.save).to be(true)
			expect(change.change_state.sla_timer_stopped_at).to be_an_instance_of ActiveSupport::TimeWithZone
		end
	end

	describe '#collect_model_changes' do
    before do
      @change = create_change
			allow(@change).to receive(:central_v2_operation).and_return(:update)
		end
		it 'should not throw error if change_body is not present' do
			@change.change_body&.destroy
			expect { @change.send :collect_model_changes }.to_not raise_error
    end

		it 'should not throw error if change_body previous_changes is not present' do
			expect { @change.send :collect_model_changes }.to_not raise_error
		end

		it 'should not throw error if change_body previous_changes description is present' do
      @change.change_body.update(description: 'test')
			expect { @change.send :collect_model_changes }.to_not raise_error
		end
	end

	context 'sla_for_entity' do

		it { should belong_to(:sla_policy).class_name('Helpdesk::SlaPolicy') }
		it { should belong_to(:business_calendar) }

		it 'should have class method handle_sla_operations' do
			expect(Itil::Change).to respond_to(:handle_sla_operations)
		end

		it 'should have class attribute sla_service_class' do
			expect(Itil::Change.sla_service_class).to eq(Change::ServiceObjects::SlaService)
		end

		it 'should have instance method sla_service and it should return object of sla_service_class' do
			change = create_change
			expect(change.sla_service).to be_an_instance_of(Change::ServiceObjects::SlaService)
		end

		it 'should call set_sla_policy if compute_sla_policy? returns true' do
			change = create_change
			allow(change).to receive(:compute_sla_policy?).and_return(true)
			expect(change).to receive(:set_sla_policy).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should not call set_sla_policy if compute_sla_policy? returns false' do
			change = create_change
			allow(change).to receive(:compute_sla_policy?).and_return(false)
			expect(change).not_to receive(:set_sla_policy)
			change.status = rand(1..6)
			change.save
		end

		it 'should call update_due_by if update_due_by? returns true' do
			change = create_change
			allow(change).to receive(:update_due_by?).and_return(true)
			expect(change).to receive(:update_due_by).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should not call update_due_by if update_due_by? returns false' do
			change = create_change
			allow(change).to receive(:update_due_by?).and_return(false)
			expect(change).not_to receive(:update_due_by)
			change.status = rand(1..6)
			change.save
		end

		it 'should call update_resolution_time_by_bhrs if update_resolution_time? returns true' do
			change = create_change
			allow(change).to receive(:update_resolution_time?).and_return(true)
			expect(change).to receive(:update_resolution_time_by_bhrs).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should call set_default_sla_policy of sla_service_class if customer_slas feature is not included' do
			change = create_change
			allow(change).to receive(:compute_sla_policy?).and_return(true)
			allow_any_instance_of(Account).to receive(:features_included?).and_call_original
			allow_any_instance_of(Account).to receive(:features_included?).with(:customer_slas).and_return(false)
			expect(change.sla_service).to receive(:set_default_sla_policy).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should call set_default_sla_policy if no new_policy is matched' do
			change = create_change
			allow(change).to receive(:compute_sla_policy?).and_return(true)
			allow(change.sla_service).to receive(:fetch_sla_policies).and_return([])
			expect(change.sla_service).to receive(:set_default_sla_policy).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should call set_sla_policy if new_policy is matched' do
			change = create_change

			class DummyObject
				def initialize(val)
					@return_val = val
				end

				def matches?(_)
					@return_val
				end
			end

			sla_policies = [DummyObject.new(false), DummyObject.new(true)]
			allow(change).to receive(:compute_sla_policy?).and_return(true)
			allow(change.sla_service).to receive(:fetch_sla_policies).and_return(sla_policies)
			expect(change.sla_service).to receive(:set_sla_policy).with(sla_policies.last).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		it 'should call calendar_service execute and call sla_service update_due_by if update_by_by? is true' do
			change = create_change
			allow(change).to receive(:update_due_by?).and_return(true)
			calendar_service = Change::Services::BusinessCalendarService.new(change, change.group)
			allow(change.sla_service).to receive(:calendar_service).and_return(calendar_service)
			allow(calendar_service).to receive(:set_matching_time_zone).and_return(true)
			expect(calendar_service).to receive(:execute).at_least(:once).and_call_original
			expect(change.sla_service).to receive(:update_due_by).and_return(true)
			change.status = rand(1..6)
			change.save
		end

		[:update_due_by?, :compute_sla_policy?, :update_resolution_time_by_bhrs, :update_resolution_time?].each do |method|
			it "should delegate #{method} to sla_service" do
				change = create_change
				allow(change.sla_service).to receive(method).and_return(true)
				expect(change.send(method)).to be(true)
			end
		end

	end

	context 'sla_policy_methods' do

		it 'should update sla_values of change with update_sla_values method' do
			change = create_change
			expect(change).to receive(:push_association_to_central).and_return(true)
			change.update_sla_values(:is_escalated, true, 2)
			change.reload
			expect(change.is_escalated).to be(true)
			expect(change.escalation_level).to eq(2)
		end

		it 'should not build_change_state in set_change_state if change_state is already present' do
			change = create_change
			change_state = change.build_change_state
			expect(change).not_to receive(:build_change_state)
			change.send(:set_change_state)
			expect(change.change_state).to eq(change_state)
		end

		it 'should build_change_state in set_change_state if change_state is not present' do
			change = create_change
			change.change_state&.delete
			change.reload
			expect(change).to receive(:build_change_state).and_call_original
			change.send(:set_change_state)
			expect(change.change_state).to be_an_instance_of(Itil::ChangeState)
		end

		it 'should set sla_timer_stopped_at value with current time if sla_timer_off? and change_sla_policy_enabled? is true' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
			change = create_change
			change.change_state.sla_timer_stopped_at = nil
			change.change_state.save(validate: false)
			change.reload
			change.change_state.reload
			allow(change.sla_service).to receive(:sla_timer_off?).and_return(true)
			curr_time = Time.zone.now
			change.send(:set_change_state)
			expect(change.change_state.sla_timer_stopped_at).to be_an_instance_of(ActiveSupport::TimeWithZone)
			expect(change.change_state.sla_timer_stopped_at.to_fs(:db) >= curr_time.to_fs(:db)).to be_truthy
		end

		it 'should set resolution_time_by_bhrs to nil if change_sla_policy_enabled? is true and status is not closed' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
			change = create_change
			change.resolution_time_by_bhrs = rand(1..10)
			change.change_state.update_columns(resolution_time_by_bhrs: rand(1..10))
			change.send(:update_change_state)
			expect(change.resolution_time_by_bhrs).to be_nil
		end

		it 'update_change_state should not set resolution_time_by_bhrs to nil if change_sla_policy_enabled? is true and status is closed or not' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
			change = create_change
			change.resolution_time_by_bhrs = rand(1..10)
			change.change_state.update_columns(resolution_time_by_bhrs: rand(1..10))
			change.send(:update_change_state)
			expect(change.resolution_time_by_bhrs).not_to be_nil
		end

		it 'should set sla_timer_stopped_at to current time if sla_timer_off?' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
			change = create_change
			curr_time = Time.zone.now
			change.change_state.sla_timer_stopped_at = nil
			change.change_state.save(validate: false)
			allow(change.sla_service).to receive(:sla_timer_off?).and_return(true)
			change.send(:update_change_state)
			expect(change.change_state.sla_timer_stopped_at).to be_an_instance_of(ActiveSupport::TimeWithZone)
			expect(change.change_state.sla_timer_stopped_at.to_fs(:db) >= curr_time.to_fs(:db)).to be_truthy
		end

		it 'should set sla_timer_stopped_at to nil if sla_timer_off? is false' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
			change = create_change
			change.change_state.sla_timer_stopped_at = Time.zone.now
			change.change_state.save(validate: false)
			allow(change.sla_service).to receive(:sla_timer_off?).and_return(false)
			change.send(:update_change_state)
			expect(change.change_state.sla_timer_stopped_at).to be_nil
		end

		it 'should not send due_by activity to central if ignore_due_by_activity? is true' do
			change = create_change
			allow(change).to receive(:ignore_due_by_activity?).and_return(true)
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_nil
		end

		it 'should send due_by activity to central if ignore_due_by_activity? is false' do
			change = create_change
			change.due_by = nil
			change.save(validate: false)
			change.reload
			allow(change).to receive(:ignore_due_by_activity?).and_return(false)
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should not send due_by activity to central if sla_timer_off? is true' do
			change = create_change
			allow(change.sla_service).to receive(:sla_timer_off?).and_return(true)
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_nil
		end

		it 'should send due_by activity to central if sla_timer_off? is false' do
			change = create_change
			change.due_by = nil
			change.save(validate: false)
			change.reload
			allow(change.sla_service).to receive(:sla_timer_off?).and_return(false)
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should send due_by activity to central if due_by changes is changed in minutes not only seconds' do
			change = create_change
			change.due_by = Time.zone.now - 2.minutes
			change.save(validate: false)
			change.reload
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should not send due_by activity to central if due_by changes is changed in seconds' do
			change = create_change
			# Use a fixed time in the middle of a minute so +2.seconds stays in the same minute.
			# Using Time.zone.now can cross the minute boundary (e.g. 22:30:58 + 2s = 22:31:00), making ignore_due_by_activity? false and the spec flaky.
			base_time = Time.zone.parse('2026-03-13 22:30:30')
			change.due_by = base_time
			change.save(validate: false)
			change.reload
			change.due_by = change.due_by + 2.seconds
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_nil
		end

		it 'should send due_by activity to central if old_due_by is not present' do
			change = create_change
			change.due_by = nil
			change.save(validate: false)
			change.reload
			change.due_by = Time.zone.now
			change.collect_model_changes_v2
			expect(change.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it '#ignore_due_by_activity? should return false if due_by is not changed' do
			change = create_change
			change.due_by = Time.zone.now
			change.save(validate: false)
			change.reload
			expect(change.ignore_due_by_activity?).to be(false)
		end
  end

  describe '#for non lookup fields update' do

		before_all do
			Account.current.change_fields.custom_fields.destroy_all
			@primary_ws = Workspace.primary_workspace.make_current
			@lookup_field = create_change_lookup_field
			@location_lookup_field = create_change_lookup_field({ data_source: 0 })
			@ms_lookup_field = create_change_multi_lookup_field
			@ms_location_lookup_field = create_change_multi_lookup_field({ data_source: 0 })
			@text_field = create_custom_field('change', { field_type: 'custom_text' })
			@para_field = create_custom_field('change', { field_type: 'custom_paragraph' })
			@date_field = create_custom_field('change', { field_type: 'custom_date' })
			@number_field = create_custom_field('change', { field_type: 'custom_number' })
			@checkbox_field = create_custom_field('change', field_type: 'custom_checkbox')
			@field_with_space = create_custom_field('change', { field_type: 'custom_number', field_label: 'Custom Number Field with space' })
			@dropdown_field = create_custom_field_dropdown('change', 'custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon', 'none'])
			@ms_drop_field = create_change_multiselect_dropdown_field
			@ms_drop_field_choices = @ms_drop_field.picklist_values
			@primary_ws.clear_change_fields_from_cache
			Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::ChangeField", workspace_id: @primary_ws.display_id)
			@locations = Account.current.cmdb_locations.where(name: %w[India Canada])
			@test_lookup_change = create_change
			@lookup_agent1 = add_test_agent
			@lookup_agent2 = add_test_agent
		end

  end

	context '#friendly_reply_email' do
		it 'should return friendly email config if change has email config' do
			config = create_email_config
			change = create_change
			change.email_config = config
			change.save
			expect(change.friendly_reply_email).to eq(config.friendly_email)
		end

		it 'should return account default friendly email config if change has no email config' do
			change = create_change
			expect(change.friendly_reply_email).to eq(@account.default_friendly_email)
		end

  end

  context 'set_approval_status_updated_at' do
		let(:approvable) { create_change }

    it 'should set the approval_status_updated_at column during approval creation' do
      create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 1)
      approvable.reload
      expect(approvable.approval_status).to eq(0)
      expect(approvable.change_state.approval_status_updated_at).should_not be_nil
    end

    it 'should set the approval_status_updated_at column during approval update' do
      approval = create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 1)
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
      approval.save
      approvable.reload
      expect(approvable.approval_status).to eq(1)
      expect(approvable.change_state.approval_status_updated_at).should_not be_nil
    end
	end

	context '#Verify model changes for change custom fields update' do

		before_all do
			Account.current.change_fields.custom_fields.destroy_all
			@primary_ws = Workspace.primary_workspace.make_current
			@lookup_field = create_change_lookup_field
			@location_lookup_field = create_change_lookup_field({ data_source: 0 })
			@ms_lookup_field = create_change_multi_lookup_field
			@ms_location_lookup_field = create_change_multi_lookup_field({ data_source: 0 })
			@text_field = create_custom_field('change', { field_type: 'custom_text' })
			@para_field = create_custom_field('change', { field_type: 'custom_paragraph' })
			@date_field = create_custom_field('change', { field_type: 'custom_date' })
			@number_field = create_custom_field('change', { field_type: 'custom_number' })
			@checkbox_field = create_custom_field('change', field_type: 'custom_checkbox')
			@dropdown_field = create_custom_field_dropdown('change', 'custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon', 'none'])
			@ms_drop_field = create_change_multiselect_dropdown_field
			@ms_drop_field_choices = @ms_drop_field.picklist_values
			@primary_ws.clear_change_fields_from_cache
			Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::ChangeField", workspace_id: @primary_ws.display_id)
			@locations = Account.current.cmdb_locations.where(name: %w[India Canada])
			@test_lookup_change = create_change
			@lookup_agent1 = add_test_agent
			@lookup_agent2 = add_test_agent
		end

		it 'when location lookup and multi lookup fields are updated' do
			lookup_field_value_hash = @locations.map { |field| { id: field.id, name: field.name } }
			custom_field_hash = {
			"#{@location_lookup_field.name}" => @locations.first.id,
			"#{@ms_location_lookup_field.name}" => @locations.ids
			}
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
			@test_lookup_change.update(custom_field_attributes: custom_field_hash)
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
			@test_lookup_change.collect_model_changes_v2
			model_changes = @test_lookup_change.instance_variable_get(:@central_changes)
			change_central_payload = @test_lookup_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @location_lookup_field.label }
			multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_location_lookup_field.label }
			expect(lookup_field_changes).to eql(change_lookup_field_model_changes(@location_lookup_field, 1, [Enrichment::Constant::NONE, @locations.first.name], nil, Enrichment::Constant::NONE, lookup_field_value_hash.first))
			expect(multi_lookup_field_changes).to eql(change_lookup_field_model_changes(@ms_location_lookup_field, 1, [[], @locations.pluck(:name)], [], Enrichment::Constant::DONT_CARE_VALUE, lookup_field_value_hash))
		ensure
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
		end

		it 'when non location lookup and multi lookup fields are updated' do
			lookup_field_value_hash = [ {id: @lookup_agent1.id, value: @lookup_agent1.name}, {id: @lookup_agent2.id, value: @lookup_agent2.name} ]
			custom_field_hash = {
			"#{@lookup_field.name}" => @lookup_agent1.id,
			"#{@ms_lookup_field.name}" => [@lookup_agent1.id, @lookup_agent2.id]
			}
			@test_lookup_change.update(custom_field_attributes: custom_field_hash)
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
			@test_lookup_change.collect_model_changes_v2
			model_changes = @test_lookup_change.instance_variable_get(:@central_changes)
			change_central_payload = @test_lookup_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @lookup_field.label }
			multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_lookup_field.label }
			expect(lookup_field_changes).to eql(change_lookup_field_model_changes(@lookup_field, 5, [Enrichment::Constant::NONE, @lookup_agent1.name], nil, Enrichment::Constant::NONE, lookup_field_value_hash.first))
			expect(multi_lookup_field_changes).to eql(change_lookup_field_model_changes(@ms_lookup_field, 5, [[], lookup_field_value_hash.pluck(:value)], [], Enrichment::Constant::DONT_CARE_VALUE, lookup_field_value_hash))
		ensure
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
		end

		it 'when lookup and multi lookup fields are nullified' do
			lookup_field_value_hash = [ {id: @lookup_agent1.id, value: @lookup_agent1.name}, {id: @lookup_agent2.id, value: @lookup_agent2.name} ]
			custom_field_hash = {
			"#{@lookup_field.name}" => nil,
			"#{@ms_lookup_field.name}" => []
			}
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
			@test_lookup_change.update(custom_field_attributes: custom_field_hash)
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
			@test_lookup_change.collect_model_changes_v2
			model_changes = @test_lookup_change.instance_variable_get(:@central_changes)
			change_central_payload = @test_lookup_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @lookup_field.label }
			multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_lookup_field.label }
			expect(lookup_field_changes).to eq(change_lookup_field_model_changes(@lookup_field, 5, [@lookup_agent1.name, Enrichment::Constant::NONE], nil, lookup_field_value_hash.first, Enrichment::Constant::NONE, true))
			expect(multi_lookup_field_changes).to eq(change_lookup_field_model_changes(@ms_lookup_field, 5, [[@lookup_agent1.name, @lookup_agent2.name], []], [@lookup_agent1.id, @lookup_agent2.id] , Enrichment::Constant::DONT_CARE_VALUE, [], true))
		ensure
			@test_lookup_change.instance_variable_set(:@data_source_values, nil)
		end

		it 'when dropdown field is updated to none choice from UI' do
			multiselect_old_choices = @ms_drop_field_choices.pluck(:display_id)
			multiselect_new_choices = [@ms_drop_field_choices.last.display_id]
			test_change = create_change({custom_field: { "#{@dropdown_field.name}" => 'Armaggedon', "#{@ms_drop_field.name}" => multiselect_old_choices}})
			custom_field_hash = {
			"#{@dropdown_field.name}" => 'none',
			"#{@ms_drop_field.name}" => multiselect_new_choices,
			}
			test_change.update(custom_field_attributes: custom_field_hash)
			test_change.collect_model_changes_v2
			model_changes = test_change.instance_variable_get(:@central_changes)
			change_central_payload = test_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
			expect(dropdown_field_changes).to eql(change_custom_field_model_changes(@dropdown_field, ['Armaggedon', Enrichment::Constant::NONE]))
			ms_dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
			expect(ms_dropdown_field_changes).to eql(change_custom_field_model_changes(@ms_drop_field, [@ms_drop_field_choices.pluck(:value), ['none']], multiselect_old_choices - multiselect_new_choices))
		end

		it 'when category field is updated' do
			@test_lookup_change.update({category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'})
			@test_lookup_change.collect_model_changes_v2
			model_changes = @test_lookup_change.instance_variable_get(:@central_changes)
			model_changes = @test_lookup_change.parse_model_changes(model_changes.deep_symbolize_keys)
			expect(model_changes[:category]).to eql([Enrichment::Constant::DONT_CARE_VALUE, 'Hardware'])
			expect(model_changes[:sub_category]).to eql([Enrichment::Constant::DONT_CARE_VALUE, 'Computer'])
			expect(model_changes[:item_category]).to eql([Enrichment::Constant::DONT_CARE_VALUE, 'Mac'])
			@test_lookup_change.instance_variable_set(:@model_changes_data, nil)
			@test_lookup_change.update({category: nil, sub_category: nil, item_category: nil})
			model_changes = @test_lookup_change.instance_variable_get(:@central_changes)
			expect(model_changes[:category]).to eql(['Hardware', nil])
			expect(model_changes[:sub_category]).to eql(['Computer', nil])
			expect(model_changes[:item_category]).to eql(['Mac', nil])
		end

		it 'when non lookup fields are nullified' do
			test_time = Time.zone.now.iso8601
			ms_choices = @ms_drop_field_choices.pluck(:display_id)
			custom_field_hash = {
			"#{@date_field.name}" => test_time,
			"#{@number_field.name}" => 123456,
			"#{@checkbox_field.name}" => true,
			"#{@dropdown_field.name}" => 'Armaggedon',
			"#{@ms_drop_field.name}" => ms_choices,
			"#{@text_field.name}" => 'text',
			"#{@para_field.name}" => 'para'
			}
			test_change = create_change({custom_field: custom_field_hash})
			custom_field_hash = {
			"#{@date_field.name}" => nil,
			"#{@number_field.name}" => nil,
			"#{@checkbox_field.name}" => nil,
			"#{@dropdown_field.name}" => nil,
			"#{@ms_drop_field.name}" => [],
			"#{@text_field.name}" => nil,
			"#{@para_field.name}" => nil
			}
			test_change.update(custom_field_attributes: custom_field_hash)
			test_change.collect_model_changes_v2
			model_changes = test_change.instance_variable_get(:@central_changes)
			change_central_payload = test_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			number_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @number_field.label }
			checkbox_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @checkbox_field.label }
			dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
			text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
			para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @para_field.label }
			ms_drop_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
			expect(number_field_changes).to eql(change_custom_field_model_changes(@number_field, [123456, Enrichment::Constant::NONE], nil, true))
			expect(checkbox_field_changes).to eql(change_custom_field_model_changes(@checkbox_field, [true, Enrichment::Constant::NONE], nil, true))
			expect(text_field_changes).to eql(change_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD], nil, true))
			expect(para_field_changes).to eql(change_custom_field_model_changes(@para_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD], nil, true))
			expect(dropdown_field_changes).to eql(change_custom_field_model_changes(@dropdown_field, ['Armaggedon', Enrichment::Constant::NONE], nil, true))
			expect(ms_drop_field_changes).to eql(change_custom_field_model_changes(@ms_drop_field, [@ms_drop_field_choices.pluck(:value), []], ms_choices, true))
		end

		it 'when non lookup fields are updated' do
			multiselect_old_choices = @ms_drop_field_choices.pluck(:display_id)
			multiselect_new_choices = [@ms_drop_field_choices.first.display_id]
			test_time = Time.zone.now + 1.month
			custom_field_hash = {
			"#{@date_field.name}" => Time.zone.now,
			"#{@checkbox_field.name}" => false,
			"#{@number_field.name}" => 123456,
			"#{@dropdown_field.name}" => 'Armaggedon',
			"#{@ms_drop_field.name}" => multiselect_old_choices,
			"#{@text_field.name}" => 'text',
			"#{@para_field.name}" => 'para'
			}
			test_change = create_change({custom_field: custom_field_hash})
			custom_field_hash = {
			"#{@date_field.name}" => test_time,
			"#{@number_field.name}" => 12345678910,
			"#{@checkbox_field.name}" => true,
			"#{@dropdown_field.name}" => 'Pursuit of Happiness',
			"#{@ms_drop_field.name}" => multiselect_new_choices,
			"#{@text_field.name}" => 'text-updated',
			"#{@para_field.name}" => 'para-updated'
			}
			test_change.instance_variable_set(:@model_changes_data, nil)
			test_change.update(custom_field_attributes: custom_field_hash)
			test_change.collect_model_changes_v2
			model_changes = test_change.instance_variable_get(:@central_changes)
			change_central_payload = test_change.parse_model_changes(model_changes.deep_symbolize_keys)
			custom_field_model_changes = change_central_payload[:custom_fields]
			number_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @number_field.label }
			checkbox_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @checkbox_field.label }
			dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
			text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
			para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @para_field.label }
			ms_drop_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
			expect(number_field_changes).to eql(change_custom_field_model_changes(@number_field, [123456, 12345678910]))
			expect(checkbox_field_changes).to eql(change_custom_field_model_changes(@checkbox_field, [Enrichment::Constant::NONE, true]))
			expect(dropdown_field_changes).to eql(change_custom_field_model_changes(@dropdown_field, ['Armaggedon', 'Pursuit of Happiness']))
			expect(text_field_changes).to eql(change_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
			expect(para_field_changes).to eql(change_custom_field_model_changes(@para_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
			expect(ms_drop_field_changes).to eql(change_custom_field_model_changes(@ms_drop_field, [@ms_drop_field_choices.pluck(:value), ['First Choice']], multiselect_old_choices - multiselect_new_choices))
		end
  	end

	context '#approval_status_updated_by_workflow?' do
		it 'should return false if workflow thread is nil' do
			change = create_change
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = nil
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_falsey
		end

		it 'should return false if workflow thread is false' do
			change = create_change
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = false
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_falsey
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = nil
		end

		it 'should return false if Account.current is nil' do
			change = create_change
			allow(Account).to receive(:current).and_return(nil)
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_falsey
		end

		it 'should return false if there is no change in approval status' do
			change = create_change
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = true
			allow(change).to receive(:saved_change_to_approval_status?).and_return(false)
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_falsey
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = nil
		end

		it 'should return false if approval status is changed to requested' do
			change = create_change
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = true
			allow(change).to receive(:saved_change_to_approval_status?).and_return(true)
			allow(change).to receive(:saved_changes).and_return({ approval_status: [3, 0] })
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_falsey
			Thread.current[:"va_action_#{change.id}_#{@account&.id}"] = nil
		end

		it 'should return true if approval status updated by workflow to any status other than requested' do
			change = create_change
			Thread.current[:workspace_evaluate_on] = change
			allow(change).to receive(:saved_changes).and_return({ approval_status: [0, 3] })
			allow(change).to receive(:saved_change_to_approval_status?).and_return(true)
			result = change.safe_send(:approval_status_updated_by_workflow?)
			expect(result).to be_truthy
			Thread.current[:workspace_evaluate_on] = nil
		end
	end

	context '#cancel_requested_approvals' do
		context 'when system changes are present' do
			it 'should cancel approvals if approval status is changed and capture system changes' do
				change = create_change
				approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
				change.safe_send(:cancel_approvals)
				approval.reload
				expect(approval.approval_status).to be(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
				expect(change.instance_variable_get(:@system_cancelled_approvals)).to eq([{ member_name: ['*', approval.member.name], member_id: ['*', approval.member_id] }])
			end
		end

		it 'should do nothing if there are no requested approvals' do
			change = create_change
			approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 0)
			change.instance_variable_set(:@central_changes, { system_changes: [{ changes: { approval_status: [0, 1] } }] })
			change.safe_send(:cancel_approvals)
			approval.reload
			expect(change.instance_variable_get(:@central_changes)).to eq({ system_changes: [{ changes: { approval_status: [0, 1] } }] })
		end

		context 'when approval service flag is enabled' do
			it 'should cancel approvals if approval status is changed and capture system changes' do
				approvals_list = []
				allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
				change = create_change
				approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: change.id, approvable_type: change.class.name, member_id: User.first.id })
				approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: change.id, approvable_type: change.class.name, member_id: User.first.id })
				mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
				allow_any_instance_of(Approvals::V1::Private::Client).to receive(:workflow_approvable_status_update).and_return(mocked_response_hash)
				expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
				expect_any_instance_of(::Approval::Handlers::Workflow::ApprovableStatusUpdate).to receive(:call).and_call_original
				Thread.current[:workspace_evaluate_on] = true
				change.approval_status = 1
				change.save!
			end

			it 'when there are no approvals to cancel' do
				approvals_list = []
				allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
				change = create_change
				mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
				allow_any_instance_of(Approvals::V1::Private::Client).to receive(:workflow_approvable_status_update).and_return(mocked_response_hash)
				expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
				expect_any_instance_of(::Approval::Handlers::Workflow::ApprovableStatusUpdate).to receive(:call).and_call_original
				Thread.current[:workspace_evaluate_on] = true
				change.approval_status = 1
				change.save!
			end

			it 'should do nothing if service call fails' do
				allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
				allow_any_instance_of(Approvals::V1::Private::Client).to receive(:call).and_return(double('Response', success?: false, response: 'We are sorry. Something went wrong'))
				change = create_change
				expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
				expect_any_instance_of(::Approval::Handlers::Workflow::ApprovableStatusUpdate).to receive(:call).and_call_original
				Thread.current[:workspace_evaluate_on] = true
				change.approval_status = 1
				change.save!
			end
		end

		it 'should do nothing if the approvals were not cancelled' do
			change = create_change
			approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
			allow_any_instance_of(Itil::Approval).to receive(:cancel!).and_return(true)
			change.instance_variable_set(:@central_changes, { system_changes: [{ changes: { approval_status: [0, 1] } }] })
			change.safe_send(:cancel_approvals)
			approval.reload
			expect(approval.approval_status).to be(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
			expect(change.instance_variable_get(:@central_changes)).to eq({ system_changes: [{ changes: { approval_status: [0, 1] } }] })
		end
	end

	describe '#collect_properties_v2' do
		context 'when system changes are present' do
			context 'when system_cancelled_approvals are present' do
				it 'should add system_cancelled_approvals to system changes if approval status is present in system changes' do
					change = create_change
					approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
					allow_any_instance_of(Itil::Change).to receive(:status_approval).and_return(approval)
					Thread.current[:workspace_evaluate_on] = change
					system_changes = { system_changes: [
						{
							'id': 19893,
							'name': 'Test Audit logs',
							'workspace_id': 2,
							'properties': {
								'current_event_name': 'Risk is changed from any to any '
							},
							'changes': {
								'approval_status': {
									'id': '1',
									'name': 'Approved'
								}
							}
						}
					] }.with_indifferent_access
					Sidekiq::Worker.clear_all
					change.approval_status = 1
					change.instance_variable_set(:@central_changes, system_changes.deep_dup)
					system_changes[:system_changes][0][:changes][:system_cancelled_approvals] = [{ member_name: ['*', approval.member.name], member_id: ['*', approval.member_id] }]
					Sidekiq::Testing.fake! do
						change.save
						sidekiq_job = Sidekiq::Queues.jobs_by_worker['FreshPipe'].detect { |job| job.dig('args', 0, 'params', 'class_name').eql?('Itil::Change') }
						expect(sidekiq_job.dig('args', 0, 'params', 'central_changes', 'system_changes')).to eql(system_changes[:system_changes])
					end
					Thread.current[:workspace_evaluate_on] = nil
				end
			end

			context 'when approval status is not changed by workflow' do
				it 'should return the original payload' do
					change = create_change
					approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
					allow_any_instance_of(Itil::Change).to receive(:status_approval).and_return(approval)
					Thread.current[:workspace_evaluate_on] = change
					system_changes = { system_changes: [
						{
							'id': 19893,
							'name': 'Test Audit logs',
							'workspace_id': 2,
							'properties': {
								'current_event_name': 'Risk is changed from any to any '
							},
							'changes': {
								'priority': {
									'id': '1',
									'name': 'Low'
								}
							}
						}
					] }.with_indifferent_access
					Sidekiq::Worker.clear_all
					change.approval_status = 1
					change.instance_variable_set(:@central_changes, system_changes.deep_dup)
					Sidekiq::Testing.fake! do
						change.save
						sidekiq_job = Sidekiq::Queues.jobs_by_worker['FreshPipe'].detect { |job| job.dig('args', 0, 'params', 'class_name').eql?('Itil::Change') }
						expect(sidekiq_job.dig('args', 0, 'params', 'central_changes', 'system_changes')).to eql(system_changes[:system_changes])
					end
					Thread.current[:workspace_evaluate_on] = nil
				end
			end
		end
	end

	describe 'Change Config Item association spec' do
		it 'should retrieve associated config items with excluded archived workspaces' do
			change = create_change
			asset_one = create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id)
			asset_one.cmdb_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
			deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
			asset_two = create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id, workspace_id: deleted_workspace.display_id)
			asset_two.cmdb_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
			expect(change.config_items_from_non_archived_ws.size).to eq(1)
			expect(change.config_items_from_non_archived_ws.first.id).to eq(asset_one.id)
		end

		it 'should retrieve associated config service items with excluded archived workspaces' do
			change = create_change
			asset_one = create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
			asset_one.cmdb_impacted_service_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
			deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
			asset_two = create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id, workspace_id: deleted_workspace.display_id)
			asset_two.cmdb_impacted_service_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
			expect(change.config_service_items_from_non_archived_ws.size).to eq(1)
			expect(change.config_service_items_from_non_archived_ws.first.id).to eq(asset_one.id)
		end
	end

	context 'when send_to_esv2_and_central is called on Change' do
	  it 'sends common Uuid to both search and central' do
	    change = create_change
	    Sidekiq::Testing.fake! do
	  	Sidekiq::Worker.clear_all
	  	change.send_to_esv2_and_central
	  	search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
	  	central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
	  	expect(central_uuid).to eq(search_uuid)
	    end
	  end
	end

	describe '#nullify_and_sync_analytics_fields' do
	  it 'calls search and central with same uuid' do
	    change = create_change
	    Sidekiq::Testing.fake! do
	  	Sidekiq::Worker.clear_all
	  	change.nullify_and_sync_analytics_fields({ field: 'some_field', value: nil })
	  	  search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
	  	  central_uuid = FreshPipe.jobs.first['args'][0]['params']['payload']['uuid'].split('-').first
	  	  expect(central_uuid).to eq(search_uuid)
	  	end
	  end
	end

	describe 'TaskChangeIntegrationMethods - update_google_calendar' do
		let(:change_with_owner) { create_change(owner_id: @agent.id) }
		let(:mock_google_app) { double('GoogleCalendarApp') }
		let(:mock_resource) { double('IntegratedResource') }
		let(:mock_installed_app) { double('InstalledApp', name: 'google_calendar', id: 1) }

		before do
			allow(Account.current).to receive(:installed_apps_from_cache).and_return({
				'google_calendar' => mock_installed_app,
				'office365' => mock_installed_app
			})

			allow(Integrations::IntegratedResource).to receive(:find_by).and_return(nil)

			allow_any_instance_of(Itil::Change).to receive(:create_calendar_event)

			change_with_owner.instance_variable_set(:@app, mock_google_app)
			allow(mock_google_app).to receive(:resource).and_return(mock_resource)
			allow(mock_google_app).to receive(:delete)
			allow(mock_google_app).to receive(:update)
			allow(mock_google_app).to receive(:create)
		end

		context 'when task is completed' do
			it 'deletes the calendar event' do
				change_with_owner.status = Itil::ChangeConstants::CLOSED
				allow(mock_google_app).to receive(:resource).and_return(mock_resource)
				expect(change_with_owner).to receive(:delete_app_event)

				change_with_owner.send(:update_google_calendar)
			end
		end

		context 'when task is not completed and has owner' do
			before do
				change_with_owner.status = Itil::ChangeConstants::OPEN
			end

			context 'when resource exists' do
				it 'updates the calendar event' do
					allow(mock_google_app).to receive(:resource).and_return(mock_resource)
					expect(mock_google_app).to receive(:update)

					change_with_owner.send(:update_google_calendar)
				end
			end

			context 'when resource does not exist and task is not completed' do
				it 'creates a new calendar event' do
					allow(mock_google_app).to receive(:resource).and_return(nil)
					expect(mock_google_app).to receive(:create)

					change_with_owner.send(:update_google_calendar)
				end
			end
		end

		context 'when no owner_id present' do
			it 'does not update or create calendar event' do
				change_without_owner = create_change(owner_id: nil)
				change_without_owner.instance_variable_set(:@app, mock_google_app)
				change_without_owner.status = Itil::ChangeConstants::OPEN

				expect(mock_google_app).not_to receive(:update)
				expect(mock_google_app).not_to receive(:create)

				change_without_owner.send(:update_google_calendar)
			end
		end
  end
	context 'ITAM config items association fields' do
	  before_all do
	  	Account.first.make_current
		Account.current.enable_itam_powered_from_device42!
		User.first.make_current
	  end

	  before(:each) do
	  	 config_items_response = {
          devices: [{name: Faker::Lorem.sentence, device_id: rand(1..10), agent_id: rand(1..10), group_id: rand(1..10), type_id: rand(1..3), physicalsubtype_id: rand(1..10) }, {name: Faker::Lorem.sentence, device_id: rand(20..30), agent_id: rand(1..10), group_id: rand(1..10), type_id: rand(1..3), virtualsubtype_id: rand(1..10) }],
          businessapps: [{name: Faker::Lorem.sentence, businessapp_id: rand(1..10), agent_id: rand(1..10), group_id: rand(1..10), application_type_id: rand(1..10) }],
          assets: [{name: Faker::Lorem.sentence, asset_id: rand(1..10)}],
        }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: config_items_response.to_json))
		@change = create_change
		@physicalsubtype_device = config_items_response[:devices][0]
		@virtualsubtype_device = config_items_response[:devices][1]
		@business_service = config_items_response[:businessapps][0]
		@change.cmdb_requests.create(item_id: @physicalsubtype_device[:device_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices])
		@change.cmdb_requests.create(item_id: @virtualsubtype_device[:device_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices])
		@change.cmdb_requests.create(item_id: @business_service[:businessapp_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services])
	  end

	  after(:all) do
	  	Account.current.clear_itam_powered_from_device42!
	  end
	  it 'should populate config item association fields' do
		change_association_fields = @change.change_association_fields
		expect(change_association_fields[:associated_itam_ci_managed_by_groups]).to eq([@physicalsubtype_device[:group_id], @virtualsubtype_device[:group_id]])
		expect(change_association_fields[:associated_itam_ci_managed_bys]).to eq([@physicalsubtype_device[:agent_id], @virtualsubtype_device[:agent_id]])
		expect(change_association_fields[:associated_itam_device_types]).to eq([@physicalsubtype_device[:type_id], @virtualsubtype_device[:type_id]])
		expect(change_association_fields[:associated_itam_device_physicalsubtypes]).to eq([@physicalsubtype_device[:physicalsubtype_id]])
		expect(change_association_fields[:associated_itam_device_virtualsubtypes]).to eq([@virtualsubtype_device[:virtualsubtype_id]])
		expect(change_association_fields[:associated_itam_devices]).to eq([@physicalsubtype_device[:device_id], @virtualsubtype_device[:device_id]])
		expect(change_association_fields[:impacted_itam_services_managed_by_groups]).to eq([@business_service[:group_id]])
		expect(change_association_fields[:impacted_itam_services_managed_bys]).to eq([@business_service[:agent_id]])
		expect(change_association_fields[:impacted_itam_business_services_types]).to eq([@business_service[:application_type_id]])
		expect(change_association_fields[:impacted_itam_business_services]).to eq([@business_service[:businessapp_id]])
	  end

	  it 'should not populate native asset association fields' do
		Cmdb::Request.create(item_id: rand(1..5), item_type: 1, requestable_id: @change.id, requestable_type: 'Itil::Change')
		change_association_fields = @change.change_association_fields
		expect(change_association_fields[:associated_assets]).to eq([])
		expect(change_association_fields[:associated_assets_types]).to eq([])
		expect(change_association_fields[:associated_itam_devices]).to eq([@physicalsubtype_device[:device_id], @virtualsubtype_device[:device_id]])
		expect(change_association_fields[:impacted_itam_business_services]).to eq([@business_service[:businessapp_id]])
	  end
	end
end

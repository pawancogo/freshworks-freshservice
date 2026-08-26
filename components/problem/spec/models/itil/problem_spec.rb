require "spec_helper"
require 'sidekiq/testing'
require Sla::Engine.root.join('spec/support/sla_policy_helper.rb')

describe Itil::Problem do
	include ActiveSupport::Testing::TimeHelpers
	include TicketHelper
	include Itil::ProblemHelper
	include Itil::ChangeHelper
	include Itil::StatusHelper
	include Itil::ItilModuleHelper
	include Itil::ModulesAssociationHelper
	include SlaPolicyHelper
	include BusinessCalendarsHelper
	include WorkloadHelper

    before_all do
      @requester = add_new_user(@account)
			Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
    end

    def create_new_problem_with_due_date(due_by_date = Date.tomorrow, due_by_time = 1.day.from_now)
			@account.problems.new(
				FactoryBot.attributes_for(:itil_problem,
																	 requester_id: @requester.id,
																	 due_by_date: due_by_date,
																	 due_by_time: due_by_time)
			)
		end

	describe "accessible attributes" do

		subject { Itil::Problem }

		before do
			@account.reload
		end

		@attr_protected = %W(attachments account_id display_id)

		@attr_accessible = %W(requester_id owner_id group_id change_id priority impact status deleted subject known_error import_id category sub_category item_category)

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	describe "validations" do

		describe "#populate_requester" do
			before do
				@account.reload
      end

			subject { @account.problems.new(FactoryBot.attributes_for(:itil_problem)) }

			it_should_behave_like :PopulateRequester

		end

		describe "#set_default_values" do

    		describe "status" do
					before do
						@account.reload
          end

				it("set status to open when undefined status is set") { @status_id = SecureRandom.random_number(1000000) }

				it("set status to open when status is deleted") { @status_id = create_custom_status(:type => "Itil::ProblemField", :deleted => 1).id }

				after :each do
					problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id, status: @status_id))
					problem.save.should be true
					problem.status.should be Itil::Problem::OPEN
				end

			end
            describe "#to_esv2_json" do
							before do
								@account.reload
							end
				it "should contains the required problem value in esv2 json" do
					problem = create_new_problem_with_due_date
					problem.save.should be true
          parsed_problem = JSON.parse(problem.to_esv2_json)
          expect(parsed_problem['subject']).to eq(problem.subject)
          expect(parsed_problem['display_id']).to eq(problem.display_id)
				end

			end

			describe "#view_previlege_key" do
				before do
					@account.reload
				end
				it "should contains the key for view previlege" do
					problem = create_new_problem_with_due_date
					problem.save.should be true
					prblm=problem.view_privilege_key
					prblm.should be_eql :view_problems

				end
			end

			describe "#edit_previlege_key" do
				before do
					@account.reload
				end
				it "should contains the required problem value in esv2 json" do
					problem = create_new_problem_with_due_date
					problem.save.should be true
					prblm=problem.edit_privilege_key
					prblm.should be_eql :edit_problems

				end
			end
			describe "#to_liquid" do
				before do
					@account.reload
				end
				it "should contains the required problem value in liquid" do
					problem = create_new_problem_with_due_date
					problem.save.should be true
					prblm={}
					prblm=problem.to_liquid
					expect(prblm.subject).to eq(problem.subject)
					expect(prblm.id).to eq(problem.human_display_id)
				end

			end
			describe "subject,priority,impact" do
				before do
					@account.reload
				end
				before_all do
					@problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
					@problem.subject = @problem.priority = @problem.impact = nil
					@problem.save.should be true
				end

				it "should set subject to empty when subject is nil" do
					@problem.subject.should be_eql ""
				end

				it "should set priority to low when priority is nil" do
					@problem.priority.should be_eql Itil::Problem::PRIORITY_KEYS_BY_TOKEN[:low]
				end

				it "should set impact to low when impact is nil" do
					@problem.impact.should be_eql Itil::Problem::IMPACT_KEYS_BY_TOKEN[:low]
				end

			end

		end

		describe "due_by validations" do

			include FormatDates

			describe "#set_due_by" do

				it "should set due_by when due_by_time and due_by_date issued" do
					due_by_date = Time.zone.tomorrow
					due_by_time = Time.zone.now + 1.day
					problem = create_new_problem_with_due_date(due_by_date, due_by_time)
					problem.manual_dueby = true
					problem.save.should be true
					problem.due_by.to_s.should =~ /#{parse_date(due_by_date, due_by_time)}/
				end

				it "should set due_by two days from now, when due_by_date and due_by_time is not given" do
					problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
					problem.manual_dueby = true
					problem.save.should be true
					problem.due_by.to_fs(:db).split(' ').first.should be_eql 2.days.from_now.to_fs(:db).split(' ').first
				end

			end

			describe "#validate_due_by" do

			end

		end

		describe "requester_id" do

			it "should not save when requester_id is not present" do
				begin
					# stubbing the method below as it expects a requester to always be present.
					# TODO - remove this case if not necessary
					allow_any_instance_of(described_class).to receive(:set_department_params).and_return(true)
					problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem))
					problem.save.should be false
					expect(problem.errors['requester_id']).to include('should be a valid email address')
				end
			end

			it "should save when requester_id is valid" do
				problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
				problem.save.should be true
				Itil::Problem.find_by(id: problem.id).should_not be_nil
			end

		end

		describe "inclusions validations" do

			describe "priority" do

				it "should not save the object when invalid priority is given" do
					problem = @account.problems.new(
						FactoryBot.attributes_for(:itil_problem,
							:requester_id => @requester.id,
							:priority => Itil::Problem::PRIORITY_TOKEN_BY_KEY.keys.max + 1))
					problem.save.should be false
					expect(problem.errors['priority']).to include('should be a valid priority')
				end

				it "should save the object when priority is valid" do
					problem = @account.problems.new(
						FactoryBot.attributes_for(:itil_problem,
							:requester_id => @requester.id,
							:priority => Itil::Problem::PRIORITY_TOKEN_BY_KEY.keys.first))
					problem.save.should be true
					Itil::Problem.find_by(id: problem.id).should_not be_nil
				end

			end

			describe "impact" do

				it "should not save the object when invalid impact is given" do
					problem = @account.problems.new(
						FactoryBot.attributes_for(:itil_problem,
							:requester_id => @requester.id,
							:impact => Itil::Problem::IMPACT_NAMES_BY_KEY.keys.max + 1))
					problem.save.should be false
					expect(problem.errors['impact']).to include('should be a valid impact')
				end

				it "should save the object when impact is valid" do
					problem = @account.problems.new(
						FactoryBot.attributes_for(:itil_problem,
							:requester_id => @requester.id,
							:impact => Itil::Problem::IMPACT_NAMES_BY_KEY.keys.first))
					problem.save.should be true
					Itil::Problem.find_by(id: problem.id).should_not be_nil
				end

			end

		end

	end

	describe "link and unlink change" do
		before do
			@account.reload
    end

        it "should link a change to a problem" do
        	problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
					problem.build_problem_body(description: Faker::Lorem.paragraph)
        	problem.save.should be true
        	change = create_change
        	map_itil_records(problem, change.id, :change, :link)
        	allow_any_instance_of(Account).to receive(:ember_problem?).and_return(true)
        	problem.changes_attribute_for_getter.should be_eql [change.id]
        end

        it "should unlink a change from a problem" do
        	problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
					change = create_change
					problem.build_problem_body(description: Faker::Lorem.paragraph)
          problem.save.should be true
          map_itil_records(problem, change.id, :change, :link)
          allow_any_instance_of(Account).to receive(:ember_problem?).and_return(true)
          problem.changes_attribute_for_getter.should be_eql [change.id]
          map_itil_records(problem, change.id, :change, :unlink)
          problem.changes_attribute_for_getter.should be_empty
        end

    end

    describe "#save_problem_state" do

    	let(:problem) do
        create_problem(status: @status, owner_id: @owner)
      end

			before do
				@account.reload
				@owner = @agent.id
      end

    	it 'should set problem_state assigned_at to current_time when there is a owner' do
    		problem.problem_state.assigned_at.should_not be_nil
    		problem.problem_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set change_requested_at of problem_state when the status is change_requested" do
	   		@status = Itil::Problem::CHANGE_REQUESTED
    		problem.problem_state.change_requested_at.should_not be_nil
    		problem.problem_state.change_requested_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set closed_at of problem_state when the status is closed" do
	   		@status = Itil::Problem::CLOSED
    		problem.problem_state.closed_at.should_not be_nil
    		problem.problem_state.closed_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

      it "Should create problem with status with status updated at" do
 				problem.problem_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
      end
    end

    describe "#update_problem_state" do

    	let(:problem) { create_problem(status: @status, owner_id: @owner) }

    	describe 'update the owner' do
				before do
					@account.reload
        end

			it "should update assigned_at when owner is assigned" do
				problem
				problem.problem_state.assigned_at.should be_nil
				problem.owner_id = @agent.id
				problem.save.should be true
				problem.problem_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem.problem_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end
		end

		describe "update the status" do

			let(:set_state) do
				@status = Itil::Problem::CLOSED
				update_problem_state(
					:problem => problem,
					:change_requested_at => Time.zone.now,
					:reopened_at => Time.zone.now)
      end

			before do
				@account.reload
			end

			it "#reopened_now?" do
				@owner = @agent.id
				set_state
				problem.status = Itil::Problem::OPEN
				problem.save.should be true
				(problem_state = problem.problem_state).assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem_state.reopened_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem_state.closed_at.should be_nil
				problem_state.change_requested_at.should be_nil
			end

			it "#requested_again?" do
				@owner = @agent.id
				set_state
				problem.status = Itil::Problem::CHANGE_REQUESTED
				problem.save.should be true
				(problem_state = problem.problem_state).assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem_state.reopened_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem_state.change_requested_at.should be_an_instance_of ActiveSupport::TimeWithZone
				problem_state.closed_at.should be_nil
			end

			# Classification: High Importance
			# Type: Edge Case
			# Scenario: Transition from CLOSED to custom active status
			# Impact: Ensures closed_at is cleared without mutating change_requested_at
			it "clears closed_at when transitioning from closed to a custom active status" do
				@owner = @agent.id
				set_state
				previous_change_requested_at = problem.problem_state.change_requested_at
				custom_status = create_custom_status(type: "Itil::ProblemField")
				problem.status = custom_status.status_id
				problem.save.should be true
				problem.problem_state.reload
				problem.problem_state.closed_at.should be_nil
				problem.problem_state.change_requested_at.should eq(previous_change_requested_at)
			end

			it '#closed?' do
				@owner = @agent.id
				@status =  Itil::Problem::OPEN
				problem_state = problem.problem_state
				problem.status = Itil::Problem::CLOSED
				problem.save.should be true
				problem_state.closed_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

			it '# should verify watcher notification is sent when problem is closed' do
				@owner = @agent.id
				@status = Itil::Problem::OPEN
				problem.status = Itil::Problem::CLOSED
				problem.watchers.create(user_id: @requester.id)
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					User.current = @agent
					problem.save.should be true
					jobs = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
					success = jobs.detect do |job|
						job['args'].first['performable'].should include('notify_on_status_change') if job.key?('args') && job['args'].first['performable'].include?('Itil::WatcherNotifier')
					end
					expect(success).to be_truthy
				end
			end

			it '# should verify watcher notification is sent for system user when problem is closed' do
				@owner = @agent.id
				@status = Itil::Problem::OPEN
				problem.status = Itil::Problem::CLOSED
				problem.watchers.create(user_id: @requester.id)
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					User.current = nil
					problem.save.should be true
					jobs = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
					success = jobs.detect do |job|
						job['args'].first['performable'].should include('notify_on_status_change') if job.key?('args') && job['args'].first['performable'].include?('Itil::WatcherNotifier')
					end
					expect(success).to be_truthy
				end
			end

			it 'should turn off the timer if problem is closed' do
				prob = problem
				time_sheet = create_problem_time_entry({timer_running: true}, prob)
				prob.status = Itil::Problem::CLOSED
				prob.save.should be true
				time_sheet.reload.timer_running.should be false
			end
		end

    end

	describe '#detach_incidents' do
		let(:problem) { create_problem }

		before do
			@account.reload
		end

		it "should detach change incidents" do
			itil_tickets = (0..1).inject([]) { |result| result << generate_itil_ticket(problem_id: problem.id) }
			problem.deleted = true
			problem.save.should be true
			itil_tickets.each { |itil_ticket| itil_ticket.ticket.reload.problems_attribute_for_getter.should be_nil }
		end

	end

	describe 'call old problem association methods' do
		let(:problem) { create_problem }

		it 'incidents, change' do
			problem.incidents
			problem.change
		end
	end

	describe '#problem drop' do
		before do
			@account.reload
    end

		it "initialize impact dueby url attachments incident solution workaround last_note" do
			problem = @account.problems.new(
						FactoryBot.attributes_for(:itil_problem,
							:requester_id => @requester.id,
							:status => @status_id))
			problem.save
			allow_any_instance_of(Itil::Problem).to receive(:incident).and_return([])
			problem_drop = problem.to_liquid
			problem_drop.impact.should be_eql(Itil::ProblemConstants.translate_impact_name(problem.impact))
			problem_drop.dueby.should_not be_nil
			problem_drop.url.should_not be_nil
			problem_drop.incident.should_not be_nil
			problem_drop.solution.should be_nil
			problem_drop.workaround.should be_nil
			problem_drop.last_note.should be_nil
		end

	end

  describe "Resource Calendar" do
		before do
			@account.reload
			enable_workload_management
		end

    let(:planned_problem) { create_problem(owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true) }

    it "should create resource calendar data when problem is created with planning data", focus: true do
      problem = planned_problem
      expect(problem.workload_data.present?).to be(true)
    end

    it "should delete resource calendar data when problem destroyed", focus: true do
      problem = planned_problem
      expect(problem.workload_data.present?).to be(true)
      problem.destroy
      expect(ResourceCalendar.where(entity_type: "Itil::Problem", entity_id: problem.id).present?).to be(false)
    end

    it "should delete resource calendar data when problem is unassigned", focus: true do
      problem = planned_problem
      expect(problem.workload_data.present?).to be(true)
      problem = Itil::Problem.last
      problem.update(owner_id: nil)
      expect(ResourceCalendar.where(entity_type: "Itil::Problem", entity_id: problem.id).present?).to be(false)
    end

    it "should enqueue resource calendar worker when problem created with sync_wlm is not true", focus: true do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        problem = @account.problems.new(
          FactoryBot.attributes_for(
            :itil_problem,
            requester_id: @agent.id,
            owner_id: @agent.id,
            planned_start_date: Time.zone.now,
            planned_end_date: 7.business_days.from_now,
            planned_effort: 100
          )
        )

        problem.save
        expect(Sidekiq::Queues.jobs_by_worker["Workload::ConstructResourceCalendar"].first["args"].first["entity_id"]).to eql(problem.id)
      end
    end
  end

	describe '#collect_model_changes' do
		before do
			@problem = create_problem
			allow(@problem).to receive(:central_v2_operation).and_return(:update)
    end

		it 'should not throw error if change_body is not present' do
			@problem.problem_body&.destroy
			expect { @problem.send :collect_model_changes }.to_not raise_error
		end

		it 'should not throw error if change_body previous_changes is not present' do
			expect { @problem.send :collect_model_changes }.to_not raise_error
		end

		it 'should not throw error if change_body previous_changes description is present' do
			@problem.problem_body.update(description: 'test')
			expect { @problem.send :collect_model_changes }.to_not raise_error
		end
	end

	context 'sla policy attributes' do
		it 'should add is_escalated attribute to problem' do
			problem = create_problem
			problem.is_escalated = true
			problem.save
			problem.reload
			expect(problem.is_escalated).to be true
		end

		it 'should add business_calendar_id attribute to problem' do
			problem = create_problem
			id = Faker::Number.number(digits: 4).to_i
			problem.business_calendar_id = id
			problem.save
			problem.reload
			expect(problem.business_calendar_id).to eq(id)
		end

		it 'should add sla_policy_id attribute to problem' do
			problem = create_problem
			id = Faker::Number.number(digits: 4).to_i
			problem.sla_policy_id = id
			problem.manual_dueby = true
			problem.save
			problem.reload
			expect(problem.sla_policy_id).to eq(id)
		end

		it 'should add manual_dueby attribute to problem' do
			problem = create_problem
			problem.manual_dueby = true
			problem.save
			problem.reload
			expect(problem.manual_dueby).to be true
		end

		it 'should create with manual_dueby to true if sla policy is not enabled' do
			allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(false)
			problem = create_problem
			expect(problem.manual_dueby).to be true
		end

		it 'should add escalation_level attribute to problem' do
			problem = create_problem
			level = Faker::Number.number(digits: 1).to_i
			problem.escalation_level = level
			problem.save
			problem.reload
			expect(problem.escalation_level).to eq(level)
		end

		it 'should add resolution_time_by_bhrs attribute to problem state' do
			problem = create_problem
			time = Faker::Number.number(digits: 2).to_i
			problem.problem_state.resolution_time_by_bhrs = time
			problem.save
			problem.reload
			expect(problem.problem_state.resolution_time_by_bhrs).to eq(time)
		end

		it 'should create with resolution_time_by_bhrs to nil' do
			problem = create_problem
			expect(problem.problem_state.resolution_time_by_bhrs).to be nil
		end

		it 'should add resolution_time_updated_at attribute to problem state' do
			problem = create_problem
			time = Time.zone.now
			problem.problem_state.resolution_time_updated_at = time
			problem.save
			problem.reload
			expect(problem.problem_state.resolution_time_updated_at).to be_an_instance_of(ActiveSupport::TimeWithZone)
		end

		it 'should add sla_timer_stopped_at attribute to problem state' do
			problem = create_problem
			time = Time.zone.now
			problem.problem_state.sla_timer_stopped_at = time
			problem.save
			problem.reload
			expect(problem.problem_state.sla_timer_stopped_at).to be_an_instance_of(ActiveSupport::TimeWithZone)
		end
	end

	context '#collect_sla_central_changes' do
		it 'should add sla_policy name and id in @central_changes hash' do
			problem = create_problem
			policy = create_problem_sla_policy
			problem.sla_policy = policy
			problem.instance_variable_set(:@central_changes, problem.instance_variable_get(:@central_changes).merge({ sla_policy_id: policy.id }))
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:sla_policy][:id]).to eq(policy.id)
			expect(problem.instance_variable_get(:@central_changes)[:sla_policy][:name]).to eq(policy.name)
			expect(problem.instance_variable_get(:@central_changes)[:sla_policy_id]).to be_nil
		end

		it 'should add business_calendar id and name in @central_changes hash' do
			problem = create_problem
			calendar = create_business_calendar
			problem.business_calendar = calendar
			problem.instance_variable_set(:@central_changes, problem.instance_variable_get(:@central_changes).merge({ business_calendar_id: calendar.id }))
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:business_calendar][:id]).to eq(calendar.id)
			expect(problem.instance_variable_get(:@central_changes)[:business_calendar][:name]).to eq(calendar.name)
			expect(problem.instance_variable_get(:@central_changes)[:business_calendar_id]).to be_nil
		end

		it 'should not add if id is not present in central_changes' do
			problem = create_problem
			problem.instance_variable_set(:@central_changes, { sla_policy_id: nil })
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:sla_policy]).to be_nil
		end

		it 'should not add if id is not present in central_changes for business_calendar' do
			problem = create_problem
			problem.instance_variable_set(:@central_changes, { business_calendar_id: nil })
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:business_calendar]).to be_nil
		end

		it 'should not add if id is present and associated record is blank for sla_policy' do
			problem = create_problem
			problem.sla_policy = nil
			problem.instance_variable_set(:@central_changes, { sla_policy_id: Faker::Number.number(digits: 10).to_i })
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:sla_policy]).to be_nil
		end

		it 'should not add if id is present and associated record is blank for business_calendar' do
			problem = create_problem
			problem.business_calendar = nil
			problem.instance_variable_set(:@central_changes, { business_calendar_id: Faker::Number.number(digits: 10).to_i })
			problem.send(:collect_sla_central_changes)
			expect(problem.instance_variable_get(:@central_changes)[:business_calendar]).to be_nil
		end
	end

	context '#association_name_id_hash' do
		it 'should return hash with association name and id for sla policy' do
			problem = create_problem
			policy = create_problem_sla_policy
			problem.sla_policy = policy
			expect(problem.send(:association_name_id_hash, :sla_policy)).to eq({ id: policy.id, name: policy.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
		end

		it 'should return hash with association name and id for business calendar' do
			problem = create_problem
			calendar = create_business_calendar
			problem.business_calendar = calendar
			expect(problem.send(:association_name_id_hash, :business_calendar)).to eq({ id: calendar.id, name: calendar.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
		end

		it 'should return with workspace_id for esm account for sla policy' do
			problem = create_problem
			problem.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID

			policy = create_problem_sla_policy
			problem.sla_policy = policy
			expect(problem.send(:association_name_id_hash, :sla_policy)).to eq({ id: policy.id, name: policy.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
		end

		it 'should return with workspace_id for esm account for business calendar' do
			problem = create_problem
			problem.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID

			calendar = create_business_calendar
			problem.business_calendar = calendar
			expect(problem.send(:association_name_id_hash, :business_calendar)).to eq({ id: calendar.id, name: calendar.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    end
  end

	context 'sla policy methods' do
		it 'should update sla_values of problem with update_sla_values method' do
			problem = create_problem
			expect(problem).to receive(:push_association_to_central).and_return(true)
			problem.update_sla_values(:is_escalated, true, 4)
			problem.reload
			expect(problem.is_escalated).to be true
			expect(problem.escalation_level).to eq(4)
		end

		it 'should belongs_to sla_policy' do
			problem = create_problem
			expect(problem).to respond_to(:sla_policy)
		end

		it 'should belongs_to business_calendar' do
			problem = create_problem
			expect(problem).to respond_to(:business_calendar)
		end

		it 'should update sla_timer_stopped_at if problem_sla_policy_enabled? and sla_timer_off?' do
			allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
			allow_any_instance_of(Problem::ServiceObjects::SlaService).to receive(:sla_timer_off?).and_return(true)
			problem = create_problem
			expect(problem.problem_state.sla_timer_stopped_at).to be_an_instance_of(ActiveSupport::TimeWithZone)
		end

		it 'should not send due_by activity to central if ignore_due_by_activity? is true' do
			problem = create_problem
			allow(problem).to receive(:ignore_due_by_activity?).and_return(true)
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_nil
		end

		it 'should send due_by activity to central if ignore_due_by_activity? is false' do
			problem = create_problem
			problem.due_by = nil
			problem.save(validate: false)
			problem.reload
			allow(problem).to receive(:ignore_due_by_activity?).and_return(false)
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should not send due_by activity to central if sla_timer_off? is true' do
			problem = create_problem
			allow(problem.sla_service).to receive(:sla_timer_off?).and_return(true)
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_nil
		end

		it 'should send due_by activity to central if sla_timer_off? is false' do
			problem = create_problem
			problem.due_by = nil
			problem.save(validate: false)
			problem.reload
			allow(problem.sla_service).to receive(:sla_timer_off?).and_return(false)
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should send due_by activity to central if due_by problems is changed in minutes not only seconds' do
			problem = create_problem
			problem.due_by = Time.zone.now - 2.minutes
			problem.save(validate: false)
			problem.reload
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it 'should not send due_by activity to central if due_by problems is changed in seconds' do
			# Mid-minute freeze: +2s must stay in the same minute (ignore_due_by_activity? compares %H:%M only).
			frozen_moment = Time.zone.parse('2026-03-26 14:30:45')
			Timecop.freeze(frozen_moment) do
				problem = create_problem
				problem.due_by = Time.zone.now
				problem.save(validate: false)
				problem.reload
				problem.due_by = problem.due_by + 2.seconds
				problem.collect_model_changes_v2
				expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_nil
			end
		end

		it 'should send due_by activity to central if old_due_by is not present' do
			problem = create_problem
			problem.due_by = nil
			problem.save(validate: false)
			problem.reload
			problem.due_by = Time.zone.now
			problem.collect_model_changes_v2
			expect(problem.instance_variable_get(:@central_changes)[:due_by]).to be_present
		end

		it '#ignore_due_by_activity? should return false if due_by is not changed' do
			problem = create_problem
			problem.due_by = Time.zone.now
			problem.save(validate: false)
			problem.reload
			expect(problem.ignore_due_by_activity?).to be(false)
		end
	end

	it "updates problem description and update problem.updated_at if description changed" do
		problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id, updated_at: 2.days.ago, created_at: 2.days.ago))
		problem.manual_dueby = true
		problem.save.should be true

		test_description = "<div>Updated description</div>"
		# AssociationUpdater bumps parent updated_at to Time.zone.now; same-second bumps can match DB second precision and look unchanged to change().
		travel 1.hour do
			expect do
				problem.build_problem_body(description: test_description)
				problem.save_itil_module
				problem.reload
			end.to change { problem.updated_at }
		end
		expect(problem.problem_body.description).to eq(test_description)
	end

	it "does not update problem.updated_at if description is unchanged" do
		problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: @requester.id))
		problem.manual_dueby = true
		problem.save.should be true

		# Set description
		test_description = "<div>Original description</div>"
		problem.build_problem_body(description: test_description)
		problem.save_itil_module
		problem.reload

		# Re-assign same description — no real change
		expect do
			problem.problem_body.description = test_description
			problem.save_itil_module
			problem.reload
		end.not_to change { problem.updated_at }
		expect(problem.problem_body.description).to eq(test_description)
	end

	describe "parent updated_at when nested custom data is saved (AssociationUpdater)" do
		before { @account.reload }
		# Classification: Medium Importance
		# Type: Happy Path
		# Scenario: Additional Data update not updating the parent problem updated_at
		# Impact: Ensures updated_at in problem is updated when additional data is saved
		it "updates problem.updated_at when ProblemAdditionalData is saved" do
			problem = create_problem
			problem.reload
			problem.send(:build_cust_field)
			problem.save! if problem.additional_data&.new_record? || problem.custom_field&.new_record?
			problem.reload
			expect(problem.additional_data).to be_present

			travel 1.hour do
				expect do
					col = Itil::ProblemField::GLOBAL_FIELD_COLUMNS[:custom_text].first
					problem.additional_data.update!(col => "touch-additional-#{SecureRandom.hex(4)}")
					problem.reload
				end.to change { problem.updated_at }
			end
		end

		# Classification: Medium Importance
		# Type: Happy Path
		# Scenario: Custom Fields update not updating the parent problem updated_at
		# Impact: Ensures updated_at in problem is updated when additional data is saved
		it "updates problem.updated_at when ProblemCustField is saved" do
			problem = create_problem
			problem.reload
			problem.send(:build_cust_field)
			problem.save! if problem.additional_data&.new_record? || problem.custom_field&.new_record?
			problem.reload
			expect(problem.custom_field).to be_present

			travel 1.hour do
				expect do
					col = Itil::ProblemField::CHARACTER_FIELDS.first
					problem.custom_field.update!(col => "touch-cust-field-#{SecureRandom.hex(4)}")
					problem.reload
				end.to change { problem.updated_at }
			end
		end
	end
end

# frozen_string_literal: true
require "spec_helper"
require 'sidekiq/testing'

RSpec.describe Itil::ItTask do
  include TicketHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include GroupHelper
  include WorkloadHelper

	let(:task) { create_task(@params, true) }

	describe "accessible attributes" do

		subject { Itil::ItTask }

		@attr_protected = %W(account_id taskable_display_id start_date root_id parent_id dependencies_count display_id)

		@attr_accessible = %W()

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	%W(ticket change problem release).each do |module_type|

		context "when module_type is #{module_type}" do

			let(:module_class) { module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}" }

			let(:module_object) { send("create_#{module_type}") }

		describe "validations" do

			before(:each) do
				@params = {
					taskable_id: module_object.id,
					taskable_type: module_class,
					user_id: @agent.id
				}
			end

			describe "#set_default_values" do

					include FormatDates

					it 'should set status to open when status is nil' do
						@params = @params.merge(status: nil)
						new_task = task
						new_task.reload.status.should be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
					end

					it "should set notify_before to 0 when it is nil" do
						@params = @params.merge(notify_before: nil)
						new_task = task
						new_task.reload.notify_before.should be_eql(0)
					end

					# will do for #form_due_date too
					it "should set due_date when it is nil" do
						allow_any_instance_of(Itil::ItTask).to(receive(:update_dueby)).and_return(true)
						@params = @params.merge(skip_due_date: true)
						new_task = task
						due_by_date = Time.roll_forward(1.day.from_now).to_date.to_s
						due_date = parse_date(due_by_date, Time.end_of_workday(DateTime.parse("#{due_by_date}")).strftime("%I:%M%p"))
						new_task.reload.due_date.to_s.should =~ /#{due_by_date}/
					end

				end

				describe "#agent_group_validation_for_api" do

					let(:owner) { add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id}) }

					let(:group) { create_group(@account) }

				let(:associate_agent_to_group) do
					FactoryBot.create(
						:agent_group,
						user_id: owner.id,
						group_id: group.id
					)
				end

				let(:build_task_params) do
					@params = {
						taskable_id: module_object.id,
						taskable_type: module_class,
						user_id: @agent.id,
						owner_id: @owner_id,
						group_id: @group_id
					}
				end

				it "should raise invalid agent group combination" do
						@owner_id, @group_id = owner.id, group.id
						build_task_params
						new_task = task
						Account.current.instance_variable_set(:@all_agents_from_cache, nil)
						Account.current.instance_variable_set(:@groups_from_cache, nil)
						expect(new_task.errors.first.message).to include(I18n.t('itil.change.tasks.invalid_agent_group'))
					end

					it "should raise group not found when invalid group given" do
						@group_id = SecureRandom.random_number(1000000)
						build_task_params
						new_task = task
						Account.current.instance_variable_set(:@all_agents_from_cache, nil)
						Account.current.instance_variable_set(:@groups_from_cache, nil)
						expect(new_task.errors.first.message).to include(I18n.t("cmdb.contract.invalid_group_id"))
					end

					it "should raise agent not found when invalid owner given" do
						@owner_id = SecureRandom.random_number(1000000)
						build_task_params
						new_task = task
						Account.current.instance_variable_set(:@all_agents_from_cache, nil)
						Account.current.instance_variable_set(:@groups_from_cache, nil)
						expect(new_task.errors.first.message).to include(I18n.t('itil.change.tasks.invalid_agent'))
					end

					it "should save when valid group and owner given" do
						@owner_id, @group_id = owner.id, group.id
						associate_agent_to_group
						build_task_params
            new_task = task
            Account.current.instance_variable_set(:@all_agents_from_cache, nil)
						Account.current.instance_variable_set(:@groups_from_cache, nil)
						expect(new_task.errors).to be_empty
					end

				end

				describe "#title" do

					before(:each) do
						@params = {
							taskable_id: module_object.id,
							taskable_type: module_class,
							user_id: @agent.id
						}
					end

					it 'should not save when title is not present' do
						@params = @params.merge(title: '')
						new_task = task
						expect(new_task.errors.first.message).to include(ErrorConstants::ERROR_MESSAGES[:missing_field])
					end
				end

			end

		end

	end

  describe "Resource Calendar" do
		before do
			@account.reload
			enable_workload_management
		end

    let(:module_class) { 'Helpdesk::Ticket' }

    let(:module_object) { send("create_ticket") }

    let!(:planned_task) { create_task(taskable_id: module_object.id, taskable_type: module_class, user_id: @agent.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: +'3h', sync_wlm: true) }

    let(:project) { create_project }

    let!(:project_task) do
      create_project_task({ owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, due_date: 7.business_days.from_now, title: "First task #{Time.now.to_i}", planned_effort: +'3h', sync_wlm: true },
          { id: project["id"], display_id: project["display_id"]})
    end

    it "should create resource calendar data when task is created with planning data" do
      task = planned_task
      expect(task.workload_data.present?).to be(true)
    end

    it "should not create resource calendar data when project task is created with planning data" do
      task = project_task
      expect(task.workload_data.present?).to be(false)
    end

    it "should delete resource calendar data when task destroyed" do
      task = planned_task
      expect(task.workload_data.present?).to be(true)
      task.destroy
      expect(ResourceCalendar.where(entity_type: "Itil::Task", entity_id: task.id).present?).to be(false)
    end

    it "should delete resource calendar data when task is soft deleted" do
      task = planned_task
      expect(task.workload_data.present?).to be(true)
      task.update(deleted: true)
      expect(task.deleted).to be(true)
      expect(task.workload_data.present?).to be(false)
    end

    it "should enqueue resource calendar worker when task created with sync_wlm is not true" do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        task = create_task(taskable_id: module_object.id, taskable_type: module_class, user_id: @agent.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: +'3h')
        expect(Sidekiq::Queues.jobs_by_worker["Workload::ConstructResourceCalendar"].first["args"].first["entity_id"]).to eql(task.id)
      end
    end

    it "should update planned end date when status is changed to resolved status" do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      task = create_task(
        taskable_id: module_object.id,
        taskable_type: module_class,
        user_id: @agent.id,
        owner_id: @agent.id,
        planned_start_date: Time.zone.now + 1.day,
        planned_end_date: 7.business_days.from_now,
        planned_effort: +'3h',
        sync_wlm: true
      )
      task.update(status: Itil::ItTask::RESOLVED_STATUSES.first)
      expect(task.planned_start_date.to_date.to_s).to eq(Time.zone.now.to_date.to_s)
      expect(task.planned_end_date.to_date.to_s).to eq(Time.zone.now.to_date.to_s)
    end
  end

  %W(problem).each do |module_type|

	  describe "should update #{module_type} updated_at" do

			let(:module_class) { module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}" }

			before(:each) do
	      @taskable = send("create_#{module_type}")
	      @taskable.updated_at = Time.zone.now - 1.day
	      @taskable.save!
	      @updated_at = @taskable.updated_at
	      @params = {
	          taskable_id: @taskable.id,
	          taskable_type: module_class,
	          user_id: @agent.id
	        }
			end

	    it 'when  task is associated' do
	      create_itil_task(@params)
	      expect(@taskable.reload.updated_at).not_to eql(@updated_at)
	    end

	    it 'when  task is disassociated' do
	      task = create_itil_task(@params)
	      @taskable.updated_at = Time.zone.now - 1.day
	      updated_at = @taskable.updated_at
	      task.update(deleted: true)
	      expect(@taskable.reload.updated_at).not_to eql(updated_at)
	    end
	  end
	end

  context 'when send_to_esv2_and_central is called on ItTask' do
	let(:module_class) { 'Helpdesk::Ticket' }
    let(:module_object) { send("create_ticket") }
	let!(:planned_task) { create_task(taskable_id: module_object.id, taskable_type: module_class, user_id: @agent.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: +'3h', sync_wlm: true) }
	it 'sends common Uuid to both search and central' do
	  task = planned_task
	  Sidekiq::Testing.fake! do
	    Sidekiq::Worker.clear_all
	    task.send_to_esv2_and_central
	    search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
	    central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
	    expect(central_uuid).to eq(search_uuid)
	  end
	end
  end

  describe '#to_json' do
    it 'should include custom_field value for non project_task' do
      ticket = create_ticket
      task = create_task(taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id)
      task.save.should be true
      search_json = task.to_json
      JSON.parse(search_json)['it_task'].keys.should include('custom_field')
    end

    it 'should not include custom_field value for project_task' do
      ticket = create_ticket
      task = create_task(taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id)
      task.save.should be true
      allow_any_instance_of(Itil::ItTask).to receive(:custom_fields?).and_return(false)
      search_json = task.to_json
      JSON.parse(search_json)['it_task'].keys.should_not include('custom_field')
    end
  end

  describe '#additional_data for journeys' do

    it 'Test insertion of additional data' do
      data = {
        service_items: {
          cf_multi_select_dropdown: [
            {
              item_id: 1,
              custom_fields: { memory: '4 GB' }
            }
          ]
        }
      }
      task = Itil::ItTask.new(taskable_type: 'Journey', user_id: @agent.id, additional_data: data)
      task.save.should be true
      expect(task.itil_task_additional_data.present?).to(be(true))
      expect(task.itil_task_additional_data.task_id).to(eq(task.id))
      expect(task.additional_data['service_items'].present?).to(be(true))
    end

    it 'Test merging of additional data when data already exists' do
      # Create task with initial data
      initial_data = { 'activity_display_id' => 123, 'source' => 'email' }
      task = Itil::ItTask.create!(
        taskable_type: 'Journey',
        user_id: @agent.id,
        account_id: @account.id,
        additional_data: initial_data
      )

      new_data = { 'priority' => 'high', 'source' => 'portal' }
      task.additional_data = new_data

      # Verify deep merge: old keys preserved, overlapping keys updated, new keys added
      expect(task.additional_data['activity_display_id']).to eq(123)
      expect(task.additional_data['source']).to eq('portal')
      expect(task.additional_data['priority']).to eq('high')
    end
  end

  describe '#Journeys' do
    it 'Test owner_id_reassigned_notification' do
      expect(Itil::Notifier).to receive(:send_with_sidekiq).at_least(:once)
      allow_any_instance_of(Itil::ItTask).to(receive(:model_changes)).and_return({ owner_id: [@agent.id, 303030]})
      task = Itil::ItTask.new(taskable_type: 'Journey', user_id: @agent.id)
      task.send(:owner_id_reassigned_notification)
    end

    it 'Test owner_id_reassigned_notification for guest user' do
      guest_email = 'abc@xyz.com'
      user_create_sobj = UserCreateService.new(
        {
          user_params: {
            account_id: @account.id,
            name: 'abc',
            phone: ContactConstants::DEFAULT_PHONE_NUMBER,
            user_role: User::USER_TYPE_CODE[:guest_user],
            preferences: {
              user_preferences: {
                jrny_guest_user_info: { email: guest_email, journey_request_id: 1 }
              }
            }
          }
        }
      )
      guest_user = user_create_sobj.call
      expect(Itil::Notifier).to receive(:send_with_sidekiq).at_least(:once)
      allow_any_instance_of(Itil::ItTask).to(receive(:model_changes)).and_return({ owner_id: [guest_user.id, @agent.id]})
      task = Itil::ItTask.new(taskable_type: 'Journey', user_id: @agent.id)
      task.send(:owner_id_reassigned_notification)
    end

    it 'Test owner_id_reassigned_notification for guest user not present' do
      expect(Itil::Notifier).not_to receive(:send_with_sidekiq)
      allow_any_instance_of(Itil::ItTask).to(receive(:model_changes)).and_return({ owner_id: [6543, @agent.id]})
      task = Itil::ItTask.new(taskable_type: 'Journey', user_id: @agent.id)
      task.send(:owner_id_reassigned_notification)
    end

    it 'should return journey object for a journey task' do
      journey_object = Journey.new(id: 1, account_id: @account.id)
      allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).with("1", false).and_return([journey_object]))
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, user_id: @agent.id)
      expect(task.journey).to(eq(journey_object))
    end

    it 'returns taskable when it is already a Journey without calling the API' do
      journey_object = Journey.new(id: 1, title: 'JR title', account_id: @account.id)
      expect(::Journeys::ApiHelper).not_to receive(:fetch_journey_requests)
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, user_id: @agent.id)
      task.taskable = journey_object
      expect(task.journey).to eq(journey_object)
    end

    it 'returns nil when fetch_journey_requests returns nil' do
      allow(::Journeys::ApiHelper).to receive(:fetch_journey_requests).with('55', false).and_return(nil)
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 55, user_id: @agent.id)
      expect(task.journey).to be_nil
    end

    it 'calls user.make_current when User.current is blank, then invokes fetch_journey_requests' do
      journey_object = Journey.new(id: 2, account_id: @account.id)
      User.reset_current
      begin
        expect(::Journeys::ApiHelper).to receive(:fetch_journey_requests).with('2', false).and_return([journey_object])
        task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 2, user_id: @agent.id)
        expect(task.journey).to eq(journey_object)
        expect(User.current&.id).to eq(@agent.id)
      ensure
        @agent.make_current
      end
    end
    it 'should return journey as nil for a non-journey task' do
      task = Itil::ItTask.new(taskable_type: 'Helpdesk::Ticket', taskable_id: 1, user_id: @agent.id)
      expect(task.journey).to(eq(nil))
    end

    it 'should return journey request owner for a journey task' do
      journey_object = Journey.new(id: 1, account_id: @account.id, owner_id: @agent.id)
      allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).with("1", false).and_return([journey_object]))
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, user_id: @agent.id)
      expect(task.journey_request_owner).to(be_a(User))
      expect(task.journey_request_owner.id).to(eq(@agent.id))
    end

    it 'should return journey request owner as nil for a non-journey task' do
      task = Itil::ItTask.new(taskable_type: 'Helpdesk::Ticket', taskable_id: 1, user_id: @agent.id)
      expect(task.journey_request_owner).to(eq(nil))
    end

    it 'should schedule journey task unassigned notification if owner is not assigned and status is not completed' do
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:schedule_job).at_least(:once))
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, account_id: @account.id, title: 'Test task',
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], updated_at: Time.zone.now)
      task.send(:store_dirty_changes)
      task.send(:handle_task_unassigned_notification)
    end

    it 'should remove job for scheduled notification if journey task gets assigned to an owner' do
      task = Itil::ItTask.create(taskable_type: 'Journey', taskable_id: 1, account_id: @account.id, title: 'Test task',
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:remove_job).at_least(:once))
      task.owner_id = @agent.id
      task.send(:store_dirty_changes)
      task.send(:handle_task_unassigned_notification)
    end

    it 'should schedule journey task reminder for open journey task' do
      task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, account_id: @account.id, title: 'Test task',
                              status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], owner_id: @agent.id, updated_at: Time.zone.now)
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:schedule_job).at_least(:once))
      task.send(:store_dirty_changes)
      task.send(:handle_task_reminder_notification)
    end

    it 'should remove scheduled task reminder job for previous owner if owner changes' do
      task = Itil::ItTask.create(taskable_type: 'Journey', taskable_id: 1, account_id: @account.id, title: 'Test task',
                              status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], owner_id: @agent.id, updated_at: Time.zone.now)
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:remove_job).at_least(:once))
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:schedule_job).at_least(:once))
      task.owner_id = @agent.id + 1
      task.send(:store_dirty_changes)
      task.send(:handle_task_reminder_notification)
    end

    it 'should remove journey task reminder for journey task completed' do
      task = Itil::ItTask.create(taskable_type: 'Journey', taskable_id: 1, account_id: @account.id, title: 'Test task',
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], owner_id: @agent.id)
      expect_any_instance_of(Itil::JobScheduleService).to(receive(:remove_job).at_least(:once))
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
      task.send(:store_dirty_changes)
      task.send(:handle_task_reminder_notification)
    end
  end

  describe 'TaskChangeIntegrationMethods (ItTask specific behavior)' do
    let(:module_class) { 'Helpdesk::Ticket' }
    let(:module_object) { create_ticket }
    let(:task_with_owner) do
      create_task(taskable_id: module_object.id, taskable_type: module_class,
                  user_id: @agent.id, owner_id: @agent.id)
    end

    let(:mock_google_app) { double('GoogleCalendarApp') }
    let(:mock_office_app) { double('OfficeCalendarApp') }
    let(:mock_resource) { double('IntegratedResource') }
    let(:mock_installed_app) { double('InstalledApp', name: 'office365') }

    before do
      allow(Account.current).to receive(:installed_apps_from_cache).and_return({
        'google_calendar' => mock_installed_app,
        'office365' => mock_installed_app
      })
    end

    describe '#update_office365' do
      before do
        task_with_owner.instance_variable_set(:@app, mock_office_app)
        allow(mock_office_app).to receive(:resource).and_return(mock_resource)
        allow(task_with_owner).to receive(:model_changes).and_return({})
      end

      context 'when cab_meeting_integration is true' do
        before do
          allow(task_with_owner).to receive(:cab_meeting_integration?).and_return(true)
        end

        it 'updates existing resource with integration options' do
          allow(mock_office_app).to receive(:resource).and_return(mock_resource)
          expect(mock_office_app).to receive(:update).with({})

          task_with_owner.send(:update_office365)
        end

        it 'creates new resource when no existing resource' do
          allow(mock_office_app).to receive(:resource).and_return(nil)
          expect(mock_office_app).to receive(:create)

          task_with_owner.send(:update_office365)
        end
      end

      context 'when cab_meeting_integration is false' do
        before do
          allow(task_with_owner).to receive(:cab_meeting_integration?).and_return(false)
          allow(task_with_owner).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
          allow(task_with_owner).to receive(:owner_id).and_return(@agent.id)
        end

        context 'when task is completed' do
          it 'sets dismiss_reminder and updates existing resource' do
            task_with_owner.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
            allow(mock_office_app).to receive(:resource).and_return(mock_resource)

            expected_options = {
              previous_owner_id: @agent.id,
              dismiss_reminder: true
            }
            expect(mock_office_app).to receive(:update).with(expected_options)

            task_with_owner.send(:update_office365)
          end

          it 'does not update when no existing resource and task is completed' do
            task_with_owner.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
            allow(mock_office_app).to receive(:resource).and_return(nil)

            expect(mock_office_app).not_to receive(:update)
            expect(mock_office_app).not_to receive(:create)

            task_with_owner.send(:update_office365)
          end
        end

        context 'when task is not completed' do
          before do
            task_with_owner.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
          end

          it 'updates existing resource with integration options' do
            allow(mock_office_app).to receive(:resource).and_return(mock_resource)

            expected_options = { previous_owner_id: @agent.id }
            expect(mock_office_app).to receive(:update).with(expected_options)

            task_with_owner.send(:update_office365)
          end

          it 'creates new resource when no existing resource' do
            allow(mock_office_app).to receive(:resource).and_return(nil)

            expect(mock_office_app).to receive(:create)

            task_with_owner.send(:update_office365)
          end
        end
      end
    end
  end
  describe 'ActivitiesActionBuilder group action' do
    let(:activity_data) { { 'group_name' => 'Test Group' } }
    let(:translation_cache) { {} }

    context 'when activity_name is task_group_change' do
      let(:activity_name) { 'task_group_change' }
      let(:builder) { ActivitiesActionBuilder.new('group', activity_data, activity_name, translation_cache) }

      it 'should merge itil_comment_content when activity_name is task_group_change' do
        task_id = Faker::Number.number(digits: 4)
        comment_content = { 'task_id' => task_id, 'comment_text' => 'Task group changed' }
        allow(builder).to receive(:itil_comment_content).and_return(comment_content)
        result = builder.call
        expect(result).to include(group_name: 'Test Group')
        expect(result).to include('task_id' => task_id)
        expect(result).to include('comment_text' => 'Task group changed')
      end

      it 'should handle empty itil_comment_content' do
        allow(builder).to receive(:itil_comment_content).and_return({})
        result = builder.call
        expect(result).to eq({ group_name: 'Test Group' })
      end

      it 'should handle nil itil_comment_content' do
        allow(builder).to receive(:itil_comment_content).and_return(nil)
        expect { builder.call }.to raise_error(TypeError, /no implicit conversion of nil into Hash/)
      end
    end

    context 'when activity_name is not task_group_change' do
      let(:activity_name) { 'regular_group_change' }
      let(:builder) { ActivitiesActionBuilder.new('group', activity_data, activity_name, translation_cache) }

      it 'should not merge itil_comment_content when activity_name is not task_group_change' do
        task_id = Faker::Number.number(digits: 4)
        comment_content = { 'task_id' => task_id, 'comment_text' => 'Should not be included' }
        allow(builder).to receive(:itil_comment_content).and_return(comment_content)
        result = builder.call
        expect(result).to eq({ group_name: 'Test Group' })
        expect(result).not_to include('task_id')
        expect(result).not_to include('comment_text')
      end
    end

    context 'when group_name is blank' do
      let(:activity_data) { { 'group_name' => '' } }
      let(:activity_name) { 'task_group_change' }
      let(:builder) { ActivitiesActionBuilder.new('group', activity_data, activity_name, translation_cache) }

      it 'should set group_name to nil and still merge comment content for task_group_change' do
        task_id = Faker::Number.number(digits: 4)
        comment_content = { 'task_id' => task_id, 'comment_text' => 'Group unassigned' }
        allow(builder).to receive(:itil_comment_content).and_return(comment_content)
        result = builder.call
        expect(result).to include(group_name: nil)
        expect(result).to include('task_id' => task_id)
        expect(result).to include('comment_text' => 'Group unassigned')
      end
    end

    context 'when group_name is nil' do
      let(:activity_data) { { 'group_name' => nil } }
      let(:activity_name) { 'task_group_change' }
      let(:builder) { ActivitiesActionBuilder.new('group', activity_data, activity_name, translation_cache) }

      it 'should handle nil group_name and merge comment content for task_group_change' do
        task_id = Faker::Number.number(digits: 4)
        comment_content = { 'task_id' => task_id, 'comment_text' => 'Group set to none' }
        allow(builder).to receive(:itil_comment_content).and_return(comment_content)
        result = builder.call
        expect(result).to include(group_name: nil)
        expect(result).to include('task_id' => task_id)
        expect(result).to include('comment_text' => 'Group set to none')
      end
    end
  end

  describe 'search_migration_enabled?' do
		let(:redis_key) { Redis::RedisKeys::TASK_SEARCH_MIGRATION }

		after do
			BaseRedis.remove_key(redis_key)
		end

		context 'when Redis key exists' do
			it 'returns true' do
				BaseRedis.set_key(redis_key, true)
				# Stub MemoizeUntil to bypass caching for test
				allow(MemoizeUntil).to receive(:min).with(:task_search_migration).and_return(
					BaseRedis.key_exists?(redis_key)
				)
				expect(Itil::ItTask.search_migration_enabled?).to be true
			end
		end

		context 'when Redis key does not exist' do
			it 'returns false' do
				BaseRedis.remove_key(redis_key)
				# Stub MemoizeUntil to bypass caching for test
				allow(MemoizeUntil).to receive(:min).with(:task_search_migration).and_return(
					BaseRedis.key_exists?(redis_key)
				)
				expect(Itil::ItTask.search_migration_enabled?).to be false
			end
		end

		context 'with memoization' do
			it 'uses MemoizeUntil.min with correct parameters' do
				expect(MemoizeUntil).to receive(:min).with(:task_search_migration).and_call_original
				Itil::ItTask.search_migration_enabled?
			end
		end
	end

  describe 'central properties' do

    before do
      @ticket = create_ticket
      @task = create_task(taskable_id: @ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id)
      @task.save
    end

    it 'should include all the properties of the task when flag is enabled' do
      allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(true)
      payload = @task.collect_properties_v2
      expect(payload[:central_properties]).to include(id: @task.id)
      expect(payload[:central_properties]).to include(taskable_type: @task.taskable_type)
      expect(payload[:central_properties]).to include(parent_owner_id: @ticket.responder_id)
      expect(payload[:central_properties]).to include(parent_group_id: @ticket.group_id)
      expect(payload[:central_properties]).to include(parent_status_id: @ticket.status)
      expect(payload[:central_properties]).to include(parent_workspace_id: @ticket.workspace_id)
      expect(payload[:central_properties]).to include(entity_type: 'itil')
      expect(payload[:central_properties]).to include(state: @task.state)
      expect(payload[:central_properties]).to include(resolved: @task.resolved)
      expect(payload[:central_properties]).to include(start_date: @task.start_date)
      expect(payload[:central_properties]).to include(planned: @task.planned)
    end

    it 'should not include certain properties of the task when flag is disabled' do
      allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(false)
      payload = @task.collect_properties_v2
      expect(payload[:central_properties]).not_to include(entity_type: 'itil')
      expect(payload[:central_properties]).not_to include(state: @task.state)
      expect(payload[:central_properties]).not_to include(resolved: @task.resolved)
      expect(payload[:central_properties]).not_to include(start_date: @task.start_date)
      expect(payload[:central_properties]).not_to include(planned: @task.planned)
    end
  end

  describe 'Task helper methods' do
    before do
      @ticket = create_ticket
      @task = create_task(taskable_id: @ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id)
      @task.save
    end

    it 'should return empty string when description is blank' do
      @task.description = nil
      expect(@task.description_text).to eq('')
    end

    it 'should return empty string when description is empty string' do
      @task.description = ''
      expect(@task.description_text).to eq('')
    end

    it 'should convert HTML to plain text when description has HTML content' do
      @task.description = '<p>This is a <strong>test</strong> description</p>'
      expect(@task.description_text).to eq('This is a test description')
    end

    it 'should call publish_to_central with task_sync when push_archived_central_payload is called' do
      expect(@task).to receive(:publish_to_central).with('task_sync')
      @task.push_archived_central_payload
    end

    it 'entity_type_for_search should return "itil"' do
      expect(@task.entity_type_for_search).to eq('itil')
    end

    it 'state should return task_state id when task state is present' do
      task_state = @task.task_state
      expect(@task.state).to eq(task_state.id) if task_state.present?
    end

    it 'when task_state is not present, state should return nil' do
      allow(@task).to receive(:task_state).and_return(nil)
      expect(@task.state).to be_nil
    end

    it 'resolved should return true when task is completed' do
      @task.update(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
      expect(@task.resolved).to be true
    end

    it 'should return true when ola_timer_stopped_at is present' do
      @task.build_task_state unless @task.task_state
      @task.task_state.ola_timer_stopped_at = Time.current
      @task.task_state.save!
      expect(@task.task_state.ola_timer_stopped).to be true
    end

    it 'should return false when ola_timer_stopped_at is nil' do
      @task.build_task_state unless @task.task_state
      @task.task_state.ola_timer_stopped_at = nil
      @task.task_state.save!
      expect(@task.task_state.ola_timer_stopped).to be false
    end

    it 'resolved should return false when task is not completed' do
      @task.update(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      expect(@task.resolved).to be false
    end

    it 'parent_id should return nil' do
      expect(@task.parent_id).to eq(nil)
    end

    it 'parent_owner_id should return taskable owner_id' do
      expect(@task.parent_owner_id).to eq(@ticket.owner_id)
    end

    it 'parent_group_id should return taskable group_id' do
      expect(@task.parent_group_id).to eq(@ticket.group_id)
    end

    it 'parent_status_id should return taskable status' do
      expect(@task.parent_status_id).to eq(@ticket.status)
    end

    it 'parent_workspace_id should return taskable workspace_id' do
      expect(@task.parent_workspace_id).to eq(@ticket.workspace_id)
    end
  end

  describe '#editable?' do
    before do
      @ticket = create_ticket
      @group = create_group(@account)
      @task = create_itil_task({ taskable_id: @ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id }, true)
      allow(User).to receive(:current).and_return(@agent)
    end

    context 'when user has manage_ticket_tasks privilege' do
      it 'returns true' do
        allow(@task).to receive(:esm_module_privilege?).and_return(false)
        allow(@task).to receive(:esm_module_privilege?).with(:manage_ticket_tasks).and_return(true)
        allow(@task).to receive(:invalid_responder?).and_return(false)
        expect(@task.editable?).to be true
      end
    end

    context 'when user lacks manage_ticket_tasks privilege' do
      before do
        allow(@task).to receive(:esm_module_privilege?).and_return(false)
      end

      it 'returns false when user does not own and is not in task group' do
        @task.owner_id = @agent.id + 1000
        @task.group_id = nil
        expect(@task.editable?([])).to be false
      end

      it 'returns true when user owns the task' do
        @task.owner_id = @agent.id
        expect(@task.editable?).to be true
      end

      it 'returns true when task group is in user groups' do
        @task.owner_id = @agent.id + 1000
        @task.group_id = @group.id
        expect(@task.editable?([@group.id])).to be true
      end
    end
  end

  describe '#taskable_privileges' do
    before do
      @ticket = create_ticket
      @task = create_itil_task({ taskable_id: @ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id }, true)
      allow(User).to receive(:current).and_return(@agent)
    end

    it 'checks manage_ticket_tasks for ticket tasks' do
      allow(@task).to receive(:esm_module_privilege?).and_return(false)
      allow(@task).to receive(:esm_module_privilege?).with(:manage_ticket_tasks).and_return(true)
      privileges = @task.send(:taskable_privileges, @agent)
      expect(privileges[:ticket]).to be true
    end

    it 'does not grant ticket privilege for edit_ticket_properties alone' do
      allow(@task).to receive(:esm_module_privilege?).and_return(false)
      privileges = @task.send(:taskable_privileges, @agent)
      expect(privileges[:ticket]).to be false
    end
  end

  describe '#validate_due_date_manual_override' do

    context 'when due_date is not changed (line 1260)' do
      it 'returns early without validation error' do
        task = Itil::ItTask.create!(
          title: 'Journey Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          due_date: Time.current + 1.day
        )

        # Set up the task state for manual_ola
        task.build_task_state unless task.task_state
        task.manual_ola = true
        task.task_state.save!
        task.reload

        # Change something other than due_date to trigger validation
        task.source = 'automation'
        task.title = 'Updated Title'

        # Should be valid because due_date didn't change (line 1260 returns early)
        expect(task.valid?).to be true
        expect(task.errors[:due_date]).to be_empty
      end
    end

    context 'when manual_ola is not true (line 1261)' do
      it 'returns early without validation error' do
        task = Itil::ItTask.create!(
          title: 'Journey Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          due_date: Time.current + 1.day
        )

        # Ensure manual_ola is false
        task.build_task_state unless task.task_state
        task.manual_ola = false
        task.task_state.save!
        task.reload

        # Change due_date
        task.source = 'automation'
        task.due_date = Time.current + 2.days

        # Should be valid because manual_ola is not true (line 1261 returns early)
        expect(task.valid?).to be true
        expect(task.errors[:due_date]).to be_empty
      end
    end

    context 'when source is manual (line 1262)' do
      it 'returns early and allows due_date update' do
        task = Itil::ItTask.create!(
          title: 'Journey Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          due_date: Time.current + 1.day
        )

        # Set up manual_ola
        task.build_task_state unless task.task_state
        task.manual_ola = true
        task.task_state.save!
        task.reload

        # Set source to manual and change due_date
        task.source = 'manual'
        task.due_date = Time.current + 2.days

        # Should be valid because source is :manual (line 1262 returns early)
        expect(task.valid?).to be true
        expect(task.errors[:due_date]).to be_empty
      end
    end

    context 'when all conditions are met (line 1265)' do
      it 'adds validation error for non-manual source updating due_date' do
        task = Itil::ItTask.create!(
          title: 'Journey Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          due_date: Time.current + 1.day
        )

        # Set up manual_ola
        task.build_task_state unless task.task_state
        task.manual_ola = true
        task.task_state.save!
        task.reload

        # Set non-manual source and change due_date
        task.source = 'automation'
        task.due_date = Time.current + 2.days

        # Should be invalid - all guards passed, validation error added (line 1265)
        expect(task.valid?).to be false
        expect(task.errors[:due_date]).to include(
          a_string_matching(/cannot be updated.*transitioning from 'manual' source to 'automation' source/)
        )
      end
    end
  end

  describe 'UpdateAssociatedTaskService' do
    let(:ticket) { create_ticket }
    let!(:task) { create_task(taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id) }

    describe '#update_parent_entity_columns' do
      context 'when search_migration_enabled? is enabled' do
        before do
          allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(true)
        end

        it 'calls update_all_in_batches with task_sync options' do
          expect(Account.current.itil_tasks).to receive(:update_all_in_batches).with(
            hash_including(:parent_group_id),
            { taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket' },
            { exec_method_name: :publish_to_central, args: ['task_sync'] }
          )
          Task::Service::UpdateAssociatedTaskService.update_parent_entity_columns(ticket, [:group_id])
        end
      end

      context 'when search_migration_enabled? is disabled' do
        before do
          allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(false)
        end

        it 'calls update_all_in_batches without options' do
          expect(Account.current.itil_tasks).to receive(:update_all_in_batches).with(
            hash_including(:parent_group_id),
            { taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket' }
          )
          Task::Service::UpdateAssociatedTaskService.update_parent_entity_columns(ticket, [:group_id])
        end
      end
    end

    describe '#update_task_columns' do
      context 'when search_migration_enabled? is enabled' do
        before do
          allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(true)
        end

        it 'calls update_all_in_batches with task_sync options' do
          expect(Account.current.itil_tasks).to receive(:update_all_in_batches).with(
            hash_including(:workspace_id),
            { taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket' },
            { exec_method_name: :publish_to_central, args: ['task_sync'] }
          )
          Task::Service::UpdateAssociatedTaskService.update_task_columns(ticket, [:workspace_id])
        end
      end

      context 'when search_migration_enabled? is disabled' do
        before do
          allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(false)
        end

        it 'calls update_all_in_batches without options' do
          expect(Account.current.itil_tasks).to receive(:update_all_in_batches).with(
            hash_including(:workspace_id),
            { taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket' }
          )
          Task::Service::UpdateAssociatedTaskService.update_task_columns(ticket, [:workspace_id])
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Formula field CRUD – reading formula values
  # ---------------------------------------------------------------------------

  describe 'FormService::Formula::ModelMethods' do
    it 'is included in Itil::ItTask' do
      expect(Itil::ItTask.ancestors).to include(FormService::Formula::ModelMethods)
    end
  end

  # ---------------------------------------------------------------------------
  # compute_formula_fields — no-op override
  # ---------------------------------------------------------------------------

  describe '#compute_formula_fields' do
    it 'is a no-op (task formula computation is handled at controller level)' do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(false)

      expect(task.compute_formula_fields(true)).to be_nil
      expect(task.compute_formula_fields(false)).to be_nil
    end
  end

  # ---------------------------------------------------------------------------
  # task_formula_fields_enabled?
  # ---------------------------------------------------------------------------

  describe '#task_formula_fields_enabled?' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(false)
      task
    end

    it 'returns true when both feature flag and feature are enabled' do
      account = Account.current
      allow(account).to receive(:itsm_task_new_field_types?).and_return(true)
      allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)

      expect(task_instance.task_formula_fields_enabled?).to be true
    end

    it 'returns false when itsm_task_new_field_types flag is disabled' do
      account = Account.current
      allow(account).to receive(:itsm_task_new_field_types?).and_return(false)

      expect(task_instance.task_formula_fields_enabled?).to be false
    end

    it 'returns false when formula_attachment_fields feature is disabled' do
      account = Account.current
      allow(account).to receive(:itsm_task_new_field_types?).and_return(true)
      allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)

      expect(task_instance.task_formula_fields_enabled?).to be false
    end
  end

  # ---------------------------------------------------------------------------
  # custom_field= — formula field interception
  # ---------------------------------------------------------------------------

  describe '#custom_field= with formula fields' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(false)
      task
    end

    let(:formula_field) do
      double('formula_field',
        name: 'cf_formula_1', column_name: 'gf_formula_str_01', label: 'Formula',
        formula_field?: true)
    end

    let(:text_field) do
      double('text_field',
        name: 'cf_text_1', column_name: 'cf_str01', label: 'Text',
        formula_field?: false)
    end

    let(:custom_form) { double('custom_form', custom_fields: [formula_field, text_field], id: 1) }
    let(:storage_model) { double('storage_model', formulas: {}) }

    before do
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      allow(task_instance).to receive(:task_formula_fields_enabled?).and_return(false)
      allow(task_instance).to receive(:formula_storage_model).and_return(storage_model)
      allow(storage_model).to receive(:formulas=)
      allow(custom_form).to receive(:to_ff_field).and_return(nil)
    end

    it 'returns nil for blank hash' do
      expect(task_instance.custom_field = {}).to eq({})
    end

    it 'returns early when custom_form is blank' do
      allow(task_instance).to receive(:custom_form).and_return(nil)

      task_instance.custom_field = { 'cf_formula_1' => 'computed' }

      expect(storage_model).not_to have_received(:formulas=)
    end

    it 'stores formula field values in formula_storage_model' do
      task_instance.custom_field = { 'cf_formula_1' => 'computed' }

      expect(storage_model).to have_received(:formulas=).with({ 'gf_formula_str_01' => 'computed' })
    end

    # rubocop:disable Naming/VariableNumber, Cop/CopDisableFinder
    it 'strips formula fields from hash before calling super' do
      flexifield_double = double('flexifield')
      allow(flexifield_double).to receive(:assign_ff_values)
      allow(task_instance).to receive(:flexifield_0).and_return(flexifield_double)
      allow(task_instance).to receive(:flexifield_1).and_return(flexifield_double)

      task_instance.custom_field = { 'cf_formula_1' => 'computed', 'cf_text_1' => 'hello' }

      expect(storage_model).to have_received(:formulas=).with({ 'gf_formula_str_01' => 'computed' })
      expect(flexifield_double).to have_received(:assign_ff_values).at_least(:once)
    end

    it 'does not store when formula field key is absent from input hash' do
      flexifield_double = double('flexifield')
      allow(flexifield_double).to receive(:assign_ff_values)
      allow(task_instance).to receive(:flexifield_0).and_return(flexifield_double)
      allow(task_instance).to receive(:flexifield_1).and_return(flexifield_double)

      task_instance.custom_field = { 'cf_text_1' => 'hello' }

      expect(storage_model).not_to have_received(:formulas=)
    end
    # rubocop:enable Naming/VariableNumber, Cop/CopDisableFinder

    context 'when task_formula_fields_enabled? is true and itil_task_additional_data is nil' do
      it 'builds itil_task_additional_data before storing formula values' do
        allow(task_instance).to receive(:task_formula_fields_enabled?).and_return(true)
        allow(task_instance).to receive(:itil_task_additional_data).and_return(nil)
        built = double('built_additional_data', formulas: {})
        allow(built).to receive(:formulas=)
        allow(task_instance).to receive(:build_itil_task_additional_data).and_return(built)
        allow(task_instance).to receive(:formula_storage_model).and_return(built)

        task_instance.custom_field = { 'cf_formula_1' => 'val' }

        expect(task_instance).to have_received(:build_itil_task_additional_data).with(account_id: task_instance.account_id)
        expect(built).to have_received(:formulas=).with({ 'gf_formula_str_01' => 'val' })
      end
    end

    context 'when task_formula_fields_enabled? is true and itil_task_additional_data already exists' do
      it 'does not build itil_task_additional_data again' do
        existing = double('existing_additional_data', formulas: {})
        allow(existing).to receive(:formulas=)
        allow(task_instance).to receive(:task_formula_fields_enabled?).and_return(true)
        allow(task_instance).to receive(:itil_task_additional_data).and_return(existing)
        allow(task_instance).to receive(:formula_storage_model).and_return(existing)

        task_instance.custom_field = { 'cf_formula_1' => 'val' }

        expect(task_instance).not_to receive(:build_itil_task_additional_data)
      end
    end

    context 'when task_formula_fields_enabled? is false' do
      it 'does not build itil_task_additional_data' do
        allow(task_instance).to receive(:task_formula_fields_enabled?).and_return(false)

        task_instance.custom_field = { 'cf_formula_1' => 'computed' }

        expect(task_instance).not_to receive(:build_itil_task_additional_data)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # formula_storage_model (read-only accessor — memoized delegate to association)
  # ---------------------------------------------------------------------------

  describe '#formula_storage_model' do
    let(:task_instance) do
      task = Itil::ItTask.new(account_id: Account.current&.id || 1)
      allow(task).to receive(:custom_fields?).and_return(false)
      task
    end

    it 'returns existing itil_task_additional_data if present' do
      additional_data = double('additional_data')
      allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data)

      expect(task_instance.formula_storage_model).to eq(additional_data)
    end

    it 'returns nil when itil_task_additional_data is absent' do
      allow(task_instance).to receive(:itil_task_additional_data).and_return(nil)

      expect(task_instance.formula_storage_model).to be_nil
    end

    it 'memoizes a non-nil result on subsequent calls' do
      additional_data = double('additional_data')
      allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data)

      task_instance.formula_storage_model
      task_instance.formula_storage_model

      expect(task_instance).to have_received(:itil_task_additional_data).once
    end

    it 'retries when previous result was nil (||= does not memoize nil)' do
      call_count = 0
      additional_data = double('additional_data')
      allow(task_instance).to receive(:itil_task_additional_data) do
        call_count += 1
        (call_count == 1) ? nil : additional_data
      end

      expect(task_instance.formula_storage_model).to be_nil
      expect(task_instance.formula_storage_model).to eq(additional_data)
    end
  end

  # ---------------------------------------------------------------------------
  # custom_fields — formula branch
  # ---------------------------------------------------------------------------

  describe '#custom_fields with formula fields' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(true)
      task
    end

    let(:formula_field) do
      double('formula_field',
        name: 'cf_formula_1', column_name: 'gf_formula_str_01', label: 'Formula',
        formula_field?: true)
    end

    let(:custom_form) { double('custom_form', custom_fields: [formula_field], id: 1) }
    let(:additional_data_double) { double('additional_data', formulas: { 'gf_formula_str_01' => 'val_42' }) }

    before do
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data_double)
      allow(task_instance).to receive(:custom_field).and_return({})
    end

    it 'includes formula field values from additional_data in output hash' do
      result = task_instance.custom_fields

      expect(result['formula_1']).to eq('val_42')
    end
  end

  # ---------------------------------------------------------------------------
  # collect_custom_field_changes
  # ---------------------------------------------------------------------------

  describe '#collect_custom_field_changes' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(true)
      task
    end

    let(:text_field) do
      double('text_field',
        name: 'cf_text_1', column_name: 'cf_str01', label: 'Text Field',
        formula_field?: false, field_type: :custom_text)
    end

    let(:dropdown_field) do
      double('dropdown_field',
        name: 'cf_dropdown_1', column_name: 'cf_int01', label: 'Dropdown',
        formula_field?: false, field_type: :custom_dropdown,
        choices_id_to_value: { 1 => 'Option A', 2 => 'Option B' })
    end

    let(:custom_form) { double('custom_form', custom_fields: [text_field, dropdown_field], id: 1) }

    before do
      allow(task_instance).to receive(:custom_fields?).and_return(true)
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      task_instance.instance_variable_set(:@model_changes, {})
      task_instance.instance_variable_set(:@task_changes_for_workflow, {})
    end

    it 'collects text field changes into central_changes' do
      task_instance.instance_variable_set(:@central_changes, {
        flexifield_changes: { cf_str01: [nil, 'new_text'] }
      })

      task_instance.send(:collect_custom_field_changes)

      central = task_instance.instance_variable_get(:@central_changes)
      entry = central[:custom_fields].find { |e| e[:name] == 'Text Field' }
      expect(entry).to be_present
      expect(entry[:value].last).to eq('new_text')
    end

    it 'resolves dropdown choice values from id' do
      task_instance.instance_variable_set(:@central_changes, {
        flexifield_changes: { cf_int01: [nil, 2] }
      })

      task_instance.send(:collect_custom_field_changes)

      central = task_instance.instance_variable_get(:@central_changes)
      entry = central[:custom_fields].find { |e| e[:name] == 'Dropdown' }
      expect(entry[:value].last).to eq('Option B')
    end

    it 'handles nil flexifield_changes gracefully' do
      task_instance.instance_variable_set(:@central_changes, {})

      expect { task_instance.send(:collect_custom_field_changes) }.not_to raise_error
      central = task_instance.instance_variable_get(:@central_changes)
      expect(central[:custom_fields]).to eq([])
    end
  end

  describe '#custom_field_hash_v2 with formula fields' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(true)
      task
    end

    let(:formula_field) do
      double('formula_field',
        name: 'cf_formula_1', column_name: 'gf_formula_str_01', label: 'Formula',
        formula_field?: true, type: 'custom_text', field_type: 'custom_text',
        date_only?: false, lookup_field?: false, multi_lookup_field?: false,
        attachment_field?: false, field_options: { 'formula' => 'true' })
    end

    let(:text_field) do
      double('text_field',
        name: 'cf_text_1', column_name: 'cf_str01', label: 'Text',
        formula_field?: false, type: 'custom_text', field_type: 'custom_text',
        date_only?: false, lookup_field?: false, multi_lookup_field?: false,
        attachment_field?: false)
    end

    let(:custom_form) { double('custom_form', custom_fields: [formula_field, text_field], id: 1) }
    let(:additional_data_double) { double('additional_data', formulas: { 'gf_formula_str_01' => 'computed_val' }) }

    before do
      allow(task_instance).to receive(:custom_fields?).and_return(true)
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data_double)
      allow(task_instance).to receive(:custom_field).and_return({ 'cf_text_1' => 'hello' })
    end

    it 'reads formula value from itil_task_additional_data.formulas' do
      result = task_instance.custom_field_hash_v2
      formula_entry = result.find { |h| h[:name] == 'cf_formula_1' }

      expect(formula_entry[:value]).to eq('computed_val')
    end

    it 'reads regular field value normally' do
      result = task_instance.custom_field_hash_v2
      text_entry = result.find { |h| h[:name] == 'cf_text_1' }

      expect(text_entry[:value]).to eq('hello')
    end
  end

  describe '#custom_field_simple_hash with formula fields' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(true)
      task
    end

    let(:formula_field) do
      double('formula_field',
        name: 'cf_formula_1', column_name: 'gf_formula_str_01', label: 'Formula',
        formula_field?: true, type: 'custom_text', field_type: 'custom_text',
        date_only?: false, lookup_field?: false, multi_lookup_field?: false,
        attachment_field?: false, field_options: { 'formula' => 'true' })
    end

    let(:text_field) do
      double('text_field',
        name: 'cf_text_1', column_name: 'cf_str01', label: 'Text',
        formula_field?: false, type: 'custom_text', field_type: :custom_text,
        date_only?: false, lookup_field?: false, multi_lookup_field?: false,
        attachment_field?: false)
    end

    let(:custom_form) { double('custom_form', custom_fields: [formula_field, text_field], id: 1) }
    let(:additional_data_double) { double('additional_data', formulas: { 'gf_formula_str_01' => 'formula_result' }) }
    let(:custom_field_hash) { { 'cf_formula_1' => nil, 'cf_text_1' => 'hello' } }

    before do
      allow(task_instance).to receive(:custom_fields?).and_return(true)
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data_double)
      allow(task_instance).to receive(:custom_field).and_return(custom_field_hash)
      allow(task_instance).to receive(:compute_field_values).with(text_field, 'hello', false, true).and_return('hello')
    end

    it 'populates formula field value from itil_task_additional_data.formulas' do
      result = task_instance.custom_field_simple_hash

      expect(result['cf_formula_1']).to eq('formula_result')
    end

    it 'populates non-formula field value via compute_field_values' do
      result = task_instance.custom_field_simple_hash

      expect(result['cf_text_1']).to eq('hello')
    end
  end

  # ---------------------------------------------------------------------------
  # collect_formula_field_changes — after-save central/model change tracking
  # ---------------------------------------------------------------------------

  describe '#collect_formula_field_changes' do
    let(:task_instance) do
      task = Itil::ItTask.new
      allow(task).to receive(:custom_fields?).and_return(true)
      task
    end

    let(:formula_field) do
      double('formula_field',
        name: 'cf_formula_1', column_name: 'gf_formula_str_01', label: 'Formula 1',
        formula_field?: true, type: 'custom_text', field_type: 'custom_text',
        date_only?: false, lookup_field?: false, multi_lookup_field?: false,
        attachment_field?: false, field_options: { 'formula' => 'true' })
    end

    let(:custom_form) { double('custom_form', custom_fields: [formula_field], id: 1) }

    before do
      allow(task_instance).to receive(:custom_fields?).and_return(true)
      allow(task_instance).to receive(:custom_form).and_return(custom_form)
      task_instance.instance_variable_set(:@model_changes, {})
      task_instance.instance_variable_set(:@central_changes, {})
      task_instance.instance_variable_set(:@task_changes_for_workflow, {})
    end

    context 'when itil_task_additional_data has formula previous_changes' do
      let(:additional_data) do
        double('additional_data', previous_changes: {
          formulas: [
            { 'gf_formula_str_01' => 'old_val' },
            { 'gf_formula_str_01' => 'new_val' }
          ]
        })
      end

      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data) }

      it 'merges formula changes into @model_changes' do
        task_instance.send(:collect_formula_field_changes)

        model_changes = task_instance.instance_variable_get(:@model_changes)
        # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
        expect(model_changes[:gf_formula_str_01]).to eq(%w[old_val new_val])
        # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
      end

      it 'pushes formula entry with FORMULA_FIELD_FLAG into @central_changes[:custom_fields]' do
        task_instance.send(:collect_formula_field_changes)

        central = task_instance.instance_variable_get(:@central_changes)
        expect(central[:custom_fields]).to be_present
        entry = central[:custom_fields].first
        expect(entry[:name]).to eq('Formula 1')
        expect(entry[:field_name]).to eq('cf_formula_1')
        expect(entry[::Enrichment::Constant::FORMULA_FIELD_FLAG]).to be true
        expect(entry[:value].last).to eq('new_val')
      end
    end

    context 'when itil_task_additional_data has no formula changes' do
      let(:additional_data) { double('additional_data', previous_changes: {}) }

      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data) }

      it 'does not modify @model_changes or @central_changes' do
        task_instance.send(:collect_formula_field_changes)

        expect(task_instance.instance_variable_get(:@model_changes)).to eq({})
        expect(task_instance.instance_variable_get(:@central_changes)).to eq({})
      end
    end

    context 'when itil_task_additional_data is nil' do
      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(nil) }

      it 'does not raise and leaves changes empty' do
        expect { task_instance.send(:collect_formula_field_changes) }.not_to raise_error

        expect(task_instance.instance_variable_get(:@model_changes)).to eq({})
      end
    end

    context 'when formula value is nil (evalserv failure)' do
      let(:additional_data) do
        double('additional_data', previous_changes: {
          formulas: [{ 'gf_formula_str_01' => 'old' }, { 'gf_formula_str_01' => nil }]
        })
      end

      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data) }

      it 'uses NONE constant for nil formula value in central changes' do
        task_instance.send(:collect_formula_field_changes)

        central = task_instance.instance_variable_get(:@central_changes)
        entry = central[:custom_fields].first
        expect(entry[:value].last).to eq(Enrichment::Constant::NONE)
      end
    end

    context 'when @central_changes[:custom_fields] already exists' do
      let(:additional_data) do
        double('additional_data', previous_changes: {
          formulas: [{ 'gf_formula_str_01' => nil }, { 'gf_formula_str_01' => 'new' }]
        })
      end

      before do
        allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data)
        task_instance.instance_variable_set(:@central_changes, { custom_fields: [{ name: 'existing' }] })
      end

      it 'appends to existing custom_fields array without overwriting' do
        task_instance.send(:collect_formula_field_changes)

        central = task_instance.instance_variable_get(:@central_changes)
        expect(central[:custom_fields].size).to eq(2)
        expect(central[:custom_fields].first[:name]).to eq('existing')
        expect(central[:custom_fields].last[:name]).to eq('Formula 1')
      end
    end

    context 'when formula column_name does not map to any known field' do
      let(:additional_data) do
        double('additional_data', previous_changes: {
          formulas: [{ 'gf_formula_str_99' => nil }, { 'gf_formula_str_99' => 'orphaned' }]
        })
      end

      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data) }

      it 'skips unrecognized column names without error' do
        task_instance.send(:collect_formula_field_changes)

        model_changes = task_instance.instance_variable_get(:@model_changes)
        central = task_instance.instance_variable_get(:@central_changes)
        # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
        expect(model_changes).to have_key(:gf_formula_str_99)
        # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
        expect(central[:custom_fields]).to be_empty
      end
    end

    context 'when va_action thread variable is set' do
      let(:additional_data) do
        double('additional_data', previous_changes: {
          formulas: [
            { 'gf_formula_str_01' => 'old' },
            { 'gf_formula_str_01' => 'new' }
          ]
        })
      end

      before { allow(task_instance).to receive(:itil_task_additional_data).and_return(additional_data) }

      it 'populates @task_changes_for_workflow' do
        thread_key = :"va_action_#{task_instance.id}_#{Account.current.id}"
        Thread.current[thread_key] = true

        task_instance.send(:collect_formula_field_changes)

        workflow = task_instance.instance_variable_get(:@task_changes_for_workflow)
        expect(workflow['cf_formula_1']).to eq([Enrichment::Constant::DONT_CARE_VALUE, 'new'])
      ensure
        Thread.current[thread_key] = nil
      end
    end
  end

  describe '#unset_business_agent' do
    let(:ticket) { create_ticket }
    let(:group) { create_group(@account) }
    let(:business_agent) do
      add_test_agent(@account, {
        role: @account.roles.find_by(name: 'Business Agent')&.id || @account.roles.find_by(name: 'IT Agent')&.id,
        license_type: Agent.license_types['business_agent']
      })
    end

    before do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
    end

    context 'when task is a journey task' do
      it 'should NOT nullify owner_id even if owner is a business agent' do
        task = Itil::ItTask.new(
          title: 'Journey Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          account_id: @account.id,
          user_id: @agent.id,
          owner_id: business_agent.id
        )

        task.send(:unset_business_agent)

        expect(task.owner_id).to eq(business_agent.id)
      end
    end

    context 'when task is a ticket task' do
      context 'in a non-business workspace' do
        before do
          allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(false)
        end

        it 'should nullify owner_id if owner is a business agent' do
          task = Itil::ItTask.new(
            title: 'Ticket Task',
            taskable_type: 'Helpdesk::Ticket',
            taskable_id: ticket.id,
            account_id: @account.id,
            user_id: @agent.id,
            owner_id: business_agent.id,
            workspace_id: Workspace.current&.id
          )
          allow(task).to receive(:responder).and_return(business_agent)

          task.send(:unset_business_agent)

          expect(task.owner_id).to be_nil
        end
      end

      context 'in a business workspace' do
        before do
          allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(true)
        end

        it 'should NOT nullify owner_id even if owner is a business agent' do
          task = Itil::ItTask.new(
            title: 'Ticket Task',
            taskable_type: 'Helpdesk::Ticket',
            taskable_id: ticket.id,
            account_id: @account.id,
            user_id: @agent.id,
            owner_id: business_agent.id,
            workspace_id: Workspace.current&.id
          )
          allow(task).to receive(:responder).and_return(business_agent)

          task.send(:unset_business_agent)

          expect(task.owner_id).to eq(business_agent.id)
        end
      end
    end

    context 'when task is a problem/change/release task' do
      context 'in a non-business workspace' do
        before do
          allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(false)
        end

        it 'should nullify owner_id for problem task if owner is a business agent' do
          problem = create_problem
          task = Itil::ItTask.new(
            title: 'Problem Task',
            taskable_type: 'Itil::Problem',
            taskable_id: problem.id,
            account_id: @account.id,
            user_id: @agent.id,
            owner_id: business_agent.id,
            workspace_id: Workspace.current&.id
          )
          allow(task).to receive(:responder).and_return(business_agent)

          task.send(:unset_business_agent)

          expect(task.owner_id).to be_nil
        end
      end

      context 'in a business workspace' do
        before do
          allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(true)
        end

        it 'should still nullify owner_id for problem task even in business workspace (not a ticket task)' do
          problem = create_problem
          task = Itil::ItTask.new(
            title: 'Problem Task',
            taskable_type: 'Itil::Problem',
            taskable_id: problem.id,
            account_id: @account.id,
            user_id: @agent.id,
            owner_id: business_agent.id,
            workspace_id: Workspace.current&.id
          )
          allow(task).to receive(:responder).and_return(business_agent)

          task.send(:unset_business_agent)

          # Should nullify because it's NOT a ticket task (check_ticket_task_type returns false)
          # The business workspace exception only applies to Ticket tasks
          expect(task.owner_id).to be_nil
        end
      end
    end
  end
end

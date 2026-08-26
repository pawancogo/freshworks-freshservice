# frozen_string_literal: true
require 'spec_helper'
require './components/change/spec/helpers/change/change_window_test_helper.rb'

describe 'Integrations::OfficeCalendar' do
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include(::Change::ChangeWindowsTestHelper)
  setup :activate_authlogic

  before do
    log_in(@agent)
    @portal = @account.main_portal
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
  end

  describe 'task office_calendar integration calendar actions (create, update, delete)' do
    before do
      @account.enable_calendar_integration!
      @account.reload
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: itsm_office_config_params }
                                       )
      @office_app.save
    end

    it 'Should create task calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time, description: 'test description' })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should not create task calendar event when there is no owner' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: 1234, # random user_id
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time, description: 'test description' })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
      end
    end

    it 'Should create task calendar event with description' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update task calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should delete task calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should delete change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        # Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should delete release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should not create release calendar event with end_date lesser than current time' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.yesterday).to_time, planned_end_date: (Time.zone.yesterday + 15.minutes).to_time })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count)
      end
    end

    it 'Should assign current owner_id to previous_owner_id when object is not Helpdesk::Ticket and owner has not changed' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_release({ owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        obj.instance_variable_set(:@model_changes, nil)
        allow(Account.current).to receive(:installed_apps_from_cache).and_return({ office365: @office_app })
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect_any_instance_of(Itil::Integrations::OfficeCalendar).to receive(:update).with(hash_including(previous_owner_id: obj.owner_id))
        obj.update!(planned_end_date: Time.zone.now + 3.days)
      end
    end

    it 'Should assign previous owners id to previous_owner_id when object is not Helpdesk::Ticket and owner has changed' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        reassign_agent = add_test_agent(@account)
        obj = create_release({ owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        obj.instance_variable_set(:@model_changes, nil)
        allow(Account.current).to receive(:installed_apps_from_cache).and_return({ office365: @office_app })
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect_any_instance_of(Itil::Integrations::OfficeCalendar).to receive(:update).with(hash_including(previous_owner_id: @agent.id))
        obj.update!(responder_id: reassign_agent.id)
      end
    end

    after do
      @account.clear_calendar_integration!
    end
  end

  describe 'ticket problem task office_calendar integration calendar actions when wlm is disabled (create, update, delete)' do
    before do
      @account.enable_calendar_integration!
      @account.reload
      allow(Account.current).to receive(:workload_management_enabled?).and_return(false)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: itsm_office_config_params }
                                       )
      @office_app.save
    end

    it 'Should use due date for calendar_event_start for task object when creating calendar event' do
      parent_ticket = create_ticket
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_ticket.display_id, due_date: 2.days.from_now })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(obj.calendar_event_start).to eq(obj.due_date)
      end
    end

    it 'Should not create calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_ticket
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count)
      end
    end

    it 'Should not update calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open')})
        obj.update!(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count)
      end
    end

    it 'Should not create calendar event for problem object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_problem
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count)
      end
    end
  end

  describe 'ticket task office_calendar integration calendar actions when wlm enabled (create, update, delete)' do
    before do
      @account.enable_calendar_integration!
      @account.reload
      allow(Account.current).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: itsm_office_config_params(use_wlm_dates: true) }
                                       )
      @office_app.save
    end

    it 'Should update task calendar event when task status is set to resolved' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        obj.update!(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({ previous_owner_id: obj.owner_id, dismiss_reminder: true })
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update ticket calendar event when ticket is resolved' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        obj.update!(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        call.update({ previous_owner_id: obj.responder_id, dismiss_reminder: true })
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should delete ticket calendar event when ticket is deleted' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        allow(Account.current).to receive(:installed_apps_from_cache).and_return({ office365: @office_app })
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        obj.update!(deleted: true)
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should assign current responder_id to previous_owner_id when object is Helpdesk::Ticket and owner has not changed' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        obj.instance_variable_set(:@model_changes, nil)
        allow(Account.current).to receive(:installed_apps_from_cache).and_return({ office365: @office_app })
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect_any_instance_of(Itil::Integrations::OfficeCalendar).to receive(:update).with(hash_including(previous_owner_id: obj.responder_id))
        obj.update!(planned_end_date: Time.zone.now + 3.days)
      end
    end

    it 'Should assign previous responder_id to previous_owner_id when object is Helpdesk::Ticket and owner has changed' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        reassign_agent = add_test_agent(@account)
        obj = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        obj.instance_variable_set(:@model_changes, nil)
        allow(Account.current).to receive(:installed_apps_from_cache).and_return({ office365: @office_app })
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect_any_instance_of(Itil::Integrations::OfficeCalendar).to receive(:update).with(hash_including(previous_owner_id: @agent.id))
        obj.update!(responder_id: reassign_agent.id)
      end
    end

    it 'should not create calendar event for task object when planned_start_date is not present' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        obj = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: nil, planned_end_date: nil })
        call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count)
      end
    end

    after do
      @account.clear_calendar_integration!
    end
  end

  describe 'cab_meeting office_calendar integration calendar' do
    before do
      @account.enable_calendar_integration!
      @account.reload
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: itsm_office_config_params }
                                       )
      @office_app.save
    end

    it 'Should update cab_meeting calendar event and call build_office_payload from CabOfficeCalendar' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        obj = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
        # call = Itil::Integrations::OfficeCalendar.new(obj, @office_app)
        call = Itil::Integrations::CabOfficeCalendar.new(obj, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(obj, @account))
        expect_any_instance_of(Itil::Integrations::CabOfficeCalendar).to receive(:build_office_payload).and_call_original
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should call build_office_payload from cab_office_calendar for ChangeWindow objects' do
      obj = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
      allow_any_instance_of(Itil::Integrations::CabOfficeCalendar).to receive(:build_office_payload).and_call_original
      allow_any_instance_of(Itil::Integrations::CabOfficeCalendar).to receive(:get_attendees_email).and_return(['dummy1@example.com', 'dummy2@example.com'])
      call = Itil::Integrations::CabOfficeCalendar.new(obj, @office_app)
      payload = call.send(:build_office_payload)
      expect(payload[:subject]).to eq('Test Subject')
      expect(payload[:attendee]).to eq(['dummy1@example.com', 'dummy2@example.com'])
    end
  end

  describe 'office_calendar integration calendar actions when account is msp (create, update, delete)', account_mode: :msp  do

    before do
      @msp_client = create_msp_client
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: msp_office_config_params }
                                       )
      @office_app.save
      @ticket = create_ticket({ responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), workspace_id: @msp_client.display_id })
    end

    it 'should create calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::OfficeCalendar.new(@ticket, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should update calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::OfficeCalendar.new(@ticket, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(@ticket, @account))
        call.update({})
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should delete calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::OfficeCalendar.new(@ticket, @office_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(@ticket, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should create calendar event for task object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket_task = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: @ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: @ticket.display_id, owner_id: @agent.id, workspace_id: @msp_client.display_id })
        call = Itil::Integrations::OfficeCalendar.new(ticket_task, @office_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::OfficeCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end
  end

  def itsm_office_config_params(use_wlm_dates = false)
    {
       'allow_task' => '1',
       'allow_changes' => '1',
       'allow_project_task' => '1',
       'cab_meetings' => '1',
       'allow_problems' => '1',
       'allow_releases' => '1',
       'allow_tickets' => '1',
       'allow_schedule_meeting' => '1',
       'use_wlm_dates' => use_wlm_dates ? '1' : '0'
    }
  end

  def msp_office_config_params
    {
       'allow_task' => '1',
       'allow_schedule_meeting' => '1',
       'allow_tickets' => '1'
    }
  end

  def resource_params(object, account)
    {
      integrated_resource: {
      installed_application_id: @office_app.id,
      account: account,
      local_integratable_id: object.id,
      local_integratable_type: object.class.name
      },
    'application_id' => @office_app.id
    }
  end

  def create_msp_client
    msp_client = Client.msp_client || Client.create!({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, template_type: Workspace::TEMPLATE_TYPE[:it], primary: false, display_id: Client::MSP_CLIENT_DISPLAY_ID, workspace_strategy_attributes: { strategy_type: WorkspaceStrategy.strategy_types[:client], meta_data: {}, location_attributes: { name: Faker::Name.name } } })
    unless msp_client.portal
      msp_client_portal = Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      WorkspaceSharedSetting.create!({account: @account, workspace: msp_client, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: msp_client_portal.id, created_by: @account.users.last.email})
    end
    msp_client
  end
end

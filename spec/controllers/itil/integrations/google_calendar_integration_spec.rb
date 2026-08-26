# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb'))

describe 'Integrations::GoogleCalendar' do
  include TicketHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include Change::ChangeWindowsTestHelper
  setup :activate_authlogic

  before do
    log_in(@agent)
    @portal = @account.main_portal
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
  end

  describe 'google_calendar integration calendar integration trigger' do
    before do
      @account.enable_calendar_integration!
      @account.reload
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @google_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'google_calendar').id,
                                         account_id: @account.id,
                                         configs: { inputs: itsm_google_config_params }
                                       )
      @google_app.save
      allow_any_instance_of(Integrations::GoogleCalendarController).to receive(:check_remote_user).and_return(true)
    end

    it 'Should create change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create change calendar event without owner id' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_change({planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        Integrations::IntegratedResource.createResource(resource_params(change, @account)).save
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.update
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should delete change calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
        Integrations::IntegratedResource.createResource(resource_params(change, @account)).save
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create a task calendar event when addtogoogle is checked and Google Calendar is integrated' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        task = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time, add_to_google: true })
        call = Itil::Integrations::GoogleCalendar.new(task, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should not create a task calendar event when addtogoogle is unchecked and Google Calendar is integrated' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        task = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time, add_to_google: false })
        call = Itil::Integrations::GoogleCalendar.new(task, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count)
      end
    end

    it 'Should set @add_to_gcal to true for ChangeWindow when add_to_gcal is true' do
      change_window = create_change_window({ type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: User.first.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: ({ add_to_gcal: true, repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) })})
      call = Itil::Integrations::GoogleCalendar.new(change_window, @google_app)
      expect(call.instance_variable_get(:@add_to_gcal)).to be true
    end

    it 'Should not create task calendar event without owner id', :sidekiq_testing_inline do
      parent_tkt = create_ticket
      expect_any_instance_of(Itil::ItTask).not_to receive(:create_calendar_event)
      create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id,
      status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
    end

    it 'Should update task calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        change = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        Integrations::IntegratedResource.createResource(resource_params(change, @account)).save
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.update
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update task calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        parent_tkt = create_ticket
        change = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: parent_tkt.id, owner_id: @agent.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: parent_tkt.display_id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        Integrations::IntegratedResource.createResource(resource_params(change, @account)).save
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should create release calendar event without owner' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_release({ planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.update
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'Should update release calendar event' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        change = create_release({ owner_id: @agent.id, planned_start_date: (Time.zone.today).to_time, planned_end_date: (Time.zone.today + 1.week).to_time })
        call = Itil::Integrations::GoogleCalendar.new(change, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(change, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should call google_calendar_params from cab_google_calendar for ChangeWindow objects' do
      change_window = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
      allow_any_instance_of(Itil::Integrations::CabGoogleCalendar).to receive(:get_attendees_email).and_return(['dummy1@example.com', 'dummy2@example.com'])
      call = Itil::Integrations::CabGoogleCalendar.new(change_window, @google_app)
      payload = call.send(:google_calendar_params)
      expect(payload[:title]).to include(change_window.change_event.reminder_info['meeting_reminder']['subject'])
      expect(payload[:start_date]).to eq(Time.zone.parse(change_window.start_time.to_s).to_datetime.rfc3339)
      expect(payload[:end_date]).to eq(Time.zone.parse(change_window.end_time.to_s).to_datetime.rfc3339)
      expect(payload[:attendee]).to eq([{ email: 'dummy1@example.com' }, { email: 'dummy2@example.com' }])
    end

    after do
      @account.clear_calendar_integration!
    end
  end

  describe 'google_calendar integration calendar actions when account is msp (create, update, delete)', account_mode: :msp  do
    before do
      @msp_client = create_msp_client
      @google_app = FactoryBot.build(
                                        :installed_application,
                                        application_id: Integrations::Application.find_by(name: 'google_calendar').id,
                                        account_id: @account.id,
                                        configs: { inputs: msp_google_config_params }
                                      )
      @google_app.save
      @ticket = create_ticket({responder_id: @agent.id, status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), workspace_id: @msp_client.display_id})
    end

    it 'should create calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::GoogleCalendar.new(@ticket, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should update calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::GoogleCalendar.new(@ticket, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(@ticket, @account))
        call.update
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should delete calendar event for ticket object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        call = Itil::Integrations::GoogleCalendar.new(@ticket, @google_app)
        call.resource = Integrations::IntegratedResource.createResource(resource_params(@ticket, @account))
        call.delete
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end

    it 'should create calendar event for task object' do
      prev_count = 0
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket_task = create_task({taskable_type: 'Helpdesk::Ticket', taskable_id: @ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: @ticket.display_id, owner_id: @agent.id, add_to_google: true, workspace_id: @msp_client.display_id })
        call = Itil::Integrations::GoogleCalendar.new(ticket_task, @google_app)
        call.create
        expect(Integrations::OperationsHandlerWorker::GoogleCalendar.jobs.size).to be_eql(prev_count + 1)
      end
    end
  end

  def itsm_google_config_params
    {
       'allow_task' => '1',
       'allow_changes' => '1',
       'allow_project_task' => '1',
       'cab_meetings' => '1',
       'allow_problems' => '1',
       'allow_releases' => '1',
       'allow_tickets' => '1',
       'use_wlm_dates' => '0'
     }
  end

  def msp_google_config_params
    {
       'allow_task' => '1',
       'allow_tickets' => '1'
    }
  end

  def resource_params(object, account)
    {
      integrated_resource: {
      installed_application_id: @google_app.id,
      account: account,
      local_integratable_id: object.id,
      local_integratable_type: object.class.name
      },
    'application_id' => @google_app.id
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

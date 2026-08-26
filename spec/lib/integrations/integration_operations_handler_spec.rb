# frozen_string_literal: true
require 'spec_helper'
require './components/change/spec/helpers/change/change_window_test_helper.rb'

RSpec.describe Integrations::IntegrationOperationsHandler do
  include Itil::ChangeHelper
  include(::Change::ChangeWindowsTestHelper)

  let(:handler) { Integrations::IntegrationOperationsHandler.new }
  before do
    @account.enable_calendar_integration!
    @account.reload
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  end

  describe '#get_user_credential' do
    before do
      @office_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'office365').id,
                                         account_id: @account.id,
                                         configs: { inputs: office_config_params }
                                       )
      @office_app.save
      @google_app = FactoryBot.build(
                                         :installed_application,
                                         application_id: Integrations::Application.find_by(name: 'google_calendar').id,
                                         account_id: @account.id,
                                         configs: { inputs: google_config_params }
                                       )
      @google_app.save
      handler.instance_variable_set(:@payload, {})
      Integrations::UserCredential.add_or_update(@office_app, @agent.id, { username: 'test' , password: 'test' })
      Integrations::UserCredential.add_or_update(@google_app, @agent.id, { username: 'testtest' , password: 'testtest' })
    end

    it 'returns user credential for the given agent_id' do
      allow(handler).to receive(:get_user_credential).and_call_original
      credential = handler.send(:get_user_credential, @office_app, @agent.id)
      expect(credential).not_to be_nil
    end

    it 'returns the first user credential if not an Office 365 app' do
      allow(handler).to receive(:get_user_credential).and_call_original
      credential = handler.send(:get_user_credential, @google_app)
      expect(credential).not_to be_nil
    end

    it 'returns nil if it is an Office 365 app' do
      allow(handler).to receive(:get_user_credential).and_call_original
      credential = handler.send(:get_user_credential, @office_app)
      expect(credential).to be_nil
    end
  end

  describe '#office_calendar' do
    before do
      @office_app = FactoryBot.build(
                                       :installed_application,
                                       application_id: Integrations::Application.find_by(name: 'office365').id,
                                       account_id: @account.id,
                                       configs: { inputs: office_config_params }
                                     )
      @office_app.save
      allow(Account.current).to receive(:load_installed_app).and_return(@office_app)
    end

    it 'create action - should destroy integrated resource when cab_meeting is false and completed is true' do
      change_object = create_change({owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)})
      resource = Integrations::IntegratedResource.createResource(resource_params(change_object, @office_app))
      options = build_office_options_hash(change_object, 'create')
      allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
      allow(handler).to receive(:office_calendar).and_call_original
      expect(resource).to receive(:destroy)
      handler.send(:office_calendar, options.merge!({completed: true}))
    end

    it 'create action - should destroy integrated resource when end_time is less than current time' do
      change_object = create_change({owner_id: @agent.id, status: Itil::ChangeConstants::OPEN, planned_start_date: (Time.zone.now - 3.days), planned_end_date: (Time.zone.now - 2.days)})
      resource = Integrations::IntegratedResource.createResource(resource_params(change_object, @office_app))
      options = build_office_options_hash(change_object, 'create')
      allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
      allow(handler).to receive(:office_calendar).and_call_original
      expect(resource).to receive(:destroy)
      handler.send(:office_calendar, options)
    end

    context 'perform_operation' do
      let(:change_object) { create_change({owner_id: @agent.id, status: Itil::ChangeConstants::OPEN, planned_start_date: (Time.zone.now), planned_end_date: (Time.zone.now + 2.days)}) }
      let(:change_object_integrated_resource) { Integrations::IntegratedResource.createResource(resource_params(change_object, @office_app)) }

      before do
        allow(Account.current).to receive(:load_installed_app).and_return(@office_app)
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(change_object_integrated_resource)
        allow(handler).to receive(:office_calendar).and_call_original
      end

      it 'create action - should call perform_operation when completed is false and end_time is greater than current time' do
        options = build_office_options_hash(change_object, 'create')
        expect(handler).to receive(:perform_operation).once
        handler.send(:office_calendar, options)
      end

      it 'create action - should not call perform_operation when end_time is less than current time' do
        change_object[:planned_end_date] = (Time.zone.now - 2.days)
        options = build_office_options_hash(change_object, 'create')
        expect(handler).to_not receive(:perform_operation)
        handler.send(:office_calendar, options)
      end

      it 'create action - should not call perform_operation when completed is true' do
        options = build_office_options_hash(change_object, 'create')
        options[:completed] = true
        expect(handler).to_not receive(:perform_operation)
        handler.send(:office_calendar, options)
      end

      it 'create action - should call perform_operation and not destroy integrated resource when cab_meeting is true and owner is not updated' do
        change_window = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
        resource = Integrations::IntegratedResource.createResource(resource_params(change_window, @office_app))
        options = build_office_options_hash(change_window, 'create')
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect(handler).to receive(:perform_operation).once
        expect(resource).not_to receive(:destroy)
        handler.send(:office_calendar, options)
      end

      it 'create action - should call perform_operation when cab_meeting is true and owner is updated' do
        change_window = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
        resource = Integrations::IntegratedResource.createResource(resource_params(change_window, @office_app))
        options = build_office_options_hash(change_window, 'create')
        options[:integration_options][:previous_owner_id] = @agent.id + 1
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect(handler).to receive(:perform_operation).twice
        handler.send(:office_calendar, options)
      end

      it 'update action - should call perform_operation when cab_meeting' do
        change_window = create_change_window(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), additional_info: { add_to_gcal: false }, reminder_info: { meeting_reminder: { subject: 'Test Subject', description: 'Test Description'}, agenda_reminder: {} }, cab_agenda: [])
        resource = Integrations::IntegratedResource.createResource(resource_params(change_window, @office_app))
        options = build_office_options_hash(change_window, 'update')
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(resource)
        expect(handler).to receive(:perform_operation).once
        handler.send(:office_calendar, options)
      end

      it 'update action - should call perform_operation when event_owner matches owner_id' do
        options = build_office_options_hash(change_object, 'update')
        expect(handler).to receive(:perform_operation).once
        handler.send(:office_calendar, options)
      end

      it 'update action - should not call perform_operation when event_owner does not match owner_id and not cab meeting' do
        change_object_integrated_resource.config_data[:event_owner] = @agent.id + 1
        options = build_office_options_hash(change_object, 'update')
        expect(handler).not_to receive(:perform_operation)
        handler.send(:office_calendar, options)
      end

      it 'delete action - should call perform_operation and destroy integrated resource for change object' do
        options = build_office_options_hash(change_object, 'delete')
        expect(handler).to receive(:perform_operation).once
        expect(change_object_integrated_resource).to receive(:destroy)
        handler.send(:office_calendar, options)
      end
    end

  end

  describe '#google_calendar' do
    context 'perform_operation' do
      let(:installed_app) { FactoryBot.build(:installed_application, application_id: Integrations::Application.find_by(name: 'google_calendar').id, account_id: @account.id, configs: { inputs: google_config_params }) }
      let(:change_object) { create_change({owner_id: @agent.id, status: Itil::ChangeConstants::OPEN, planned_start_date: (Time.zone.now), planned_end_date: (Time.zone.now + 2.days)}) }
      let(:integrated_resource) { Integrations::IntegratedResource.createResource(resource_params(change_object, installed_app)) }

      before do
        allow(Account.current).to receive(:load_installed_app).and_return(installed_app)
        allow(handler).to receive(:google_calendar).and_call_original
        allow(Integrations::IntegratedResource).to receive(:find_by).and_return(integrated_resource)
      end

      it 'create action - should call perform operation' do
        options = build_google_options_hash(change_object, 'create', integrated_resource)
        expect(handler).to receive(:perform_operation).once
        handler.send(:google_calendar, options)
      end

      it 'update action - should call perform operation' do
        options = build_google_options_hash(change_object, 'update', integrated_resource)
        expect(handler).to receive(:perform_operation).once
        handler.send(:google_calendar, options)
      end

      it 'delete action - should call perform operation' do
        options = build_google_options_hash(change_object, 'delete', integrated_resource)
        expect(handler).to receive(:perform_operation).once
        handler.send(:google_calendar, options)
      end
    end
  end

  describe '#perform_operation' do
    let(:service_class) { IntegrationServices::Services::GoogleCalendarService }
    let(:installed_app) { FactoryBot.build(:installed_application, application_id: Integrations::Application.find_by(name: 'google_calendar').id, account_id: @account.id, configs: { inputs: google_config_params }) }

    before do
      change_object = create_change({owner_id: @agent.id, status: Itil::ChangeConstants::OPEN, planned_start_date: (Time.zone.now), planned_end_date: (Time.zone.now + 2.days)})
      @integrated_resource = Integrations::IntegratedResource.createResource(resource_params(change_object, installed_app))
      handler.instance_variable_set(:@payload, { integrated_resource: @integrated_resource })
      Integrations::UserCredential.add_or_update(installed_app, @agent.id, { username: 'testtest' , password: 'testtest' })
    end

    context 'when user credential exists' do
      it 'calls the service object with the correct action' do
        allow(service_class).to receive(:new).and_call_original
        handler.send(:perform_operation, installed_app, @agent.id, service_class, 'create')
        expect(service_class).to have_received(:new)
      end
    end

    context 'when user credential does not exist' do
      before do
        allow(handler).to receive(:get_user_credential).and_return(nil)
      end

      it 'destroys the integrated resource if action is not delete' do
        expect(@integrated_resource).to receive(:destroy)
        handler.send(:perform_operation, installed_app, @agent.id, service_class, 'create')
      end

      it 'does not destroy the integrated resource if action is delete' do
        expect(@integrated_resource).not_to receive(:destroy)
        handler.send(:perform_operation, installed_app, @agent.id, service_class, 'delete')
      end
    end
  end

  def office_config_params
    {
       'allow_task' => '1',
       'allow_changes' => '1',
       'allow_project_task' => '1',
       'cab_meetings' => '1',
       'allow_problems' => '1',
       'allow_releases' => '1',
       'allow_tickets' => '1',
       'allow_schedule_meeting' => '1',
       'use_wlm_dates' => '0'
    }
  end

  def google_config_params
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

  def resource_params(object, app)
    {
      integrated_resource: {
        installed_application_id: app.id,
        account: @account,
        local_integratable_id: object.id,
        local_integratable_type: object.class.name,
        config_data: {
          event_owner: @agent.id
        }
      },
    'application_id' => app.id
    }
  end

  def build_google_options_hash(object, action = 'create', resource)
    {
      action: action,
      resource_id: resource.id,
      owner_id: @agent.id,
      params: {
        account_id: @account.id,
        object_id: object.id,
        operation_name: 'google_calendar'
      }
    }
  end

  # expected actions = create, update, delete
  def build_office_options_hash(object, action = 'create')
    {
      action: action,
      owner_id: @agent.id,
      object: object,
      integration_options: {},
      payload: build_office_test_payload(object)
    }
  end

  def build_office_test_payload(object)
    if object.is_a?(Itil::ChangeWindow)
      build_cab_meeting_payload(object)
    else
      {
        subject: (object.status_name + " - ") << object.subject,
        start_time: object.planned_start_date.utc.iso8601,
        end_time: object.planned_end_date.utc.iso8601
      }.transform_keys(&:to_s)
    end
  end

  def build_cab_meeting_payload(object)
    {
      type: "cab_meeting",
      start_time: object.start_time.utc.iso8601,
      end_time: object.end_time.utc.iso8601,
      attendee: ['test1@email.com', 'test2@email.com'],
      subject: object.change_event.reminder_info["meeting_reminder"]["subject"]
    }.transform_keys(&:to_s)
  end
end

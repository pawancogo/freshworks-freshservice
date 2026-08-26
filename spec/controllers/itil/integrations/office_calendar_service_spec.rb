# frozen_string_literal: true

RSpec.describe IntegrationServices::Services::OfficeCalendarService, type: :service do
  setup :activate_authlogic

  let(:installed_app) { FactoryBot.build(:installed_application, application_id: Integrations::Application.find_by(name: 'office365').id, account_id: @account.id, configs: { inputs: office_config_params }) }
  let(:user_credentials) { FactoryBot.build(:integration_user_credential, account_id: @account.id, user_id: @agent.id, installed_application_id: installed_app.id, auth_info: { username: 'v+01@freshdesk.com', password: 'VGVzdGluZ0AxMjM=' }) }
  let(:integrated_resource) { FactoryBot.build(:integrated_resource, installed_application_id: installed_app.id, account_id: @account.id, local_integratable_id: '1', local_integratable_type: 'Itil::Change') }

  before do
    log_in(@agent)
    installed_app_instance = installed_app
    allow(installed_app_instance).to receive(:marketplace_app_create).and_return(:true)
    allow(installed_app_instance).to receive(:marketplace_app_update).and_return(:true)
    allow(installed_app_instance).to receive(:marketplace_app_delete).and_return(:true)
  end

  before(:each) do
    @payload = build_payload
    @service = IntegrationServices::Services::OfficeCalendarService.new(installed_app, @payload, {user_credential: user_credentials})
    @service.instance_variable_set(:@payload, @payload)
  end

  it 'checking title' do
    expect(IntegrationServices::Services::OfficeCalendarService.title).to eq('office_calendar')
  end

  context 'receive_create' do
    it 'receives create and successfully creates an event' do
      @payload[:integration_options] = { previous_owner_id: @agent.id + 1 }
      stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events')
        .to_return(status: 201, body: { 'id' => 'ABCD1234' }.to_json, headers: { 'Content-Type' => 'application/json' })
      allow(integrated_resource).to receive(:save!).and_return(true)
      result = @service.receive_create
      expect(result[:error]).to be false
      expect(result[:event]['id']).to eq('ABCD1234')
    end

    it 'handles error during create and destroys integrated resource' do
      stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events')
        .to_return(status: 401, body: { 'error':{'code':'InvalidAuthenticationToken', 'message':'Lifetime validation failed, the token is expired.'}}.to_json, headers: { 'Content-Type' => 'application/json' })
      expect(@payload[:integrated_resource]).to receive(:destroy)
      result = @service.receive_create
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('Microsoft Office365 Calendar responded with an error')
    end
  end

  context 'receive_update' do
    it 'calls update_event when dismiss_reminder is not true' do
      @payload[:integration_options] = { previous_owner_id: @agent.id + 1 }
      stub_request(:patch, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 200, body: { isReminderOn: false }.to_json, headers: { 'Content-Type' => 'application/json' })
      result = @service.receive_update
      expect(result[:error]).to be false
      expect(result['isReminderOn']).to eq(false)
    end

    it 'calls update_event when dismiss_reminder is true' do
      @payload[:integration_options] = { dismiss_reminder: true }
      stub_request(:patch, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 200, body: { isReminderOn: true }.to_json, headers: { 'Content-Type' => 'application/json' })
      result = @service.receive_update
      expect(result[:error]).to be false
      expect(result['isReminderOn']).to eq(true)
    end

    it 'handles error during update' do
      stub_request(:patch, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 401, body: { 'error':{'code':'InvalidAuthenticationToken', 'message':'Lifetime validation failed, the token is expired.'}}.to_json, headers: { 'Content-Type' => 'application/json' })
      result = @service.receive_update
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('Microsoft Office365 Calendar responded with an error')
    end
  end

  context 'receive_delete' do
    it 'calls delete_event when remote_id is provided in integration_options' do
      @payload[:integration_options] = { remote_id: 'ABCD1234' }
      stub_request(:delete, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integration_options][:remote_id]}").to_return(status: 204, body: '', headers: {})
      result = @service.receive_delete
      expect(result[:error]).to be nil
    end

    it 'calls delete_event using integrated_resource remote_integratable_id when remote_id is not provided' do
      stub_request(:delete, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 204, body: '', headers: {})
      result = @service.receive_delete
      expect(result[:error]).to be nil
    end

    it 'handles error during delete when remote_id is provided' do
      @payload[:integration_options] = { remote_id: 'ABCD1234' }
      stub_request(:delete, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integration_options][:remote_id]}")
        .to_return(status: 401, body: { 'error':{'code':'InvalidAuthenticationToken', 'message':'Lifetime validation failed, the token is expired.'}}.to_json, headers: { 'Content-Type' => 'application/json' })
      result = @service.receive_delete
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('Microsoft Office365 Calendar responded with an error')
    end

    it 'does not call delete_event if remote_id and remote_integratable_id are both not present' do
      integrated_resource.remote_integratable_id = nil
      expect(IntegrationServices::Services::OfficeCalendar::OperationsResource).not_to receive(:delete_event)
      @service.receive_delete
    end
  end

  context 'receive_fetch_meeting' do
    it 'calls receive_fetch_meeting' do
      stub_request(:get, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 200, body: {
          'id' => @payload[:integrated_resource].remote_integratable_id,
          'subject' => 'New Product Regulations Touchpoint',
          'start' => {
            'dateTime' => '2014-11-03T17:00:00.0000000',
            'timeZone' => 'UTC'
          },
          'end' => {
            'dateTime' => '2014-11-03T17:30:00.0000000',
            'timeZone' => 'UTC'
          }
        }.to_json, headers: { 'Content-Type' => 'application/json'})
      result = @service.receive_fetch_meeting
      expect(result[:error]).to be false
      expect(result[:meeting]['id']).to eq(@payload[:integrated_resource].remote_integratable_id)
      expect(result[:meeting]['subject']).to eq('New Product Regulations Touchpoint')
    end

    it 'handles error when fetching a meeting' do
      stub_request(:get, "https://graph.microsoft.com/v1.0/me/events/#{@payload[:integrated_resource].remote_integratable_id}")
        .to_return(status: 404, body: { 'error': { 'code': 'ErrorItemNotFound', 'message': 'The specified object was not found in the store.' } }.to_json, headers: { 'Content-Type' => 'application/json' })
      result = @service.receive_fetch_meeting
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('The specified object was not found in the store.')
    end
  end

  context 'handle_error' do
    let(:remote_error) { IntegrationServices::Services::OfficeCalendar::OfficeCalendarResource::RemoteError.new('The specified object was not found in the store.', '404') }

    it 'destroys integrated resource when action is not delete and error is 404' do
      allow(@payload[:integrated_resource]).to receive(:destroy)
      result = @service.send(:handle_error, remote_error)
      expect(@payload[:integrated_resource]).to have_received(:destroy)
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('The specified object was not found in the store.')
    end

    it 'does not destroy integrated resource when action is delete and error is 404' do
      allow(@payload[:integrated_resource]).to receive(:destroy)
      result = @service.send(:handle_error, remote_error, :delete)
      expect(@payload[:integrated_resource]).not_to have_received(:destroy)
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('The specified object was not found in the store.')
    end

    it 'calls receive_create when action is update and end_time is in the future' do
      @payload[:end_time] = Time.zone.now + 1.day
      allow(@service).to receive(:receive_create)
      result = @service.send(:handle_error, remote_error, :update)
      expect(@service).to have_received(:receive_create)
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('The specified object was not found in the store.')
    end

    it 'does not call receive_create when action is update and end_time is in the past' do
      @payload[:end_time] = Time.zone.now - 1.day
      allow(@service).to receive(:receive_create)
      result = @service.send(:handle_error, remote_error, :update)
      expect(@service).not_to have_received(:receive_create)
      expect(result[:error]).to be true
      expect(result[:error_message]).to eq('The specified object was not found in the store.')
    end
  end

  def build_payload(overrides = {})
    {
      subject: 'Open - aliquam est sit quisquam deleniti aliquid et illum quis voluptatem',
      start_time: DateTime.parse('Sun, 11 May 2025 11:01:29 +0000'),
      end_time: DateTime.parse('Tue, 13 May 2025 11:01:29 +0000'),
      time_zone: 'UTC',
      integrated_resource: integrated_resource,
      integration_options: {}.merge(overrides)
    }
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
end

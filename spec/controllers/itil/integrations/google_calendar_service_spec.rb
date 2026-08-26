# frozen_string_literal: true
require 'spec_helper'

RSpec.describe IntegrationServices::Services::GoogleCalendarService, type: :service do
  setup :activate_authlogic

  before do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    @google_app = FactoryBot.build(
      :installed_application,
      application_id: Integrations::Application.find_by(name: 'google_calendar').id,
      account_id: @account.id,
      configs: { inputs: google_config_params }
    )
    @google_app.save!
  end

  before(:each) do
    user_credentials = FactoryBot.build(:integration_user_credential,
      account_id: @account.id,
      user_id: @agent.id,
      installed_application_id: @google_app.id,
      auth_info: { username: 'v+01@freshdesk.com',
                    password: 'VGVzdGluZ0AxMjM='
                  }
    )
    integrated_resource = FactoryBot.build(:integrated_resource,
      installed_application_id: @google_app.id,
      account_id: @account.id,
      local_integratable_id: '1',
      local_integratable_type: 'Cmdb::ContractRenewal')
    integrated_resource.save!
    @payload = {integrated_resource: integrated_resource}
    @service = IntegrationServices::Services::GoogleCalendarService.new(@google_app, @payload, {user_credential: user_credentials})
  end

  it 'checking title' do
    expect(IntegrationServices::Services::GoogleCalendarService.title).to eq('google_calendar');
  end

  it 'recieve create ' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{"id": 100}')))
    allow(BaseRedis).to receive(:get_key).and_return('auth_key')
    hash_data = @service.receive_create
    expect(hash_data[:event_data]['id']).to eq(100)
  end

  it 'recieve create error' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{"id": 100}')))
    allow(BaseRedis).to receive(:get_key).and_return(false)
    hash_data = @service.receive_create
    expect(hash_data[:error]).to(be_truthy)
  end

  it 'recieve update ' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{"id": 100}')))
    allow(BaseRedis).to receive(:get_key).and_return('auth_key')
    hash_data = @service.receive_update
    expect(hash_data[:event_data]['id']).to eq(100)
  end

  it 'recieve update error' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{"id": 100}')))
    allow(BaseRedis).to receive(:get_key).and_return(false)
    hash_data = @service.receive_update
    expect(hash_data[:error]).to(be_truthy)
  end

  it 'recieve delete ' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{"id": 100}')))
    allow(BaseRedis).to receive(:get_key).and_return('auth_key')
    hash_data = @service.receive_delete
    expect(hash_data[:event_data]['id']).to eq(100)
  end

  it 'recieve delete error' do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(Struct.new(:response).new(Struct.new(:body).new('{}')))
    allow(BaseRedis).to receive(:get_key).and_return(false)
    hash_data = @service.receive_delete
    expect(hash_data[:error]).to(be_truthy)
  end

  def google_config_params
    params = {
       'allow_task' => '1',
       'allow_changes' => '1',
       'allow_project_task' => '1',
       'cab_meetings' => '1',
       'allow_problems' => '1',
       'allow_releases' => '1',
       'allow_tickets' => '1',
       'use_wlm_dates' => '0'
     }
    params
  end
end

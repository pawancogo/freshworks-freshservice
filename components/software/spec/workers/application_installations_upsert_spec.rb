# frozen_string_literal: true
require_relative '../spec_helper'
require Rails.root.join('api/lib/async_api_jobs_helper.rb')

describe Software::ApplicationInstallationsUpsert do
  include Software::ApplicationsTestHelper
  include Software::ApplicationInstallationsTestHelper
  include AsyncApiJobsHelper
  include ControllerTestHelper

  before_all do
    @current_user = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
  end

  before do
    @account.reload
    @request_id = SecureRandom.uuid
    @app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
    @asset1 = create_config_item(ci_type_id: @account.ci_types.computer.id)
    @asset2 = create_config_item(ci_type_id: @account.ci_types.computer.id)
  end

  it 'should return success when every installation upsert succeeds' do
    request = {
      'application_id': @app.id,
      'current_user_id': @current_user.id,
      'installations': [
        {
            'application_id': @app.id,
            'installation_machine_id': @asset1.display_id,
            'installation_path': 'C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin'
        },
        {
            'application_id': @app.id,
            'installation_machine_id': @asset2.display_id,
            'installation_path': 'C:\Program Files (x86)\Sublime Text'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Software::ApplicationInstallationsUpsert.new.perform({ 'request_id' => @request_id, 'action' => 'upsert_installations'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'].to_s)
    expect(@app.reload.application_installations.count).to eq(2)
    expect(@app.application_installations.first.config_item_id).to eq(@asset1.id)
    expect(@app.application_installations.last.config_item_id).to eq(@asset2.id)
  end

  it 'should create and update installations' do
    request = {
      'application_id': @app.id,
      'current_user_id': @current_user.id,
      'installations': [
        {
            'application_id': @app.id,
            'installation_machine_id': @asset1.display_id,
            'installation_path': 'C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin'
        },
        {
            'application_id': @app.id,
            'installation_machine_id': @asset2.display_id,
            'installation_path': 'C:\Program Files (x86)\Sublime Text'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    installation_path = '/Test Path/'
    create_installation(config_item: @asset1, application: @app, installation_path: installation_path)
    installation = @app.reload.application_installations.first
    expect(installation.installation_path).to eq(installation_path)
    Software::ApplicationInstallationsUpsert.new.perform({ 'request_id' => @request_id, 'action' => 'upsert_installations'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'].to_s)
    expect(installation.reload.installation_path).to eq('C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin')
    expect(@app.reload.application_installations.count).to eq(2)
    expect(@app.application_installations.first.config_item_id).to eq(@asset1.id)
    expect(@app.application_installations.last.config_item_id).to eq(@asset2.id)
  end

  it 'should return partial success when only some installation upsert succeeds' do
    request = {
      'application_id': @app.id,
      'current_user_id': @current_user.id,
      'installations': [
        {
            'application_id': @app.id,
            'installation_machine_id': @asset1.display_id,
            'installation_path': 'C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin'
        },
        {
            'application_id': @app.id,
            'installation_path': 'C:\Program Files (x86)\Sublime Text'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    installation_path = '/Test Path/'
    create_installation(config_item: @asset1, application: @app, installation_path: installation_path)
    installation = @app.reload.application_installations.first
    expect(installation.installation_path).to eq(installation_path)
    Software::ApplicationInstallationsUpsert.new.perform({ 'request_id' => @request_id, 'action' => 'upsert_installations'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['PARTIAL'].to_s)
    expect(installation.reload.installation_path).to eq('C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin')
    expect(@app.reload.application_installations.count).to eq(1)
    expect(@app.application_installations.first.config_item_id).to eq(@asset1.id)
  end

  it 'should return failed when none of the installation upsert succeeds' do
    request = {
      'application_id': @app.id,
      'current_user_id': @current_user.id,
      'installations': [
        {
            'application_id': @app.id,
            'installation_path': 'C:\Program Files (x86)\Freshdesk\Freshservice Discovery Agent\bin'
        },
        {
            'application_id': @app.id,
            'installation_path': 'C:\Program Files (x86)\Sublime Text'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Software::ApplicationInstallationsUpsert.new.perform({ 'request_id' => @request_id, 'action' => 'upsert_installations'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['FAILED'].to_s)
    expect(@app.reload.application_installations.count).to eq(0)
  end
end

# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::RecipesController do
  include Workato::Tenant

  routes { Workato::Engine.routes }

  before { setup }

  def setup
    super
    allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: { result: [{id: 1}] }}))
    allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'Editable Recipes'}]))
    allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
    @account.add_feature :connector_apps
    @account.reload
    @account.clear_account_features_cache
    @test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent')&.id)
    log_in(@test_agent)
  end

  describe '#index' do
    it 'should list recipes' do
      get :index, format: 'json'
      expect(response).to have_http_status(:ok)
    end
  end

  it 'should start recipes' do
    put :start, construct_params({ id: 1, format: 'json' })
    expect(response).to have_http_status(:no_content)
  end

  it 'should stop recipes' do
    put :stop, construct_params({ id: 1, format: 'json' })
    expect(response).to have_http_status(:no_content)
  end

  it 'should create recipes' do
    post :create, construct_params({ 'recipe': { 'name': 'Send mail', 'code': '{"number":0,"keyword":"trigger","input":{},"block":[],"uuid":"cc737d93-fea1-4971-9f12-07b1459c5cc8","unfinished":false}', 'config': '[]', 'parent_folder_id': '24270012' }, format: 'json' })
    expect(response).to have_http_status(:ok)
  end

  it 'should return error when client has error' do
    allow_any_instance_of(Workato::Client).to(receive(:create_recipe).and_return({}))
    allow_any_instance_of(Workato::Client).to(receive(:error).and_return('API Error occurred'))
    post :create, construct_params({ 'recipe': { 'name': 'Send mail', 'code': '{"number":0,"keyword":"trigger","input":{},"block":[],"uuid":"cc737d93-fea1-4971-9f12-07b1459c5cc8","unfinished":false}', 'config': '[]', 'parent_folder_id': '24270012' }, format: 'json' })
    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'API Error occurred'))
  end

  it 'should return error for clone when client has error' do
    allow_any_instance_of(Workato::Client).to(receive(:create_recipe).and_return({}))
    allow_any_instance_of(Workato::Client).to(receive(:error).and_return('API Error occurred'))
    post :clone, construct_params({ id: 1, recipe: { parent_folder_id: '24270012' }, format: 'json' })
    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'API Error occurred'))
  end

  it 'should return error when recipe parameters are missing' do
    post :create, construct_params({ 'recipe': { 'name': 'Send mail', 'code': '{"number":0,"keyword":"trigger","input":{},"block":[],"uuid":"cc737d93-fea1-4971-9f12-07b1459c5cc8","unfinished":false}', 'config': '[]'}, format: 'json' })
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'Missing recipe parameters'))
  end

  it 'should return error when recipe parameters are missing' do
    post :create, format: 'json'
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'Missing recipe parameters'))
  end

  it 'should return error when no visible folder found for given folder_id' do
    allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([]))
    allow_any_instance_of(Workato::Client).to(receive(:visible_folder).and_return(nil))
    post :create, params: { 'recipe': { 'name': 'Send mail', 'code': '{"number":0,"keyword":"trigger","input":{},"block":[],"uuid":"cc737d93-fea1-4971-9f12-07b1459c5cc8","unfinished":false}', 'config': '[]', 'parent_folder_id': '99999999' } }, format: 'json'
    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'No visible folder found for the given folder_id'))
  end

  it 'should clone recipes' do
    post :clone, construct_params({ id: 1, recipe: { parent_folder_id: '24270012' }, format: 'json' })
    expect(response).to have_http_status(:no_content)
  end

  it 'should clone recipes' do
    post :clone, construct_params({id: 1})
    expect(JSON.parse(response.body)['errors']).to include(hash_including('message' => 'Missing recipe parameters'))
  end

  it 'should call Workato.engine_url_for' do
    expect(controller).to receive_message_chain(:workato_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end

  it 'should call feature name' do
    controller.send(:feature_name)
  end

  it 'should stop all recipes' do
    controller = ConnectorAppsFeature.new()
    controller.stop_workato_recipes
    expect(response).to be_successful
  end

  it 'should initiate new tenant' do
    @account.features.offboarding.create unless Account.current.features_included?(:offboarding)
    @account.features.employee_onboarding.create unless Account.current.features_included?(:employee_onboarding)
    @account.reload
    client = Workato::Client.new()
    client.initiate_tenant_creation({app_name: 'BambooHR'})
    expect(response).to be_successful
  end

  it 'should initiate new tenant without modules if modules are not present' do
    @account.features.offboarding.destroy
    @account.features.employee_onboarding.destroy
    @account.reload
    client = Workato::Client.new()
    client.initiate_tenant_creation({app_name: 'BambooHR'})
    expect(response).to be_successful
  end

  it 'enabled_modules should not return modules if modules are not present' do
    @account.features.offboarding.destroy
    @account.features.employee_onboarding.destroy
    @account.reload
    client = Workato::Client.new()
    modules_enabled = client.send('enabled_modules')
    expect(modules_enabled).to eq([])
  end

  it 'enabled_modules should return modules if modules are present' do
    @account.features.offboarding.create unless Account.current.features_included?(:offboarding)
    @account.features.employee_onboarding.create unless Account.current.features_included?(:employee_onboarding)
    @account.reload
    client = Workato::Client.new()
    modules_enabled = client.send('enabled_modules')
    expect(modules_enabled).to eq(%w(onboarding offboarding))
  end

  it 'should call plan quantity' do
    plan_quantity
    expect(response).to be_successful
  end
end

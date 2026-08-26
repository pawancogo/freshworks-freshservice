require 'spec_helper'
include WebMock::API
include MarketplaceConfig

RSpec.describe GalleryV2PrerequisitesController, type: :controller, v2_controller: true do
  include Redis::OthersRedis
  before do
    setup
  end

  before(:each) do
    stub_private_api
  end

  it "update cache" do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(:body => { :is_wf_toggle_enabled => true }.to_json, :headers => ({ :content_type => "application/json" }), :status => 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'aws_ec2_-_orch', install: true, event_type: 'install')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
  end

  it 'returns the unprocessible_entity error code when an exception is raised' do
    allow_any_instance_of(Account).to receive(:itam_hybrid_discovery?).and_raise(StandardError)
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams")
      .to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: true, event_type: 'install')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to eq(ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:unprocessible_entity])
  end

  it 'enables itam_advance_flag and clear compute old flag for D42 app installation if hybrid flag is not enabled' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_cloud_compute_old!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: true, event_type: 'install')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
    assert_equal true, Account.current.itam_advanced?
    assert_equal false, Account.current.itam_cloud_compute_old?
  end

  it 'enables itam_advance_flag, clear compute old flag and sets redis key for D42 app installation if hybrid flag is not enabled and pricing flag enabled' do
    @account.enable_itam_asset_pricing_v2!
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_cloud_compute_old!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: true, event_type: 'install')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
    assert_equal true, Account.current.itam_advanced?
    assert_equal false, Account.current.itam_cloud_compute_old?
    expect(get_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: Account.current.id }).to_i).to eq(@account.itil_subscription.total_managed_assets.to_i)
    @account.clear_itam_asset_pricing_v2!
  end

  it 'should not enable itam_advance_flag and clear compute old flag for D42 app installation if hybrid flag is enabled' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_hybrid_discovery!
    Account.current.clear_itam_advanced!
    Account.current.enable_itam_cloud_compute_old!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: true, event_type: 'install')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
    assert_equal false, Account.current.itam_advanced?
    assert_equal true, Account.current.itam_cloud_compute_old?
    Account.current.clear_itam_hybrid_discovery!
  end

  it 'should not clear itam_advance_flag for aws cloud app uninstallation' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_advanced!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'aws_cloud_discovery', install: false, event_type: 'delete')
    put(:update_cache, params: options[:params])
    assert_equal true, Account.current.itam_advanced?
  end

  it 'should not clear itam_advance_flag for d42 app uninstallation if event type is not delete' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_advanced!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: false, event_type: 'update')
    put(:update_cache, params: options[:params])
    assert_equal true, Account.current.itam_advanced?
  end

  it 'clears itam_advance_flag for D42 app uninstallation' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_advanced!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: false, event_type: 'delete')
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
    assert_equal false, Account.current.itam_advanced?
  end

  it 'enqueues the OrchestrationCacheUpdater worker' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    Account.current.enable_itam_advanced!
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'device42_for_freshservice', install: false, event_type: 'delete')
    allow(SidekiqWorker).to receive(:enqueue)
    response = put(:update_cache, params: options[:params])
    expect(response.status).to(eq(204))
    assert_equal false, Account.current.itam_advanced?
    expect(SidekiqWorker).to have_received(:enqueue).with(FreshPipe, hash_including(:params, :version))
  end

  it "update cache without wf features" do
    @account.clear_workflow_apps!
    @account.remove_feature(:workflow_orchestration)
    response = put(:update_cache, controller_params(:version => "private", :install => false))
    expect(response.status).to(eq(400))
  end

  it 'should update cache for aws cloud discovery app' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    Account.current.clear_itam_cloud_compute_old!
    options = controller_params(version: 'private', extension_name: 'aws_cloud_discovery', install: true, event_type: 'install')
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
    assert_equal true, Account.current.itam_cloud_compute_old?
  end

  it 'should not enable old cloud flag for aws cloud discovery app installation if advanced cloud hierarchy migration flag is enabled' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    Account.current.clear_itam_cloud_compute_old!
    Account.current.enable_advanced_cloud_hierarchy_migration!
    options = controller_params(version: 'private', extension_name: 'aws_cloud_discovery', install: true, event_type: 'install')
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
    assert_equal false, Account.current.itam_cloud_compute_old?
    Account.current.clear_advanced_cloud_hierarchy_migration!
  end

  it 'should return if its not a seeding supported app' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'random', install: true, event_type: 'install')
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
  end

  it 'should enable cloud old hierarchy flag if its not a seeding supported app and azure cloud app is installed' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'azure_cloud_discovery', install: true, event_type: 'install')
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
    assert_equal true, Account.current.itam_cloud_compute_old?
  end

  it 'should not seed catalog items and workflows if toggle is disabled by user in orchestration app' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: false }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'aws_ec2_-_orch', install: true)
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
  end

  it 'should enable workflow timeout issue flag for the apps that only supports new orchestration flow' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: false }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'salesforce_-_orch', install: true)
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
  end

  it 'should not enable workflow timeout issue flag once it is already enabled' do
    stub_request(:get, "#{ACC_API_URL}/product/#{TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: false }.to_json, headers: { content_type: 'application/json' }, status: 200)
    @account.add_feature(:workflow_orchestration)
    @account.add_feature(:service_catalog)
    options = controller_params(version: 'private', extension_name: 'salesforce_-_orch', install: true)
    request.headers['Content-Type'] = 'application/json'
    response = put(:update_cache, params: options[:params], headers: { 'Content-Type' => 'application/json' })
    assert_equal 204, response.status
  end

  after do
    @account.remove_feature(:workflow_orchestration)
    @account.remove_feature(:service_catalog)
  end
end

# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FeaturesController, type: :controller, v2_controller: true do
  include JsonPattern
  include Asset::MainApplianceHelper
  before { setup }
  it "filter for valid feature" do
    cmdb_exists = @account.features_included?(:cmdb)
    get(:filter, controller_params(:name => "cmdb"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"]["cmdb"]).to(eq(cmdb_exists))
  end
  it "filter for valid features" do
    cmdb_exists = @account.features_included?(:cmdb)
    contract_exists = @account.features_included?(:contract)
    get(:filter, controller_params(:name => "cmdb,contract"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"]["cmdb"]).to(eq(cmdb_exists))
    expect(actual_response["features"]["contract"]).to(eq(contract_exists))
  end
  it "filter for not present feature" do
    feature_destroyed = false
    if @account.features_included?(:contract) then
      @account.remove_feature(:contract)
      feature_destroyed = true
    end
    get(:filter, controller_params(:name => "contract"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"]["contract"]).to(eq(false))
    @account.add_feature(:contract) if feature_destroyed
  end
  it "filter for mixed response" do
    cmdb_exists = @account.features_included?(:cmdb)
    get(:filter, controller_params(:name => "itil,cmdb"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"]["itil"]).to(eq(false))
    expect(actual_response["features"]["cmdb"]).to(eq(cmdb_exists))
  end
  it "filter with more than ten features" do
    get(:filter, params: {name: 'itil, cmdb, contract, discovery_auto_assignment, discover_linux_sw, custom_dashboard, change_management, factory_reports, multi_account_msp, email_spam_enabled, instance_management_enable'})
    assert_response(400)
  end
  it "index for valid flag" do
    flag = AccountAdditionalSettings::Flags::FLAGS.sample
    flag_exists = eval("@account.#{flag}?")
    get(:index, controller_params(:name => flag))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"][0]["presence"]).to(eq(flag_exists))
  end
  it "index for valid feature" do
    cmdb_exists = @account.features_included?(:cmdb)
    get(:index, controller_params(:name => "cmdb"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"][0]["presence"]).to(eq(cmdb_exists))
  end
  it "index for valid and invalid features" do
    cmdb_exists = @account.features_included?(:cmdb)
    get(:index, controller_params(:name => "itil,cmdb"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"][0]["presence"]).to(eq(false))
    expect(actual_response["features"][1]["presence"]).to(eq(cmdb_exists))
  end
  it "index for invalid flag" do
    get(:index, controller_params(:name => "dummy"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response["features"][0]["presence"]).to(eq(false))
  end
  it "index with more than ten flags" do
    get(:index, controller_params(:name => AccountAdditionalSettings::Flags::FLAGS.sample(14).join(",")))
    assert_response(400)
    match_json([bad_request_error_pattern("name", "Total feature name params size is 14, it should not exceed 10", :code => :invalid_value)])
  end
  context 'advanced_itam feature' do
    before_all do
      @account.enable_itam_advanced!
    end
    after(:all) do
      @account.clear_itam_advanced!
    end
    it 'should return true when advanced_itam feature is enabled' do
      expected_record = insert_job_endpoint_record
      get(:advanced_itam, params: controller_params[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['presence']).to eq(true)
      expect(expected_record).to be_eql(actual_response['configuration'].deep_symbolize_keys!)
    end
    it 'should return false when advanced_itam feature is not available' do
      @account.clear_itam_advanced!
      get(:advanced_itam, params: controller_params[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['presence']).to eq(false)
    end

    it 'should return empty configuration hash when job endpoints are not written' do
      get(:advanced_itam, params: controller_params[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['presence']).to eq(true)
      expect({}).to be_eql(actual_response['configuration'])
    end
  end

end

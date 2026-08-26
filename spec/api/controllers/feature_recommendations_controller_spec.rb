require 'spec_helper'

RSpec.describe FeatureRecommendationsController, type: :controller, v2_controller: true do
  self.use_transactional_tests = true
  include JsonPattern
  include FeatureRecommendationsTestHelper
  before do
    setup
    allow_any_instance_of(User).to(receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).and_return(true))
  end
  it "recommended features" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    test_data = sample_master_list
    BaseRedis.set_key(master_list_key, test_data.to_json)
    get(:recommended_features, controller_params(:goal => :resolve_tickets_faster))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = recommended_features_response(test_data)
    match_custom_json(actual_response["feature_recommendation"], expected_response)
  end
  it "recommended features without goal param" do
    stub_solution_articles
    test_data = sample_master_list
    BaseRedis.set_key(master_list_key, test_data.to_json)
    get(:recommended_features, controller_params)
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(["value", "percentile_benchmarks", "name", "goal", "current_value", "binary", "kpi_key", "kpi_percentage", "agent_bucket", "segment"]).to(eq(actual_response["feature_recommendation"].first[1].keys))

  end
  it "recommended features with no recommendations" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    test_data = {}
    BaseRedis.set_key(master_list_key, test_data.to_json)
    get(:recommended_features, controller_params(:goal => :improve_agent_productivity))
    assert_response(404)
  end
  it "recommended features without admin tasks privilege" do
    begin
      allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
      get(:recommended_features, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    ensure

    end
  end
  it "not interested with wrong data type values" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    post(:not_interested, construct_params(:type => rand((1..10)), :feature_name => rand((1..10))))
    actual_response = parse_response(response.body)
    match_custom_json(actual_response["errors"][0], bad_request_error_pattern("type", :datatype_mismatch, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer)))
    match_custom_json(actual_response["errors"][1], bad_request_error_pattern("feature_name", :datatype_mismatch, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer)))
  end
  it "not interested with wrong values" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    post(:not_interested, construct_params(:type => Faker::Lorem.words(number: 1).join, :feature_name => Faker::Lorem.words(number: 1).join))
    actual_response = parse_response(response.body)
    match_custom_json(actual_response["errors"][0], bad_request_error_pattern(:type, nil, :append_msg => I18n.t("js_translations.feature_recommendation.errors.not_supported_type"), :code => :invalid_value))
    match_custom_json(actual_response["errors"][1], bad_request_error_pattern(:feature_name, nil, :append_msg => I18n.t("js_translations.feature_recommendation.errors.not_supported_feature"), :code => :invalid_value))
  end
  it "not interested with proper input check later" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    post(:not_interested, construct_params(:type => "check_later", :feature_name => "employee_onboarding"))
    assert_response(200)
  end
  it "not interested with proper input skipped" do
    allow_any_instance_of(Account).to(receive(:explore_plan_enabled?).and_return(true))
    post(:not_interested, construct_params(:type => "skipped", :feature_name => "employee_onboarding"))
    assert_response(200)
  end
  context '#most recommended' do
    it 'should return most recommended feature' do
      stub_canned_response
      test_data = sample_master_list
      BaseRedis.set_key(master_list_key, test_data.to_json)
      get :most_recommended, format: 'json', params: controller_params
      assert_response(200)
      expected_response = test_data['features'].first
      expected_response.merge!({
        'segment' => 'SMB', 'agent_bucket' => '1-10',
        'binary' => false,
        'goal' => ExplorePlan::FEATURES[expected_response['name']][:goal].to_s,
        'total_recommended_features' => test_data['features'].size
      })
      match_custom_json(parse_response(response.body)['feature_recommendation'], expected_response)
    end
    it 'should return 404 with no recommendations' do
      BaseRedis.sadd('EXPLORE_PLAN_ENABLED_ACCOUNTS', @account.id)
      BaseRedis.set_key(master_list_key, {}.to_json)
      get :most_recommended, format: 'json', params: controller_params
      assert_response(404)
    end
    it 'should return forbidden when explore plan feature is not enabled' do
      allow_any_instance_of(Account).to receive(:explore_plan_enabled?).and_return(false)
      get :most_recommended, format: 'json', params: controller_params
      assert_response(403)
    end
  end
  after do
    BaseRedis.del(user_skip_key)
    BaseRedis.del(check_later_key)
    BaseRedis.del(master_list_key)
  end
  private
  def stub_canned_response
    allow_any_instance_of(Account).to receive(:explore_plan_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:canned_responses).and_return([])
  end

  def stub_solution_articles
    allow_any_instance_of(Account).to receive(:explore_plan_enabled?).and_return(true)
    allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)
    allow_any_instance_of(Account).to receive(:solution_articles).and_return([])
  end
  def stub_service_catalog
    allow_any_instance_of(Account).to receive(:explore_plan_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:catalog_items).and_return([])
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
  end
end

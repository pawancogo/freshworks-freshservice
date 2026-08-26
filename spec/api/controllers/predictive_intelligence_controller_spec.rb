require 'spec_helper'
require("#{Rails.root}/spec/support/account_helper.rb")
RSpec.describe PredictiveIntelligenceController, type: :controller, v2_controller: true do
  before { setup }
  before_all { @account.features.predictive_intelligence.create }
  def set_account_and_token
    request.env["HTTP_AUTHORIZATION"] = "Basic #{MlServiceConfig[:ml_tfs][:api_token]}"
  end
  def get_update_freddy_suggestions_input_param(account_id_arr)
    response = { "data" => ([]), :format => "json" }
    account_id_arr.each do |i|
      (response["data"] << { "account_id" => i, "suggestions_types" => ({ "solution_article" => "ADD", "canned_response" => "ADD" }) })
    end
    response
  end
  def get_update_freddy_suggestions_response(remove_suggestions = nil)
    response = { "ticket_response_suggestion" => ({ "canned_response" => ({ :state => true }), "solution_article" => ({ :state => true }) }) }
    if remove_suggestions.present? then
      remove_suggestions.each do |key|
        response["ticket_response_suggestion"].delete(key)
      end
    end
    response
  end
  def get_fetch_freddy_config_response
    [{ 'token' => 'similar_incidents', 'state' => false, 'disabled' => true }] # pragma: allowlist secret
  end
  it "fetch freddy config" do
    Config.predictive_intelligence = get_update_freddy_suggestions_response
    get(:fetch_freddy_config, :format => "json")
    response_data = JSON.parse(response.body)
    expect(response_data).to(eq(get_fetch_freddy_config_response))
    Config.destroy_predictive_intelligence!
  end
  it "fetch freddy config with feature not active" do
    @account.features.predictive_intelligence.destroy
    Config.predictive_intelligence = get_update_freddy_suggestions_response
    get(:fetch_freddy_config, :format => "json")
    response_data = JSON.parse(response.body)
    expected_response = { "success" => false }
    expect(response_data).to(eq(expected_response))
    @account.features.predictive_intelligence.create
  end
  it "change suggestion status by disabling solution article" do
    allow_any_instance_of(PredictiveIntelligenceController).to(receive(:validate_change_suggestion_status).and_return(true))
    Config.predictive_intelligence = get_update_freddy_suggestions_response
    put(:change_suggestion_status, params: { 'predictive_intelligence' => { 'token' => 'solution_article', 'state' => false } }, format: 'json')
    expected_response = get_update_freddy_suggestions_response
    expected_response["ticket_response_suggestion"]["solution_article"]["state"] = false
    expect(response.status).to(eq(200))
    expect(Config.predictive_intelligence_config).to(eq(expected_response))
    Config.destroy_predictive_intelligence!
  end
  it "change suggestion status by disabling canned response" do
    allow_any_instance_of(PredictiveIntelligenceController).to(receive(:validate_change_suggestion_status).and_return(true))
    Config.predictive_intelligence = get_update_freddy_suggestions_response
    put(:change_suggestion_status, params: { 'predictive_intelligence' => { 'token' => 'canned_response', 'state' => false } }, format: 'json')
    expected_response = get_update_freddy_suggestions_response
    expected_response["ticket_response_suggestion"]["canned_response"]["state"] = false
    expect(response.status).to(eq(200))
    expect(Config.predictive_intelligence_config).to(eq(expected_response))
    Config.destroy_predictive_intelligence!
  end
end

# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/itil/orchestration_server_controller_controller.rb") do |file|
  require file
end
class StubClient
  def initialize(status, body)
    @status = status
    @body = body
  end
  [:post, :get, :put, :delete].each do |method_name|
    define_method(method_name) { StubPost.new(@status, @body) }
  end
end
class StubPost < StubClient
  def initialize(status, body)
    super
  end
  attr_reader :body
  attr_reader :status
end
RSpec.describe Itil::OrchestrationServerController, type: :controller, v2_controller: true do
  include OrchestrationServerTestHelper
  include Itil::OrchestrationServerConstants
  include Va::OrchestrationConstants
  before do
    setup
    Account.current.features.workflow_orchestration.create
    @osr_create_url = (::Itil::OrchestrationServerConstants::OSR_CREATE_URL % { account_id: @account.id, account_name: @account.domain })
    @osr_update_url = (::Itil::OrchestrationServerConstants::OSR_UPDATE_URL % { account_id: @account.id })
    create_osr
  end
  def stub_osr_request(url, data, status, exit_code, result = nil, message = nil)
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url, data).and_return(StubClient.new(status, "meta" => ({ "exit-code" => exit_code, "message" => message }), "result" => result))
  end
  def create_osr
    @osr_name = Faker::Lorem.words(number: 10).join(" ")
    @desc = Faker::Lorem.paragraph
    params = { name: (@osr_name), description: (@desc) }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => (@osr_name), "description" => (@desc), "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_create_url, { "name" => (@osr_name), "description" => (@desc) }, 200, 0, resp_hash)
    post(:create, construct_params(params))
    @osr_resp = JSON.parse(response.body)["data"]
  end
  def wrap_cname(params)
    { orchestration_server: params }
  end
  it "create server valid" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    desc = Faker::Lorem.paragraph
    params = { name: osr_name, description: desc }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => osr_name, "description" => desc, "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_create_url, { "name" => osr_name, "description" => desc }, 200, 0, resp_hash)
    post(:create, construct_params(params))
    json_response = JSON.parse(response.body)["data"]
    assert_response(200)
    expect((json_response.keys == ::OrchestrationServerTestHelper::CREATE_RESP_KEYS)).to be_truthy
  end
  it "create server invalid params" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    desc = Faker::Lorem.paragraph
    params = { name: osr_name, description: desc }
    stub_osr_request(@osr_create_url, { "name" => osr_name, "description" => desc }, 400, -1, nil, "Something is wrong")
    post(:create, construct_params(params))
    assert_response(400)
  end
  it "create server unique validation" do
    params = { name: (@osr_name) }
    stub_osr_request(@osr_create_url, { "name" => (@osr_name) }, 400, -1, {}, "orchestration_server_name_should_be_unique")
    post(:create, construct_params(params))
    json_response = JSON.parse(response.body)
    assert_response(400)
    expect((json_response["message"] == ::OrchestrationServerTestHelper::UNIQUE_VALIDATION_MSG)).to be_truthy
  end
  it "update server valid" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    desc = Faker::Lorem.paragraph
    params = { name: osr_name, description: desc }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => osr_name, "description" => desc, "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_create_url, { "name" => osr_name, "description" => desc }, 200, 0, resp_hash)
    post(:create, construct_params(params))
    osr_resp = JSON.parse(response.body)["data"]
    puts("OSR details for test #{osr_resp}")

    osr_name_updated = Faker::Lorem.words(number: 10).join(" ")
    params = { name: osr_name_updated, flintUid: osr_resp["flint_uid"] }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => osr_name_updated, "description" => desc, "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_update_url, { "name" => osr_name_updated, "flintUid" => osr_resp["flint_uid"] }, 200, 0, resp_hash)
    put(:update, construct_params({ id: osr_resp["flint_uid"] }, params))
    json_response = JSON.parse(response.body)
    assert_response(200)
    expect((json_response["data"]["name"] == osr_name_updated)).to be_truthy
  end
  it "update server invalid params" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    secret_key = Faker::Lorem.words(number: 20).join(" ")
    flint_uid = @osr_resp["flint_uid"]
    params = { name: osr_name, secret_key: secret_key, flintUid: flint_uid }
    stub_osr_request(@osr_update_url, { "name" => osr_name, "secret_key" => secret_key, "flintUid" => flint_uid }, 400, 0, nil)
    put(:update, construct_params({ id: @osr_resp["flint_uid"] }, params))
    assert_response(400)
  end
  it "update server unique validation" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    desc = Faker::Lorem.paragraph
    params = { name: osr_name, description: desc }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => osr_name, "description" => desc, "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_create_url, { "name" => osr_name, "description" => desc }, 200, 0, resp_hash)
    post(:create, construct_params(params))
    osr_resp = JSON.parse(response.body)["data"]

    stub_osr_request(@osr_update_url, { "name" => osr_name, "flintUid" => osr_resp["flint_uid"] }, 400, -1, nil, ::OrchestrationServerTestHelper::UNIQUE_VALIDATION_MSG)
    params = { name: osr_name, flintUid: osr_resp["flint_uid"] }
    put(:update, construct_params({ id: osr_resp["flint_uid"] }, params))
    json_response = JSON.parse(response.body)
    assert_response(400)
    expect((json_response["message"] == ::OrchestrationServerTestHelper::UNIQUE_VALIDATION_MSG)).to be_truthy
  end
  it "show server valid" do
    url = (::Itil::OrchestrationServerConstants::OSR_URL % { account_id: @account.id, id: @osr_resp["flint_uid"] })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(200, "meta" => ({ "exit-code" => 0, "message" => nil }), "result" => nil))
    get(:show, construct_params(id: @osr_resp["flint_uid"]))
    assert_response(200)
  end
  it "show server invalid" do
    invalid_id = SecureRandom.uuid.gsub("-", "")
    url = (::Itil::OrchestrationServerConstants::OSR_URL % { account_id: @account.id, id: invalid_id })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(400, "meta" => ({ "exit-code" => -1, "message" => ("invalid_id #{invalid_id}") }), "result" => nil))
    get(:show, construct_params(id: invalid_id))
    json_response = JSON.parse(response.body)
    assert_response(400)
    expect(json_response["message"].include?(invalid_id)).to(eq(true))
  end
  it "regenerate token valid" do
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => (@osr_name), "username" => Faker::Lorem.characters(number: 10) }) }
    url = (::Itil::OrchestrationServerConstants::OSR_REGENERATE_URL % { account_id: @account.id, id: @osr_resp["flint_uid"] })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(200, "meta" => ({ "exit-code" => 0, "message" => nil }), "result" => resp_hash))
    get(:regenerate_token, construct_params(id: @osr_resp["flint_uid"]))
    json_response = JSON.parse(response.body)
    assert_response(200)
    expect((json_response["data"].keys == ::OrchestrationServerTestHelper::REGEN_RESP_KEYS)).to be_truthy
  end
  it "regenerate token invalid" do
    invalid_id = SecureRandom.uuid.gsub("-", "")
    url = (::Itil::OrchestrationServerConstants::OSR_REGENERATE_URL % { account_id: @account.id, id: invalid_id })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(400, "meta" => ({ "exit-code" => -1, "message" => ("invalid_id #{invalid_id}") }), "result" => nil))
    get(:regenerate_token, construct_params(id: invalid_id))
    json_response = JSON.parse(response.body)
    assert_response(400)
    expect(json_response["message"].include?(invalid_id)).to(eq(true))
  end
  it "list all servers valid" do
    start_value = 0
    url = (::Itil::OrchestrationServerConstants::OSR_INDEX_URL % { account_id: @account.id, per_page: (::Itil::OrchestrationServerConstants::OSR_PAGINATION_COUNT), start: start_value })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(200, "meta" => ({ "exit-code" => 0, "message" => nil }), "result" => nil, "total_count" => 12))
    original_wrapper = controller.class._wrapper_options
    controller.class.wrap_parameters false
    get(:index, controller_params(page_number: 0))
    controller.class._wrapper_options = original_wrapper
    json_response = JSON.parse(response.body)
    assert_response(200)
    expect((json_response["page_count"] == 1)).to be_truthy
  end
  it "search valid" do
    url = (::Itil::OrchestrationServerConstants::OSR_SEARCH_URL % { account_id: @account.id, search_string: ("count=15&filter[name]=#{@osr_name}") })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(200, "meta" => ({ "exit-code" => 0, "message" => nil }), "result" => nil, "total_count" => 12))
    get(:search, controller_params(q: (@osr_name)))
    assert_response(200)
  end
  it "osr delete valid" do
    osr_name = Faker::Lorem.words(number: 10).join(" ")
    desc = Faker::Lorem.paragraph
    params = { name: osr_name, description: desc }
    resp_hash = { "data" => ({ "secret_key" => Faker::Lorem.characters(number: 10), "name" => osr_name, "description" => desc, "flint_uid" => Faker::Lorem.characters(number: 10), "username" => Faker::Lorem.characters(number: 10) }) }
    stub_osr_request(@osr_create_url, { "name" => osr_name, "description" => desc }, 200, 0, resp_hash)
    post(:create, construct_params(params))
    osr_resp = JSON.parse(response.body)["data"]

    url = (::Itil::OrchestrationServerConstants::OSR_URL % { account_id: @account.id, id: osr_resp["flint_uid"] })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(200, "meta" => ({ "exit-code" => 0, "message" => nil }), "result" => nil))
    delete(:destroy, construct_params(id: osr_resp["flint_uid"]))
    assert_response(200)
  end
  it "osr delete invalid" do
    invalid_id = SecureRandom.uuid.gsub("-", "")
    url = (::Itil::OrchestrationServerConstants::OSR_URL % { account_id: @account.id, id: invalid_id })
    allow_any_instance_of(Itil::OrchestrationServerController).to receive(:consumer_request_call).with(url).and_return(StubClient.new(400, "meta" => ({ "exit-code" => -1, "message" => ("#{invalid_id}") }), "result" => nil))
    delete(:destroy, construct_params(id: invalid_id))
    json_response = JSON.parse(response.body)
    assert_response(400)
    expect(json_response["message"].include?(invalid_id)).to(eq(true))
  end
end

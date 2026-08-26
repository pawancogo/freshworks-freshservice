require 'spec_helper'
RSpec.describe HttpRequestProxyController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  before do
    setup
  end
  def request_params
    { :version => "_", :format => :json }
  end
  def wrap_cname(params = {})
    params
  end
  before_all do
    $redis_integrations.sadd("INTEGRATION_WHITELISTED_DOMAINS", "workflowmax.com")
  end
  before(:each) do
    stub_private_api
  end
  it "fetching data with invalid params" do
    post(:fetch, construct_params(:method => "get", :domain => "https://api.workflowmax3.com"))
    assert_response(404)
  end

end

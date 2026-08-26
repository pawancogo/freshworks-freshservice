require 'spec_helper'
RSpec.describe DebugLogsController, type: :controller, v2_controller: true do
  include DebugLogsTestHelper
  before do
    setup
    common_setup
  end
  def common_setup
    @account = Account.current
    @account.features.alert_management.create
    stub_private_api
  end
  it "logs" do
    allow_any_instance_of(Admin::DebugLogsService).to(receive(:call).and_return(haystack_response))
    get(:logs, controller_params(:cursor => "[]"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(haystack_response))
  end
  it "response when feature is disabled" do
    @account.features.alert_management.destroy
    get(:logs, controller_params)
    assert_response(403)
  end
  it "filtered data when un permitted params are passed" do
    get(:logs, controller_params(:random_key => "random_value"))
    assert_response(400)
  end
  it "filtered data when all params are passed" do
    allow_any_instance_of(Admin::DebugLogsService).to(receive(:call).and_return(haystack_response))
    params = { :action_epoch => "232222332", :cursor => "[32 32323]", :search => "random_text", :ip => "2332.232", :sort_by => "desc", :actor_name => "asdf", :actor_type => "sadf", :model_code => "fas", :model_event => "sadfsd", :model_id => 23, :model_name => "sadf", :model_type => "adf" }
    get(:logs, controller_params(params))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(haystack_response))
  end
  it "filtered data when cursor from frontend is empty array" do
    allow_any_instance_of(Admin::DebugLogsService).to(receive(:call).and_return(haystack_response))
    get(:logs, controller_params(:cursor => "[]"))
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(haystack_response))
  end
  it "filtered data when haystack response is successes but with empty data" do
    allow_any_instance_of(Admin::DebugLogsService).to(receive(:call).and_return(:total => 0, :cursor => ([]), :results => ({})))
    get(:logs, controller_params(:cursor => "[12 23]"))
    assert_response(200)
  end
  after do

    @account.features.alert_management.destroy
  end
end

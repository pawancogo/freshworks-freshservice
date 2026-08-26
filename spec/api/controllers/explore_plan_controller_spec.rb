require 'spec_helper'
RSpec.describe ExplorePlanController, type: :controller, v2_controller: true do
  self.use_transactional_tests = true
  
  def request_params
    { :version => "_", :format => :json }
  end
  it "upload url" do
    stub_private_api
    @controller.request.env["HTTP_AUTHORIZATION"] = "Token #{JWT.encode({ :exp => 1.hour.from_now.to_i }, EXPLORE_PLAN_CONFIG[:secret])}"
    expect(ExplorePlan).to(receive(:presigned_url).and_return("https://fs-attachment-test.s3.amazonaws.com/explore-plan/poduseast1-freshservice-dev-com/source.json").once)
    get(:upload_url, controller_params)
    assert_response(200)
    response_data = JSON.parse(response.body)
    expect(["presigned_url"]).to(eq(response_data.keys))
  end
  it "upload url for invalid auth" do
    stub_private_api
    @controller.request.env["HTTP_AUTHORIZATION"] = "invalid-auth"
    get(:upload_url, controller_params)
    assert_response(401)
  end
  it "invalid jwt token" do
    stub_private_api
    @controller.request.env["HTTP_AUTHORIZATION"] = "Token #{JWT.encode({ :exp => 1.hour.from_now.to_i }, "invalid-secret")}"
    get(:upload_url, controller_params)
    assert_response(401)
  end
end

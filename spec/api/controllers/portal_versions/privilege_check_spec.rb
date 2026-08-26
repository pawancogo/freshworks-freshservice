# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: "_", format: :json }
  end
  it "when user does not have admin tasks privilege" do
    stub_portal_designer_feature_rspec
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    login_as(agent)
    get(:show, construct_params(id: :draft))
    assert_response(:forbidden, response.body)
  end

end

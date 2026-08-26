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
  it "draft update fail with v1 url when user is v1 disable" do
    stub_portal_designer_feature_rspec

    create_draft(admin)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
    post(:draft, construct_params(content: ({ pages: ({ portal_home: "fs.com/itil/problems.json" }), template: ({}) })))
    assert_response(:unprocessable_entity)
    expect("Usage of API v1 is restricted. Please upgrade to API v2.").to(eq(JSON.parse(response.body)["message"]))

  end
  it "draft update pass without v1 url when user is v1 disable" do
    stub_portal_designer_feature_rspec

    create_draft(admin)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
    post(:draft, construct_params(content: ({ pages: ({ portal_home: "\\n\\nfs.com/api/v2/problems" }), template: ({}) })))
    assert_response(:ok)

  end

end

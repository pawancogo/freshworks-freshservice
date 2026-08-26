# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  before do
    setup
    stub_private_api
    allow_any_instance_of(PortalVersionsController).to receive(:allowed_to_access?).and_return(true)
  end
  def request_params
    { version: "_", format: :json }
  end
  it "show when no draft is present" do
    stub_portal_designer_feature_rspec
    allow_any_instance_of(Portal::Version).to receive(:draft).and_return(nil)
    login_as(admin)
    get(:show, construct_params(id: :draft))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    assert_response(:ok, response.body)
  end
  it "show when current version is absent" do
    stub_portal_designer_feature_rspec
    allow_any_instance_of(Portal::Version).to receive(:draft).and_return(nil)
    allow_any_instance_of(Portal).to receive(:current_version).and_return(nil)
    login_as(admin)
    get(:show, construct_params(id: :draft))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    assert_response(:ok, response.body)
  end
  it "show when draft is present" do
    stub_portal_designer_feature_rspec
    create_draft(admin)
    login_as(admin)
    get(:show, construct_params(id: :draft))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    expect(JSON.parse(response.body)["portal_version"]["draft"]).to(eq(true))
    assert_response(:ok, response.body)
    discard_draft(admin)
  end
  it "show when version is not present" do
    stub_portal_designer_feature_rspec
    login_as(admin)
    get(:show, construct_params(id: -1))
    assert_response(:not_found, response.body)
  end
  it "show when version is present" do
    stub_portal_designer_feature_rspec
    login_as(admin)
    get(:show, construct_params(id: create_new_version(admin).id))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    assert_response(:ok, response.body)
    expect(JSON.parse(response.body)["portal_version"]["draft"]).to(eq(false))
  end
  it "show when portal id is passed" do
    stub_portal_designer_feature_rspec
    login_as(admin)
    get(:show, construct_params(id: create_new_version(admin).id, portal_id: @account.main_portal.id))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    assert_response(:ok, response.body)
    expect(JSON.parse(response.body)["portal_version"]["draft"]).to(eq(false))
  end

end

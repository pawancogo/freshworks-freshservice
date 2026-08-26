require 'spec_helper'
RSpec.describe ArchiveAdminController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include JsonPattern

  before { setup }
  it "update archive ticket admin" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    begin
      (put(:update, construct_params(:archive_ticket_after => 24))
      assert_response(200))
    ensure
      stub_public_api
    end
  end
  it "update archive ticket admin with incorrect key" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    begin
      (put(:update, construct_params(:archv_icket_ater => 24))
      assert_response(400))
    ensure
      stub_public_api
    end
  end
  it "update archive ticket admin with incorrect value" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    begin
      (put(:update, construct_params(:archive_ticket_after => 2))
      assert_response(200))
    ensure
      stub_public_api
    end
  end
  it "update archive ticket admin with nil value" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    begin
      (put(:update, construct_params(:archive_ticket_after => nil))
      assert_response(200))
    ensure
      stub_public_api
    end
  end
  it "get archive ticket admin" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    begin
      (put(:update, construct_params(:archive_ticket_after => 36))
      get(:show, controller_params)
      assert_response(200)
      expect(JSON.parse(response.body)["archive_ticket_after"]).to(eq(36)))
    ensure
      stub_public_api
    end
  end
  it "get archive ticket admin without config entry" do
    stub_private_api
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    allow(Config).to(receive(:archival).and_return(nil))
    begin
      (get(:show, controller_params)
      assert_response(200)
      expect(JSON.parse(response.body)["archive_ticket_after"]).to(eq(12)))
    ensure
      stub_public_api
    end
  end
  it "get archive ticket non admin" do
    stub_private_api
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    login_as(agent)
    begin
      (get(:show, controller_params)
      assert_response(403))
    ensure
      stub_public_api
    end
  end
end

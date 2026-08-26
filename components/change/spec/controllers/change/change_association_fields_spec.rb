# frozen_string_literal: true

require_relative('../../../spec/spec_helper')
require Rails.root.join('components/change/app/controllers/change/changes_controller.rb')

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include WorkspaceHelper
  include AccountHelper
  include(Change::ChangesTestHelper)
  include(Itil::AdminHelper)

  before(:each) do
    setup
    Sidekiq::Worker.clear_all
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_changes])
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
    stub_private_api
    allow_any_instance_of(Account).to receive(:change_list_enhancements?).and_return(true)
  end

  it 'should return 200 response' do
    get :api_association_fields, controller_params(type: :change)
    assert_response 200
  end

  it 'should send requester, services and associated_assets' do
    allow_any_instance_of(Account).to(receive(:department_search_enabled?).and_return(true))
    get :api_association_fields, controller_params(type: :change)
    assert_response 200
    assert JSON.parse(response.body).include?('requester')
    assert JSON.parse(response.body).include?('services')
    assert JSON.parse(response.body).include?('associated_assets')
  end

  it 'should not send choices for requester department when department search feature is enabled' do
    allow_any_instance_of(Account).to(receive(:department_search_enabled?).and_return(true))
    get :api_association_fields, controller_params(type: :change)
    assert_response 200
    assert JSON.parse(response.body)['requester'][2]['choices'].eql?([])
  end

  it 'should not include service item fields' do
    allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
    get :api_association_fields, controller_params(type: :change)
    assert_response 200
    assert JSON.parse(response.body)['service_item'].eql?(nil)
  end

  it 'should send feature required error when cmdb feature is not present' do
    allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
    get :api_association_fields, controller_params(type: :change)
    assert_response 403
  end

  context 'ITAM Advanced Filter for Change' do
    before_all do
      Account.current.enable_itam_powered_from_device42!
      Account.current.features.hardware_asset_management.create
    end

    after(:all) do
      Account.current.clear_itam_powered_from_device42!
      Account.current.features.hardware_asset_management.destroy
    end

    it 'should return 200 response' do
      get :api_association_fields, controller_params(type: :change)
      assert_response 200
      json_response = JSON.parse(response.body)
      expect(json_response['associated_inventory'].map { |hash| hash['name'] }).to eq(Itil::ApiChangeConstants::CHANGE_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS[:associated_inventory].map { |hash| hash[:name] })
      expect(json_response['impacted_itam_services'].map { |hash| hash['name'] }).to eq(Itil::ApiChangeConstants::CHANGE_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS[:impacted_itam_services].map { |hash| hash[:name] })
    end
  end
end

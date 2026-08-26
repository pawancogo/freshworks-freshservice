# frozen_string_literal: true
require 'spec_helper'
require 'support/itil/admin_helper'
require_relative '../../helpers/change/changes_test_helper.rb'

RSpec.describe Change::ChangeFilterViaDevopsAssociationsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include Change::ChangesTestHelper
  include JsonPattern
  include Itil::AdminHelper
  include WorkspaceHelper
  include ::WorkspacesHelper

  let(:change_access_agent) do
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci view_changes manage_changes delete_changes edit_changes])
    primary_workspace = Workspace.primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  before do
    setup
    Account.current.add_feature(:devops_platform)
    Account.current.add_feature(:itil_modules)
    log_in(change_access_agent)
    allow_any_instance_of(described_class).to receive(:api_current_user).and_return(change_access_agent)
    stub_public_api
  end

  def wrap_cname(params)
    { change: params }
  end

  def change
    Itil::Change.last || create_change(change_params)
  end

  def permissible_change
    @account.itil_changes.permissible(@agent).latest.first
  end

  it 'should return changes when external id gives back change ids' do
    allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return({ ids: [change.id] }.to_json)
    post(:index, construct_params({ type: 'CHANGE' }, post_params))
    assert_response(200)
    changes = parsed_response['changes']
    expect(changes).not_to be_empty
    expect(changes.first['id']).to eq(change.id)
  end

  it 'should return empty changes when external id gives back empty change ids' do
    allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return('{}')
    post(:index, construct_params({ type: 'CHANGE' }, post_params))
    assert_response(200)
    changes = parsed_response['changes']
    expect(changes).to be_empty
  end

  it 'should return error when input is incorrect for filtering changes via devops ids' do
    post(:index, construct_params({ type: 'CHANGE' }, nil))
    assert_response(400)
    match_json(expected_error)
  end

  def post_params
    {
      "devops_entities": [
        {
          "ids": [
            10
          ],
          "devops_type": 'work_item',
          "devops_source": 'azure_devops'
        }
      ]
    }
  end

  def expected_error
    {'description' => 'Validation failed', 'errors' => [{'code' => 'missing_field', 'field' => 'devops_entities', 'message' => 'It should be of type Array'}]}
  end
end

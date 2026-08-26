# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'Assignment Policy API', type: :request do
  include AgentHelper
  include UsersHelper
  include RolesHelper
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    @primary_workspace_id = Workspace.primary_workspace_display_id
    @assignment_role = create_role_via_service(
      privilege_list: %w[
        view_assignment_policies
        create_assignment_policies
        edit_assignment_policies
        delete_assignment_policies
      ],
      name: "Assignment Policy Role #{SecureRandom.hex(6)}"
    )
    @hr_workspace = @account.workspaces.create!(
      name: "HR Assignment Policy WS #{SecureRandom.hex(4)}",
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:hr],
      primary: false
    )
    @hr_workspace_id = @hr_workspace.display_id
    @it_agent = add_test_agent(
      @account,
      role: @assignment_role.id,
      workspace_info: [
        {
          workspace_id: @primary_workspace_id,
          observer_of: [],
          member_of: [],
          roles: [{ role_id: @assignment_role.id }]
        }
      ]
    )
    @account.clear_workspaces_from_cache
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  def json_headers_for(user)
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(user),
      'Authorization' => generate_authorization_header(user)
    }
  end

  def assignment_policies_path(workspace_id)
    "/api/_/ws/#{workspace_id}/assignment-policies"
  end

  def assignment_policy_payload(name_suffix: SecureRandom.hex(4))
    {
      name: "Assignment Policy #{name_suffix}",
      description: 'Integration test assignment policy',
      module_type: 'ticket',
      active: true,
      data: {
        assignment_config: {
          availability: true,
          load_score: 70,
          skill_score: 30
        },
        conditions: {
          all: [
            {
              name: 'priority',
              value: '4',
              operator: 'is',
              evaluate_on: 'ticket'
            }
          ]
        }
      }
    }
  end

  def create_assignment_policy_via_api(workspace_id:, headers:, name_suffix: SecureRandom.hex(4))
    post assignment_policies_path(workspace_id),
         params: { policy: assignment_policy_payload(name_suffix: name_suffix) }.to_json,
         headers: headers
  end

  before do
    make_account_current
    enable_feature(:route_iq)
    Account.current.remove_instance_variable(:@route_iq) if Account.current.instance_variable_defined?(:@route_iq)
  end

  shared_examples 'assignment policy view and create access' do |agent_type_label|
    it "#{agent_type_label} can list assignment policies" do
      get assignment_policies_path(workspace_id), headers: agent_headers

      expect(response).to have_http_status(:ok)
      body = parsed_response
      expect(body).to have_key('policies')
      expect(body['policies']).to be_an(Array)
      expect(body['meta']).to include('total_entries')
    end

    it "#{agent_type_label} can create an assignment policy" do
      policy_name = "Created by #{agent_type_label} #{SecureRandom.hex(4)}"

      create_assignment_policy_via_api(
        workspace_id: workspace_id,
        headers: agent_headers,
        name_suffix: policy_name
      )

      expect(response).to have_http_status(:created),
        "create failed (#{response.status}): #{response.body}"
      policy = parsed_response['policies']
      expect(policy).to be_a(Hash), "expected policies object in response: #{parsed_response.inspect}"
      expect(policy['name']).to eq("Assignment Policy #{policy_name}")
      expect(policy['module_type']).to eq('ticket')
    end
  end

  describe 'IT agent on primary workspace' do
    let(:workspace_id) { @primary_workspace_id }
    let(:agent_headers) { json_headers_for(@it_agent) }

    include_examples 'assignment policy view and create access', 'normal IT agent'
  end

  describe 'business agent on HR workspace', testID: '61827432' do
    let(:workspace_id) { @hr_workspace_id }
    let(:business_agent) do
      add_test_agent(
        @account,
        role: @assignment_role.id,
        license_type: Agent.license_types['business_agent'],
        workspace_info: [
          {
            workspace_id: @hr_workspace_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: @assignment_role.id }]
          }
        ]
      )
    end
    let(:agent_headers) { json_headers_for(business_agent) }

    before do
      stub_business_agent_addon_spec
    end

    include_examples 'assignment policy view and create access', 'business agent'
  end
end

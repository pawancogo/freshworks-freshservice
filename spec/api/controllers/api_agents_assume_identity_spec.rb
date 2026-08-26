# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiAgentsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include UsersHelper
  include RolesHelper
  include ClientHelper

  before { setup }

  def wrap_cname(params)
    { api_agent: params }
  end

  context 'ESM Enabled cases' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @new_workspace = create_workspace({})
      @ticket_role = create_role(privilege_list: %w[manage_tickets reply_ticket forward_ticket edit_note edit_conversation merge_or_split_ticket edit_ticket_properties manage_ticket_tasks view_time_entries edit_time_entries csat_response_view delete_ticket notify_oncall_responders])
    end

    describe '#assumable_agents' do
      it 'returns assumable agents as id, value, and text entries' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        stub_private_api

        current = add_test_agent(@account, role: Role.account_admin_role.id)
        assumable_user = add_test_agent(@account, role: Role.find_by(name: SpecConstants::AGENT).id)

        login_as(current)
        allow_any_instance_of(Agent).to receive(:assumable_agents).and_return([assumable_user])

        get :assumable_agents, params: construct_params({ id: current.id })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed = JSON.parse(response.body)
        expect(parsed).to eq(
          [
            {
              'id' => assumable_user.id.to_s,
              'value' => assumable_user.name,
              'text' => assumable_user.name
            }
          ]
        )
      ensure
        stub_public_api
      end

      it 'returns forbidden when id does not match the authenticated user' do
        allow_any_instance_of(ApiAgentsController).to receive(:allowed_to_access?).and_return(true)
        stub_private_api

        current = add_test_agent(@account, role: Role.account_admin_role.id)
        other = add_test_agent(@account, role: Role.account_admin_role.id)
        login_as(current)

        get :assumable_agents, params: construct_params({ id: other.id })[:params]

        expect(response).to have_http_status(403)
      ensure
        stub_public_api
      end
    end
  end
end

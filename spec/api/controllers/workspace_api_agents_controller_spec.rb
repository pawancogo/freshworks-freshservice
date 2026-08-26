# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/users_helper.rb')

RSpec.describe ApiAgentsController, type: :controller, v2_controller: true do
  include UsersHelper

  before { setup }

  def wrap_cname(params)
    { api_agent: params }
  end

  context 'ESM enabled accounts' do
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        @account.make_current

      end
    end

    it 'show API should not list pre migration user roles' do
      old_role = create_role(privilege_list: Helpdesk::Roles::ACCOUNT_ADMINISTRATOR,
        modules_scope: Role.get_scopes(Helpdesk::Roles::ACCOUNT_ADMINISTRATOR))

      admin_role = create_role(privilege_list: Helpdesk::Roles::ACCOUNT_ADMIN_ESM,
        modules_scope: Role.get_scopes(Helpdesk::Roles::ACCOUNT_ADMIN_ESM),
        role_type: Role::ROLE_TYPES[:admin])
      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      admin_user = add_test_esm_agent(@account, ws_info)

      UserRole.upsert({user_id: admin_user.id, role_id: old_role.id, scope: 0, group_id: nil, workspace_id: nil})

      log_in(admin_user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(admin_user.single_access_token, 'X')

      request_params = begin
        remove_wrap_params
        {id: admin_user.id, version: 'v2', format: :json, per_page: 100}
      end

      get(:show, params: request_params)

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      ur = resp.dig('agent', 'roles')
      incorrect_user_role = ur.detect { |e| e['role_id'] == old_role.id }
      expect(incorrect_user_role).to be_blank
    end
  end
end

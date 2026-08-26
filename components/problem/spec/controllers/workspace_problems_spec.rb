# frozen_string_literal: true
require Rails.root.join('components/problem/spec/spec_helper.rb')
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')
require Rails.root.join('spec/support/group_helper.rb')
require Rails.root.join('spec/support/itil/problem_helper.rb')

describe Problem::ProblemsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include RolesHelper
  include UsersHelper
  include GroupHelper
  include Itil::ProblemHelper

  setup :activate_authlogic

  context 'workspace problems' do
    before_all do
      @account.reload.make_current

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @ws2 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @view_role = create_role(privilege_list: ['view_problems'])
      @manage_role = create_role(privilege_list: ['manage_problems'])
      @delete_role = create_role(privilege_list: ['delete_problems'])
    end

    after(:all) do
      @account.reload.make_current
      RoleDeleteService.new({role_obj: @view_role}).call
      RoleDeleteService.new({role_obj: @manage_role}).call
      RoleDeleteService.new({role_obj: @delete_role}).call
    end

    before(:each) do
      @account.reload.make_current
      Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
    end

    after(:each) do
      @account.reload.make_current
    end

    it 'should be visible based on workspace privilege' do
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }

      problem1 = create_problem(workspace_id: @ws1.display_id, requester_id: requester.id)
      problem2 = create_problem(workspace_id: @ws2.display_id, requester_id: requester.id)

      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      get :index, controller_params({ type: 'PROBLEM', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(problem1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(problem2.subject), Regexp::IGNORECASE)
    ensure
      [problem1, problem2].each { |e| e.try(:destroy) }
    end

    it 'should be visible based on workspace privilege at group level' do
      group1 = create_group(@account, workspace_id: @ws1.display_id)
      group2 = create_group(@account, workspace_id: @ws1.display_id)
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [group1.id],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]}
        ]
      }

      problem1 = create_problem({workspace_id: @ws1.display_id, requester_id: requester.id}, group1)
      problem2 = create_problem({workspace_id: @ws1.display_id, requester_id: requester.id}, group2)

      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      get :index, controller_params({ type: 'PROBLEM', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(problem1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(problem2.subject), Regexp::IGNORECASE)
    ensure
      [problem1, problem2, group1, group2].each { |e| e.try(:destroy) }
    end

    it 'should be visible based on workspace privilege at assigned item level' do
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)

      problem1 = create_problem(workspace_id: @ws1.display_id, requester_id: requester.id, owner_id: user.id)
      problem2 = create_problem(workspace_id: @ws1.display_id, requester_id: requester.id)

      log_in(user)
      get :index, controller_params({ type: 'PROBLEM', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(problem1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(problem2.subject), Regexp::IGNORECASE)
    ensure
      [problem1, problem2].each { |e| e.try(:destroy) }
    end
  end
end

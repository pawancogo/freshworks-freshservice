# frozen_string_literal: true

require 'spec_helper'

describe ActivitiesLog::Transformers::ActivityTransformer do
  let(:service) { described_class.new }
  let(:automator_id) { rand(1..10) }
  let(:automator_name) { Faker::Lorem.word }
  let(:workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

  setup :activate_authlogic
  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  describe "#workspace_url_generator" do
    it 'returns url with primary workspace_id in single workspace mode' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
      workspace_id = Workspace.primary_workspace_display_id
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq("/ws/#{workspace_id}/test_url")
    end

    it 'returns url with workspace_id given in param when given' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      custom_workspace_id = 5
      result = service.workspace_url_generator('/test_url', workspace_id: custom_workspace_id)
      expect(result).to eq("/ws/#{custom_workspace_id}/test_url")
    end

    it 'returns url with current workspace_id when no specific id given' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      current_workspace = double("Workspace", display_id: 5)
      allow(Workspace).to receive(:current).and_return(current_workspace)
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq("/ws/5/test_url")
    end

    it 'returns url with primary workspace_id when no current workspace but a primary workspace exists' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      allow(Workspace).to receive(:current).and_return(nil)
      primary_workspace = double("Workspace", display_id: 2, primary: true,
                                 template_type: nil, make_current: double("Workspace", display_id: 2))
      regular_workspace = double("Workspace", display_id: 3, primary: false,
                                 template_type: nil, make_current: nil)
      workspaces = [regular_workspace, primary_workspace]
      allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(workspaces)
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq("/ws/2/test_url")
    end

    it 'returns url with global template workspace_id when no current or primary workspace exists' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      allow(Workspace).to receive(:current).and_return(nil)
      global_workspace = double("Workspace", display_id: 1, primary: false,
                                template_type: Workspace::TEMPLATE_TYPE[:global],
                                make_current: double("Workspace", display_id: 1))
      regular_workspace = double("Workspace", display_id: 3, primary: false,
                                 template_type: nil, make_current: nil)
      workspaces = [regular_workspace, global_workspace]
      allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(workspaces)
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq("/ws/1/test_url")
    end

    it 'returns url with first available workspace_id when no current, primary, or global workspace exists' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      allow(Workspace).to receive(:current).and_return(nil)
      first_workspace = double("Workspace", display_id: 1, primary: false,
                               template_type: nil, make_current: double("Workspace", display_id: 1))
      second_workspace = double("Workspace", display_id: 3, primary: false,
                                template_type: nil, make_current: nil)
      workspaces = [first_workspace, second_workspace]
      allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(workspaces)
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq("/ws/1/test_url")
    end

    it 'returns the original url unchanged when no workspace_id can be determined' do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      allow(Workspace).to receive(:current).and_return(nil)
      allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return([])
      result = service.workspace_url_generator('/test_url')
      expect(result).to eq('/test_url')
    end
  end

  describe "#generate_link" do
    context 'when rule type is alert automator' do
      it 'return url for alert automator' do
        args = { type: :rule, rule_type: Va::Config::ALERT_WORKFLOW, name: automator_name, id: automator_id, workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href='/ws/#{workspace_id}/admin/alert_automators/#{automator_id}'>#{automator_name}</a>")
      end
    end
    context 'when rule type is task automator' do
      it 'return url with ws id for task automator' do
        args = { type: :rule, rule_type: Va::Config::TASK_WORKFLOW, name: automator_name, id: automator_id, workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href='/ws/#{workspace_id}/admin/task_automators/#{automator_id}'>#{automator_name}</a>")
      end
    end
    context 'when rule type is ticket workflow' do
      it 'return no exception if workspace_id param is nil' do
        args = { type: :rule, rule_type: Va::Config::TICKET_WORKFLOW, name: automator_name, id: automator_id, workspace_id: nil }
        result = service.generate_link(args)
        value = "<a target='_blank' href='/ws/#{workspace_id}/admin/ticket_automators/#{automator_id}'>#{automator_name}</a>"
        expect(result).to include(value)
      end
    end

    context 'when account is in ITSM mode' do
      context 'when rule type is requester_groups' do
        context 'when account is in single workspace mode' do
          before { allow(Workspace).to receive(:single_workspace_mode).and_return(true) }

          it 'return url for edit requester groups' do
            args = { type: :requester_groups, name: automator_name, id: automator_id }
            result = service.generate_link(args)
            value = "<a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/itil/requester_groups/#{automator_id}/edit'>#{automator_name}</a>"
            expect(result).to include(value)
          end
        end

        context 'when account is in multi workspace mode' do
          before do
            allow(Workspace).to receive(:single_workspace_mode).and_return(false)
            allow(Workspace).to receive(:multi_workspace_mode).and_return(true)
            allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([2, 3])
          end

          it 'return url for edit requester groups' do
            args = { type: :requester_groups, name: automator_name, id: automator_id }
            result = service.generate_link(args)
            value = "<a target='_blank' href='/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/itil/requester_groups/#{automator_id}/edit'>#{automator_name}</a>"
            expect(result).to include(value)
          end
        end

        context 'when central payload has workspace_id' do
          it 'return url for edit requester groups' do
            args = { type: :requester_groups, name: automator_name, id: automator_id, workspace_id: workspace_id }
            result = service.generate_link(args)
            value = "<a target='_blank' href='/ws/#{workspace_id}/itil/requester_groups/#{automator_id}/edit'>#{automator_name}</a>"
            expect(result).to include(value)
          end
        end
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      it 'return url for edit requester groups' do
        args = { type: :requester_groups, name: automator_name, id: automator_id, workspace_id: workspace_id }
        result = service.generate_link(args)
        value = "<a target='_blank' href='/ws/#{workspace_id}/itil/requester_groups/#{automator_id}/edit'>#{automator_name}</a>"
        expect(result).to include(value)
      end
    end

    context 'when type is associate/disassociate' do
      it 'return url for associate' do
        args = { type: :associate, url: 'https://dummy.com/12', id: 12 }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href='#{args[:url]}'>##{args[:id]}</a>")
      end

      it 'return url for disassociate' do
        args = { type: :disassociate, url: 'https://dummy.com/12', id: 12 }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href='#{args[:url]}'>##{args[:id]}</a>")
      end

      it 'return url for user' do
        args = { type: :user, url: 'https://dummy.com/12', id: 12, name: 'username' }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href='/users/#{args[:id]}'>#{args[:name]}</a>")
      end
    end

    context 'when type is user and mode is msp', account_mode: :msp do
      it 'return user url for user for msp moder' do
        system_user = @account.system_user_from_cache
        client = instance_double(Workspace, display_id: 123)
        allow(::User).to receive(:find_by).with(id: @agent.id).and_return(@agent)
        allow(::User).to receive(:find_by).with(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).and_return(system_user)
        allow(@agent).to receive(:client).and_return(client)
        args = { type: :user, url: 'https://dummy.com/12', id: @agent.id, name: 'username' }
        result = service.generate_link(args)
        expected_path = "<a target='_blank' href='/users/#{@agent.id}'>#{args[:name]}</a>"
        expect(result).to eq(expected_path)
      end

      it 'return contact  user for msp moder' do
        system_user = @account.system_user_from_cache
        client = instance_double(Workspace, display_id: 123)
        allow(::User).to receive(:find_by).with(id: @agent.id).and_return(@agent)
        allow(::User).to receive(:find_by).with(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).and_return(system_user)
        allow_any_instance_of(User).to receive(:agent?).and_return(false)
        allow(@agent).to receive(:client).and_return(client)
        args = { type: :user, url: 'https://dummy.com/12', id: @agent.id, name: 'username' }
        result = service.generate_link(args)
        expected_path = "<a target='_blank' href='/a/clients/#{client.display_id}?current_tab=contacts&selected_item=#{@agent.id}'>#{args[:name]}</a>"
        expect(result).to eq(expected_path)
      end
    end

    context 'when type is journey_request' do
      it 'returns url for journey request' do
        journey_request_id = 123
        journey_request_name = 'Test Journey Request'
        args = { type: :journey_request, id: journey_request_id, name: journey_request_name }
        result = service.generate_link(args)
        expected_url = "<a target='_blank' href='/a/journeys/requests/#{journey_request_id}' rel='noreferrer'>#{journey_request_name}(#JNY-#{journey_request_id})</a>"
        expect(result).to eq(expected_url)
      end
    end

    context 'when type is change_risk_policy' do
      it 'returns react admin link for change risk policy' do
        args = { type: :change_risk_policy, id: 88, name: 'Major policy', workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("rel='noopener'", 'Major policy', '/admin/change-risk-policies/88/edit-policy')
      end
    end

    context 'when type is change_risk_profile' do
      it 'returns react admin link for change risk profile' do
        args = { type: :change_risk_profile, id: 9, name: 'Ops profile', workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("rel='noopener'", 'Ops profile', '/admin/change-risk-policies/9/edit-risk-profile')
      end
    end
  end

  describe '#construct_modern_ui_url' do
    context 'when current_tab is present' do
      it 'should give modern UI url with current_tab query param' do
        result = service.construct_modern_ui_url('tickets', '123', 'tasks')
        expect(result).to eq('/a/tickets/123?current_tab=tasks')
      end
    end

    context 'when current_tab is not present' do
      it 'should give modern UI url without current_tab query param' do
        result = service.construct_modern_ui_url('tickets', '123')
        expect(result).to eq('/a/tickets/123')
      end
    end
  end

  describe '#generate_department_link' do
    let(:department_id) { 123 }
    let(:department_name) { 'Test Department' }
    let(:workspace_id) { 456 }

    context 'when account is in ITSM mode' do
      it 'generates ITSM department URL' do
        args = { id: department_id, name: department_name, workspace_id: workspace_id }
        result = service.generate_department_link(args)
        expected_url = "<a target='_blank' href='/itil/departments/#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end

      it 'generates ITSM department URL when workspace_id is nil' do
        args = { id: department_id, name: department_name, workspace_id: nil }
        result = service.generate_department_link(args)
        expected_url = "<a target='_blank' href='/itil/departments/#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      it 'generates MSP client URL with department tab' do
        args = { id: department_id, name: department_name, workspace_id: workspace_id }
        result = service.generate_department_link(args)
        expected_url = "<a target='_blank' href='/a/clients/#{workspace_id}?current_tab=departments&selected_item=#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end

      it 'falls back to ITSM URL when workspace_id is nil' do
        args = { id: department_id, name: department_name, workspace_id: nil }
        result = service.generate_department_link(args)
        expected_url = "<a target='_blank' href='/itil/departments/#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end
    end
  end

  describe '#system_user?' do
    let(:system_user) { @account.system_user_from_cache }

    before do
      # Ensure system_user_from_cache is properly stubbed
      allow(Account.current).to receive(:system_user_from_cache).and_return(system_user)
    end

    it 'returns true when user_id matches system user id' do
      result = service.system_user?(system_user.id)
      expect(result).to eq(true)
    end

    it 'returns false when user_id does not match system user id' do
      result = service.system_user?(@agent.id)
      expect(result).to eq(false)
    end

    it 'returns false when user_id is nil' do
      result = service.system_user?(nil)
      expect(result).to eq(false)
    end

    it 'handles when system_user_from_cache returns nil' do
      allow(Account.current).to receive(:system_user_from_cache).and_return(nil)
      result = service.system_user?(@agent.id)
      expect(result).to eq(false)
    end
  end

  describe '#generate_link for system user' do
    let(:system_user) { @account.system_user_from_cache }

    context 'when account is in ITSM mode' do
      it 'generates link for system user' do
        args = { type: :user, id: system_user.id, name: system_user.name }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href=")
        expect(result).to include("#{system_user.name}</a>")
      end

      it 'generates link for regular user' do
        args = { type: :user, id: @agent.id, name: @agent.name }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href=")
        expect(result).to include("#{@agent.name}</a>")
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      it 'renders system user as bold text without link' do
        allow(::User).to receive(:find_by).with(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).and_return(system_user)
        args = { type: :user, id: system_user.id, name: system_user.name }
        result = service.generate_link(args)
        expect(result).to eq("<b>#{system_user.name}</b>")
        expect(result).not_to include("<a target='_blank'")
      end

      it 'generates link for regular user' do
        allow(::User).to receive(:find_by).with(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).and_return(system_user)
        client = instance_double(Workspace, display_id: 123)
        allow(::User).to receive(:find_by).with(id: @agent.id).and_return(@agent)
        allow_any_instance_of(User).to receive(:agent?).and_return(false)
        allow(@agent).to receive(:client).and_return(client)
        args = { type: :user, id: @agent.id, name: @agent.name }
        result = service.generate_link(args)
        expect(result).to include("<a target='_blank' href=")
        expect(result).to include("#{@agent.name}</a>")
      end
    end
  end

  describe '#generate_link for agent group' do
    let(:group_id) { 123 }
    let(:group_name) { 'Test Agent Group' }
    let(:workspace_id) { 456 }

    context 'when account is in ITSM mode' do
      it 'generates agent group URL with provided workspace_id' do
        args = { type: :group, id: group_id, name: group_name, workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("/ws/#{workspace_id}/admin/agent_groups/#{group_id}")
        expect(result).to include(group_name)
      end

      it 'generates simple agent group URL when workspace_id is nil' do
        args = { type: :group, id: group_id, name: group_name, workspace_id: nil }
        result = service.generate_link(args)
        expect(result).to include("/groups/#{group_id}")
        expect(result).to include(group_name)
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      it 'generates agent group URL with global workspace display_id' do
        args = { type: :group, id: group_id, name: group_name, workspace_id: workspace_id }
        result = service.generate_link(args)
        expect(result).to include("/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/admin/agent_groups/#{group_id}")
        expect(result).to include(group_name)
      end

      it 'generates simple agent group URL when workspace_id is nil' do
        args = { type: :group, id: group_id, name: group_name, workspace_id: nil }
        result = service.generate_link(args)
        expect(result).to include("/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/admin/agent_groups/#{group_id}")
        expect(result).to include(group_name)
      end
    end
  end

  describe '#generate_link for department' do
    let(:department_id) { 123 }
    let(:department_name) { 'Test Department' }
    let(:workspace_id) { 456 }

    context 'when account is in ITSM mode' do
      it 'generates ITSM department URL' do
        args = { type: :department, id: department_id, name: department_name, workspace_id: workspace_id }
        result = service.generate_link(args)
        expected_url = "<a target='_blank' href='/itil/departments/#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      it 'generates MSP client URL with departments tab' do
        args = { type: :department, id: department_id, name: department_name, workspace_id: workspace_id }
        result = service.generate_link(args)
        expected_url = "<a target='_blank' href='/a/clients/#{workspace_id}?current_tab=departments&selected_item=#{department_id}'>#{department_name}</a>"
        expect(result).to eq(expected_url)
      end
    end
  end
end

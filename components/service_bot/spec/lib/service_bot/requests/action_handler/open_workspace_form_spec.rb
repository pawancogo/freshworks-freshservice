# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Requests::ActionHandler::OpenWorkspaceForm do
  include WorkspaceHelper

  def params
    {
      'teamsPayload': {
        '0': '{',
        '1': '}',
        'query_text': 'raise'
      },
      'meta': {
        'emailId': User.current.email,
        'accountId': Account.current.id,
        'message_owner_emailId': User.current.email
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form',
      'subdomain': 'channel-us'
    }.with_indifferent_access
  end

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  describe '#call' do
    context 'when esm_workspace_enabled? is true' do

      before do

      end

      context 'when account is msteams v2, account is in multiworkspace mode, complex fields are not added' do
        it 'opens the workspace form' do
          @account.clear_workspaces_from_cache
          @account.main_portal_from_cache.make_current
          add_new_user(@account).make_current
          @account.clear_ticket_fields_from_cache
          @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
          allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([2, 3])
          open_workspace_form = ServiceBot::Requests::ActionHandler::OpenWorkspaceForm.new(params: params).call
          expect(open_workspace_form.keys).to match_array(%w(taskType type meta template values))
          expect(open_workspace_form['template']).to eq(ServiceBot::Template.new(template: :incident_workspace_form).call)
        end
      end

      context 'when account is msteams v1, account is in multiworkspace mode' do
        it 'calls open ticket form' do
          @agent.make_current
          Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
          @account.main_portal_from_cache.make_current
          @account.clear_ticket_fields_from_cache
          @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
          expect_any_instance_of(ServiceBot::Requests::ActionHandler::OpenTicketForm).to receive(:call).once
          ServiceBot::Requests::ActionHandler::OpenWorkspaceForm.new(params: params).call
        end
      end

      context 'when user is an agent and account has draft workspaces' do
        it 'returns active and draft workspaces' do
          @agent.make_current
          @account.clear_workspaces_from_cache
          ws = create_workspaces({ state: Workspace::WORKSPACE_STATE[:draft] })
          ws.populate_workspace_privilege
          obj = ServiceBot::Requests::ActionHandler::OpenWorkspaceForm.new(params: params)
          expect(obj.send(:choices).count).to eq(2)
        end
      end

      context 'when user is an requester and account has draft workspaces' do
        it 'returns active workspaces' do
          @account.clear_workspaces_from_cache
          create_workspaces({ state: Workspace::WORKSPACE_STATE[:draft] })
          add_new_user(@account, { active: true }).make_current
          obj = ServiceBot::Requests::ActionHandler::OpenWorkspaceForm.new(params: params)
          expect(obj.send(:choices).count).to eq(1)
        end
      end
    end

    context 'when account is msteams v2, account is in multiworkspace mode, complex fields are added' do
      it 'opens the incident form' do
        @account.main_portal_from_cache.make_current
        add_new_user(@account).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(true)
        expect_any_instance_of(ServiceBot::Requests::ActionHandler::OpenTicketForm).to receive(:call).once
        ServiceBot::Requests::ActionHandler::OpenWorkspaceForm.new(params: params).call
      end
    end
  end
end

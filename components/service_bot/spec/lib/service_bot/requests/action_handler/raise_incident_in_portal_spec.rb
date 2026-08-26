# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal do
  include WorkspaceHelper
  def params(workspace_id: nil)
    {
      'trace_id': '28a3fc04-a2a4-4a83-a0a2-3e2102d02783',
      'account_id': @account.id,
      'is_helpful': false,
      'query_text': 'summa issues',
      'task_action': 'open_ticket_form',
      'type': 'task/fetch',
      'teamsPayload': {
        'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69',
        'account_id': @account.id,
        'is_helpful': false,
        'query_text': 'summa issues',
        'task_action': 'open_ticket_form',
        'type': 'task/fetch',
        'description': 'summa issues',
        'requester': @agent.email,
        'workspace_id': workspace_id
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when workspace is present in the payload' do
      it 'opens the raise a ticket in portal form with workspace information' do

        workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        @account.main_portal_from_cache.make_current
        @agent.make_current
        raise_incident_in_portal = ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal.new(params: params(workspace_id: workspace.display_id)).call
        expect(raise_incident_in_portal.keys).to match_array(%w(taskType type meta template values))
        expect(raise_incident_in_portal['template']).to eq(ServiceBot::Template.new(template: :raise_incident_in_portal).call)
        expect(raise_incident_in_portal['values']['translations'].keys).to match_array(%w(raise_a_ticket raise_incident_in_portal))
        expect(raise_incident_in_portal['values']['meta'].keys).to match_array(%w(back new_ticket_url workspace_id workspace_label workspace_name description))
        expect(raise_incident_in_portal['values']['meta']['workspace_name']).to eq('IT')
      end
    end

    context 'when workspace is present in the payload and portal_v2? is enabled' do
      it 'opens the raise a ticket in portal form with workspace_id in the URL' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        workspace = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, name: 'IT' }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        @account.main_portal_from_cache.make_current
        @agent.make_current
        raise_incident_in_portal = ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal.new(params: params(workspace_id: workspace.display_id)).call
        expect(raise_incident_in_portal['values']['meta']['new_ticket_url']).to eq('https://localhost.freshgenie.com/support/tickets/new?description=summa+issues&is_helpful=false&query_text=summa+issues&trace_id=7eb2f31b-f48a-4015-8cb2-edefa40d0b69&workspace_id=1')
      end
    end

    context 'when workspace is not present in the payload' do
      it 'opens the raise a ticket in portal form without workspace information' do
        @account.main_portal_from_cache.make_current
        @agent.make_current
        raise_incident_in_portal = ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal.new(params: params).call
        expect(raise_incident_in_portal.keys).to match_array(%w(taskType type meta template values))
        expect(raise_incident_in_portal['template']).to eq(ServiceBot::Template.new(template: :raise_incident_in_portal).call)
        expect(raise_incident_in_portal['values']['translations'].keys).to match_array(%w(raise_a_ticket raise_incident_in_portal))
        expect(raise_incident_in_portal['values']['meta'].keys).to match_array(%w(back new_ticket_url workspace_id workspace_label workspace_name description))
        expect(raise_incident_in_portal['values']['meta'][:workspace_name]).to be nil
      end
    end
  end
end

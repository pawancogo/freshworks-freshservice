# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams do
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
      it 'opens the raise a ticket in teams with workspace information' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)

        workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        @account.main_portal_from_cache.make_current
        @agent.make_current
        raise_incident_in_teams = ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams.new(params: params(workspace_id: workspace.display_id)).call
        expect(raise_incident_in_teams.keys).to match_array(%w(taskType type meta template values))
        expect(raise_incident_in_teams['template']).to eq(ServiceBot::Template.new(template: :incident_form).call)
        expect(raise_incident_in_teams['values']['translations'].keys).to match_array(%w(requester subject description submit))
        expect(raise_incident_in_teams['values']['meta'].keys).to match_array(%w(account_id ask_feedback back is_helpful workspace_id workspace_label workspace_name trace_id description conversation_id))
        expect(raise_incident_in_teams['values']['meta']['workspace_name']).to eq('IT')
      end
    end

    context 'when workspace is not present in the payload' do
      it 'opens the raise a ticket in teams form without workspace information' do
        @account.main_portal_from_cache.make_current
        @agent.make_current
        raise_incident_in_teams = ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams.new(params: params).call
        expect(raise_incident_in_teams.keys).to match_array(%w(taskType type meta template values))
        expect(raise_incident_in_teams['template']).to eq(ServiceBot::Template.new(template: :incident_form).call)
        expect(raise_incident_in_teams['values']['translations'].keys).to match_array(%w(requester subject description submit))
        expect(raise_incident_in_teams['values']['meta'].keys).to match_array(%w(account_id ask_feedback back is_helpful workspace_id workspace_label workspace_name trace_id description conversation_id))
        expect(raise_incident_in_teams['values']['meta'][:workspace_name]).to be nil
      end
    end
  end
end

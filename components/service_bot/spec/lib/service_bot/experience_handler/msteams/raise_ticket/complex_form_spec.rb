# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm do
  include RaiseTicketPayloadHelper
  include WorkspaceHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  def expected_payload
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "You can raise a request for the issue **\"raise\"** from the portal.", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.OpenUrl", "title" => "Raise a ticket ↗️", "url" => "https://localhost.freshgenie.com/support/tickets/new?conversation_id=b075179c-c9cb-4e24-9c9a-3ef432279aa9&description=raise&is_helpful=false&query_text=raise&trace_id=abc1234" }] }] }] }
  end

  def expected_ws_payload
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "TextBlock", "text" => "Workspace", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "IT", "wrap" => true }, { "type" => "Container", "spacing" => "Extralarge", "items" => [{ "type" => "TextBlock", "text" => "You can raise a request for the issue **\"raise\"** from the portal.", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "associatedInputs" => "none", "title" => "Back", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "channel_unique_id" => nil, "description" => "raise" } }, { "type" => "Action.OpenUrl", "title" => "Raise a ticket ↗️", "url" => "https://localhost.freshgenie.com/support/tickets/new?conversation_id=b075179c-c9cb-4e24-9c9a-3ef432279aa9&description=raise&is_helpful=false&query_text=raise&trace_id=abc1234" }] }] }] }
  end

  def expected_payload_with_ws_id
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "TextBlock", "text" => "Workspace", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "IT", "wrap" => true }, { "type" => "Container", "spacing" => "Extralarge", "items" => [{ "type" => "TextBlock", "text" => "You can raise a request for the issue **\"raise\"** from the portal.", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "associatedInputs" => "none", "title" => "Back", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "channel_unique_id" => nil, "description" => "raise" } }, { "type" => "Action.OpenUrl", "title" => "Raise a ticket ↗️", "url" => "https://localhost.freshgenie.com/support/tickets/new?conversation_id=b075179c-c9cb-4e24-9c9a-3ef432279aa9&description=raise&is_helpful=false&query_text=raise&trace_id=abc1234&workspace_id=2" }] }] }] }
  end

  context 'when scope is DM' do
    context 'when payload contains workspace_id' do
      it 'should return complex form template with workspace name in the form' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        workspace = Workspace.primary_workspace.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
        expect(template[:view][:task][:value][:card][:content]).to eq(expected_ws_payload)
      end
    end

    context 'when payload does not contain workspace_id' do
      it 'should return complex form template with workspace name in the form' do
        template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: payload).call
        expect(template[:view][:task][:value][:card][:content]).to eq(expected_payload)
      end
    end
  end

  context 'when scope is GROUP' do
    it 'should return complex form template' do
      template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: payload({ scope: 'GROUP' })).call
      expect(template[:view][:task][:value][:card][:content]).to eq(expected_payload)
    end
  end

  context 'when payload contains workspace_id and support_v2? is enabled' do
    context 'when workspace is in active state' do
      it 'returns complex form template with workspace_id in the URL' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        workspace = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, name: 'IT' }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
        expect(template[:view][:task][:value][:card][:content]).to eq(expected_payload_with_ws_id)
      end
    end

    context 'when workspace is in draft state' do
      it 'returns complex form template without workspace_id in the URL' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        workspace = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, name: 'IT', state: Workspace::WORKSPACE_STATE[:draft] }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
        expect(template[:view][:task][:value][:card][:content]).to eq(expected_ws_payload)
      end
    end
  end
end

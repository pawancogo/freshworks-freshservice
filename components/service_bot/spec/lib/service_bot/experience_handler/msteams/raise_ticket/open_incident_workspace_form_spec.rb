# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm do
  include RaiseTicketPayloadHelper
  include WorkspaceHelper

  before(:each) do
    @account.make_current
    @agent.make_current
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
  end

  def workspace_form_response(action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_DM')
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Raise a Ticket", "weight" => "Bolder", "size" => "Large", "spacing" => "ExtraLarge", "height" => "stretch" }] }, { "type" => "Container", "items" => [{ "type" => "Input.ChoiceSet", "label" => "Workspace", "id" => "workspace_id", "wrap" => true, "placeholder" => "Pick an option", "choices" => [{ "title" => "IT", "value" => 2 }], "isRequired" => false, "errorMessage" => "This field is required" }] }], "actions" => [{ "type" => "Action.Submit", "title" => "Continue", "data" => { "msteams" => { "type" => "task/fetch" }, "account_id" => 1, "trace_id" => "abc1234", "is_helpful" => false, "ask_feedback" => nil, "channel_unique_id" => nil, "action_id" => action_id, "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "description" => "raise", "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal" } }] } } }, type: "continue" }, responseType: "task" } }
  end

  context 'when esm_workspace_enabled? is true' do
    context 'when account is in multi workspace mode, complex fields are not added and scope is DM' do
      it 'opens the workspace form' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        open_workspace_form = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
        expect(open_workspace_form.send(:workspace_selection_form)).to eq(workspace_form_response)
        open_workspace_form.call
      end
    end

    context 'when account is in multi workspace mode is true and scope is GROUP' do
      it 'opens the workspace form' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:primary_workspace).and_return(Workspace.primary_workspace.make_current)
        open_workspace_form = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'GROUP' }))
        open_workspace_form.call
        expect(open_workspace_form.send(:workspace_selection_form)).to eq(workspace_form_response(action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_GROUP'))
      end
    end

    context 'when account is in multi workspace mode and scope is DM' do
      it 'opens the workspace form with prefilled forms' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        open_workspace_form = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal', action_id: 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET' }))
        expect(open_workspace_form.send(:workspace_selection_form)).to eq(workspace_form_response)
        open_workspace_form.call
      end

      it 'requests ConvSummary when building the workspace selector for admissions' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

        summary = instance_double(ServiceBot::Freddy::ConvSummary, call: true)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(summary)

        form = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(
          params: payload({ scope: 'personal', action_id: 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET' })
        )
        form.send(:workspace_selection_form)

        expect(summary).to have_received(:call)
      end

      it 'skips ConvSummary when Agent Studio is enabled' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm)
          .to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)

        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)

        ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(
          params: payload({ scope: 'personal', action_id: 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET' })
        ).send(:workspace_selection_form)
      end

      it 'skips ConvSummary when action_id is not admissions action' do
        @account.clear_workspaces_from_cache
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)

        ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(
          params: payload({ scope: 'personal', action_id: 'SOME_OTHER_ACTION' })
        ).send(:workspace_selection_form)
      end
    end

    context 'when account is in single workspace mode and is true' do
      it 'calls open ticket form' do
        Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm).to receive(:call).once
        ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' })).call
      end
    end

    context 'when user is an agent and account has draft workspaces' do
      it 'returns active and draft workspaces' do
        @account.clear_workspaces_from_cache
        ws = create_workspaces({ state: Workspace::WORKSPACE_STATE[:draft] })
        @account.main_portal_from_cache.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        ws.populate_workspace_privilege
        obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
        expect(obj.send(:choices).count).to eq(2)
      end
    end

    context 'when user is an requester and account has draft workspaces' do
      it 'returns active workspaces' do
        @account.clear_workspaces_from_cache
        create_workspaces({ state: Workspace::WORKSPACE_STATE[:draft] })
        @account.main_portal_from_cache.make_current
        add_new_user(@account, { active: true }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
        expect(obj.send(:choices).count).to eq(1)
      end
    end
  end

  context 'when esm_workspace_enabled? is false' do
    it 'calls open ticket form' do
      Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @account.main_portal_from_cache.make_current
      @agent.make_current
      expect_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm).to receive(:call).once
      ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' })).call
    end
  end

  context 'when account is in multi workspace mode is true, complex fields are added and scope is DM' do
    it 'opens the incident form' do
      @account.clear_workspaces_from_cache
      @account.main_portal_from_cache.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(true)
      expect_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm).to receive(:call).once
      open_workspace_form = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
      open_workspace_form.call
    end
  end

  context 'when esm_workspace_preview? is true' do
    it 'return workspace field' do
      ws = create_workspaces({ state: Workspace::WORKSPACE_STATE[:active] })
      @account.main_portal_from_cache.make_current
      @draft_ws_member = add_new_user(@account, { active: true, workspace_info: [
        { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [] }
      ] }).make_current
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:single_workspace_mode?).and_return(true)
      allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(true)
      obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
      expect(obj.send(:workspace_field_visible?)).to eq(true)
    end

    it 'returns active and draft workspaces if agent is a workspace member' do
      ws = create_workspaces({ state: Workspace::WORKSPACE_STATE[:draft] })
      @account.main_portal_from_cache.make_current
      @draft_ws_member = add_test_agent(@account, { active: true, workspace_info: [
        { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [] }
      ] }).make_current
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm.new(params: payload({ scope: 'personal' }))
      expect(obj.send(:choices).count).to eq(2)
    end
  end
end

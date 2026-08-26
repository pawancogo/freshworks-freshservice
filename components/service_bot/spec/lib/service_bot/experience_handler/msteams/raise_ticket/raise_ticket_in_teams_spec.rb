# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams do
  include RaiseTicketPayloadHelper
  include WorkspaceHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  def expected_payload_group
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "Container", "items" => [{ "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Description", "id" => "description", "isMultiline" => true, "value" => "raise", "maxLength" => 65535, "isRequired" => true, "wrap" => true, "placeholder" => nil, "errorMessage" => "This field is required" }] }] }], "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "account_id" => 1, "trace_id" => "abc1234", "is_helpful" => false, "ask_feedback" => nil, "channel_unique_id" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal", "workspace_id" => nil } }] }
  end

  def expected_ws_payload_dm
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "TextBlock", "text" => "Workspace", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "IT", "wrap" => true }, { "text" => "⚠️ I wasn't able to fill in all the required details. Can you please complete the form to proceed?", "type" => "TextBlock", "wrap" => true }, { "type" => "Container", "spacing" => "Extralarge", "items" => [{ "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Subject", "id" => "subject", "isMultiline" => false, "value" => "", "maxLength" => 255, "isRequired" => true, "wrap" => true, "placeholder" => nil, "errorMessage" => "This field is required" }] }] }], "actions" => [{ "type" => "Action.Submit", "associatedInputs" => "none", "title" => "Back", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "description" => "raise" } }, { "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "account_id" => 1, "trace_id" => "abc1234", "is_helpful" => false, "ask_feedback" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "workspace_id" => Workspace.current.display_id } }] }
  end

  def expected_ws_payload_without_warning_dm
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "type" => "TextBlock", "text" => "Workspace", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "IT", "wrap" => true }, { "type" => "Container", "spacing" => "Extralarge", "items" => [{ "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Subject", "id" => "subject", "isMultiline" => false, "value" => "", "maxLength" => 255, "isRequired" => true, "wrap" => true, "placeholder" => nil, "errorMessage" => "This field is required" }] }] }], "actions" => [{ "type" => "Action.Submit", "associatedInputs" => "none", "title" => "Back", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "channel_unique_id" => nil, "description" => "raise" } }, { "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "account_id" => 1, "trace_id" => "abc1234", "is_helpful" => false, "ask_feedback" => nil, "channel_unique_id" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal", "workspace_id" => Workspace.current.display_id } }] }
  end

  def expected_ws_payload_dm_requester
    { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "body" => [{ "text" => "\u26A0\uFE0F  " + I18n.t('integrations.service_bot.warnings.prefilled_forms_warning'), "type" => "TextBlock", "wrap" => true }, { "text" => "Issue related to", "type" => "TextBlock", "weight" => "Bolder", "wrap" => true }, { "text" => "IT", "type" => "TextBlock", "wrap" => true }, { "type" => "Container", "spacing" => "Extralarge", "items" => [{ "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Subject", "id" => "subject", "isMultiline" => false, "value" => "", "maxLength" => 255, "isRequired" => true, "wrap" => true, "placeholder" => nil, "errorMessage" => "This field is required" }] }] }], "actions" => [{ "type" => "Action.Submit", "associatedInputs" => "none", "title" => "Back", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "channel_unique_id" => nil, "description" => "raise" } }, { "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "task/fetch" }, "account_id" => 1, "trace_id" => "abc1234", "is_helpful" => false, "ask_feedback" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM", "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9", "workspace_id" => Workspace.current.display_id, "channel_unique_id" => nil, "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal" } }] }
  end

  context 'when agent clicks on raise incident button and workspace id is present in payload' do
    it 'opens incident creation form' do
      workspace = Workspace.primary_workspace.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['subject']) })
      template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
      expect(template[:view][:task][:value][:card][:content]).to eq(expected_ws_payload_without_warning_dm)
    end
  end

  context 'when requester clicks on raise incident button and workspace id is present in payload' do
    it 'opens incident creation form' do
      add_new_user(@account).make_current
      workspace = Workspace.primary_workspace.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['subject']) })
      template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
      expect(template[:view][:task][:value][:card][:content]).to eq(expected_ws_payload_dm_requester)
    end
  end

  context 'when form is raise incident and scope is Group' do
    it 'should return incident form template for group' do
      Workspace.primary_workspace.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['description']) })
      template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload({ scope: 'GROUP' })).call
      expect(template[:view][:task][:value][:card][:content]).to eq(expected_payload_group)
    end
  end

  context 'when form is raise incident and subject field is not mandatory' do
    it 'required field should be false' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      fields = @account.ticket_fields_from_cache
      subject = fields.find { |field| field.name == "subject" }
      subject.required = false
      subject.required_in_portal = false
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return([subject])
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required).and_return(false)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required_in_portal).and_return(false)
      obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload)
      values = obj.send(:values)[:form_data]
      expect(values[:form_fields_data][0][:required]).to eq(false)
    end
  end

  context 'when form is raise incident and subject field is mandatory' do
    it 'required field should be true' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      fields = @account.ticket_fields_from_cache
      subject = fields.find { |field| field.name == "subject" }
      subject.required = true
      subject.required_in_portal = true
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return([subject])
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required).and_return(true)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required_in_portal).and_return(true)
      obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload)
      values = obj.send(:values)[:form_data]
      expect(values[:form_fields_data][0][:required]).to eq(true)
    end
  end

  context 'when form is raise incident and subject field is mandatory' do
    it 'required_in_portal field should be true' do
      requester = add_new_user(@account)
      requester.make_current
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      fields = @account.ticket_fields_from_cache
      subject = fields.find { |field| field.name == "subject" }
      subject.required = true
      subject.required_in_portal = true
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return([subject])
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required).and_return(true)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:required_in_portal).and_return(true)
      obj = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload)
      values = obj.send(:values)[:form_data]
      expect(values[:form_fields_data][0][:required]).to eq(true)
    end
  end

  context 'when va_summarize_enabled flag is enabled' do
    it 'opens incident creation form with prefilled details' do
      workspace = Workspace.primary_workspace.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(ServiceBot::IncidentFields).to receive(:ticket_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['subject']) })
      allow(BaseRedis).to receive(:key_exists?).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(true)
      allow(BaseRedis).to receive(:get_key).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return({ "subject" => "", "conversation_summary" => "", "conversation_history" => [] }.to_json)
      template = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: payload({ scope: 'personal', workspace_id: workspace.display_id })).call
      expect(template[:view][:task][:value][:card][:content]).to eq(expected_ws_payload_without_warning_dm)
    end
  end

  describe '#messages' do
    let(:instance) { described_class.new(params: {}) }
    before do
      instance.instance_variable_set(:@account, nil)
    end

    # it 'returns nil when draft_key is blank' do
    #   expect(instance.send(:messages)).to eq({ 'conversation_history' => [], 'conversation_summary' => '', 'subject' => '' })
    # end

    it 'returns nil if draft key does not exists in redis' do
      allow(instance).to receive(:draft_key).and_return('some_key')
      allow(BaseRedis).to receive(:get_key).with('some_key').and_return(nil)
      expect(instance.send(:messages)).to eq({ 'conversation_history' => [], 'conversation_summary' => '', 'subject' => '' })
    end
  end

  describe '#conversation_id' do
    let(:instance) { described_class.new(params: {}) }

    context 'when payload is nil' do
      before do
        allow(instance).to receive(:payload).and_return(nil)
      end

      it 'returns nil' do
        expect(instance.send(:conversation_id)).to be_nil
      end
    end

    context "when payload does not contain 'conversation_id'" do
      before do
        allow(instance).to receive(:payload).and_return({})
      end

      it 'returns nil' do
        expect(instance.send(:conversation_id)).to be_nil
      end
    end
  end

  describe '#messages_with_warnings' do
    let(:instance) { described_class.new(params: {}) }
    let(:fake_messages) { { 'conversation_summary' => 'foo', 'subject' => 'bar' } }

    before do
      instance.instance_variable_set(:@account, nil)
      allow(instance).to receive(:messages).and_return(fake_messages)
    end

    context 'when multi‑modal support is disabled' do
      before do
        allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(false)
      end

      it 'returns description and subject only' do
        expect(instance.send(:messages_with_warnings)).to eq({ description: 'foo', subject: 'bar' })
      end
    end

    context 'when multi‑modal support is enabled' do
      let(:translated_warning) { 'Attachment size exceeded (MS Teams)' }
      before do
        allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(true)
        allow(I18n).to receive(:t).with('answer_bot.templates.attachment_size_warning', channel: 'Microsoft Teams').and_return(translated_warning)
      end

      it 'adds attachment_warning to the hash' do
        expect(instance.send(:messages_with_warnings)).to eq({ description: 'foo', subject: 'bar', attachment_warning: translated_warning })
      end
    end
  end
end

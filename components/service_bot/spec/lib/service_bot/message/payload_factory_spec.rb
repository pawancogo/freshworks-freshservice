# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Message::PayloadFactory do
  include ::IntegrationsHelper
  def card_values
    { account_domain: "https://#{Portal.current.host}", 'title' => 'Please tell me why I could not help you.', 'sub_title' => 'Your feedback will help improve the quality of suggestions.', 'choices' => [{ 'display_text' => 'Responses shown were completely unrelated to the query.', 'value' => 'irrelevant_intent'}, { 'display_text' => 'Responses shown were related to the query, but not what I am looking for.', 'value' => 'shown_irrelevant_responses'}], 'error_message' => 'Please choose an option.', 'account_id' => 1, 'trace_id' => '9e0f6e21-2b73-47c0-88d6-1b2924223563', 'label' => 'choices'}
  end

  def card_expected_response
    {channelId: 1234, channelType: 'MS_TEAMS', to: @agent.email, message: {content: {type: 'INTERACTIVE'}}, override: {MS_TEAMS: {version: '2.0', type: 'ADAPTIVE CARD', template: {'type' => 'AdaptiveCard', 'body' => [{'type' => 'TextBlock', 'size' => 'Medium', 'weight' => 'Bolder', 'text' => '${title}'}, {'type' => 'TextBlock', 'text' => '${sub_title}', 'wrap' => true}, {'type' => 'Input.ChoiceSet', 'style' => 'expanded', 'choices' => [{'$data' => '${choices}', 'title' => '${display_text}', 'value' => '${value}'}], 'id' => 'feedback', 'isRequired' => true, 'label' => '${label}', 'errorMessage' => '${error_message}'}, {'type' => 'ActionSet', 'actions' => [{'type' => 'Action.Submit', 'title' => "${submit}", 'associatedInputs' => 'auto', 'data' => {'action' => 'why_i_cant_help_you_feedback', 'account_id' => '${account_id}', 'trace_id' => '${trace_id}'}}]}], '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'msteams' => {'width' => 'Full'}}, values: card_values, replyToId: 1234}}}
  end

  def text_response
    { "channelId": 1234, "channelType": "MS_TEAMS", "to": "sample@freshservice.com", "message": { "content": { "type": "TEXT", "text": text_values } } }
  end

  def text_values
    "Sorry! 😪 I came across a minor glitch while processing your request. Could you please try again?"
  end
  describe '#call' do
    it 'returns the transaction api payload for card' do
      @agent.make_current
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      Account.current.main_portal_from_cache.make_current
      response = ServiceBot::Message::PayloadFactory.new(template: :ask_feedback, values: card_values, to: @agent.email, reply_to_id: 1234).call
      expect(response).to eq(card_expected_response)
    end

    it 'returns the transaction api payload for text' do
      @agent.make_current
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      response = ServiceBot::Message::PayloadFactory.new( values: text_values, type: :text, to: @agent.email, reply_to_id: 1234).call
      expect(response).to eq(text_response)
    end
  end

  describe '#channel_id' do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when multi_msteams_tenant is enabled' do
        let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
        let(:channel_id) { 1234 }
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, agent_updated: true, reply_added: true, note_added: true, ml_suggestions: true, version: 'V7', channel_id: channel_id } } })
        end

        before do
          @agent.make_current
        end

        it 'calls VirtualAgent::App with tenant_id and returns channel_id' do
          factory = ServiceBot::Message::PayloadFactory.new(values: text_values, type: :text, to: @agent.email, params: {client: {channel_unique_id: tenant_id}}).call
          expect(factory[:channelId]).to eq(channel_id)
        end
      end
    end

    context 'when account mode is ITSM' do
      context 'when multi_msteams_tenant is disabled' do
        let(:channel_id) { 1234 }
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: { msteams_setup_completed: true, version: 'V7', channel_id: channel_id } }, account_id: @account.id, application_name: 'msteams'})
        end

        before do
          @agent.make_current
        end

        it 'calls VirtualAgent::App without tenant_id and returns channel_id' do
          factory = ServiceBot::Message::PayloadFactory.new(values: text_values, type: :text, to: @agent.email).call
          expect(factory[:channelId]).to eq(channel_id)
        end
      end
    end
  end

  describe '#stream_payload' do
    def stream_values
      { text: 'Loading...', reference_id: 'ref_123', stream_id: 'stream_456', stream_sequence: 1 }
    end

    it 'uses user_email when copilot_dm is disabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_msteams_copilot_dm?).and_return(false)
      response = ServiceBot::Message::PayloadFactory.new(values: stream_values, to: @agent.email, params: { channel_context: {} }).stream_payload
      expect(response[:user_email]).to eq(@agent.email)
    end

    it 'uses realm_group_chat_id when copilot_dm enabled and group chat conversation' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_msteams_copilot_dm?).and_return(true)
      response = ServiceBot::Message::PayloadFactory.new(values: stream_values, to: @agent.email, params: { channel_context: { ext_conversation_type: 'groupChat', ext_conversation_id: '19:abc@thread.v2' } }).stream_payload
      expect(response[:realm_group_chat_id]).to eq('19:abc@thread.v2')
    end

    it 'uses user_email when copilot_dm enabled but conversation type is not groupChat' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_msteams_copilot_dm?).and_return(true)
      response = ServiceBot::Message::PayloadFactory.new(values: stream_values, to: @agent.email, params: { channel_context: { ext_conversation_type: 'personal', ext_conversation_id: '19:abc@thread.v2' } }).stream_payload
      expect(response[:user_email]).to eq(@agent.email)
      expect(response[:realm_group_chat_id]).to be_nil
    end

    it 'uses user_email when copilot_dm enabled and groupChat but ext_conversation_id is blank' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_msteams_copilot_dm?).and_return(true)
      response = ServiceBot::Message::PayloadFactory.new(values: stream_values, to: @agent.email, params: { channel_context: { ext_conversation_type: 'groupChat', ext_conversation_id: nil } }).stream_payload
      expect(response[:user_email]).to eq(@agent.email)
      expect(response[:realm_group_chat_id]).to be_nil
    end

    it 'returns false for group_chat_conversation when params is nil' do
      @agent.make_current
      factory = ServiceBot::Message::PayloadFactory.new(values: stream_values, to: @agent.email, params: nil)
      expect(factory.group_chat_conversation?).to be false
    end
  end
end

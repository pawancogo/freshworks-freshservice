# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::SubmitHelpers, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Slack::ServiceRequest::SubmitHelpers

      attr_reader :payload

      def initialize(payload)
        @payload = payload
      end

      def workspace_id(payload)
        payload.dig('client', 'channel_unique_id') || 'T01E2HECPHA'
      end
    end
  end

  let(:ticket) do
    double('Helpdesk::Ticket',
      display_id: 43,
      human_display_id: 'SR-43',
      subject: 'Test service request for laptop',
      support_url: 'https://example.freshservice.com/support/tickets/43').tap do |t|
      allow(t).to receive(:as_blueprint).and_return({ human_display_id: 'SR-43', subject: 'Test service request' })
    end
  end

  let(:private_metadata_hash) do
    {
      'display_id' => 43,
      'parent_thread_id' => '1624864752.013000',
      'group_id' => 1416,
      'trace_id' => 'ca3b43d2-cebd-48fe-adf8-ef2e67520ea3'
    }
  end

  let(:payload) do
    {
      'ticket_id' => 43,
      'user_email' => 'agent@example.com',
      'item_name' => 'Laptop',
      'app_users' => [{ 'profile' => { 'name' => 'Test Agent' } }],
      'client' => { 'channel_unique_id' => 'T01E2HECPHA' },
      'action_block' => {
        'payload' => {
          'view' => {
            'privateMetadata' => private_metadata_hash.to_json
          }
        }
      }
    }.with_indifferent_access
  end

  let(:instance) { dummy_class.new(payload) }

  before do
    allow(Helpdesk::Ticket).to receive(:find_by).with(display_id: 43).and_return(ticket)
  end

  describe '#confirmation_payload_dm' do
    it 'returns ticket_id and user_email from payload' do
      result = instance.confirmation_payload_dm
      expect(result).to eq(ticket_id: 43, user_email: 'agent@example.com')
    end
  end

  describe '#channel_context' do
    it 'returns hash with channel_type, thread ids, workspace id, group_id and user_email' do
      result = instance.channel_context
      expect(result[:channel_type]).to eq('slack')
      expect(result[:channel_thread_id]).to eq('1624864752.013000')
      expect(result[:realm_workspace_id]).to eq('T01E2HECPHA')
      expect(result[:group_id]).to eq(1416)
      expect(result[:user_email]).to eq('agent@example.com')
      expect(result[:dm_thread_id]).to eq('1624864752.013000')
    end
  end

  describe '#user_name' do
    it 'returns first app_user profile name' do
      expect(instance.user_name).to eq('Test Agent')
    end
  end

  describe '#multi_turn_support_enabled?' do
    it 'returns true when both feature flags are enabled' do
      allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      expect(instance.multi_turn_support_enabled?).to be true
    end

    it 'returns false when multiturn_support_in_slack_channel? is false' do
      allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(false)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      expect(instance.multi_turn_support_enabled?).to be false
    end
  end

  describe '#private_metadata' do
    it 'parses privateMetadata from action_block view' do
      result = instance.private_metadata
      expect(result).to eq(private_metadata_hash)
    end

    it 'memoizes the result' do
      first = instance.private_metadata
      second = instance.private_metadata
      expect(first).to equal(second)
    end
  end

  describe '#thread_id' do
    it 'returns parent_thread_id from private_metadata' do
      expect(instance.thread_id).to eq('1624864752.013000')
    end
  end

  describe '#post_go_to_app_button_in_group' do
    it 'enqueues PostAsyncMessageWorker via SidekiqWorker' do
      allow(ServiceBot::Slack::DeepLinkUrlHelper).to receive(:tab_url).with('messages').and_return('slack://app?tab=messages')
      channel_ephemeral_payload = { body: {}, realm: 'slack' }
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
        double('PayloadFactory', channel_ephemeral_payload: channel_ephemeral_payload)
      )
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ExperienceHandler::PostAsyncMessageWorker,
        params: channel_ephemeral_payload
      )
      instance.post_go_to_app_button_in_group
    end
  end

  describe '#sr_created_payload' do
    it 'builds dm_payload via MessagePayloadFactory with simple_message template' do
      dm_payload = { body: {}, realm: 'slack' }
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Your request has been created')
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: hash_including(channel_type: 'slack'),
        template: :simple_message,
        template_params: { message: 'Your request has been created' }
      ).and_return(double('PayloadFactory', dm_payload: dm_payload))
      expect(instance.sr_created_payload).to eq(dm_payload)
    end
  end

  describe '#ticket_url' do
    it 'returns ticket support_url' do
      expect(instance.ticket_url).to eq('https://example.freshservice.com/support/tickets/43')
    end
  end

  describe '#ticket' do
    it 'finds ticket by display_id from payload' do
      expect(Helpdesk::Ticket).to receive(:find_by).with(display_id: 43).and_return(ticket)
      instance.ticket
    end
  end

  describe '#dm_thread_support_enabled?' do
    it 'delegates to Account.current.slack_dm_thread_support?' do
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
      expect(instance.dm_thread_support_enabled?).to be true
    end
  end

  describe '#ticket_card_payload' do
    it 'builds dm_payload with ticket_confirmation_thread template' do
      allow(User).to receive(:current).and_return(double('User'))
      dm_payload = { body: {}, realm: 'slack' }
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: hash_including(channel_type: 'slack'),
        template: :ticket_confirmation_thread,
        template_params: hash_including(:human_display_id)
      ).and_return(double('PayloadFactory', dm_payload: dm_payload))
      expect(instance.ticket_card_payload).to eq(dm_payload)
    end
  end
end

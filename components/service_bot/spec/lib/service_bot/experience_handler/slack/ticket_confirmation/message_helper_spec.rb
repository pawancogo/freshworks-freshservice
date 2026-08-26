# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketConfirmation::MessageHelper, type: :unit do
  include TicketHelper

  let(:test_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Slack::TicketConfirmation::MessageHelper

      def initialize(payload)
        @payload = payload
      end
    end
  end

  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }
  let(:thread_id) { '1628573950.001500' }
  let(:external_group_id) { 'C029S4GA5M3' }
  let(:channel_unique_id) { 'T029NCQJDAA' }

  let(:payload) do
    {
      'ticket_id' => ticket.display_id,
      'user_email' => @agent.email,
      'client' => {
        'channel_unique_id' => channel_unique_id
      },
      'action_block' => {
        'scope' => 'GROUP',
        'payload' => {
          'view' => {
            'privateMetadata' => {
              'parent_thread_id' => thread_id,
              'external_group_id' => external_group_id,
              'group_id' => 7839866231326582371
            }.to_json
          }
        }
      }
    }
  end

  let(:instance) { test_class.new(payload) }

  before do
    @agent.make_current
  end

  describe '#channel_type_param (Slack override)' do
    it 'returns SLACK for ticket confirmation payloads that only set @payload' do
      expect(instance.send(:channel_type_param)).to eq('SLACK')
    end

    it 'passes SLACK into account-level mapping lookup' do
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      expect(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).with(
        Account.current.id,
        'SLACK'
      ).and_return(false)

      expect(instance.send(:chat_ai_agent_deployed_in_account_level?)).to be false
    end
  end

  describe '#save_slack_meta_info' do
    context 'when thread exists' do
      it 'updates thread meta with realm_id and realm_workspace_id' do
        thread = ServicebotThread.create!(
          account_id: Account.current.id,
          user_id: @agent.id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: {}
        )

        instance.save_slack_meta_info

        thread.reload
        expect(thread.meta['realm_id']).to eq(external_group_id)
        expect(thread.meta['realm_workspace_id']).to eq(channel_unique_id)
      end
    end

    context 'when thread does not exist' do
      it 'returns nil without raising error' do
        expect { instance.save_slack_meta_info }.not_to raise_error
        expect(instance.save_slack_meta_info).to be_nil
      end
    end
  end
end

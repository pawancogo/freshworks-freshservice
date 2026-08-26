# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::A3ConversationResolver, type: :unit do
  let(:account) { instance_double('Account', id: 123) }

  let(:ticket_test_class) do
    Class.new do
      def self.after_commit(*); end

      include ServiceBot::AiAgent::A3ConversationResolver

      attr_accessor :id, :source, :conversation_id

      def initialize(attrs = {})
        @id = attrs[:id]
        @source = attrs[:source]
        @conversation_id = attrs[:conversation_id]
      end
    end
  end

  let(:requested_item_test_class) do
    Class.new do
      def self.after_commit(*); end

      include ServiceBot::AiAgent::A3ConversationResolver

      attr_accessor :id, :conversation_id

      def initialize(attrs = {})
        @id = attrs[:id]
        @conversation_id = attrs[:conversation_id]
      end
    end
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(nil)
  end

  describe '#resolve_a3_conversation (ticket)' do
    context 'when chat_ai_agent_studio is enabled' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      context 'when conversation_id is present' do
        let(:current_user) { instance_double('User', id: 911) }

        before do
          allow(User).to receive(:current).and_return(current_user)
        end

        let(:instance) do
          ticket_test_class.new(
            id: 123,
            source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
            conversation_id: 'conv-456'
          )
        end

        it 'enqueues worker with HANDOFF status' do
          expect(ServiceBot::A3TicketResolveWorker).to receive(:perform_async).with(
            hash_including(
              'a3_ticket_id' => 'conv-456',
              'status' => 'HANDOFF',
              'account_id' => account.id,
              'current_user_id' => 911
            )
          )

          instance.send(:resolve_a3_conversation)
        end
      end

      context 'when conversation_id is blank' do
        let(:instance) do
          ticket_test_class.new(
            id: 124,
            source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
          )
        end

        it 'does not enqueue worker' do
          expect(ServiceBot::A3TicketResolveWorker).not_to receive(:perform_async)

          instance.send(:resolve_a3_conversation)
        end
      end
    end

    context 'when chat_ai_agent_studio is disabled' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      end

      let(:instance) do
        ticket_test_class.new(
          id: 125,
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
          conversation_id: 'conv-789'
        )
      end

      it 'does not enqueue worker' do
        expect(ServiceBot::A3TicketResolveWorker).not_to receive(:perform_async)

        instance.send(:resolve_a3_conversation)
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      let(:instance) do
        ticket_test_class.new(
          id: 126,
          conversation_id: 'conv-nil'
        )
      end

      it 'does not enqueue worker' do
        expect(ServiceBot::A3TicketResolveWorker).not_to receive(:perform_async)

        instance.send(:resolve_a3_conversation)
      end
    end

    context 'when an error occurs' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      let(:instance) do
        ticket_test_class.new(
          id: 127,
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
          conversation_id: 'conv-error'
        )
      end

      it 'logs error and does not raise' do
        allow(ServiceBot::A3TicketResolveWorker).to receive(:perform_async)
          .and_raise(StandardError.new('Test error'))

        expect(Rails.logger).to receive(:error).with(/A3ConversationResolver failed/)

        expect { instance.send(:resolve_a3_conversation) }.not_to raise_error
      end
    end
  end

  describe '#enqueue_a3_resolve_worker' do
    let(:instance) { ticket_test_class.new(id: 501, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal], conversation_id: 'conv-501') }
    let(:current_user) { instance_double('User', id: 42) }

    before do
      allow(User).to receive(:current).and_return(current_user)
    end

    it 'logs and enqueues worker with stringified payload' do
      expect(Rails.logger).to receive(:info).with(/A3ConversationResolver: Enqueueing/)
      expect(ServiceBot::A3TicketResolveWorker).to receive(:perform_async).with(
        {
          'a3_ticket_id' => 'conv-501',
          'status' => 'HANDOFF',
          'account_id' => account.id,
          'current_user_id' => 42
        }
      )

      instance.send(:enqueue_a3_resolve_worker, 'conv-501', 'HANDOFF')
    end
  end

  describe '#resolve_a3_conversation (service catalog)' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    context 'when requested item has conversation_id' do
      let(:instance) do
        requested_item_test_class.new(
          id: 300,
          conversation_id: 'conv-catalog-456'
        )
      end

      it 'enqueues worker with RESOLVED status' do
        expect(ServiceBot::A3TicketResolveWorker).to receive(:perform_async).with(
          hash_including(
            'a3_ticket_id' => 'conv-catalog-456',
            'status' => 'RESOLVED',
            'account_id' => account.id
          )
        )

        instance.send(:resolve_a3_conversation)
      end
    end

    context 'when requested item has no conversation_id' do
      let(:instance) do
        requested_item_test_class.new(id: 301)
      end

      it 'does not enqueue worker' do
        expect(ServiceBot::A3TicketResolveWorker).not_to receive(:perform_async)

        instance.send(:resolve_a3_conversation)
      end
    end
  end

  describe '#a3_resolve_status' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'returns HANDOFF for ticket (has source)' do
      instance = ticket_test_class.new(id: 1, source: 1, conversation_id: 'x')
      expect(instance.send(:a3_resolve_status)).to eq('HANDOFF')
    end

    it 'returns RESOLVED for service catalog (no source)' do
      instance = requested_item_test_class.new(id: 1, conversation_id: 'x')
      expect(instance.send(:a3_resolve_status)).to eq('RESOLVED')
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::GroupThreadTicketCreator, type: :unit do
  include TicketHelper

  before_all do
    @agent.make_current
  end

  let(:params) do
    {
      query_text: 'Printer issues',
      channel_context: {
        markdown_text: 'Having printer issues',
        channel_thread_id: '1234567.000100',
        channel_unique_id: 'WORKSPACE123',
        group_whitelist_state: 1,
        is_parent_message: true,
        user_id: @agent.id
      },
      responses: [
        {
          intent_type: 'solution_articles',
          query_text: 'Printer not working',
          intent_meta: {}
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when va_auto_incident_creation_enabled is false' do
      it 'returns early' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(false)
        expect(creator.call).to be_nil
      end
    end

    context 'when skip_create_ticket? is true' do
      it 'returns early when is_parent_message is false' do
        non_parent_params = params.deep_merge(channel_context: { is_parent_message: false })
        creator = described_class.new(params: non_parent_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end

      it 'returns early for excluded intent smalltalk' do
        excluded_params = params.deep_merge(responses: [{ intent_type: 'smalltalk' }])
        creator = described_class.new(params: excluded_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end

      it 'returns early for excluded intent loading' do
        excluded_params = params.deep_merge(responses: [{ intent_type: 'loading' }])
        creator = described_class.new(params: excluded_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end

      it 'returns early when thread already exists' do
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        ServicebotThread.create!(
          account_id: Account.current.id,
          user_id: @agent.id,
          threadable: ticket,
          thread_id: '1234567.000100',
          channel: :slack,
          scope: :group_scope
        )
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end

      it 'returns early for responsible_ai_policy_violation' do
        violation_params = params.deep_merge(responses: [{ intent_meta: { status: 'RESPONSIBLE_AI_POLICY_VIOLATION' } }])
        creator = described_class.new(params: violation_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end
    end

    context 'when user_query is blank' do
      it 'returns early' do
        blank_query_params = params.deep_dup
        blank_query_params[:channel_context][:markdown_text] = nil
        blank_query_params[:responses][0][:query_text] = nil
        creator = described_class.new(params: blank_query_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        expect(creator.call).to be_nil
      end
    end

    context 'when ticket creation succeeds' do
      it 'creates ticket and servicebot thread mapping' do
        creator = described_class.new(params: params)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        ticket_service = double('TicketService', execute: true, ticket: ticket, valid?: true)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:ticket_service).and_return(ticket_service)

        creator.call

        thread = ServicebotThread.find_by(thread_id: '1234567.000100')
        expect(thread).to be_present
        expect(thread.threadable).to eq(ticket)
        expect(thread.meta['auto_ticket']).to be true
      end
    end

    context 'when ticket creation fails' do
      it 'logs warning when ticket_service is not valid' do
        creator = described_class.new(params: params)
        ticket_service = double('TicketService', execute: false, valid?: false, errors: { base: ['Error'] })
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:ticket_service).and_return(ticket_service)
        allow(Rails.logger).to receive(:warn)

        creator.call

        expect(Rails.logger).to have_received(:warn).with(/Auto ticket creation failed/)
      end

      it 'does nothing when execute fails but validation passes' do
        creator = described_class.new(params: params)
        ticket_service = double('TicketService', execute: false, valid?: true)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:ticket_service).and_return(ticket_service)
        allow(Rails.logger).to receive(:warn)

        creator.call

        expect(Rails.logger).not_to have_received(:warn)
      end
    end

    context 'when exception occurs' do
      it 'logs error and rescues exception' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:skip_create_ticket?).and_raise(StandardError, 'Database error')
        allow(Rails.logger).to receive(:error)

        expect { creator.call }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/Auto ticket creation error: Database error/)
      end
    end
  end

  describe '#user_query' do
    it 'returns markdown_text when present' do
      creator = described_class.new(params: params)
      expect(creator.send(:user_query)).to eq('Having printer issues')
    end

    it 'falls back to query_text from responses when markdown_text is nil' do
      fallback_params = params.deep_dup
      fallback_params[:channel_context][:markdown_text] = nil
      creator = described_class.new(params: fallback_params)
      expect(creator.send(:user_query)).to eq('Printer not working')
    end

    it 'returns empty string when both are nil' do
      empty_params = params.deep_dup
      empty_params[:channel_context][:markdown_text] = nil
      empty_params[:responses][0][:query_text] = nil
      creator = described_class.new(params: empty_params)
      expect(creator.send(:user_query)).to eq('')
    end
  end

  describe '#thread_id' do
    it 'returns channel_thread_id from params' do
      creator = described_class.new(params: params)
      expect(creator.send(:thread_id)).to eq('1234567.000100')
    end
  end

  describe '#user_id' do
    it 'returns user_id from channel_context' do
      creator = described_class.new(params: params)
      expect(creator.send(:user_id)).to eq(@agent.id)
    end
  end

  describe '#ticket_service' do
    it 'memoizes the ticket service instance' do
      creator = described_class.new(params: params)
      expect(ServiceBot::Services::AutoTicketCreation).to receive(:new)
        .with(params: params, user_query: 'Having printer issues')
        .once
        .and_return(double('TicketService'))

      creator.send(:ticket_service)
      creator.send(:ticket_service)
    end
  end
end

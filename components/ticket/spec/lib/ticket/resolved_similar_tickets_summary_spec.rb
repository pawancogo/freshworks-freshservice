# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ResolvedSimilarTicketsSummary, type: :model do
  include(::Ticket::TicketsTestHelper)

  let(:ticket) { create_ticket({ status: 2, subject: 'Test Ticket' }) }
  let(:resolved_ticket1) { create_ticket({ status: 4, subject: 'Resolved Ticket 1' }) }
  let(:resolved_ticket2) { create_ticket({ status: 4, subject: 'Resolved Ticket 2' }) }
  let(:resolved_ticket_ids) { [resolved_ticket1.display_id, resolved_ticket2.display_id] }

  let(:default_options) do
    {
      resolved_ticket_ids: resolved_ticket_ids,
      request_id: 'test-request-id-123',
      channel_name: 'test_channel',
      native_mobile: false
    }
  end

  before do
    @account.reload.make_current
    @agent.reload.make_current
    allow(User).to receive(:current).and_return(@agent)
    allow(Account).to receive(:current).and_return(@account)
  end

  describe '#call' do
    let(:ml_proxy_instance) { instance_double(MlServiceProxy) }
    let(:success_response) { Faraday::Response.new(status: 202, body: { success: true }) }

    before do
      allow(MlServiceProxy).to receive(:new).and_return(ml_proxy_instance)
      allow(ml_proxy_instance).to receive(:call).and_return(success_response)
    end

    it 'calls MlServiceProxy with correct parameters' do
      expect(MlServiceProxy).to receive(:new).with(
        url: anything,
        request_method: :post,
        body: anything,
        additional_headers: hash_including('account-id' => @account.id, 'product' => 'Freshservice')
      ).and_return(ml_proxy_instance)

      described_class.new(ticket: ticket, options: default_options).call
    end

    it 'returns the ML service response' do
      result = described_class.new(ticket: ticket, options: default_options).call
      expect(result).to eq(success_response)
    end

    context 'when an error occurs' do
      before do
        allow(ml_proxy_instance).to receive(:call).and_raise(StandardError.new('Connection error'))
      end

      it 'logs the error and does not raise' do
        expect(Rails.logger).to receive(:error).with(/Similar Tickets Summary Error :: Connection error/)
        expect { described_class.new(ticket: ticket, options: default_options).call }.not_to raise_error
      end
    end
  end
end

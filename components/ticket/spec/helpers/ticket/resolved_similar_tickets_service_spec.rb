# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ResolvedSimilarTicketsService, type: :unit do
  include Ticket::TicketsTestHelper

  let(:account) { @account }
  let(:agent) { @agent }
  let(:previous_ticket) { create_ticket }
  let(:next_ticket) { create_ticket }
  let(:ticket) { create_ticket }
  let(:service) { described_class.new(ticket: ticket) }

  before do
    account.reload.make_current
    agent.reload.make_current
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(agent)
  end

  describe '#cache_resolved_ticket_ids' do
    let(:resolved_ticket_ids) { [1001, 1002, 1003] }
    let(:redis_key) { service.send(:resolved_similar_ticket_ids_redis_key) }

    it 'caches resolved ticket IDs with expiry' do
      expect(BaseRedis).to receive(:set_key_and_expiry).with(
        redis_key,
        resolved_ticket_ids.to_json,
        Ticket::FreddyTicketConstants::METADATA_CACHE_EXPIRY
      )
      service.cache_resolved_ticket_ids(resolved_ticket_ids)
    end

    it 'does not cache when resolved_ticket_ids is blank' do
      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      service.cache_resolved_ticket_ids([])
    end

    it 'does not cache when resolved_ticket_ids is nil' do
      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      service.cache_resolved_ticket_ids(nil)
    end
  end

  describe '#similar_ticket_meta' do
    context 'when similar_ticket_suggester is enabled' do
      before do
        Account.current.enable_mee_sts_improvements!
        allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      end

      it 'returns previous and next tickets display_ids' do
        cached_ids = [previous_ticket.display_id, ticket.display_id, next_ticket.display_id]
        allow(service).to receive(:cached_ids).and_return(cached_ids)
        result = service.similar_ticket_meta
        expect(result).to eq({ similar_tickets: { previous_id: previous_ticket.display_id, next_id: next_ticket.display_id } })
      end
    end
  end

  describe '#cached_ids' do
    let(:redis_key) { service.send(:resolved_similar_ticket_ids_redis_key) }

    context 'when cached value exists' do
      let(:cached_ticket_ids) { [1001, 1002, 1003] }
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(cached_ticket_ids.to_json)
      end
      it 'returns parsed JSON array' do
        expect(service.send(:cached_ids)).to eq(cached_ticket_ids)
      end
    end

    context 'when cached value is nil' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
      end
      it 'returns empty array' do
        expect(service.send(:cached_ids)).to eq([])
      end
    end

    context 'when cached value is blank' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('')
      end
      it 'returns empty array' do
        expect(service.send(:cached_ids)).to eq([])
      end
    end
  end
end

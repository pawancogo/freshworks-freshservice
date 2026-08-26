# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::SuggestInitiatingClosedChange, type: :model do
  include Ticket::TicketsTestHelper
  include ::Itil::ChangeHelper

  let(:ticket) { create_ticket({ status: 2, subject: 'Test Ticket' }) }

  before do
    @account.reload.make_current
    @agent.reload.make_current
    allow(User).to receive(:current).and_return(@agent)
    allow(Account).to receive(:current).and_return(@account)
  end

  after do
    redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:closed_initiating_change_ids] % {
      account_id: @account.id,
      user_id: @agent.id
    }
    BaseRedis.remove_key(redis_key)
  end

  describe '#cache_initiating_change_suggestions' do
    let(:closed_change_ids) { [101, 102, 103] }

    it 'caches closed change IDs with ticket_id in Redis as hash' do
      instance = described_class.new(ticket: ticket)
      instance.cache_initiating_change_suggestions(closed_change_ids)

      expect(instance.cached_closed_change_ids).to eq(closed_change_ids)
      expect(instance.cached_ticket_id).to eq(ticket.id)
    end

    it 'sets expiry on the cached value' do
      instance = described_class.new(ticket: ticket)
      instance.cache_initiating_change_suggestions(closed_change_ids)

      redis_key = instance.send(:closed_initiating_change_ids_redis_key)
      ttl = $redis_others.ttl(redis_key)
      expect(ttl).to be > 0
      expect(ttl).to be <= Ticket::FreddyTicketConstants::METADATA_CACHE_EXPIRY
    end

    it 'does not cache when closed_change_ids is blank' do
      instance = described_class.new(ticket: ticket)

      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      instance.cache_initiating_change_suggestions([])
    end

    it 'does not cache when closed_change_ids is nil' do
      instance = described_class.new(ticket: ticket)

      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      instance.cache_initiating_change_suggestions(nil)
    end

    it 'does not cache when ticket is nil' do
      instance = described_class.new(ticket: nil)

      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      instance.cache_initiating_change_suggestions(closed_change_ids)
    end
  end

  describe '#cached_data' do
    let(:closed_change_ids) { [201, 202, 203] }

    context 'when cache exists' do
      before do
        instance = described_class.new(ticket: ticket)
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns hash with ticket_id and change_ids' do
        instance = described_class.new(ticket: ticket)
        expect(instance.cached_data[:ticket_id]).to eq(ticket.id)
        expect(instance.cached_data[:change_ids]).to eq(closed_change_ids)
      end
    end

    context 'when cache does not exist' do
      it 'returns empty hash' do
        instance = described_class.new(ticket: ticket)
        expect(instance.cached_data).to eq({})
      end
    end
  end

  describe '#cached_closed_change_ids' do
    context 'when cache exists' do
      let(:closed_change_ids) { [201, 202, 203] }

      before do
        instance = described_class.new(ticket: ticket)
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns the cached change IDs' do
        instance = described_class.new(ticket: ticket)
        expect(instance.cached_closed_change_ids).to eq(closed_change_ids)
      end
    end

    context 'when cache does not exist' do
      it 'returns an empty array' do
        instance = described_class.new(ticket: ticket)
        expect(instance.cached_closed_change_ids).to eq([])
      end
    end
  end

  describe '#cached_ticket_id' do
    context 'when cache exists' do
      let(:closed_change_ids) { [201, 202, 203] }

      before do
        instance = described_class.new(ticket: ticket)
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns the cached ticket_id' do
        instance = described_class.new
        expect(instance.cached_ticket_id).to eq(ticket.id)
      end
    end

    context 'when cache does not exist' do
      it 'returns nil' do
        instance = described_class.new
        expect(instance.cached_ticket_id).to be_nil
      end
    end
  end

  describe '#initiating_change_meta' do
    let(:change1) { create_change }
    let(:change2) { create_change }
    let(:change3) { create_change }

    context 'with ticket instance and change_display_id' do
      let(:instance) { described_class.new(ticket: ticket) }
      let(:closed_change_ids) { [change1.display_id, change2.display_id, change3.display_id] }

      before do
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns previous and next for given change_display_id' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([])
        meta = instance.initiating_change_meta(change_display_id: change2.display_id)
        expect(meta[:initiating_changes][:previous_id]).to eq(change1.display_id)
        expect(meta[:initiating_changes][:next_id]).to eq(change3.display_id)
      end

      it 'excludes associated IDs when calculating previous and next' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([change1.display_id])
        meta = instance.initiating_change_meta(change_display_id: change2.display_id)
        expect(meta[:initiating_changes][:previous_id]).to be_nil
        expect(meta[:initiating_changes][:next_id]).to eq(change3.display_id)
      end
    end

    context 'without ticket instance (loads from cache)' do
      let(:closed_change_ids) { [change1.display_id, change2.display_id, change3.display_id] }

      before do
        # Cache with ticket first
        caching_instance = described_class.new(ticket: ticket)
        caching_instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'loads ticket from cached_ticket_id and calculates correctly' do
        instance = described_class.new # No ticket passed
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([])
        allow(Account.current.tickets).to receive(:find_by).with(id: ticket.id).and_return(ticket)

        meta = instance.initiating_change_meta(change_display_id: change2.display_id)
        expect(meta[:initiating_changes][:previous_id]).to eq(change1.display_id)
        expect(meta[:initiating_changes][:next_id]).to eq(change3.display_id)
      end
    end

    context 'when assoc_change_causes_ids returns nil' do
      let(:instance) { described_class.new(ticket: ticket) }
      let(:closed_change_ids) { [change1.display_id, change2.display_id, change3.display_id] }

      before do
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'handles nil gracefully and uses full cached list' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return(nil)
        meta = instance.initiating_change_meta(change_display_id: change2.display_id)
        expect(meta[:initiating_changes][:previous_id]).to eq(change1.display_id)
        expect(meta[:initiating_changes][:next_id]).to eq(change3.display_id)
      end
    end

    context 'when change_display_id is first in list' do
      let(:instance) { described_class.new(ticket: ticket) }
      let(:closed_change_ids) { [change1.display_id, change2.display_id, change3.display_id] }

      before do
        instance.cache_initiating_change_suggestions(closed_change_ids)
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([])
      end

      it 'returns nil for previous_id' do
        meta = instance.initiating_change_meta(change_display_id: change1.display_id)
        expect(meta[:initiating_changes][:previous_id]).to be_nil
        expect(meta[:initiating_changes][:next_id]).to eq(change2.display_id)
      end
    end

    context 'when change_display_id is last in list' do
      let(:instance) { described_class.new(ticket: ticket) }
      let(:closed_change_ids) { [change1.display_id, change2.display_id, change3.display_id] }

      before do
        instance.cache_initiating_change_suggestions(closed_change_ids)
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([])
      end

      it 'returns nil for next_id' do
        meta = instance.initiating_change_meta(change_display_id: change3.display_id)
        expect(meta[:initiating_changes][:previous_id]).to eq(change2.display_id)
        expect(meta[:initiating_changes][:next_id]).to be_nil
      end
    end
  end

  describe '#unassociated_closed_change_ids)' do
    let(:closed_change_ids) { [101, 102, 103, 104, 105] }

    context 'when ticket is present' do
      let(:instance) { described_class.new(ticket: ticket) }

      before do
        instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns cached IDs minus associated change causes' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([102, 104])
        result = instance.send(:unassociated_closed_change_ids)
        expect(result).to eq([101, 103, 105])
      end

      it 'returns all cached IDs when no change causes are associated' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([])
        result = instance.send(:unassociated_closed_change_ids)
        expect(result).to eq(closed_change_ids)
      end

      it 'handles nil assoc_change_causes_ids' do
        allow(ticket).to receive(:assoc_change_causes_ids).and_return(nil)
        result = instance.send(:unassociated_closed_change_ids)
        expect(result).to eq(closed_change_ids)
      end
    end

    context 'when ticket is loaded from cache' do
      before do
        caching_instance = described_class.new(ticket: ticket)
        caching_instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'loads ticket and filters correctly' do
        instance = described_class.new # No ticket
        allow(Account.current.tickets).to receive(:find_by).with(id: ticket.id).and_return(ticket)
        allow(ticket).to receive(:assoc_change_causes_ids).and_return([102])

        result = instance.send(:unassociated_closed_change_ids)
        expect(result).to eq([101, 103, 104, 105])
      end
    end

    context 'when ticket cannot be loaded' do
      before do
        caching_instance = described_class.new(ticket: ticket)
        caching_instance.cache_initiating_change_suggestions(closed_change_ids)
      end

      it 'returns full cached list when ticket not found' do
        instance = described_class.new
        allow(Account.current.tickets).to receive(:find_by).with(id: ticket.id).and_return(nil)

        result = instance.send(:unassociated_closed_change_ids)
        expect(result).to eq(closed_change_ids)
      end
    end
  end

  describe '#closed_initiating_change_ids_redis_key' do
    it 'generates correct Redis key with account_id and user_id' do
      instance = described_class.new(ticket: ticket)
      redis_key = instance.send(:closed_initiating_change_ids_redis_key)

      expect(redis_key).to include(@account.id.to_s)
      expect(redis_key).to include(@agent.id.to_s)
      expect(redis_key).to include('closed_initiating_change_ids')
    end

    it 'memoizes the redis key' do
      instance = described_class.new(ticket: ticket)
      key1 = instance.send(:closed_initiating_change_ids_redis_key)
      key2 = instance.send(:closed_initiating_change_ids_redis_key)

      expect(key1).to equal(key2)
    end
  end
end

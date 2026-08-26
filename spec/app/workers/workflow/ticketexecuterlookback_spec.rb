
# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::Scheduled::TicketExecutor, type: :worker do
  include ActiveSupport::Testing::TimeHelpers

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    ActsAsTenant.current_tenant = @account
  end

  describe '#lookback_range' do
    let(:extended_range_redis_key) do
      Itil::RedisKeys::SCHEDULED_WF_TICKET_1Y_LOOKBACK % { account_id: @account.id }
    end

    it 'returns a range ending at Time.now.utc', testId: '61822229' do
      travel_to Time.utc(2025, 6, 15, 12, 0, 0) do
        allow(BaseRedis).to receive(:key_exists?).with(extended_range_redis_key).and_return(false)
        range = described_class.new.send(:lookback_range)
        expect(range.end).to eq(Time.now.utc)
      end
    end

    it 'uses 6.months.ago as start when SCHEDULED_WF_TICKET_1Y_LOOKBACK key is absent', testId: '61822228' do
      travel_to Time.utc(2025, 6, 15, 12, 0, 0) do
        allow(BaseRedis).to receive(:key_exists?).with(extended_range_redis_key).and_return(false)
        range = described_class.new.send(:lookback_range)
        expect(range.begin).to be_within(1.second).of(6.months.ago)
      end
    end

    it 'uses 1.year.ago as start when SCHEDULED_WF_TICKET_1Y_LOOKBACK key is present', testId: '61822227' do
      travel_to Time.utc(2025, 6, 15, 12, 0, 0) do
        allow(BaseRedis).to receive(:key_exists?).with(extended_range_redis_key).and_return(true)
        range = described_class.new.send(:lookback_range)
        expect(range.begin).to be_within(1.second).of(1.year.ago)
      end
    end

    it 'passes the account-scoped redis key to BaseRedis.key_exists?', testId: '61822226' do
      travel_to Time.utc(2025, 6, 15, 12, 0, 0) do
        allow(BaseRedis).to receive(:key_exists?).with(extended_range_redis_key).and_return(false)
        described_class.new.send(:lookback_range)
        expect(BaseRedis).to have_received(:key_exists?).with(extended_range_redis_key)
      end
    end
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::CopilotMetricService, type: :service do
  let(:current_user) { create_dummy_customer }
  let!(:account) { current_user.account }

  let(:model_properties) do
    {
      'ticket_summary_count' => 5,
      'ticket_translator_count' => 0,
      'reply_suggester_count' => 4,
      'resolution_notes_count' => 2,
      'article_generator_count' => 2,
      'kcr_count' => 0,
      'sts_count' => 2,
      'writing_assistant_count' => 2,
      'month' => '2026-01',
      'created_at' => '2026-01-21T06:39:00Z'
    }
  end
  let(:payload) { { 'model_properties' => model_properties } }
  let(:event) { 'fs_copilot_usage_metric' }

  describe '#call' do
    subject(:service) { described_class.new(event: event, payload: payload) }

    context 'when payload is valid' do
      before do
        account.make_current
        allow(Account.current).to receive(:used_co_pilot_count).and_return(
          ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
        )
      end

      it 'stores metrics to Redis' do
        redis_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id }

        expect(BaseRedis).to receive(:save_full_hash_in_key_with_expiry).with(
          redis_key,
          hash_including(
            :total_assisted_tickets,
            :time_saved_minutes,
            :time_saved_hours,
            :month
          ),
          ::Freddy::CopilotConstants::METRIC_REDIS_TTL
        )

        service.call
      end

      it 'calculates total_assisted_tickets correctly' do
        # Sum of all counts: 5 + 0 + 4 + 2 + 2 + 0 + 2 + 2 = 17
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        expect(service.send(:total_assisted_tickets)).to eq(17)
      end

      it 'calculates total_time_saved_minutes correctly' do
        # (5 * 5) + (0 * 5) + (4 * 10) + (2 * 5) + (2 * 15) + (0 * 5) + (2 * 10) + (2 * 2)
        # = 25 + 0 + 40 + 10 + 30 + 0 + 20 + 4 = 129 minutes
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        expect(service.send(:total_time_saved_minutes)).to eq(129)
      end

      it 'calculates time_saved_hours correctly' do
        # 129 minutes / 60 = 2.15, rounded = 2 hours
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        expect(service.send(:time_saved_hours)).to eq(2)
      end

      it 'includes formatted values in metrics hash' do
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        metrics = service.send(:build_metrics_hash)
        expect(metrics).to include(:total_assisted_tickets_formatted)
        expect(metrics).to include(:time_saved_hours_formatted)
        expect(metrics[:month]).to eq('2026-01')
      end

    end

    context 'when model_properties is missing' do
      let(:payload) { {} }

      it 'returns early without storing to Redis' do
        expect(BaseRedis).not_to receive(:save_full_hash_in_key_with_expiry)

        service.call
      end
    end

    context 'when model_properties is empty' do
      let(:payload) { { 'model_properties' => {} } }

      it 'returns early without storing to Redis' do
        expect(BaseRedis).not_to receive(:save_full_hash_in_key_with_expiry)

        service.call
      end
    end

    context 'when used_co_pilot_count is below MIN_USED_LICENSE_THRESHOLD' do
      before do
        account.make_current
        allow(Account.current).to receive(:used_co_pilot_count).and_return(
          ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD - 1
        )
      end

      it 'returns early without storing to Redis' do
        expect(BaseRedis).not_to receive(:save_full_hash_in_key_with_expiry)

        service.call
      end

      it 'does not log success message' do
        expect(Rails.logger).not_to receive(:info).with(/Successfully stored copilot metrics/)

        service.call
      end
    end

    context 'when used_co_pilot_count meets MIN_USED_LICENSE_THRESHOLD' do
      before do
        account.make_current
        allow(Account.current).to receive(:used_co_pilot_count).and_return(
          ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
        )
      end

      it 'stores metrics to Redis' do
        redis_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id }

        expect(BaseRedis).to receive(:save_full_hash_in_key_with_expiry).with(
          redis_key,
          hash_including(
            :total_assisted_tickets,
            :time_saved_minutes,
            :time_saved_hours,
            :month
          ),
          ::Freddy::CopilotConstants::METRIC_REDIS_TTL
        )

        service.call
      end
    end

    context 'with zero counts' do
      let(:model_properties) do
        {
          'ticket_summary_count' => 0,
          'ticket_translator_count' => 0,
          'reply_suggester_count' => 0,
          'resolution_notes_count' => 0,
          'article_generator_count' => 0,
          'kcr_count' => 0,
          'sts_count' => 0,
          'writing_assistant_count' => 0,
          'month' => '2026-01'
        }
      end

      before do
        account.make_current
        allow(Account.current).to receive(:used_co_pilot_count).and_return(
          ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
        )
      end

      it 'calculates zero totals' do
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        expect(service.send(:total_assisted_tickets)).to eq(0)
        expect(service.send(:total_time_saved_minutes)).to eq(0)
        expect(service.send(:time_saved_hours)).to eq(0)
      end
    end

    context 'with nil count values' do
      let(:model_properties) do
        {
          'ticket_summary_count' => nil,
          'reply_suggester_count' => nil,
          'month' => '2026-01'
        }
      end

      before do
        account.make_current
        allow(Account.current).to receive(:used_co_pilot_count).and_return(
          ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
        )
      end

      it 'treats nil as zero' do
        allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

        service.call

        expect(service.send(:total_assisted_tickets)).to eq(0)
      end
    end
  end

  describe 'feature_assisted_ticket_counts hash generation' do
    subject(:service) { described_class.new(event: event, payload: payload) }

    before do
      account.make_current
      allow(Account.current).to receive(:used_co_pilot_count).and_return(
        ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
      )
    end

    it 'generates feature assisted ticket counts for all TIME_SAVINGS keys' do
      allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry)

      service.call

      feature_assisted_ticket_counts = service.send(:feature_assisted_ticket_counts)
      expected_keys = ::Freddy::CopilotConstants::TIME_SAVINGS.keys.map { |k| :"#{k}_count" }
      expect(feature_assisted_ticket_counts.keys).to match_array(expected_keys)
    end
  end
end

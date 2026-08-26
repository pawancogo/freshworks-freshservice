# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/account/business_calendar_fetcher"
RSpec.describe AgentAvailability::Account::BusinessCalendarFetcher, type: :unit do
  let(:redis_key) { "business_hour_on" }
  let(:time) {  Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }
  let(:day_type) { :workday }
  let(:score_range_calculator_class) { class_double("TimeScoreRangeCalculator") }
  let(:score_range) { [1000, 2000] }
  let(:zrange_result) { ["1:2:3" , "1:3:5"] }
  let(:accounts_with_business_hour) { { 1 => [2, 3] } }

  subject do
    described_class.new(
      redis_key: redis_key,
      time: time,
      day_type: day_type,
      score_range_calculator_class: score_range_calculator_class
    )
  end

  before do
    stub_const('BusinessHour::RedisUtil', class_double('BusinessHour::RedisUtil').as_stubbed_const)
    allow(score_range_calculator_class).to receive(:calculate).with(time: time, day_type: day_type).and_return(score_range)
    allow(BusinessHour::RedisUtil).to receive(:zrangebyscore).with(redis_key, *score_range).and_return(zrange_result)
    allow(AgentAvailability::Account::BusinessCalendarUtil).to receive(:group_by_account_id).with(zrange_result).and_return(accounts_with_business_hour)
  end

  describe '#call' do
    it 'returns grouped business hours by account ID' do
      expect(subject.call).to eq(accounts_with_business_hour)
      expect(score_range_calculator_class).to have_received(:calculate).with(time: time, day_type: day_type)
      expect(BusinessHour::RedisUtil).to have_received(:zrangebyscore).with(redis_key, 1000, 2000)
      expect(AgentAvailability::Account::BusinessCalendarUtil).to have_received(:group_by_account_id).with(zrange_result)
    end
  end
end

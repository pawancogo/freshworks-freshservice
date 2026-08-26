# frozen_string_literal: true

# Unit run may not load ActiveSupport; updater uses 1.month.to_i for DST expiry.
Integer.class_eval { def month; self * 30 * 24 * 60 * 60; end } unless 1.respond_to?(:month)

require "#{ROOT}/app/services/business_hour/time_score/updater"
RSpec.describe BusinessHour::TimeScore::Updater, type: :unit do
  let(:business_calendar) do instance_double('BusinessCalendar', id: 123, fullweek: false,
    holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], weekdays: [1, 2, 3, 4, 5], previous_changes: {}) end
  let(:days) { business_calendar.weekdays }
  let(:day_type) { 'workday' }
  let(:action) { :update }
  let(:account) { instance_double('Account', id: 1) }

  let(:score_data) do
    {
      'start_key' => [[100, '1:123:1'], [200, '1:123:2']],
      'end_key'   => [[300, '1:123:1'], [400, '1:123:2']]
    }
  end

  subject(:updater) { described_class.new(business_calendar: business_calendar, days: days, day_type: day_type, action: action) }

  before do
    stub_const('RedisUtil', class_double('RedisUtil').as_stubbed_const)
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)
    stub_const('BusinessHour::TimeScore::ScoreBuilderFactory', Class.new) unless defined?(BusinessHour::TimeScore::ScoreBuilderFactory)
    allow(BusinessHour::TimeScore::ScoreBuilderFactory).to receive(:build).with(business_calendar, day_type, days, action)
      .and_return(double(call: score_data))
    stub_const('TaggedLogWriter', Class.new)
    allow(TaggedLogWriter).to receive(:error)

    allow(RedisUtil).to receive(:update)
    allow(RedisUtil).to receive(:delete)
  end

  describe '#call' do
    context 'when action is update' do
      it 'add time_scores to redis' do
        updater.call
        expect(RedisUtil).to have_received(:update).with('start_key', score_data['start_key'])
        expect(RedisUtil).to have_received(:update).with('end_key', score_data['end_key'])
      end

      context 'when day_type is DST' do
        let(:day_type) { 'dst_workday' }

        it 'calls update with 1 month expiry as third argument' do
          updater.call
          expect(RedisUtil).to have_received(:update).with('start_key', score_data['start_key'], 1.month.to_i)
          expect(RedisUtil).to have_received(:update).with('end_key', score_data['end_key'], 1.month.to_i)
        end
      end
    end

    context 'when action is delete' do
      let(:action) { :delete }

      it 'remove time_scores from redis' do
        updater.call
        expect(RedisUtil).to have_received(:delete).with('start_key', score_data['start_key'])
        expect(RedisUtil).to have_received(:delete).with('end_key', score_data['end_key'])
      end
    end

    context 'when exection occurs' do
      let(:action) { :update }

      before do
        allow(RedisUtil).to receive(:update).and_raise(StandardError.new('Redis error'))
      end

      it 'logs the error with tagged logger' do
        expect(TaggedLogWriter).to receive(:error) do |args|
          expect(args[:msg]).to match(/Error syncing day score:/)
          expect(args[:tag]).to eq("BusinessCalendarRedisTimescoreUpdate - #{account.id}")
        end
        updater.call
      end
    end
  end
end

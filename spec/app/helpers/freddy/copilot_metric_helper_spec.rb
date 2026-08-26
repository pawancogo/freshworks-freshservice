# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::CopilotMetricHelper, type: :helper do
  describe '.low_metrics?' do
    let(:account) { instance_double(Account, used_co_pilot_count: 5) }

    context 'when total_assisted_tickets is below threshold' do
      it 'returns true' do
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: 50 })).to be true
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: 0 })).to be true
      end
    end

    context 'when total_assisted_tickets is at or above threshold' do
      it 'returns false when used_co_pilot_count is also at or above threshold' do
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: 100 })).to be false
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: 200 })).to be false
      end
    end

    context 'when used_co_pilot_count is below MIN_USED_LICENSE_THRESHOLD' do
      let(:account) { instance_double(Account, used_co_pilot_count: 1) }

      it 'returns true even when total_assisted_tickets is high' do
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: 500 })).to be true
      end
    end

    context 'when metrics has string total_assisted_tickets' do
      it 'coerces to integer and compares correctly' do
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: '99' })).to be true
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: '100' })).to be false
      end
    end

    context 'when total_assisted_tickets is nil or missing' do
      it 'treats as 0 and returns true' do
        expect(described_class.low_metrics?(account: account, metrics: {})).to be true
        expect(described_class.low_metrics?(account: account, metrics: { total_assisted_tickets: nil })).to be true
      end
    end
  end

  describe '.format_ticket_count' do
    context 'when count is nil' do
      it 'returns "0"' do
        expect(described_class.format_ticket_count(nil)).to eq('0')
      end
    end

    context 'when count is zero' do
      it 'returns "0"' do
        expect(described_class.format_ticket_count(0)).to eq('0')
      end
    end

    context 'when count is below first threshold' do
      it 'returns the count as string' do
        expect(described_class.format_ticket_count(100)).to eq('100')
        expect(described_class.format_ticket_count(450)).to eq('450')
        expect(described_class.format_ticket_count(499)).to eq('499')
      end
    end

    context 'when count is at or above thresholds' do
      it 'returns "500+" for counts >= 500' do
        expect(described_class.format_ticket_count(500)).to eq('500+')
        expect(described_class.format_ticket_count(750)).to eq('500+')
        expect(described_class.format_ticket_count(999)).to eq('500+')
      end

      it 'returns "1000+" for counts >= 1000' do
        expect(described_class.format_ticket_count(1000)).to eq('1000+')
        expect(described_class.format_ticket_count(1500)).to eq('1000+')
        expect(described_class.format_ticket_count(1999)).to eq('1000+')
      end

      it 'returns "2000+" for counts >= 2000' do
        expect(described_class.format_ticket_count(2000)).to eq('2000+')
        expect(described_class.format_ticket_count(3500)).to eq('2000+')
      end

      it 'returns "5000+" for counts >= 5000' do
        expect(described_class.format_ticket_count(5000)).to eq('5000+')
        expect(described_class.format_ticket_count(7500)).to eq('5000+')
      end

      it 'returns "10000+" for counts >= 10000' do
        expect(described_class.format_ticket_count(10000)).to eq('10000+')
        expect(described_class.format_ticket_count(15000)).to eq('10000+')
        expect(described_class.format_ticket_count(19999)).to eq('10000+')
      end

      it 'returns "20000+" for counts >= 20000' do
        expect(described_class.format_ticket_count(20000)).to eq('20000+')
        expect(described_class.format_ticket_count(35000)).to eq('20000+')
        expect(described_class.format_ticket_count(49999)).to eq('20000+')
      end

      it 'returns "50000+" for counts >= 50000' do
        expect(described_class.format_ticket_count(50000)).to eq('50000+')
        expect(described_class.format_ticket_count(75000)).to eq('50000+')
        expect(described_class.format_ticket_count(99999)).to eq('50000+')
      end

      it 'returns "100000+" for counts >= 100000' do
        expect(described_class.format_ticket_count(100000)).to eq('100000+')
        expect(described_class.format_ticket_count(150000)).to eq('100000+')
      end
    end
  end

  describe '.format_hours' do
    context 'when hours is nil' do
      it 'returns "0"' do
        expect(described_class.format_hours(nil)).to eq('0')
      end
    end

    context 'when hours is zero' do
      it 'returns "0"' do
        expect(described_class.format_hours(0)).to eq('0')
      end
    end

    context 'when hours is below smallest threshold' do
      it 'returns exact number for values below 20' do
        expect(described_class.format_hours(1)).to eq('1')
        expect(described_class.format_hours(3)).to eq('3')
        expect(described_class.format_hours(5)).to eq('5')
        expect(described_class.format_hours(7)).to eq('7')
        expect(described_class.format_hours(10)).to eq('10')
        expect(described_class.format_hours(12)).to eq('12')
        expect(described_class.format_hours(15)).to eq('15')
        expect(described_class.format_hours(17)).to eq('17')
        expect(described_class.format_hours(19)).to eq('19')
      end
    end

    context 'when hours is at or above thresholds' do
      it 'returns "20+" for hours >= 20' do
        expect(described_class.format_hours(20)).to eq('20+')
        expect(described_class.format_hours(25)).to eq('20+')
        expect(described_class.format_hours(29)).to eq('20+')
      end

      it 'returns "30+" for hours >= 30' do
        expect(described_class.format_hours(30)).to eq('30+')
        expect(described_class.format_hours(35)).to eq('30+')
        expect(described_class.format_hours(39)).to eq('30+')
      end

      it 'returns "40+" for hours >= 40' do
        expect(described_class.format_hours(40)).to eq('40+')
        expect(described_class.format_hours(43)).to eq('40+')
      end

      it 'returns "50+" for hours >= 50' do
        expect(described_class.format_hours(50)).to eq('50+')
        expect(described_class.format_hours(75)).to eq('50+')
      end

      it 'returns "100+" for hours >= 100' do
        expect(described_class.format_hours(100)).to eq('100+')
        expect(described_class.format_hours(150)).to eq('100+')
      end

      it 'returns "200+" for hours >= 200' do
        expect(described_class.format_hours(200)).to eq('200+')
        expect(described_class.format_hours(350)).to eq('200+')
      end

      it 'returns "500+" for hours >= 500' do
        expect(described_class.format_hours(500)).to eq('500+')
        expect(described_class.format_hours(750)).to eq('500+')
      end

      it 'returns "1000+" for hours >= 1000' do
        expect(described_class.format_hours(1000)).to eq('1000+')
        expect(described_class.format_hours(5000)).to eq('1000+')
      end
    end
  end
end

# frozen_string_literal: true
require 'spec_helper'
RSpec.describe BusinessHour::TimeScore::BaseScoreBuilder do
  let(:business_calendar) { double('BusinessCalendar', time_zone: 'Asia/Kolkata') }
  let(:timezone) { double('TimeZone', formatted_offset: '+05:30') }
  let(:days) { [1, 2] }
  let(:action) { :update }
  let(:shard_name) { 'shard_1' }

  class TestScoreBuilder < BusinessHour::TimeScore::BaseScoreBuilder
    private

    def start_key
      'start_key'
    end

    def end_key
      'end_key'
    end

    def start_score(day)
      "start_score_#{day}"
    end

    def end_score(day)
      "end_score_#{day}"
    end

    def member(day)
      "member_#{day}"
    end
  end

  subject(:builder) { TestScoreBuilder.new(business_calendar: business_calendar, days: days, action: action) }

  before do
    allow(ActiveRecord::Base).to receive_message_chain(:current_shard_selection, :shard).and_return(shard_name)
  end

  describe '#call' do
    context 'when action is update' do
      it 'returns a hash with start and end scores' do
        expected_result = {
          'start_key' => [%w[start_score_1 member_1], %w[start_score_2 member_2]],
          'end_key' => [%w[end_score_1 member_1], %w[end_score_2 member_2]]
        }
        expect(builder.call).to eq(expected_result)
      end
    end

    context 'when action is remove' do
      let(:action) { :remove }

      it 'returns a hash with only member keys' do
        expected_result = {
          'start_key' => %w[member_1 member_2],
          'end_key' => %w[member_1 member_2]
        }
        expect(builder.call).to eq(expected_result)
      end
    end
  end

  describe 'abstract methods' do
    it 'raises NotImplementedError for abstract methods in the base class' do
      base_score_builder = described_class.new(business_calendar: business_calendar, days: days, action: action)
      expect { base_score_builder.send(:start_key) }.to raise_error(NotImplementedError)
      expect { base_score_builder.send(:end_key) }.to raise_error(NotImplementedError)
      expect { base_score_builder.send(:start_score, 1) }.to raise_error(NotImplementedError)
      expect { base_score_builder.send(:end_score, 1) }.to raise_error(NotImplementedError)
      expect { base_score_builder.send(:member, 1) }.to raise_error(NotImplementedError)
    end
  end
end

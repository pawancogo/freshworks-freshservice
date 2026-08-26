# frozen_string_literal: true
require 'rails_helper'

module Csat
  RSpec.describe SurveyTriggerCentralMethods do
    describe 'audience change' do
      include Csat::SurveyTriggerCentralMethods

      let(:subject) { Class.new.include(described_class) }

      it 'should verify audience has custom deleted field' do
        result = subject.new.process_audience_changes([['requester', "cf_#{Time.now.to_i}"], ['requester']])
        expect(result).to eq([['requester', nil], ['requester']])
      end

      let(:channel_data) do
        [
          { 'type' => 'EMAIL', 'id' => 'on' },
          { 'type' => 'SLACK', 'id' => 'off' }
        ]
      end

      it 'uses compare_channel_hash with field as old when type is :old' do
        result = subject.new.get_remaining_channels(channel_data, :old)
        expect(result).to eq(
          'EMAIL' => { 'type' => ['EMAIL', nil], 'id' => ['on', nil] },
          'SLACK' => { 'type' => ['SLACK', nil], 'id' => ['off', nil] }
        )
      end

      it 'uses compare_channel_hash with field as new when type is not :old' do
        result = subject.new.get_remaining_channels(channel_data, :new)
        expect(result).to eq(
          'EMAIL' => { 'type' => [nil, 'EMAIL'], 'id' => [nil, 'on'] },
          'SLACK' => { 'type' => [nil, 'SLACK'], 'id' => [nil, 'off'] }
        )
      end
    end
  end
end

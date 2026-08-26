# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Trace do
  describe '#init' do
    it 'initializes a Trace' do
      trace = ServiceBot::Freddy::Trace.new(trace_id: SecureRandom.uuid)
      trace.init
      expect(trace.send(:value)).to eq(['active'])
    end
  end

  describe '#value' do
    context 'when trace is active' do
      it 'returns value' do
        trace_id = SecureRandom.uuid
        ServiceBot::Freddy::Trace.new(trace_id: trace_id).init
        trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        expect(trace.send(:value)).to eq(%w(active))
      end
    end
    context 'when trace is inactive' do
      it 'return nil' do
        trace_id = SecureRandom.uuid
        ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        expect(trace.send(:value)).to eq(nil)
      end
    end
  end

  describe '#valid?' do
    context 'when property is a traced property' do
      it 'returns true' do
        trace = ServiceBot::Freddy::Trace.new(trace_id: SecureRandom.uuid)
        trace.init
        expect(trace.valid?(:ticket_created)).to eq(true)
      end
    end
    context 'when property is a non traced property' do
      it 'returns false' do
        trace = ServiceBot::Freddy::Trace.new(trace_id: SecureRandom.uuid)
        trace.init
        expect(trace.valid?(:non_traced_property)).to eq(false)
      end
    end
    context 'when feedback is already sent' do
      it 'returns false' do
        trace_id = SecureRandom.uuid
        trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        trace.init
        trace.feedback_sent!(:ticket_created)
        new_trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        expect(new_trace.valid?(:ticket_created)).to eq(false)
      end
    end
    context 'when feedback is not yet sent' do
      it 'returns true' do
        trace_id = SecureRandom.uuid
        trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        trace.init
        new_trace = ServiceBot::Freddy::Trace.new(trace_id: trace_id)
        expect(new_trace.valid?(:ticket_created)).to eq(true)
      end
    end
  end

  describe '#feedback_sent!' do
    it 'sends the feedback' do
      trace = ServiceBot::Freddy::Trace.new(trace_id: SecureRandom.uuid)
      trace.init
      expect(trace.feedback_sent!(:ticket_created)).to eq(true)
      expect(trace.send(:value)).to match_array(%w(ticket_created active))
    end
  end
end

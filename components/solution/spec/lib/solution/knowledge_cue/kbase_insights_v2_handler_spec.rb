# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Solution::KnowledgeCue::KbaseInsightsV2Handler, type: :service do
  let(:params) { { method: :GET, path: :suggested_cues } }
  let(:handler) { described_class.new(params: params) }

  before do
    user = double('User', group_ids: [1, 2, 3])
    allow(User).to receive(:current).and_return(user)
  end

  describe '#group_ids_query_param' do
    context 'when the user has no group IDs' do
      before do
        allow(handler).to receive(:group_ids).and_return(0)
      end

      it 'add group_id 0 in the request' do
        expect(handler.send(:group_ids_query_param)).to eq('&group_ids=0')
      end
    end

    context 'when the user has group IDs within the limit' do
      let(:group_ids) { [10, 20, 30].join(',') }
      before do
        allow(handler).to receive(:group_ids).and_return(group_ids)
      end

      it 'returns a formatted query parameter string with joined IDs' do
        expected_string = "&group_ids=#{group_ids}"
        expect(handler.send(:group_ids_query_param)).to eq(expected_string)
      end
    end
  end

  describe '#group_ids' do
    context 'when the user has accessible groups' do
      it 'returns a comma-separated string of unique group IDs' do
        allow(User.current).to receive(:accessible_groups).with(:manage_tickets).and_return([100, 200, 300, 100])
        expect(handler.send(:group_ids)).to eq('100,200,300')
      end
    end

    context 'when the user has more groups than MAX_GROUP' do
      # Create a large array of group IDs
      let(:large_group_list) { (1..1000).to_a }

      it 'returns a comma-separated string, truncated to MAX_GROUP' do
        allow(User.current).to receive(:accessible_groups).with(:manage_tickets).and_return(large_group_list)
        expected_result = large_group_list.first(described_class::MAX_GROUP).join(',')
        expect(handler.send(:group_ids)).to eq(expected_result)
      end
    end

    context 'when the user has no accessible groups' do
      it 'returns an empty string' do
        allow(User.current).to receive(:accessible_groups).with(:manage_tickets).and_return([])
        expect(handler.send(:group_ids)).to eq('')
      end
    end

    context 'when the user accessible_groups returns nil' do
      it 'returns an empty string' do
        allow(User.current).to receive(:accessible_groups).with(:manage_tickets).and_return(nil)
        expect(handler.send(:group_ids)).to eq('')
      end
    end
  end
end

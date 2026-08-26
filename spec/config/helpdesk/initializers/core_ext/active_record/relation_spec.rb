# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'ActiveRecord::Relation exec_method_in_batches_async extension', type: :model do
  let(:mock_executor) { instance_double('BulkProcessing::ExecMethodInBatchesAsync') }
  let(:relation) { account.business_calendar }
  let(:conditions) { { status: 'active' } }
  let(:options) { { exec_method_name: { push_to_route_iq: nil } } }

  before do
    allow(BulkProcessing::ExecMethodInBatchesAsync).to receive(:new).and_return(mock_executor)
    allow(mock_executor).to receive(:execute).and_return(100)
  end

  describe 'ActiveRecord::Relation#exec_method_in_batches_async' do
    it 'creates ExecMethodInBatchesAsync and executes it' do
      expect(BulkProcessing::ExecMethodInBatchesAsync).to receive(:new).with(
        relation, conditions, options
      ).and_return(mock_executor)
      expect(mock_executor).to receive(:execute).and_return(100)

      result = relation.exec_method_in_batches_async(conditions, options)
      expect(result).to eq(100)
    end

    it 'works with nil conditions' do
      expect(BulkProcessing::ExecMethodInBatchesAsync).to receive(:new).with(
        relation, nil, options
      ).and_return(mock_executor)

      relation.exec_method_in_batches_async(nil, options)
    end

    it 'works with empty options' do
      expect(BulkProcessing::ExecMethodInBatchesAsync).to receive(:new).with(
        relation, conditions, {}
      ).and_return(mock_executor)

      relation.exec_method_in_batches_async(conditions, {})
    end
  end

  describe 'ActiveRecord::Base.exec_method_in_batches_async class method' do
    it 'calls where(nil).exec_method_in_batches_async' do
      expect(BusinessCalendar).to receive(:where).with(nil).and_return(relation)
      expect(relation).to receive(:exec_method_in_batches_async).with(conditions, options).and_return(100)

      result = BusinessCalendar.exec_method_in_batches_async(conditions, options)
      expect(result).to eq(100)
    end
  end
end

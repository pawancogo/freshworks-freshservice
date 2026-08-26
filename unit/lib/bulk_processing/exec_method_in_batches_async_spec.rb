# frozen_string_literal: true

module BulkProcessing
  class UpdateAllInBatchesAsync
    attr_reader :current_class, :conditions, :options, :records_count, :caller_joins

    def initialize(current_class, updates_hash, conditions, options = {})
      @current_class = current_class.joins(options.dig(:bulk_processing, :caller_joins)&.map(&:to_sym))
      @conditions = conditions
      @options = options
      @records_count = 0
      @caller_joins = options.dig(:bulk_processing, :caller_joins)&.map(&:to_sym)
    end

    def start_id
      options[:start_id] || 0
    end
  end
end

class Object
  def blank?
    respond_to?(:empty?) ? empty? : !self
  end
end

require "#{ROOT}/lib/bulk_processing/exec_method_in_batches_async"

RSpec.describe BulkProcessing::ExecMethodInBatchesAsync, type: :unit do
  let(:mock_current_class) { instance_double('CurrentClass', klass: double('Klass', name: 'TestClass')) }
  let(:conditions) { { status: 'active' } }
  let(:options) { { progress_flag: 'test_flag', start_id: 0 } }
  let(:mock_progress_tracker) { instance_double('BulkProcessing::ProgressTracker') }

  subject { described_class.new(mock_current_class, conditions, options) }

  before do
    stub_const('BulkProcessing::ProgressTracker', class_double('BulkProcessing::ProgressTracker'))
    stub_const('BulkProcessing::ExecMethodInBatches', class_double('BulkProcessing::ExecMethodInBatches'))
    stub_const('BulkProcessing::Util', class_double('BulkProcessing::Util'))

    allow(mock_current_class).to receive(:joins).and_return(mock_current_class)
    allow(BulkProcessing::Util).to receive(:get_whitelisted_options).and_return(options)
    allow(BulkProcessing::ProgressTracker).to receive(:new).and_return(mock_progress_tracker)
    allow(mock_progress_tracker).to receive(:track_progress)
    allow(mock_progress_tracker).to receive(:complete_progress)
  end

  describe '#initialize' do
    it 'initializes with progress tracker' do
      expect(BulkProcessing::ProgressTracker).to receive(:new).with(
        progress_flag: options[:progress_flag],
        start_id: 0
      )
      described_class.new(mock_current_class, conditions, options)
    end
  end

  describe '#fetch_records_in_batch' do
    let(:mock_table_name) { 'test_table' }
    let(:mock_relation) { double('ActiveRecord::Relation') }
    let(:mock_records) { %w[record1 record2] }
    let(:mock_class_of_relation) { double('ClassOfRelation', table_name: mock_table_name) }

    before do
      allow(mock_current_class).to receive(:table_name).and_return(mock_table_name)
      allow(mock_current_class).to receive(:klass).and_return(double('Klass', name: 'TestClass'))
      allow(subject).to receive(:select_columns).and_return('id')
      allow(subject).to receive(:batch_size).and_return(500)
      allow(BulkProcessing::Util).to receive(:find_class_of_relation).with(anything, anything).and_return(mock_class_of_relation)
      allow(BulkProcessing::Util).to receive(:construct_exec_methods).with(anything, anything, anything).and_return(nil)
    end

    it 'orders records by id for proper batch processing' do
      expect(mock_current_class).to receive(:where).with(conditions).and_return(mock_relation)
      expect(mock_relation).to receive(:where).with("#{mock_table_name}.id >= ?", 0).and_return(mock_relation)
      expect(mock_relation).to receive(:reorder).with(:id).and_return(mock_relation)
      expect(mock_relation).to receive(:select).with('id').and_return(mock_relation)
      expect(mock_relation).to receive(:includes).with(nil).and_return(mock_relation)
      expect(mock_relation).to receive(:limit).with(501).and_return(mock_records)

      result = subject.send(:fetch_records_in_batch)
      expect(result).to eq(mock_records)
    end
  end

  describe '#execute' do
    it 'completes progress when no records are present initially' do
      empty_batch = []
      allow(empty_batch).to receive(:present?).and_return(false)
      allow(subject).to receive(:fetch_records_in_batch).and_return(empty_batch)
      allow(subject).to receive(:records_count).and_return(0)

      expect(mock_progress_tracker).to receive(:track_progress)
      expect(mock_progress_tracker).to receive(:complete_progress)
      expect(subject).not_to receive(:process_batch)

      result = subject.execute
      expect(result).to eq(0)
    end

    it 'processes batches until completion' do
      batch_with_records = ['record1']
      empty_batch = []
      allow(batch_with_records).to receive(:present?).and_return(true)
      allow(empty_batch).to receive(:present?).and_return(false)
      allow(subject).to receive(:fetch_records_in_batch).and_return(batch_with_records, empty_batch)
      allow(subject).to receive(:calculate_record_ids_and_batch_size).and_return([[1, 2], nil])
      allow(subject).to receive(:push_to_downstream)
      allow(subject).to receive(:add_to_records_count)
      allow(subject).to receive(:records_count).and_return(2)

      expect(mock_progress_tracker).to receive(:track_progress)
      expect(mock_progress_tracker).to receive(:complete_progress)
      expect(subject).to receive(:process_batch).with(['record1'])

      result = subject.execute
      expect(result).to eq(2)
    end

    it 'enqueues next batch when capacity is exceeded' do
      batch_with_records = ['record1']
      allow(batch_with_records).to receive(:present?).and_return(true)
      allow(subject).to receive(:fetch_records_in_batch).and_return(batch_with_records)
      allow(subject).to receive(:calculate_record_ids_and_batch_size).and_return([[1, 2], 100])
      allow(subject).to receive(:push_to_downstream)
      allow(subject).to receive(:add_to_records_count)
      allow(subject).to receive(:below_inline_records_capacity?).and_return(false)
      allow(subject).to receive(:enqueue_next_batch_processing)
      allow(subject).to receive(:records_count).and_return(2)

      expect(subject).to receive(:enqueue_next_batch_processing).with(100)
      subject.execute
    end

    it 'breaks out of loop when capacity is exceeded' do
      batch_with_records = ['record1']
      allow(batch_with_records).to receive(:present?).and_return(true)
      allow(subject).to receive(:fetch_records_in_batch).and_return(batch_with_records)
      allow(subject).to receive(:calculate_record_ids_and_batch_size).and_return([[1, 2], 100])
      allow(subject).to receive(:push_to_downstream)
      allow(subject).to receive(:add_to_records_count)
      allow(subject).to receive(:complete_execution?).and_return(false)
      allow(subject).to receive(:capacity_exceeded?).and_return(true)
      allow(subject).to receive(:records_count).and_return(2)

      expect(subject).to receive(:process_batch).with(['record1']).once
      expect(subject).to receive(:capacity_exceeded?).and_return(true)

      result = subject.execute
      expect(result).to eq(2)
    end

    it 'continues processing when capacity is not exceeded' do
      batch_with_records = %w[record1 record2]
      empty_batch = []
      allow(batch_with_records).to receive(:present?).and_return(true)
      allow(empty_batch).to receive(:present?).and_return(false)
      allow(subject).to receive(:fetch_records_in_batch).and_return(batch_with_records, batch_with_records, empty_batch)
      allow(subject).to receive(:calculate_record_ids_and_batch_size).and_return([[1, 2], 100])
      allow(subject).to receive(:push_to_downstream)
      allow(subject).to receive(:add_to_records_count)
      allow(subject).to receive(:complete_execution?).and_return(false, false, true)
      allow(subject).to receive(:capacity_exceeded?).and_return(false)
      allow(subject).to receive(:records_count).and_return(4)

      expect(subject).to receive(:process_batch).with(%w[record1 record2]).twice
      expect(subject).to receive(:capacity_exceeded?).at_least(:once).and_return(false)

      result = subject.execute
      expect(result).to eq(4)
    end
  end

  describe '#process_batch' do
    let(:recs_batch) { %w[record1 record2] }

    before do
      allow(subject).to receive(:calculate_record_ids_and_batch_size).and_return([[1, 2], 100])
      allow(subject).to receive(:push_to_downstream)
      allow(subject).to receive(:add_to_records_count)
    end

    it 'processes batch and updates next_batch_id' do
      expect(subject).to receive(:calculate_record_ids_and_batch_size).with(recs_batch)
      expect(subject).to receive(:push_to_downstream).with(recs_batch, [1, 2])
      expect(subject).to receive(:add_to_records_count).with(2)

      subject.send(:process_batch, recs_batch)

      expect(subject.next_batch_id).to eq(100)
      expect(subject.options[:start_id]).to eq(100)
    end
  end

  describe '#complete_execution?' do
    it 'completes progress and returns true when next_batch_id is nil' do
      allow(subject).to receive(:next_batch_id).and_return(nil)
      expect(mock_progress_tracker).to receive(:complete_progress)

      result = subject.send(:complete_execution?)
      expect(result).to be true
    end

    it 'returns false when next_batch_id is present' do
      allow(subject).to receive(:next_batch_id).and_return(100)

      result = subject.send(:complete_execution?)
      expect(result).to be false
    end
  end

  describe '#capacity_exceeded?' do
    it 'returns false when capacity is not exceeded' do
      allow(subject).to receive(:below_inline_records_capacity?).and_return(true)

      result = subject.send(:capacity_exceeded?)
      expect(result).to be false
    end

    it 'enqueues next batch and returns true when capacity is exceeded' do
      allow(subject).to receive(:below_inline_records_capacity?).and_return(false)
      allow(subject).to receive(:next_batch_id).and_return(100)
      allow(subject).to receive(:enqueue_next_batch_processing)

      expect(subject).to receive(:enqueue_next_batch_processing).with(100)

      result = subject.send(:capacity_exceeded?)
      expect(result).to be true
    end
  end

  describe '#enqueue_next_batch_processing' do
    let(:mock_rails_logger) { instance_double('Logger') }
    let(:mock_sidekiq_worker_class) { class_double('SidekiqWorker') }

    before do
      stub_const('Rails', double('Rails', logger: mock_rails_logger))
      stub_const('SidekiqWorker', mock_sidekiq_worker_class)
      allow(mock_rails_logger).to receive(:info)
      allow(mock_sidekiq_worker_class).to receive(:enqueue)
    end

    it 'enqueues the correct worker with proper parameters' do
      expect(mock_rails_logger).to receive(:info).with("Inside exec method in batches async: TestClass start_id: 100")
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
        BulkProcessing::ExecMethodInBatches,
        {
          class_name: 'TestClass',
          conditions: conditions,
          options: options.merge(
            { start_id: 100, bulk_processing: { caller_joins: nil } }
          )
        }
      )

      subject.send(:enqueue_next_batch_processing, 100)
    end
  end
end

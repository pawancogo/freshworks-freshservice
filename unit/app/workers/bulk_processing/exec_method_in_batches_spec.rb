# frozen_string_literal: true

require "#{ROOT}/app/workers/bulk_processing/exec_method_in_batches"

RSpec.describe BulkProcessing::ExecMethodInBatches, type: :unit do
  let(:class_name) { 'TestClass' }
  let(:conditions) { { status: 'active' } }
  let(:options) { { start_id: 0 } }
  let(:args) do
    {
      class_name: class_name.dup, # Use dup to create unfrozen string
      conditions: conditions,
      options: options
    }
  end
  let(:mock_rails_logger) { instance_double('Logger') }
  let(:mock_account) { instance_double('Account', id: 123) }
  let(:mock_class) { class_double('Helpdesk::Ticket') }

  subject { described_class.new }

  before do
    stub_const('Rails', double('Rails', logger: mock_rails_logger))

    stub_const('Account', class_double('Account'))
    allow(Account).to receive(:current).and_return(mock_account)

    allow(mock_rails_logger).to receive(:tagged).and_yield
    allow(mock_rails_logger).to receive(:info)

    stub_const('TestClass', mock_class)
    allow(mock_class).to receive(:exec_method_in_batches_async)

    allow(args).to receive(:deep_symbolize_keys!).and_return(args)
    allow(args[:class_name]).to receive(:constantize).and_return(mock_class)
  end

  describe '#perform' do
    context 'when execution is successful' do
      it 'processes the batch execution successfully' do
        expect(mock_rails_logger).to receive(:tagged).with('ExecMethodInBatches=>123').and_yield
        expect(mock_rails_logger).to receive(:info).with("class_name: #{class_name}, conditions: #{conditions}, options: #{options}")
        expect(mock_class).to receive(:exec_method_in_batches_async).with(conditions, options)

        subject.perform(args)
      end
    end

    context 'when an error occurs' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(mock_class).to receive(:exec_method_in_batches_async).and_raise(error)
        allow(error).to receive(:backtrace).and_return(%w[line1 line2])
      end

      it 'logs the error and re-raises it' do
        expect(mock_rails_logger).to receive(:info).with("ExecMethodInBatches: Error => #{error}\n Backtrace: #{error.backtrace}")

        expect { subject.perform(args) }.to raise_error(StandardError, 'Test error')
      end
    end

    context 'with different class names' do
      let(:class_name) { 'AnotherTestClass' }
      let(:mock_another_class) { class_double('AnotherTestClass') }

      before do
        stub_const('AnotherTestClass', mock_another_class)
        allow(mock_another_class).to receive(:exec_method_in_batches_async)
        allow(args[:class_name]).to receive(:constantize).and_return(mock_another_class)
      end

      it 'works with different class names' do
        expect(mock_another_class).to receive(:exec_method_in_batches_async).with(conditions, options)

        subject.perform(args)
      end
    end

    context 'with complex conditions and options' do
      let(:conditions) { { status: 'active', priority: 'high', created_at: { gte: '2023-01-01' } } }
      let(:options) { { start_id: 100, batch_size: 1000, progress_flag: 'test_flag' } }

      it 'handles complex data structures' do
        expect(mock_class).to receive(:exec_method_in_batches_async).with(conditions, options)

        subject.perform(args)
      end
    end
  end
end

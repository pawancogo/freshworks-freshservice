# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SlowQueueMigration, type: :worker do
  let(:worker) { described_class.new }
  let(:queue) { instance_double(Sidekiq::Queue) }
  before do
    allow(Sidekiq::Queue).to receive(:new).with('slow_queue').and_return(queue)
    # Mock methods on the queue instance
    allow(queue).to receive(:pause!)
    allow(queue).to receive(:paused?).and_return(false)
    allow(queue).to receive(:unpause!)
    mock_job = double('job')
    allow(mock_job).to receive(:[]).with('class').and_return('JobClass')
    allow(mock_job).to receive(:[]).with('args').and_return([{ 'src_queue' => 'slow_queue' }])
    allow(queue).to receive(:each).and_yield(mock_job)
    allow(mock_job).to receive(:delete)
  end
  describe '#perform' do
    context 'when migration is success' do
      it 'slow queue migration without exception' do
        Sidekiq::Testing.fake! do
          worker.perform(["belongs_to_account": true])
          expect(queue.paused?).to be(false)
        end
      end
    end
    context 'when there is a exception during migration' do
      it 'slow queue migration failed with exception' do
        Sidekiq::Testing.fake! do
          failure_job = double('job')
          allow(queue).to receive(:each).and_yield(failure_job).and_raise(StandardError, 'Something went wrong')
          expect { worker.perform(["belongs_to_account": true]) }.to raise_error(RSpec::Mocks::MockExpectationError)
          expect(queue).to have_received(:unpause!).once
        end
      end
    end
  end
end

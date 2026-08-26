# frozen_string_literal: true

RSpec.describe Workspaces::DeactivationWorker, type: :worker, account_mode: :msp do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :delete_workspace }
    it { is_expected.to be_retryable 0 }
  end

  describe '#perform' do
    let(:workspace_id) { Faker::Number.number.to_i }

    it 'calls the DeactivationHandler' do
      expect(Workspaces::DeactivationHandler).to receive(:call).with(workspace_id: workspace_id)
      subject.perform(workspace_id: workspace_id)
    end
  end
end

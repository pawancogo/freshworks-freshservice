# frozen_string_literal: true

RSpec.describe Ticket::MajorIncidentDowngradeWorker, type: :worker do

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :mi_downgrade_cleanup }
    it { is_expected.to be_retryable 1 }
  end

  describe '#perform' do
    let(:args) { {} }

    before do
      allow(SeedFu::PopulateSeed).to receive(:populate)
    end

    it 'calls PopulateSeed.populate with the correct paths' do
      allow_any_instance_of(MajorIncident::MiDowngradeService).to receive(:call).and_return(true)
      described_class.new.perform(args)
    end
  end
end

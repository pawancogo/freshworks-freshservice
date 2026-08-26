# frozen_string_literal: true
require 'rspec'

RSpec.describe Ticket::UpdateTicketFieldValuesSidekiq do
  let(:custom_fields) do
    [
      double(name: 'dropdown1', field_type: 'custom_dropdown'),
      double(name: 'dropdown2', field_type: 'custom_dropdown'),
      double(name: 'text_field', field_type: 'text')
    ]
  end

  let(:custom_fields_relation) do
    custom_fields.select { |f| f.field_type == 'custom_dropdown' }.map(&:name)
  end

  before do
  allow(Config).to receive(:ml_tfs).and_return(
    double(
      config: {
        fields: %w[dropdown1 irrelevant_field],
        trained_data: [{ 'name' => 'dropdown1' }, { 'name' => 'other_field' }],
        threshold: 'high',
        enabled: true
      },
      save: true # Stub the save method to avoid errors
    )
  )
end

  describe '#handle_tfs_custom_field_configs' do
    it 'removes custom dropdown fields from trained_data' do
      described_class.new.send(:handle_tfs_custom_field_configs, custom_fields_relation)

      tfs_config = Config.ml_tfs.config
      expect(tfs_config[:trained_data]).to contain_exactly({ 'name' => 'other_field' })
    end

    it 'removes custom dropdown fields from fields' do
      described_class.new.send(:handle_tfs_custom_field_configs, custom_fields_relation)

      tfs_config = Config.ml_tfs.config
      expect(tfs_config[:fields]).to contain_exactly('irrelevant_field')
    end

    it 'does not alter config when there are no matching custom dropdown fields' do
      non_matching_fields = ['non_matching_field']
      described_class.new.send(:handle_tfs_custom_field_configs, non_matching_fields)

      tfs_config = Config.ml_tfs.config
      expect(tfs_config[:trained_data]).to contain_exactly(
        { 'name' => 'dropdown1' }, { 'name' => 'other_field' }
      )
      expect(tfs_config[:fields]).to contain_exactly('dropdown1', 'irrelevant_field')
    end

    it 'handles repeated calls idempotently' do
      sidekiq_worker = described_class.new
      sidekiq_worker.send(:handle_tfs_custom_field_configs, custom_fields_relation)

      config_after_first_run = Config.ml_tfs.config.dup
      sidekiq_worker.send(:handle_tfs_custom_field_configs, custom_fields_relation)

      expect(Config.ml_tfs.config).to eq(config_after_first_run)
    end
    it 'does not remove custom dropdown fields from trained_data if it is nil' do
      allow(Config).to receive(:ml_tfs).and_return(
        double(
          config: {
            threshold: 'high',
            enabled: true
          },
          save: true # Stub the save method to avoid errors
        )
      )
      described_class.new.send(:handle_tfs_custom_field_configs, custom_fields_relation)

      tfs_config = Config.ml_tfs.config
      expect(tfs_config[:trained_data]).to be_nil
    end
  end
end

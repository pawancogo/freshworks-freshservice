# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::TfsTrainingStatusService, type: :service do
  before { stub_const('Karafka::Freddy::CopilotConstants', ::Freddy::CopilotConstants) }

  let(:current_user) { create_dummy_customer }
  let!(:account) { current_user.account }
  let(:event) { 'fs_tfs_training_status' }
  let(:payload_status) { ::Freddy::CopilotConstants::TFS_TRAINING_PAYLOAD_STATUS }

  let(:base_ml_config) do
    {
      enabled: true,
      fields: %w[priority],
      eligible_fields: %w[priority],
      threshold: 'high',
      trained_data: nil
    }
  end

  let(:model_properties) do
    { 'name' => 'priority', 'status' => payload_status[:success] }
  end

  let(:payload) { { 'model_properties' => model_properties } }

  subject(:service) { described_class.new(event: event, payload: payload) }

  def stub_locked_ml_tfs_config(config_hash)
    config_record = build_config_record(config_hash)
    relation = build_locked_relation(config_record)

    allow(Config).to receive(:transaction).and_yield
    allow(Config).to receive(:unscoped_config).with(:ml_tfs).and_return(relation)

    config_record
  end

  def build_config_record(config_hash)
    stored = config_hash.deep_dup

    instance_double(Config).tap do |config_record|
      allow(config_record).to receive(:config) { stored }

      allow(config_record).to receive(:config=) do |value|
        stored.replace(value)
        value
      end

      allow(config_record).to receive(:save!).and_return(true)
    end
  end

  def build_locked_relation(config_record)
    instance_double(ActiveRecord::Relation).tap do |relation|
      allow(relation).to receive(:lock).and_return(relation)
      allow(relation).to receive(:first).and_return(config_record)
    end
  end

  describe '#call' do
    before do
      account.make_current
    end

    context 'when tfs_unification? is false' do
      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(false)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'returns without updating Config' do
        expect(Config).not_to receive(:transaction)
        service.call
      end
    end

    context 'when ml_tfs is disabled' do
      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config.merge(enabled: false))
      end

      it 'does not update Config' do
        expect(Config).not_to receive(:transaction)
        service.call
      end
    end

    context 'when model_properties is blank' do
      let(:payload) { { 'model_properties' => nil } }

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'does not update Config' do
        expect(Config).not_to receive(:transaction)
        service.call
      end
    end

    context 'when training status is blank' do
      let(:model_properties) { { 'name' => 'priority', 'status' => nil } }

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'returns early from merge_trained_data without updating Config' do
        expect(Config).not_to receive(:transaction)
        service.call
      end
    end

    context 'when field is not in enabled ml_tfs fields' do
      let(:model_properties) do
        { 'name' => 'impact', 'status' => payload_status[:success] }
      end

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'does not update Config' do
        expect(Config).not_to receive(:transaction)
        service.call
      end
    end

    context 'when status is SUCCESS and trained_data was blank' do
      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'merges trained_data with model_trained true and enqueues eligibility email worker' do
        config_record = stub_locked_ml_tfs_config(base_ml_config)
        expect(config_record).to receive(:config=) do |merged|
          expect(merged[:trained_data]).to include(
            hash_including('name' => 'priority', 'model_trained' => true, 'training_issue' => nil)
          )
        end
        expect(config_record).to receive(:save!)

        service.call

        expect(SidekiqWorker).to have_received(:enqueue).with(Ml::TicketFieldSuggester::SendEligibilityEmail, fields: [])
      end
    end

    context 'when status is SUCCESS and trained_data already present' do
      let(:existing) { [{ 'name' => 'priority', 'model_trained' => false, 'training_issue' => 'insufficient_data' }] }

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config.merge(trained_data: existing))
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'updates the row but does not enqueue email' do
        config_record = stub_locked_ml_tfs_config(base_ml_config.merge(trained_data: existing))
        expect(config_record).to receive(:config=) do |merged|
          row = merged[:trained_data].find { |e| e['name'] == 'priority' }
          expect(row['model_trained']).to eq(true)
          expect(row['training_issue']).to be_nil
        end
        expect(config_record).to receive(:save!)

        service.call

        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context 'when status is INSUFFICIENT_DATA' do
      let(:model_properties) do
        { 'name' => 'priority', 'status' => payload_status[:insufficient_data] }
      end

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'stores training_issue insufficient_data and model_trained false' do
        config_record = stub_locked_ml_tfs_config(base_ml_config)
        expect(config_record).to receive(:config=) do |merged|
          row = merged[:trained_data].first
          expect(row['training_issue']).to eq('insufficient_data')
          expect(row['model_trained']).to eq(false)
        end
        expect(config_record).to receive(:save!)

        service.call
      end
    end

    context 'when status is PARTIALLY_INSUFFICIENT_DATA' do
      let(:model_properties) do
        {
          'name' => 'priority',
          'status' => payload_status[:partially_insufficient_data]
        }
      end

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'stores training_issue partially_insufficient_data' do
        config_record = stub_locked_ml_tfs_config(base_ml_config)
        expect(config_record).to receive(:config=) do |merged|
          row = merged[:trained_data].first
          expect(row['training_issue']).to eq('partially_insufficient_data')
          expect(row['model_trained']).to eq(false)
        end
        expect(config_record).to receive(:save!)

        service.call
      end
    end

    context 'when payload name is group' do
      let(:model_properties) do
        { 'name' => 'group', 'status' => payload_status[:success] }
      end

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config.merge(fields: %w[group_id], eligible_fields: %w[group_id]))
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'maps to group_id in trained_data' do
        group_config = base_ml_config.merge(fields: %w[group_id], eligible_fields: %w[group_id])
        config_record = stub_locked_ml_tfs_config(group_config)
        expect(config_record).to receive(:config=) do |merged|
          expect(merged[:trained_data].first['name']).to eq('group_id')
        end
        expect(config_record).to receive(:save!)

        service.call
      end
    end

    context 'when status is unknown' do
      let(:model_properties) { { 'name' => 'priority', 'status' => 'UNKNOWN_STATUS' } }

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'raises ArgumentError' do
        stub_locked_ml_tfs_config(base_ml_config)
        expect { service.call }.to raise_error(ArgumentError, /Invalid training status/)
      end
    end

    context 'when tfs_config is blank inside update_trained_data' do
      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'returns without updating Config' do
        service.instance_variable_set(:@status, payload_status[:success])
        allow(service).to receive(:tfs_config).and_return(nil)

        expect(Config).not_to receive(:transaction)
        service.send(:update_trained_data)
      end
    end

    context 'when ml_tfs config row is missing' do
      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return(base_ml_config)
      end

      it 'does not persist when lock finds no row' do
        relation = instance_double(ActiveRecord::Relation)
        allow(Config).to receive(:transaction).and_yield
        allow(Config).to receive(:unscoped_config).with(:ml_tfs).and_return(relation)
        allow(relation).to receive(:lock).and_return(relation)
        allow(relation).to receive(:first).and_return(nil)

        expect(Karafka::Freddy::TfsTrainedDataUpdater).not_to receive(:new)
        service.call
      end
    end
  end
end

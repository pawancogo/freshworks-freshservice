# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itam::AssociationDestroyWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:account) { Account.current }
  let(:user) { @agent || account.users.first }
  let(:item_id) { 123 }
  let(:item_type) { 'device' }
  let(:archived_obj_id) { 456 }

  before do
    account.make_current
    user&.make_current
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  describe 'sidekiq options' do
    it 'is processed in itam_associations queue' do
      expect(described_class.sidekiq_options['queue']).to eq(:itam_associations)
    end

    it 'has default retry policy' do
      expect(described_class.sidekiq_options['retry']).to eq(0)
    end
  end

  describe 'module inclusion' do
    it 'includes AssociationsHelper' do
      expect(described_class.included_modules).to include(Karafka::Itam::AssociationsHelper)
    end

    it 'inherits from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end
  end

  describe 'BATCH_SIZE constant' do
    it 'is defined as 100' do
      expect(described_class::BATCH_SIZE).to eq(100)
    end
  end

  describe '#perform' do
    let(:args) do
      {
        'item_id' => item_id,
        'item_type' => item_type,
        'archived' => false
      }
    end

    context 'with active entity (non-archived)' do
      before do
        allow(worker).to receive(:destroy_all_associations)
      end

      it 'converts args to HashWithIndifferentAccess' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@item_id)).to eq(item_id)
        expect(worker.instance_variable_get(:@item_type)).to eq(item_type)
      end

      it 'sets instance variables from args' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@item_id)).to eq(123)
        expect(worker.instance_variable_get(:@item_type)).to eq('device')
        expect(worker.instance_variable_get(:@archived)).to eq(false)
        expect(worker.instance_variable_get(:@archived_obj_id)).to be_nil
      end

      it 'calls destroy_all_associations' do
        expect(worker).to receive(:destroy_all_associations)
        worker.perform(args)
      end

      it 'logs completion message' do
        expect(Rails.logger).to receive(:info).with(/Completed AssociationDestroyWorker/)
        worker.perform(args)
      end

      it 'includes account, item_type, and item_id in log message' do
        expect(Rails.logger).to receive(:info).with(/account #{account.id}.*item_type: device.*item_id: 123/)
        worker.perform(args)
      end
    end

    context 'with archived entity' do
      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => item_type,
          'archived' => true,
          'archived_obj_id' => archived_obj_id
        }
      end

      before do
        allow(worker).to receive(:destroy_all_associations)
      end

      it 'sets archived flag correctly' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@archived)).to eq(true)
        expect(worker.instance_variable_get(:@archived_obj_id)).to eq(456)
      end

      it 'calls destroy_all_associations with archived context' do
        expect(worker).to receive(:destroy_all_associations)
        worker.perform(args)
      end
    end

    context 'with symbolized keys in args' do
      let(:args) do
        {
          item_id: item_id,
          item_type: item_type,
          archived: false
        }
      end

      before do
        allow(worker).to receive(:destroy_all_associations)
      end

      it 'handles symbolized keys correctly' do
        expect { worker.perform(args) }.not_to raise_error
        expect(worker.instance_variable_get(:@item_id)).to eq(item_id)
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Test database error' }
      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => item_type,
          'archived' => false
        }
      end

      before do
        allow(worker).to receive(:destroy_all_associations).and_raise(StandardError.new(error_message))
      end

      it 'logs the error with account and item details' do
        expect(Rails.logger).to receive(:error).with(/Error in AssociationDestroyWorker.*account #{account.id}.*item_type: device.*item_id: 123.*#{error_message}/)
        worker.perform(args)
      end

      it 'notifies NewRelic of the error' do
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        worker.perform(args)
      end

      it 'does not raise the exception' do
        expect { worker.perform(args) }.not_to raise_error
      end

      it 'rescues all types of errors' do
        allow(worker).to receive(:destroy_all_associations).and_raise(NoMethodError.new('undefined method'))
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'with current_user_id in args' do
      let(:current_user) { user }
      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => item_type,
          'archived' => false,
          'current_user_id' => current_user.id
        }
      end

      before do
        allow(worker).to receive(:destroy_all_associations)
      end

      it 'calls set_current_user with symbolized args' do
        expect(worker).to receive(:set_current_user).with(hash_including(current_user_id: current_user.id))
        worker.perform(args)
      end
    end
  end

  describe '#destroy_all_associations (private)' do
    let(:args) do
      {
        'item_id' => item_id,
        'item_type' => item_type,
        'archived' => false
      }
    end

    before do
      worker.instance_variable_set(:@account, account)
      worker.instance_variable_set(:@item_id, item_id)
      worker.instance_variable_set(:@item_type, item_type)
      worker.instance_variable_set(:@archived, false)
      worker.instance_variable_set(:@archived_obj_id, nil)
    end

    context 'when active associations exist' do
      before do
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(false)
        allow(worker).to receive(:destroy_associations_for_type)
      end

      it 'iterates through all ASSOCIATION_CONFIGS keys' do
        expect(worker).to receive(:association_exists?).with(:tpcr, :active, anything)
        expect(worker).to receive(:association_exists?).with(:po, :active, anything)
        expect(worker).to receive(:association_exists?).with(:contract, :active, anything)
        worker.send(:destroy_all_associations)
      end

      it 'checks associations with correct state for active items' do
        expect(worker).to receive(:association_exists?).with(:tpcr, :active, hash_including(entity_name: 'device', archived: false))
        worker.send(:destroy_all_associations)
      end

      it 'calls destroy_associations_for_type when associations exist' do
        expect(worker).to receive(:destroy_associations_for_type).with(:tpcr, :active)
        worker.send(:destroy_all_associations)
      end

      it 'does not call destroy_associations_for_type when no associations exist' do
        expect(worker).not_to receive(:destroy_associations_for_type).with(:po, :active)
        worker.send(:destroy_all_associations)
      end
    end

    context 'when archived associations exist' do
      before do
        worker.instance_variable_set(:@archived, true)
        worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
        allow(worker).to receive(:association_exists?).with(:tpcr, :archived, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :archived, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :archived, anything).and_return(false)
        allow(worker).to receive(:destroy_associations_for_type)
      end

      it 'checks associations with archived state' do
        expect(worker).to receive(:association_exists?).with(:tpcr, :archived, hash_including(entity_name: 'device', archived: true))
        worker.send(:destroy_all_associations)
      end

      it 'calls destroy_associations_for_type with archived state' do
        expect(worker).to receive(:destroy_associations_for_type).with(:tpcr, :archived)
        worker.send(:destroy_all_associations)
      end
    end

    context 'when no associations exist' do
      before do
        allow(worker).to receive(:association_exists?).and_return(false)
        allow(worker).to receive(:destroy_associations_for_type)
      end

      it 'does not call destroy_associations_for_type' do
        expect(worker).not_to receive(:destroy_associations_for_type)
        worker.send(:destroy_all_associations)
      end
    end
  end

  describe '#destroy_associations_for_type (private)' do
    let(:mock_model_class) { double('ModelClass') }
    let(:mock_associations) { double('ActiveRecord::Relation') }
    let(:mock_config) do
      {
        type_column: :item_type,
        id_column: :item_id,
        model_class: -> { mock_model_class }
      }
    end

    before do
      worker.instance_variable_set(:@account, account)
      worker.instance_variable_set(:@item_id, item_id)
      worker.instance_variable_set(:@item_type, item_type)
      worker.instance_variable_set(:@archived, false)
      allow(worker).to receive(:resolved_config).with(:tpcr).and_return(mock_config)
      allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type).and_return(10)
    end

    context 'when config is found' do
      before do
        allow(mock_model_class).to receive(:where).and_return(mock_associations)
        allow(mock_associations).to receive(:count).and_return(5)
        allow(mock_associations).to receive(:find_in_batches)
      end

      it 'fetches item_type_id for the association type' do
        expect(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end

      it 'queries model_class with correct parameters' do
        expect(mock_model_class).to receive(:where).with(item_type: 10, item_id: item_id)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end

      it 'logs the count of associations to be destroyed' do
        expect(Rails.logger).to receive(:info).with(/Destroying 5 tpcr associations.*device:123.*account #{account.id}/)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end

      it 'processes associations in batches' do
        expect(mock_associations).to receive(:find_in_batches).with(batch_size: 100)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end
    end

    context 'when using archived_obj_id for archived associations' do
      before do
        worker.instance_variable_set(:@archived, true)
        worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: item_type).and_return(20)
        allow(mock_model_class).to receive(:where).and_return(mock_associations)
        allow(mock_associations).to receive(:count).and_return(3)
        allow(mock_associations).to receive(:find_in_batches)
      end

      it 'uses archived_obj_id instead of item_id' do
        expect(mock_model_class).to receive(:where).with(item_type: 20, item_id: archived_obj_id)
        worker.send(:destroy_associations_for_type, :tpcr, :archived)
      end
    end

    context 'when destroying associations in batch' do
      let(:association1) { double('Association1', id: 1) }
      let(:association2) { double('Association2', id: 2)
}
      let(:batch) { [association1, association2] }

      before do
        allow(mock_model_class).to receive(:where).and_return(mock_associations)
        allow(mock_associations).to receive(:count).and_return(2)
        allow(mock_associations).to receive(:find_in_batches).and_yield(batch)
      end

      it 'destroys each association in the batch' do
        expect(association1).to receive(:destroy)
        expect(association2).to receive(:destroy)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end

      context 'when destroy fails for an association' do
        before do
          allow(association1).to receive(:destroy).and_raise(StandardError.new('Destroy failed'))
          allow(association2).to receive(:destroy)
        end

        it 'logs the error for failed association' do
          expect(Rails.logger).to receive(:error).with(/Failed to destroy tpcr association 1: Destroy failed/)
          worker.send(:destroy_associations_for_type, :tpcr, :active)
        end

        it 'continues destroying other associations' do
          expect(association2).to receive(:destroy)
          worker.send(:destroy_associations_for_type, :tpcr, :active)
        end

        it 'does not raise the exception' do
          expect { worker.send(:destroy_associations_for_type, :tpcr, :active) }.not_to raise_error
        end
      end
    end

    context 'when config is not found' do
      before do
        allow(worker).to receive(:resolved_config).with(:invalid).and_return(nil)
      end

      it 'returns early without processing' do
        expect(mock_model_class).not_to receive(:where)
        worker.send(:destroy_associations_for_type, :invalid, :active)
      end
    end

    context 'when item_type_id is not found' do
      before do
        allow(worker).to receive(:fetch_item_type_id).and_return(nil)
      end

      it 'returns early without processing' do
        expect(mock_model_class).not_to receive(:where)
        worker.send(:destroy_associations_for_type, :tpcr, :active)
      end
    end
  end

  describe '#model_hash (private)' do
    before do
      worker.instance_variable_set(:@item_id, item_id)
      worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
    end

    it 'returns hash with id and archivedobject_id' do
      result = worker.send(:model_hash)
      expect(result).to eq({ 'id' => item_id, 'archivedobject_id' => archived_obj_id })
    end

    it 'returns hash with string keys' do
      result = worker.send(:model_hash)
      expect(result.keys).to all(be_a(String))
    end

    context 'when archived_obj_id is nil' do
      before do
        worker.instance_variable_set(:@archived_obj_id, nil)
      end

      it 'includes nil archived_obj_id in hash' do
        result = worker.send(:model_hash)
        expect(result['archivedobject_id']).to be_nil
      end
    end
  end

  describe 'complete workflow scenarios' do
    context 'destroying device with TPCR and Contract associations' do
      let(:tpcr_association1) { double('TpcrAssociation1', id: 1) }
      let(:tpcr_association2) { double('TpcrAssociation2', id: 2) }
      let(:contract_association) { double('ContractAssociation', id: 3) }
      let(:mock_tpcr_class) { double('TpcrClass') }
      let(:mock_contract_class) { double('ContractClass') }
      let(:tpcr_associations) { double('TpcrRelation') }
      let(:contract_associations) { double('ContractRelation') }

      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => 'device',
          'archived' => false
        }
      end

      before do
        # Mock TPCR config
        allow(worker).to receive(:resolved_config).with(:tpcr).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_tpcr_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: 'device').and_return(10)
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        
        # Mock Contract config
        allow(worker).to receive(:resolved_config).with(:contract).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_contract_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:contract, :active, entity_name: 'device').and_return(30)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(true)
        
        # Mock PO (no associations)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        
        # Mock queries
        allow(mock_tpcr_class).to receive(:where).and_return(tpcr_associations)
        allow(tpcr_associations).to receive(:count).and_return(2)
        allow(tpcr_associations).to receive(:find_in_batches).and_yield([tpcr_association1, tpcr_association2])
        
        allow(mock_contract_class).to receive(:where).and_return(contract_associations)
        allow(contract_associations).to receive(:count).and_return(1)
        allow(contract_associations).to receive(:find_in_batches).and_yield([contract_association])
        
        # Mock destroy
        allow(tpcr_association1).to receive(:destroy)
        allow(tpcr_association2).to receive(:destroy)
        allow(contract_association).to receive(:destroy)
      end

      it 'destroys all TPCR associations' do
        expect(tpcr_association1).to receive(:destroy)
        expect(tpcr_association2).to receive(:destroy)
        worker.perform(args)
      end

      it 'destroys all Contract associations' do
        expect(contract_association).to receive(:destroy)
        worker.perform(args)
      end

      it 'logs completion message' do
        expect(Rails.logger).to receive(:info).with(/Completed AssociationDestroyWorker/)
        worker.perform(args)
      end
    end

    context 'destroying archived resource' do
      let(:archived_association) { double('ArchivedAssociation', id: 1) }
      let(:mock_tpcr_class) { double('TpcrClass') }
      let(:archived_associations) { double('ArchivedRelation') }

      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => 'resource',
          'archived' => true,
          'archived_obj_id' => archived_obj_id
        }
      end

      before do
        allow(worker).to receive(:resolved_config).with(:tpcr).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_tpcr_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: 'resource').and_return(21)
        allow(worker).to receive(:association_exists?).with(:tpcr, :archived, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :archived, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :archived, anything).and_return(false)
        
        allow(mock_tpcr_class).to receive(:where).and_return(archived_associations)
        allow(archived_associations).to receive(:count).and_return(1)
        allow(archived_associations).to receive(:find_in_batches).and_yield([archived_association])
        allow(archived_association).to receive(:destroy)
      end

      it 'queries with archived_obj_id' do
        expect(mock_tpcr_class).to receive(:where).with(item_type: 21, item_id: archived_obj_id)
        worker.perform(args)
      end

      it 'destroys archived associations' do
        expect(archived_association).to receive(:destroy)
        worker.perform(args)
      end
    end
  end
end

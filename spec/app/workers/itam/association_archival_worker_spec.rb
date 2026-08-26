# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itam::AssociationArchivalWorker, type: :worker do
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
        'archived_obj_id' => archived_obj_id
      }
    end

    context 'with valid args' do
      before do
        allow(worker).to receive(:archive_all_associations)
      end

      it 'converts args to HashWithIndifferentAccess' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@item_id)).to eq(item_id)
        expect(worker.instance_variable_get(:@item_type)).to eq(item_type)
        expect(worker.instance_variable_get(:@archived_obj_id)).to eq(archived_obj_id)
      end

      it 'sets instance variables from args' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@item_id)).to eq(123)
        expect(worker.instance_variable_get(:@item_type)).to eq('device')
        expect(worker.instance_variable_get(:@archived_obj_id)).to eq(456)
      end

      it 'calls archive_all_associations' do
        expect(worker).to receive(:archive_all_associations)
        worker.perform(args)
      end

      it 'logs completion message' do
        expect(Rails.logger).to receive(:info).with(/Completed AssociationArchivalWorker/)
        worker.perform(args)
      end

      it 'includes account, item_type, and item_id in log message' do
        expect(Rails.logger).to receive(:info).with(/account #{account.id}.*item_type: device.*item_id: 123/)
        worker.perform(args)
      end
    end

    context 'with symbolized keys in args' do
      let(:args) do
        {
          item_id: item_id,
          item_type: item_type,
          archived_obj_id: archived_obj_id
        }
      end

      before do
        allow(worker).to receive(:archive_all_associations)
      end

      it 'handles symbolized keys correctly' do
        expect { worker.perform(args) }.not_to raise_error
        expect(worker.instance_variable_get(:@item_id)).to eq(item_id)
        expect(worker.instance_variable_get(:@archived_obj_id)).to eq(archived_obj_id)
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Test archival error' }
      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => item_type,
          'archived_obj_id' => archived_obj_id
        }
      end

      before do
        allow(worker).to receive(:archive_all_associations).and_raise(StandardError.new(error_message))
      end

      it 'logs the error with account and item details' do
        expect(Rails.logger).to receive(:error).with(/Error in AssociationArchivalWorker.*account #{account.id}.*item_type: device.*item_id: 123.*#{error_message}/)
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
        allow(worker).to receive(:archive_all_associations).and_raise(NoMethodError.new('undefined method'))
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'with current_user_id in args' do
      let(:current_user) { user }
      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => item_type,
          'archived_obj_id' => archived_obj_id,
          'current_user_id' => current_user.id
        }
      end

      before do
        allow(worker).to receive(:archive_all_associations)
      end

      it 'calls set_current_user with symbolized args' do
        expect(worker).to receive(:set_current_user).with(hash_including(current_user_id: current_user.id))
        worker.perform(args)
      end
    end
  end

  describe '#archive_all_associations (private)' do
    before do
      worker.instance_variable_set(:@account, account)
      worker.instance_variable_set(:@item_id, item_id)
      worker.instance_variable_set(:@item_type, item_type)
      worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
    end

    context 'when active associations exist' do
      before do
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(false)
        allow(worker).to receive(:archive_associations_for_type)
      end

      it 'iterates through all ASSOCIATION_CONFIGS keys' do
        expect(worker).to receive(:association_exists?).with(:tpcr, :active, anything)
        expect(worker).to receive(:association_exists?).with(:po, :active, anything)
        expect(worker).to receive(:association_exists?).with(:contract, :active, anything)
        worker.send(:archive_all_associations)
      end

      it 'checks associations with correct entity_name and model' do
        expect(worker).to receive(:association_exists?).with(:tpcr, :active, hash_including(entity_name: 'device'))
        worker.send(:archive_all_associations)
      end

      it 'calls archive_associations_for_type when associations exist' do
        expect(worker).to receive(:archive_associations_for_type).with(:tpcr)
        worker.send(:archive_all_associations)
      end

      it 'does not call archive_associations_for_type when no associations exist' do
        expect(worker).not_to receive(:archive_associations_for_type).with(:po)
        worker.send(:archive_all_associations)
      end
    end

    context 'when multiple association types exist' do
      before do
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(true)
        allow(worker).to receive(:archive_associations_for_type)
      end

      it 'archives all association types that exist' do
        expect(worker).to receive(:archive_associations_for_type).with(:tpcr)
        expect(worker).to receive(:archive_associations_for_type).with(:contract)
        expect(worker).not_to receive(:archive_associations_for_type).with(:po)
        worker.send(:archive_all_associations)
      end
    end

    context 'when no associations exist' do
      before do
        allow(worker).to receive(:association_exists?).and_return(false)
        allow(worker).to receive(:archive_associations_for_type)
      end

      it 'does not call archive_associations_for_type' do
        expect(worker).not_to receive(:archive_associations_for_type)
        worker.send(:archive_all_associations)
      end
    end
  end

  describe '#archive_associations_for_type (private)' do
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
      worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
      allow(worker).to receive(:resolved_config).with(:tpcr).and_return(mock_config)
      allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type).and_return(10)
      allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: item_type).and_return(20)
    end

    context 'when config is found' do
      before do
        allow(mock_model_class).to receive(:where).and_return(mock_associations)
        allow(mock_associations).to receive(:count).and_return(5)
        allow(mock_associations).to receive(:find_in_batches)
      end

      it 'fetches active and archived item_type_ids' do
        expect(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type)
        expect(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: item_type)
        worker.send(:archive_associations_for_type, :tpcr)
      end

      it 'queries model_class with correct parameters' do
        expect(mock_model_class).to receive(:where).with(item_type: 10, item_id: item_id)
        worker.send(:archive_associations_for_type, :tpcr)
      end

      it 'logs the count of associations to be archived' do
        expect(Rails.logger).to receive(:info).with(/Archiving 5 tpcr associations.*device:123.*archived_obj_id:456.*account #{account.id}/)
        worker.send(:archive_associations_for_type, :tpcr)
      end

      it 'processes associations in batches' do
        expect(mock_associations).to receive(:find_in_batches).with(batch_size: 100)
        worker.send(:archive_associations_for_type, :tpcr)
      end
    end

    context 'when archiving associations in batch' do
      let(:association1) { double('Association1', id: 1, attributes: { 'id' => 1, 'item_type' => 10, 'item_id' => 123, 'data' => 'test', 'created_at' => Time.now, 'updated_at' => Time.now }, class: double('AssociationClass')) }
      let(:association2) { double('Association2', id: 2, attributes: { 'id' => 2, 'item_type' => 10, 'item_id' => 123, 'data' => 'test2', 'created_at' => Time.now, 'updated_at' => Time.now }, class: double('AssociationClass')) }
      let(:batch) { [association1, association2] }

      before do
        allow(mock_model_class).to receive(:where).and_return(mock_associations)
        allow(mock_associations).to receive(:count).and_return(2)
        allow(mock_associations).to receive(:find_in_batches).and_yield(batch)
        allow(worker).to receive(:archive_single_association)
      end

      it 'calls archive_single_association for each association' do
        expect(worker).to receive(:archive_single_association).with(association1, :item_type, :item_id, 20)
        expect(worker).to receive(:archive_single_association).with(association2, :item_type, :item_id, 20)
        worker.send(:archive_associations_for_type, :tpcr)
      end
    end

    context 'when config is not found' do
      before do
        allow(worker).to receive(:resolved_config).with(:invalid).and_return(nil)
      end

      it 'returns early without processing' do
        expect(mock_model_class).not_to receive(:where)
        worker.send(:archive_associations_for_type, :invalid)
      end
    end

    context 'when active item_type_id is not found' do
      before do
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type).and_return(nil)
      end

      it 'returns early without processing' do
        expect(mock_model_class).not_to receive(:where)
        worker.send(:archive_associations_for_type, :tpcr)
      end
    end

    context 'when archived item_type_id is not found' do
      before do
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: item_type).and_return(10)
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: item_type).and_return(nil)
      end

      it 'returns early without processing' do
        expect(mock_model_class).not_to receive(:where)
        worker.send(:archive_associations_for_type, :tpcr)
      end
    end
  end

  describe '#archive_single_association (private)' do
    let(:mock_association_class) { double('AssociationClass', name: 'TpcrAssociation') }
    let(:association_attributes) do
      {
        'id' => 1,
        'item_type' => 10,
        'item_id' => 123,
        'data_field' => 'test_data',
        'created_at' => Time.parse('2024-01-01'),
        'updated_at' => Time.parse('2024-01-02')
      }
    end
    let(:association) do
      double('Association',
             id: 1,
             attributes: association_attributes,
             class: mock_association_class)
    end
    let(:type_column) { :item_type }
    let(:id_column) { :item_id }
    let(:archived_item_type_id) { 20 }

    before do
      worker.instance_variable_set(:@account, account)
      worker.instance_variable_set(:@archived_obj_id, archived_obj_id)
      allow(ActiveRecord::Base).to receive(:transaction).and_yield
      allow(association).to receive(:destroy)
      allow(mock_association_class).to receive(:create!)
    end

    context 'when archiving succeeds' do
      it 'excludes id, created_at, updated_at from attributes' do
        expected_attributes = {
          'item_type' => 20,
          'item_id' => 456,
          'data_field' => 'test_data'
        }
        expect(mock_association_class).to receive(:create!).with(expected_attributes)
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'updates type_column to archived type id' do
        expect(mock_association_class).to receive(:create!).with(hash_including('item_type' => 20))
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'updates id_column to archived_obj_id' do
        expect(mock_association_class).to receive(:create!).with(hash_including('item_id' => 456))
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'wraps operation in transaction' do
        expect(ActiveRecord::Base).to receive(:transaction).and_yield
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'destroys original association before creating archived one' do
        call_order = []
        allow(association).to receive(:destroy) { call_order << :destroy }
        allow(mock_association_class).to receive(:create!) { call_order << :create }
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
        expect(call_order).to eq([:destroy, :create])
      end

      it 'preserves other attributes' do
        expect(mock_association_class).to receive(:create!).with(hash_including('data_field' => 'test_data'))
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end
    end

    context 'when archiving fails' do
      let(:error_message) { 'Failed to create archived association' }

      before do
        allow(association).to receive(:destroy).and_raise(StandardError.new(error_message))
      end

      it 'logs the error with association details' do
        expect(Rails.logger).to receive(:error).with(/Failed to archive.*TpcrAssociation.*id:1.*account #{account.id}.*#{error_message}/)
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'notifies NewRelic of the error' do
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'does not raise the exception' do
        expect { worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id) }.not_to raise_error
      end
    end

    context 'when create fails' do
      before do
        allow(association).to receive(:destroy)
        allow(mock_association_class).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new)
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to archive/)
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end

      it 'notifies NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
      end
    end

    context 'with different column names' do
      let(:type_column) { :module_id }
      let(:id_column) { :module_item_id }

      it 'uses provided column names' do
        expect(mock_association_class).to receive(:create!).with(hash_including('module_id' => 20, 'module_item_id' => 456))
        worker.send(:archive_single_association, association, type_column, id_column, archived_item_type_id)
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
    context 'archiving device with TPCR associations' do
      let(:tpcr_association1) do
        double('TpcrAssociation1',
               id: 1,
               attributes: { 'id' => 1, 'item_type' => 10, 'item_id' => 123, 'created_at' => Time.now, 'updated_at' => Time.now },
               class: double('TpcrClass', name: 'Itam::Cmdb::Request'))
      end
      let(:tpcr_association2) do
        double('TpcrAssociation2',
               id: 2,
               attributes: { 'id' => 2, 'item_type' => 10, 'item_id' => 123, 'created_at' => Time.now, 'updated_at' => Time.now },
               class: double('TpcrClass', name: 'Itam::Cmdb::Request'))
      end
      let(:mock_tpcr_class) { double('TpcrClass') }
      let(:tpcr_associations) { double('TpcrRelation') }

      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => 'device',
          'archived_obj_id' => archived_obj_id
        }
      end

      before do
        allow(worker).to receive(:resolved_config).with(:tpcr).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_tpcr_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: 'device').and_return(10)
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: 'device').and_return(20)
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(false)
        
        allow(mock_tpcr_class).to receive(:where).and_return(tpcr_associations)
        allow(tpcr_associations).to receive(:count).and_return(2)
        allow(tpcr_associations).to receive(:find_in_batches).and_yield([tpcr_association1, tpcr_association2])
        
        allow(ActiveRecord::Base).to receive(:transaction).and_yield
        allow(tpcr_association1).to receive(:destroy)
        allow(tpcr_association2).to receive(:destroy)
        allow(tpcr_association1.class).to receive(:create!)
        allow(tpcr_association2.class).to receive(:create!)
      end

      it 'archives all TPCR associations' do
        expect(tpcr_association1).to receive(:destroy)
        expect(tpcr_association2).to receive(:destroy)
        expect(tpcr_association1.class).to receive(:create!).with(hash_including('item_type' => 20, 'item_id' => 456))
        expect(tpcr_association2.class).to receive(:create!).with(hash_including('item_type' => 20, 'item_id' => 456))
        worker.perform(args)
      end

      it 'logs completion message' do
        expect(Rails.logger).to receive(:info).with(/Completed AssociationArchivalWorker/)
        worker.perform(args)
      end

      it 'logs archival count' do
        expect(Rails.logger).to receive(:info).with(/Archiving 2 tpcr associations/)
        worker.perform(args)
      end
    end

    context 'archiving resource with multiple association types' do
      let(:tpcr_association) do
        double('TpcrAssociation',
               id: 1,
               attributes: { 'id' => 1, 'item_type' => 11, 'item_id' => 123, 'created_at' => Time.now, 'updated_at' => Time.now },
               class: double('TpcrClass', name: 'Itam::Cmdb::Request'))
      end
      let(:contract_association) do
        double('ContractAssociation',
               id: 2,
               attributes: { 'id' => 2, 'item_type' => 31, 'item_id' => 123, 'created_at' => Time.now, 'updated_at' => Time.now },
               class: double('ContractClass', name: 'Cmdb::ContractItem'))
      end
      let(:mock_tpcr_class) { double('TpcrClass') }
      let(:mock_contract_class) { double('ContractClass') }
      let(:tpcr_relations) { double('TpcrRelation') }
      let(:contract_relations) { double('ContractRelation') }

      let(:args) do
        {
          'item_id' => item_id,
          'item_type' => 'resource',
          'archived_obj_id' => archived_obj_id
        }
      end

      before do
        # TPCR setup
        allow(worker).to receive(:resolved_config).with(:tpcr).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_tpcr_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :active, entity_name: 'resource').and_return(11)
        allow(worker).to receive(:fetch_item_type_id).with(:tpcr, :archived, entity_name: 'resource').and_return(21)
        allow(worker).to receive(:association_exists?).with(:tpcr, :active, anything).and_return(true)
        
        # Contract setup
        allow(worker).to receive(:resolved_config).with(:contract).and_return(
          type_column: :item_type,
          id_column: :item_id,
          model_class: -> { mock_contract_class }
        )
        allow(worker).to receive(:fetch_item_type_id).with(:contract, :active, entity_name: 'resource').and_return(31)
        allow(worker).to receive(:fetch_item_type_id).with(:contract, :archived, entity_name: 'resource').and_return(41)
        allow(worker).to receive(:association_exists?).with(:contract, :active, anything).and_return(true)
        
        # PO (no associations)
        allow(worker).to receive(:association_exists?).with(:po, :active, anything).and_return(false)
        
        # Query mocks
        allow(mock_tpcr_class).to receive(:where).and_return(tpcr_relations)
        allow(tpcr_relations).to receive(:count).and_return(1)
        allow(tpcr_relations).to receive(:find_in_batches).and_yield([tpcr_association])
        
        allow(mock_contract_class).to receive(:where).and_return(contract_relations)
        allow(contract_relations).to receive(:count).and_return(1)
        allow(contract_relations).to receive(:find_in_batches).and_yield([contract_association])
        
        allow(ActiveRecord::Base).to receive(:transaction).and_yield
        allow(tpcr_association).to receive(:destroy)
        allow(contract_association).to receive(:destroy)
        allow(tpcr_association.class).to receive(:create!)
        allow(contract_association.class).to receive(:create!)
      end

      it 'archives TPCR associations' do
        expect(tpcr_association).to receive(:destroy)
        expect(tpcr_association.class).to receive(:create!).with(hash_including('item_type' => 21, 'item_id' => 456))
        worker.perform(args)
      end

      it 'archives Contract associations' do
        expect(contract_association).to receive(:destroy)
        expect(contract_association.class).to receive(:create!).with(hash_including('item_type' => 41, 'item_id' => 456))
        worker.perform(args)
      end
    end
  end
end

# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::Public::Concerns::AssociationUpdater, type: :model do

  before(:each) do
    ActiveRecord::Schema.define do
      create_table :dummy_models, force: true do |t|
        t.datetime :updated_at
      end
    end
  end

  after(:each) do
    ActiveRecord::Schema.define do
      drop_table :dummy_models, if_exists: true
    end
  end

  before do
    stub_const('DummyModel', Class.new(ApplicationRecord) do
      self.table_name = 'dummy_models'
      include Itil::Public::Concerns::AssociationUpdater
      attr_accessor :changes

      def save!(options = {})
      end

      def push_association_to_central(_) end
    end)
  end

  let(:dummy_instance) { DummyModel.new }

  describe '.handle_associations_updated_at' do
    it 'sets the class variables correctly' do
      DummyModel.handle_associations_updated_at(parent_entity: :parent, update_when: -> { true }, push_updated_at_to_central: true)
      expect(DummyModel.association_updated_parent_entity).to eq(:parent)
      expect(DummyModel.update_assoc_record_if).to be_a(Proc)
      expect(DummyModel.push_updated_at_to_central).to be true
    end
  end

  describe '#update_associated_record_updated_at' do
    before do
      allow(dummy_instance).to receive(:safe_send).and_return(dummy_instance)
      allow(dummy_instance).to receive(:update_model_timestamp)
      allow(dummy_instance).to receive(:store_changes_in_parent_entity)
      allow(dummy_instance).to receive(:save_parent_entity)
      allow(dummy_instance).to receive(:push_parent_entity_changes_to_central)
    end

    it 'calls the necessary methods to update the associated record' do
      allow(dummy_instance).to receive(:push_updated_at_to_central).and_return(true)
      dummy_instance.update_associated_record_updated_at
      expect(dummy_instance).to have_received(:update_model_timestamp)
      expect(dummy_instance).to have_received(:store_changes_in_parent_entity)
      expect(dummy_instance).to have_received(:save_parent_entity)
      expect(dummy_instance).to have_received(:push_parent_entity_changes_to_central)
    end

    it 'calls the necessary methods to update the associated record' do
      allow(dummy_instance).to receive(:push_updated_at_to_central).and_return(false)
      dummy_instance.update_associated_record_updated_at
      expect(dummy_instance).to have_received(:update_model_timestamp)
      expect(dummy_instance).to have_received(:store_changes_in_parent_entity)
      expect(dummy_instance).to have_received(:save_parent_entity)
      expect(dummy_instance).to_not have_received(:push_parent_entity_changes_to_central)
    end

    it 'handles exceptions and logs errors' do
      allow(dummy_instance).to receive(:safe_send).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:tagged).with('Error in AssociationUpdater').and_yield
      expect(Rails.logger).to receive(:error).with(/Error in AssociationUpdater account-> 1 Test error/)
      expect(NewRelic::Agent).to receive(:notice_error)
      dummy_instance.update_associated_record_updated_at
    end

    it 'does not update the associated record if the parent entity is nil' do
      allow(dummy_instance).to receive(:safe_send).and_return(nil)
      dummy_instance.update_associated_record_updated_at
      expect(dummy_instance).not_to have_received(:update_model_timestamp)
    end
  end

  describe 'private methods' do
    it 'updates the model timestamp' do
      dummy_instance.send(:update_model_timestamp, dummy_instance)
      expect(dummy_instance.updated_at).to be_within(1.second).of(Time.zone.now)
    end

    it 'stores changes in parent entity' do
      dummy_instance.changes = { name: %w[old new] }
      dummy_instance.send(:store_changes_in_parent_entity, dummy_instance)
      expect(dummy_instance.parent_entity_changes).to eq({ name: %w[old new] })
    end

    it 'saves the parent entity' do
      allow(dummy_instance).to receive(:update_columns) do |attrs|
        dummy_instance.assign_attributes(attrs)
      end
      dummy_instance.send(:save_parent_entity, dummy_instance)
      expect(dummy_instance).to have_received(:update_columns)
      expect(dummy_instance.updated_at).to be_within(1.second).of(Time.zone.now)
    end

    it 'evaluates the association update condition' do
      DummyModel.update_assoc_record_if = proc { true }
      expect(dummy_instance.send(:evaluate_assoc_update_at_condition)).to be true
    end

    it 'evaluates the association update condition without a proc' do
      DummyModel.update_assoc_record_if = false
      expect(dummy_instance.send(:evaluate_assoc_update_at_condition)).to be false
    end

    it 'gets the updated_at timestamp' do
      expect(dummy_instance.send(:get_updated_at)).to be_within(1.second).of(Time.zone.now)
    end
  end
end

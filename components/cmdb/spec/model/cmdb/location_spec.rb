# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Cmdb::Location do
  include ClientHelper
  include Cmdb::CmdbTestHelper

  describe '#lookup_choices_for' do
    it 'should return location lookup choices without workspace info' do
      allow_any_instance_of(LookupFields::ActsAs::Datasource::ClassMethods).to receive(:lookup_choices_for).and_return([{ id: 1, name: 'test_loc1' }])
      result = Cmdb::Location.lookup_choices_for('test', [], :locations)
      expect(result).to eq([{ id: 1, name: 'test_loc1' }])
    end

    it 'should return location lookup choices with workspace info' do
      allow_any_instance_of(LookupFields::ActsAs::Datasource::ClassMethods).to receive(:lookup_choices_for).and_return([{ id: 1, name: 'test_loc1' }])
      result = Cmdb::Location.lookup_choices_for('test', [], :locations, true)
      expect(result).to eq([{ id: 1, name: 'test_loc1', workspace: {} }])
    end
  end

  context 'check payload in central properties' do
    describe 'create location' do
      let(:location) { described_class.new(name: Faker::Lorem.name) }
      it 'includes workspace_filter in central_properties payload when creating location' do
        location.save!
        properties = location.collect_properties_v2
        expect(properties[:central_properties][:workspace_filter]).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      context 'when account is in msp mode', account_mode: :msp do
        let(:client) { create_client }
        let(:location) { described_class.new(name: Faker::Lorem.name, workspace_id: client.display_id) }
        it 'includes workspace_filter in central_properties payload when creating location' do
          location.save!
          properties = location.collect_properties_v2
          expect(properties[:central_properties][:workspace_filter]).to eq(location.workspace_id)
        end
      end
    end
  end

  describe '#create' do
    let(:location) { described_class.new(name: Faker::Lorem.name) }

    it 'can create location' do
      expect { location.save! }.not_to raise_error
      expect(location.persisted?).to be true
    end

    context 'when account is in msp mode', account_mode: :msp do
      let(:client) { create_client }
      let(:location) { described_class.new(name: Faker::Lorem.name, workspace_id: client.display_id) }

      it 'can create location' do
        expect { location.save! }.not_to raise_error
        expect(location.persisted?).to be true
      end
    end
  end

  describe '#update' do
    let(:location) { create_location }

    it 'can update location successfully' do
      expect { location.update!(name: 'Updated Name') }.not_to raise_error
      expect(location.reload.name).to eq('Updated Name')
    end

    context 'when account is in msp mode', account_mode: :msp do
      let(:client) { create_client }
      let(:location) { create_location(workspace_id: client.display_id) }

      it 'can update location' do
        expect { location.update!(name: 'Updated Name') }.not_to raise_error
        expect(location.reload.name).to eq('Updated Name')
      end
    end
  end

  describe '#destroy' do
    let(:location) { create_location }

    it 'can destroy location successfully' do
      expect { location.destroy! }.not_to raise_error
      expect(described_class.find_by(id: location.id)).to be_nil
    end

    it 'nullifies location_id on associated requested catalog items' do
      requested_items_scope = double('RequestedItemsScope')
      filtered_scope = double('FilteredScope')
      allow(Account.current).to receive(:requested_catalog_items).and_return(requested_items_scope)
      allow(requested_items_scope).to receive(:where).with(location_id: location.id).and_return(filtered_scope)
      expect(filtered_scope).to receive(:update_all_in_batches).with(
        { location_id: nil }, nil, { exec_method_name: { push_to_central_v2: nil } }
      )

      location.destroy!
    end

    context 'when account is in msp mode', account_mode: :msp do
      let(:client) { create_client }
      let(:location) { create_location(workspace_id: client.display_id) }

      it 'can destroy location' do
        expect { location.destroy! }.not_to raise_error
        expect(described_class.find_by(id: location.id)).to be_nil
      end
    end
  end

  describe 'search callbacks' do
    describe 'after_commit callbacks' do
      let(:location) { create_location }

      it 'does not call check_and_update_indices on update' do
        expect(location).not_to receive(:check_and_update_indices)
        location.update!(name: 'Updated Name')
      end

      context 'when account is in msp mode', account_mode: :msp do
        let(:client) { create_client }
        let(:location) { create_location(workspace_id: client.display_id) }

        it 'does not call update_es_index on create' do
          new_location = described_class.new(name: Faker::Lorem.name, workspace_id: client.display_id)
          expect(new_location).not_to receive(:update_es_index)
          new_location.save!
        end

        it 'does not call update_es_index on update' do
          expect(location).not_to receive(:update_es_index)
          location.update!(name: 'Updated Name')
        end

        it 'does not call remove_es_document on destroy' do
          expect(location).not_to receive(:remove_es_document)
          location.destroy!
        end
      end
    end
  end
end

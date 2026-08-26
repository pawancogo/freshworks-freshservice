# frozen_string_literal: true
require 'spec_helper'

describe Va::Reader::ItamReaderEntityService, type: :unit do
  include ItamSpecHelper
  include GroupsTestHelper
  include DepartmentsTestHelper

  let(:test_user_id) { User.first.id }
  let(:test_department) { create_itil_department }
  let(:test_group) { create_group(@account, workspace_id: Workspace.primary_workspace.display_id) }

  context 'when no data is return matching the filter' do
    it 'should return nil if there is no data returned matching the condition' do
      stub_reader_response('Itam::Services::Cmdb::AssetsReader', { 'assets' => [] })
      actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: { 'id' => 999 }, sort_by: 'created_at', sort_order: 'asc')
      expect(actual_result).to be_nil
    end
  end

  context 'when itam service is down' do
    it 'should return nil service is down' do
      stub_reader_response('Itam::Services::Cmdb::AssetsReader', {})
      actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: { 'id' => 999 }, sort_by: 'created_at', sort_order: 'asc')
      expect(actual_result).to be_nil
    end
  end

  context 'when data is returned matching the filters' do

    context 'values for additional placeholder attributes' do
      it 'should return inventory assets data with values for additional placeholder attributes' do
        stub_reader_response('Itam::Services::Cmdb::AssetsReader', stubbed_inventory_assets_reader_response({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
        actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: {'id' => 1, 'name' => 'test asset 1', 'asset_type_id' => 4}, sort_by: 'created_at', sort_order: 'asc')
        expected_result = expected_assets_reader_result({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id})
        expect(actual_result).to be_eql(expected_result)
      end
    end

    context 'empty values for additional placeholder attributes' do
      it 'should return inventory assets data with nil values for additional placeholder attributes' do

          stub_reader_response('Itam::Services::Cmdb::AssetsReader', stubbed_inventory_assets_reader_response)
          actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: {'id' => 1, 'name' => 'test asset 1', 'asset_type_id' => 4}, sort_by: 'created_at', sort_order: 'asc')
          expected_result = expected_assets_reader_result
          expect(actual_result).to be_eql(expected_result)
        end

      it 'should return inventory devices data with nil values for additional placeholder attributes' do
       stub_reader_response('Itam::Services::Cmdb::DevicesReader', stubbed_inventory_devices_reader_response)
       actual_result = described_class.call(entity_type: 'inventory_devices', filter_hash: { 'id' => 1, 'name' => 'test device 1' }, sort_by: 'created_at', sort_order: 'asc')
       expected_result = expected_devices_reader_result
       expect(actual_result).to be_eql(expected_result)
     end

      it 'should return inventory resources data with nil values for additional placeholder attributes' do

       stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response)
       actual_result = described_class.call(entity_type: 'inventory_resources', filter_hash: { 'id' => 1, 'name' => 'test resource 1' }, sort_by: 'created_at', sort_order: 'asc')
       expected_result = expected_resources_reader_result
       expect(actual_result).to be_eql(expected_result)
     end

      it 'should transform impact filter value from enum to actual value' do
        stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response)
        actual_result = described_class.call(entity_type: 'inventory_resources', filter_hash: { 'id' => 1, 'name' => 'test resource 1', 'impact' => 1 }, sort_by: 'created_at', sort_order: 'asc')
        expected_result = expected_resources_reader_result(impact: 'low')
        expect(actual_result).to be_eql(expected_result)
      end

      it 'should not transform impact filter value if actual value is string type' do
        stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response)
        actual_result = described_class.call(entity_type: 'inventory_resources', filter_hash: { 'id' => 1, 'name' => 'test resource 1', 'impact' => 'low' }, sort_by: 'created_at', sort_order: 'asc')
        expected_result = expected_resources_reader_result(impact: 'low')
        expect(actual_result).to be_eql(expected_result)
      end
    end

  end

  context 'when exception is raised' do

    it 'should log an error message when any exception is raised' do
      allow_any_instance_of(Itam::Services::Cmdb::AssetsReader).to receive(:filter).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Unable to fetch workflow reader data from inventory for the account/)
      result = described_class.call(entity_type: 'inventory_assets', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'asc')
      expect(result).to be_nil
    end
  end
end

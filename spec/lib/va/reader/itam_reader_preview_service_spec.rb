# frozen_string_literal: true
require 'spec_helper'

describe Va::Reader::ItamReaderPreviewService, type: :unit do
  include ItamSpecHelper
  include GroupsTestHelper
  include DepartmentsTestHelper

  let(:test_user_id) { User.first.id }
  let(:test_department) { create_itil_department }
  let(:test_group) { create_group(@account, workspace_id: Workspace.primary_workspace.display_id) }

  before(:each) do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
  end

  context 'when exception is occurred' do

    it 'should log error and return empty hash when exception occurs' do
      allow(Va::Reader::ItamFieldsUtil).to receive(:nodes_data).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Unable to preview result from inventory for the account/)
      actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'ASC')
      expect(actual_result).to be_eql({})
    end

  end

  context 'when itam service is down' do
    it 'should return all values as nil when service is down' do
      stub_reader_response('Itam::Services::Cmdb::DevicesReader', {})
      stub_fields_response('device', stubbed_device_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_devices', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'ASC')
      expect(actual_result).to be_eql({})
    end
  end

  context 'when data is returned matching the filters' do

    it 'should preview reader result for inventory asset data' do
      stub_reader_response('Itam::Services::Cmdb::AssetsReader', stubbed_inventory_assets_reader_response({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
      stub_fields_response('asset', stubbed_asset_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_assets', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'ASC')
      expect(actual_result).to be_eql(expected_asset_preview_reader_result({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
    end

    it 'should preview reader result for inventory device data' do
      stub_reader_response('Itam::Services::Cmdb::DevicesReader', stubbed_inventory_devices_reader_response({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
      stub_fields_response('device', stubbed_device_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_devices', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'DESC')
      expect(actual_result).to be_eql(expected_device_preview_reader_result({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
    end

    it 'should preview reader result for inventory resource data' do
      stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
      stub_fields_response('resource', stubbed_resource_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_resources', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'DESC')
      expect(actual_result).to be_eql(expected_resource_preview_reader_result({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
    end

    it 'should consider default sort column and sort type when invalid values are passed' do
      stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
      stub_fields_response('resource', stubbed_resource_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_resources', filter_hash: { 'id' => 1 }, sort_by: 'name', sort_order: 'DUMMY')
      expect(actual_result).to be_eql(expected_resource_preview_reader_result({user_id: test_user_id, agent_id: test_user_id, group_id: test_group.id, department_id: test_department.id}))
    end

  end

  context 'when no data is returned matching the filters' do

    it 'should preview reader result when no data is returned' do
      stub_reader_response('Itam::Services::Cmdb::DevicesReader', { 'devices' => [] })
      stub_fields_response('device', stubbed_device_fields_from_itam)
      actual_result = described_class.call(entity_type: 'inventory_devices', filter_hash: { 'id' => 1 }, sort_by: 'created_at', sort_order: 'asc')
      expect(actual_result).to be_eql({})
    end

  end
end

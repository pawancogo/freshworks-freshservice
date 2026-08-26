# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe ::InstanceManagement::InstanceServiceApiConcern, instance_management: true, type: :model do

  before_all do
    @instance_service = InstanceService.find_or_create_by(name: 'test_instance_service', host_url: 'test_instance_service.com/instance_management/sdk')
    @instance_service.verified = true
    @instance_service.save
  end

  after(:all) do
    @instance_service.destroy
  end

  describe 'InstanceService api concern' do
    it 'should initiate module onboarding' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :module_onboarding)
      @instance_service.initiate_module_onboarding({})
    end
    it 'should export' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :export)
      @instance_service.export({})
    end
    it 'should import' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :import)
      @instance_service.import({})
    end
    it 'should resolve api names' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :fetch_entity)
      @instance_service.resolve_api_names({})
    end
    it 'should resolve field to value and return value' do
      allow(@instance_service).to receive(:make_api_request).and_return({ code: 200, body: [{ 'field_name' => 'value' }] })
      result = @instance_service.resolve_field_to_value('namespace', {source_by: 'source_by', source_value: 'source_value', field_name: 'field_name'})
      expect(result).to eq('value')
    end

    it 'should resolve field to value and return nil' do
      allow(@instance_service).to receive(:make_api_request).and_return({ code: 400, body: 'resolve failed' })
      result = @instance_service.resolve_field_to_value('namespace', {source_by: 'source_by', source_value: 'source_value', field_name: 'field_name'})
      expect(result).to eq(nil)
    end

    it 'should fetch instance_config_data' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :instance_config)
      @instance_service.fetch_instance_config_data({})
    end

    it 'should do init_clone' do
      allow(@instance_service).to receive(:make_api_request).and_return({})
      expect(@instance_service).to receive(:make_api_request).with({}, :init_clone_configuration_meta)
      @instance_service.init_clone_configuration_meta({})
    end
  end

  private

  def resolve_api_params
    {
      records: [
        {
          model_namespace: 'namespace',
          find_by: 'source_by',
          values: ['source_value']
        }
      ]
    }
  end
end

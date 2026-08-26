# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Ams::TicketService::Helper::DescriptionHelper do
  let(:service_class) { Class.new { extend Ams::TicketService::Helper::DescriptionHelper } }

  describe '#construct_description' do
    it 'constructs description with all fields' do
      description = {
        'description' => 'Some description',
        'created_time' => '2024-02-20T12:34:56Z',
        'integration_name' => 'Integration',
        'node' => 'Node123',
        'metric_name' => 'CPU Usage',
        'metric_value' => '80%',
        'resource' => 'Server123',
        'tags' => %w[tag1 tag2],
        'additional_info' => { 'key1' => 'value1', 'key2' => 'value2' }
      }

      allow(service_class).to receive(:formated_date).and_return('formatted_date')

      result = service_class.send(:construct_description, description)

      expect(result).to include('Some description')
      expect(result).to include('formatted_date')
      expect(result).to include('Integration')
      expect(result).to include('Node123')
      expect(result).to include('CPU Usage')
      expect(result).to include('80%')
      expect(result).to include('Server123')
      expect(result).to include('tag1, tag2')
      expect(result).to include('key1')
      expect(result).to include('value1')
      expect(result).to include('key2')
      expect(result).to include('value2')
    end

    it 'constructs description with minimal fields' do
      description = {
        'description' => 'Some minimal description',
        'created_time' => '2024-02-20T12:34:56Z',
        'integration_name' => 'Integration'
      }

      allow(service_class).to receive(:formated_date).and_return('formatted_date')

      result = service_class.send(:construct_description, description)

      expect(result).to include('Some minimal description')
      expect(result).to include('formatted_date')
      expect(result).to include('Integration')
    end
  end

  describe '#generate_additional_info' do
    it 'generates additional info HTML' do
      additional_info = { 'key1' => 'value1', 'key2' => 'value2' }

      result = service_class.send(:generate_additional_info, additional_info)

      expect(result).to include('key1')
      expect(result).to include('value1')
      expect(result).to include('key2')
      expect(result).to include('value2')
    end

    it 'returns an empty string for blank additional info' do
      additional_info = {}

      result = service_class.send(:generate_additional_info, additional_info)

      expect(result).to eq('')
    end
  end
end

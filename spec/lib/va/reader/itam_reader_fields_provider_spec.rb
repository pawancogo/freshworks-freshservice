# frozen_string_literal: true
require 'spec_helper'

describe Va::Reader::ItamReaderFieldsProvider, type: :unit do
  include ItamSpecHelper

  context 'when fields are fetched are properly' do

    it 'should return inventory asset fields' do
      stub_fields_response('asset', stubbed_asset_fields_from_itam)
      actual_result = described_class.call('asset')
      assert_reader_fields(expected_asset_reader_fields, actual_result)
    end

    it 'should return inventory device fields' do
      stub_fields_response('device', stubbed_device_fields_from_itam)
      actual_result = described_class.call('device')
      assert_reader_fields(expected_device_reader_fields, actual_result)
    end

    it 'should return inventory resource fields' do
      stub_fields_response('resource', stubbed_resource_fields_from_itam)
      actual_result = described_class.call('resource')
      assert_reader_fields(expected_resource_reader_fields, actual_result)
    end

  end

  context 'when itam service is down' do

    it 'should return empty array when fields cannot be fetched from itam' do
      stub_fields_response('asset', {})
      actual_result = described_class.call('asset')
      expect(actual_result).to be_eql([])
    end

  end

  context 'when exception is raised' do

    it 'should log an error and return empty array when exception is raised' do
      allow_any_instance_of(Va::Reader::ItamReaderFieldsProvider).to receive(:fields_from_itam).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error while fetching reader fields from itam for account_id/)
      actual_result = described_class.call('asset')
      expect(actual_result).to be_eql([])
    end

  end

end

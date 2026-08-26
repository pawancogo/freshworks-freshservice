# frozen_string_literal: true
require 'spec_helper'

RSpec.describe CreAccountConstants, type: :helper do
  let(:s3_key) { CreAccountConstants::S3_KEY }
  let(:s3_bucket) { CreAccountConstants::S3_BUCKET }
  let(:s3_content) { { 'account_ids' => %w[123 456 789] }.to_json }
  let(:region) { 'us-east-1' }

  before(:each) do
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
    allow(CloudAdapter::Storage).to receive(:write).and_return(true)
    allow(PodConfig).to receive(:[]).with('GLOBAL_REGION').and_return(region)
    CreAccountConstants.instance_variable_set(:@account_ids, nil)
  end

  describe '.account_ids' do
    it 'loads account_ids from S3 and converts them to integers' do
      allow(CloudAdapter::Storage).to receive(:read).with(
        s3_key,
        s3_bucket,
        { region: region }
      ).and_return(s3_content)

      account_ids = CreAccountConstants.account_ids
      expect(account_ids).to eq([123, 456, 789])
      expect(account_ids.all? { |id| id.is_a?(Integer) }).to be true
    end

    it 'raises exception when S3 read fails' do
      allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError.new('S3 error'))
      expect { CreAccountConstants.account_ids }.to raise_error(StandardError, 'S3 error')
    end

    it 'raises exception when JSON parsing fails' do
      invalid_json = 'invalid json content'
      allow(CloudAdapter::Storage).to receive(:read).and_return(invalid_json)
      expect { CreAccountConstants.account_ids }.to raise_error(JSON::ParserError)
    end

    it 'raises NoMethodError when account_ids key is missing' do
      json_without_account_ids = { 'other_key' => 'value' }.to_json
      allow(CloudAdapter::Storage).to receive(:read).and_return(json_without_account_ids)
      expect { CreAccountConstants.account_ids }.to raise_error(NoMethodError)
    end

    it 'returns an empty array when account_ids is empty' do
      empty_json = { 'account_ids' => [] }.to_json
      allow(CloudAdapter::Storage).to receive(:read).and_return(empty_json)
      expect(CreAccountConstants.account_ids).to eq([])
    end

    it 'uses S3_KEY constant when reading from S3' do
      expect(CloudAdapter::Storage).to receive(:read).with(
        CreAccountConstants::S3_KEY,
        s3_bucket,
        { region: region }
      ).and_return(s3_content)
      CreAccountConstants.account_ids
    end
  end
end

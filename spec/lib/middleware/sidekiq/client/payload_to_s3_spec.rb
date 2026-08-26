# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Client::PayloadToS3 do

  it 'Should not upload to S3 when payloadsize is lesser than 10kb' do
    payload = {"args" => [{'key' => SecureRandom.hex(10)}] }
    described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true }
    expect(payload['payload_id']).to be_nil
  end

  it 'Should upload to S3 when payloadsize is greater than 10kb' do
    payload = {'args' => [{'key' => SecureRandom.hex(described_class::PAYLOAD_SIZE_THRESHOLD + 1)}] }
    payload['sz'] = payload['args'].first.to_s.bytesize
    hex = Digest::SHA256.hexdigest(payload.to_s)
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
    described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true }
    expect(payload['args']).to eq([{}])
    expect(payload['payload_id']).to eq(hex)
  end

  it 'Payload should be with sidekiq when push to S3 failed' do
    payload = {'args' => [{'key' => SecureRandom.hex(described_class::PAYLOAD_SIZE_THRESHOLD + 1)}] }
    payload['sz'] = payload['args'].first.to_s.bytesize
    allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
    described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true }
    expect(payload['payload_id']).to be_nil
    expect(payload['args']).not_to be([])
  end

  it 'Should not push payload again to S3 if payload_id is already there' do
    args = {'key' => SecureRandom.hex(described_class::PAYLOAD_SIZE_THRESHOLD + 1)}
    payload = {'args' => [], 'payload_id' => Digest::SHA256.hexdigest(args.to_s) }
    allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
    expect { described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true } }.to_not raise_error(StandardError)
  end
end

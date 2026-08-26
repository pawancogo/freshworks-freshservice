# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Server::PayloadFromS3 do

  it 'Should fetch from S3 if payload_id is present' do
    args = {"key": SecureRandom.hex(10)}
    payload = {'args' => [], 'payload_id' => Digest::SHA256.hexdigest(args.to_s)}
    allow(CloudAdapter::Storage).to receive(:read).and_return(args.to_json)
    described_class.new.call(BaseWorker, payload, 'default') { true }
    expect(payload['args'].first).to eq(JSON.parse(args.to_json))
  end

  it 'Should not from S3 if payload_id is not present' do
    dummy_args = {"key": SecureRandom.hex(10)}
    payload = {'args' => [{"key": SecureRandom.hex(10)}]}
    allow(CloudAdapter::Storage).to receive(:read).and_return(dummy_args.to_json)
    described_class.new.call(BaseWorker, payload, 'default') { true }
    expect(payload['args'].first).to_not eq(JSON.parse(dummy_args.to_json))
  end

  it 'Should Raise error if read from S3 failed' do
    args = {"key": SecureRandom.hex(10)}
    payload = {'args' => [args], 'payload_id' => Digest::SHA256.hexdigest(args.to_s)}
    allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
    expect { described_class.new.call(BaseWorker, payload, 'default') { true } }.to raise_error((described_class::ReadFromS3Error))
  end
end

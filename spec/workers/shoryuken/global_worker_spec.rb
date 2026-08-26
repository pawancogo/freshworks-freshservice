# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Shoryuken::GlobalWorker do
  let(:payload) { {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser' } }

  it 'Should perform job directly when payload_id is not present' do
    allow_any_instance_of(UnblockUser).to receive(:perform).and_return(true)
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0 }
    expect(UnblockUser).to receive(:new).and_return(instance_double('UnblockUser', perform: true))
    described_class.new.perform(msg, msg.to_json)
  end

  it 'Should raise if sidekiq retry > 0' do
    allow_any_instance_of(UnblockUser).to receive(:perform).and_raise(StandardError)
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 1 }
    expect { described_class.new.perform(msg, msg.to_json) }.to raise_error(StandardError)
  end

  it 'Should push to DLQ incase of no retry' do
    allow($sidekiq_backup_dlq).to receive(:send_message).and_return(true)
    allow_any_instance_of(UnblockUser).to receive(:perform).and_raise(StandardError)
    expect { described_class.new.perform(payload, payload.to_json) }.to raise_error(::Shoryuken::GlobalWorker::ErrorWithNoRetry)
    expect($sidekiq_backup_dlq).to have_received(:send_message)
  end

  it 'Should not push to DLQ incase of no retry and exception in remove list' do
    allow($sidekiq_backup_dlq).to receive(:send_message).and_return(true)
    allow_any_instance_of(UnblockUser).to receive(:perform).and_raise(ActiveRecord::RecordNotFound)
    expect($sidekiq_backup_dlq).not_to have_received(:send_message)
    expect { described_class.new.perform(payload, payload.to_json) }.to raise_error(::Shoryuken::GlobalWorker::ErrorWithNoRetry)
  end

  it 'Should read payload from S3 if payload_id is present' do
    args = {'key' => SecureRandom.hex(10)}
    msg = {'args' => [], 'payload_id' => Digest::SHA256.hexdigest(args.to_s), 'class' => 'UnblockUser'}
    allow(CloudAdapter::Storage).to receive(:read).and_return(args.to_json)
    allow_any_instance_of(UnblockUser).to receive(:perform).and_return(true)
    expect(UnblockUser).to receive(:new).and_return(instance_double('UnblockUser', perform: true))
    described_class.new.perform(msg, msg.to_json)
  end

  it 'Should Raise error if read from S3 failed' do
    args = {'key' => SecureRandom.hex(10)}
    msg = {'args' => [], 'payload_id' => Digest::SHA256.hexdigest(args.to_s), 'class' => 'UnblockUser'}
    allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
    allow_any_instance_of(UnblockUser).to receive(:perform).and_return(true)
    expect(UnblockUser).not_to receive(:new)
    expect { described_class.new.perform(msg, msg.to_json) }.to raise_error((described_class::ReadFromS3Error))
  end
end

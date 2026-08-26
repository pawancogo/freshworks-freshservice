# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Client::PayloadSize do

  it 'Should calculate payload size' do
    payload = {"args" => [{'key' => SecureRandom.hex(10)}] }
    described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true }
    expect(payload['sz']).to eq payload['args'].first.to_s.bytesize
  end
end

# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Webhook::Util do
  it 'test_credential_keys_basic_auth' do
    @test_object = Object.new.extend(Va::Webhook::Util)
    act_hash = { need_authentication: true, credential_id: '-1', username: Faker::Internet.email, password: SecureRandom.hex(6) }
    allow(@test_object).to receive(:act_hash).and_return(act_hash)
    allow(@test_object).to receive(:decrypt).and_return(act_hash[:password])
    response = @test_object.safe_send(:generate_auth_header)
    expect(response.dig(:auth_header)).to eq("Basic #{Base64.encode64("#{act_hash[:username]}:#{act_hash[:password]}").delete("\r\n")}")
  end
end

# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::JwtHelper do

  let(:issuer) { 'dummy_issuer' }
  let(:secret) { 'dummy_secret' }

  it 'returns the encoded JWT token when issuer is not given' do
    result = described_class.generate_jwt(secret: secret)
    decoded_values = JWT.decode(result, secret)
    expect(result.split('.').size).to eq(3)
    expect(decoded_values[0]['iss']).to eq(AppConfig['app_name'].downcase)
  end

  it 'returns the encoded JWT token' do
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)
    expect(result.split('.').size).to eq(3)
    expect(decoded_values[0]['iss']).to eq(issuer)
  end
end

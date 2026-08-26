# frozen_string_literal: true
require 'spec_helper'

describe Email::Antispam::EmailServiceEmailVerifier do

  it 'should return error message when source ip is not provided' do
    params = { 'account_details' => { 'email' => 'Sample Test <sample.test@gmail.com>' } }
    result_from_service = Email::Antispam::EmailServiceEmailVerifier.scan(params, @account.id, @account.name, @account.domain)
    expect(result_from_service['error_message']).to eql('EmailServ - Source IP is not been provided')
  end

  it 'should return error message when email is not provided' do
    params = { 'account_details' => { 'source_ip' => '127.0.0.1' } }
    result_from_service = Email::Antispam::EmailServiceEmailVerifier.scan(params, @account.id, @account.name, @account.domain)
    expect(result_from_service['error_message']).to eql('EmailServ - Email is not been provided')
  end

  it 'should return empty response when not passing account details param' do
    result_from_service = Email::Antispam::EmailServiceEmailVerifier.scan({}, @account.id, @account.name, @account.domain)
    expect(result_from_service).to eql({})
  end

  it 'should return empty response when service raise the timeout exception' do
    params = { 'account_details' => { 'source_ip' => '127.0.0.1', 'email' => 'sample.test+@gmail.com' } }
    allow(Timeout).to receive(:timeout).and_raise(Timeout::Error)
    result_from_service = Email::Antispam::EmailServiceEmailVerifier.scan(params, @account.id, @account.name, @account.domain)
    expect(result_from_service).to eql({})
  end

  it 'should hit the email service to validate account and get the spam score' do
    params = { 'account_details' => { 'source_ip' => '127.0.0.1', 'email' => 'sample.test+@gmail.com' } }
    response = {
      'Status' => 'Success',
      'RequestId' => '0c98c5db-02af-4366-aeb0-79598b2b9db8',
      'Results' => {
        'RISK LEVEL' => 'SPAM',
        'RISK SCORE' => 5,
        'REASON' => ['ip: Private or no geo IP,Connection Type Unknown', 'email: Undeliverable,High Risk,Free,email domain = domain,Role Based Email', 'activity: 1 Repeat,IP links to 2 Emails', 'community: Fraud IP']
      }
    }
    # mocking the HTTParty::Response directly with only code and body
    allow(HTTParty).to receive(:send).and_return(Struct.new(:code, :body).new(200, response.to_json))
    result_from_service = Email::Antispam::EmailServiceEmailVerifier.scan(params, @account.id, @account.name, @account.domain)
    expect(result_from_service).to eql(response['Results'])
  end
end

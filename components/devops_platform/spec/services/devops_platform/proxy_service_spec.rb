# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::ProxyService do

  context 'perform' do
    before do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
      Account.current.users.first.make_current
    end

    it 'should add current X-FW-ORIGINAL-DOMAIN in the header' do
      proxy = described_class.new({}, '', :POST)
      headers = proxy.send(:headers)
      expect(headers['X-FW-ORIGINAL-DOMAIN']).to eql(Account.current.full_domain)
    end

    it 'generates jwt' do
      proxy = described_class.new({}, '', :POST)
      headers = proxy.send(:headers)
      encoded_jwt = JWT.encode(payload, AuthHelper.devops_secret)
      expect(headers).to have_key('Authorization')
      expect(headers['Authorization'].split(' ').last).to eq(encoded_jwt)
    end

    it 'should perform and raise error if error occurs in devops service' do
      expect(Rails.logger).to receive(:error)
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(StandardError)
      expect { described_class.new({}, '', :POST).perform }.to raise_error(StandardError)
    end

    context 'if user id is not found' do
      it 'should generate jwt' do
        User.reset_current_user
        proxy = described_class.new({}, '', :POST)
        headers = proxy.send(:headers)
        encoded_jwt = JWT.encode(payload, AuthHelper.devops_secret)
        expect(headers).to have_key('Authorization')
        expect(headers['Authorization'].split(' ').last).to eq(encoded_jwt)
        Account.current.users.first.make_current
      end
    end

    describe 'User is assumed' do
      context 'if original user is not present' do
        it 'should generate jwt without the original user' do
          proxy = described_class.new({}, '', :POST)
          headers = proxy.send(:headers)
          encoded_jwt = JWT.encode(payload, AuthHelper.devops_secret)
          expect(headers).to have_key('Authorization')
          expect(headers['Authorization'].split(' ').last).to eq(encoded_jwt)
        end
      end

      context 'if original user is present' do
        it 'should generate jwt with the original user' do
          Current.original_user = Account.current.users.last.id
          assumed_user_payload = payload.merge({ original_user_id: Current.original_user})
          proxy = described_class.new({}, '', :POST)
          headers = proxy.send(:headers)
          encoded_jwt = JWT.encode(assumed_user_payload, AuthHelper.devops_secret)
          expect(headers).to have_key('Authorization')
          expect(headers['Authorization'].split(' ').last).to eq(encoded_jwt)
          Current.original_user = nil
        end
      end
    end
  end

  private

  def payload
    {
      iss: AppConfig['app_name'].downcase,
      iat: Time.now.to_i,
      exp: (Time.now.to_i + AuthHelper.token_expiry_time),
      account_domain: Account.current.full_domain,
      account_id: Account.current.id,
      user_id: User.current&.id
    }
  end
end

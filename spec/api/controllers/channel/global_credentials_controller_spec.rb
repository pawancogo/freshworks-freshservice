# frozen_string_literal: true
require 'spec_helper'
module Channel
  RSpec.describe GlobalCredentialsController, type: :controller, v2_controller: true do

    before do
      setup
    end

    before_all do
      Account.current.itil_credentials.destroy_all
    end

    it 'show valid' do
      request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'devops_platform', exp: (Time.now.utc + 1.year).to_i }, ::AuthHelper.get_service_secret('devops_platform'))}"
      token = SecureRandom.hex(16)
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Permanent Access Token'], credential_data: { 'credentials' => { 'Permanent_Access_Token' => token } }}
      credential = create_test_credentials(options)
      get :show , format: 'json', params: controller_params(id: credential.id, version: 'channel')[:params]
      expect(JSON.parse(response.body)['credential']['id']).to eq(credential.id)
      expect(JSON.parse(response.body)['credential']['credential_data']['Permanent_Access_Token']).to eq(token)
      assert_response(200)
    end

    it 'show return access denied when jwt token is invalid' do
      request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'devops_platform', exp: (Time.now.utc + 1.year).to_i }, Faker::Lorem.word)}"
      get :show , format: 'json', params: controller_params(id: Random.rand(999), version: 'channel')[:params]
      assert_response(401)
    end

    private

    def create_test_credentials(options)
      test_creds = Account.current.itil_credentials.new.tap do |credential|
        credential.name = options[:name]
        credential.credential_type = options[:credential_type]
        credential.credential_data = options[:credential_data].deep_stringify_keys!
        credential.last_updated_by = Account.current.users.first.id
        credential.active = 1
        credential.save
      end
      test_creds
    end
  end
end

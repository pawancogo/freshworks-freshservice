# frozen_string_literal: true

RSpec.describe 'API Software Application Fields', type: :request do
  before_all do
    make_account_current # Set the current account context
  end
  let(:user) { create(:user_agent_with_config_privilege) }
  let(:headers) { {} }

  before do
    headers['Authorization'] = generate_authorization_header(user)
    headers['Content-Type'] = 'application/json'
    headers['Accept'] = 'application/json'

    make_account_current do
      enable_feature(:cmdb)
    end
  end

  after do
    make_account_current do
      disable_feature(:cmdb)
    end
    # No need for WebMock.reset! since we're using Sinatra
  end

  describe 'PUT /api/v2/application_fields' do
    it 'creates custom fields successfully', testID: 'FR-XXXX' do
      payload = {
        version: '_',
        format: :json,
        application_field: '[{"default":false,"position":1,"deleted":false,"required":false,"label":"SomeRandomName","placeholder":"Enter value for your custom field for unit test","type":1010,"choices":[],"fields":[],"field_options":{},"dom_type":"decimal","custom":true}]'
      }

      put '/api/v2/application_fields', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      # Verify response contains the updated field data
      json = JSON.parse(response.body)
      expect(json).to be_present

      # Verify the custom field was created with correct attributes
      expect(json).to include('application_fields')

      # Find the custom field we created
      updated_field = json['application_fields'].find do |field|
        field['label'] == 'SomeRandomName'
      end

      # Assert the custom field properties
      expect(updated_field).to be_present
      expect(updated_field['position']).to eq(1)
      expect(updated_field['default']).to eq(false)
      expect(updated_field['dom_type']).to eq('decimal')
      expect(updated_field['custom']).to eq(true)
      expect(updated_field['label']).to eq('SomeRandomName')
      expect(updated_field['placeholder']).to eq('Enter value for your custom field for unit test')
      expect(updated_field['type']).to eq(1010)
    end
  end
end

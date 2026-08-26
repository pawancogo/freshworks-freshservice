# frozen_string_literal: true
require_relative('../../../../spec_helper')
module Asset
  RSpec.describe Asset::Channel::Device42::AssetTypeFieldsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(Asset::AssetsTestHelper)
    include(WorkspaceTestHelper)
    include Asset::AssetTypeFieldsTestHelper
    include TestCaseMethods

    before_all do
      secret = Psych.load_file(
        Rails.root.join('config/service_configs.yml')
      )[Rails.env]['service_configs']['device_42']
      body = {
        "iss": 'device_42',
        "iat": (Time.now.utc.to_f * 1000).to_i,
        "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
        "aud": 'Freshservice'
      }
      @token = JWT.encode(body, secret)
    end

    before(:each) do
      setup
      request.headers['Authorization'] = "Token #{@token}"
    end

    it('show asset type fields for hardware type along with device_42 id') do
      test_ci_type = create_ci_type(parent_ci_type: 3, ancestry: '3')
      get :fields, params: request_params.merge({ id: test_ci_type.id })
      exp_response = asset_and_default_type_fields_pattern(test_ci_type)
      exp_response['asset_type_fields'].first['fields'] << Cmdb::CmdbConstants::DEVICE42_ID_FIELD
      match_json(exp_response)
      test_ci_type.destroy
    end
  end
end

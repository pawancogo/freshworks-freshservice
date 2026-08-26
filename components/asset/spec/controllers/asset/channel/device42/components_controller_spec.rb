# frozen_string_literal: true
require_relative('../../../../spec_helper')
require_relative '../../shared_examples_components_controller_spec.rb'

module Asset
  RSpec.describe Asset::Channel::Device42::ComponentsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(Asset::AssetsTestHelper)

    def wrap_cname(params = {})
      { asset: params }
    end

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

    context '#create a component' do
      include_examples 'create action specs'

      it 'should create component when asset is in trash' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id, deleted: true)
        post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['id']).not_to be_nil
        expect(parsed_response['component']['component_type']).to be_eql('Processor')
        expect(parsed_response['component']['component_data'].count).to be_eql(1)
      end

      it 'should create component even when the attributes marked as required are not supplied' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        module_tag = Faker::Lorem.word
        memory_type = Faker::Lorem.word

        payload = {
          'component_type': 'Memory',
          'component_data': [
            {
              'module_tag': module_tag,
              'memory_type': memory_type
            }
          ]
        }
        post(:create, construct_params(api_asset_id: asset.display_id, asset: payload))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['component_type']).to be_eql payload[:component_type]
        expect(parsed_response['component']['component_data'][0]['module_tag']).to be_eql module_tag
        expect(parsed_response['component']['component_data'][0]['memory_type']).to be_eql memory_type
      end

      it 'should not create component when there are no attributes supplied and should return success response' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        payload = {
          'component_type': 'Memory',
          'component_data': [
            {}
          ]
        }
        post(:create, construct_params(api_asset_id: asset.display_id, asset: payload))
        assert_response(200)
      end

      it "shouldn't update asset cpu_speed if when component is created" do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        component_count = asset.cmdb_components.count
        post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['id']).not_to be_nil
        expect(parsed_response['component']['component_type']).to be_eql('Processor')
        expect(parsed_response['component']['component_data'].count).to be_eql(1)
        expect(asset.reload.cmdb_components.count).to eql(component_count + 1)
        expect(asset.reload.levelfield_values["cpu_speed_#{@account.ci_types.computer.id}"]).not_to be_eql(parsed_response['component']['component_data'][0]['cpu_speed'])
      end
    end

    context '#update a component' do
      include_examples 'update action specs'

      it 'should update component when asset is in trash' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id, deleted: true)
        component_data = [
          {
            'model': 'Xeon(RX) Core(TM) i7-9750H CPU @ 2.60GHz',
            'no_of_cores': '6',
            'manufacturer': 'NVIDIA',
            'cpu_speed': '6'
          }
        ]
        component = asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: component_data)
        component_data[0]['no_of_cores'] = '8'
        put(:update, construct_params(api_asset_id: asset.display_id, id: component.id, asset: component_payload({ component_data: component_data }, :update)))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['id']).to be_eql component.id
        expect(parsed_response['component']['component_data'][0]['no_of_cores']).to be_eql '8'
      end

      it 'should update a component but not update asset level field' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        component_data = [
          {
            'model': 'Xeon(RX) Core(TM) i7-9750H CPU @ 2.60GHz',
            'no_of_cores': '6',
            'manufacturer': 'NVIDIA',
            'cpu_speed': '6'
          }
        ]
        component = asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: component_data)
        component_data[0]['no_of_cores'] = '8'
        put(:update, construct_params(api_asset_id: asset.display_id, id: component.id, asset: component_payload({ component_data: component_data }, :update)))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['id']).to be_eql component.id
        expect(parsed_response['component']['component_data'][0]['no_of_cores']).to be_eql '8'
        expect(asset.reload.levelfield_values["no_of_cores_#{@account.ci_types.computer.id}"]).not_to be_eql(parsed_response['component']['component_data'][0]['no_of_cores'])
      end

      it 'should update component even when the attributes marked as required are not supplied' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        component_data = [
          {
            'no_of_cores': '6'
          }
        ]
        component = asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: component_data)
        component_data[0]['no_of_cores'] = '8'
        put(:update, construct_params(api_asset_id: asset.display_id, id: component.id, asset: component_payload({ component_data: component_data }, :update)))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['component']['component_data'][0]['no_of_cores']).to be_eql component_data[0]['no_of_cores']
      end

      it 'should not update component when there are no attributes supplied and should return success response' do
        asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
        component_data = [
          {
            'no_of_cores': '6'
          }
        ]
        component = asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: component_data)
        component_data[0] = {}
        put(:update, construct_params(api_asset_id: asset.display_id, id: component.id, asset: component_payload({ component_data: component_data }, :update)))
        assert_response(200)
      end
    end
  end
end

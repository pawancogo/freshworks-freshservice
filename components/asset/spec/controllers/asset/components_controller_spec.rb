# frozen_string_literal: true
require_relative('../../spec_helper')
require(Rails.root.join('components/contract/spec/helpers/contract/contracts_test_helper.rb'))
require_relative 'shared_examples_components_controller_spec.rb'
module Asset
  RSpec.describe Asset::ComponentsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(Asset::AssetsTestHelper)

    def wrap_cname(params = {})
      { asset: params }
    end

    describe '#components' do
      before(:each) do
        setup
        log_in(@agent)
      end

      after(:each) do

      end

      context '#create a component' do
        include_examples 'create action specs'

        it 'should throw validation error when component data without required fields is sent' do
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload( component_type: 'Processor', component_data: [{ no_of_cores: '2' }])))
          assert_response(400)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'].map { |h| h['field'] }).to be_eql %w(manufacturer model cpu_speed)
          expect(parsed_response['errors'].map { |h| h['code'] }.uniq.first).to be_eql 'missing_field'
        end

        it 'should throw validation error when component data without required fields is sent' do
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload( component_type: 'Processor', component_data: [{ cpu_speed: '', manufacturer: '', model: '', no_of_cores: '2' }])))
          assert_response(400)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'].map { |h| h['field'] }).to be_eql %w(cpu_speed manufacturer model)
          expect(parsed_response['errors'].map { |h| h['code'] }.uniq.first).to be_eql 'missing_field'
        end

        it 'should not create component when asset is in trash' do
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id, deleted: true)
          post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
          assert_response(400)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'][0]['field']).to be_eql 'id'
          expect(parsed_response['errors'][0]['message']).to be_eql 'Cannot perform this action on asset in trash'
        end
      end

      context '#update a component' do
        include_examples 'update action specs'

        it 'should not update component when asset is in trash' do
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
          assert_response(400)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'][0]['field']).to be_eql 'id'
          expect(parsed_response['errors'][0]['message']).to be_eql 'Cannot perform this action on asset in trash'
        end
      end
    end
  end
end

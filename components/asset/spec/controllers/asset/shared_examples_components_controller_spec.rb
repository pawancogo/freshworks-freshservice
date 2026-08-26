# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.shared_examples 'create action specs' do

  it 'should throw validation when component is not supported for asset type' do
    asset = create_config_item(ci_type_id: @account.ci_types.hardware.id)
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'asset_type'
    expect(parsed_response['errors'][0]['message']).to be_eql 'Components cannot be added for Hardware asset type'
  end

  it 'should throw validation error when component data is empty' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    payload = {
      'component_type': 'Processor',
      'component_data': []
    }
    post(:create, construct_params(api_asset_id: asset.display_id, asset: payload))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'component_data'
    expect(parsed_response['errors'][0]['message']).to be_eql 'It should not be blank as this is a mandatory field'
  end

  it 'should throw validation error when component type is empty' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    payload = {
      'component_type': '',
      'component_data': [
        {
          'model': 'Xeon(RX) Core(TM) i7-9750H CPU @ 2.60GHz',
        }
      ]
    }
    post(:create, construct_params(api_asset_id: asset.display_id, asset: payload))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'component_type'
    expect(parsed_response['errors'][0]['message']).to be_eql 'It should not be blank as this is a mandatory field'
  end

  it 'should throw validation when component type already exists for asset' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: '')
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'component_type'
    expect(parsed_response['errors'][0]['message']).to be_eql 'Components of type Processor are already present for this asset'
  end

  it 'should throw validation when component property is not supported' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload( component_data: [{ 'gpu': 'NVIDIA', 'model': 'Xeon(RX) Core(TM) i7-9750H CPU @ 2.60GHz', 'cpu_speed': '6', 'manufacturer': 'Intel' }])))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'gpu'
    expect(parsed_response['errors'][0]['message']).to be_eql 'Components of type Processor can have only properties such as manufacturer, cpu_speed, no_of_cores, model, socket, cores_per_socket, logical_processor and hyperthread'
  end

  it 'should throw validation error when component type is not supported for asset type' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload( component_type: 'Input Units', component_data: [{ 'name': 'NVIDIA', 'type': 'test' }])))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'invalid_component_type'
    expect(parsed_response['errors'][0]['message']).to be_eql 'Components of type Input Units cannot be added for Computer asset type'
  end

  it 'should throw validation error when invalid component type is sent' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload( component_type: 'Processor X', component_data: [{ 'gpu': 'NVIDIA' }])))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['errors'][0]['field']).to be_eql 'component_type'
    expect(parsed_response['errors'][0]['message']).to be_eql "It should be one of these values: 'Processor,Memory,Network Adapter,Hard Disk,Logical Drive,Datastore,Interface,Input Units,Output Units,Marker Supply Units'"
  end

  it 'should create a component' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    component_count = asset.cmdb_components.count
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
    assert_response(200)
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['component']['id']).not_to be_nil
    expect(parsed_response['component']['component_type']).to be_eql('Processor')
    expect(parsed_response['component']['component_data'].count).to be_eql(1)
    expect(asset.reload.cmdb_components.count).to eql(component_count + 1)
  end

  it 'should renders errors while creating a component' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    allow_any_instance_of(Cmdb::Component).to receive(:save).and_return(false)
    post(:create, construct_params(api_asset_id: asset.display_id, asset: component_payload))
    # since we are mocking save without any actual error during ActiveRecord#save, we have internal handling to render 500 if errors arr is empty
    assert_response(500)
  end
end

RSpec.shared_examples 'update action specs' do
  it 'should update a component' do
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
  end

  it 'should render 404 when component is not found' do
    asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
    Cmdb::Component.destroy_all
    put(:update, construct_params(api_asset_id: asset.display_id, id: 1, asset: {}))
    assert_response(404)
  end

  it 'should render 404 when asset is not found' do
    put(:update, construct_params(api_asset_id: 23, id: 1, asset: {}))
    assert_response(404)
  end

  it 'should renders errors while updating a component' do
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
    allow_any_instance_of(Cmdb::Component).to receive(:update).and_return(false)
    put(:update, construct_params(api_asset_id: asset.display_id, id: component.id, asset: component_payload({ component_data: component_data }, :update)))
    # since we are mocking save without any actual error during ActiveRecord#save, we have internal handling to render 500 if errors arr is empty
    assert_response(500)
  end
end

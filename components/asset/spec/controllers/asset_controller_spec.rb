# frozen_string_literal: true
require_relative('../spec_helper')
require 'spec_helper'

RSpec.describe Asset::AssetsController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }
  include WorkspaceHelper
  include Cmdb::CmdbTestHelper
  include(JsonPattern)
  include(Asset::AssetsTestHelper)
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
  end

  context 'ESM Cases For Asset API' do
    before_all do

      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @new_ws = create_workspaces
      @primary_ws.make_current
      create_config_item({workspace_id: @primary_ws.display_id })
      create_config_item({workspace_id: @new_ws.display_id })
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_ci: [@primary_ws.display_id, @new_ws.display_id]})
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return('all' => { ws: [@primary_ws.display_id, @new_ws.display_id] })
    end

    it 'should get assets from primary_workspace' do
      get :index, params: controller_params(workspace_id: @primary_ws.display_id )[:params]
      assert_response 200
      expect(JSON.parse(response.body)['assets'].find { |asset| !asset['workspace_id'].in?([@primary_ws.display_id]) }).to be_nil
    end

    it 'should fetch assets from user accessible workspaces while passsing global_ws' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :index, params: controller_params(workspace_id: @global_ws.display_id )[:params]
      assert_response 200
    end

    it 'should throw validation error for SQL injection' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :index, params: controller_params(workspace_id: '2 OR 1=1' )[:params]
      assert_response 400
      expect(JSON.parse(response.body)['errors'].first['message']).to eq('It should be of type Integer')
    end

    it 'should get assets from all workspaces using ws - zero' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :index, params: controller_params(workspace_id: Workspace::WORKSPACE_DISPLAY_ID_ZERO )[:params]
      assert_response 200
      expect(JSON.parse(response.body)['assets'].find { |asset| asset['workspace_id'].in?([@primary_ws.display_id, @new_ws.display_id]) }).should_not be_nil
    end
  end

  it 'should get assets with deleted true' do

    create_config_item(deleted: true)
    get :index, params: controller_params(trashed: true)[:params]
    assert_response 200
    expect(JSON.parse(response.body)['assets']).should_not be_nil
  end

  context '#index' do
    it 'should allow query param' do
      get :index, controller_params(query: 'asset_tag: \'dummy tag\''.to_json, format: :json)
      expect(response.status).to eq 200
    end

    it 'should allow filter param' do
      get :index, controller_params(filter: 'name: \'dummy name\''.to_json, format: :json)
      expect(response.status).to eq 200
    end

    it 'should allow product_id as a filter in private API' do
      allow(Current).to receive(:private_api?).and_return(true)
      get :index, controller_params(filter: 'product_id: 1'.to_json, source: 1, format: :json)
      expect(response.status).to eq 200
    end

    it 'should not allow product_id as a filter in public API' do
      allow(Current).to receive(:private_api?).and_return(false)
      get :index, controller_params(filter: 'product_id: 1'.to_json, source: 1, format: :json)
      expect(response.status).to eq 400
      response_body = JSON.parse(response.body)
      expect(response_body['errors'][0]['field']).to eq('product_id')
      expect(response_body['errors'][0]['code']).to eq('invalid_field')
    end

    it 'should validate the value presence in the query param' do
      get :index, controller_params(query: 'asset_tag: '.to_json, format: :json)
      expect(response.status).to eq 400
    end

    it 'should validate the format of the query param' do
      get :index, controller_params(query: 'serial_number: dummy number'.to_json, format: :json)
      expect(response.status).to eq 400
    end

    it 'should validate the value presence in the filter param' do
      get :index, controller_params(filter: 'asset_tag: '.to_json, format: :json)
      expect(response.status).to eq 400
    end

    it 'should validate the format of the filter param' do
      get :index, controller_params(filter: 'name: dummy name'.to_json, format: :json)
      expect(response.status).to eq 400
    end

    it('device42_id should not be visible in index for hardware type') do
      Cmdb::ConfigItem.destroy_all
      asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, device42_id: '6B29FC40-CA47-1067-B31D-00DD010662DA'})
      get(:index, controller_params(order_by: 'id', order_type: 'asc'))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['assets'].count).to be_eql(1)
      expect(actual_response['assets'].first['id']).to be_eql(asset.id)
      expect(actual_response['assets'].first['device42_id']).to be_eql(nil)
    end

    it('should not create with device42_id') do
      device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
      post(:create, construct_params(name: "#{Faker::Lorem.words(number: 1).join}", asset_type_id: Cmdb::CiType.services.id, device42_id: device42_id))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'device42_id', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'})
    end

    it('should throw validation error when boolean false is passed on asset_type_id for create') do
      post(:create, construct_params(name: "#{Faker::Lorem.words(number: 1).join}", asset_type_id: false))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'asset_type_id', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch'})
    end

    it('should throw validation error when boolean true is passed on asset_type_id for create') do
      post(:create, construct_params(name: "#{Faker::Lorem.words(number: 1).join}", asset_type_id: true))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'asset_type_id', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch'})
    end

    it('should throw validation error when boolean true is passed on asset_type_id on asset update') do
      asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
      post(:update, construct_params(id: asset.display_id, ci_type_id: true))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'asset_type_id', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch'})
    end

    it('should throw validation error when boolean false is passed on asset_type_id on asset update') do
      asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
      post(:update, construct_params(id: asset.display_id, ci_type_id: false))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'asset_type_id', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch'})
    end

    it('should not update device42_id ') do
      device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
      asset = create_config_item({ci_type_id: Cmdb::CiType.services.id, device42_id: device42_id})
      expect(asset.reload.device42_id).to eq(device42_id)
      new_device42_id = 'EF63BCBA-1AC5-4590-AFFC-CE68A8A34030'
      post(:update, construct_params(id: asset.display_id, device42_id: new_device42_id))
      assert_response(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'].first).to eq({'field' => 'device42_id', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'})
    end
  end
end

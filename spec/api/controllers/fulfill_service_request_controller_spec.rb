# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FulfillServiceRequestController, type: :controller, v2_controller: true do
  include FulfillServiceRequestTestHelper
  include WorkspaceHelper
  include ControllerTestHelper

  before do
    setup
  end
  before(:each) do
    @agent.make_current
    @category = create_service_category
    @service_request = create_service_request
    @service_item = create_service_item(@category.id)
    @requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1, quantity: 5)
    @time_format = Account.current.date_type(:short_account_date)
  end
  it 'create for a single consumable asset failure' do
    begin
      (ci_name = 'test_fulfill'
       consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
       ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
       ci.save
       assets = [ci.display_id].join(',')
       stage = 1
       quantity_hash = { ci.display_id.to_s => 5 }
       allow_any_instance_of(Cmdb::Request).to(receive(:save).and_return(false))
       error_test = ActiveModel::Errors.new(Cmdb::Request.new).tap do |e|
         e.add(:base, 'Error in saving data')
       end
       allow_any_instance_of(Cmdb::Request).to(receive(:errors).and_return(error_test))
       post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
       assert_response(200)
       expect('failed_items' => ([{ 'errors' => 'Error in saving data' }])).to(eq(parse_response(response.body))))
    ensure
      ci.destroy
    end
  end
  it 'update partially fulfilled consumable asset failure' do
    begin
      ci_name = 'test_partial_fulfill'
      consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      ci = create_config_item(name: ("#{ci_name}_#{Time.now.to_i}"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
      ci.save
      association = @requested_item.service_request.cmdb_requests.create(:item_id => ci.id, Cmdb::Request.requested_item_id_field => @requested_item.id, Cmdb::Request.quantity_field => 3)
      ci.update(level_field_attributes: ({ "quantity_#{consumable_type.id}" => (ci.quantity - 3) }))
      assets = [ci.display_id].join(',')
      stage = 1
      quantity_hash = { ci.display_id.to_s => 5 }
      allow_any_instance_of(Cmdb::Request).to(receive(:update).and_return(false))
      error_test = ActiveModel::Errors.new(Cmdb::Request.new).tap do |e|
        e.add(:base, 'Error in saving data')
      end
      allow_any_instance_of(Cmdb::Request).to(receive(:errors).and_return(error_test))
      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
      assert_response(200)
      expect({failed_items: [{ errors: 'Error in saving data' }]}.deep_stringify_keys).to(eq(parse_response(response.body)))
    ensure
      association.destroy
      ci.destroy

    end
  end
  it 'update directly associated consumable asset failure' do
    begin
      (ci_name = 'test_direcly_association'
       consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
       ci = create_config_item(name: ("#{ci_name}_#{Time.now.to_i}"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
       ci.save
       association = @requested_item.service_request.cmdb_requests.create(item_id: ci.id)
       assets = [ci.display_id].join(',')
       stage = 1
       quantity_hash = { ci.display_id.to_s => 5 }
       allow_any_instance_of(Cmdb::Request).to(receive(:update).and_return(false))
       error_test = ActiveModel::Errors.new(Cmdb::Request.new).tap do |e|
         e.add(:base, 'Error in saving data')
       end
       allow_any_instance_of(Cmdb::Request).to(receive(:errors).and_return(error_test))
       post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
       assert_response(200)
       expect('failed_items' => ([{ 'errors' => 'Error in saving data' }])).to(eq(parse_response(response.body))))
    ensure
      association.destroy
      ci.destroy

    end
  end
  it 'create for a single hardware asset' do
    ci_name = 'test_fulfill'
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id)
    assets = [ci.display_id].join(',')
    stage = 1
    current_time = Time.zone.now
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    asset_state = Cmdb::CmdbHelper::IN_USE
    asset_params = { user_id: requester.id, department_id: department.id, assigned_on_date: current_time.strftime(@time_format), assigned_on_time: current_time.strftime('%H:%M'), asset_state: asset_state }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, asset: asset_params, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
    expect(actual_response).to(eq(expected_response))
    associations = get_cmdb_requests
    expect(stage).to(eq(@requested_item.stage))
    ci.reload
    expect(requester.id).to(eq(ci.user_id))
    expect(department.id).to(eq(ci.department_id))
    expect('In Use').to(eq(ci.state_name))
    expect(1).to(eq(associations.size))
    associations.destroy_all
    ci.destroy
    requester.destroy
    department.destroy
  end
  it 'create for multiple hardware assets' do
    ci_name = 'test_fulfill'
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    ci = []
    3.times do |t|
      (ci << create_config_item(name: ("#{ci_name}_#{t}"), ci_type_id: hardware_type.id))
    end
    assets = [ci[0].display_id, ci[1].display_id, ci[2].display_id].join(',')
    stage = 1
    current_time = Time.zone.now
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    asset_state = Cmdb::CmdbHelper::IN_USE
    asset_params = { user_id: requester.id, department_id: department.id, assigned_on_date: current_time.strftime(@time_format), assigned_on_time: current_time.strftime('%H:%M'), asset_state: asset_state }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, asset: asset_params, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
    expect(actual_response).to(eq(expected_response))
    associations = get_cmdb_requests
    expect(stage).to(eq(@requested_item.stage))
    ci[1].reload
    expect(requester.id).to(eq(ci[1].user_id))
    expect(department.id).to(eq(ci[1].department_id))
    expect('In Use').to(eq(ci[1].state_name))
    expect(3).to(eq(associations.size))
    associations.destroy_all
    ci.each { |c| c.destroy }
    requester.destroy
    department.destroy
  end
  it 'create for a single consumable asset' do
    ci_name = 'test_fulfill'
    consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
    ci.save
    assets = [ci.display_id].join(',')
    stage = 1
    quantity_hash = { ci.display_id.to_s => 5 }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
    expect(actual_response).to(eq(expected_response))
    associations = get_cmdb_requests
    expect(stage).to(eq(@requested_item.stage))
    ci.reload
    expect(ci.quantity).to(eq(5))
    expect(1).to(eq(associations.size))
    associations.destroy_all
    ci.destroy
  end

  it 'should create for a single consumable asset with invalid quantity' do
    ci_name = 'test_fulfill'
    consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
    ci.save
    assets = [ci.display_id].join(',')
    stage = 1
    quantity_hash = { ci.display_id.to_s => 0 }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
    assert_response(400)
    ci.destroy
  end

  it 'create for a single consumable asset from multiple requested items' do
    ci_name = 'test_fulfill'
    consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}": 10 }))
    ci.save
    assets = [ci.display_id].join(',')
    stage = 1
    requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
    requested_item.service_request.cmdb_requests.create(item_id: ci.id, Cmdb::Request.quantity_field => 3)
    quantity_hash = { ci.display_id.to_s => 5 }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
    expect(actual_response).to(eq(expected_response))
    associations = get_cmdb_requests
    expect(stage).to(eq(@requested_item.stage))
    ci.reload
    expect(ci.quantity).to(eq(5))
    expect(1).to(eq(associations.size))
  ensure
    associations.destroy_all
    ci.destroy
  end
  it 'create for multiple consumable assets' do
    ci_name = 'test_fulfill'
    consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
    ci = []
    3.times do |_t|
      (ci << create_config_item(name: ("#{ci_name}_1"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 })))
    end
    assets = [ci[0].display_id, ci[1].display_id, ci[2].display_id].join(',')
    stage = 1
    quantity_hash = { ci[0].display_id.to_s => 1, ci[1].display_id.to_s => 2, ci[2].display_id.to_s => 3 }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
    expect(actual_response).to(eq(expected_response))
    associations = get_cmdb_requests
    expect(stage).to(eq(@requested_item.stage))
    ci.each { |c| c.reload }
    expect(ci[0].quantity).to(eq(9))
    expect(ci[1].quantity).to(eq(8))
    expect(ci[2].quantity).to(eq(7))
    expect(3).to(eq(associations.size))
    ci.each { |c| c.destroy }
  end
  it 'update partially fulfilled consumable asset' do
    begin
      ci_name = 'test_partial_fulfill'
      consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      ci = create_config_item(name: ("#{ci_name}_#{Time.now.to_i}"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
      ci.save
      @requested_item.service_request.cmdb_requests.create(item_id: ci.id, Cmdb::Request.quantity_field => 3)
      ci.update(level_field_attributes: ({ "quantity_#{consumable_type.id}" => (ci.quantity - 3) }))
      assets = [ci.display_id].join(',')
      stage = 1
      quantity_hash = { ci.display_id.to_s => 5 }
      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
      expect(actual_response).to(eq(expected_response))
      associations = get_cmdb_requests
      expect(stage).to(eq(@requested_item.stage))
      ci.reload
      expect(ci.quantity).to(eq(2))
      expect(1).to(eq(associations.size))
      expect(8).to(eq(associations.first.quantity))
    ensure
      (associations.destroy_all
       ci.destroy)
    end
  end
  it 'update directly associated consumable asset' do
    begin
      ci_name = 'test_direcly_association'
      consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      ci = create_config_item(name: ("#{ci_name}_#{Time.now.to_i}"), ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
      ci.save
      @requested_item.service_request.cmdb_requests.create(item_id: ci.id)
      assets = [ci.display_id].join(',')
      stage = 1
      quantity_hash = { ci.display_id.to_s => 5 }
      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = JSON.parse(fulfill_success_pattern(@service_request).to_json)
      expect(actual_response).to(eq(expected_response))
      associations = get_cmdb_requests
      expect(stage).to(eq(@requested_item.stage))
      ci.reload
      expect(ci.quantity).to(eq(5))
      expect(1).to(eq(associations.size))
    ensure
      (associations.destroy_all
       ci.destroy)
    end
  end
  it 'create with invalid requested item id' do
    post(:create, params: construct_params(asset_ids: '', requested_item_id: -1, asset: ({})))
    assert_response(400)
  end
  it 'create with no assets' do
    stage = 1
    post(:create, params: construct_params(asset_ids: '', requested_item_id: @requested_item.id, requested_item: ({ stage: stage }), asset: ({}))[:params])
    assert_response(403)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(access_denied_pattern))
  end
  it 'create for an account which has cmdb feature disabled' do
    ci_name = 'test_fulfill'
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id)
    assets = [ci.display_id].join(',')
    stage = 1
    current_time = Time.zone.now
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    asset_state = Cmdb::CmdbHelper::IN_USE
    asset_params = { user_id: requester.id, department_id: department.id, assigned_on_date: current_time.strftime(@time_format), assigned_on_time: current_time.strftime('%H:%M'), asset_state: asset_state }
    @account.features.cmdb.destroy
    @account.features.reload
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, asset: asset_params, requested_item: ({ stage: stage })))
    @account.features.cmdb.create
    @account.features.reload
    assert_response(403)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(require_feature_pattern))
  end
  it 'create for an account which has service catalog feature disabled' do
    ci_name = 'test_fulfill'
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id)
    assets = [ci.display_id].join(',')
    stage = 1
    current_time = Time.zone.now
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    asset_state = Cmdb::CmdbHelper::IN_USE
    asset_params = { user_id: requester.id, department_id: department.id, assigned_on_date: current_time.strftime(@time_format), assigned_on_time: current_time.strftime('%H:%M'), asset_state: asset_state }
    @account.features.service_catalog.destroy
    @account.features.reload
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, asset: asset_params, requested_item: ({ stage: stage })))
    @account.features.service_catalog.create
    @account.features.reload
    assert_response(403)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(require_feature_pattern))
  end
  it 'create for fulfill update' do
    ci_name = 'test_fulfill'
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    requester1 = add_new_user(@account)
    requester2 = add_new_user(@account)
    department1 = create_department
    department2 = create_department
    create_department_user(department1.id, requester1.id)
    create_department_user(department2.id, requester2.id)
    type_fields_hash = { "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_USE) }
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id, department_id: department1.id, user_id: requester1.id, level_field_attributes: type_fields_hash)
    assets = [ci.display_id]
    stage = 1
    current_time = Time.zone.now
    asset_state = Cmdb::CmdbHelper::IN_STOCK
    asset_params = { user_id: requester2.id, department_id: department2.id, assigned_on_date: current_time.strftime(@time_format), assigned_on_time: current_time.strftime('%H:%M'), asset_state: asset_state }
    post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, asset: asset_params, requested_item: ({ stage: stage }), update: true)[:params])
    ci.reload
    expect(ci.user_id).to(eq(requester2.id))
    expect(ci.department_id).to(eq(department2.id))
    expect(ci.state_name).to(eq('In Stock'))
    association = get_cmdb_requests
    expect(association.size).to(eq(0))
    association.destroy_all
    ci.destroy
    requester1.destroy
    requester2.destroy
    department1.destroy
    department2.destroy
  end
  it 'show for valid cmdb request' do
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    ci_name = 'fulfilled_asset'
    type_fields_hash = { "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_STOCK) }
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id, department_id: department.id, user_id: requester.id, level_field_attributes: type_fields_hash)
    cr = create_cmdb_request(item: ci, requestable: (@service_request), requested_item_id: @requested_item.id)
    get(:show, params: controller_params(id: cr.id)[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(ci.asset_state).to(eq(actual_response['fulfilled_asset']['asset_state']))
    expect(ci.department_id).to(eq(actual_response['fulfilled_asset']['department_id']))
    expect(ci.user_id).to(eq(actual_response['fulfilled_asset']['user_id']))
    ci.destroy
    cr.destroy
    requester.destroy
    department.destroy
  end
  it 'show for valid cmdb request when fulfill flow enhanced' do
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    ci_name = 'fulfilled_asset'
    type_fields_hash = { "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_STOCK) }
    ci = create_config_item(name: ("#{ci_name}_1"), ci_type_id: hardware_type.id, department_id: department.id, user_id: requester.id, level_field_attributes: type_fields_hash)
    cr = create_cmdb_request(item: ci, requestable: (@service_request), requested_item_id: @requested_item.id)
    get(:show, params: controller_params(id: cr.id)[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(ci.asset_state).to(eq(actual_response['fulfilled_asset']['asset_state']))
    expect(ci.department_id).to(eq(actual_response['fulfilled_asset']['department_id']))
    expect(ci.user_id).to(eq(actual_response['fulfilled_asset']['user_id']))
  ensure
    ci.destroy
    cr.destroy
    requester.destroy
    department.destroy
  end
  it 'show for valid cmdb request for direct association' do
    ci = create_config_item(name: 'direct_asset')
    cr = create_cmdb_request(item: ci, requestable: (@service_request))
    get(:show, params: controller_params(id: cr.id)[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response['fulfilled_asset']['stage']).to(be_nil)
  ensure
    ci.destroy
    cr.destroy
  end
  it 'show for invalid cmdb request' do
    get(:show, params: controller_params(id: -1)[:params])
    assert_response(404)
  end
  it 'show for an account which has cmdb feature disabled' do
    @account.features.cmdb.destroy
    @account.features.reload
    get(:show, params: controller_params(id: -1)[:params])
    @account.features.cmdb.create
    @account.features.reload
    assert_response(403)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(require_feature_pattern))
  end
  it 'destroy fulfilled hardware request' do
    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    current_time = Time.zone.now
    requester = add_new_user(@account)
    department = create_department
    create_department_user(department.id, requester.id)
    ci = create_config_item(name: 'test_asset_1', ci_type_id: hardware_type.id, user_id: requester.id, department_id: department.id, assigned_on: current_time, asset_state: Cmdb::CmdbHelper::IN_USE)
    association = @requested_item.service_request.cmdb_requests.build(:item_id => ci.id, Cmdb::Request.requested_item_id_field => @requested_item.id)
    association.save
    delete(:destroy, params: controller_params(id: association.id)[:params])
    assert_response(204)
    ci.reload
    expect(ci.user).to(eq(requester))
    expect(ci.assigned_on).to(be_nil)
    expect(ci.department).to(eq(department))
    department.destroy
    requester.destroy
    expect(get_cmdb_requests.size).to(eq(0))
  end
  it 'destroy fulfilled consumable request' do
    consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
    ci = create_config_item(name: 'test_asset_1', ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
    ci.save
    association = @requested_item.service_request.cmdb_requests.build(item_id: ci.id, Cmdb::Request.quantity_field => 5)
    association.save
    delete(:destroy, params: controller_params(id: association.id)[:params])
    assert_response(204)
    ci.reload
    expect(ci.quantity).to(eq(10)) # Should update the quantity of the consumable asset in the new fulfill enhancement flow
    expect(get_cmdb_requests.size).to(eq(0))
  end
  it 'sw fulfillment' do
    app = create_cmdb_application(status: Cmdb::Application::STATUS_CODES.key(:managed))
    sw_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:software], product_id: app.id)
    service_request = create_service_request(item_id: sw_item.id)
    requested_item = create_catalog_requested_item(service_request.id, sw_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:software])
    stage = 1
    post(:create, params: construct_params(application_id: app.id, requested_item_id: requested_item.id, requested_item: ({ stage: stage }))[:params])
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(fulfill_success_pattern(service_request, true)))
    requested_item.reload
    expect(stage).to(eq(requested_item.stage))
    app.reload
    expect(1).to(eq(app.application_users.count))
    expect(1).to(eq(service_request.application_requests.count))
  end

  describe 'workspace privilege checks' do
    context 'when agent from workspace 1 tries to fulfill service request with software item from workspace 2 which they do not have access to' do
      it 'should throw 404 since the software application item is not accessible for the agent to fulfill the service request' do
        secondary_workspace = create_workspaces({name: 'Test IT Workspace', template_type: 1 })
        Workspace.primary_workspace.make_current
        app = create_cmdb_application(status: Cmdb::Application::STATUS_CODES.key(:managed), workspace_id: secondary_workspace.display_id)
        sw_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:software], product_id: app.id)
        service_request = create_service_request(item_id: sw_item.id)
        requested_item = create_catalog_requested_item(service_request.id, sw_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:software])
        stage = 1

        post(:create, params: construct_params(application_id: app.id, requested_item_id: requested_item.id, requested_item: ({ stage: stage }))[:params])

        assert_response(404)
      end
    end

    context 'when agent without view_contracts permission tries to fulfill application service request with license' do
      it 'should throw 404 since license(contract) is not accessible for the agent to fulfill the service request' do
        Workspace.primary_workspace.make_current
        app = create_cmdb_application(status: Cmdb::Application::STATUS_CODES.key(:managed))
        license = create_contract({ application_id: app.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:free], current_data_attributes: {} })
        sw_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:software], product_id: app.id)
        service_request = create_service_request(item_id: sw_item.id)
        requested_item = create_catalog_requested_item(service_request.id, sw_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:software])
        stage = 1
        test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets edit_ticket_properties view_ci manage_ci) })
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }])
        login_as(test_agent)

        post(:create, params: construct_params(application_id: app.id, license_id: license.id, requested_item_id: requested_item.id, requested_item: ({ stage: stage }))[:params])

        assert_response(404)
      end
    end

    context 'when agent from workspace 1 tries to fulfill service request with requested item from workspace 2 which they do not have access to' do
      it 'should throw 400 since the requested catalog item is not accessible for the agent to fulfill the service request' do
        secondary_workspace = create_workspaces({name: 'Test IT Workspace', template_type: 1 })
        Workspace.primary_workspace.make_current
        consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        asset_config_item = create_config_item(name: 'test_asset_1', ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
        asset_ids = [asset_config_item.display_id].join(',')
        service_catalog_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent], workspace_id: secondary_workspace.display_id)
        service_request = create_service_request(item_id: service_catalog_item.id, workspace_id: secondary_workspace.display_id)
        requested_item = create_catalog_requested_item(service_request.id, service_catalog_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:permanent])
        stage = 1

        post(:create, params: construct_params(asset_ids: asset_ids, requested_item_id: requested_item.id, requested_item: ({ stage: stage }))[:params])

        assert_response(400)
        actual_response = parse_response(response.body)
        errors = actual_response['errors'].first
        expect(errors['code']).to eql('invalid_value')
        expect(errors['field']).to eql('requested_item_id')
        expect(errors['message']).to eql("There is no record matching the id: #{requested_item.id}")
      end
    end
  end

  context 'when agent tries to fulfill service request with stage as cancelled' do
    it 'should throw 400 since cancelled stage is not allowed during fulfill service request submission' do
      consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      ci = create_config_item(name: Faker::Lorem.word, ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}": 10 }))
      ci.save
      @requested_item.service_request.cmdb_requests.create(item_id: ci.id)
      assets = [ci.display_id].join(',')
      quantity_hash = { "#{ci.display_id.to_s}": 5 }
      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: 3 }))[:params])

      assert_response(400)

      actual_response = parse_response(response.body)
      errors = actual_response['errors'].first
      expect(errors['code']).to eql('invalid_stage')
    end
  end

  it 'existing sw fulfillment' do
    app = create_cmdb_application(status: Cmdb::Application::STATUS_CODES.key(:managed))
    sw_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:software], product_id: app.id)
    service_request = create_service_request(item_id: sw_item.id)
    requested_item = create_catalog_requested_item(service_request.id, sw_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:software])
    application_request = service_request.application_requests.create(item_id: app.id)
    stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
    post(:create, params: construct_params({application_id: app.id, requested_item_id: requested_item.id, requested_item: {stage: stage}})[:params])
    assert_response(200)
    requested_item.reload
    expect(stage).to(eq(requested_item.stage))
    app.reload
    expect(1).to(eq(app.application_users.count))
    expect(1).to(eq(service_request.application_requests.count))
  ensure
    [application_request, requested_item, service_request, sw_item, app].each(&:destroy)
  end
  it 'destroy for fulfilled app' do
    app = create_cmdb_application(status: Cmdb::Application::STATUS_CODES.key(:managed))
    sw_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:software], product_id: app.id)
    service_request = create_service_request(item_id: sw_item.id)
    requested_item = create_catalog_requested_item(service_request.id, sw_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:software])
    association = service_request.cmdb_requests.build(:item_type => 2, :item_id => app.id, Cmdb::Request.requested_item_id_field => requested_item.id)
    association.save
    app.application_users.create(user_id: service_request.requester_id)
    delete(:destroy, params: controller_params(id: association.id)[:params])
    assert_response(204)
    expect(app.application_users.find_by(user_id: service_request.requester_id)).to(eq(app.application_users.find_by(user_id: User.first.id))) # Should be null in the new fulfill enhancement flow
    expect(service_request.cmdb_requests.find_by(id: association.id)).to(be_nil)
  end
  it 'destroy for an account which has service catalog feature disabled' do
    @account.features.service_catalog.destroy
    @account.features.reload
    delete(:destroy, params: controller_params(id: -1)[:params])
    @account.features.service_catalog.create
    @account.features.reload
    assert_response(403)
    actual_response = parse_response(response.body)
    expect(actual_response).to(eq(require_feature_pattern))
  end

  context 'mapping requested_item in cmdb_requests' do
    before(:each) do
      @hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      @consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      @test_fulfill_sr = create_service_request
      @test_fulfill_requested_item = create_catalog_requested_item(@test_fulfill_sr.id, @service_item.id, 1, quantity: 2)
    end

    it 'should set requested_item mapping when fulfilling hardware asset' do
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: @hardware_type.id)
      assets = [ci.display_id].join(',')
      requester = add_new_user(@account)
      department = create_department
      create_department_user(department.id, requester.id)
      asset_params = { user_id: requester.id, department_id: department.id, assigned_on_date: Time.zone.now.strftime(@time_format), assigned_on_time: Time.zone.now.strftime('%H:%M'), asset_state: Cmdb::CmdbHelper::IN_USE }

      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @test_fulfill_requested_item.id, asset: asset_params, requested_item: ({ stage: 1 }))[:params])

      expect(@test_fulfill_requested_item.reload.fulfilled_items).not_to be_empty
    end

    it 'should set requested_item mapping when fulfilling consumable asset from single requested item' do
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: @consumable_type.id, level_field_attributes: ({ "quantity_#{@consumable_type.id}" => 10 }))
      assets = [ci.display_id].join(',')
      quantity_hash = { ci.display_id.to_s => 2 }

      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @test_fulfill_requested_item.id, quantity: quantity_hash, requested_item: ({ stage: 1 }))[:params])

      expect(@test_fulfill_requested_item.reload.fulfilled_items).not_to be_empty
    end

    it 'should set requested_item_id when fulfilling consumable asset from direct association' do
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: @consumable_type.id, level_field_attributes: ({ "quantity_#{@consumable_type.id}" => 10 }))
      @test_fulfill_sr.cmdb_requests.create(item_id: ci.id)
      assets = [ci.display_id].join(',')
      quantity_hash = { ci.display_id.to_s => 2 }

      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @test_fulfill_requested_item.id, quantity: quantity_hash, requested_item: ({ stage: 1 }))[:params])

      expect(@test_fulfill_requested_item.reload.fulfilled_items).not_to be_empty
    end

    it 'should not remove requested_item mapping when fulfilling same consumable asset from same requested item' do
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: @consumable_type.id, level_field_attributes: ({ "quantity_#{@consumable_type.id}" => 10 }))
      @test_fulfill_requested_item.fulfilled_items.create({item_id: ci.id, requestable_type: 'Helpdesk::Ticket', requestable_id: @test_fulfill_sr.id, Cmdb::Request.quantity_field => 1})
      assets = [ci.display_id].join(',')
      quantity_hash = { ci.display_id.to_s => 1 }

      post(:create, params: construct_params(asset_ids: assets, requested_item_id: @test_fulfill_requested_item.id, quantity: quantity_hash, requested_item: ({ stage: 1 }))[:params])

      expect(@test_fulfill_requested_item.reload.fulfilled_items).not_to be_empty
    end

    it 'should remove requested_item mapping when fulfilling same consumable asset from different requested item' do
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: @consumable_type.id, level_field_attributes: ({ "quantity_#{@consumable_type.id}" => 10 }))
      @test_fulfill_requested_item.fulfilled_items.create({item_id: ci.id, requestable_type: 'Helpdesk::Ticket', requestable_id: @test_fulfill_sr.id, Cmdb::Request.quantity_field => 2})
      test_fulfill_requested_item2 = create_catalog_requested_item(@test_fulfill_sr.id, @service_item.id, 1, quantity: 3)
      assets = [ci.display_id].join(',')
      quantity_hash = { ci.display_id.to_s => 2 }

      post(:create, params: construct_params(asset_ids: assets, requested_item_id: test_fulfill_requested_item2.id, quantity: quantity_hash, requested_item: ({ stage: 1 }))[:params])

      expect(@test_fulfill_requested_item.reload.fulfilled_items).to be_empty
      expect(test_fulfill_requested_item2.reload.fulfilled_items).to be_empty
    end

    context 'fulfilment_options_modified cases' do
      it 'when requested item is nil' do
        allow(@controller).to receive(:render_errors)
        @catalog_requested_item = nil
        expect(Catalog::Item).not_to receive(:find_by)
        @controller.send(:validate_fulfilment_option_modification)
      end

      it 'when item_type does not match, should render error' do
        expect(@controller).to receive(:render_errors)
        allow(@test_fulfill_requested_item).to receive(:item_type).and_return(1)
        allow(@service_item).to receive(:item_type).and_return(101)
        @controller.send(:validate_fulfilment_option_modification)
      end
    end
  end

end

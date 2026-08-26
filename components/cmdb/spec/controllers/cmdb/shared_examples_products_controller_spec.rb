# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.shared_examples 'product index action' do
  it('index') do
    get(:index, controller_params)
    assert_response(200)
  end
  it('index for listing products') do
    product_array = Account.current.itil_products.all
    get(:index, controller_params)
    assert_response(200)
    match_json(product_index_pattern(product_array))
  end
end

RSpec.shared_examples 'product create action' do
  it('create with valid params') do
    product_name = "#{Faker::Lorem.words(number: 1).join}"
    hardware = @account.ci_types.hardware
    post(:create, construct_params(name: product_name, asset_type_id: hardware.id))
    assert_response(201)
    product = Account.current.itil_products.find_by(name: product_name)
    expect(product).to_not(be_nil)
    match_json(product_pattern(product))
  end
  it('create consumable with valid params') do
    product_name = "#{Faker::Lorem.words(number: 1).join}"
    asset_type_id = @account.ci_types.consumable.id
    post(:create, construct_params(name: product_name, asset_type_id: asset_type_id))
    assert_response(201)
    product = Account.current.itil_products.find_by(name: product_name)
    expect(product).to_not(be_nil)
    match_json(product_pattern(product))
  end
  it('create with invalid params') do
    post(:create, construct_params(invalid_param: 'invalid'))
    assert_response(400)
    match_json([bad_request_error_pattern('invalid_param', :invalid_field)])
  end
end

RSpec.shared_examples 'product update action' do
  it('update status with valid value for product') do
    product = create_itil_product
    params = { id: product.id, status: 'In Production' }
    put(:update, construct_params(params))
    assert_response(200)
  end
  it('update status with invalid value for product') do
    product = create_itil_product
    params = { id: product.id, status: Faker::Lorem.words(number: 2).join }
    put(:update, construct_params(params))
    assert_response(400)
    match_json([bad_request_error_pattern('status', nil, prepend_msg: "It should be one of these values: '[\"In Production\", 1],[\"In Pipeline\", 2],[\"Retired\", 3]'", code: :invalid_value)])
  end
  it('update mode of procurement with invalid value for product') do
    product = create_itil_product
    params = { id: product.id, mode_of_procurement: Faker::Lorem.words(number: 2).join }
    put(:update, construct_params(params))
    assert_response(400)
    match_json([bad_request_error_pattern('mode_of_procurement', nil, prepend_msg: "It should be one of these values: '[\"Buy\", 1],[\"Lease\", 2],[\"Both\", 3]'", code: :invalid_value)])
  end
  it('update description with valid value for product') do
    product = create_itil_product
    params = { id: product.id, description: '<div>Hi</div>' }
    put(:update, construct_params(params))
    updated_product = Account.current.itil_products.find_by(id: product.id)
    updated_product.description = 'Hi'
    match_json(product_pattern(updated_product))
    assert_response(200)
  end
end

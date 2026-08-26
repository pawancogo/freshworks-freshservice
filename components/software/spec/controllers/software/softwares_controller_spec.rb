# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Software::SoftwaresController, type: :controller, v2_controller: true do
  routes { Software::Engine.routes }
  before { setup }

  def setup
    super
    @account.features.saas_app_management.create
  end

  it 'test_index' do
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  end

  it 'test_index_with_search_term_found' do
    test_software = Directory::Software.create!({name: 'freshservice'})
    get :index, controller_params({q: 'fr'})
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    actual_response = parse_response(response.body)
    expect(test_software.name).to eql(actual_response['software'][0]['name'])
  end

  it 'test_index_with_search_term_not_found' do
    get :index, controller_params({q: 'rand'})
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    actual_response = parse_response(response.body)
    expect([]).to eql(actual_response['software'])
  end

  it 'test_index_with_unpermitted_param' do
    get :index, controller_params({random_param: 'value'})
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:random_param, :invalid_field)])
  end

  it 'test_index_with_search_term_less_than_min_length' do
    get :index, controller_params({q: 'v'})
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:q, :too_long_too_short, current_count: 1, element_type: 'characters', min_count: Software::ApplicationConstants::MIN_SEARCH_TERM_LENGTH, max_count: ApiConstants::MAX_LENGTH_STRING, code: :invalid_value)])
  end

  it 'test_index_with_directory_ref_ids' do
    test_software = Directory::Software.create!({name: Faker::Lorem.words(number: 1).join()})
    get :index, controller_params({directory_ref_ids: [test_software.id]})
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    actual_response = parse_response(response.body)
    expect(test_software.id).to eql(actual_response['software'][0]['id'])
  end

  it 'test_index_with_invalid_data_type' do
    get :index, controller_params({directory_ref_ids: 'invalid'})
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:directory_ref_ids, '', code: :datatype_mismatch, prepend_msg: :input_received, append_msg: :datatype_mismatch, given_data_type: 'String', expected_data_type: 'Array')])
  end

  it 'test_index_for_pagination_with_invalid_args' do
    get :index, controller_params(per_page: 'invalid', page: 'invalid')
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value)])
  end

  it 'test_index_for_pagination_with_exceeding_limit' do
    get :index, controller_params(per_page: 101)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100)])
  end
end

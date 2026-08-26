# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::AssetsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include Itil::ChangeHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include WorkspaceHelper

  before(:each) do
    setup
  end

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  after(:each) do
    stub_public_api
  end

  def wrap_cname(params)
    { asset: params }
  end

  it_behaves_like 'itil_assets', module_name: :change

  context '#impacted-services' do
    context '#index' do
      it 'should list impacted services items' do
        ci = create_config_item
        change.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: :impacted_services })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(Asset::RequestBlueprint.render_as_hash(change.cmdb_impacted_service_requests, view: :associated_impacted_services, root: :associated_impacted_services))
      end

      it 'should verify invalid filter option sent flow' do
        ci = create_config_item
        change.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Time.zone.now.to_s })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'impacted_services'", code: :invalid_value)])
      end
    end

    context '#associate' do
      it 'should verify cmdb request invalid type value sent' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [Time.now.to_i], cmdb_request_type: 'invalid_service' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors).to match_json_expression([bad_request_error_pattern('cmdb_request_type', nil, append_msg: "It should be one of these values: 'service'", code: :invalid_value)])
      end

      it 'should verify cmdb request invalid type value sent as integer' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [Time.now.to_i], cmdb_request_type: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors).to match_json_expression([bad_request_error_pattern('cmdb_request_type', nil, prepend_msg: 'The value provided is of type Integer.It should be of type String', code: :datatype_mismatch)])
      end

      it 'should assign cmdb impacted services' do
        ci = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ci.display_id], cmdb_request_type: 'service' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(change.cmdb_impacted_service_requests.first.item_id).to be_eql(ci.id)
        expect(JSON.parse(response.body)).to match_json_expression(Asset::RequestBlueprint.render_as_hash(change.cmdb_impacted_service_requests, view: :associated_impacted_services, root: :associated_impacted_services))
      end
    end

    context '#detach' do
      it 'should detach config item' do
        ci = create_config_item
        change.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        put :detach, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { cmdb_request_id: change.cmdb_impacted_service_requests.first.id, cmdb_request_type: 'service' })
        expect(response).to have_http_status(204)
        change.reload
        expect(change.cmdb_impacted_service_requests.length).to be_eql(0)
      end

      it 'should verify cmdb request invalid type value sent' do
        put :detach, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { cmdb_request_id: Time.now.to_i, cmdb_request_type: 'invalid_service' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors).to match_json_expression([bad_request_error_pattern('cmdb_request_type', nil, append_msg: "It should be one of these values: 'service'", code: :invalid_value)])
      end
    end
  end
end

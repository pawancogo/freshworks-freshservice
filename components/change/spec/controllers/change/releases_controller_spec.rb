# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::ReleasesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include GroupHelper
  include RolesHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
  end

  def wrap_cname(params)
    { release: params }
  end

  let(:release) { create_release }

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  def meta_data(has_next: false)
    { meta: { has_next: has_next } }
  end

  describe '#list' do
    context 'privilege' do
      it 'should not list associated releases if user not having view and edit change access - index' do
        custom_role_without_change = create_role({ name: 'restricted change view and edit role', privilege_list: user.abilities - [:view_changes, :edit_changes] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(403)
      end
    end

    context 'release' do
      it 'should list release and verify release pattern' do
        items = []
        30.times do
          items << create_release
        end
        get :index, controller_params({ change_id: change.display_id, filter: Itil::ApiItilConstants::LIST, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['releases'].length).to be_eql(30)
        expect(result).to match_json_expression(Release::ReleaseBlueprint.render_as_json(items, { view: :association_list, root: :releases }).merge(meta_data(has_next: result['meta']['has_next'])))
      end

      it 'should should load associated release and verify release pattern' do
        release = create_release
        change.link_release(release.id)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['releases'].length).to be_eql(1)
        expect(result).to match_json_expression(Release::ReleaseBlueprint.render_as_json([release], { view: :api_association, root: :releases }).merge(UserBlueprint.render_as_json([release.requester], { view: :summary, root: :requesters })).merge(meta_data))
      end

      it 'should fail when if invalid params sent ' do
        get :index, controller_params({ change_id: change.display_id, invalid_page: 2, filter: Itil::ApiItilConstants::LIST, type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field,  message: 'Unexpected/invalid field in request')])
      end

      it 'should fail when if invalid filter params sent ' do
        get :index, controller_params({ change_id: change.display_id, filter: 'invalid', type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'archived,list'", code: :invalid_value)])
      end

      it 'should fail when if invalid filter per page sent ' do
        get :index, controller_params({ change_id: change.display_id, filter: Itil::ApiItilConstants::LIST, per_page: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT + 1, type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT}", code: :invalid_value)])
      end
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_change = create_role({ name: 'restricted change create role', privilege_list: user.abilities - [:edit_changes] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not search releases when user not having edit change access' do
      get :api_search, controller_params({})
      expect(response).to have_http_status(403)
    end

    it 'should not associate releases when user not having edit change access' do
      put :update, construct_params({ change_id: change.display_id, type: 'itil_changes', id: release.display_id }, { type: Itil::ApiItilConstants::LINK })
      expect(response).to have_http_status(403)
    end
  end

  describe '#detach' do
    it 'should detach release from a change' do
      change.link_release(release.id)
      put :update, construct_params({ change_id: change.display_id, id: release.display_id, type: 'itil_changes' }, { type: Itil::ApiItilConstants::UNLINK })
      expect(response).to have_http_status(204)
    end

    context '#invalid' do
      it 'should throw error when invalid change sent' do
        put :update, construct_params({ change_id: Time.now.to_i, type: 'itil_changes', id: release.display_id }, { type: Itil::ApiItilConstants::UNLINK })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when associated release not sent to detach' do
        put :update, construct_params({ change_id: change.display_id, type: 'itil_changes', id: release.display_id }, { type: Itil::ApiItilConstants::UNLINK })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('release_display_id', nil, append_msg: 'This release is not associated with this change.', code: :invalid_value)])
      end

      it 'should throw error when invalid release sent for detach' do
        put :update, construct_params({ change_id: change.display_id, type: 'itil_changes', id: Time.now.to_i }, { type: Itil::ApiItilConstants::UNLINK })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end

  describe '#api_search' do
    it 'should verify release association pattern' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      release = create_release(subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([release])
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(Release::ReleaseBlueprint.render_as_json([release], { view: :api_association, root: :releases }))
    end

    it 'should throw error when invalid params sent' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      get :api_search, controller_params({ query: subject.first(10) })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('query', :'Unexpected/invalid field in request', code: :invalid_field)])
    end
  end

  describe '#associate' do
    context 'valid' do
      it 'should associate release and verify release associations pattern' do
        put :update, construct_params({ change_id: change.display_id, id: release.display_id, type: 'itil_changes' }, { type: Itil::ApiItilConstants::LINK })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(Release::ReleaseBlueprint.render_as_json([release], { view: :api_association, root: :releases }).merge(UserBlueprint.render_as_json([release.requester], { view: :summary, root: :requesters })))
      end
    end

    context 'invalid' do
      it 'should throw error when invalid change sent' do
        put :update, construct_params({ change_id: Time.now.to_i, id: release.display_id, type: 'itil_changes' }, { type: Itil::ApiItilConstants::LINK })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when all the releases which are passed are already associated' do
        change.link_release(release.id)
        put :update, construct_params({ change_id: change.display_id, id: release.display_id, type: 'itil_changes' }, { type: Itil::ApiItilConstants::LINK })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('release_display_id', nil, append_msg: 'Selected release is already associated with this change', code: :invalid_value)])
      end

      it 'should throw error when required params not sent' do
        put :update, construct_params({ change_id: change.display_id, id: release.display_id, type: 'itil_changes' },  { invalid_type: Itil::ApiItilConstants::LINK })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('type', 'This field cannot be empty', code: :missing_field), bad_request_error_pattern('type', :" is not a valid type", code: :invalid_value)])
      end

      it 'should throw error when required params sent as integer' do
        invalid_release = Time.now.to_i
        put :update, construct_params({ change_id: change.display_id, type: 'itil_changes', id: release.display_id }, { type: invalid_release })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('type', nil, append_msg: "#{invalid_release} is not a valid type", code: :datatype_mismatch)])
      end

      it 'should throw error when required params as invalid and valid releases are sent' do
        put :update, construct_params({ change_id: change.display_id, type: 'itil_changes', id: Time.now.to_i }, { type: Itil::ApiItilConstants::LINK })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('release_display_id', nil, append_msg: 'Either you do not have access to following release or they do not exist.', code: :invalid_value)])
      end
    end
  end
end

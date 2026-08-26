# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Release::ChangesController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

  include GroupHelper
  include RolesHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
  end

  let(:change) { create_change }
  let(:user) { add_test_agent(@account) }
  let(:release) { create_release }

  before(:each) do
    stub_private_api
  end

  def wrap_cname(params)
    { change: params }
  end

  def meta_data(has_next: false)
    { meta: { has_next: has_next } }
  end

  describe '#list' do
    context 'privilege' do
      it 'should not list changes if user does not have view access' do
        custom_role_without_change = create_role({ name: 'restricted change view role', privilege_list: user.abilities - [:view_changes] })
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases' })
        expect(response).to have_http_status(403)
      end
    end

    context 'change' do
      it 'should list changes and verify change pattern' do
        items = []
        30.times do
            items << create_change
        end
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases', filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['changes'].length).to be_eql(30)
        expect(result).to match_json_expression(Change::ChangeBlueprint.render_as_json(items, { view: :association_list, root: :changes }).merge(meta_data(has_next: result['meta']['has_next'])))
      end

      it 'should load associated changes and verify change pattern' do
        items = []
        requesters = []
        new_release = create_release
        30.times do
          change = create_change
          items << change
          requesters << change.requester
          map_itil_records(new_release, change.id, :change, :link)
        end
        get :index, controller_params({ release_id: new_release.display_id, type: 'itil_releases'})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['changes'].length).to be_eql(30)
        items.each do |item|
          item.reload
        end
        expect(result).to match_json_expression(Change::ChangeBlueprint.render_as_json(items, { view: :api_association, root: :changes, unescape_html: true }).merge(UserBlueprint.render_as_json(requesters, { view: :summary, root: :requesters })).merge(meta_data))
      end

      it 'should fail when invalid params are sent' do
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases', invalid_page: 2, filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field, message: 'Unexpected/invalid field in request')])
      end

      it 'should fail when invalid filter params are sent' do
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases', filter: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'archived,list'", code: :invalid_value)])
      end

      it 'should fail when invalid filter per page is sent' do
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases', filter: Itil::ApiItilConstants::LIST, per_page: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT + 1 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT}", code: :invalid_value)])
      end
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_change = create_role({ name: 'restricted change create role', privilege_list: user.abilities - [:edit_changes] })
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not search changes when user does not have edit release access' do
      get :api_search, controller_params({})
      expect(response).to have_http_status(403)
    end

    it 'should not associate changes when user does not have edit release access' do
      put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' })
      expect(response).to have_http_status(403)
    end

    it 'should not dissociate changes when user does not have edit release access' do
      delete :destroy, construct_params({ release_id: release.display_id, type: 'itil_releases', id: change.display_id })
      expect(response).to have_http_status(403)
    end
  end

  describe '#detach' do
    it 'should detach change from a release' do
      map_itil_records(release, change.id, :change, :link)
      delete :destroy, construct_params({ release_id: release.display_id, type: 'itil_releases', id: change.display_id })
      expect(response).to have_http_status(204)
    end

    context '#invalid' do
      it 'should throw error when invalid release is sent' do
        delete :destroy, construct_params({ release_id: Time.now.to_i, type: 'itil_releases', id: change.display_id })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when associated change is not sent to detach' do
        delete :destroy, construct_params({ release_id: release.display_id, type: 'itil_releases', id: change.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'This change is not associated with this release.', code: :invalid_value)])
      end

      it 'should throw error when invalid change is sent for detach' do
        delete :destroy, construct_params({ release_id: release.display_id, type: 'itil_releases', id: Time.now.to_i})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'Either you do not have access to following changes or they do not exist.', code: :invalid_value)])
      end
    end
  end

  describe '#api_search' do
    it 'should verify change association pattern' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      change = create_change(subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([change])
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeBlueprint.render_as_json([change], { view: :api_association, root: :changes }))
    end

    it 'should throw error when invalid params are sent' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      get :api_search, controller_params({ query: subject.first(10) })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('query', :'Unexpected/invalid field in request', code: :invalid_field)])
    end
  end

  describe '#associate' do
    context 'valid' do
      it 'should associate multiple changes and verify change associations pattern' do
        change_two = create_change
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' }, { item_ids: [change.display_id, change_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        change.reload
        change_two.reload
        expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeBlueprint.render_as_json([change, change_two], { view: :api_association, root: :changes }).merge(UserBlueprint.render_as_json([change.requester, change_two.requester], { view: :summary, root: :requesters })))
      end

      it 'should associate the changes when one of them is already associated and the other is not associated yet' do
        change_two = create_change
        release = create_release
        map_itil_records(release, change.id, :change, :link)
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' }, { item_ids: [change.display_id, change_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        change.reload
        change_two.reload
        expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeBlueprint.render_as_json([change_two], { view: :api_association, root: :changes }).merge(UserBlueprint.render_as_json([change_two.requester], { view: :summary, root: :requesters })))
      end

      it 'should fetch right releases for validation' do
        validator = Release::ItilAssociation::Validator.new(items: [release], item_column: :id, current_user: @agent)
        permitted_items = validator.get_permitted_items
        expect(permitted_items.count).to eql(1)
      end

      context 'with itil multi association feature' do

        it 'should associate multiple changes and verify change associations pattern' do
          change_two = create_change
          put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' }, { item_ids: [change.display_id, change_two.display_id] })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          change.reload
          change_two.reload
          expect(JSON.parse(response.body)). to match_json_expression(Change::ChangeBlueprint.render_as_json([change, change_two], { view: :api_association, root: :changes }).merge(UserBlueprint.render_as_json([change.requester, change_two.requester], { view: :summary, root: :requesters })))
        end
      end
    end

    context 'invalid' do
      it 'should throw error when invalid release is sent' do
        put :associate, construct_params({ release_id: Time.now.to_i, type: 'itil_releases' })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when all the changes which are passed are already associated' do
        change_two = create_change
        map_itil_records(release, change_two.id, :change, :link)
        map_itil_records(release, change.id, :change, :link)
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases'  }, { item_ids: [change.display_id, change_two.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'Selected change(s) are already associated with this release', code: :invalid_value)])
      end

      it 'should throw error when required params are not sent' do
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases'  })
        expect(response). to have_http_status(400)
        expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('item_ids', :"This field cannot be empty", code: :missing_field)])
      end

      it 'should throw error when required params are sent as string' do
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases'  }, { item_ids: 'invalid_string' })
        expect(response). to have_http_status(400)
        expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params are sent as integer' do
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases'  }, { item_ids: Time.now.to_i })
        expect(response). to have_http_status(400)
        expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params as invalid and valid changes are sent' do
        invalid_change = Time.now.to_i
        put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases'  }, { item_ids: [invalid_change, change.display_id] })
        expect(response). to have_http_status(400)
        expect(JSON.parse(response.body)['errors']). to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: "Either you do not have access to following changes or they do not exist: #{invalid_change}", code: :invalid_value)])
      end
    end
  end
end

# frozen_string_literal: true
require_relative '../../spec_helper'
module Change
  RSpec.describe ChangeReviewController, type: :controller, v2_controller: true do
    routes { Change::Engine.routes }
    include Itil::ChangeHelper
    include Itil::ReleaseHelper
    include Itil::ApiPlanningFieldsHelper

    def wrap_cname(params)
      { change_review: params }
    end

    before(:each) do
      setup
    end

    before(:each) do
      stub_private_api
    end

    after(:each) do
      stub_public_api
    end

    let(:change) { create_change }

    let(:release) { create_release }

    let(:user) { add_test_agent(@account) }

    describe '#index' do
      it 'should list change review and verify pattern' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to be_eql({})
      end

      it 'should list change review and verify pattern when change review is created' do
        build_change_review(change)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeReviewBlueprint.render_as_json(change.change_review, { view: :private_api, root: :change_review }))
      end

      it 'should verify when invalid change is sent' do
        get :index, controller_params({ change_id: Time.now.to_i, type: 'itil_changes' })
        expect(response).to have_http_status(404)
      end
    end

    describe '#create' do
      context 'valid' do
        it 'should create change review and verify pattern' do
          change.release_id = release.id
          change.save
          post :create, construct_params({ type: 'itil_changes', change_id: change.display_id }, update_param)
          expect(response).to have_http_status(:created)
          expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeReviewBlueprint.render_as_json(change.change_review, { view: :private_api, root: :change_review }))
        end

        it 'should push change update to central' do
          change.release_id = release.id
          change.save
          expect_any_instance_of(Itil::Change).to receive(:push_to_central_v2).once
          post :create, construct_params({ type: 'itil_changes', change_id: change.display_id }, update_param)
          expect(response).to have_http_status(:created)
        end
      end

      context 'invalid' do
        it 'should verify when release is not associated' do
          post :create, construct_params({ type: 'itil_changes', change_id: change.display_id }, update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :"release_not_mapped_to_change", code: :invalid_value)])
        end

        it 'should verify when change review is already associated' do
          change.release_id = release.id
          change.save
          build_change_review(change)
          post :create, construct_params({ type: 'itil_changes', change_id: change.display_id }, update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :"duplicate_value", code: :invalid_value)])
        end
      end
    end

    describe '#update' do
      context 'valid' do
        it 'should update change review and verify pattern' do
          build_change_review(change)
          put :update, construct_params({ type: 'itil_changes', change_id: change.display_id, id: change.change_review.id }, update_param)
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to match_json_expression(Change::ChangeReviewBlueprint.render_as_json(change.reload.change_review, { view: :private_api, root: :change_review }))
        end

        it 'should push change update to central' do
          build_change_review(change)
          expect_any_instance_of(Itil::Change).to receive(:push_to_central_v2).once
          put :update, construct_params({ type: 'itil_changes', change_id: change.display_id, id: change.change_review.id }, update_param)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'invalid' do
        it 'should verify when change review is not associated' do
          put :update, construct_params({ type: 'itil_changes', change_id: change.display_id, id: Time.now.to_i }, update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :"Item not found", code: :invalid_value)])
        end

        it 'should verify when change review is associated but invalid review id sent' do
          build_change_review(change)
          put :update, construct_params({ type: 'itil_changes', change_id: change.display_id, id: Time.now.to_i }, update_param)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :"invalid_change_review", code: :invalid_value)])
        end
      end
    end

    describe '#delete' do
      context 'valid' do
        it 'shoule destroy change review and verify status' do
          build_change_review(change)
          delete :destroy, construct_params({ change_id: change.display_id, id: change.change_review.id, type: 'itil_changes' })
          expect(response).to have_http_status(204)
          expect(change.reload.change_review).to be_nil
        end
      end

      context 'invalid' do
        it 'should verify when change review is not associated' do
          delete :destroy, construct_params({ change_id: change.display_id, id: Time.now.to_i, type: 'itil_changes' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :"Item not found", code: :invalid_value)])
        end

        it 'should verify when invalid change is sent' do
          delete :destroy, construct_params({ change_id: Time.now.to_i, id: Time.now.to_i, type: 'itil_changes' })
          expect(response).to have_http_status(404)
        end
      end
    end

    describe '#privilege' do
      context 'when user is not having access' do
        before(:each) do
          custom_role_without_change = create_role({ name: 'restricted change create role', privilege_list: user.abilities - [:view_changes, :edit_changes] } )
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end

        it 'should not list change review when user is not having view change access' do
          get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
          expect(response).to have_http_status(403)
        end

        it 'should not create change review when user is not having edit change access' do
          post :create, construct_params({ type: 'itil_changes', change_id: change.display_id }, update_param)
          expect(response).to have_http_status(403)
        end

        it 'should not update change review when user is not having edit change access' do
          put :update, construct_params({ type: 'itil_changes', change_id: change.display_id, id: Time.now.to_i }, update_param)
          expect(response).to have_http_status(403)
        end

        it 'should not destroy change review when user is not having edit change access' do
          delete :destroy, construct_params({ change_id: change.display_id, id: :change_review, type: 'itil_changes' })
          expect(response).to have_http_status(403)
        end
      end
    end
  end
end

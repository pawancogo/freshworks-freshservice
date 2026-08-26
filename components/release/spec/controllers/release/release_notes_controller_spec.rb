# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Release::ReleaseNotesController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

  include PCRNoteTestHelper
  include Itil::ReleaseHelper
  include NoteTestHelper

  let(:release) { create_release }

  let(:user) { add_test_agent(@account) }

  def wrap_cname(params)
    { release_note: params }
  end

  before(:each) do
    setup
  end

  def note
    @note ||= create_release_note(user_id: @agent.id, release_id: release.id)
  end

  def mock_admin_user
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
  end

  def error_object_json(field, message, code = 'invalid_date_params')
    {
      field: field,
      message: message,
      code: code
    }
  end

  def create_body
    "<div>#{Faker::Lorem.paragraph}</div>"
  end

  def create_note_params
    { notify_emails: [Faker::Internet.email], body: create_body }
  end

  def costruct_private_create_note_param(obj, is_private = false)
    construct_params(create_note_params.merge({ private: is_private, release_id: obj.display_id, type: 'itil_releases' }))[:params]
  end

  def costruct_create_note_param(obj)
    construct_params(create_note_params.merge({ release_id: obj.display_id, type: 'itil_releases' }))[:params]
  end

  describe '#create' do
    it_behaves_like 'api_note_create', module_name: :release

    context 'private api' do
      before(:each) do
        stub_private_api
      end

      before(:each) do
        allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      end

      it 'should create note' do
        params = create_note_params
        post :create, construct_params(params.merge({ release_id: release.display_id, type: 'itil_releases' }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['body']).to eq(params[:body])
      end

      it 'should not create note when appropriate permissions are missing' do
        stub_private_api
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        [:view_releases, :manage_releases, :edit_releases, :create_releases].each do |permission|
          allow_any_instance_of(User).to receive(:privilege?).with(permission, anything, anything).and_return(false)
        end
        params = create_note_params
        post :create, construct_params(params.merge({ release_id: release.display_id, type: 'itil_releases' }))
        assert_response(403)
      end

      context 'invalid' do
        it 'should not create note when invalid flag (private) is sent in payload' do
          api_params = { private: false, release_id: release.display_id, type: 'itil_releases' }
          post :create, construct_params(create_note_params.merge(api_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

          error_pattern = [
            bad_request_error_pattern(
              'private',
              nil,
              append_msg: 'Unexpected/invalid field in request',
              code: :invalid_field
            )
          ]
          expect(JSON.parse(response.body)['errors']).to match_json_expression(error_pattern)
        end
      end
    end
  end

  describe '#index' do
    context 'private' do
      it 'should list notes' do
        stub_private_api
        params = create_note_params
        create_release_note({ user_id: @agent.id, release_id: release.id }.merge(params))
        create_release_note({ user_id: @agent.id, release_id: release.id }.merge(params))
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: release.notes))
      end

      it 'should not list notes when appropriate permissions are missing' do
        stub_private_api
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        [:view_releases, :manage_releases, :edit_releases].each do |permission|
          allow_any_instance_of(User).to receive(:privilege?).with(permission, anything, anything).and_return(false)
        end
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases' })
        assert_response(403)
      end
    end

    context 'public' do
      it 'should list notes' do
        params = create_note_params
        create_release_note({ user_id: @agent.id, release_id: release.id }.merge(params))
        create_release_note({ user_id: @agent.id, release_id: release.id }.merge(params))
        get :index, controller_params({ release_id: release.display_id, type: 'itil_releases' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: release.notes))
      end
    end

    it 'should not list notes when appropriate permissions are missing' do
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      [:view_releases, :manage_releases, :edit_releases].each do |permission|
        allow_any_instance_of(User).to receive(:privilege?).with(permission, anything, anything).and_return(false)
      end
      get :index, controller_params({ release_id: release.display_id, type: 'itil_releases' })
      assert_response(403)
    end
  end

  describe '#update' do
    context 'private' do
      it 'should successfully update note' do
        stub_private_api
        new_body = create_body
        request_params = {id: note.id, release_id: release.display_id, type: 'itil_releases'}
        put :update, controller_params(wrap_cname({ body: new_body }).merge(request_params), false)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['body']).to eq(new_body)
      end

      it 'should not update note when appropriate permissions are missing' do
        stub_private_api
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        [:manage_releases, :edit_releases].each do |permission|
          allow_any_instance_of(User).to receive(:privilege?).with(permission, anything, anything).and_return(false)
        end
        new_body = create_body
        request_params = {id: note.id, release_id: release.display_id, type: 'itil_releases'}
        put :update, controller_params(wrap_cname({ body: new_body }).merge(request_params), false)
        assert_response(403)
      end
    end

    context 'public' do
      it 'should successfully update note' do
        new_body = create_body
        request_params = {id: note.id, release_id: release.display_id, type: 'itil_releases'}
        put :update, controller_params(wrap_cname({ body: new_body }).merge(request_params), false)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['body']).to eq(new_body)
      end

      it 'should not update note when appropriate permissions are missing' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        [:manage_releases, :edit_releases].each do |permission|
          allow_any_instance_of(User).to receive(:privilege?).with(permission, anything, anything).and_return(false)
        end
        new_body = create_body
        request_params = {id: note.id, release_id: release.display_id, type: 'itil_releases'}
        put :update, controller_params(wrap_cname({ body: new_body }).merge(request_params), false)
        assert_response(403)
      end
    end
  end
end

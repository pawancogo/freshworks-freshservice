# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::ChangeNotesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include PCRNoteTestHelper
  include Itil::ChangeHelper
  include NoteTestHelper
  include ::WorkspacesHelper

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  def wrap_cname(params)
    { change_note: params }
  end

  before(:each) do
    setup
  end

  def note
    @note ||= create_change_note(user_id: @agent.id, change_id: create_change.id)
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

  def create_note_params
    body = Faker::Lorem.paragraph
    notify_emails = [Faker::Internet.email]
    { notify_emails: notify_emails, body: body }
  end

  def costruct_private_create_note_param(obj, is_private = false)
    construct_params(create_note_params.merge({ private: is_private, change_id: obj.display_id, type: 'itil_changes' }))[:params]
  end

  def costruct_create_note_param(obj)
    construct_params(create_note_params.merge({ change_id: obj.display_id, type: 'itil_changes' }))[:params]
  end

  describe '#create' do
    it_behaves_like 'api_note_create', module_name: :change

    context 'backdated change notes' do
      it 'should create for admin user' do
        mock_admin_user
        params = create_note_params.merge(created_at: change.created_at, updated_at: change.created_at)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['note']['created_at'].to_time).to eq(change.created_at)
        expect(result['note']['updated_at'].to_time).to eq(change.created_at)
      end

      it 'should not create for admin user with created_at greater than updated_at' do
        mock_admin_user
        allow_any_instance_of(Itil::Change).to receive(:created_at).and_return(Time.zone.now - 1.year)
        params = create_note_params.merge(created_at: change.created_at + 5.days, updated_at: change.created_at + 2.days)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_updated_at))
      end

      it 'should not create for admin user with any field greater than current time' do
        mock_admin_user
        params = create_note_params.merge(created_at: change.created_at + 2.days, updated_at: change.created_at + 2.days)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :not_gt_current_time))
        expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :not_gt_current_time))
      end

      it 'should not create for admin user with created_at invalid' do
        mock_admin_user
        params = create_note_params.merge(created_at: 'asda', updated_at: change.created_at + 2.seconds)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_date_params))
      end

      it 'should not create for admin user with updated_at invalid' do
        mock_admin_user
        params = create_note_params.merge(created_at: change.created_at + 2.seconds, updated_at: 'asda')
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_date_params))
      end

      it 'should create for admin user when updated_at is given without created_at' do
        mock_admin_user
        allow_any_instance_of(Itil::Change).to receive(:created_at).and_return(Time.zone.now - 1.year)
        params = create_note_params.merge(updated_at: change.created_at + 2.seconds)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['note']['created_at']).to eq((change.created_at + 2.seconds).utc.iso8601)
        expect(result['note']['updated_at']).to eq((change.created_at + 2.seconds).utc.iso8601)
      end

      it 'show not create for non-admin users' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
        params = create_note_params.merge(created_at: change.created_at + 2.seconds, updated_at: change.created_at + 2.seconds)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_field, 'invalid_field'))
        expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :invalid_field, 'invalid_field'))
      end

      it 'should not create for admin user if created_at is less than change creation time' do
        mock_admin_user
        params = create_note_params.merge(created_at: change.created_at - 2.days, updated_at: change.created_at)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :note_created_at_lt_change_created_at, 'invalid_value'))
      end

      it 'should not create for admin user if updated_at is less than change creation time' do
        mock_admin_user
        params = create_note_params.merge(created_at: change.created_at, updated_at: change.created_at - 2.days)
        post :create, construct_params(params.merge({ change_id: change.display_id, type: 'itil_changes' }))
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :note_updated_at_lt_change_created_at, 'invalid_value'))
      end
    end

    context 'private api' do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      before(:each) do
        allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
        allow_any_instance_of(Account).to(receive(:features_included?).with(:request_for_change).and_return(true))
      end

      it 'should create note with private' do
        params = create_note_params
        post :create, construct_params(params.merge({ private: true, change_id: change.display_id, type: 'itil_changes' }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['private']).to be_truthy
      end

      it 'should create note with public' do
        params = create_note_params
        post :create, construct_params(params.merge({ private: false, change_id: change.display_id, type: 'itil_changes' }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['private']).to be_falsey
      end

      context 'invalid' do
        it 'should veriy create note when invalid private value is passed' do
          params = create_note_params
          post :create, construct_params(params.merge({ private: 'true', change_id: change.display_id, type: 'itil_changes' }))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('private', nil, append_msg: 'The value provided is of type String.It should be of type Boolean', code: :datatype_mismatch)])
        end

        it 'should note create note with public when feature is not present' do
          params = create_note_params
          allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
          allow_any_instance_of(Account).to(receive(:features_included?).with(:request_for_change).and_return(false))
          post :create, construct_params(params.merge({ private: false, change_id: change.display_id, type: 'itil_changes' }))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('private', nil, append_msg: 'Unexpected/invalid field in request', code: :invalid_field)])
        end
      end
    end
  end

  describe '#index' do
    context 'private' do
      it 'should list notes' do
        stub_private_api
        create_change_note(user_id: @agent.id, change_id: change.id)
        create_change_note(user_id: @agent.id, change_id: change.id)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: change.notes))
      end
    end

    context 'public' do
      it 'should list notes' do
        create_change_note(user_id: @agent.id, change_id: change.id)
        create_change_note(user_id: @agent.id, change_id: change.id)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: change.notes))
      end
    end
  end
end

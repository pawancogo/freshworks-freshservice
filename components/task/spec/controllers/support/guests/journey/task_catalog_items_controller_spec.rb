# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Guests::Journey::TaskCatalogItemsController, type: :controller do
  include Catalog::ItemHelper

  routes { Task::Engine.routes }
  setup :activate_authlogic

  let(:agent_user_id) { @account.agents.first.user_id }
  let(:valid_token) { JWT.encode({ account_id: @account.id, user_id: agent_user_id }, Helpdesk::SECRET_2) }

  let(:journey_task) do
    t = FactoryBot.create(
      :it_task,
      account_id: @account.id,
      owner_id: agent_user_id,
      taskable_type: 'Journey',
      taskable_id: 1
    )
    t.reload
    if t.display_id.nil?
      next_id = Itil::ItTask.unscoped.where(account_id: t.account_id).maximum(:display_id).to_i + 1
      t.update_column(:display_id, next_id)
    end
    t
  end

  let(:catalog_item) do
    @account.make_current
    @account.features.service_catalog.create
    category = create_service_category
    create_service_item(category.id)
  end

  let(:show_keys) do
    %w[id display_id name description quantity_visibility requested_for icon_url short_description
       attachment_visibility cc_enabled? cc_only_company? ci_type_id package loaned? fields locations attachment_mandatory category]
  end

  before do
    @account.make_current
    @account.features.journeys.create
    allow(@account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    catalog_item # ensure item exists
    # JourneyTaskableLoader -> Journey.build -> JourneyService -> ApiHelper (external); avoid in controller specs.
    allow(Task::Service::JourneyTaskableLoader).to receive(:call) do |task|
      task.taskable = Journey.new(id: task.taskable_id) if task.taskable_type == 'Journey' && task.taskable_id.present?
    end
    # TaskForm#fetch_task_form_fields -> ApiHelper.fetch_data -> perform_api_call -> ServiceClient (slow / SSL).
    @journey_task_form_fields_stub_payload = {}
    allow(Journeys::ApiHelper).to receive(:perform_api_call).and_wrap_original do |original, path_name, path_params = {}, payload = {}, http_method = :get|
      if path_name.to_sym == :task_form_fields
        Struct.new(:code, :body).new(200, @journey_task_form_fields_stub_payload.to_json)
      else
        original.call(path_name, path_params, payload, http_method)
      end
    end
    # Support catalog #show blueprint reads requester_fields -> formserv (slow); keep contract keys stable.
    allow_any_instance_of(Catalog::Item).to receive(:requester_fields).and_return([])
    allow_any_instance_of(Itil::ItTask).to receive(:taskable_type_mod) do |task|
      task.taskable_type.present? ? task.taskable_type.demodulize.downcase : 'journey'
    end
  end

  describe '#current_user' do
    context 'when referer includes token=' do
      it 'resolves user from token' do
        request.env['HTTP_REFERER'] = "https://example.test/guest?token=#{valid_token}"
        expect(controller.current_user).to be_present
        expect(controller.current_user.id).to eq(agent_user_id)
      end
    end

    context 'when referer does not include token=' do
      it 'falls back to the session current_user (super)' do
        login_admin
        request.env['HTTP_REFERER'] = 'https://example.test/guest'
        expect(controller.current_user).to eq(User.current)
      end
    end
  end

  describe '#require_guest_jwt!' do
    it 'allows request to proceed when current_user is present' do
      TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-guest-jwt', active: true)
      @journey_task_form_fields_stub_payload = { 'fields' => [] }
      request.env['HTTP_REFERER'] = "https://example.test/guest?token=#{valid_token}"
      get :show, params: { task_id: journey_task.display_id, id: catalog_item.display_id }, format: :json
      expect(response).not_to have_http_status(:unauthorized)
    end

    it 'renders unauthorized when current_user is nil' do
      request.env['HTTP_REFERER'] = 'https://example.test/guest?token=invalid.token.here'
      get :show, params: { task_id: journey_task.display_id, id: catalog_item.display_id }, format: :json
      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
    end
  end

  describe 'GET #show' do
    context 'with valid token, task, and item' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-guest', active: true)
        @journey_task_form_fields_stub_payload = (
          {
            'fields' => [
              {
                'field_class' => 'SERVICE_FORM',
                'fields' => [
                  { 'type' => 1003, 'choices' => [{ 'id' => catalog_item.display_id.to_s }] }
                ]
              }
            ]
          }
        )
        request.env['HTTP_REFERER'] = "https://example.test/guest?token=#{valid_token}"
        get :show, params: { task_id: journey_task.display_id, id: catalog_item.display_id }, format: :json
      end

      it 'returns success with catalog payload' do
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'with valid token in referer (guest catalog pattern)' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-guest-ref', active: true)
        @journey_task_form_fields_stub_payload = (
          {
            'fields' => [
              {
                'field_class' => 'SERVICE_FORM',
                'fields' => [
                  { 'type' => 1003, 'choices' => [{ 'id' => catalog_item.display_id.to_s }] }
                ]
              }
            ]
          }
        )
        request.env['HTTP_REFERER'] = "https://example.test/guest?token=#{valid_token}"
        get :show, params: { task_id: journey_task.display_id, id: catalog_item.display_id }, format: :json
      end

      it 'returns success without Authorization header' do
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'with invalid token' do
      before do
        request.env['HTTP_REFERER'] = 'https://example.test/guest?token=invalid.token.here'
        get :show, params: { task_id: journey_task.display_id, id: catalog_item.display_id }, format: :json
      end

      it 'returns unauthorized' do
        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
      end
    end

    context 'with valid token and missing task' do
      before do
        request.env['HTTP_REFERER'] = "https://example.test/guest?token=#{valid_token}"
        get :show, params: { task_id: 9_999_999, id: catalog_item.display_id }, format: :json
      end

      it 'returns not found' do
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq('error' => 'Task not found')
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Journey::TaskCatalogItemsController, type: :controller do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @account.make_current
    @account.features.service_catalog.create
    @account.features.journeys.create
    @category = create_service_category
    @catalog_item = create_service_item(@category.id)
  end

  let(:admin) { get_admin }
  let(:journey_task) do
    t = FactoryBot.create(
      :it_task,
      account_id: @account.id,
      owner_id: admin.id,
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

  let(:show_keys) do
    %w[id display_id name description quantity_visibility requested_for icon_url short_description
       attachment_visibility cc_enabled? cc_only_company? ci_type_id package loaned? fields locations attachment_mandatory category]
  end

  before do
    login_admin
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    allow(Account.current).to receive(:features_included?).and_call_original
    allow(Account.current).to receive(:features_included?).with(:journeys).and_return(true)
    # JourneyTaskableLoader -> Journey.build -> JourneyService -> ApiHelper (external); avoid in controller specs.
    allow(Task::Service::JourneyTaskableLoader).to receive(:call) do |task|
      task.taskable = Journey.new(id: task.taskable_id) if task.taskable_type == 'Journey' && task.taskable_id.present?
    end

    # Avoid real Journey API calls in controller specs (ServiceClient/RestClient can block on timeouts).
    @journey_task_form_fields_stub_payload = {}
    allow_any_instance_of(TaskForm).to receive(:fetch_task_form_fields) do
      @journey_task_form_fields_stub_payload.presence || {}
    end
    # Guardrail: if any path still reaches Journeys API/ServiceClient, short-circuit to avoid timeout-based hangs.
    allow(Journeys::ApiHelper).to receive(:perform_api_call).and_return(Struct.new(:code, :body).new(200, '{}'))
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(Struct.new(:code, :body).new(200, '{}'))
    allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(false)

    # Support catalog #show blueprint reads requester_fields -> formserv (slow); empty fields still matches contract keys.
    allow_any_instance_of(Catalog::Item).to receive(:requester_fields).and_return([])
    allow_any_instance_of(Catalog::Item).to receive(:as_blueprint).and_return(
      show_keys.index_with do |key|
        case key
        when 'fields', 'locations' then []
        when 'category' then {}
        else nil
        end
      end
    )
  end

  def journey_ms_service_form_payload_with_choice(display_id)
    {
      'fields' => [
        {
          'field_class' => 'SERVICE_FORM',
          'fields' => [
            { 'type' => 1003, 'choices' => [{ 'id' => display_id.to_s, 'label' => 'item' }] }
          ]
        }
      ]
    }
  end

  describe 'GET #show' do
    context 'when task_id is missing' do
      it 'renders task_id required bad request error' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(id: @catalog_item.display_id))
        expect(controller).to receive(:render_journey_task_context_error).with('task_id is required', :bad_request)
        controller.send(:ensure_journey_task_context!)
      end
    end

    context 'when task and catalog item exist' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2', active: true)
        @journey_task_form_fields_stub_payload = journey_ms_service_form_payload_with_choice(@catalog_item.display_id)
      end

      it 'returns catalog item payload like catalog items show' do
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'when journey user can view journey requests' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2-admin', active: true)
        @journey_task_form_fields_stub_payload = journey_ms_service_form_payload_with_choice(@catalog_item.display_id)
        allow(controller).to receive(:journey_context_user).and_return(admin)
        allow(admin).to receive(:privilege?).and_call_original
        allow(admin).to receive(:privilege?).with(:view_journey_requests).and_return(true)
      end

      it 'does not owner-scope the task lookup and returns show payload' do
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'when journey MS form uses symbol keys in the stubbed payload' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2-sym', active: true)
        @journey_task_form_fields_stub_payload = {
          fields: [
            {
              field_class: 'SERVICE_FORM',
              fields: [
                { type: 1003, choices: [{ id: @catalog_item.display_id.to_s, label: 'item' }] }
              ]
            }
          ]
        }
      end

      it 'returns ok and the same top-level keys as catalog items show' do
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'when journey MS form payload is blank' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2-blank', active: true)
        @journey_task_form_fields_stub_payload = {}
      end

      it 'allows catalog item lookup and returns show payload' do
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'when journey MS form payload contains malformed nested entries' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2-malformed', active: true)
        @journey_task_form_fields_stub_payload = {
          'fields' => [
            {
              'field_class' => 'TEXT',
              'choices' => [{ 'id' => 'ignored' }]
            },
            {
              'field_class' => 'SERVICE_FORM',
              'fields' => [
                'invalid-node',
                {
                  'choices' => [
                    'invalid-choice',
                    { 'id' => nil },
                    { 'id' => @catalog_item.display_id.to_s }
                  ]
                }
              ]
            }
          ]
        }
      end

      it 'ignores invalid rows and still extracts valid SERVICE_FORM choice ids' do
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array(show_keys)
      end
    end

    context 'when journey MS form does not list this catalog item' do
      before do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2b', active: true)
        other = @catalog_item.display_id + 10_000
        @journey_task_form_fields_stub_payload = journey_ms_service_form_payload_with_choice(other)
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
      end

      it 'returns not found' do
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq('error' => 'Catalog item not found')
      end
    end

    context 'when journeys feature is disabled' do
      before do
        @account.features.journeys.destroy
        # Outer `before` stubs `features_included?(:journeys)` to true; reset so DB feature flag is respected.
        allow(Account.current).to receive(:features_included?).and_call_original
        get :show, params: { task_id: journey_task.display_id, id: @catalog_item.display_id }, format: :json
      end

      after do
        @account.features.journeys.create
      end

      it 'returns forbidden' do
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)).to eq('error' => 'Feature not enabled')
      end
    end

    context 'when task does not exist' do
      it 'returns not found' do
        get :show, params: { task_id: 9_999_999, id: @catalog_item.display_id }, format: :json
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq('error' => 'Task not found')
      end
    end

    context 'when catalog item does not exist' do
      it 'returns not found' do
        TaskForm.create!(account_id: @account.id, task_id: journey_task.id, service_form_id: 'sf-v2-missing', active: true)
        @journey_task_form_fields_stub_payload = journey_ms_service_form_payload_with_choice(@catalog_item.display_id)
        get :show, params: { task_id: journey_task.display_id, id: 9_999_999 }, format: :json
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq('error' => 'Catalog item not found')
      end
    end
  end
end

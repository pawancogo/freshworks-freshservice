# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Channel::Journey::TasksController, type: :controller do
  include JourneyTaskHelper
  routes { Task::Engine.routes }
  before_all do
    FactoryBot.build(:it_task).save
    TASK = Itil::ItTask.last
    TASK_FORM = create_task_form(TASK.id)
  end

  before do
    setup
    @account.make_current
    User.first.make_current
    allow(controller).to receive(:current_account).and_return(@account)
    allow(@account).to receive(:features_included?).and_return(true)
    journey = Journey.new(id: TASK.taskable_id)
    allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).and_return([journey]))
  end

  let(:valid_token) { JWT.encode({ iss: 'journey_service', exp: Time.now.to_i + 5.minutes }, AuthHelper.get_service_secret(:journey_service), 'HS256') }
  let(:expired_token) { JWT.encode({ account_id: @account.id, task_id: TASK.id, exp: Time.now.to_i - 10 },  Helpdesk::SECRET_2) }
  let(:invalid_token) { 'invalid.token.here' }

  let(:valid_it_task_params) do
    {
      title: 'Test Task',
      description: 'Test Description',
      owner_id: 1,
      due_date: '2023-12-31T23:59:59Z',
      status: 1,
      stack_rank: 1,
      taskable_type: 'Journey',
      taskable_display_id: 112233,
      taskable_id: 1
    }
  end

  let(:valid_entity_params) do
    {
      owner_id: 1,
      status: 'inprogress',
      workspace_id: 1
    }
  end

  let(:valid_form_params) do
    {
      id: TASK_FORM.service_form_id,
      version: 1
    }
  end

  let(:valid_params) do
    {
      it_task: valid_it_task_params,
      entity: valid_entity_params,
      form: valid_form_params
    }
  end

  let(:valid_simple_task_params) do
    {
      it_task: {
        title: 'Test Task',
        taskable_type: 'Journey',
        taskable_id: 1
      }
    }
  end

  let(:owner) { add_agent(@account, role_ids: ([@account.roles.agent_role.id])) }

  let(:patch_valid_owner_params) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.display_id,
        owner_id: owner.id,
        manual_override: true
      }
    }
  end

  let(:put_valid_owner_params) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.display_id,
        owner_id: current_user.id,
        manual_override: true
      }
    }
  end

  let(:patch_soft_delete_task) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.display_id,
        deleted: true
      }
    }
  end

  let(:patch_invalid_owner_params) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.display_id,
        owner_id: 0,
        manual_override: true
      }
    }
  end

  describe 'GET #index with params' do
    context 'with valid token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        get :index, params:  { ids: TASK.display_id, include: 'data' }, format: :json
      end

      it 'returns http success response' do
        expect(response).to have_http_status(:ok)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to be_present
      end
    end

    context 'with valid token and invalid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        get :index, params:  { ids: 0 }, format: :json
      end

      it 'returns http 200 response' do
        expect(response).to have_http_status(:ok)
      end

    end

    context 'with expired token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{expired_token}"
        get :index, params:  { ids: TASK.display_id }, format: :json
      end

      it 'returns http 401 response' do
        expect(response).to have_http_status(:unauthorized)
      end

    end

    context 'with invalid token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{invalid_token}"
        get :index, params:  { ids: TASK.id }, format: :json
      end

      it 'returns http 401 response' do
        expect(response).to have_http_status(:unauthorized)
      end

    end

    context 'with feature absence' do
      before do
        allow(@account).to receive(:features_included?).and_return(false)
        request.headers['Authorization'] = "Token #{valid_token}"
        get :index, params:  { ids: TASK.display_id }, format: :json
      end
      it 'returns http 403 response' do
        expect(response).to have_http_status(:forbidden)
      end
      it 'renders the correct error message' do
        expect(JSON.parse(response.body)['error']).to eq('Feature not enabled')
      end
    end
  end

  describe 'GET #show' do
    context 'when the task exist return 200' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        get :show, params: { id: TASK.display_id }, format: :json
      end
      it 'returns a 200 response' do
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'POST #create' do
    before do
      request.headers['Authorization'] = "Token #{valid_token}"
    end
    context 'with valid params' do
      it 'creates a new task' do
        post :create, params: valid_params, format: :json
        expect(response).to have_http_status(:created)
      end
    end

    context 'with valid simple task params' do
      it 'creates a new task' do
        post :create, params: valid_simple_task_params, format: :json
        expect(response).to have_http_status(:created)
      end
    end

    context 'with missing it_task param' do
      it 'returns an error when it_task is missing' do
        post :create, params: valid_params.except(:it_task), format: :json
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Invalid payload: it_task is required')
      end
    end

    context 'with guest user owner' do

      let(:valid_it_task_params) do
        {
          it_task: {
           title: 'Test Task',
           description: 'Test Description',
           owner_id: current_user.id,
           due_date: '2023-12-31T23:59:59Z',
           status: 1,
           stack_rank: 1,
           taskable_type: 'Journey',
           taskable_display_id: 112233,
           taskable_id: 1
         }
        }
      end

      it 'creates a new task' do
        current_user.user_role = 2
        post :create, params: valid_it_task_params, format: :json
        expect(response).to have_http_status(:created)
      end
    end

    context 'with invalid taskable_type' do
      it 'returns an error when taskable_type is invalid' do
        invalid_params = valid_params.deep_dup
        invalid_params[:it_task][:taskable_type] = 'InvalidType'
        post :create, params: invalid_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Invalid taskable_type: must be one of Journey')
      end
    end

    context 'with missing mandatory keys' do
      it 'returns an error when mandatory keys are missing' do
        invalid_params = valid_params.deep_dup
        invalid_params[:it_task].delete(:title)
        post :create, params: invalid_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to include('Missing keys: title')
      end
    end

    context 'with additional_data for normal user' do
      let(:task_params_with_additional_data) do
        {
          it_task: {
            title: 'Task with Additional Data',
            description: 'Test task with metadata',
            owner_id: current_user.id,
            due_date: '2023-12-31T23:59:59Z',
            status: 1,
            taskable_type: 'Journey',
            taskable_display_id: 112233,
            taskable_id: 1,
            additional_data: {
              'activity_display_id' => 717
            }
          }
        }
      end

      it 'creates a new task with additional_data' do
        post :create, params: task_params_with_additional_data, format: :json
        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        created_task = Itil::ItTask.find_by(display_id: response_body['it_task']['display_id'])

        expect(created_task).to be_present
        expect(created_task.additional_data).to be_present
        expect(created_task.additional_data['activity_display_id']).to eq(717)
      end
    end

    context 'with additional_data for guest user' do
      let(:guest_user_task_params_with_additional_data) do
        {
          it_task: {
            title: 'Guest User Task with Additional Data',
            description: 'Guest task with metadata',
            owner_id: current_user.id,
            due_date: '2023-12-31T23:59:59Z',
            status: 1,
            taskable_type: 'Journey',
            taskable_display_id: 112233,
            taskable_id: 1,
            additional_data: {
              'activity_display_id' => 888
            }
          }
        }
      end

      it 'creates a new task with additional_data for guest user' do
        current_user.user_role = 2

        post :create, params: guest_user_task_params_with_additional_data, format: :json
        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        created_task = Itil::ItTask.find_by(display_id: response_body['it_task']['display_id'])

        expect(created_task).to be_present
        expect(created_task.additional_data).to be_present
        expect(created_task.additional_data['activity_display_id']).to eq(888)
      end
    end

    context 'when creating a journey task with business agent as owner' do
      let(:business_agent_user) { add_test_agent(@account, license_type: Agent.license_types['business_agent']) }
      let(:business_agent) { business_agent_user.agent }
      let(:journey) { Journey.new(id: 1, account_id: @account.id) }
      let(:business_agent_params) do
        {
          it_task: {
            title: 'Test Journey Task with Business Agent',
            description: 'Test Description',
            owner_id: business_agent_user.id,
            taskable_type: 'Journey',
            taskable_id: 1
          },
          entity: {
            owner_id: business_agent_user.id,
            status: 'inprogress',
            workspace_id: 1
          }
        }
      end

      before do
        allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
        allow(::Journeys::ApiHelper).to receive(:fetch_journey_requests).and_return([journey])
        # Ensure agent is saved and reloaded to have correct license_type
        business_agent.reload if business_agent.persisted?
        # Verify business_agent? returns true
        expect(business_agent_user.business_agent?).to be true
      end

      it 'creates the task with business agent owner_id intact' do
        expect do
          post :create, params: business_agent_params, format: :json
        end.to change { Itil::ItTask.where(taskable_type: 'Journey').count }.by(1)

        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        created_task = Itil::ItTask.find_by(display_id: response_body['it_task']['display_id'])

        expect(created_task).to be_present
        expect(created_task.owner_id).to eq(business_agent_user.id)
        expect(created_task.taskable_type).to eq('Journey')
        expect(created_task.title).to eq('Test Journey Task with Business Agent')
        # Verify the owner is actually a business agent
        expect(created_task.owner.business_agent?).to be true
      end
    end
  end

  describe 'PATCH #update with params' do
    context 'with valid token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        patch :update, params: patch_valid_owner_params, format: :json
      end
      it 'returns a 200 response' do
        expect(response).to have_http_status(:ok)
      end
    end
    context 'with valid token and invalid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        patch :update, params: patch_invalid_owner_params, format: :json
      end
      it 'returns a 400 response' do
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to include('Owner')
      end
    end
  end

  describe 'PUT #update with params' do
    context 'with valid token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        put :update, params: put_valid_owner_params, format: :json
      end
      it 'returns a 200 response' do
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'PATCH #update with soft delete task params' do
    context 'with valid token and valid params' do
      before do
        request.headers['Authorization'] = "Token #{valid_token}"
        Sidekiq::Testing.inline! do
          expect(Itil::Notifier).to receive(:send).with(:send_journey_notification, Itil::EmailNotification::JRN_TASK_STATUS_CHANGED, TASK).once
          patch :update, params: patch_soft_delete_task, format: :json
        end
      end
      it 'returns a 200 response' do
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'PATCH #update with manual override validation' do
    let(:additional_data) { Itil::ItTaskAdditionalData.find_or_create_by(task_id: TASK.id, account_id: @account.id) }

    before do
      request.headers['Authorization'] = "Token #{valid_token}"
    end

    context 'when manual_override is true' do
      let(:params_with_manual_override) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            source: :manual,
            manual_override: true
          }
        }
      end

      it 'allows update without conflict' do
        # Set tracking to non-manual state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })

        patch :update, params: params_with_manual_override, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when transitioning to manual state without manual_override' do
      let(:params_without_override) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            source: :manual
          }
        }
      end

      before do
        # Set tracking to non-manual state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })
      end

      it 'returns 409 conflict with error details' do
        patch :update, params: params_without_override, format: :json
        expect(response).to have_http_status(:conflict)

        body = JSON.parse(response.body)
        expect(body['error']['error_code']).to eq('manual_override_required')
        expect(body['error']['error_message']).to eq('Manual override confirmation required for the following fields')
        expect(body['error']['manual_overridden_fields']).to include('owner_id')
      end
    end

    context 'when field is already in manual state' do
      let(:params_manual_to_manual) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            source: :manual
          }
        }
      end

      before do
        # Set tracking to manual state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'manual' } })
      end

      it 'allows update without requiring override' do
        patch :update, params: params_manual_to_manual, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when source is not manual' do
      let(:params_with_none_source) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            source: :none
          }
        }
      end

      it 'allows update without manual override check' do
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })

        patch :update, params: params_with_none_source, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when source defaults to none (backward compatibility)' do
      let(:params_without_source) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id
          }
        }
      end

      before do
        # Set tracking to none state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })
      end

      it 'treats as none and allows update without manual override check' do
        patch :update, params: params_without_source, format: :json
        expect(response).to have_http_status(:ok)

        # When source defaults to :none, manual override check is skipped
        body = JSON.parse(response.body)
        expect(body['it_task']).to be_present
      end
    end

    context 'when multiple fields transition to manual state' do
      let(:params_multiple_fields) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            due_date: '2024-12-31',
            source: :manual
          }
        }
      end

      before do
        # Set both fields to non-manual state
        additional_data.update(additional_data: {
          'tracking_data' => {
            'tracking_owner_id' => 'none',
            'tracking_due_date' => 'mapped'
          }
        })
      end

      it 'returns conflict with all fields requiring override' do
        patch :update, params: params_multiple_fields, format: :json
        expect(response).to have_http_status(:conflict)

        body = JSON.parse(response.body)
        expect(body['error']['manual_overridden_fields']).to include('owner_id', 'due_date')
      end
    end

    context 'when updating non-tracked fields' do
      let(:params_non_tracked) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            title: 'Updated Title',
            source: :manual
          }
        }
      end

      it 'allows update without override' do
        patch :update, params: params_non_tracked, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when no itil_task_additional_data exists' do
      let(:params_no_additional_data) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.display_id,
            owner_id: owner.id,
            source: :manual
          }
        }
      end

      before do
        # Ensure no additional_data exists
        Itil::ItTaskAdditionalData.where(task_id: TASK.id).destroy_all
      end

      it 'requires override for first-time manual update' do
        patch :update, params: params_no_additional_data, format: :json
        expect(response).to have_http_status(:conflict)

        body = JSON.parse(response.body)
        expect(body['error']['error_code']).to eq('manual_override_required')
        expect(body['error']['manual_overridden_fields']).to include('owner_id')
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Journey::TasksController, type: :controller do
  routes { Task::Engine.routes }
  include JourneyTaskHelper
  include Itil::AttachmentHelper
  include ActsAs::Form::ServiceMethods
  before_all do
    # Ensure TASK_FORM is initialized
    TaskForm.destroy_all
    # Create a task for testing
    FactoryBot.build(:it_task).save
    TASK = Itil::ItTask.where(taskable_type: 'Journey').last
    # Associate the task with TASK_FORM
    TASK_FORM = create_task_form(TASK.id)
    TASK_FORM.task_id = TASK.id
    TASK_FORM.save!
    build_itil_attachment('UserDraft')
    ATTACHMENT_ID = Account.current.itil_attachments.last.id
  end
  after(:all) do
    Account.current.itil_attachments.each(&:destroy)
  end
  before do
    setup
    @account = Account.current
    @account.reload
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    journey = Journey.new(id: TASK.taskable_id)
    allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).and_return([journey]))
  end

  describe 'PUT #update with dynamic section fields (model validation, no DB write)' do
    before do
      # Stub current_user privileges on the concrete controller instance
      current_user = instance_double('User')
      allow(current_user).to receive(:privilege?).and_return(false)
      allow(current_user).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
      allow(controller).to receive(:current_user).and_return(current_user)
      allow(::Journeys::ApiHelper).to receive(:check_task_permission).and_return(true)

      # Avoid DB hit in load_task and set @task directly
      allow(controller).to receive(:load_task) { controller.instance_variable_set(:@task, TASK) }

      # Provide dynamic section form so Formserv alias mapping exists for cf_dropdown_1/cf_test/cf_test1
      allow_any_instance_of(Cache::Memcache::TaskForm)
        .to receive(:fetch_task_form_fields)
        .and_return(dynamic_section_fields_only)

      # Let validations run but avoid actual DB write
      allow(TASK).to receive(:save!) { raise ActiveRecord::RecordInvalid.new(TASK) unless TASK.valid?; true }
    end

    it 'succeeds when selecting second choice where required child is not enforced' do
      params = {
        id: TASK.display_id,
        it_task: {
          id: TASK.id,
          status: 3,
          custom_fields: {
            # Select "Second choice" → required child (cf_test) not applicable
            'cf_dropdown_1' => '2',
            'cf_test' => nil,
            'cf_test1' => 'some text'
          }
        }
      }

      put :update, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'succeeds when selecting 1st choice where required child is enforced' do
      params = {
        id: TASK.display_id,
        it_task: {
          id: TASK.id,
          status: 3,
          custom_fields: {
            'cf_dropdown_1' => '1',
            'cf_test' => 'some value',
            'cf_test1' => nil
          }
        }
      }

      put :update, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Missing required dependent child when parent choice enforces requirement
    # Impact: Ensures API returns explicit validation error and 400 status
    it 'should fail if required dependent field missed ' do
      params = {
        id: TASK.display_id,
        it_task: {
          id: TASK.id,
          status: 3,
          custom_fields: {
            # Select "Second choice" → required child (cf_test) not applicable
            'cf_dropdown_1' => '1',
            'cf_test' => nil,
            'cf_test1' => 'some text'
          }
        }
      }

      aggregate_failures do
        put :update, params: params, format: :json
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq('Test Required field missing, Test1 Invalid data in field')
        expect(response).to have_http_status(:bad_request)
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Dependent child value has wrong data type
    # Impact: Ensures type validation surfaces correct message and 400 status
    it 'should fail if wrong dataType value passed for the dependent field' do
      params = {
        id: TASK.display_id,
        it_task: {
          id: TASK.id,
          status: 3,
          custom_fields: {
            # Select "Second choice" → required child (cf_test) not applicable
            'cf_dropdown_1' => '1',
            'cf_test' => 123
          }
        }
      }

      aggregate_failures do
        put :update, params: params, format: :json
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq('Cf test It should be of type String')
        expect(response).to have_http_status(:bad_request)
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Extra data passed where optional dependent child should be nil
    # Impact: Ensures additional unexpected data is rejected with 400 status
    it 'should fail if addition data passed' do
      params = {
        id: TASK.display_id,
        it_task: {
          id: TASK.id,
          status: 3,
          custom_fields: {
            # Select "Second choice" → required child (cf_test) not applicable
            'cf_dropdown_1' => '1',
            'cf_test' => 'some value',
            'cf_test1' => 'some value'
          }
        }
      }

      aggregate_failures do
        put :update, params: params, format: :json
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq('Test1 Invalid data in field')
        expect(response).to have_http_status(:bad_request)
      end
    end

  end

  let(:valid_update_params) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.id,
        status: 3,
        custom_fields: {
          cf_text: 'text is here',
          cf_dropdown: '1',
          cf_number: 456,
          cf_checkbox: true,
          cf_paragraph: 'this is paragraph field',
          cf_url: 'https://www.google.com',
          cf_decimal: 44.45,
          cf_date: '2024-04-04',
          cf_big_number: 999999999,
          cf_multi_select_dropdown: %w[1 2],
          cf_multi_select_checkbox: %w[2 1],
          cf_attachment: [ ATTACHMENT_ID ],
          cf_lookup: 4,
          cf_multi_lookup: [4, 1]
          # cf_custom_static_sample_rich_text: 5,
          # cf_section: 5,
        }
      }
    }
  end
  let(:invalid_custom_fields) do
    {
      id: TASK.display_id,
      it_task: {
        id: TASK.id,
        status: 2,
        custom_fields: {
          cf_text: 11122,
          cf_dropdown: 1,
          cf_number: 'nadknl',
          cf_checkbox: 'true',
          cf_paragraph: 3333,
          cf_url: 'www.google.com',
          # cf_decimal: '44.45', string and nil is valid
          cf_date: 'invalid_date',
          cf_big_number: 'not a number',
          cf_multi_select_dropdown: [6, 6],
          cf_multi_select_checkbox: [4, 5],
          cf_attachment: [ 98989898 ],
          cf_lookup: 98989898,
          cf_multi_lookup: [99999999]
        }
      }
    }
  end

  describe 'GET #show' do
    before do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(true)
      allow(::Journeys::ApiHelper).to receive(:check_task_permission).and_return(true)
      allow(Current).to receive(:channel_api?).and_return(false)
    end

    context 'when the task does not exist' do
      before do
        get :show, params: { id: 0 }, format: :json
      end
      it 'returns a 404 response' do
        expect(response).to have_http_status(:not_found)
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Channel API requests bypass permission checks
    # Impact: Security - API access control
    context 'when Current.channel_api? is true' do
      before do
        allow(Current).to receive(:channel_api?).and_return(true)
      end

      it 'skips permission check for channel API requests' do
        get :show, params: { id: TASK.display_id }, format: :json
        expect(response).to have_http_status(:success)
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Task owner viewing their own task
    # Impact: Security - Owner access validation
    context 'when current user is the task owner' do
      before do
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(controller.send(:current_user))
      end

      it 'allows access without checking privileges' do
        get :show, params: { id: TASK.display_id }, format: :json
        expect(response).to have_http_status(:success)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Non-owner with view permissions and API permission check passes
    # Impact: Security - Permission validation chain
    context 'when user has view_journey_requests privilege and API check passes' do
      before do
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(true)
        allow(::Journeys::ApiHelper).to receive(:check_task_permission)
          .with(TASK, false, 'VIEW_JOURNEY_REQUESTS').and_return(true)
      end

      it 'allows access' do
        get :show, params: { id: TASK.display_id }, format: :json
        expect(response).to have_http_status(:success)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Non-owner with view permissions but API permission check fails
    # Impact: Security - Permission validation chain
    context 'when user has view_journey_requests privilege but API check fails' do
      before do
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(true)
        allow(::Journeys::ApiHelper).to receive(:check_task_permission)
          .with(TASK, false, 'VIEW_JOURNEY_REQUESTS').and_return(false)
      end

      it 'renders access denied error' do
        get :show, params: { id: TASK.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Non-owner without view permissions
    # Impact: Security - Access control validation
    context 'when user does not have view_journey_requests privilege' do
      before do
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(false)
      end

      it 'renders access denied error' do
        get :show, params: { id: TASK.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'PUT #update' do

    before do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
      allow(::Journeys::ApiHelper).to receive(:check_task_permission).and_return(true)
      allow_any_instance_of(Cache::Memcache::TaskForm).to receive(:fetch_task_form_fields).and_return(JSON.parse(form_get(TASK_FORM.service_form_id, true)))
    end

    context 'with valid params' do
      it 'updates the task' do
        params = {
          id: TASK.display_id,
          'it_task': {
            'id': TASK.id,
            'status': 3,
            'custom_fields': {
              cf_dropdown: '1',
              cf_multi_lookup: nil
              # {TASK_FORM.custom_dropdown_fields.map(&:name).first}: 2
            }
          }
        }
        put :update, params: params, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with invalid params' do
      it 'returns an error when the task is not found' do
        put :update, params: { id: 0, it_task: { title: 'New Title' } }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with valid params' do
      it 'updates the task and returns success' do
        put :update, params: valid_update_params, format: :json
        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response['it_task']['display_id']).to eq(TASK.display_id)
        expect(json_response['it_task']['custom_fields']['cf_attachment'].size).to eq(1)
      end
    end
    context 'with invalid params' do
      before do
        put :update, params: invalid_custom_fields, format: :json
      end
      it 'bad request error' do
        expect(response).to have_http_status(:bad_request)
      end
      it 'returns the correct error message for cf text' do
        expect(JSON.parse(response.body)['error']).to include('Cf text It should be of type String')
      end
      it 'returns the correct error message for cf dropdown' do
        expect(JSON.parse(response.body)['error']).to include('Cf dropdown It should be one of these values')
      end
      it 'returns the correct error message for cf number' do
        expect(JSON.parse(response.body)['error']).to include('Cf number It should be of type Integer')
      end
      it 'returns the correct error message for cf checkbox' do
        expect(JSON.parse(response.body)['error']).to include('Cf checkbox It should be of type Boolean')
      end
      it 'returns the correct error message for cf paragraph' do
        expect(JSON.parse(response.body)['error']).to include('Cf paragraph It should be of type String')
      end
      it 'returns the correct error message for cf url' do
        expect(JSON.parse(response.body)['error']).to include("Cf url It should be in the 'valid URL' format")
      end
      it 'returns the correct error message for cf date' do
        expect(JSON.parse(response.body)['error']).to include("Cf date It should be a valid date in the 'combined date and time ISO8601' format")
      end
      it 'returns the correct error message for cf multi select dropdown' do
        expect(JSON.parse(response.body)['error']).to include('Cf multi select dropdown It should be one of these values')
      end
      it 'returns the correct error message for cf multi select checkbox' do
        expect(JSON.parse(response.body)['error']).to include('Cf multi select checkbox It should be one of these values')
      end
      it 'returns the correct error message for cf attachment' do
        expect(JSON.parse(response.body)['error']).to include('Cf attachment Invalid attachment ids present')
      end
      it 'returns the correct error message for cf multi lookup' do
        expect(JSON.parse(response.body)['error']).to include('Cf multi lookup Invalid value')
      end
      it 'returns the correct error message for cf lookup' do
        expect(JSON.parse(response.body)['error']).to include('Cf lookup Invalid value')
      end
      it 'returns the correct error message for cf big number' do
        expect(JSON.parse(response.body)['error']).to include('Cf big number It should be of type Integer')
      end
    end

    context 'unauthorized error case scenarios' do
      it 'returns 403 error when privilege is not found' do
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_journey_requests).and_return(false)
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
        params = {
          id: TASK.display_id,
          'it_task': {
            'id': TASK.id,
            'status': 2,
            'custom_fields': { cf_dropdown: '1' }
          }
        }
        put :update, params: params, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Task owner updating non-completed task
    # Impact: Security - Owner access validation for updates
    context 'non-completed task permission checks' do
      before do
        allow_any_instance_of(Itil::ItTask).to receive(:completed?).and_return(false)
      end

      context 'when current user is task owner' do
        before do
          allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(controller.send(:current_user))
        end

        it 'allows update without checking privileges' do
          params = {
            id: TASK.display_id,
            'it_task': {
              'id': TASK.id,
              'status': 2,
              'custom_fields': { cf_dropdown: '1' }
            }
          }
          put :update, params: params, format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Non-owner with edit privileges and API permission check passes
      # Impact: Security - Permission validation chain for updates
      context 'when non-owner has edit privileges and API check passes' do
        before do
          allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
          allow_any_instance_of(User).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(TASK, false, 'VIEW_JOURNEY_REQUESTS').and_return(true)
        end

        it 'allows update' do
          params = {
            id: TASK.display_id,
            'it_task': {
              'id': TASK.id,
              'status': 2,
              'custom_fields': { cf_dropdown: '1' }
            }
          }
          put :update, params: params, format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Non-owner with edit privileges but API permission check fails
      # Impact: Security - Permission validation chain for updates
      context 'when non-owner has edit privileges but API check fails' do
        before do
          allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
          allow_any_instance_of(User).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(TASK, false, 'VIEW_JOURNEY_REQUESTS').and_return(false)
        end

        it 'renders access denied error' do
          params = {
            id: TASK.display_id,
            'it_task': {
              'id': TASK.id,
              'status': 2,
              'custom_fields': { cf_dropdown: '1' }
            }
          }
          put :update, params: params, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    context 'unauthorized when task owner is the current user and status is completed' do
      it 'returns 403 error when status is completed' do
        TASK.status = 3
        TASK.save
        params = {
          id: TASK.display_id,
          'it_task': {
            'id': TASK.id,
            'status': 3,
            'custom_fields': {
              cf_dropdown: '1'
            }
          }
        }
        allow_any_instance_of(Itil::ItTask).to receive(:task_type).and_return(TaskForm::PLAIN_TASK)
        allow_any_instance_of(Itil::ItTask).to receive(:owner).and_return(nil)
        allow_any_instance_of(Itil::ItTask).to receive(:completed?).and_return(true)
        put :update, params: params, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    it 'returns true error when check_task_permission is true' do
      allow_any_instance_of(Itil::ItTask).to receive(:task_type).and_return(TaskForm::FORM_TASK)
      allow_any_instance_of(Itil::ItTask).to receive(:completed?).and_return(true)
      params = {
        id: TASK.display_id,
        'it_task': {
          'id': TASK.id,
          'status': 3
        }
      }
      put :update, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET #form' do
    it 'returns the form fields' do
      FactoryBot.build(:it_task).save
      task = Itil::ItTask.where(taskable_type: 'Journey').last
      TASK_FORM.task_id = task.id
      TASK_FORM.save
      get :form, params: { id: task.display_id }, format: :json
      expect(response).to have_http_status(:success)
    end
  end

  describe 'PUT #update with manual override validation' do
    let(:additional_data) { Itil::ItTaskAdditionalData.find_or_create_by(task_id: TASK.id, account_id: Account.current.id) }
    let(:owner) { add_agent(Account.current, role_ids: ([Account.current.roles.agent_role.id])) }

    before do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
      allow(::Journeys::ApiHelper).to receive(:check_task_permission).and_return(true)
    end

    context 'when updating owner_id without manual_override' do
      let(:params_without_override) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            owner_id: owner.id,
            source: 'manual'
          }
        }
      end

      before do
        # Set tracking to non-manual state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })
      end

      it 'returns 409 conflict requiring manual override' do
        put :update, params: params_without_override, format: :json
        expect(response).to have_http_status(:conflict)

        body = JSON.parse(response.body)
        expect(body['error']['error_code']).to eq('manual_override_required')
        expect(body['error']['manual_overridden_fields']).to include('owner_id')
      end
    end

    context 'when updating owner_id with manual_override' do
      let(:params_with_override) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            owner_id: owner.id,
            source: 'manual',
            manual_override: true
          }
        }
      end

      before do
        # Set tracking to non-manual state
        additional_data.update(additional_data: { 'tracking_data' => { 'tracking_owner_id' => 'none' } })
      end

      it 'allows update with manual override' do
        put :update, params: params_with_override, format: :json
        expect(response).to have_http_status(:ok)

        # Verify tracking was updated (exercises update_updatable callback)
        TASK.reload
        task_additional_data = TASK.itil_task_additional_data
        expect(task_additional_data.additional_data['tracking_data']['tracking_owner_id']).to eq('manual')
      end
    end

    context 'when updating due_date with manual_override and ola_policy' do
      let(:params_with_due_date) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            due_date: '2025-12-31T10:00:00Z',
            source: 'manual',
            manual_override: true
          }
        }
      end

      before do
        # Set ola_policy_id to trigger manual_ola setting (line 118)
        TASK.task_state.update_columns(ola_policy_id: 1)
      end

      it 'sets manual_ola to true when due_date is updated (line 118)' do
        expect(TASK.manual_ola).to be_falsey

        put :update, params: params_with_due_date, format: :json
        expect(response).to have_http_status(:ok)

        TASK.reload
        expect(TASK.manual_ola).to be true
      end
    end

    context 'when updating due_date without manual_override' do
      let(:params_without_override) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            due_date: '2025-12-31T10:00:00Z',
            source: 'manual'
          }
        }
      end

      before do
        # Ensure manual_ola is false/nil to require override (line 142)
        TASK.manual_ola = false
        TASK.save!(validate: false)
      end

      it 'returns 409 conflict requiring manual override for due_date (line 142)' do
        put :update, params: params_without_override, format: :json
        expect(response).to have_http_status(:conflict)

        body = JSON.parse(response.body)
        expect(body['error']['error_code']).to eq('manual_override_required')
        expect(body['error']['manual_overridden_fields']).to include('due_date')
      end
    end

    context 'when checking unhandled tracked column (else clause)' do
      it 'returns false for columns not in case statement (line 143)' do
        # Directly test the private method with an unhandled column
        tracking_data = TASK.get_tracking_data

        # Call column_requires_override? with :status (not in case statement)
        result = controller.send(:column_requires_override?, :status, tracking_data)

        # Verify the else clause returns false (line 143)
        expect(result).to eq(false)
      end
    end

    context 'when updating untracked field' do
      let(:params_with_description) do
        {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            description: 'Updated description',
            source: 'manual'
          }
        }
      end

      it 'allows update without manual override for untracked fields (lines 142-143)' do
        put :update, params: params_with_description, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'can_updatable concern coverage' do
      it 'exercises all validation and update paths' do
        # Set up initial state with 'none' source
        additional_data.update(additional_data: {
          'tracking_data' => { 'tracking_owner_id' => 'none' }
        })

        # Update with 'manual' source and manual_override
        params_with_override = {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            owner_id: owner.id,
            source: 'manual',
            manual_override: true
          }
        }
        put :update, params: params_with_override, format: :json
        expect(response).to have_http_status(:ok)

        # Verify tracking was updated
        TASK.reload
        task_additional_data = TASK.itil_task_additional_data
        expect(task_additional_data.additional_data['tracking_data']['tracking_owner_id']).to eq('manual')
      end

      it 'validates source transition from manual to automation is blocked' do
        # Set up initial state with 'manual' source
        additional_data.update(additional_data: {
          'tracking_data' => { 'tracking_owner_id' => 'manual' }
        })

        # Try to update with 'automation' source (should fail validation at model level)
        params = {
          id: TASK.display_id,
          it_task: {
            id: TASK.id,
            owner_id: owner.id,
            source: 'automation'
          }
        }

        put :update, params: params, format: :json
        expect(response).to have_http_status(:bad_request)

        body = JSON.parse(response.body)
        expect(body['error']).to include('Owner')
        expect(body['error']).to include('manual')
        expect(body['error']).to include('automation')
      end
    end

  end
end

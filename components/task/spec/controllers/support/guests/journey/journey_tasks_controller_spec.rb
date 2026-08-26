# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Guests::Journey::TasksController, type: :controller do
  routes { Task::Engine.routes }
  let(:agent_user_id) { @account.agents.first.user_id }
  let(:task) do
    t = FactoryBot.create(:it_task, account_id: @account.id, owner_id: agent_user_id, taskable_type: 'Journey', taskable_id: 1)
    t.reload
    if t.display_id.nil?
      next_id = Itil::ItTask.unscoped.where(account_id: t.account_id).maximum(:display_id).to_i + 1
      t.update_column(:display_id, next_id)
    end
    t
  end
  let(:valid_token) { JWT.encode({ account_id: @account.id, user_id: agent_user_id }, Helpdesk::SECRET_2) }
  let(:valid_token_invalid_user) { JWT.encode({ account_id: @account.id }, Helpdesk::SECRET_2) }
  let(:valid_token_invalid_account_id) { JWT.encode({ account_id: 1111 }, Helpdesk::SECRET_2) }
  let(:expired_token) { JWT.encode({ account_id: @account.id, user_id: agent_user_id, exp: Time.now.to_i - 10 },  Helpdesk::SECRET_2) }
  let(:invalid_token) { 'invalid.token.here' }

  before do
    @account.make_current
    @account.features.journeys.create
    allow(@account).to receive(:features_included?).and_return(true)
    allow(::Journeys::ApiHelper).to receive(:check_task_permission).and_return(true)
  end

  describe 'GET #show' do
    context 'with valid token' do
      before do
        request.headers['Authorization'] = valid_token
        # Blueprint can call taskable_type_mod on a task with nil taskable_type (e.g. from shard);
        # avoid NoMethodError by returning a safe value when taskable_type is blank.
        allow_any_instance_of(Itil::ItTask).to receive(:taskable_type_mod) do |task|
          task.taskable_type.present? ? task.taskable_type.demodulize.downcase : 'journey'
        end
        get :show, params: { id: task.display_id }
      end

      it 'returns http success' do
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with expired token' do
      before do
        get :show, params:  { id: task.display_id, token: expired_token }
      end

      it 'returns http unauthorized' do
        expect(response).to have_http_status(:unauthorized)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
      end
    end

    context 'with valid token and invalid account id' do
      before do
        get :show, params:  { id: task.display_id, token: valid_token_invalid_account_id }
      end

      it 'returns http bad_request' do
        expect(response).to have_http_status(:unauthorized)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
      end
    end

    context 'with valid token and invalid task' do
      before do
        get :show, params:  { id: task.display_id, token: valid_token_invalid_user }
      end

      it 'returns http bad_request' do
        expect(response).to have_http_status(:unauthorized)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
      end
    end

    context 'with invalid token' do
      before do
        get :show, params:  { id: task.display_id, token: invalid_token }
      end

      it 'returns http unauthorized' do
        expect(response).to have_http_status(:unauthorized)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to eq('error' => 'Invalid token')
      end
    end

    context 'with feature not present' do
      before do
        @account.features.journeys.destroy!
        get :show, params:  { id: task.display_id, token: valid_token }
      end

      it 'returns http forbidden' do
        expect(response).to have_http_status(:forbidden)
      end

      it 'renders the correct error message' do
        expect(JSON.parse(response.body)).to eq('error' => 'Feature not enabled')
      end
    end
  end

  describe 'GET #index' do
    context 'with valid token' do
      before do
        task # ensure task exists (owner_id matches token's user_id) before index
        # Blueprint calls taskable_type_mod; avoid NoMethodError when taskable_type is nil (e.g. from shard)
        allow_any_instance_of(Itil::ItTask).to receive(:taskable_type_mod) do |t|
          t.taskable_type.present? ? t.taskable_type.demodulize.downcase : 'journey'
        end
        request.headers['Authorization'] = valid_token
        get :index, format: :json
      end
      it 'returns http success' do
        json = JSON.parse(response.body)
        expect(json).to have_key('meta')
        expect(json['meta']['total_items']).not_to eq(0)
      end
    end
  end

  describe 'business rule cases' do
    before do
      journey = Journey.new(id: task.taskable_id)
      allow(::Journeys::ApiHelper).to receive(:fetch_journey_requests).and_return([journey])
      category = FactoryBot.create(:itil_catalog_category, account_id: @account.id)
      %w[90010 91120 90020 90023].each do |display_id|
        item = FactoryBot.build(:itil_catalog_item)
        item.category_id = category.id
        item.workspace_id = Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        item.save!
        item.update_column(:display_id, display_id.to_i)
      end
    end

    let(:service_items_payload) do
      {
        'cf_sf_apple_item' => [
          {
            'item_id' => '90010',
            'quantity' => 1,
            'custom_fields' => {
              'cf_main_text_696031' => 'Main Text',
              'cf_main_number_696031' => '123'
            }
          },
          {
            'item_id' => '91120',
            'quantity' => 1,
            'custom_fields' => {
              'cf_main_text_696031' => 'Main Text',
              'cf_main_number_696031' => '123'
            }
          }
        ],
        'cf_sf_adobe_item' => [
          {
            'item_id' => '90020',
            'quantity' => 1,
            'custom_fields' => {
              'cf_text_696031' => 'Text',
              'cf_number_696031' => '12'
            }
          }
        ],
        'cf_sf_box' => [
          {
            'item_id' => '90023',
            'quantity' => 1,
            'custom_fields' => {
              'cf_access_type_696031' => 'Viewer'
            }
          }
        ]
      }
    end

    let(:journey_response) do
      {
        'journey_requests' => [
          {
            'id' => task.taskable_id,
            'display_id' => 1,
            'requester_id' => 101,
            'requested_for_id' => 102,
            'status' => 'IN_PROGRESS'
          }
        ],
        'users' => [
          { 'id' => 101, 'email' => 'requester@freshservice.com', 'name' => 'Requester' },
          { 'id' => 102, 'email' => 'requestedfor@freshservice.com', 'name' => 'RequestedFor' }
        ]
      }
    end

    describe 'unit tests for concern helper methods' do
      before do
        controller.instance_variable_set(:@task, task)
      end

      describe '#transform_service_items' do
        it 'transforms service items into requested_item_values hash' do
          transformed = controller.send(:transform_service_items, ActionController::Parameters.new(
            it_task: {
              additional_data: {
                service_items: service_items_payload
              }
            }
          ))

          expect(transformed).to be_a(Hash)
          expect(transformed.keys).to contain_exactly('90010', '91120', '90020', '90023')

          apple_item = Account.current.catalog_items.find_by(display_id: 90010)
          expect(transformed['90010']['item_id']).to eq(apple_item.id.to_s)
          expect(transformed['90010']['selected']).to eq('true')
          expect(transformed['90010']['requested_item_value_attributes']['cf_main_text_696031']).to eq('Main Text')
          expect(transformed['90010']['quantity']).to eq('1')

          adobe_item = Account.current.catalog_items.find_by(display_id: 90020)
          expect(transformed['90020']['item_id']).to eq(adobe_item.id.to_s)
          expect(transformed['90020']['requested_item_value_attributes']['cf_text_696031']).to eq('Text')

          box_item = Account.current.catalog_items.find_by(display_id: 90023)
          expect(transformed['90023']['item_id']).to eq(box_item.id.to_s)
          expect(transformed['90023']['quantity']).to eq('1')
        end

        it 'returns empty hash when no service items present' do
          transformed = controller.send(:transform_service_items, ActionController::Parameters.new(
            it_task: { additional_data: {} }
          ))

          expect(transformed).to eq({})
        end

        it 'skips items with non-existent catalog item display_id' do
          payload = {
            'cf_sf_valid' => [
              { 'item_id' => '90010', 'quantity' => 1, 'custom_fields' => {} },
              { 'item_id' => '99999', 'quantity' => 1, 'custom_fields' => {} }
            ]
          }
          transformed = controller.send(:transform_service_items, ActionController::Parameters.new(
            it_task: { additional_data: { service_items: payload } }
          ))

          expect(transformed.keys).to contain_exactly('90010')
          expect(transformed).not_to have_key('99999')
        end

        it 'sets si_br_present to true when active business rule exists for an item' do
          catalog_item = Account.current.catalog_items.find_by(display_id: 90010)
          business_rule = FactoryBot.build(
            :business_rule,
            rule_data: { 'action_data': { 'action': [] }, 'condition_data': { 'any': nil } },
            flags: 1, module_type: 2, form_type: 2, item_id: catalog_item.id
          )
          business_rule.save(validate: false)

          controller.send(:transform_service_items, ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload } }
          ))

          expect(RequestStore.store[:si_br_present]).to be true
        end

        it 'sets si_br_present to false when no active business rules exist' do
          controller.send(:transform_service_items, ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload } }
          ))

          expect(RequestStore.store[:si_br_present]).to be false
        end
      end

      describe '#fetch_journey_request' do
        it 'returns journey response when service returns data' do
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return(journey_response)

          result = controller.send(:fetch_journey_request)
          expect(result).to eq(journey_response)
        end

        it 'returns empty hash when service returns nil' do
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return(nil)

          result = controller.send(:fetch_journey_request)
          expect(result).to eq({})
        end
      end

      describe '#new_sr_for_br' do
        it 'returns a new unsaved ServiceRequest for the current account' do
          sr = controller.send(:new_sr_for_br)
          expect(sr).to be_a(Helpdesk::Ticket)
          expect(sr).to be_new_record
        end
      end

      describe '#service_item_task?' do
        it 'returns true when service items present and flag enabled' do
          @account.enable_esm_jnys_br_for_sr_items!
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload } }
          )

          expect(controller.send(:service_item_task?)).to be true
        ensure
          @account.clear_esm_jnys_br_for_sr_items!
        end

        it 'returns false when flag is disabled' do
          @account.clear_esm_jnys_br_for_sr_items!
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload } }
          )

          expect(controller.send(:service_item_task?)).to be_falsey
        end

        it 'returns false when service items are absent' do
          @account.enable_esm_jnys_br_for_sr_items!
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: {} }
          )

          expect(controller.send(:service_item_task?)).to be_falsey
        ensure
          @account.clear_esm_jnys_br_for_sr_items!
        end
      end

      describe 'PUT #update triggers before_action' do
        it 'executes before_action block with flag disabled' do
          request.headers['Authorization'] = valid_token
          put :update, params: { id: task.display_id, it_task: { status: 1 } }
          expect(response).not_to have_http_status(:unauthorized)
        end

        it 'executes before_action block with flag enabled and service items' do
          @account.enable_esm_jnys_br_for_sr_items!
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return(journey_response)
          allow_any_instance_of(Itil::ItTask).to receive(:taskable_type_mod) do |t|
            t.taskable_type.present? ? t.taskable_type.demodulize.downcase : 'journey'
          end
          allow_any_instance_of(CustomFieldValidator).to receive(:validate_si_fields_for_journeys)

          request.headers['Authorization'] = valid_token
          put :update, params: {
            id: task.display_id,
            it_task: {
              additional_data: { service_items: service_items_payload },
              status: 3
            }
          }
          expect(response).not_to have_http_status(:unauthorized)
        ensure
          @account.clear_esm_jnys_br_for_sr_items!
        end
      end

      describe '#business_rules_params' do
        before do
          @account.enable_esm_jnys_br_for_sr_items!
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload } }
          )
        end

        after do
          @account.clear_esm_jnys_br_for_sr_items!
        end

        it 'builds params with requested_item_values and emails when journey request exists' do
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return(journey_response)

          result = controller.send(:business_rules_params)

          expect(result).to be_a(Hash)
          expect(result['requested_item_values']).to be_present
          expect(result['requested_item_values'].keys).to contain_exactly('90010', '91120', '90020', '90023')
          expect(result['requester_email']).to eq('requester@freshservice.com')
          expect(result['requested_for']).to eq('requestedfor@freshservice.com')
        end

        it 'builds params without emails when journey request is blank' do
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return({})

          result = controller.send(:business_rules_params)

          expect(result).to be_a(Hash)
          expect(result['requested_item_values']).to be_present
          expect(result).not_to have_key('requester_email')
          expect(result).not_to have_key('requested_for')
        end
      end

      describe 'validate_business_rules before_action chain' do
        before do
          @account.enable_esm_jnys_br_for_sr_items!
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: { service_items: service_items_payload }, status: 3 }
          )
        end

        after do
          @account.clear_esm_jnys_br_for_sr_items!
        end

        it 'executes the full validation chain when service items present and flag enabled' do
          allow_any_instance_of(Journeys::JourneyService).to receive(:get_journey_request_by_id)
            .with(task.taskable_id).and_return(journey_response)

          expect(controller.send(:service_item_task?)).to be true

          br_params = controller.send(:business_rules_params)
          expect(br_params['requested_item_values'].keys).to contain_exactly('90010', '91120', '90020', '90023')
          expect(br_params['requester_email']).to eq('requester@freshservice.com')
          expect(br_params['requested_for']).to eq('requestedfor@freshservice.com')

          sr = controller.send(:new_sr_for_br)
          expect(sr).to be_a(Helpdesk::Ticket)
          expect(sr).to be_new_record

          controller.validate_business_rules(:requester, :new_form, br_params, nil, sr, false, nil, context: :catalog_item)
          expect(sr.errors[:business_rules]).to be_empty
        end

        it 'skips validation when flag is disabled even with service items' do
          @account.clear_esm_jnys_br_for_sr_items!
          expect(controller.send(:service_item_task?)).to be false
        end

        it 'skips validation when service items are absent even with flag enabled' do
          controller.params = ActionController::Parameters.new(
            it_task: { additional_data: {}, status: 3 }
          )
          expect(controller.send(:service_item_task?)).to be false
        end
      end
    end
  end
end

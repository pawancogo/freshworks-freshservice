# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe RequestItemsController, type: :controller, v2_controller: true do
      include Channel::Internal::AuthHelper
      include Catalog::ItemHelper
      include JsonPattern
      include Seeds::Helper::HelpdeskTicketSources
      include TicketConstants

      before do
        setup
        stub_private_api
        allow_any_instance_of(Account).to receive(:esm_default_service_items?).and_return(true)
        Account.current.features.journeys.create if !Account.current.features_included?(:journeys)
        item_display_id = Account.current.catalog_items.active.visible.first.display_id
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        seed_helpdesk_ticket_sources([[ :journey, 'journey', 19, :journeys]])
        @requester_id = @account.users.first.id
        @subject = Faker::String.random(length: 10)
        @workspace_id = @account.workspaces.visible.first.id
        @agent_group_id = @account.groups.first.id
        @requested_for_id = @account.users.first.id
        @status = 5
        @service_items = [
          {
            id: item_display_id,
            quantity: 1,
            custom_fields: {
            }
          }
        ]
      end

      describe '#Employee Journeys Cases' do
        context 'When Journey feature is present' do
          it 'create service request ticket' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, service_items: @service_items)[:params], format: :json
            expect(response).to have_http_status(:created)
            expect(parsed_response.size).to eq(1)
            assert_response(201)
          end

          it 'create service request ticket without mandatory params' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id)[:params], format: :json
            expect(response).to have_http_status(:created)
            expect(parsed_response.size).to eq(1)
            assert_response(201)
          end

          it 'create service request ticket without requested_for_id params' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id)[:params], format: :json
            expect(response).to have_http_status(:created)
            expect(parsed_response.size).to eq(1)
            assert_response(201)
          end

          it 'create service request ticket fails on ticket save' do
            allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:save_ticket!).and_return(false)
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            expect(response).to have_http_status(500)
          end

          it 'create service request ticket fails due to missing mandatory subject param' do
            post :create, params: construct_params(requester_id: @requester_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('missing_field').to(eq(response_data['errors'].first['code']))
            expect('This field cannot be empty').to(eq(response_data['errors'].first['message']))
            expect('subject').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'create service request ticket fails due to missing mandatory requester_id param' do
            post :create, params: construct_params(subject: @subject)[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('missing_field').to(eq(response_data['errors'].first['code']))
            expect('The value provided is of type Null.This field cannot be empty').to(eq(response_data['errors'].first['message']))
            expect('requester_id').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'create service request ticket fails due to invalid requested_for_id' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, requested_for_id: -1)[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_value').to(eq(response_data['errors'].first['code']))
            expect('Requested for ID is invalid').to(eq(response_data['errors'].first['message']))
            expect('requested_for_id').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'create service request ticket fails due to invalid requester_id' do
            post :create, params: construct_params(subject: @subject, requester_id: -1)[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_value').to(eq(response_data['errors'].first['code']))
            expect('Requester ID is invalid').to(eq(response_data['errors'].first['message']))
            expect('requester_id').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'create service request ticket fails on ticket save' do
            allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:save_ticket!).and_return(false)
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id,)[:params], format: :json
            expect(response).to have_http_status(500)
          end

          it 'update service request ticket requested_for and status fields' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            put :update, params: construct_params(status: @status, requested_for_id: @requested_for_id, ticket_id: response_data['service_request']['display_id'])[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            assert_response(200)
          end

          it 'update service request ticket requested_for field alone without status' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            put :update, params: construct_params(requested_for_id: @requested_for_id, ticket_id: response_data['service_request']['display_id'])[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            assert_response(200)
          end

          it 'update service request ticket fails due to invalid sr ticket status value' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            put :update, params: construct_params(status: -1, ticket_id: response_data['service_request']['display_id'])[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_value').to(eq(response_data['errors'].first['code']))
            expect('invalid_ticket_status').to(eq(response_data['errors'].first['message']))
            expect('status').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'update service request ticket fails due to invalid sr ticket requested_for value' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            put :update, params: construct_params(status: @status, requested_for_id: -1, ticket_id: response_data['service_request']['display_id'])[:params], format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_value').to(eq(response_data['errors'].first['code']))
            expect('Requested for ID is invalid').to(eq(response_data['errors'].first['message']))
            expect('requested_for_id').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'update service request ticket fails on ticket save' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:save_ticket!).and_return(false)
            put :update, params: construct_params(status: @status, ticket_id: response_data['service_request']['display_id'])[:params], format: :json
            expect(response).to have_http_status(500)
          end

          it 'get service request ticket details fails due to invalid ticket ID' do
            get :show, params: { ticket_id: Faker::Number.number(digits: 100) }
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_value').to(eq(response_data['errors'].first['code']))
            expect('Service Request Ticket does not exist for provided id').to(eq(response_data['errors'].first['message']))
            expect('ticket_id').to(eq(response_data['errors'].first['field']))
            assert_response(400)
          end

          it 'get service request ticket details' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id)[:params], format: :json
            response_data = JSON.parse(response.body)
            get(:show, params: controller_params(ticket_id: response_data['service_request']['display_id'])[:params])
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'delete service request ticket' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, source_entity_id: 1, service_items: @service_items)[:params], format: :json
            response_data = JSON.parse(response.body)
            ticket_id = response_data['service_request']['display_id']
            ticket = Account.current.tickets.find_by(display_id: ticket_id)
            Itil::MultiAssociationService.call(
              base_item: ticket,
              associated_items: [123],
              associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:journey_request],
              action: :link
            )
            ticket.update!(deleted: true)
            assert_response(201)
          end

          it 'delete service request ticket when association is not found' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, source_entity_id: 1, service_items: @service_items)[:params], format: :json
            response_data = JSON.parse(response.body)
            ticket_id = response_data['service_request']['display_id']
            ticket = Account.current.tickets.find_by(display_id: ticket_id)
            ticket.update!(deleted: true)
            assert_response(201)
          end

          it 'delete service request ticket when feature flag is not enabled' do
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, source_entity_id: 1, service_items: @service_items)[:params], format: :json
            response_data = JSON.parse(response.body)
            ticket_id = response_data['service_request']['display_id']
            ticket = Account.current.tickets.find_by(display_id: ticket_id)
            ticket.update!(deleted: true)
            assert_response(201)
          end

          it 'delete service request ticket when journey is not enabled' do
            allow(Account.current).to receive(:features_included?).with(:journeys).and_return(false)
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, source_entity_id: 1, service_items: @service_items)[:params], format: :json
            response_data = JSON.parse(response.body)
            ticket_id = response_data['service_request']['display_id']
            ticket = Account.current.tickets.find_by(display_id: ticket_id)
            ticket.update!(deleted: true)
            assert_response(201)
          end
        end
      end

      describe '#validate' do
        context 'when params are valid' do
          it 'returns valid: true and 200' do
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: @service_items)[:params], format: :json
            expect(response).to have_http_status(:ok)
            response_data = JSON.parse(response.body)
            expect(response_data['valid']).to eq(true)
          end

          it 'returns valid: true when service_items have all mandatory custom fields' do
            category = create_service_category
            required_field = get_field({ type: :custom_text, label: 'Required Field', required: true })
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [required_field]
            catalog_item.save!
            field_name = catalog_item.reload.fields.first.name
            items_with_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: { field_name => 'value' } }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_with_cf)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end

        context 'when custom field validation fails' do
          it 'returns valid: false with custom field errors' do
            custom_field_errors = [
              { item: 'Test Item', item_id: 123, missing_mandatory_fields: 'Field One, Field Two' }
            ]
            mock_validator = double('RequestItemsValidator')
            allow(mock_validator).to receive(:valid?).and_return(false)
            allow(mock_validator).to receive(:error_options).and_return({ custom_field_errors: custom_field_errors })
            allow(mock_validator).to receive(:errors).and_return(double('Errors'))
            allow(Channel::Internal::Validations::RequestItemsValidator).to receive(:new).and_return(mock_validator)

            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: @service_items)[:params], format: :json
            expect(response).to have_http_status(:bad_request)
            response_data = JSON.parse(response.body)
            expect(response_data['valid']).to eq(false)
            expect(response_data['errors'].first['item']).to eq('Test Item')
            expect(response_data['errors'].first['item_id']).to eq(123)
            expect(response_data['errors'].first['missing_mandatory_fields']).to eq('Field One, Field Two')
          end
        end

        context 'when basic validation fails (not custom field errors)' do
          it 'returns validation errors via render_errors' do
            mock_errors = double('Errors')
            allow(mock_errors).to receive(:to_h).and_return({ subject: ['is required'] })
            allow(mock_errors).to receive(:full_messages).and_return(['Subject is required'])

            mock_validator = double('RequestItemsValidator')
            allow(mock_validator).to receive(:valid?).and_return(false)
            allow(mock_validator).to receive(:error_options).and_return({})
            allow(mock_validator).to receive(:errors).and_return(mock_errors)
            allow(Channel::Internal::Validations::RequestItemsValidator).to receive(:new).and_return(mock_validator)

            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: @service_items)[:params], format: :json
            expect(response).to have_http_status(:bad_request)
            response_data = JSON.parse(response.body)
            expect(response_data['errors']).to be_present
          end
        end

        context 'when flexible_mode is true' do
          it 'returns valid: true even with missing mandatory custom fields' do
            category = create_service_category
            required_field = get_field({ type: :custom_text, label: 'Required Field', required: true })
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [required_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_without_cf, flexible_mode: true)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end

        context 'when esm_default_service_items feature flag is disabled' do
          it 'returns valid: true even with missing mandatory custom fields' do
            allow_any_instance_of(Account).to receive(:esm_default_service_items?).and_return(false)
            category = create_service_category
            required_field = get_field({ type: :custom_text, label: 'Required Field', required: true })
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [required_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_without_cf)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end
      end

      describe '#create with mandatory custom fields validation' do
        context 'when flexible_mode false and mandatory custom fields missing' do
          it 'fails with 400 error' do
            category = create_service_category
            required_field = get_field({ type: :custom_text, label: 'Required Field', required: true })
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [required_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, service_items: items_without_cf)[:params], format: :json
            expect(response).to have_http_status(:bad_request)
            response_data = JSON.parse(response.body)
            expect(response_data['errors'].first['code']).to eq('invalid_value')
          end
        end

        context 'when flexible_mode true and mandatory custom fields missing' do
          it 'creates ticket and enqueues worker with flexible_mode' do
            category = create_service_category
            required_field = get_field({ type: :custom_text, label: 'Required Field', required: true })
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [required_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
            allow(SidekiqWorker).to receive(:enqueue).and_call_original
            expect(SidekiqWorker).to receive(:enqueue).with(
              Ticket::ServiceItemsAssociateWorker,
              hash_including(flexible_mode: true)
            ).and_call_original
            post :create, params: construct_params(subject: @subject, requester_id: @requester_id, workspace_id: @workspace_id, agent_group_id: @agent_group_id, requested_for_id: @requested_for_id, service_items: items_without_cf, flexible_mode: true)[:params], format: :json
            expect(response).to have_http_status(:created)
          end
        end

        context 'when catalog item is not found for service item' do
          it 'skips validation for that item' do
            items_with_invalid_id = [{ id: 99999, quantity: 1, custom_fields: {} }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_with_invalid_id)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end

        context 'when service item has formula fields' do
          it 'skips formula fields in mandatory validation' do
            category = create_service_category
            formula_field = get_field({ type: :custom_text, label: 'Formula Field', required: true })
            allow_any_instance_of(Catalog::ItemFormField).to receive(:formula_field?).and_return(true)
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [formula_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_without_cf)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end

        context 'when service item has nested fields' do
          it 'skips nested fields in mandatory validation' do
            category = create_service_category
            nested_field = get_field({ type: :custom_text, label: 'Nested Field', required: true })
            allow_any_instance_of(Catalog::ItemFormField).to receive(:nested_field?).and_return(true)
            catalog_item = create_service_item(category.id)
            catalog_item.fields = [nested_field]
            catalog_item.save!
            items_without_cf = [{ id: catalog_item.display_id, quantity: 1, custom_fields: {} }]
            post :validate, params: construct_params(subject: @subject, requester_id: @requester_id, service_items: items_without_cf)[:params], format: :json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)['valid']).to eq(true)
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/module_mappings_helper'


RSpec.describe StatusPage::Channel::TicketsController, type: :controller, v2_controller: true do
  include TicketHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include StatusPage::ModuleMappingsHelper
  routes { StatusPage::Engine.routes }

  before(:each) do
    @account.features.status_page.create
  end

  describe '#update' do
    let(:ticket) { create_ticket }
    let(:ref_id) { Faker::Number.number(digits: 8) }

    context 'with successful authentication' do
      before do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'status_page', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('status_page'))}"
      end

      context 'with valid params' do
        it 'successfully sets status_page_ref_id' do
          ref_id = Faker::Number.number(digits: 8)
          put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:success)
          ticket.reload
          expect(ticket.status_page_ref_id).to eq(ref_id.to_i)
        end

        context 'with business rule validations' do
          before do
            @account.features.business_rules.create
            rule_data = {"action_data": {"action": [{"name": ['test error message'], "property": 'message'}]}, "condition_data": {"all": []}}
            business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 2, rule_type:3)
            business_rule.save(validate: false)
          end

          after do
            @account.business_rules.destroy_all
            @account.features.business_rules.destroy
          end

          it 'successfully sets status_page_ref_id' do
            ref_id = Faker::Number.number(digits: 8)
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to eq(ref_id.to_i)
          end
        end

        context 'when status_page_ref_id is null' do
          it 'successfully nullifies status_page_ref_id' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ticket.status_page_ref_id = status_page_ref_id
            ticket.save
            module_mapping = create_module_mapping(
              source: ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: nil } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end

          it 'successfully nullifies status_page_ref_id for spam tickets' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ticket.status_page_ref_id = status_page_ref_id
            ticket.spam = true
            ticket.save
            module_mapping = create_module_mapping(
              source: ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: nil } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end

          it 'successfully nullifies status_page_ref_id for service request tickets' do
            ticket = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST })
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ticket.status_page_ref_id = status_page_ref_id
            ticket.save
            module_mapping = create_module_mapping(
              source: ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: nil } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end

          it 'successfully nullifies status_page_ref_id for closed ticket' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ticket.status_page_ref_id = status_page_ref_id
            ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
            ticket.save
            module_mapping = create_module_mapping(
              source: ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: nil } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end

          it 'successfully nullifies status_page_ref_id for deleted ticket' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ticket.status_page_ref_id = status_page_ref_id
            ticket.deleted = true
            ticket.save
            module_mapping = create_module_mapping(
              source: ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: nil } }, format: :json
            expect(response).to have_http_status(:success)
            ticket.reload
            expect(ticket.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end
        end
      end

      context 'with invalid params' do
        it 'responds not found for invalid ticket id' do
          put :update, params: { id: -1, ticket: { status_page_ref_id: Faker::Number.number(digits: 8) } }, format: :json
          expect(response).to have_http_status(:not_found)
        end

        it 'responds bad request for invalid param' do
          put :update, params: { id: ticket.display_id, ticket: { priority: rand(1..4) } }, format: :json
          expect(response).to have_http_status(:bad_request)
        end

        it 'responds bad request on closed ticket' do
          ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
          ticket.save
          put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: Faker::Number.number(digits: 8), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:bad_request)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'][0]['field']).to eq('status_page_ref_id')
          expect(parsed_response['errors'][0]['message']).to eq('Cannot publish to status page from closed/resolved ticket')
        end

        it 'responds bad request on service request' do
          ticket = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST })
          put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: Faker::Number.number(digits: 8), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:bad_request)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'][0]['field']).to eq('status_page_ref_id')
          expect(parsed_response['errors'][0]['message']).to eq('Cannot publish to status page from this ticket')
        end
      end

      context 'for ESM enabled accounts' do
        before do
          allow_any_instance_of(StatusPage::Channel::TicketsController).to receive(:check_user_workspace).and_return(true)
          @primary_workspace = @account.workspaces.find_by(primary: true).make_current
          @it_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
          primary_workspace.make_current
        end

        let(:it_workspace) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
        let(:ws_ticket) { create_ticket({workspace_id: primary_workspace.display_id}) }

        it 'responds not found when given workspace id is not found' do
          put :update, params: { id: ws_ticket.display_id, ticket: { status_page_ref_id: ref_id, workspace_id: Faker::Number.number(digits: 8) } }, format: :json
          expect(response).to have_http_status(:not_found)
          expect(parsed_response['errors']).to eq('Workspace not found')
        end

        it 'responds with forbidden when ticket is not found in the current workspace' do
          put :update, params: { id: ws_ticket.display_id, ticket: { status_page_ref_id: ref_id, workspace_id: it_workspace.display_id } }, format: :json
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['errors']).to eq('Provided workspace does not contain this disruption')
        end

        it 'successfully sets status_page_ref_id' do
          put :update, params: { id: ws_ticket.display_id, ticket: { status_page_ref_id: ref_id, workspace_id: primary_workspace.display_id } }, format: :json
          expect(response).to have_http_status(:success)
          expect(ws_ticket.reload.status_page_ref_id).to eq(ref_id.to_i)
        end

        context 'when incident is in the same workspace as status page incident' do
          it 'successfully nullifies status_page_ref_id' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ws_ticket.status_page_ref_id = status_page_ref_id
            ws_ticket.save
            module_mapping = create_module_mapping(
              source: ws_ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_truthy
            put :update, params: { id: ws_ticket.display_id, ticket: { status_page_ref_id: nil, workspace_id: primary_workspace.display_id } }, format: :json
            expect(response).to have_http_status(:success)
            expect(ws_ticket.reload.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end
        end

        context 'when incident is in different workspace from the status page incident' do
          let(:ws_ticket) { create_ticket({workspace_id: it_workspace.display_id}) }

          it 'successfully nullifies status_page_ref_id' do
            status_page_ref_id = Faker::Number.number(digits: 8).to_i
            ws_ticket.status_page_ref_id = status_page_ref_id
            ws_ticket.save
            module_mapping = create_module_mapping(
              source: ws_ticket,
              status_page_id: 1,
              disruption_id: status_page_ref_id
            )
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_truthy
            put :update, params: { id: ws_ticket.display_id, ticket: { status_page_ref_id: nil, workspace_id: primary_workspace.display_id } }, format: :json
            expect(response).to have_http_status(:success)
            expect(ws_ticket.reload.status_page_ref_id).to be_nil
            expect(StatusPage::ModuleMapping.exists?(module_mapping.id)).to be_falsey
          end
        end
      end
    end

    context 'with invalid authentication' do
      it 'with nil responds forbidden' do
        request.headers['Authorization'] = nil
        put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: Faker::Number.number(digits: 8) } }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'with non-token header responds forbidden' do
        request.headers['Authorization'] = "Bearer #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
        put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: Faker::Number.number(digits: 8) } }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      shared_examples 'invalid_token' do |label, auth_key|
        it "with #{label} responds Unauthorized" do
          request.headers['Authorization'] = auth_key
          put :update, params: { id: ticket.display_id, ticket: { status_page_ref_id: Faker::Number.number(digits: 8) } }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end

      include_examples 'invalid_token', 'non jwt token', 'Token LoremIpsum'
      include_examples 'invalid_token', 'jwt with invalid secret', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc + 5.days }, 'abcd')}"
      include_examples 'invalid_token', 'jwt with invalid issuer', "Token #{JWT.encode({ iss: 'abcd', exp: Time.now.utc + 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
      include_examples 'invalid_token', 'expired token', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
    end
  end
end

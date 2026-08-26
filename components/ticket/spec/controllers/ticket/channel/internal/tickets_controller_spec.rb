# frozen_string_literal: true

require Rails.root.join('components/ticket/spec/spec_helper.rb')
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

RSpec.describe Ticket::Channel::Internal::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper
  include(::Channel::Internal::AuthHelper)

  describe '#show' do
    let(:ticket) { create_ticket }
    context 'with successful authentication' do
      before do
        request.headers['Authorization'] = auth_token
      end

      it 'returns the ticket' do
        get :show, controller_params({ id: ticket.display_id })
        expect(response).to have_http_status(:ok)
        expect(parsed_response['ticket']['id']).to eq(ticket.display_id)
      end

      it 'returns the ticket with default fields' do
        get :show, controller_params({ id: ticket.display_id })
        expect(response).to have_http_status(:ok)
        expect(parsed_response['ticket']).to include('id', 'subject', 'description', 'priority', 'status', 'type', 'responder_id', 'source', 'tags', 'due_by', 'fr_due_by', 'group_id')
      end

      context 'with custom fields' do
        let(:ticket) { create_ticket(custom_field: custom_field_data) }
        let(:custom_field_data) { { custom_field.name => custom_field_value } }

        context 'for custom text field' do
          let(:custom_field_value) { Faker::Lorem.sentence }
          let(:custom_field) { create_custom_text_field(old_limit: true) }

          it 'returns the ticket with custom text field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            text_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][text_field_key]).to eq(custom_field_value)
          end
        end

        context 'for custom checkbox field' do
          let(:custom_field_value) { true }
          let(:custom_field) { create_custom_field_ticket('custom_checkbox', :checkbox) }

          it 'returns the ticket with custom checkbox field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            checkbox_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][checkbox_field_key]).to eq(custom_field_value)
          end
        end

        context 'for custom number field' do
          let(:custom_field_value) { Faker::Number.number(digits: 2).to_i }
          let(:custom_field) { create_custom_field_ticket('custom_number', :number) }

          it 'returns the ticket with custom number field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            number_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][number_field_key]).to eq(custom_field_value)
          end
        end

        context 'for custom date field' do
          let(:custom_field_value) { Faker::Date.between(from: 2.days.ago, to: Time.zone.today) }
          let(:custom_field) { create_custom_field_ticket('custom_date', :date) }

          it 'returns the ticket with custom date field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            date_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][date_field_key]).to eq(custom_field_value.strftime('%Y-%m-%dT%H:%M:%SZ'))
          end
        end

        context 'for custom decimal field' do
          let(:custom_field_value) { Faker::Number.decimal(l_digits: 2).to_f.to_s }
          let(:custom_field) { create_custom_field_ticket('custom_decimal', :decimal) }

          it 'returns the ticket with custom decimal field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            decimal_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][decimal_field_key]).to eq(custom_field_value)
          end
        end

        context 'for custom dropdown field' do
          let(:choices) { Faker::Lorem.words }
          let(:custom_field) { create_dropdown_field({field_alias: 'custom_dropdown', choices: choices}) }
          let(:custom_field_value) { choices.sample }

          it 'returns the ticket with custom dropdown field' do
            get :show, controller_params({ id: ticket.display_id })
            expect(response).to have_http_status(:ok)
            dropdown_field_key = Ticket::ApiTicketHelper.display_name(custom_field.name, @account.id)
            expect(parsed_response['ticket']['custom_fields'][dropdown_field_key]).to eq(custom_field_value)
          end
        end
      end

      it 'returns not found for invalid ticket id' do
        get :show, controller_params({ id: Faker::Number.number(digits: 8) })
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with invalid authentication' do
      it 'with nil responds forbidden' do
        request.headers['Authorization'] = nil
        get :show, controller_params({ id: ticket.display_id })
        expect(response).to have_http_status(:forbidden)
      end

      it 'with non-token header responds forbidden' do
        request.headers['Authorization'] = SecureRandom.alphanumeric
        get :show, controller_params({ id: ticket.display_id })
        expect(response).to have_http_status(:forbidden)
      end

      shared_examples 'invalid_token' do |label, auth_key|
        it "with #{label} responds Unauthorized" do
          request.headers['Authorization'] = auth_key
          get :show, controller_params({ id: ticket.display_id })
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

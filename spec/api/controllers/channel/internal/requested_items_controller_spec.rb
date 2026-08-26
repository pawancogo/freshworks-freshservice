# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/channel/internal/auth_helper.rb')

module Channel
  module Internal
    RSpec.describe RequestedItemsController, type: :request do
      include Channel::Internal::AuthHelper
      include ::Catalog::ItemHelper

      let(:headers) { {} }

      before do
        @account.make_current
        headers['Authorization'] = auth_token
        @account.workspaces.primary_workspace.make_current
        host! @account.full_domain
        category = create_service_category(nil, account_id: @account.id)
        @catalog_item = create_service_item(category.id)
        @ticket = create_service_request(requester_id: @account.users.first.id)
        @ticket.update_column(:account_id, @account.id) if @ticket.account_id.blank?
        @requested_item = create_catalog_requested_item(@ticket.id, @catalog_item.id, 1)
      end

      describe 'GET /api/channel/internal/tickets/:ticket_id/requested_items/:id' do
        it 'returns the requested item with channel_internal view' do
          get "/api/channel/internal/tickets/#{@ticket.display_id}/requested_items/#{@requested_item.id}",
              headers: headers

          expect(response).to have_http_status(:ok)
          expect(response.content_type).to eq('application/json; charset=utf-8')

          json = JSON.parse(response.body)
          expect(json).to have_key('requested_item')
          expect(json['requested_item']['id']).to eq(@requested_item.id)
          expect(json['requested_item']).to have_key('ticket_id')
          expect(json['requested_item']['ticket_id']).to eq(@ticket.display_id)
          expect(json['requested_item']).to have_key('item')
          expect(json['requested_item']['item']).to include('id', 'name')
        end

        it 'returns 404 when ticket does not exist' do
          get "/api/channel/internal/tickets/999999/requested_items/#{@requested_item.id}",
              headers: headers

          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 when requested item does not exist for the ticket' do
          get "/api/channel/internal/tickets/#{@ticket.display_id}/requested_items/999999",
              headers: headers

          expect(response).to have_http_status(:not_found)
        end
      end

      describe 'PATCH /api/channel/internal/tickets/:ticket_id/requested_items/:id/update_checklist' do
        let(:checklist_url) do
          "/api/channel/internal/tickets/#{@ticket.display_id}/requested_items/#{@requested_item.id}/update_checklist"
        end

        context 'when update succeeds with valid checklist params' do
          let(:valid_params) do
            { checklist: { checklist_id: "tmpl-#{SecureRandom.hex(4)}", checklist_status: 'checklist_matched' } }
          end

          it 'updates the requested item and returns 200 with base_info view' do
            patch checklist_url, params: valid_params, headers: headers, as: :json

            expect(response).to have_http_status(:ok)
            json = JSON.parse(response.body)
            expect(json).to have_key('requested_item')
            expect(json['requested_item']).to include('service_request_id', 'is_parent', 'stage')
            expect(json['requested_item']['id']).to eq(@requested_item.id)
          end

          it 'persists the checklist_id on the requested item' do
            patch checklist_url, params: valid_params, headers: headers, as: :json

            expect(response).to have_http_status(:ok)
            @requested_item.reload
            expect(@requested_item.checklist_id).to eq(valid_params[:checklist][:checklist_id])
          end

          it 'persists the checklist_status on the requested item' do
            patch checklist_url, params: valid_params, headers: headers, as: :json

            expect(response).to have_http_status(:ok)
            @requested_item.reload
            expect(@requested_item.checklist_status).to eq('checklist_matched')
          end
        end

        context 'when update fails validation' do
          before do
            errors = ActiveModel::Errors.new(@requested_item)
            errors.add(:checklist_status, 'is not valid')
            allow_any_instance_of(Catalog::RequestedItem).to receive(:update).and_return(false)
            allow_any_instance_of(Catalog::RequestedItem).to receive(:errors).and_return(errors)
          end

          it 'returns an error response' do
            patch checklist_url,
                  params: { checklist: { checklist_status: 'invalid_value' } },
                  headers: headers, as: :json

            expect(response).not_to have_http_status(:ok)
          end
        end

        context 'with strong params filtering' do
          it 'permits only checklist_id and checklist_status, ignoring extra params' do
            patch checklist_url,
                  params: { checklist: { checklist_id: 'tmpl-safe', checklist_status: 'no_checklist', rogue_param: 'should_be_ignored' } },
                  headers: headers, as: :json

            expect(response).to have_http_status(:ok)
            @requested_item.reload
            expect(@requested_item.checklist_status).to eq('no_checklist')
          end
        end

        context 'when ticket does not exist' do
          it 'returns 404' do
            patch "/api/channel/internal/tickets/999999/requested_items/#{@requested_item.id}/update_checklist",
                  params: { checklist: { checklist_id: 'tmpl-abc' } },
                  headers: headers, as: :json

            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when requested item does not exist' do
          it 'returns 404' do
            patch "/api/channel/internal/tickets/#{@ticket.display_id}/requested_items/999999/update_checklist",
                  params: { checklist: { checklist_id: 'tmpl-abc' } },
                  headers: headers, as: :json

            expect(response).to have_http_status(:not_found)
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('spec/support/channel/internal/auth_helper.rb')

RSpec.describe 'Channel Internal - Update Checklist on Requested Item', type: :request do
  include Channel::Internal::AuthHelper
  include ::Catalog::ItemHelper
  include Integration::Checklist::ChecklistApiHelper

  let(:headers) { { 'Content-Type' => 'application/json' } }

  before do
    headers['Authorization'] = auth_token
    @account.workspaces.primary_workspace.make_current
    @account.enable_esm_agent_checklist!
    category = create_service_category(nil, account_id: @account.id)
    @catalog_item = create_service_item(category.id)
    @ticket = create_service_request(requester_id: @account.users.first.id)
    @ticket.update_column(:account_id, @account.id) if @ticket.account_id.blank?
    @requested_item = create_catalog_requested_item(@ticket.id, @catalog_item.id, 1)
  end

  describe 'PATCH /api/channel/internal/tickets/:ticket_id/requested_items/:id/update_checklist' do
    context 'happy path' do
      it 'updates checklist_status to checklist_matched with a checklist_id', testID: 'TC-61808301' do
        update_requested_item_checklist(
          ticket_id: @ticket.display_id,
          requested_item_id: @requested_item.id,
          checklist_id: "chk-#{SecureRandom.hex(4)}",
          checklist_status: 'checklist_matched',
          headers: headers
        )

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')

        json = JSON.parse(response.body)
        expect(json).to have_key('requested_item')
        expect(json['requested_item']['checklist_status']).to eq('checklist_matched')
        expect(json['requested_item']['checklist_id']).to be_present
      end

      it 'updates checklist_status to no_checklist_matched', testID: 'TC-61808303' do
        update_requested_item_checklist(
          ticket_id: @ticket.display_id,
          requested_item_id: @requested_item.id,
          checklist_status: 'no_checklist_matched',
          headers: headers
        )

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')

        json = JSON.parse(response.body)
        expect(json).to have_key('requested_item')
        expect(json['requested_item']['checklist_status']).to eq('no_checklist_matched')
      end

      it 'updates checklist_status to rule_evaluation_pending', testID: 'TC-61808310' do
        update_requested_item_checklist(
          ticket_id: @ticket.display_id,
          requested_item_id: @requested_item.id,
          checklist_status: 'rule_evaluation_pending',
          headers: headers
        )

        expect(response).to have_http_status(:ok)

        json = JSON.parse(response.body)
        expect(json['requested_item']['checklist_status']).to eq('rule_evaluation_pending')
      end
    end

    context 'error paths' do
      it 'returns 404 when ticket does not exist' do
        update_requested_item_checklist(
          ticket_id: 999_999,
          requested_item_id: @requested_item.id,
          checklist_status: 'checklist_matched',
          headers: headers
        )

        expect(response).to have_http_status(:not_found)
      end

      it 'returns 404 when requested item does not exist' do
        update_requested_item_checklist(
          ticket_id: @ticket.display_id,
          requested_item_id: 999_999,
          checklist_status: 'checklist_matched',
          headers: headers
        )

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end

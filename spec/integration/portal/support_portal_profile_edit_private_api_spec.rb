# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/new_support_portal/profile_edit_spec.rb
#
# Scope: covers the API-assertable portions of the support-portal "Profile Edit"
# flow:
#   * Requester profile-edit persistence (address) via the public requester API
#   * Approval delegation CRUD via the support-portal v2 private API
#     (+/support/v2/profile/approval_delegation+)
#
# UI-only portions of the source spec (flash toast translation, dropdown
# aria-selected state, portal editable-field DOM checks, WCAG axe scan) are
# documented in the Step 7 summary as N/A / Skipped since they have no HTTP
# surface in +type: :request+.

RSpec.describe 'Support Portal Profile Edit Private API', type: :request do
  include Integration::UserManagement::RequesterApiHelper
  include Integration::Portal::ApprovalDelegationApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  let(:admin_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:requester_user) do
    create(:user, account: @account,
                  name: "portal_req_#{SecureRandom.hex(4)}",
                  email: "portal_req_#{SecureRandom.hex(6)}@freshservice.com")
  end

  let(:delegatee_user) do
    create(:user, account: @account,
                  name: "portal_delegatee_#{SecureRandom.hex(4)}",
                  email: "portal_delegatee_#{SecureRandom.hex(6)}@freshservice.com")
  end

  # Support portal v2 endpoints (Support::V2::BaseController#require_login) are
  # session/cookie authenticated — Basic auth is not honored there.
  let(:requester_portal_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(requester_user),
      'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest'
    }
  end

  before do
    @account.make_current
  end

  describe 'PUT /api/v2/requesters/:id (profile edit persistence)' do
    it 'persists the updated address on the requester profile', testID: '61655504' do
      new_address = "addr_#{SecureRandom.hex(8)}"

      update_requester_v2(id: requester_user.id, headers: admin_headers, address: new_address)
      expect(response).to have_http_status(:ok)

      view_requester_v2(id: requester_user.id, headers: admin_headers.except('Content-Type'))

      aggregate_failures 'requester address persisted' do
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('requester', 'address')).to eq(new_address)
        expect(json.dig('requester', 'id')).to eq(requester_user.id)
      end
    end
  end

  describe 'Approval delegation API (/support/v2/profile/approval_delegation)' do
    let(:delegation_start) { 1.hour.from_now.iso8601 }
    let(:delegation_end) { 1.day.from_now.iso8601 }

    before do
      enable_feature(:delegate_approvals)
      requester_user
      delegatee_user
      @account.make_current
    end

    after do
      # Request cycle can clear Account.current; re-assert before touching features.
      @account.make_current
      disable_feature(:delegate_approvals)
    end

    it 'creates a delegation for the logged-in requester', testID: '61655507' do
      notes = "notes_#{SecureRandom.hex(4)}"

      create_approval_delegation(
        headers: requester_portal_headers,
        delegatee_id: delegatee_user.id,
        start_date: delegation_start,
        end_date: delegation_end,
        notes: notes
      )

      aggregate_failures 'create response body' do
        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json.dig('delegation', 'delegatee_id')).to eq(delegatee_user.id)
        expect(json.dig('delegation', 'user_id')).to eq(requester_user.id)
        expect(json.dig('delegation', 'notes')).to eq(notes)
      end

      show_approval_delegation(headers: requester_portal_headers.except('Content-Type'))

      aggregate_failures 'delegation is readable via GET' do
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('delegation', 'delegatee_id')).to eq(delegatee_user.id)
        expect(json.dig('delegation', 'notes')).to eq(notes)
      end
    end

    it 'updates the notes on the existing delegation', testID: '61655508' do
      create_approval_delegation(
        headers: requester_portal_headers,
        delegatee_id: delegatee_user.id,
        start_date: delegation_start,
        end_date: delegation_end,
        notes: 'original_notes'
      )
      expect(response).to have_http_status(:created)

      updated_notes = "updated_#{SecureRandom.hex(4)}"
      # The delegator validator treats +delegatee_id+ and +start_date+ as required
      # on every write, so PUT must echo them back even when only notes change.
      update_approval_delegation(
        headers: requester_portal_headers,
        delegatee_id: delegatee_user.id,
        start_date: delegation_start,
        end_date: delegation_end,
        notes: updated_notes
      )

      aggregate_failures 'update response body' do
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('delegation', 'notes')).to eq(updated_notes)
        expect(json.dig('delegation', 'delegatee_id')).to eq(delegatee_user.id)
      end

      show_approval_delegation(headers: requester_portal_headers.except('Content-Type'))
      aggregate_failures 'updated notes persist on re-read' do
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('delegation', 'notes')).to eq(updated_notes)
      end
    end

    it 'turns off (deletes) the existing delegation', testID: '61655509' do
      create_approval_delegation(
        headers: requester_portal_headers,
        delegatee_id: delegatee_user.id,
        start_date: delegation_start,
        end_date: delegation_end,
        notes: 'to_be_removed'
      )
      expect(response).to have_http_status(:created)

      delete_approval_delegation(headers: requester_portal_headers)
      expect(response).to have_http_status(:no_content)

      show_approval_delegation(headers: requester_portal_headers.except('Content-Type'))
      aggregate_failures 'delegation is cleared' do
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['delegation']).to be_nil
      end
    end
  end
end

# frozen_string_literal: true

# Source: freshservice_automation/spec/ESM/api_private/dashboards/announcements/announcements_api_spec.rb
# Controller: AnnouncementsController (api/app/controllers/announcements_controller.rb)
# Routes (private, under `/api/_`):
#   POST /api/_/announcements
#   GET  /api/_/announcements/:id
#   PUT  /api/_/announcements/:id
# Auth: Authlogic session cookie (user_credentials).
#
# testId -> it-block mapping:
#   61629600 -> "creates an announcement for a workspace the agent can access"
#   61629600 -> "returns the created announcement on GET"
#   61629601 -> "rejects create when the agent lacks access to the target workspace"
#   61630649 -> "updates the announcement when the agent can access it"
#   61630649 -> "returns the updated announcement on GET"
#   61630650 -> "rejects update when the agent lacks access to the announcement workspace"

RSpec.describe 'Announcements private API (v1)', type: :request do
  include Integration::AnnouncementApiHelper

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:primary_workspace_id) { Workspace.primary_workspace_display_id }

  # Base mutable headers hash. Required by integration_spec_helper's
  # before(:each, type: :request) hook which seeds Accept / Content-Type keys.
  let(:headers) { {} }

  # Cookie-auth headers for the seeded admin (has access to primary workspace).
  let(:admin_headers) do
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers
  end

  # Base payload for creating an announcement in the primary workspace.
  let(:visible_from) { 1.hour.from_now.in_time_zone('Asia/Kolkata') }

  let(:create_payload) do
    {
      title: "Test Announcement #{SecureRandom.hex(4)}",
      body_html: '<p>Testing</p>',
      visibility: 'everyone',
      visible_from: visible_from.gmtime.strftime('%Y-%m-%dT%H:%M:%SZ'),
      workspace_id: primary_workspace_id
    }
  end

  describe 'POST /api/_/announcements' do
    context 'when the agent has access to the target workspace' do
      it 'creates the announcement in that workspace', testID: '61629600' do
        create_announcement(attrs: create_payload, headers: admin_headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')

        body = parsed_response['announcement']
        aggregate_failures 'announcement response payload' do
          expect(body['id']).to be_present
          expect(body['title']).to eq(create_payload[:title])
          expect(body['body_html']).to eq(create_payload[:body_html])
          expect(body['visibility']).to eq(create_payload[:visibility])
          expect(body['workspace_id']).to eq(primary_workspace_id)
          expect(body['created_by_id']).to eq(admin_user.id)
          expect(body['state']).to eq('scheduled')
        end
      end

      it 'returns the same announcement on GET', testID: '61629600' do
        create_announcement(attrs: create_payload, headers: admin_headers)
        expect(response).to have_http_status(:ok)
        created_id = parsed_response.dig('announcement', 'id')

        view_announcement(id: created_id, headers: admin_headers)

        expect(response).to have_http_status(:ok)
        body = parsed_response['announcement']
        aggregate_failures 'announcement GET payload' do
          expect(body['id']).to eq(created_id)
          expect(body['title']).to eq(create_payload[:title])
          expect(body['workspace_id']).to eq(primary_workspace_id)
        end
      end
    end

    context 'when the agent lacks access to the target workspace' do
      it 'returns forbidden', testID: '61629601' do
        forbidden_payload = create_payload.merge(workspace_id: non_accessible_workspace_id)

        create_announcement(attrs: forbidden_payload, headers: no_ws_access_headers)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'PUT /api/_/announcements/:id' do
    let(:existing_announcement_id) do
      create_announcement(attrs: create_payload, headers: admin_headers)
      parsed_response.fetch('announcement').fetch('id')
    end

    context 'when the agent has access to the announcement workspace' do
      let(:update_payload) do
        {
          title: "Updated Announcement #{SecureRandom.hex(4)}",
          body_html: '<p>Updated testing</p>',
          visibility: 'agents_only'
        }
      end

      it 'updates the announcement', testID: '61630649' do
        update_announcement(id: existing_announcement_id, attrs: update_payload, headers: admin_headers)

        expect(response).to have_http_status(:ok)
        body = parsed_response['announcement']
        aggregate_failures 'announcement PUT payload' do
          expect(body['id']).to eq(existing_announcement_id)
          expect(body['title']).to eq(update_payload[:title])
          expect(body['body_html']).to eq(update_payload[:body_html])
          expect(body['visibility']).to eq(update_payload[:visibility])
        end
      end

      it 'returns the updated fields on GET', testID: '61630649' do
        update_announcement(id: existing_announcement_id, attrs: update_payload, headers: admin_headers)
        expect(response).to have_http_status(:ok)

        view_announcement(id: existing_announcement_id, headers: admin_headers)

        expect(response).to have_http_status(:ok)
        body = parsed_response['announcement']
        aggregate_failures 'announcement GET-after-update payload' do
          expect(body['id']).to eq(existing_announcement_id)
          expect(body['title']).to eq(update_payload[:title])
          expect(body['visibility']).to eq(update_payload[:visibility])
        end
      end
    end

    context 'when the agent lacks access to the announcement workspace' do
      # Eagerly materialize the restricted-agent user BEFORE any HTTP call in
      # the example fires, otherwise the prior request clears Account.current
      # and FactoryBot-based user creation fails with a model validation error.
      let!(:restricted_user) { create(:user, helpdesk_agent: 1) }
      let(:restricted_headers) do
        h = headers.dup
        h['HTTP_COOKIE'] = generate_cookie(restricted_user)
        h
      end

      it 'returns forbidden', testID: '61630650' do
        update_announcement(
          id: existing_announcement_id,
          attrs: { title: 'Should not change' },
          headers: restricted_headers
        )

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ────────────────────────────────────────────────────────────────────
  # Private test helpers (self-contained, no spec/support/ outside integration/)
  # ────────────────────────────────────────────────────────────────────

  # Display_id of a freshly created secondary workspace the admin does not hold
  # workspace_privileges on for the test account. In the single-workspace seed,
  # we allocate a distinct display_id that is guaranteed not to resolve to a
  # workspace the caller has :edit_announcements / :create_announcements in.
  def non_accessible_workspace_id
    (primary_workspace_id.to_i + 9999)
  end

  # Cookie headers for an agent who does not have access to the target workspace.
  # Uses a fresh FactoryBot agent scoped only to the default workspace.
  def no_ws_access_headers
    user = create(:user, helpdesk_agent: 1)
    headers_for_user = headers.dup
    headers_for_user['HTTP_COOKIE'] = generate_cookie(user)
    headers_for_user
  end
end

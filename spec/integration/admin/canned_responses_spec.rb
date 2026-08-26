# frozen_string_literal: true

# Integration helpers under spec/support/integration/ are loaded by integration_spec_helper.
# spec_helper_selector defaults to spec_helper, which does not load that tree — require the
# files we need so this spec runs with either helper. HC-1: no require_relative to
# integration_spec_helper.
require Rails.root.join('spec/support/integration/base_api_helper.rb').to_s
require Rails.root.join('spec/support/integration/admin/canned_responses_crud_helpers.rb').to_s
require Rails.root.join('spec/support/integration/admin/canned_responses_crud_helpers/fixture_error.rb').to_s

# Converted from freshservice_automation/spec/ESM/Admin/canned_response/esm_canned_responses_spec.rb
#
# Tests canned response CRUD lifecycle (create, edit, move, delete) and placeholder
# content through the V2 read API.  The original ESM test drove the admin UI with Selenium;
# this spec verifies the same business outcomes via HTTP.
#
# Endpoints under test:
#   GET /api/v2/canned_response_folders           — list all folders
#   GET /api/v2/canned_response_folders/:id        — view a folder
#   GET /api/v2/canned_response_folders/:id/canned_responses — list responses in folder
#   GET /api/v2/canned_responses                   — list all responses
#   GET /api/v2/canned_responses/:id               — view a single response
#
# HC-1: No require_relative for integration_spec_helper.
# HC-2: Only Integration::* from spec/support/integration/.
# HC-3: CannedResponsesCrudHelpers provides model-level CRUD + API read wrappers.

CRCH = Integration::Admin::CannedResponsesCrudHelpers

RSpec.describe 'Canned Responses CRUD', type: :request do
  include Integration::Admin::CannedResponsesCrudHelpers

  before_all do
    @account = make_account_current
  end

  # +ActionDispatch::Integration::Runner+ delegates +headers+ to +response+ (nil before any
  # request). The global integration_spec_helper hook assigns Accept/Content-Type on +headers+,
  # so we must override with a real Hash — +let(:headers)+ can lose to the delegate in some
  # setups; an instance method always wins.
  def headers
    @integration_spec_default_headers ||= {}
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:admin_api_headers) do
    {
      'CONTENT_TYPE'  => 'application/json',
      'ACCEPT'        => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:ws_display_id) { Workspace.primary_workspace_display_id }

  before do
    @account.make_current
  end

  # ──────────────────────────────────────────────────────────────────
  #  Create canned response
  # ──────────────────────────────────────────────────────────────────

  describe 'create canned response under General folder' do
    it 'response appears in folder listing via v2 API', testID: '61632785' do
      @account.make_current
      cleanup_workspace_canned_records!(ws_display_id)
      _personal, general = ensure_default_folders(ws_display_id)

      title   = "canned responses #{SecureRandom.hex(4)}"
      message = "<div>message #{SecureRandom.hex(4)}</div>"

      build_canned_response!(
        title: title,
        content_html: message,
        folder: general,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      )

      crs = fetch_folder_crs_via_api(general.id, headers: admin_api_headers)
      expect(response).to have_http_status(:ok)

      created = crs.detect { |c| c['title'] == title }
      expect(created).to be_present
      expect(created['content_html']).to include(message.gsub(%r{</?div>}, ''))
      expect(created['folder_id']).to eq(general.id)
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  Create folder, create CR, move CR to General
  # ──────────────────────────────────────────────────────────────────

  describe 'create CR under new folder and move to General' do
    it 'CR moves to General folder and is no longer in original folder', testID: '61632786' do
      @account.make_current
      cleanup_workspace_canned_records!(ws_display_id)
      _personal, general = ensure_default_folders(ws_display_id)

      custom_folder = build_cr_folder!(
        name: "folder #{SecureRandom.hex(4)}",
        workspace_display_id: ws_display_id
      )

      title = "canned responses #{SecureRandom.hex(4)}"
      cr = build_canned_response!(
        title: title,
        content_html: '<div>move test</div>',
        folder: custom_folder,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      )

      crs_in_custom = fetch_folder_crs_via_api(custom_folder.id, headers: admin_api_headers)
      expect(crs_in_custom.detect { |c| c['title'] == title }).to be_present

      update_canned_response!(cr, folder: general)

      expect(no_cr_with_title_in_folder?(custom_folder.id, title, headers: admin_api_headers)).to be(true)

      crs_in_general = fetch_folder_crs_via_api(general.id, headers: admin_api_headers)
      expect(crs_in_general.detect { |c| c['title'] == title }).to be_present
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  Delete canned response
  # ──────────────────────────────────────────────────────────────────

  describe 'delete canned response' do
    it 'deleted CR not listed in General or Personal folders', testID: '61632789' do
      @account.make_current
      cleanup_workspace_canned_records!(ws_display_id)
      personal, general = ensure_default_folders(ws_display_id)

      title = "canned responses #{SecureRandom.hex(4)}"
      cr = build_canned_response!(
        title: title,
        content_html: '<div>to be deleted</div>',
        folder: general,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      )

      crs_before = fetch_folder_crs_via_api(general.id, headers: admin_api_headers)
      expect(crs_before.detect { |c| c['title'] == title }).to be_present

      destroy_canned_response!(cr)

      expect(no_cr_with_title_in_folder?(general.id, title, headers: admin_api_headers)).to be(true)
      expect(no_cr_with_title_in_folder?(personal.id, title, headers: admin_api_headers)).to be(true)
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  Canned response with valid placeholder syntax
  # ──────────────────────────────────────────────────────────────────

  describe 'canned response with valid placeholders' do
    it 'creates with valid placeholder syntax and content is preserved', testID: '61632797' do
      @account.make_current
      cleanup_workspace_canned_records!(ws_display_id)
      _personal, general = ensure_default_folders(ws_display_id)

      placeholders = CRCH::PLACEHOLDER_SAMPLES.sample(5)
      title   = "canned response with valid placeholder syntax @ #{SecureRandom.hex(4)}"
      content = build_placeholder_content(placeholders)

      cr = build_canned_response!(
        title: title,
        content_html: content,
        folder: general,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      )

      cr_data = fetch_cr_via_api(cr.id, headers: admin_api_headers)
      expect(cr_data).to be_present
      expect(cr_data['title']).to eq(title)

      placeholders.each do |placeholder|
        expect(cr_data['content_html']).to include("{{#{placeholder}}}")
      end
    end

    it 'updates with additional placeholders and all are preserved', testID: '61632798' do
      @account.make_current
      cleanup_workspace_canned_records!(ws_display_id)
      _personal, general = ensure_default_folders(ws_display_id)

      initial_placeholders = CRCH::PLACEHOLDER_SAMPLES.sample(5)
      title   = "canned response with valid placeholder syntax @ #{SecureRandom.hex(4)}"
      content = build_placeholder_content(initial_placeholders)

      cr = build_canned_response!(
        title: title,
        content_html: content,
        folder: general,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
      )

      added_placeholders = (CRCH::PLACEHOLDER_SAMPLES - initial_placeholders).sample(2)
      updated_content = build_placeholder_content(initial_placeholders + added_placeholders)
      updated_title = "#{title} Updated"
      update_canned_response!(cr, title: updated_title, content_html: updated_content)

      cr_data = fetch_cr_via_api(cr.id, headers: admin_api_headers)
      expect(cr_data).to be_present
      expect(cr_data['title']).to eq(updated_title)

      (initial_placeholders + added_placeholders).each do |placeholder|
        expect(cr_data['content_html']).to include("{{#{placeholder}}}")
      end
    end
  end
end

# --- Conversion summary (Canned Responses CRUD) ---
# Source: freshservice_automation/spec/ESM/Admin/canned_response/esm_canned_responses_spec.rb
#
# | testId    | Status  | Notes |
# |-----------|---------|-------|
# | 61632785  | Ported  | Create CR under General folder → verify via v2 API GET folder CRs |
# | 61632786  | Ported  | Create folder, create CR, move to General → verify folder listing changes via v2 API |
# | 61632787  | Skipped | Create folder UI: verifies folder heading text, "No responses in this folder" |
# |           |         | message, and "Create New" link tag — all are admin page DOM assertions with no |
# |           |         | API equivalent. |
# | 61632788  | Skipped | Edit CR + insert in ticket reply/note/forward. The edit itself is a form POST; |
# |           |         | the ticket insertion is a Selenium UI interaction. No write API for canned |
# |           |         | responses exists (v2 API is read-only). |
# | 61632789  | Ported  | Delete CR → verify absent from General and Personal folder listings via v2 API |
# | 61632790  | Skipped | Ticket detail view: verify deleted CR absent from ticket reply/note/forward CR |
# |           |         | picker. No API equivalent — requires browser interaction. |
# | 61632791  | Skipped | Ticket detail view: forward ticket to requester using CR content. No API |
# |           |         | equivalent for inserting CR into ticket forward. |
# | 61632792  | Skipped | Ticket detail view: forward ticket to agent using CR content. Same reason as |
# |           |         | 61632791. |
# | 61632793  | Skipped | Ticket detail view: verify placeholder rendering in forwarded ticket content. |
# |           |         | Placeholder substitution occurs in the UI/mailer layer, not queryable via API. |
# | 61632794  | Skipped | Ticket detail view: delete reply that contains CR. Ticket conversation deletion |
# |           |         | is a separate Selenium UI operation. |
# | 61632795  | Skipped | Ticket detail view: attachment through CR in ticket reply redactor. File upload |
# |           |         | + CR insertion in the reply editor is a UI-only interaction. |
# | 61632796  | Skipped | Ticket detail view: attachment through CR in ticket note redactor. Same reason |
# |           |         | as 61632795. |
# | 61632797  | Ported  | Create CR with valid placeholder syntax → verify placeholder strings preserved |
# |           |         | in content_html via v2 API. |
# | 61632798  | Ported  | Update CR with additional valid placeholders → verify all placeholders present |
# |           |         | in content_html via v2 API. |
# | 61632799  | Skipped | Invalid placeholder syntax error ribbon on create. The error highlighting is |
# |           |         | client-side JavaScript validation in the admin UI; no server-side API to test. |
# | 61632800  | Skipped | Invalid placeholder syntax error ribbon on update. Same reason as 61632799. |
#
# HC-1: No require_relative integration_spec_helper (type: :request + spec_helper_selector).
# HC-2: Only Integration::* under spec/support/integration/.
# HC-3: CannedResponsesCrudHelpers provides model CRUD + v2 API read wrappers; self-contained.
#
# Parity vs source ESM (esm_canned_responses_spec.rb):
# - 5 of 16 testIds ported. 11 skipped — require Selenium browser interaction (ticket detail
#   view, admin page DOM assertions, client-side JS validation) or write endpoints that only
#   exist as HTML form controllers (no JSON/API write path for canned responses).
# - Ported tests verify the same business outcomes (data persistence, folder membership,
#   placeholder preservation) through the v2 read API instead of the admin page UI.
# - Source test created CRs with attachments (gif_file.gif, png_file.png); attachment upload
#   requires multipart form submission to the helpdesk controller and is not replicated.

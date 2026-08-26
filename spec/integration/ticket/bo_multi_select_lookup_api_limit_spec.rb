# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'BO multi-select lookup v2 API limit', type: :request do
  include UsersHelper
  include TicketHelper
  include Itil::ChangeHelper
  # API helpers must be included last so HTTP create/update wins over factory helpers.
  include Integration::Core::ChangesApiHelper
  include Integration::Core::TicketApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end

  def limit_exceeded_message(field_name)
    I18n.t('validation.multi_select_lookup_limit_exceeded',
           field_name: field_name,
           limit: Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES)
  end

  def error_message_for_field(body, field_key)
    errors = body['errors'] || []
    entry = errors.find { |e| e['field'].to_s == field_key.to_s }
    entry&.dig('message')
  end

  def refresh_ticket_field_caches!
    @account.clear_ticket_fields_from_cache
    @account.clear_all_ticket_custom_fields if @account.respond_to?(:clear_all_ticket_custom_fields)
    Workspace.primary_workspace&.clear_ticket_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(
      account_id: @account.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id
    )
  end

  def refresh_change_field_caches!
    @account.clear_change_fields_from_cache
    @account.clear_change_multi_select_fields_from_cache if @account.respond_to?(:clear_change_multi_select_fields_from_cache)
    Workspace.primary_workspace&.clear_change_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(
      account_id: @account.id, entity: 'Itil::ChangeField', workspace_id: Workspace.primary_workspace_display_id
    )
  end

  before(:each) do
    restore_account_and_workspace_context!
    allow(@account).to receive(:ticket_lookup_field?).and_return(true)
    @account.enable_ticket_custom_lookup!
  end

  after(:each) do
    @account.clear_ticket_custom_lookup! if @account.ticket_custom_lookup?
  end

  describe 'POST /api/v2/tickets' do
    let(:bo_ticket_field) do
      restore_account_and_workspace_context!
      create_multi_lookup_field(
        data_source: 'bo_1',
        bo_id: 1,
        field_alias: "bo_mlk_ticket_#{SecureRandom.hex(4)}"
      ).tap { refresh_ticket_field_caches! }
    end
    let(:field_key) { bo_ticket_field.field_display_name }

    it 'returns 400 with an explicit limit message when more than 50 BO values are submitted', testID: 'TC-61827546' do
      create_ticket(
        subject: "BO multi-select limit #{SecureRandom.hex(4)}",
        description: '<p>FS-360464 integration</p>',
        email: admin_user.email,
        status: 2,
        priority: 2,
        headers: api_headers,
        custom_fields: { field_key => (1..51).to_a }
      )

      expect(response).to have_http_status(:bad_request),
                          "expected 400, got #{response.status}: #{response.body}"
      body = JSON.parse(response.body)
      expect(error_message_for_field(body, field_key)).to eq(limit_exceeded_message(field_key))
    end
  end

  describe 'POST /api/v2/changes' do
    let(:bo_change_field) do
      restore_account_and_workspace_context!
      create_change_multi_lookup_field(
        data_source: 'bo_1',
        bo_id: 1,
        field_alias: "bo_mlk_change_#{SecureRandom.hex(4)}"
      ).tap { refresh_change_field_caches! }
    end
    let(:field_key) { bo_change_field.field_display_name }

    it 'returns 400 with an explicit limit message when more than 50 BO values are submitted', testID: 'TC-61827549' do
      create_change(
        subject: "BO multi-select change limit #{SecureRandom.hex(4)}",
        description: '<p>FS-360464 integration</p>',
        requester_id: admin_user.id,
        headers: api_headers,
        custom_fields: { field_key => (1..51).to_a }
      )

      expect(response).to have_http_status(:bad_request),
                          "expected 400, got #{response.status}: #{response.body}"
      body = JSON.parse(response.body)
      expect(error_message_for_field(body, field_key)).to eq(limit_exceeded_message(field_key))
    end
  end

  describe 'PUT /api/v2/changes/:id' do
    let(:bo_change_field) do
      restore_account_and_workspace_context!
      create_change_multi_lookup_field(
        data_source: 'bo_1',
        bo_id: 1,
        field_alias: "bo_mlk_change_upd_#{SecureRandom.hex(4)}"
      ).tap { refresh_change_field_caches! }
    end
    let(:field_key) { bo_change_field.field_display_name }

    it 'returns 400 with an explicit limit message when updating with more than 50 BO values', testID: 'TC-61827548' do
      change = build_change(workspace_id: Workspace.primary_workspace_display_id)
      change.save!
      refresh_change_field_caches!

      put "/api/v2/changes/#{change.display_id}",
          params: {
            type: 'CHANGE',
            change: {
              workspace_id: Workspace.primary_workspace_display_id,
              planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
              planned_end_date: (Time.zone.now + 2.days).utc.iso8601,
              custom_fields: { field_key => (1..51).to_a }
            }
          }.to_json,
          headers: api_headers

      expect(response).to have_http_status(:bad_request),
                          "expected 400, got #{response.status}: #{response.body}"
      body = JSON.parse(response.body)
      expect(error_message_for_field(body, field_key)).to eq(limit_exceeded_message(field_key))
    end
  end

  private

  def restore_account_and_workspace_context!
    @account.make_current
    Workspace.primary_workspace&.make_current
  end
end

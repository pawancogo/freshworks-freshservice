# frozen_string_literal: true

# Integration coverage for FS-337430:
#
# TC-61828044 — "Verify Donut Pie Chart Categorised by excludes Ticket dropdown
# fields that belonged only to an archived workspace."
# https://freshworks.freshrelease.com/FS/test-cases/TC-61828044
#
# Validates the full HTTP contract of `widget_data_preview` (Donut/Pie chart
# configuration) after a non-primary workspace has been archived — the
# `category` payload must omit any ticket dropdown owned only by an archived
# workspace, while still emitting fields from active workspaces and
# account-scoped (workspace_id nil) fields. Per repo policy
# (.cursor/rules/generate_request_specs.mdc) this is the sole spec for the
# fix — request specs (type: :request) supersede controller specs for new
# coverage.

RSpec.describe 'Dashboard widget_data_preview archived workspace exclusion', type: :request do
  # The shared test account ships a seeded admin used by other integration
  # specs (see spec/integration/user/contacts_spec.rb).
  let(:user)    { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  let(:active_ws_field) do
    instance_double(Helpdesk::TicketField,
                     field_type: 'custom_dropdown',
                     dom_type: 'dropdown',
                     name: 'cf_active_ws_field',
                     translated_label: 'Active WS Field',
                     workspace_id: 2,
                     all_multi_select_field?: false,
                     is_default_field?: false)
  end

  let(:archived_ws_field) do
    instance_double(Helpdesk::TicketField,
                     field_type: 'custom_dropdown',
                     dom_type: 'dropdown',
                     name: 'cf_archived_ws_field',
                     translated_label: 'Archived WS Field',
                     workspace_id: 99,
                     all_multi_select_field?: false,
                     is_default_field?: false)
  end

  # workspace_id: nil exercises the `workspace_id.present?` short-circuit in
  # board_concern.rb:227 so the new guard line keeps full branch coverage
  # (single-workspace / account-scoped fields must never be filtered out).
  let(:global_field) do
    instance_double(Helpdesk::TicketField,
                     field_type: 'custom_dropdown',
                     dom_type: 'dropdown',
                     name: 'cf_global_field',
                     translated_label: 'Global Field',
                     workspace_id: nil,
                     all_multi_select_field?: false,
                     is_default_field?: false)
  end

  before do
    headers['Authorization'] = generate_authorization_header(user)
    # Stub the cache helpers at the class level — the `current_account` the
    # controller resolves per request is not necessarily the same Account
    # instance available at before-block time, so the stub must apply to any
    # Account instance the request thread ends up materialising.
    allow_any_instance_of(Account).to receive(:archived_ws_ids_from_cache).and_return([99])
    allow_any_instance_of(Account).to receive(:active_ticket_fields_from_cache)
      .and_return([active_ws_field, archived_ws_field, global_field])
  end

  # Classification: High Importance
  # Type: Edge Case
  # Scenario: After archiving a non-primary workspace, the widget_data_preview
  #           category response must omit ticket dropdown fields owned only by
  #           the archived workspace, while still emitting fields from active
  #           workspaces and account-scoped (workspace_id nil) fields.
  # Impact: Prevents stale / duplicate field labels in Dashboard Donut/Pie
  #         chart widget configuration after workspace archival or MSP v1
  #         uplift (the L3 customer scenario in FS-337430), without
  #         regressing single-workspace or account-scoped field visibility.
  it 'omits archived-workspace ticket dropdowns while keeping active and account-scoped fields', testID: '61828044' do
    get '/api/_/dashboards/default/widget_data_preview',
        params: { type: 'piechart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket] },
        headers: headers

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to start_with('application/json')

    json = JSON.parse(response.body)
    expect(json['category']).to be_an(Array)

    category_values = json['category'].map { |entry| entry['value'] }
    expect(category_values).to include('cf_active_ws_field')
    expect(category_values).to include('cf_global_field')
    expect(category_values).not_to include('cf_archived_ws_field')
  end
end

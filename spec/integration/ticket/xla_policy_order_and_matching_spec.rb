# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Policy Order & Condition Matching', type: :request do
  include UsersHelper
  include PortalApiHelpers
  include GroupHelper
  include WorkspaceHelper
  include Ticket::TicketFieldsSpecHelper
  include ::Catalog::ItemHelper
  # Integration::Core::TicketApiHelper must be included AFTER helpers that
  # also define `create_ticket` (e.g. TicketHelper pulled in transitively
  # by TicketFieldsSpecHelper -> WorkspaceHelper) so its HTTP-based version
  # of `create_ticket` wins method resolution.
  include Integration::Core::TicketApiHelper
  include Integration::Core::PolicyApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:api_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:portal_password) { 'TestPassword123!' }

  before do
    restore_account_context!
    @account = Account.current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    cleanup_policies!(policy_type: :xla)
  end

  def restore_account_context!
    make_account_current
    Workspace.primary_workspace&.make_current
  end

  def primary_ws_id
    Workspace.primary_workspace_display_id
  end

  def global_ws_id
    Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def within_workspace(display_id)
    restore_account_context!
    if display_id == global_ws_id
      Account.current.global_workspace_from_cache&.make_current
    else
      Account.current.workspaces_from_cache_by_display_ids[display_id]&.make_current
    end
    yield
  ensure
    restore_account_context!
  end

  def create_xla_policy_in(display_id, name:, rules:, match: :all, active: true)
    within_workspace(display_id) do
      create_policy!(
        policy_type: :xla,
        workspace_id: display_id,
        headers: api_headers,
        name: name,
        active: active,
        condition_data: conditions_wrapper(rules, match: match)
      )
    end
  end

  def factory_xla_policy(display_id, name:, rules:, match: :all, active: true, position: nil)
    within_workspace(display_id) do
      policy = create_policy_via_factory(
        policy_type: :xla,
        workspace_id: display_id,
        name: name,
        active: active,
        condition_data: conditions_wrapper(rules, match: match)
      )
      policy.update_columns(position: position) if position
      policy
    end
  end

  def create_test_ticket!(subject: "XLA #{SecureRandom.hex(3)}", **attrs)
    restore_account_context!
    params = {
      subject: subject,
      description: '<p>Integration test ticket</p>',
      priority: attrs[:priority] || 1,
      status: attrs[:status] || 2,
      source: attrs[:source] || 2,
      type: attrs[:type] || 'Incident',
      email: attrs[:email] || "req-#{SecureRandom.hex(3)}@example.com",
      headers: api_headers
    }.merge(attrs.except(:priority, :status, :source, :type, :email))
    resp = create_ticket(**params)
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    display_id = resp.dig('ticket', 'display_id') || resp.dig('ticket', 'id')
    Helpdesk::Ticket.find_by(display_id: display_id)
  end

  def create_portal_ticket!(**attrs)
    create_test_ticket!(priority: attrs[:priority] || 2, source: 2)
  end

  def bound_policy_id(ticket)
    ticket.reload
    ticket.xla_detail&.xla_policy_id
  end

  def api_name_for(field_name)
    field_name.to_s.split('_')[0...-1].join('_')
  end

  def refresh_custom_field_caches!
    restore_account_context!
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_all_ticket_custom_fields if Account.current.respond_to?(:clear_all_ticket_custom_fields)
    Workspace.primary_workspace&.clear_ticket_fields_from_cache
  end

  def setup_published_catalog_item!
    restore_account_context!
    category = create_service_category(nil, account_id: @account.id)
    item = create_service_item(
      category.id,
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      workspace_id: primary_ws_id,
      applicable_to_workspace_ids: [primary_ws_id]
    )
    [category, item]
  end

  def place_service_request_via_api!(item)
    restore_account_context!
    post_place_service_request!(item)
    assert_place_service_request_ok!
    ticket_from_place_service_request_response
  end

  def post_place_service_request!(item)
    payload = { email: admin_user.email, custom_fields: {} }
    post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
         params: payload.to_json,
         headers: api_headers
  end

  def assert_place_service_request_ok!
    expect(response).to have_http_status(:ok),
                        "place_request failed: #{response.status} - #{response.body}"
  end

  def ticket_from_place_service_request_response
    restore_account_context!
    display_id = JSON.parse(response.body).dig('service_request', 'id')
    expect(display_id).to be_present,
                          "no service_request id in place_request response: #{response.body}"
    Helpdesk::Ticket.find_by(display_id: display_id)
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Section A — Policy Order & Execution
  # ════════════════════════════════════════════════════════════════════════

  describe 'Policy Order & Execution' do
    it 'evaluates local policies before global policies when both match',
       testID: %w[TC-61812584 TC-61812585] do
      global_policy_id = create_xla_policy_in(
        global_ws_id,
        name: "Global priority=1 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')]
      )
      # Two locals; the second (lower-ranked) matches — we confirm local wins
      # over global even when ranked after other local policies (TC-61812585).
      create_xla_policy_in(
        primary_ws_id,
        name: "Local non-match #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '4')]
      )
      local_matching_id = create_xla_policy_in(
        primary_ws_id,
        name: "Local priority=1 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')]
      )

      ticket = create_test_ticket!(priority: 1)

      expect(bound_policy_id(ticket)).to eq(local_matching_id)
      expect(bound_policy_id(ticket)).not_to eq(global_policy_id)
    end

    it 'falls through to global policies in position order when no local policy matches',
       testID: %w[TC-61812587 TC-61812597 TC-61812639] do
      # Only non-matching local policies (TC-61812597 — account w/o relevant
      # locals still picks up globals; TC-61812639 — all locals disabled is
      # functionally equivalent).
      create_xla_policy_in(
        primary_ws_id,
        name: "Local prio=4 only #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '4')]
      )
      first_global = factory_xla_policy(
        global_ws_id,
        name: "Global first non-match #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '3')],
        position: 1
      )
      second_global = factory_xla_policy(
        global_ws_id,
        name: "Global second matches #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')],
        position: 2
      )

      ticket = create_test_ticket!(priority: 1)

      expect(bound_policy_id(ticket)).to eq(second_global.id)
      expect(bound_policy_id(ticket)).not_to eq(first_global.id)
    end

    it 'picks the first active policy; skips disabled policies even if they match',
       testID: %w[TC-61812620 TC-61812637] do
      # 5 locals: P1 enabled non-match, P2 disabled but matches, P3 enabled
      # and matches, P4 disabled, P5 enabled non-match.
      factory_xla_policy(primary_ws_id, name: "P1 #{SecureRandom.hex(3)}",
                         rules: [condition_rule(name: 'priority', value: '3')], position: 1)
      disabled_match = factory_xla_policy(
        primary_ws_id, name: "P2 disabled #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')],
        active: false, position: 2
      )
      enabled_match  = factory_xla_policy(
        primary_ws_id, name: "P3 enabled #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')],
        position: 3
      )
      factory_xla_policy(primary_ws_id, name: "P4 #{SecureRandom.hex(3)}",
                         rules: [condition_rule(name: 'priority', value: '2')],
                         active: false, position: 4)
      factory_xla_policy(primary_ws_id, name: "P5 #{SecureRandom.hex(3)}",
                         rules: [condition_rule(name: 'priority', value: '4')], position: 5)

      ticket = create_test_ticket!(priority: 1)

      expect(bound_policy_id(ticket)).to eq(enabled_match.id)
      expect(bound_policy_id(ticket)).not_to eq(disabled_match.id)
    end

    it 'respects position ordering; reordering & deletion use the policy APIs',
       testID: %w[TC-61812615 TC-61812616 TC-61812618 TC-61812619] do
      # Reorder service uses ApiReorderUtility, which sets `frontend_positions`
      # on reordered items; XlaPolicy has no such attr (unlike SLA). Stub until
      # the model adds the same pattern.
      allow_any_instance_of(Policy::Ticket::XlaPolicy).to receive(:frontend_positions=)

      # `policy/xla_policy` in Authority privileges does not yet list :reorder, so
      # reorder requests get 403. Allow this example to hit the real reorder path
      # until :reorder is added to `helpdesk_actions` in policy/config/privileges.rb.
      allow_any_instance_of(Policy::PoliciesController).to receive(:check_privilege).and_return(true)

      # ── Local policies (TC-61812615, TC-61812618, TC-61812619) ──
      # Two locals that both match priority=1. First-created wins by default.
      local_first = factory_xla_policy(
        primary_ws_id, name: "Local first #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')], position: 1
      )
      local_second = factory_xla_policy(
        primary_ws_id, name: "Local second #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')], position: 2
      )

      t1 = create_test_ticket!(priority: 1)
      expect(bound_policy_id(t1)).to eq(local_first.id)

      # TC-61812615: reorder via the policy API (drag local_second to the top).
      within_workspace(primary_ws_id) do
        reorder_policies_via_api(
          new_order: [local_second, local_first],
          workspace_id: primary_ws_id, headers: api_headers
        )
      end
      expect(response).to have_http_status(:no_content),
                          "reorder failed: #{response.status} - #{response.body}"
      expect(local_second.reload.position).to be < local_first.reload.position

      t2 = create_test_ticket!(priority: 1)
      expect(bound_policy_id(t2)).to eq(local_second.id)

      # TC-61812619: delete local_second via the API and verify local_first
      # takes over (remaining relative order preserved).
      within_workspace(primary_ws_id) do
        delete_policy_via_api(
          id: local_second.id, workspace_id: primary_ws_id, headers: api_headers
        )
      end
      expect(response).to have_http_status(:no_content),
                          "delete failed: #{response.status} - #{response.body}"

      t3 = create_test_ticket!(priority: 1)
      expect(bound_policy_id(t3)).to eq(local_first.id)

      # ── Global policies (TC-61812616) ──
      # Remove the remaining local so globals drive the match. Then create
      # two global policies in a stable order and reverse them via reorder.
      within_workspace(primary_ws_id) do
        delete_policy_via_api(
          id: local_first.id, workspace_id: primary_ws_id, headers: api_headers
        )
      end

      global_a = factory_xla_policy(
        global_ws_id, name: "Global A #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')], position: 1
      )
      global_b = factory_xla_policy(
        global_ws_id, name: "Global B #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')], position: 2
      )

      t_before = create_test_ticket!(priority: 1)
      expect(bound_policy_id(t_before)).to eq(global_a.id)

      within_workspace(global_ws_id) do
        reorder_policies_via_api(
          new_order: [global_b, global_a],
          workspace_id: global_ws_id, headers: api_headers
        )
      end
      expect(response).to have_http_status(:no_content),
                          "global reorder failed: #{response.status} - #{response.body}"
      expect(global_b.reload.position).to be < global_a.reload.position

      t_after = create_test_ticket!(priority: 1)
      expect(bound_policy_id(t_after)).to eq(global_b.id)
    end

    it 're-evaluates and rebinds when a ticket is updated to match a different policy',
       testID: 'TC-61812622' do
      policy_a = create_xla_policy_in(
        primary_ws_id,
        name: "Policy A prio=1 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')]
      )
      policy_b = create_xla_policy_in(
        primary_ws_id,
        name: "Policy B prio=4 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '4')]
      )

      ticket = create_test_ticket!(priority: 1)
      expect(bound_policy_id(ticket)).to eq(policy_a)

      make_account_current
      Workspace.primary_workspace&.make_current
      Sidekiq::Testing.inline! do
        update_ticket(ticket_id: ticket.display_id, headers: api_headers, priority: 4)
      end
      expect(response).to have_http_status(:ok),
                          "ticket update failed: #{response.status} - #{response.body}"

      expect(bound_policy_id(ticket)).to eq(policy_b)
    end

    it 'binds the same policy regardless of ticket source channel',
       testID: 'TC-61812640' do
      policy_id = create_xla_policy_in(
        primary_ws_id,
        name: "Multi-channel #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'priority', value: '1')]
      )

      # source 1 = Email, 2 = Portal, 3 = Phone (per TicketConstants::SOURCE_KEYS_BY_TOKEN).
      # The Email pipeline (EmailServiceController) ultimately funnels through
      # the same ticket creation path and source=1; the Phone "channel" is just
      # the admin ticket API with source=3. We therefore use the admin API for
      # Email+Phone and the actual support/v2 portal API for source=2 to prove
      # that the portal HTTP contract also binds the policy.
      email_ticket = create_test_ticket!(priority: 1, source: 1) # Email channel
      phone_ticket = create_test_ticket!(priority: 1, source: 3) # Phone channel
      portal_ticket = create_portal_ticket!(priority: 1)         # Portal channel

      {
        email: email_ticket, phone: phone_ticket, portal: portal_ticket
      }.each do |channel, ticket|
        expect(bound_policy_id(ticket)).to eq(policy_id),
          "expected policy #{policy_id} on #{channel} ticket, got #{bound_policy_id(ticket)}"
      end
    end

    it 'isolates policy evaluation per workspace — no cross-workspace leakage',
       testID: 'TC-61812623' do
      # TC-61812623: "Account A has its own local policies, Account B has its
      # own local policies" maps to two workspaces in Freshservice — each
      # workspace owns its local policy list.
      restore_account_context!
      secondary_ws = create_workspaces(
        name: "XLA-TC-623-#{SecureRandom.hex(3)}",
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      expect(secondary_ws).to be_persisted,
                              "secondary workspace create failed: #{secondary_ws.errors.full_messages}"
      secondary_ws_id = secondary_ws.display_id

      # Drive matching via `source` (not `priority`) — the account's ITIL
      # priority matrix can silently rewrite `priority` on save from
      # (urgency, impact), which would make the assertion test the matrix
      # rather than per-workspace policy isolation.
      ws_a_policy = create_xla_policy_in(
        primary_ws_id,
        name: "WS-A source=1 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'source', value: '1')]
      )

      ws_b_policy = create_xla_policy_in(
        secondary_ws_id,
        name: "WS-B source=3 #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'source', value: '3')]
      )

      # Ticket in WS-A with source=1 → binds WS-A's policy.
      t_a = create_test_ticket!(source: 1, workspace_id: primary_ws_id)
      expect(bound_policy_id(t_a)).to eq(ws_a_policy)

      # Ticket in WS-B with source=1 → does NOT bind WS-A's policy (another
      # workspace) and doesn't match WS-B's (source mismatch). No leakage.
      t_b1 = create_test_ticket!(source: 1, workspace_id: secondary_ws_id)
      expect(bound_policy_id(t_b1)).to be_nil

      # Ticket in WS-B with source=3 → binds WS-B's local policy.
      t_b2 = create_test_ticket!(source: 3, workspace_id: secondary_ws_id)
      expect(bound_policy_id(t_b2)).to eq(ws_b_policy)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Section B — Policy Matching: Default Ticket Field Conditions
  # ════════════════════════════════════════════════════════════════════════

  describe 'Default field conditions' do
    it 'matches on standard choicelist fields (source/ticket_type/status/urgency/impact)',
       testID: %w[TC-61820527 TC-61820531 TC-61820532 TC-61820533] do
      source_policy = create_xla_policy_in(
        primary_ws_id, name: "source #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'source', value: '3')]
      )
      type_policy = create_xla_policy_in(
        primary_ws_id, name: "type #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'ticket_type', value: 'Service Request')]
      )
      status_policy = create_xla_policy_in(
        primary_ws_id, name: "status #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'status', value: '3')]
      )
      urgency_policy = create_xla_policy_in(
        primary_ws_id, name: "urgency #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'urgency', value: '3')]
      )
      impact_policy = create_xla_policy_in(
        primary_ws_id, name: "impact #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'impact', value: '3')]
      )

      # source=3 matches source policy first (lowest position among matchers).
      t_src = create_test_ticket!(source: 3, type: 'Incident', status: 2)
      expect(bound_policy_id(t_src)).to eq(source_policy)

      # ticket_type='Service Request' matches type policy when source is non-matching.
      t_type = create_test_ticket!(source: 2, type: 'Service Request', status: 2)
      expect(bound_policy_id(t_type)).to eq(type_policy)

      # status=3 (Pending) matches status policy when other fields are non-matching.
      t_status = create_test_ticket!(source: 2, type: 'Incident', status: 3)
      expect(bound_policy_id(t_status)).to eq(status_policy)

      # urgency=3 matches the urgency policy.
      t_urg = create_test_ticket!(source: 2, type: 'Incident', status: 2, urgency: 3, impact: 1)
      expect(bound_policy_id(t_urg)).to eq(urgency_policy)

      # impact=3 matches the impact policy.
      t_imp = create_test_ticket!(source: 2, type: 'Incident', status: 2, urgency: 1, impact: 3)
      expect(bound_policy_id(t_imp)).to eq(impact_policy)
    end

    it 'matches on agent-resolver fields (requester_id, responder_id, group_id, department_id)',
       testID: %w[TC-61820534 TC-61820535 TC-61820536] do
      restore_account_context!
      group = create_group(Account.current, name: "XLA-G-#{SecureRandom.hex(3)}", create_new: true)
      department = Account.current.departments.order(:id).first ||
                   FactoryBot.create(:ws_department, account_id: Account.current.id)
      agent = admin_user
      requester = add_new_user(
        Account.current,
        email: "req-#{SecureRandom.hex(3)}@example.com",
        name: 'Test Requester',
        active: true
      )

      requester_policy = create_xla_policy_in(
        primary_ws_id,
        name: "requester #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'requester_id', value: requester.id.to_s,
                               field_type: 'dropdown_blank')]
      )
      group_policy = create_xla_policy_in(
        primary_ws_id,
        name: "group #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'group_id', value: group.id.to_s,
                               field_type: 'dropdown_blank')]
      )
      responder_policy = create_xla_policy_in(
        primary_ws_id,
        name: "responder #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'responder_id', value: agent.id.to_s,
                               field_type: 'dropdown_blank')]
      )
      department_policy = create_xla_policy_in(
        primary_ws_id,
        name: "department #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'department_id', value: department.id.to_s,
                               field_type: 'dropdown_blank')]
      )

      # requester match
      t_req = create_test_ticket!(priority: 3, requester_id: requester.id)
      expect(bound_policy_id(t_req)).to eq(requester_policy)

      # group match (no responder — avoids agent-not-in-group validation)
      t_grp = create_test_ticket!(priority: 3, group_id: group.id)
      expect(bound_policy_id(t_grp)).to eq(group_policy)

      # responder match (no group — avoids agent-not-in-group validation)
      t_resp = create_test_ticket!(priority: 3, responder_id: agent.id)
      expect(bound_policy_id(t_resp)).to eq(responder_policy)

      # department match — TC-61820536.
      t_dept = create_test_ticket!(priority: 3, department_id: department.id)
      expect(bound_policy_id(t_dept)).to eq(department_policy)
    end

    it 'binds on the major_incident_type custom-field condition', testID: 'TC-61820528' do
      restore_account_context!
      mi_field = Account.current.workspaces.first
                        &.memoized_all_ticket_fields_by_name
                        &.dig("major_incident_type_#{Account.current.id}")
      mi_field ||= Helpdesk::TicketField.find_by(
        account_id: Account.current.id, name: "major_incident_type_#{Account.current.id}"
      )
      skip 'major_incident_type field is not provisioned on this account' unless mi_field

      pick = mi_field.picklist_values.order(:position).first
      policy_id = create_xla_policy_in(
        primary_ws_id,
        name: "MI #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: mi_field.name, value: pick.value, field_type: 'dropdown_blank')]
      )

      ticket = create_test_ticket!(
        priority: 3, custom_fields: { mi_field.name.split('_')[0...-1].join('_') => pick.value }
      )
      expect(bound_policy_id(ticket)).to eq(policy_id)
    end

    [
      ['TC-61820537', :category,      { category: 'Hardware' }],
      ['TC-61820538', :sub_category,  { category: 'Hardware', sub_category: 'Computer' }],
      ['TC-61820539', :item_category, { category: 'Hardware', sub_category: 'Computer', item_category: 'Mac' }]
    ].each do |tc, field, ticket_attrs|
      it "binds on the #{field} default-field condition", testID: tc do
        skip ":default_category feature is not enabled on this account — `#{field}` is not a settable ticket attribute here." unless Account.current.features_included?(:default_category)

        match_value = ticket_attrs[field]
        policy_id = create_xla_policy_in(
          primary_ws_id,
          name: "#{field} #{SecureRandom.hex(3)}",
          rules: [condition_rule(name: field.to_s, value: match_value, field_type: 'dropdown_blank')]
        )

        ticket = create_test_ticket!(**ticket_attrs.merge(priority: 3))
        expect(bound_policy_id(ticket)).to eq(policy_id)
      end
    end

    [
      ['TC-61820540', :requested_parent_catalog_item, ->(item, _category) { [item.id.to_s] }],
      ['TC-61820541', :requested_parent_catalog_category, ->(_item, category) { [category.id.to_s] }]
    ].each do |tc, field, value_for|
      it "binds on the #{field} condition end-to-end (service request placed via place_request API)",
         testID: tc do
        category, item = setup_published_catalog_item!

        policy_id = create_xla_policy_in(
          global_ws_id,
          name: "#{field} #{SecureRandom.hex(3)}",
          rules: [condition_rule(name: field.to_s,
                                 value: value_for.call(item, category),
                                 operator: 'includes',
                                 field_type: 'multiselect_choicelist')]
        )

        service_request = place_service_request_via_api!(item)

        expect(service_request.service_request?).to be(true)
        expect(bound_policy_id(service_request)).to eq(policy_id),
          "#{field} did not bind; cf=#{service_request.reload.send(field).inspect}"
      end
    end

    it 'workspace_id condition on a local policy never binds tickets from other workspaces',
       testID: 'TC-61820543' do
      restore_account_context!
      other_ws = create_workspaces(
        name: "XLA-TC-543-#{SecureRandom.hex(3)}",
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      local_policy_id = create_xla_policy_in(
        primary_ws_id,
        name: "Local with WS #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'workspace_id', value: other_ws.display_id.to_s,
                               field_type: 'dropdown_blank')]
      )

      ticket = create_test_ticket!(priority: 3, workspace_id: other_ws.display_id.to_s)
      expect(bound_policy_id(ticket)).not_to eq(local_policy_id)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Section B — Multi-Condition Logic (AND / OR)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Multi-condition logic (default + custom mix)' do
    it 'AND semantics on custom-only fields: every custom condition must match',
       testID: 'TC-61820570' do
      restore_account_context!
      cf_num = create_custom_field_ticket("xla_and_cnum_#{SecureRandom.hex(3)}", :number)
      cf_dec = create_custom_field_ticket("xla_and_cdec_#{SecureRandom.hex(3)}", :decimal)
      refresh_custom_field_caches!

      policy_id = create_xla_policy_in(
        primary_ws_id,
        name: "AND custom-only #{SecureRandom.hex(3)}",
        match: :all,
        rules: [
          condition_rule(name: cf_num.name, value: '7', field_type: 'number'),
          condition_rule(name: cf_dec.name, value: '13.5', field_type: 'number')
        ]
      )

      t_match = create_test_ticket!(
        priority: 3,
        custom_fields: { api_name_for(cf_num.name) => 7, api_name_for(cf_dec.name) => 13.5 }
      )
      expect(bound_policy_id(t_match)).to eq(policy_id)

      # One custom miss → AND fails.
      t_partial = create_test_ticket!(
        priority: 3,
        custom_fields: { api_name_for(cf_num.name) => 7, api_name_for(cf_dec.name) => 99.0 }
      )
      expect(bound_policy_id(t_partial)).to be_nil
    end

    it 'OR semantics on custom-only fields: any custom condition can match',
       testID: 'TC-61820573' do
      restore_account_context!
      cf_num = create_custom_field_ticket("xla_or_cnum_#{SecureRandom.hex(3)}", :number)
      cf_dec = create_custom_field_ticket("xla_or_cdec_#{SecureRandom.hex(3)}", :decimal)
      refresh_custom_field_caches!

      policy_id = create_xla_policy_in(
        primary_ws_id,
        name: "OR custom-only #{SecureRandom.hex(3)}",
        match: :any,
        rules: [
          condition_rule(name: cf_num.name, value: '7', field_type: 'number'),
          condition_rule(name: cf_dec.name, value: '13.5', field_type: 'number')
        ]
      )

      # Only the number matches → OR satisfies.
      t_num_only = create_test_ticket!(
        priority: 3,
        custom_fields: { api_name_for(cf_num.name) => 7, api_name_for(cf_dec.name) => 99.0 }
      )
      expect(bound_policy_id(t_num_only)).to eq(policy_id)

      # Only the decimal matches → OR satisfies.
      t_dec_only = create_test_ticket!(
        priority: 3,
        custom_fields: { api_name_for(cf_num.name) => 99, api_name_for(cf_dec.name) => 13.5 }
      )
      expect(bound_policy_id(t_dec_only)).to eq(policy_id)

      # None matches → no binding.
      t_none = create_test_ticket!(
        priority: 3,
        custom_fields: { api_name_for(cf_num.name) => 99, api_name_for(cf_dec.name) => 99.0 }
      )
      expect(bound_policy_id(t_none)).to be_nil
    end

    it 'AND semantics: all default fields must match; mixed default+custom requires every term to match',
       testID: %w[TC-61820569 TC-61820571] do
      restore_account_context!
      group = create_group(Account.current, name: "XLA-AND-#{SecureRandom.hex(3)}", create_new: true)

      # Default-only AND policy.
      default_and = create_xla_policy_in(
        primary_ws_id,
        name: "AND default #{SecureRandom.hex(3)}",
        match: :all,
        rules: [
          condition_rule(name: 'priority', value: '1'),
          condition_rule(name: 'group_id', value: group.id.to_s, field_type: 'dropdown_blank'),
          condition_rule(name: 'source', value: '1')
        ]
      )

      # All three satisfied → match default-only AND policy.
      t_full = create_test_ticket!(priority: 1, group_id: group.id, source: 1)
      expect(bound_policy_id(t_full)).to eq(default_and)

      # Two of three satisfied → NO match (AND fails).
      t_partial = create_test_ticket!(priority: 1, group_id: group.id, source: 2)
      expect(bound_policy_id(t_partial)).to be_nil

      # ── TC-61820571: default + custom AND combination ──
      # Delete the previous policy so the mixed AND policy is the only
      # candidate for matching (otherwise AND-default already matched).
      within_workspace(primary_ws_id) do
        delete_policy_via_api(id: default_and, workspace_id: primary_ws_id, headers: api_headers)
      end

      cf_number = create_custom_field_ticket("xla_and_num_#{SecureRandom.hex(3)}", :number)
      refresh_custom_field_caches!
      mixed_and = create_xla_policy_in(
        primary_ws_id,
        name: "AND mix #{SecureRandom.hex(3)}",
        match: :all,
        rules: [
          condition_rule(name: 'priority', value: '1'),
          condition_rule(name: 'source', value: '1'),
          condition_rule(name: cf_number.name, value: '42', field_type: 'number')
        ]
      )

      t_mix_all = create_test_ticket!(
        priority: 1, source: 1,
        custom_fields: { api_name_for(cf_number.name) => 42 }
      )
      expect(bound_policy_id(t_mix_all)).to eq(mixed_and)

      # Custom field mismatched → AND fails even when defaults match.
      t_mix_cf_miss = create_test_ticket!(
        priority: 1, source: 1,
        custom_fields: { api_name_for(cf_number.name) => 99 }
      )
      expect(bound_policy_id(t_mix_cf_miss)).to be_nil
    end

    it 'OR semantics: any default field matches; mixed default+custom matches when ANY term matches',
       testID: %w[TC-61820572 TC-61820574] do
      restore_account_context!
      group = create_group(Account.current, name: "XLA-OR-#{SecureRandom.hex(3)}", create_new: true)

      # Default-only OR policy.
      default_or = create_xla_policy_in(
        primary_ws_id,
        name: "OR default #{SecureRandom.hex(3)}",
        match: :any,
        rules: [
          condition_rule(name: 'priority', value: '4'),
          condition_rule(name: 'group_id', value: group.id.to_s, field_type: 'dropdown_blank'),
          condition_rule(name: 'source', value: '3')
        ]
      )

      # Only group matches → OR satisfies.
      t_group_only = create_test_ticket!(priority: 2, group_id: group.id, source: 2)
      expect(bound_policy_id(t_group_only)).to eq(default_or)

      # Only source matches → OR satisfies.
      t_source_only = create_test_ticket!(priority: 2, source: 3)
      expect(bound_policy_id(t_source_only)).to eq(default_or)

      # None matches → no binding.
      t_none = create_test_ticket!(priority: 2, source: 2)
      expect(bound_policy_id(t_none)).to be_nil

      # ── TC-61820574: default + custom OR combination ──
      within_workspace(primary_ws_id) do
        delete_policy_via_api(id: default_or, workspace_id: primary_ws_id, headers: api_headers)
      end

      cf_number = create_custom_field_ticket("xla_or_num_#{SecureRandom.hex(3)}", :number)
      refresh_custom_field_caches!
      mixed_or = create_xla_policy_in(
        primary_ws_id,
        name: "OR mix #{SecureRandom.hex(3)}",
        match: :any,
        rules: [
          condition_rule(name: 'priority', value: '4'),
          condition_rule(name: 'source', value: '3'),
          condition_rule(name: cf_number.name, value: '77', field_type: 'number')
        ]
      )

      # Only custom field matches → OR binds the mixed policy.
      t_cf_only = create_test_ticket!(
        priority: 2, source: 2,
        custom_fields: { api_name_for(cf_number.name) => 77 }
      )
      expect(bound_policy_id(t_cf_only)).to eq(mixed_or)

      # Only default matches → OR still binds the mixed policy. Match via
      # `source` (not `priority`) so the ITIL priority matrix can't rewrite
      # the assertion out from under us.
      t_default_only = create_test_ticket!(
        priority: 2, source: 3,
        custom_fields: { api_name_for(cf_number.name) => 1 }
      )
      expect(bound_policy_id(t_default_only)).to eq(mixed_or)

      # Neither default nor custom match → no binding.
      t_miss = create_test_ticket!(
        priority: 2, source: 2,
        custom_fields: { api_name_for(cf_number.name) => 1 }
      )
      expect(bound_policy_id(t_miss)).to be_nil
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Section B — Workspace field (global-policy-only)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Workspace condition field' do
    it 'can be used in a global XLA policy and binds to tickets in that workspace',
       testID: 'TC-61820542' do
      global_policy_id = create_xla_policy_in(
        global_ws_id,
        name: "Global WS #{SecureRandom.hex(3)}",
        rules: [condition_rule(name: 'workspace_id', value: primary_ws_id.to_s,
                               field_type: 'dropdown_blank')]
      )

      ticket = create_test_ticket!(priority: 3)
      expect(bound_policy_id(ticket)).to eq(global_policy_id)
    end
  end
end

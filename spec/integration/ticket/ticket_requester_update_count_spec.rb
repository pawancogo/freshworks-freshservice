# frozen_string_literal: true

# Metric: DB column requester_update_count — portal field updates that increment the count.
# End-to-end via PUT /support/v2/tickets/:display_id.json with a portal session.
# Preconditions: ticket fields used in a test are visible_in_portal and editable_in_portal.
# Companion: ticket_requester_update_count_lifecycle_spec.rb

require_relative '../../integration_spec_helper'

RSpec.describe 'Ticket requester_update_count — portal field updates', type: :request do
  include_context 'ticket requester update count'

  # ── Standard fields (TC-61811547–TC-61811554) ──────────────────────────────

  describe 'standard field updates via portal' do
    let(:req) { requester }
    let(:groups) do
      Array.new(2) { |i| create_group(account, name: "RUC G#{i + 1} #{SecureRandom.hex(3)}") }
    end
    let(:dept) { account.departments.order(:id).first || FactoryBot.create(:ws_department, account_id: account.id) }
    let(:other_dept) do
      account.departments.where.not(id: dept.id).order(:id).first ||
        FactoryBot.create(:ws_department, account_id: account.id)
    end

    before do
      restore_account_context!
      groups
      dept
      other_dept
      enable_fields_in_portal!(:status, :urgency, :impact, :priority, :group, :agent, :department)
      sign_in_portal_user!(user: req, password: portal_password)
    end

    it 'increments for status (TC-61811547)', testID: 'TC-61811547' do
      assert_field_update_increments!(
        req, { status: 3 },
        label: 'TC-61811547 (status)',
        create_attrs: { status: 2 }
      )
    end

    it 'increments for urgency (TC-61811548)', testID: 'TC-61811548' do
      assert_field_update_increments!(
        req, { urgency: 2 },
        label: 'TC-61811548 (urgency)',
        create_attrs: { urgency: 1 }
      )
    end

    it 'increments for impact (TC-61811549)', testID: 'TC-61811549' do
      assert_field_update_increments!(
        req, { impact: 2 },
        label: 'TC-61811549 (impact)',
        create_attrs: { impact: 1 }
      )
    end

    it 'increments for priority (TC-61811550)', testID: 'TC-61811550' do
      assert_field_update_increments!(
        req, { priority: 3 },
        label: 'TC-61811550 (priority)',
        create_attrs: { priority: 2 }
      )
    end

    it 'increments for group (TC-61811551)', testID: 'TC-61811551' do
      assert_field_update_increments!(
        req, { group_id: groups[1].id },
        label: 'TC-61811551 (group)',
        create_attrs: { group_id: groups[0].id }
      )
    end

    it 'increments for assigned_to (TC-61811552)', testID: 'TC-61811552' do
      assert_field_update_increments!(
        req, { responder_id: agent.id },
        label: 'TC-61811552 (assigned_to)',
        create_attrs: { responder_id: nil }
      )
    end

    it 'increments for department (TC-61811553)', testID: 'TC-61811553' do
      assert_field_update_increments!(
        req, { department_id: other_dept.id },
        label: 'TC-61811553 (department)',
        create_attrs: { department_id: dept.id }
      )
    end
  end

  it '#increment category field update', testId: %w[TC-61811554] do
    req = requester
    restore_account_context!

    # Category (nested field) — TC-61811554
    cat_field = Helpdesk::TicketField.find_by(
      account_id: account.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      field_type: Helpdesk::TicketField::DEFAULT_CATEGORY
    )
    enable_fields_in_portal!(cat_field.name)
    refresh_field_caches!

    l1 = account.category_picklist_values.order(:position).first
    l2_pick = l1&.sub_picklist_values&.order(:position)&.first
    item_pick = l2_pick&.sub_picklist_values&.order(:position)&.first
    cat_payload = { category: l1.value, sub_category: l2_pick.value }
    cat_payload[:item_category] = item_pick.value if item_pick
    assert_field_update_increments!(
      req, cat_payload,
      label: 'TC-61811554 (category)',
      create_attrs: { category: nil }
    )
  end

  # ── Custom fields (TC-61811555–TC-61811561) ────────────────────────────────

  describe 'custom field type updates via portal' do
    let(:req) { requester }

    before do
      restore_account_context!
      sign_in_portal_user!(user: req, password: portal_password)
    end

    it 'increments for custom text (TC-61811555)', testID: 'TC-61811555' do
      restore_account_context!
      field = create_custom_field_ticket("ruc_text_#{SecureRandom.hex(3)}", :text)
      make_field_portal_visible!(field)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, 'hello portal'),
        label: 'TC-61811555 (text)'
      )
    end

    it 'increments for custom paragraph (TC-61811556)', testID: 'TC-61811556' do
      restore_account_context!
      field = create_custom_field_ticket("ruc_paragraph_#{SecureRandom.hex(3)}", :paragraph)
      make_field_portal_visible!(field)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, "multi\nline"),
        label: 'TC-61811556 (paragraph)'
      )
    end

    it 'increments for custom checkbox (TC-61811557)', testID: 'TC-61811557' do
      restore_account_context!
      field = create_custom_field_ticket("ruc_checkbox_#{SecureRandom.hex(3)}", :checkbox)
      make_field_portal_visible!(field)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, '1'),
        label: 'TC-61811557 (checkbox)'
      )
    end

    it 'increments for custom number (TC-61811558)', testID: 'TC-61811558' do
      restore_account_context!
      field = create_custom_field_ticket("ruc_number_#{SecureRandom.hex(3)}", :number)
      make_field_portal_visible!(field)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, '42'),
        label: 'TC-61811558 (number)'
      )
    end

    it 'increments for custom dropdown (TC-61811559)', testID: 'TC-61811559' do
      restore_account_context!
      dropdown = create_dropdown_field(
        field_alias: "ruc_dd_#{SecureRandom.hex(4)}_#{account.id}",
        choices: %w[Alpha Beta]
      )
      dropdown.reload.update_columns(required: false, required_for_closure: false, required_in_portal: false)
      make_field_portal_visible!(dropdown.reload)
      pvs = dropdown.picklist_values.order(:position).to_a
      skip 'Need dropdown choices' if pvs.size < 2
      assert_field_update_increments!(
        req, custom_field_payload(dropdown.name, pvs.last.value),
        label: 'TC-61811559 (dropdown)'
      )
    end

    it 'increments for custom multi-select dropdown (TC-61811560)', testID: 'TC-61811560' do
      restore_account_context!
      ms_field = create_multiselect_dropdown_field(choices: [{ 'value' => 'X' }, { 'value' => 'Y' }])
      make_field_portal_visible!(ms_field.reload)
      ms_values = ms_field.picklist_values.order(:position).limit(2).pluck(:value)
      assert_field_update_increments!(
        req, custom_field_payload(ms_field.name, ms_values),
        label: 'TC-61811560 (multi_select)'
      )
    end

    it 'increments for dependent nested custom fields (TC-61811561)', testID: 'TC-61811561' do
      restore_account_context!
      parent_field, level2_field = create_ticket_nested_field(labels: %w[RucNest1 RucNest2])
      [parent_field, level2_field].compact.each { |f| make_field_portal_visible!(f.reload) }
      l1 = parent_field.picklist_values.order(:position).first
      skip 'Nested field structure incomplete' if l1.blank? || level2_field.blank?
      l2 = l1.sub_picklist_values.order(:position).first
      skip 'No nested choice' if l2.blank?
      assert_field_update_increments!(
        req,
        { custom_field: { parent_field.name => l1.value, level2_field.name => l2.value } },
        label: 'TC-61811561 (nested)'
      )
    end
  end

  # ── Data source lookups (TC-61811562–TC-61811568) ──────────────────────────

  describe 'data source lookup field updates via portal' do
    let(:req) { requester }
    let(:other_req) { add_new_user(account, email: "other-#{SecureRandom.hex(4)}@example.com", active: true) }
    let(:vendor) { Itil::Vendor.find_by(account_id: account.id) || FactoryBot.create(:itil_vendor, account_id: account.id) }
    let(:dept) do
      account.departments.order(:id).first ||
        FactoryBot.create(:ws_department, account_id: account.id)
    end

    before do
      restore_account_context!
      other_req
      vendor
      dept
      sign_in_portal_user!(user: req, password: portal_password)
    end

    it 'increments for requesters lookup (TC-61811562)', testID: 'TC-61811562' do
      restore_account_context!
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, other_req.id.to_s),
        label: 'TC-61811562 (requesters)'
      )
    end

    it 'increments for agents lookup (TC-61811563)', testID: 'TC-61811563' do
      restore_account_context!
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, agent.id.to_s),
        label: 'TC-61811563 (agents)'
      )
    end

    it 'increments for vendors lookup (TC-61811564)', testID: 'TC-61811564' do
      restore_account_context!
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:vendors])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, vendor.id.to_s),
        label: 'TC-61811564 (vendors)'
      )
    end

    it 'increments for all_users lookup (TC-61811566)', testID: 'TC-61811566' do
      restore_account_context!
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, agent.id.to_s),
        label: 'TC-61811566 (all_users)'
      )
    end

    it 'increments for departments lookup (TC-61811568)', testID: 'TC-61811568' do
      restore_account_context!
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, dept.id.to_s),
        label: 'TC-61811568 (departments)'
      )
    end

    it 'increments for assets lookup (TC-61811565)', testID: 'TC-61811565' do
      restore_account_context!
      asset = Cmdb::ConfigItem.find_by(account_id: account.id) ||
              FactoryBot.create(:cmdb_config_item, account_id: account.id)
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, asset.id.to_s),
        label: 'TC-61811565 (assets)'
      )
    end

    it 'increments for locations lookup (TC-61811567)', testID: 'TC-61811567' do
      restore_account_context!
      loc = Cmdb::Location.find_by(account_id: account.id) ||
            FactoryBot.create(:cmdb_location, account_id: account.id)
      field = create_ticket_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations])
      make_field_portal_visible!(field.reload)
      assert_field_update_increments!(
        req, custom_field_payload(field.name, loc.id.to_s),
        label: 'TC-61811567 (locations)'
      )
    end
  end

  # ── Business object lookup (TC-61811569) ───────────────────────────────────

  it 'increments for business object lookup field update via portal (TC-61811569)', testID: 'TC-61811569' do
    req = requester
    restore_account_context!

    # Create ticket before adding BO lookup — response preload can error when the field already exists.
    _, display_id = create_ticket_via_api!(req_user: req)
    expect(reload_count(display_id)).to eq(0)

    restore_account_context!
    test_bo, local_entity = create_test_bo
    bo_lookup = create_ticket_lookup_field(data_source: "bo_#{test_bo.id}", bo_id: test_bo.id)
    make_field_portal_visible!(bo_lookup.reload)
    refresh_field_caches!

    record_id = "#{local_entity.id}_1"
    lego_entity_id = test_bo.lego_entity_id
    stub_record = Lego::LegoRecord.new(
      entity_id: local_entity.id,
      data: { identity: 'e', bo_display_id: record_id }
    )
    lego_where_hit = double('LegoRecords', data: [stub_record])
    lego_where_miss = double('LegoRecords', data: [])

    allow(Lego::LegoEntity).to receive(:find).and_wrap_original do |m, id, *args|
      if id.to_s == lego_entity_id.to_s
        local_entity
      else
        m.call(id, *args)
      end
    end
    allow(Lego::LegoRecord).to receive(:find).and_wrap_original do |m, *args|
      rid, eid = args[0], args[1]
      if rid.to_s == record_id && eid.to_s == local_entity.id.to_s
        stub_record
      else
        m.call(*args)
      end
    end
    allow(Lego::LegoRecord).to receive(:where).and_wrap_original do |m, *args|
      eid, query = args[0], args[1]
      next m.call(*args) unless eid.to_s == lego_entity_id.to_s

      q = query.is_a?(Hash) ? query.stringify_keys : {}
      if q['bo_display_id'].to_s == record_id.to_s
        lego_where_hit
      else
        lego_where_miss
      end
    end

    sign_in_portal_user!(user: req, password: portal_password)
    portal_update_ticket!(display_id, custom_field_payload(bo_lookup.name, record_id))
    expect(reload_count(display_id)).to eq(1)
  end

  # ── Cumulative & agent-as-requester (TC-61811570–TC-61811571) ──────────────

  it 'accumulates count across successive portal field updates (TC-61811570)', testID: 'TC-61811570' do
    req = requester
    enable_fields_in_portal!(:status, :priority)
    _, display_id = create_ticket_via_api!(req_user: req, status: 2, priority: 2)
    expect(reload_count(display_id)).to eq(0)

    sign_in_portal_user!(user: req, password: portal_password)
    portal_update_ticket!(display_id, { status: 3 })
    expect(reload_count(display_id)).to eq(1)

    sign_in_portal_user!(user: req, password: portal_password)
    portal_update_ticket!(display_id, { priority: 3 })
    expect(reload_count(display_id)).to eq(2)
  end

  it 'increments when agent who is also the requester updates via portal (TC-61811571)', testID: 'TC-61811571' do
    User.reset_current
    account.make_current
    agent.make_current
    role = account.roles.find_by(name: 'Admin')&.id || account.roles.account_admin_role.id
    agent_requester = add_test_agent(account, role: role, test_email: "agentreq-#{SecureRandom.hex(4)}@example.com")
    agent_requester.password = portal_password
    agent_requester.password_confirmation = portal_password
    agent_requester.allow_save = true
    agent_requester.save!

    enable_fields_in_portal!(:priority)
    _, display_id = create_ticket_via_api!(req_user: agent_requester, priority: 2)
    expect(reload_count(display_id)).to eq(0)

    sign_in_portal_user!(user: agent_requester, password: portal_password)
    portal_update_ticket!(display_id, { priority: 3 })
    expect(reload_count(display_id)).to eq(1)
  end
end

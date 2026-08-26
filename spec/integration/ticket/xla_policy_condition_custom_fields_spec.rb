# frozen_string_literal: true

require_relative '../../integration_spec_helper'

DATA_SOURCE_INDEX = {
  locations:   0,
  requesters:  1,
  agents:      2,
  assets:      3,
  all_users:   4,
  departments: 5,
  vendors:     6
}.freeze

RSpec.describe 'XLA Policy Custom Field Matching', type: :request do
  include UsersHelper
  include GroupHelper
  include TicketHelper
  include Itil::BoLegoHelper
  include Ticket::TicketFieldsSpecHelper
  # `Integration::Core::TicketApiHelper` must be included LAST so its
  # HTTP-based `create_ticket` wins method resolution over the factory
  # version in TicketHelper (same name, different signatures).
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

  before do
    restore_account_context!
    @account = Account.current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
    allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
    cleanup_policies!(policy_type: :xla)
  end

  # ── Helpers ──────────────────────────────────────────────────────────

  def restore_account_context!
    make_account_current
    Workspace.primary_workspace&.make_current
  end

  def primary_ws_id
    Workspace.primary_workspace_display_id
  end

  def create_xla_for_custom_field(field_name, value, operator: 'is', field_type: 'text', match: :all)
    restore_account_context!
    create_policy!(
      policy_type: :xla,
      workspace_id: primary_ws_id,
      headers: api_headers,
      name: "xla_cf_#{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(name: field_name, value: value, operator: operator, field_type: field_type)],
        match: match
      )
    )
  end

  def create_xla_for_lookup_field(field, value, multi: false)
    restore_account_context!
    create_policy!(
      policy_type: :xla,
      workspace_id: primary_ws_id,
      headers: api_headers,
      name: "xla_lk_#{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(
          name: field.name,
          value: multi ? Array(value).map(&:to_s) : value.to_s,
          operator: multi ? 'includes' : 'is',
          field_type: multi ? 'custom_multi_lookup' : 'custom_lookup'
        )]
      )
    )
  end

  def stub_vendor_form_for_response!
    allow_any_instance_of(Itil::VendorForm).to receive(:custom_fields).and_return([])
    allow_any_instance_of(Itil::VendorForm).to receive(:active_fields).and_return([])
    allow_any_instance_of(Itil::Vendor).to receive(:custom_field_aliases).and_return([])
  end

  def stub_bo_lookup_resolvers!(local_entity, record_ids)
    stub_records = build_lego_stub_records(local_entity, record_ids)
    stub_lego_entity_and_record_finders!(local_entity, stub_records)
    stub_custom_field_validator_lookup_stubs!
    stub_ticket_bo_values_resolver!
    stub_lookup_view_handler_bo_value!
  end

  def build_lego_stub_records(local_entity, record_ids)
    Array(record_ids).map do |rid|
      Lego::LegoRecord.new(
        entity_id: local_entity.id,
        data: { identity: 'e', bo_display_id: rid }
      )
    end
  end

  def stub_lego_entity_and_record_finders!(local_entity, stub_records)
    allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
    allow(Lego::LegoRecord).to receive(:find).and_return(*stub_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(stub_records)
  end

  def stub_custom_field_validator_lookup_stubs!
    allow_any_instance_of(CustomFieldValidator).to receive(:validate_lookup_field_value).and_return(true)
    allow_any_instance_of(CustomFieldValidator).to receive(:business_object_choices).and_return(true)
  end

  def stub_lookup_view_handler_bo_value!
    allow(LookupFields::ViewHandler).to receive(:bo_value) do |_source_cls, batch|
      Array(batch).map { |v| { id: v, value: "Stub BO #{v}" } }
    end
  end

  def stub_ticket_bo_values_resolver!
    allow_any_instance_of(Helpdesk::Ticket).to receive(:bo_values) do |_ticket, bo_value_hash|
      bo_value_hash.each_with_object({}) do |(_bo_source, value_hash), result|
        value_hash.each do |field_name, field_value|
          next unless field_value
          result[field_name] = bo_stub_field_entry(field_value)
        end
      end
    end
  end

  def bo_stub_field_entry(field_value)
    if field_value.is_a?(Array)
      field_value.map { |v| { id: v, value: "Stub BO #{v}" } }
    else
      { id: field_value, value: "Stub BO #{field_value}" }
    end
  end

  def create_ticket_with_custom_fields!(custom_fields: {}, **attrs)
    restore_account_context!
    payload = ticket_create_payload_for_custom_fields(custom_fields: custom_fields, **attrs)
    resp = create_ticket(**payload)
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    display_id = resp.dig('ticket', 'display_id') || resp.dig('ticket', 'id')
    Helpdesk::Ticket.find_by(display_id: display_id)
  end

  def ticket_create_payload_for_custom_fields(custom_fields: {}, **attrs)
    payload = {
      subject: attrs[:subject] || "CF XLA #{SecureRandom.hex(3)}",
      description: attrs[:description] || '<p>Custom-field integration</p>',
      email: attrs[:email] || "cf-#{SecureRandom.hex(3)}@example.com",
      status: attrs[:status] || 2,
      priority: attrs[:priority] || 2,
      source: attrs[:source] || 2,
      type: attrs[:type] || 'Incident',
      headers: api_headers
    }
    payload[:custom_fields] = custom_fields if custom_fields.present?
    payload.merge!(attrs.except(:subject, :description, :email, :status, :priority, :source, :type, :custom_fields))
    payload
  end

  def create_bare_ticket!(**attrs)
    create_ticket_with_custom_fields!(**attrs)
  end

  def api_name_for(field_name)
    field_name.to_s.split('_')[0...-1].join('_')
  end

  def bound_policy_id(ticket)
    restore_account_context!
    ticket.reload
    ticket.xla_detail&.xla_policy_id
  end

  def refresh_custom_field_caches!
    restore_account_context!
    @account.clear_ticket_fields_from_cache
    @account.clear_all_ticket_custom_fields if @account.respond_to?(:clear_all_ticket_custom_fields)
    Workspace.primary_workspace&.clear_ticket_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(
      account_id: @account.id, entity: 'Helpdesk::TicketField', workspace_id: primary_ws_id
    )
  end

  def make_single_lookup!(token)
    restore_account_context!
    field = create_ticket_lookup_field(
      data_source: DATA_SOURCE_INDEX.fetch(token),
      field_alias: "xla_lk_#{token}_#{SecureRandom.hex(3)}"
    )
    refresh_custom_field_caches!
    field.reload
  end

  def make_multi_lookup!(token)
    restore_account_context!
    field = create_multi_lookup_field(
      data_source: DATA_SOURCE_INDEX.fetch(token),
      field_alias: "xla_mlk_#{token}_#{SecureRandom.hex(3)}"
    )
    refresh_custom_field_caches!
    field.reload
  end

  def update_ticket_via_api!(ticket, custom_fields: {}, **extra_attrs)
    restore_account_context!
    ticket.reload
    payload = {
      ticket_id: ticket.display_id,
      headers: api_headers
    }
    payload[:custom_fields] = custom_fields if custom_fields.present?
    payload.merge!(extra_attrs)
    update_ticket(**payload)
    expect(response).to have_http_status(:success),
                        "ticket update failed: #{response.status} - #{response.body}"
    restore_account_context!
    ticket.reload
  end

  def set_single_lookup_via_api!(ticket, field, value_id)
    update_ticket_via_api!(
      ticket, custom_fields: { api_name_for(field.name) => value_id.to_s }
    )
  end

  def set_multi_lookup_via_api!(ticket, field, value_ids)
    update_ticket_via_api!(
      ticket,
      custom_fields: { api_name_for(field.name) => Array(value_ids).map(&:to_s) }
    )
  end

  # ════════════════════════════════════════════════════════════════════
  # Section B — Custom Field TYPES (TC-61820546..552)
  # ════════════════════════════════════════════════════════════════════

  it 'binds on custom NUMBER field equality', testID: 'TC-61820546' do
    field = create_custom_field_ticket("xla_cf_num_#{SecureRandom.hex(3)}", :number)
    refresh_custom_field_caches!
    policy_id = create_xla_for_custom_field(field.name, '42', field_type: 'number')

    ticket = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => 42 })
    expect(bound_policy_id(ticket)).to eq(policy_id)

    non_match = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => 99 })
    expect(bound_policy_id(non_match)).to be_nil
  end

  it 'binds on custom DATE field range', testID: 'TC-61820547' do
    field = create_custom_field_ticket("xla_cf_date_#{SecureRandom.hex(3)}", :date)
    refresh_custom_field_caches!

    range = %w[01-04-2026 30-04-2026]
    policy_id = create_xla_for_custom_field(
      field.name, range, operator: 'is_in_the_range', field_type: 'date'
    )

    in_range = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => '2026-04-15' })
    expect(bound_policy_id(in_range)).to eq(policy_id)

    out_range = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => '2026-05-15' })
    expect(bound_policy_id(out_range)).to be_nil
  end

  it 'binds on custom DROPDOWN field equality', testID: 'TC-61820548' do
    restore_account_context!
    field = create_dropdown_field(
      field_alias: "xla_dd_#{SecureRandom.hex(4)}_#{@account.id}",
      choices: %w[Alpha Beta Gamma]
    )
    field.reload.update_columns(required: false, required_for_closure: false, required_in_portal: false)
    refresh_custom_field_caches!

    picks = field.picklist_values.order(:position).to_a
    match_value = picks.first.value
    policy_id = create_xla_for_custom_field(field.name, match_value, field_type: 'dropdown_blank')

    ticket = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => match_value })
    expect(bound_policy_id(ticket)).to eq(policy_id)

    non_match = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => picks.last.value })
    expect(bound_policy_id(non_match)).to be_nil
  end

  it 'binds on custom DECIMAL field equality', testID: 'TC-61820549' do
    field = create_custom_field_ticket("xla_cf_dec_#{SecureRandom.hex(3)}", :decimal)
    refresh_custom_field_caches!

    policy_id = create_xla_for_custom_field(field.name, 12.5, field_type: 'number')

    ticket = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => 12.5 })
    expect(bound_policy_id(ticket)).to eq(policy_id)

    non_match = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => 99.9 })
    expect(bound_policy_id(non_match)).to be_nil
  end

  it 'binds on custom DEPENDENT (nested) field equality', testID: 'TC-61820550' do
    restore_account_context!
    parent_field, child_field = create_ticket_nested_field(
      labels: %W[xla_dep_parent_#{SecureRandom.hex(3)} xla_dep_child_#{SecureRandom.hex(3)}]
    )
    create_ticket_field_mapping(@account.id, workspace_id: primary_ws_id)
    refresh_custom_field_caches!

    parent_pick = parent_field.picklist_values.order(:position).first
    child_pick  = parent_pick.sub_picklist_values.order(:position).first
    top_value   = parent_pick.value
    child_value = child_pick.value

    policy_id = create_xla_for_custom_field(
      parent_field.name, top_value, field_type: 'dropdown_blank'
    )

    ticket = create_ticket_with_custom_fields!(
      custom_fields: {
        api_name_for(parent_field.name) => top_value,
        api_name_for(child_field.name)  => child_value
      }
    )
    expect(bound_policy_id(ticket)).to eq(policy_id),
      "DEPENDENT did not bind; cf=#{ticket.reload.custom_field_via_cache_for_api.inspect}"

    alt_pick  = parent_field.reload.picklist_values.order(:position).second
    alt_value = alt_pick&.value || 'alternate'
    alt_child = alt_pick&.sub_picklist_values&.order(:position)&.first&.value || child_value
    non_match = create_ticket_with_custom_fields!(
      custom_fields: {
        api_name_for(parent_field.name) => alt_value,
        api_name_for(child_field.name)  => alt_child
      }
    )
    expect(bound_policy_id(non_match)).to be_nil
  end

  it 'binds on custom CHECKBOX field equality', testID: 'TC-61820551' do
    field = create_custom_field_ticket("xla_cf_check_#{SecureRandom.hex(3)}", :checkbox)
    refresh_custom_field_caches!

    policy_id = create_xla_for_custom_field(field.name, true, field_type: 'checkbox')

    ticket = create_ticket_with_custom_fields!(custom_fields: { api_name_for(field.name) => true })
    expect(bound_policy_id(ticket)).to eq(policy_id)
  end

  it 'binds on custom MULTI-SELECT (includes) field membership', testID: 'TC-61820552' do
    restore_account_context!
    field = create_multiselect_dropdown_field(
      choices: [{ 'value' => 'MS-A' }, { 'value' => 'MS-B' }, { 'value' => 'MS-C' }]
    )
    refresh_custom_field_caches!

    pvs = field.reload.picklist_values.order(:position).to_a
    chosen = pvs.first(2)
    policy_id = create_xla_for_custom_field(
      field.name, chosen.map { |p| p.display_id.to_s }, operator: 'includes',
      field_type: 'multiselect_choicelist'
    )

    ticket = create_ticket_with_custom_fields!(
      custom_fields: { api_name_for(field.name) => chosen.map(&:value) }
    )
    expect(bound_policy_id(ticket)).to eq(policy_id)
  end

  # ════════════════════════════════════════════════════════════════════
  # Custom LOOKUP — SINGLE (TC-61820553..560)
  # ════════════════════════════════════════════════════════════════════

  def assert_single_lookup_binding!(token, value_id)
    field = make_single_lookup!(token)
    policy_id = create_xla_for_lookup_field(field, value_id)
    ticket = create_bare_ticket!
    set_single_lookup_via_api!(ticket, field, value_id)
    expect(bound_policy_id(ticket)).to eq(policy_id),
      "lookup #{token} did not bind; cf=#{ticket.custom_field_via_cache_for_api.inspect}"
  end

  it 'binds on custom_lookup single-select (Locations)', testID: 'TC-61820553' do
    loc = Cmdb::Location.find_by(account_id: @account.id)
    skip 'No location seed data for this account' unless loc
    assert_single_lookup_binding!(:locations, loc.id)
  end

  it 'binds on custom_lookup single-select (Requesters)', testID: 'TC-61820554' do
    other = add_new_user(@account, email: "lk-req-#{SecureRandom.hex(3)}@example.com", active: true)
    assert_single_lookup_binding!(:requesters, other.id)
  end

  it 'binds on custom_lookup single-select (Agents)', testID: 'TC-61820555' do
    assert_single_lookup_binding!(:agents, admin_user.id)
  end

  it 'binds on custom_lookup single-select (Assets)', testID: 'TC-61820556' do
    asset = Cmdb::ConfigItem.find_by(account_id: @account.id)
    skip 'No asset seed data for this account' unless asset
    assert_single_lookup_binding!(:assets, asset.id)
  end

  it 'binds on custom_lookup single-select (All Users)', testID: 'TC-61820557' do
    assert_single_lookup_binding!(:all_users, admin_user.id)
  end

  it 'binds on custom_lookup single-select (Departments)', testID: 'TC-61820558' do
    dept = @account.departments.order(:id).first ||
           FactoryBot.create(:ws_department, account_id: @account.id)
    assert_single_lookup_binding!(:departments, dept.id)
  end

  it 'binds on custom_lookup single-select (Vendors)', testID: 'TC-61820559' do
    vendor = Itil::Vendor.find_by(account_id: @account.id) ||
             FactoryBot.create(:itil_vendor, account_id: @account.id)
    stub_vendor_form_for_response!
    assert_single_lookup_binding!(:vendors, vendor.id)
  end

  it 'binds on custom_lookup single-select (Custom object / BO)', testID: 'TC-61820560' do
    restore_account_context!
    skip 'create_test_bo helper not loaded in this environment' unless respond_to?(:create_test_bo)

    ticket = create_bare_ticket!

    restore_account_context!
    test_bo, local_entity = create_test_bo
    bo_field = create_ticket_lookup_field(
      data_source: "bo_#{test_bo.id}",
      bo_id: test_bo.id,
      field_alias: "xla_lk_bo_#{SecureRandom.hex(3)}"
    )
    refresh_custom_field_caches!

    record_id = local_entity.id
    policy_id = create_xla_for_lookup_field(bo_field, record_id.to_s)

    stub_bo_lookup_resolvers!(local_entity, record_id)

    update_ticket_via_api!(ticket, custom_fields: { api_name_for(bo_field.name) => record_id })
    expect(bound_policy_id(ticket)).to eq(policy_id),
      "BO single-lookup did not bind; name=#{bo_field.name.inspect} cf=#{ticket.custom_field_via_cache_for_api.inspect}"
  end

  # ════════════════════════════════════════════════════════════════════
  # Custom LOOKUP — MULTI (TC-61820561..568)
  # ════════════════════════════════════════════════════════════════════

  def assert_multi_lookup_binding!(token, value_ids)
    field = make_multi_lookup!(token)
    policy_id = create_xla_for_lookup_field(field, value_ids, multi: true)
    ticket = create_bare_ticket!
    set_multi_lookup_via_api!(ticket, field, value_ids)
    expect(bound_policy_id(ticket)).to eq(policy_id),
      "multi-lookup #{token} did not bind; cf=#{ticket.custom_field_via_cache_for_api.inspect}"
  end

  it 'binds on custom_lookup multi-select (Locations)', testID: 'TC-61820561' do
    loc = Cmdb::Location.find_by(account_id: @account.id)
    skip 'No location seed data for this account' unless loc
    assert_multi_lookup_binding!(:locations, [loc.id])
  end

  it 'binds on custom_lookup multi-select (Requesters)', testID: 'TC-61820562' do
    other = add_new_user(@account, email: "mlk-req-#{SecureRandom.hex(3)}@example.com", active: true)
    assert_multi_lookup_binding!(:requesters, [other.id])
  end

  it 'binds on custom_lookup multi-select (Agents)', testID: 'TC-61820563' do
    assert_multi_lookup_binding!(:agents, [admin_user.id])
  end

  it 'binds on custom_lookup multi-select (Assets)', testID: 'TC-61820564' do
    asset = Cmdb::ConfigItem.find_by(account_id: @account.id)
    skip 'No asset seed data for this account' unless asset
    assert_multi_lookup_binding!(:assets, [asset.id])
  end

  it 'binds on custom_lookup multi-select (All Users)', testID: 'TC-61820565' do
    assert_multi_lookup_binding!(:all_users, [admin_user.id])
  end

  it 'binds on custom_lookup multi-select (Departments)', testID: 'TC-61820566' do
    dept = @account.departments.order(:id).first ||
           FactoryBot.create(:ws_department, account_id: @account.id)
    assert_multi_lookup_binding!(:departments, [dept.id])
  end

  it 'binds on custom_lookup multi-select (Vendors)', testID: 'TC-61820567' do
    vendor = Itil::Vendor.find_by(account_id: @account.id) ||
             FactoryBot.create(:itil_vendor, account_id: @account.id)
    stub_vendor_form_for_response!
    assert_multi_lookup_binding!(:vendors, [vendor.id])
  end

  it 'binds on custom_lookup multi-select (Custom object / BO)', testID: 'TC-61820568' do
    restore_account_context!
    skip 'create_test_bo helper not loaded in this environment' unless respond_to?(:create_test_bo)

    ticket = create_bare_ticket!

    restore_account_context!
    test_bo, local_entity = create_test_bo
    bo_field = create_multi_lookup_field(
      data_source: "bo_#{test_bo.id}",
      bo_id: test_bo.id,
      field_alias: "xla_mlk_bo_#{SecureRandom.hex(3)}"
    )
    refresh_custom_field_caches!

    record_ids = ["#{local_entity.id}_1", "#{local_entity.id}_2"]
    policy_id = create_xla_for_lookup_field(bo_field, record_ids, multi: true)

    stub_bo_lookup_resolvers!(local_entity, record_ids)

    update_ticket_via_api!(ticket, custom_fields: { api_name_for(bo_field.name) => record_ids })
    expect(bound_policy_id(ticket)).to eq(policy_id),
      "BO multi-lookup did not bind; name=#{bo_field.name.inspect} cf=#{ticket.custom_field_via_cache_for_api.inspect}"
  end
end

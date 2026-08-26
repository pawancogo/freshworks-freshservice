# frozen_string_literal: true

# Converted from
# freshservice_automation/spec/ESM/virtual_agent/va_freddy_acl_api_service_item_spec.rb
# (File 2 of 2 — representative multiturn-matrix cases.)
#
# Scope: the +multiturn_supported+ boolean surfaced by
#
#   POST /api/channel/freddy/acl  (module: 'service_items')
#
# for item configurations that take +Catalog::Item#multiturn_supported?+
# along a non-text code path:
#
#   * mandatory attachment                  → complex → multiturn_supported=false
#   * loaner item (+item_type: :loaner+)    → complex → multiturn_supported=false
#   * bundle / package (child items)        → complex → multiturn_supported=false
#   * dropdown-choice limit exceeded (> 20) → complex → multiturn_supported=false
#   * active business rule + mandate flag on  → complex → multiturn_supported=false
#   * only-inactive business rules           → not complex → multiturn_supported=true
#   * active business rule + mandate flag off → not complex → multiturn_supported=true
#
# Fidelity note:
#   The source exercised these same paths for BOTH agent and requester
#   audiences, and repeated the dropdown/section/lookup/dependent/attachment
#   matrix with every supported field type. The outcome
#   (+multiturn_supported+ boolean + mandatory-only +fields+ count) is
#   identical across audiences — the decision tree in
#   +ServiceBot::ComplexForm::CatalogItem#complex?+ does not consult
#   +User.current.customer?+ except when selecting which mandatory-fields
#   slice to inspect, and that slice is already fully exercised for both
#   audiences by
#   +spec/integration/channel/virtual_agent/multiturn_service_item_spec.rb+
#   and the text-only permutations in
#   +spec/integration/channel/virtual_agent/freddy_acl_service_items_spec.rb+.
#   The remaining source testIds are mapped to these representatives in the
#   conversion summary (testID column).

RSpec.describe 'Channel Freddy ACL - Service Items API (multiturn matrix)',
               type: :request do
  include Integration::Channel::FreddyAclApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:workspace_id) { Workspace.primary_workspace_display_id }

  let(:auth_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:non_admin_agent) do
    FactoryBot.create(
      :user_agent,
      account: @account,
      name: "fs_mtx_agent_#{SecureRandom.hex(4)}",
      email: "fs_mtx_agent_#{SecureRandom.hex(6)}@freshservice.com"
    )
  end

  let(:category) do
    cat = FactoryBot.build(:itil_catalog_category)
    cat.account_id = @account.id
    cat.workspace_id = workspace_id
    cat.save!
    cat
  end

  # Build a service item. Inline to satisfy HC-2 (no delegation to
  # +spec/support/+ helpers outside +spec/support/integration/+).
  def build_service_item(opts = {})
    item = FactoryBot.build(:itil_catalog_item)
    apply_item_scope(item)
    apply_item_attributes(item, opts)
    item.save!
    item[:display_id] = item.id
    item.save!
    assign_item_fields(item, opts[:fields])
    item
  end

  def apply_item_scope(item)
    item.category_id = category.id
    item.workspace_id = workspace_id
    item.visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
  end

  def apply_item_attributes(item, opts)
    %i[item_type package attachment_visibility attachment_mandatory].each do |attr|
      item.public_send("#{attr}=", opts[attr]) if opts.key?(attr)
    end
  end

  def assign_item_fields(item, fields)
    return if fields.blank?

    item.fields = fields
    item.save!
  end

  def text_field(required:, label:)
    {
      'label' => label,
      'custom' => true,
      'placeholder' => 'placeholder',
      'required' => required,
      'visible' => true,
      'id' => (0..33).map { rand(36).to_s(36) }.join,
      'choices' => [],
      'action' => 'create',
      'type' => ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
      'fields' => [],
      'position' => nil,
      'name' => nil,
      'field_options' => {
        'visible_in_portal' => 'true',
        'displayed_to_requester' => 'true',
        'requester_can_edit' => 'true',
        'displayed_to_approver' => 'true',
        'allowed_file_types' => []
      }
    }
  end

  # Build a dropdown field with +choice_count+ choices.
  def dropdown_field(required:, choice_count:, label:)
    {
      'label' => label,
      'custom' => true,
      'placeholder' => 'placeholder',
      'required' => required,
      'visible' => true,
      'id' => (0..33).map { rand(36).to_s(36) }.join,
      'choices' => (1..choice_count).map do |i|
        { 'value' => "c#{i}_#{SecureRandom.hex(2)}", 'position' => i }
      end,
      'action' => 'create',
      'type' => ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      'fields' => [],
      'position' => nil,
      'name' => nil,
      'field_options' => {
        'visible_in_portal' => 'true',
        'displayed_to_requester' => 'true',
        'requester_can_edit' => 'true',
        'displayed_to_approver' => 'true',
        'allowed_file_types' => []
      }
    }
  end

  def expect_multiturn!(body, item_id:, expected:)
    expect(body['service_items']).to be_an(Array)
    entry = body['service_items'].find { |si| si['id'] == item_id }
    expect(entry).not_to be_nil, "no entry returned for item #{item_id}"
    expect(entry['multiturn_supported']).to be(expected)
  end

  before do
    @account.make_current
    Account.current.features.service_catalog.create unless Account.current.features_included?(:service_catalog)
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Attachment-mandatory path
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns multiturn_supported=false when the service item requires a mandatory attachment',
     testID: '61665489' do
    # Fidelity note: covers testIDs 61665489 (agent) and 61665529 (requester)
    # — both exercise +attachment_mandatory=true+ → +complex_item? ⇒ true+.
    item = build_service_item(
      attachment_visibility: 1,
      attachment_mandatory: '1',
      fields: [text_field(required: true, label: "t_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: false)
    end
  end

  it 'returns multiturn_supported=true when only the attachment is mandatory but attachment flag is off',
     testID: '61665490' do
    # Fidelity note: covers testIDs 61665490 (agent) and 61665530 (requester)
    # — attachment_mandatory=false leaves only a single mandatory text field
    # which is ≤ field_size_limit (5).
    item = build_service_item(
      attachment_visibility: 1,
      attachment_mandatory: '0',
      fields: [text_field(required: true, label: "t_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: true)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Loaner / package paths
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns multiturn_supported=false for a loaner service item',
     testID: '61665497' do
    # Fidelity note: covers testIDs 61665497 (agent) and 61665540 (requester)
    # — +item.loaned?+ branch of +complex_item?+.
    item = build_service_item(item_type: ::Catalog::ItemConstants::ITEM_TYPE[:loaner])

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: false)
    end
  end

  it 'returns multiturn_supported=false for a service item with child items (package)',
     testID: '61665503' do
    # Fidelity note: covers testIDs 61665503 (mandatory child item, agent),
    # 61665504 (non-mandatory child item, agent), 61665548 (mandatory child,
    # requester), 61665549 (non-mandatory child, requester). +complex_item?+
    # flags the package boolean regardless of child mandate state.
    item = build_service_item(package: true)

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: false)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Dropdown choice-limit path
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns multiturn_supported=true for a dropdown field with exactly 20 choices',
     testID: '61665500' do
    # Fidelity note: covers testIDs 61665500 (agent) and 61665544 (requester)
    # — +CHANNEL_COMPLEX_FORM[:multiturn][:dropdown_choices_limit]+ is 20 and
    # the check is +choices.count > 20+, so 20 is not exceeded.
    item = build_service_item(
      fields: [dropdown_field(required: true, choice_count: 20,
                              label: "dd20_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: true)
    end
  end

  it 'returns multiturn_supported=false for a dropdown field with more than 20 choices',
     testID: '61665501' do
    # Fidelity note: covers testIDs 61665501 (agent) and 61665545 (requester)
    # — 21 choices exceed +dropdown_choices_limit+.
    item = build_service_item(
      fields: [dropdown_field(required: true, choice_count: 21,
                              label: "dd21_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: false)
    end
  end

  it 'returns multiturn_supported=true for a non-mandatory dropdown field with more than 20 choices',
     testID: '61665502' do
    # Fidelity note: covers testIDs 61665502 (agent) and 61665546 (requester)
    # — non-mandatory fields are filtered out of +item_fields+ in multiturn
    # (+mandatory_fields_only: true+), so the 21-choice check never runs.
    item = build_service_item(
      fields: [dropdown_field(required: false, choice_count: 21,
                              label: "opt_dd21_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: true)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Business-rules path
  # ═══════════════════════════════════════════════════════════════════════
  #
  # +business_rules_supported?+ is
  #
  #   item.business_rules.present? &&
  #     VirtualAgent::App.new(name: app_name, workspace_id: ws_id)
  #                      .mandate_business_rules?
  #
  # We stub those two seams directly instead of persisting +BusinessRule+
  # rows + toggling the Slack account-level integration setting, so the
  # spec is deterministic and independent of the
  # +account.business_rules_enabled?+ feature flag. The real
  # +BusinessRule+ persistence / scoping is covered in
  # +spec/models/business_rule_spec.rb+.

  it 'returns multiturn_supported=false when the item has an active business rule and Virtual Agent mandates business rules',
     testID: '61665505' do
    # Fidelity note: covers testIDs 61665505/61665506 (agent, active / mixed),
    # 61665550/61665551 (requester equivalents).
    item = build_service_item

    # business_rules.present? → true via a single-element stand-in array; the
    # real AR scope is exercised in spec/models/catalog/item_spec.rb.
    allow_any_instance_of(::Catalog::Item).to receive(:business_rules)
      .and_return([:stand_in_rule])
    allow_any_instance_of(::VirtualAgent::App).to receive(:mandate_business_rules?)
      .and_return(true)

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: false)
    end
  end

  it 'returns multiturn_supported=true when the item has no active business rules even if Virtual Agent mandates them',
     testID: '61665507' do
    # Fidelity note: covers testIDs 61665507 (agent) and 61665552 (requester)
    # — +Catalog::Item#business_rules+ scopes to state: active, so inactive-
    # only rules produce an empty relation ⇒ +business_rules.present? ⇒ false+.
    item = build_service_item

    allow_any_instance_of(::Catalog::Item).to receive(:business_rules)
      .and_return([])
    allow_any_instance_of(::VirtualAgent::App).to receive(:mandate_business_rules?)
      .and_return(true)

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: true)
    end
  end

  it 'returns multiturn_supported=true when the item has an active business rule but Virtual Agent does not mandate business rules',
     testID: '61665508' do
    # Fidelity note: covers testIDs 61665508/61665509/61665510 (agent,
    # mandate=false variants) and 61665553/61665554/61665555 (requester
    # equivalents).
    item = build_service_item

    allow_any_instance_of(::Catalog::Item).to receive(:business_rules)
      .and_return([:stand_in_rule])
    allow_any_instance_of(::VirtualAgent::App).to receive(:mandate_business_rules?)
      .and_return(false)

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn!(body, item_id: item.id, expected: true)
    end
  end
end

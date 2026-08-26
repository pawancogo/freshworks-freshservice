# frozen_string_literal: true

# Converted from
# freshservice_automation/spec/ESM/virtual_agent/va_freddy_acl_api_service_item_spec.rb
# (File 1 of 2 — visibility, draft exclusion, core multiturn booleans, validations.)
#
# Scope: API-assertable portions of the Virtual Agent "Freddy ACL" flow for
#
#   POST /api/channel/freddy/acl  (Channel::FreddyController#acl,
#                                   module: 'service_items')
#
# The automation source covers four families of cases:
#
#   1. Visibility filter per audience (admin / non-admin agent / requester)
#      across service-item visibilities (All agents / Agent groups in / Agent
#      groups NOT in / All requesters / Requester groups in / Requester groups
#      NOT in). The handler scopes items through
#      +catalog_items.active.visible.visible_to_user(user)+.
#   2. Draft exclusion — items with +visibility: :draft+ are filtered out
#      regardless of the actor.
#   3. Core multiturn_supported booleans — the +:freddy_acl+ blueprint view
#      delegates to +Catalog::Item#multiturn_supported?+ with +channel:
#      :multiturn+ (mandatory_fields_only, field_size_limit: 5,
#      dropdown_choices_limit: 20). Text-only permutations land here; field-
#      family permutations (dropdown/section/lookup/business-rules/etc.) live
#      in freddy_acl_service_items_multiturn_matrix_spec.rb.
#   4. Validator contract — missing / invalid +module+ / +ids+ / +user_id+
#      all return +400 Validation failed+ with the standard error shape.
#
# Fidelity note:
#   The source exhaustively compared the full V2 service-item payload from
#   +view_service_item+ with the freddy_acl response. The underlying
#   blueprint (+Catalog::ItemBlueprint#:freddy_acl+) is already covered by
#   +spec/app/blueprints/catalog/item_blueprint_spec.rb+ and the controller
#   contract by +spec/api/controllers/freddy_controller_spec.rb+. Here we
#   assert the endpoint-level contract: HTTP status, top-level envelope
#   shape, id round-trip, +multiturn_supported+ computation, +fields+ count
#   (mandatory-only filtering), and +link+ structure.

RSpec.describe 'Channel Freddy ACL - Service Items API', type: :request do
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
      name: "freddy_si_agent_#{SecureRandom.hex(4)}",
      email: "freddy_si_agent_#{SecureRandom.hex(6)}@freshservice.com"
    )
  end

  let(:basic_requester) do
    FactoryBot.create(
      :user,
      account: @account,
      name: "freddy_si_req_#{SecureRandom.hex(4)}",
      email: "freddy_si_req_#{SecureRandom.hex(6)}@freshservice.com",
      helpdesk_agent: 0
    )
  end

  # ── Groups ──────────────────────────────────────────────────────────
  let(:admin_group) do
    group = FactoryBot.build(
      :group,
      name: "fs_admin_grp_#{SecureRandom.hex(4)}",
      description: 'freddy_acl service-item spec admin group'
    )
    group.account_id = @account.id
    group.workspace_id = workspace_id
    group.save!
    group.agent_groups.create!(user_id: admin_user.id, account_id: @account.id)
    group
  end

  let(:agent_group) do
    group = FactoryBot.build(
      :group,
      name: "fs_agent_grp_#{SecureRandom.hex(4)}",
      description: 'freddy_acl service-item spec agent group'
    )
    group.account_id = @account.id
    group.workspace_id = workspace_id
    group.save!
    group.agent_groups.create!(user_id: non_admin_agent.id, account_id: @account.id)
    group
  end

  let(:requester_group_member) do
    rg = FactoryBot.build(
      :itil_requester_group,
      name: "fs_req_grp_member_#{SecureRandom.hex(4)}",
      description: 'freddy_acl spec requester-membership group'
    )
    rg.account_id = @account.id
    rg.workspace_id = workspace_id
    rg.manual_addition = true
    rg.save!
    rg.requester_group_mappings.create!(requester_id: basic_requester.id, account_id: @account.id)
    rg
  end

  let(:requester_group_other) do
    rg = FactoryBot.build(
      :itil_requester_group,
      name: "fs_req_grp_other_#{SecureRandom.hex(4)}",
      description: 'freddy_acl spec requester-exclusion group'
    )
    rg.account_id = @account.id
    rg.workspace_id = workspace_id
    rg.manual_addition = true
    rg.save!
    rg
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
    apply_item_visibility(item, opts)
    item.save!
    item[:display_id] = item.id
    item.save!
    assign_item_fields(item, opts[:fields])
    item
  end

  def apply_item_scope(item)
    item.category_id = category.id
    item.workspace_id = workspace_id
  end

  def apply_item_visibility(item, opts)
    item.visibility = opts.fetch(:visibility, ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    %i[group_visibility agent_group_visibility agent_group_visibilities requester_group_visibilities].each do |attr|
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

  def nine_fields(all_required:)
    (1..9).map { |i| text_field(required: all_required, label: "f_#{i}_#{SecureRandom.hex(2)}") }
  end

  def five_required_four_optional
    (1..5).map { |i| text_field(required: true, label: "req_#{i}_#{SecureRandom.hex(2)}") } +
      (1..4).map { |i| text_field(required: false, label: "opt_#{i}_#{SecureRandom.hex(2)}") }
  end

  def expected_link_for(item)
    "#{@account.main_url_protocol}://#{@account.host}/support/catalog/items/#{item.display_id}"
  end

  # Assert the +:freddy_acl+ blueprint envelope for a single-item response.
  def expect_service_item_shape!(entry, item:, multiturn_supported:, field_count:)
    expect(entry).to be_a(Hash)
    expect_entry_identity!(entry, item)
    expect_entry_multiturn!(entry, item: item, multiturn_supported: multiturn_supported, field_count: field_count)
  end

  def expect_entry_identity!(entry, item)
    expect(entry['id']).to eq(item.id)
    expect(entry['title']).to eq(item.name)
    expect(entry['short_description']).to eq(item.short_description)
  end

  def expect_entry_multiturn!(entry, item:, multiturn_supported:, field_count:)
    expect(entry['multiturn_supported']).to be(multiturn_supported)
    expect(entry['link']).to eq(expected_link_for(item))
    expect(entry['fields']).to be_an(Array)
    expect(entry['fields'].length).to eq(field_count)
  end

  before do
    @account.make_current
    Account.current.features.service_catalog.create unless Account.current.features_included?(:service_catalog)
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Admin visibility
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns items across all agent-visibility variants for admin (All agents, in-group, not-in-group)',
     testID: '61665469' do
    # Source testIds 61665469/61665470/61665471 seeded one item per agent
    # visibility variant and asserted admin saw all three with their full
    # detail envelope. We fold the three-item scenario into a single example:
    # the envelope (id/title/short_description/link/multiturn_supported/fields)
    # is the same for each variant; admin sees every variant.
    items = [
      build_service_item,
      build_service_item(
        agent_group_visibility: 2,
        agent_group_visibilities: { group_id: [admin_group.id] }
      ),
      build_service_item(
        agent_group_visibility: 2,
        agent_group_visibilities: { group_id: [agent_group.id] }
      )
    ]

    body = post_freddy_acl_service_items(
      user_id: admin_user.id.to_s,
      ids: items.map(&:id),
      headers: auth_headers
    )

    aggregate_failures 'admin sees all three agent-visibility variants' do
      expect(response).to have_http_status(:ok)
      expect(body.keys).to eq(['service_items'])
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).to match_array(items.map(&:id))

      sample = body['service_items'].find { |si| si['id'] == items.first.id }
      expect_service_item_shape!(sample, item: items.first, multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns published items visible to the requesting non-admin agent and excludes items in a different agent group',
     testID: '61665472' do
    # Source testIds 61665472/61665473/61665474/61665475/61665476 seeded a
    # mixed bag and asserted the agent saw only All-agent + agent-group items,
    # never other-group items. Covered in one assertion here over three items.
    all_agents_item    = build_service_item
    in_group_item      = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [agent_group.id] }
    )
    other_group_item   = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [admin_group.id] }
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [all_agents_item.id, in_group_item.id, other_group_item.id],
      headers: auth_headers
    )

    aggregate_failures 'agent visibility filter' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).to match_array([all_agents_item.id, in_group_item.id])
      expect(returned_ids).not_to include(other_group_item.id)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Draft exclusion
  # ═══════════════════════════════════════════════════════════════════════

  it 'excludes draft items from the admin response',
     testID: '61665477' do
    draft_item = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
    )
    published_item = build_service_item

    body = post_freddy_acl_service_items(
      user_id: admin_user.id.to_s,
      ids: [draft_item.id, published_item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).not_to include(draft_item.id)
      expect(returned_ids).to include(published_item.id)
    end
  end

  it 'excludes draft items from a non-admin agent response even when the agent would otherwise have visibility',
     testID: '61665478' do
    draft_in_agent_group = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [agent_group.id] }
    )
    published = build_service_item

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [draft_in_agent_group.id, published.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).not_to include(draft_in_agent_group.id)
      expect(returned_ids).to include(published.id)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Core multiturn_supported booleans — text-only permutations
  # ═══════════════════════════════════════════════════════════════════════
  #
  # Multiturn complexity rules (see ServiceBot::ComplexForm::CatalogItem):
  #   * field_size_limit    : 5    (mandatory-only)
  #   * mandatory_fields_only: true
  #   * supported_fields    : text, paragraph, checkbox, number, decimal,
  #                           date, url, dropdown
  #
  # Mandatory count / expected behaviour:
  #   0 fields                => multiturn_supported=true,  fields=0
  #   1 mandatory             => multiturn_supported=true,  fields=1
  #   5 mandatory + 4 opt     => multiturn_supported=true,  fields=5
  #   1 mandatory + 8 opt     => multiturn_supported=true,  fields=1
  #   9 non-mandatory         => multiturn_supported=true,  fields=0
  #   9 mandatory             => multiturn_supported=false, fields=9

  it 'returns multiturn_supported=true and zero fields for a service item with no fields (agent)',
     testID: '61665479' do
    item = build_service_item

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(body['service_items'].length).to eq(1)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns multiturn_supported=true with only the mandatory field for an item with 1 mandatory field (agent)',
     testID: '61665480' do
    item = build_service_item(
      fields: [text_field(required: true, label: "req_only_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 1)
    end
  end

  it 'returns multiturn_supported=true and zero fields for an item with only non-mandatory fields (agent)',
     testID: '61665481' do
    item = build_service_item(fields: nine_fields(all_required: false))

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      # +fields+ are mandatory-only in the blueprint payload, so 9 optional => 0.
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns multiturn_supported=true with the mandatory-only field set for a 5 mand + 4 opt item (agent)',
     testID: '61665483' do
    item = build_service_item(fields: five_required_four_optional)

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 5)
    end
  end

  it 'returns multiturn_supported=false and every mandatory field for an item with 9 mandatory fields (agent)',
     testID: '61665486' do
    item = build_service_item(fields: nine_fields(all_required: true))

    body = post_freddy_acl_service_items(
      user_id: non_admin_agent.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      # 9 > field_size_limit (5) => multiturn_supported=false; all 9
      # mandatory fields are returned.
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: false, field_count: 9)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Requester visibility
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns items visible to the requester across the All-requesters visibility and excludes other-group items',
     testID: '61665511' do
    # Source testIds 61665511/61665512/61665513/61665514/61665515 seeded the
    # requester-visibility matrix. Covered in one example here over three items.
    all_req_item    = build_service_item
    in_group_item   = build_service_item(
      group_visibility: ::Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: [requester_group_member.id] }
    )
    other_group_item = build_service_item(
      group_visibility: ::Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: [requester_group_other.id] }
    )

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [all_req_item.id, in_group_item.id, other_group_item.id],
      headers: auth_headers
    )

    aggregate_failures 'requester visibility filter' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).to match_array([all_req_item.id, in_group_item.id])
      expect(returned_ids).not_to include(other_group_item.id)
    end
  end

  it 'excludes draft items from a requester response even when the requester would otherwise have visibility',
     testID: '61665516' do
    draft_item = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
      group_visibility: ::Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: [requester_group_member.id] }
    )
    published = build_service_item

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [draft_item.id, published.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      returned_ids = body['service_items'].map { |si| si['id'] }
      expect(returned_ids).not_to include(draft_item.id)
      expect(returned_ids).to include(published.id)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Core multiturn_supported booleans — text-only permutations (requester)
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns multiturn_supported=true and zero fields for a service item with no fields (requester)',
     testID: '61665517' do
    item = build_service_item

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns multiturn_supported=true with only the mandatory field for an item with 1 mandatory field (requester)',
     testID: '61665518' do
    item = build_service_item(
      fields: [text_field(required: true, label: "req_req_#{SecureRandom.hex(2)}")]
    )

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 1)
    end
  end

  it 'returns multiturn_supported=true and zero fields for an item with only non-mandatory fields (requester)',
     testID: '61665519' do
    item = build_service_item(fields: nine_fields(all_required: false))

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns multiturn_supported=true with the mandatory-only field set for a 5 mand + 4 opt item (requester)',
     testID: '61665521' do
    item = build_service_item(fields: five_required_four_optional)

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: true, field_count: 5)
    end
  end

  it 'returns multiturn_supported=false and every mandatory field for an item with 9 mandatory fields (requester)',
     testID: '61665524' do
    item = build_service_item(fields: nine_fields(all_required: true))

    body = post_freddy_acl_service_items(
      user_id: basic_requester.id.to_s,
      ids: [item.id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_service_item_shape!(body['service_items'].first, item: item,
                                                              multiturn_supported: false, field_count: 9)
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Validator contract
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns 400 when module is missing', testID: '61665556' do
    # Contract note: when the +module+ key is entirely absent the validator
    # surfaces a +missing_field+ error with the standard "This field cannot
    # be empty" message.
    item = build_service_item

    body = post_freddy_acl_raw(
      payload: { user_id: admin_user.id.to_s, ids: [item.id] },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:bad_request)
      expect(body['description']).to eq('Validation failed')
      module_error = body['errors'].find { |e| e['field'] == 'module' }
      expect(module_error).to include(
        'field' => 'module',
        'code' => 'missing_field',
        'message' => 'This field cannot be empty'
      )
    end
  end

  it 'returns 400 when module is not one of the allowed values', testID: '61665557' do
    item = build_service_item

    body = post_freddy_acl_raw(
      payload: { user_id: admin_user.id.to_s, ids: [item.id], module: 'sas' },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:bad_request)
      module_error = body['errors'].find { |e| e['field'] == 'module' }
      expect(module_error).to include(
        'field' => 'module',
        'code' => 'invalid_value',
        'message' => "It should be one of these values: 'solution_articles,service_items,hybrid,groups,ticket'"
      )
    end
  end

  it 'returns an empty service_items envelope when a different (but valid) module is supplied',
     testID: '61665558' do
    item = build_service_item

    body = post_freddy_acl_raw(
      payload: {
        user_id: admin_user.id.to_s,
        ids: [item.id],
        module: 'solution_articles'
      },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(body.keys).to eq(['solution_articles'])
      expect(body['solution_articles']).to eq([])
    end
  end

  it 'returns an empty service_items envelope when ids is an empty array',
     testID: '61665559' do
    # Contract note: the validator declares +ids+ as an optional Array. An
    # empty array passes validation; the handler queries with no id filter
    # (which, via +ids.presence+ falls back to +service_item_ids.presence+,
    # also nil) and the resulting scope returns no records. This is the
    # endpoint's observable behaviour for an empty-id payload and is the
    # one we assert here.
    body = post_freddy_acl_service_items(
      user_id: admin_user.id.to_s,
      ids: [],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(body['service_items']).to eq([])
    end
  end

  it 'returns an empty service_items envelope when only non-existent ids are supplied',
     testID: '61665560' do
    nonexistent_id = (::Catalog::Item.maximum(:id) || 0) + 999_999

    body = post_freddy_acl_service_items(
      user_id: admin_user.id.to_s,
      ids: [nonexistent_id],
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(body['service_items']).to eq([])
    end
  end

  it 'returns 400 when user_id is not supplied', testID: '61665561' do
    item = build_service_item

    body = post_freddy_acl_raw(
      payload: { ids: [item.id], module: 'service_items' },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error).not_to be_nil
      # Numericality/required validators can register in either order;
      # both "missing_field" and "invalid_value" are valid shapes.
      expect(%w[missing_field invalid_value]).to include(user_id_error['code'])
    end
  end

  it 'returns 400 when the supplied user_id does not resolve to a user',
     testID: '61665562' do
    item = build_service_item
    nonexistent_user_id = (User.maximum(:id) || 0) + 999_999

    body = post_freddy_acl_raw(
      payload: {
        user_id: nonexistent_user_id,
        ids: [item.id],
        module: 'service_items'
      },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error).not_to be_nil
      expect(user_id_error['code']).to eq('invalid_value')
    end
  end

  it 'returns 400 when user_id is provided as a non-integer (array) value',
     testID: '61665563' do
    item = build_service_item

    body = post_freddy_acl_raw(
      payload: {
        user_id: [admin_user.id.to_s],
        ids: [item.id],
        module: 'service_items'
      },
      headers: auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error).to include(
        'field' => 'user_id',
        'code' => 'invalid_value',
        'message' => 'should only be an integer'
      )
    end
  end
end

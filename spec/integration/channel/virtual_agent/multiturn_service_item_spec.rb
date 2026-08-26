# frozen_string_literal: true

# Converted from
# freshservice_automation/spec/ESM/virtual_agent/va_multiturn_service_item_api_spec.rb
#
# Scope: API-assertable portions of the Virtual Agent "multiturn service item"
# flow, exercising
#
#   GET /api/channel/service_catalog/items/:id
#     (ServiceBot::Channel::ServiceCatalog::ItemsController#show)
#
# Authentication: freshchannel JWT + run-as-user header. The controller
# resolves +current_user+ from the +run-as-user+ email and scopes the item
# through +current_account.catalog_items.active.visible.visible_to_user+.
#
# Coverage matrix in the source (21 testIds):
#
#   1. Admin visibility across 3 agent-visibility variants (All agents, admin
#      in restricted group, admin NOT in restricted group — admins see all).
#   2. Non-admin agent visibility across 3 agent-visibility variants (All
#      agents, agent in group, agent NOT in group -> 404).
#   3. Draft exclusion (admin, agent).
#   4. Mandatory-field filtering + multiturn_supported boolean, for agents and
#      requesters (only mandatory, mix mandatory + non-mandatory, only
#      non-mandatory).
#   5. Public-API view when +feature+ query param is absent (agent, requester).
#   6. Requester visibility across 3 requester-visibility variants.
#   7. Requester draft exclusion.
#   8. Invalid item id -> 404.
#
# Fidelity note:
#   - The source compares the full multiturn / public_api Blueprint payload
#     (including deep choice serialization). The Blueprint contract is
#     already covered by dedicated blueprint specs and the controller spec
#     (+components/service_bot/spec/controllers/service_bot/channel/service_catalog/items_controller_spec.rb+).
#     Here we reduce assertions to the request-spec contract: HTTP status,
#     top-level +service_item+ shape, id round-trip, +multiturn_supported+
#     computation, +fields+ count (mandatory-only filtering), and +link+
#     structure.
#
# Performance note (developer-machine only):
#   - The two +feature=nil+ examples (testIDs 61665575 + 61665583) exercise
#     the +Catalog::ItemBlueprint+ +:public_api+ view. On dev Macs the FIRST
#     +:public_api+ render in a process can stall for many minutes while
#     OpenSSL initializes its TLS context (the in-process FormServ adapter
#     emits the +OpenSSL VERIFY_NONE/VERIFY_PEER+ warning at that point).
#     The cost is paid once per process and does not reproduce in CI (where
#     +EnvHelper.mock_formserv?+ short-circuits the network path entirely).
#     Both examples are tagged +slow: true+ so locals can run the rest
#     quickly with +--tag ~slow+.

RSpec.describe 'Channel Multiturn Service Item API', type: :request do
  include Integration::Channel::MultiturnServiceItemApiHelper

  before_all do
    @account = make_account_current
  end

  let(:workspace_id) { Workspace.primary_workspace_display_id }
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }

  let(:channel_auth_headers) do
    {
      'Authorization' => auth_token_for(iss: 'freshchannel'),
      'Accept' => 'application/json',
      'Content-Type' => 'application/json'
    }
  end

  let(:non_admin_agent) do
    FactoryBot.create(
      :user_agent,
      account: @account,
      name: "mt_si_agent_#{SecureRandom.hex(4)}",
      email: "mt_si_agent_#{SecureRandom.hex(6)}@freshservice.com"
    )
  end

  let(:basic_requester) do
    FactoryBot.create(
      :user,
      account: @account,
      name: "mt_si_req_#{SecureRandom.hex(4)}",
      email: "mt_si_req_#{SecureRandom.hex(6)}@freshservice.com",
      helpdesk_agent: 0
    )
  end

  # Groups ─ one contains the admin, one contains the non-admin agent.
  let(:admin_group) do
    group = FactoryBot.build(
      :group,
      name: "mt_admin_grp_#{SecureRandom.hex(4)}",
      description: 'multiturn spec admin group'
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
      name: "mt_agent_grp_#{SecureRandom.hex(4)}",
      description: 'multiturn spec agent group'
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
      name: "mt_req_grp_member_#{SecureRandom.hex(4)}",
      description: 'multiturn spec requester-membership group'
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
      name: "mt_req_grp_other_#{SecureRandom.hex(4)}",
      description: 'multiturn spec requester-exclusion group'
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

  # Build a service item with the given attributes. Intentionally inline so
  # the helper stays compliant with HC-2 (no delegating to +spec/support/+
  # helpers from +spec/support/integration/+).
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

  # Build a minimal custom_text field hash the item accepts through its
  # +fields=+ writer. Inline so the spec stays self-contained.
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

  # Link the blueprint emits: "<protocol>://<host>/support/catalog/items/<display_id>".
  def expected_link_for(item)
    "#{@account.main_url_protocol}://#{@account.host}/support/catalog/items/#{item.display_id}"
  end

  # Minimum API contract for the multiturn blueprint payload.
  def expect_multiturn_shape!(body, item:, multiturn_supported:, field_count:)
    expect(body).to be_a(Hash)
    expect(body['service_item']).to be_a(Hash)
    si = body['service_item']
    expect_service_item_identity!(si, item)
    expect_multiturn_flags!(si, item: item, multiturn_supported: multiturn_supported, field_count: field_count)
  end

  def expect_service_item_identity!(service_item, item)
    expect(service_item['id']).to eq(item.id)
    expect(service_item['name']).to eq(item.name)
    expect(service_item['short_description']).to eq(item.short_description)
  end

  def expect_multiturn_flags!(service_item, item:, multiturn_supported:, field_count:)
    expect(service_item['multiturn_supported']).to be(multiturn_supported)
    expect(service_item['fields']).to be_an(Array)
    expect(service_item['fields'].length).to eq(field_count)
    expect(service_item['link']).to eq(expected_link_for(item))
  end

  before do
    @account.make_current
    Account.current.features.service_catalog.create unless Account.current.features_included?(:service_catalog)
  end

  # ─────────────────────────────────────────────────────────────────────
  # Admin / agent visibility
  # ─────────────────────────────────────────────────────────────────────

  it "returns the service item for admin when visibility is 'All agents'",
     testID: '61665564' do
    item = build_service_item

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: admin_user.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns the service item for admin when visibility is 'Agent groups' and admin is a member",
     testID: '61665565' do
    item = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [admin_group.id] }
    )

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: admin_user.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns the service item for admin when visibility is 'Agent groups' and admin is NOT a member",
     testID: '61665566' do
    item = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [agent_group.id] }
    )

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: admin_user.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns the service item for a non-admin agent when visibility is 'All agents'",
     testID: '61665567' do
    item = build_service_item

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns the service item for a non-admin agent when visibility is 'Agent groups' and agent is a member",
     testID: '61665568' do
    item = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [agent_group.id] }
    )

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns 404 for a non-admin agent when visibility is 'Agent groups' and agent is NOT a member",
     testID: '61665569' do
    item = build_service_item(
      agent_group_visibility: 2,
      agent_group_visibilities: { group_id: [admin_group.id] }
    )

    show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end

  # ─────────────────────────────────────────────────────────────────────
  # Draft exclusion
  # ─────────────────────────────────────────────────────────────────────

  it 'returns 404 for an admin when the service item is in draft state',
     testID: '61665570' do
    item = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
    )

    show_multiturn_service_item(
      id: item.id,
      run_as_user: admin_user.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end

  it 'returns 404 for a non-admin agent when the service item is in draft state',
     testID: '61665571' do
    item = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
    )

    show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end

  # ─────────────────────────────────────────────────────────────────────
  # Multiturn field filtering (agent + requester)
  # ─────────────────────────────────────────────────────────────────────
  #
  # Multiturn complexity rules (see ServiceBot::ComplexForm::CatalogItem):
  #   * field_size_limit    : 5    (mandatory-only)
  #   * mandatory_fields_only: true
  #
  # 9 mandatory fields  => exceeds field_size_limit => multiturn_supported=false, fields=9
  # 5 mandatory + 4 not => 5 !> 5                    => multiturn_supported=true,  fields=5
  # 0 mandatory + 9 not => 0 !> 5                    => multiturn_supported=true,  fields=0

  it 'returns multiturn_supported=false and all mandatory fields when the item has only mandatory fields (agent)',
     testID: '61665572' do
    item = build_service_item(fields: nine_fields(all_required: true))

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: false, field_count: 9)
    end
  end

  it 'returns multiturn_supported=true with only the mandatory fields when the item mixes mandatory and non-mandatory fields (agent)',
     testID: '61665573' do
    item = build_service_item(fields: five_required_four_optional)

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 5)
    end
  end

  it 'returns multiturn_supported=true and zero fields when the item has only non-mandatory fields (agent)',
     testID: '61665574' do
    item = build_service_item(fields: nine_fields(all_required: false))

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns the full public-api payload (not the multiturn view) when feature=multiturn is not passed (agent)',
     testID: '61665575', slow: true do
    # Fidelity note: the source compares the full public-api Blueprint payload
    # (every field) against the +V2 /api/v2/catalog_items/:id+ response. That
    # Blueprint contract is already covered by the +:public_api+ view specs.
    # Here we only assert that omitting +feature=multiturn+ yields the
    # +public_api+ view (keys unique to public_api are present and the
    # +multiturn_supported+ field is absent). Use a field-less item to keep
    # the blueprint's custom_fields pipeline off the hot path.
    item = build_service_item

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: non_admin_agent.email,
      feature: nil,
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      si = body['service_item']
      expect(si).to be_a(Hash)
      expect(si['id']).to eq(item.id)
      expect(si['name']).to eq(item.name)
      expect(si).to have_key('custom_fields')
      expect(si).to have_key('visibility')
      expect(si).not_to have_key('multiturn_supported')
      expect(si).not_to have_key('link')
    end
  end

  # ─────────────────────────────────────────────────────────────────────
  # Requester visibility
  # ─────────────────────────────────────────────────────────────────────

  it "returns the service item for a requester when visibility is 'All requesters'",
     testID: '61665576' do
    item = build_service_item

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns the service item for a requester when visibility is 'Requester groups' and requester is a member",
     testID: '61665577' do
    item = build_service_item(
      group_visibility: ::Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: [requester_group_member.id] }
    )

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it "returns 404 for a requester when visibility is 'Requester groups' and requester is NOT a member",
     testID: '61665578' do
    item = build_service_item(
      group_visibility: ::Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: [requester_group_other.id] }
    )

    show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end

  it 'returns 404 for a requester when the service item is in draft state',
     testID: '61665579' do
    item = build_service_item(
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
    )

    show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end

  # ─────────────────────────────────────────────────────────────────────
  # Requester multiturn field filtering
  # ─────────────────────────────────────────────────────────────────────

  it 'returns multiturn_supported=false and all mandatory fields when the item has only mandatory fields (requester)',
     testID: '61665580' do
    item = build_service_item(fields: nine_fields(all_required: true))

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: false, field_count: 9)
    end
  end

  it 'returns multiturn_supported=true with only the mandatory fields when the item mixes mandatory and non-mandatory fields (requester)',
     testID: '61665581' do
    item = build_service_item(fields: five_required_four_optional)

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 5)
    end
  end

  it 'returns multiturn_supported=true and zero fields when the item has only non-mandatory fields (requester)',
     testID: '61665582' do
    item = build_service_item(fields: nine_fields(all_required: false))

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect_multiturn_shape!(body, item: item, multiturn_supported: true, field_count: 0)
    end
  end

  it 'returns the full public-api payload (not the multiturn view) when feature=multiturn is not passed (requester)',
     testID: '61665583', slow: true do
    # See fidelity note on testID 61665575.
    item = build_service_item

    body = show_multiturn_service_item(
      id: item.id,
      run_as_user: basic_requester.email,
      feature: nil,
      headers: channel_auth_headers
    )

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      si = body['service_item']
      expect(si).to be_a(Hash)
      expect(si['id']).to eq(item.id)
      expect(si['name']).to eq(item.name)
      expect(si).to have_key('custom_fields')
      expect(si).to have_key('visibility')
      expect(si).not_to have_key('multiturn_supported')
      expect(si).not_to have_key('link')
    end
  end

  # ─────────────────────────────────────────────────────────────────────
  # Validation / not-found
  # ─────────────────────────────────────────────────────────────────────

  it 'returns 404 when the service item id does not exist',
     testID: '61665584' do
    show_multiturn_service_item(
      id: 999_999_999,
      run_as_user: non_admin_agent.email,
      feature: 'multiturn',
      headers: channel_auth_headers
    )

    expect(response).to have_http_status(:not_found)
  end
end

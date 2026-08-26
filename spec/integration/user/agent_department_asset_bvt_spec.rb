# frozen_string_literal: true

# Build Verification Tests (BVT) for core user-management and CMDB entities.
#
# Covers CRUD operations across four API v2 resources and two private-API
# resources, validating end-to-end data integrity for:
#
#   - Agents       (POST, GET show/list via v2 — created by requester-to-agent conversion)
#   - Requesters   (POST, GET show/list, PUT update, DELETE forget via v2)
#   - Departments  (POST, GET show/list, PUT update, DELETE via v2)
#   - Assets       (POST, GET show/list, DELETE, PUT restore via v2)
#   - Asset Types  (GET list, GET fields via private API)
#   - Relationship Types (GET list via private API)
#
# Converted from:
#   freshservice_automation/spec/ESM/Admin/user_management/esm_agent_spec.rb

RSpec.describe 'API v2 Agent & Department BVT', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::Assets::AssetsApiHelper
  include Integration::Assets::AssetTypeApiHelper
  include Integration::Assets::AssetFieldsApiHelper

  before_all do
    @account = make_account_current
    @default_role_id = @account.roles.first.id

    seed_default_asset_types
    seed_ci_type_fields
    seed_asset_states
    seed_config_item_sources
    seed_default_relationship_types
    seed_prerequisite_records

    Cmdb::CiType.clear_from_cache
    @account.clear_ci_type_fields_from_cache
    @account.clear_asset_states_from_cache
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:get_headers) do
    { 'HTTP_COOKIE' => generate_cookie(admin_user) }
  end
  let(:v2_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:v2_get_headers) { { 'Authorization' => generate_authorization_header(admin_user) } }

  before { @account.make_current }

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  def seed_default_asset_types
    {
      'Services' => Cmdb::CmdbConstants::CI_TYPES[:services],
      'Hardware' => Cmdb::CmdbConstants::CI_TYPES[:hardware]
    }.each do |type_label, ref_id|
      Cmdb::CiType.unscoped.find_or_create_by!(account_id: @account.id, label: type_label) do |ci_type|
        ci_type.name = "#{type_label.gsub(/\s/, '_').downcase}_#{@account.id}"
        ci_type.description = ''
        ci_type.is_default = true
        ci_type.ref_id = ref_id
      end
    end
  end

  def seed_default_relationship_types
    [
      { forward: 'Depends On', backward: 'Used By' },
      { forward: 'Impacted By', backward: 'Impacts' },
      { forward: 'Sends Data To', backward: 'Receives Data From' }
    ].each do |rel|
      Cmdb::RelationshipType.find_or_create_by!(
        account_id: @account.id,
        forward_relationship: rel[:forward],
        backward_relationship: rel[:backward]
      ) { |rt| rt.is_default = true }
    end
  end

  def hardware_field_definitions
    [
      { name: 'Product', label: 'Product', field_type: 'default_product', position: 1, column_name: 'bigint_ci_01', required: true, col_type: 'bigint' },
      { name: 'Vendor', label: 'Vendor', field_type: 'default_vendor', position: 2, column_name: 'bigint_ci_02', required: false, col_type: 'bigint' },
      { name: 'Cost', label: 'Cost', field_type: 'default_cost', position: 3, column_name: 'decimal_ci_01', required: false, col_type: 'number' },
      { name: 'Warranty', label: 'Warranty', field_type: 'default_warranty', position: 4, column_name: 'integer_ci_02', required: false, col_type: 'integer' },
      { name: 'Acquisition Date', label: 'Acquisition Date', field_type: 'default_acquisition_date', position: 5, column_name: 'datetime_ci_01', required: false, col_type: 'date' },
      { name: 'Warranty Expiry Date', label: 'Warranty Expiry Date', field_type: 'default_warranty_expiry_date', position: 6, column_name: 'datetime_ci_02', required: false, col_type: 'date' },
      { name: 'Domain', label: 'Domain', field_type: 'default_domain', position: 7, column_name: 'bigint_ci_03', required: false, col_type: 'bigint' },
      { name: 'Asset State', label: 'Asset State', field_type: 'default_asset_state', position: 8, column_name: 'integer_ci_01', required: true, col_type: 'integer' },
      { name: 'Serial Number', label: 'Serial Number', field_type: 'default_serial_number', position: 10, column_name: 'string_ci_02', required: false, col_type: 'text' },
      { name: 'Last Audit Date', label: 'Last Audit Date', field_type: 'default_last_audit_date', position: 11, column_name: 'datetime_ci_03', required: false, col_type: 'date' }
    ]
  end

  def build_ci_type_field_rows(field_defs)
    now = Time.current
    field_defs.filter_map do |f|
      internal_name = "#{f[:name].gsub(/\s/, '_').gsub(/\W/, '').downcase}_#{f[:ci_type_id]}"
      next if Cmdb::CiTypeField.unscoped.exists?(account_id: @account.id, name: internal_name, ci_type_id: f[:ci_type_id])

      {
        account_id: @account.id, ci_type_id: f[:ci_type_id],
        name: internal_name, label: f[:label], description: '',
        field_type: f[:field_type], position: f[:position],
        table_name: 'cmdb_ci_level_0_fields', column_name: f[:column_name],
        required: f[:required], col_type: f[:col_type],
        deleted: false, created_at: now, updated_at: now
      }
    end
  end

  def seed_ci_type_fields
    hw_type = Cmdb::CiType.find_by(label: 'Hardware')
    svc_type = Cmdb::CiType.find_by(label: 'Services')

    field_defs = []
    hardware_field_definitions.each { |f| field_defs << f.merge(ci_type_id: hw_type.id) } if hw_type

    if svc_type
      field_defs << { name: 'Health', label: 'Health', field_type: 'default_health',
                      position: 1, column_name: 'integer_ci_01', required: false,
                      col_type: 'integer', ci_type_id: svc_type.id }
    end

    rows = build_ci_type_field_rows(field_defs)
    Cmdb::CiTypeField.insert_all!(rows) if rows.any?
  end

  def seed_asset_states
    hw_type = Cmdb::CiType.find_by(label: 'Hardware')
    return unless hw_type

    asset_state_field = Cmdb::CiTypeField.unscoped.find_by(
      account_id: @account.id, ci_type_id: hw_type.id, field_type: 'default_asset_state'
    )
    return unless asset_state_field

    now = Time.current
    states = Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES.to_a
    rows = []
    idx = 0
    while idx < states.length
      name, _key = states[idx]
      state_id = idx + 1
      idx += 1
      next if Cmdb::CiTypeFieldValues.unscoped.exists?(
        account_id: @account.id, ci_type_field_id: asset_state_field.id, state_id: state_id
      )

      rows << {
        account_id: @account.id, ci_type_field_id: asset_state_field.id,
        name: name, state_id: state_id, is_default: true,
        deleted: false, position: state_id,
        created_at: now, updated_at: now
      }
    end

    Cmdb::CiTypeFieldValues.insert_all!(rows) if rows.any?
  end

  def seed_config_item_sources
    field_type_val = Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source]
    now = Time.current

    labels = Cmdb::CmdbHelper::AUTHORS_LABEL.values
    rows = []
    idx = 0
    while idx < labels.length
      author_label = labels[idx]
      idx += 1
      next if Itil::FieldChoice.unscoped.exists?(
        account_id: @account.id, field_type: field_type_val, value: author_label
      )

      rows << {
        account_id: @account.id,
        value: author_label,
        field_type: field_type_val,
        choice_id: idx,
        default: 1,
        position: idx,
        visible: 1,
        created_at: now,
        updated_at: now
      }
    end

    Itil::FieldChoice.insert_all!(rows) if rows.any?
  end

  def seed_location
    @location = Cmdb::Location.first
    return if @location

    loc = Cmdb::Location.new(name: "TestLocation_#{SecureRandom.hex(4)}", account_id: @account.id)
    loc.skip_workspace_id_validation = true
    loc.save!
    @location = loc
  end

  def seed_product
    ci_type_id = Cmdb::CiType.find_by(label: 'Hardware')&.id || Cmdb::CiType.first&.id
    @product = Itil::Product.first
    return if @product

    product_name = "TestProduct_#{SecureRandom.hex(4)}"
    now = Time.current
    Itil::Product.insert_all!([{
      name: product_name, ci_type_id: ci_type_id, category_id: ci_type_id,
      status: Itil::Product::STATUS_KEYS_BY_TOKEN[:production],
      acq_mode: Itil::Product::MODE_KEYS_BY_TOKEN[:both],
      account_id: @account.id, created_at: now, updated_at: now
    }])
    @product = Itil::Product.find_by!(name: product_name)
  end

  def seed_vendor
    @vendor = Itil::Vendor.first
    return if @vendor

    vendor_name = "TestVendor_#{SecureRandom.hex(4)}"
    now = Time.current
    Itil::Vendor.insert_all!([{
      name: vendor_name, account_id: @account.id, created_at: now, updated_at: now
    }])
    @vendor = Itil::Vendor.find_by!(name: vendor_name)
  end

  def seed_product_vendor
    return if Itil::ProductVendor.unscoped.exists?(account_id: @account.id, product_id: @product.id, vendor_id: @vendor.id)

    now = Time.current
    Itil::ProductVendor.insert_all!([{
      account_id: @account.id, product_id: @product.id, vendor_id: @vendor.id,
      price: 0, quantity: 1, created_at: now, updated_at: now
    }])
  end

  def seed_prerequisite_records
    seed_location
    seed_product
    seed_vendor
    seed_product_vendor
  end

  # ===========================================================================
  # Agent operations (via requester conversion)
  # ===========================================================================

  describe 'GET /api/v2/agents/:id (via conversion)' do
    it 'views a full-time agent after requester conversion', testID: '61649374' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"
      work_phone = Faker::PhoneNumber.phone_number
      mobile_phone = Faker::PhoneNumber.phone_number

      agent_result = create_agent_v2(
        headers: v2_headers,
        email: email,
        first_name: "St#{hex}",
        last_name: "Ln#{hex}",
        job_title: "T#{hex}",
        work_phone_number: work_phone,
        mobile_phone_number: mobile_phone,
        address: "A#{hex}",
        language: 'ar',
        time_zone: 'American Samoa',
        occasional: false,
        roles: [{ role_id: @default_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)
      agent_id = agent_result['agent']['id']

      result = get_agent_v2(user_id: agent_id, headers: v2_get_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['agent']['occasional']).to eq(false)
        expect(result['agent']['email']).to eq(email)
        expect(result['agent']['first_name']).to eq("St#{hex}")
        expect(result['agent']['last_name']).to eq("Ln#{hex}")
        expect(result['agent']['job_title']).to eq("T#{hex}")
        expect(result['agent']['work_phone_number']).to eq(work_phone)
        expect(result['agent']['mobile_phone_number']).to eq(mobile_phone)
        expect(result['agent']['address']).to eq("A#{hex}")
        expect(result['agent']['language']).to eq('ar')
        expect(result['agent']['time_zone']).to eq('American Samoa')
        expect(result['agent']['active']).to eq(true)
      end
    end
  end

  describe 'GET /api/v2/agents (via conversion)' do
    it 'lists agents and finds occasional agent after conversion', testID: '61649375' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"
      work_phone = Faker::PhoneNumber.phone_number
      mobile_phone = Faker::PhoneNumber.phone_number

      create_agent_v2(
        headers: v2_headers,
        email: email,
        first_name: "St#{hex}",
        job_title: "T#{hex}",
        work_phone_number: work_phone,
        mobile_phone_number: mobile_phone,
        address: "A#{hex}",
        language: 'ar',
        time_zone: 'American Samoa',
        occasional: true,
        roles: [{ role_id: @default_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)

      result = list_agents_v2(headers: v2_get_headers, email: email)
      agents = result['agents']
      expect(agents.length).to be >= 1

      agent = agents.detect { |a| a['email'] == email }
      aggregate_failures do
        expect(agent).not_to be_nil
        expect(agent['occasional']).to eq(true)
        expect(agent['email']).to eq(email)
        expect(agent['first_name']).to eq("St#{hex}")
        expect(agent['job_title']).to eq("T#{hex}")
        expect(agent['work_phone_number']).to eq(work_phone)
        expect(agent['mobile_phone_number']).to eq(mobile_phone)
        expect(agent['address']).to eq("A#{hex}")
        expect(agent['language']).to eq('ar')
        expect(agent['time_zone']).to eq('American Samoa')
        expect(agent['active']).to eq(true)
      end
    end
  end

  # ===========================================================================
  # Requester CRUD
  # ===========================================================================

  describe 'POST /api/v2/requesters' do
    it 'creates a requester with all fields', testID: '61649376' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"
      work_phone = Faker::PhoneNumber.phone_number
      mobile_phone = Faker::PhoneNumber.phone_number

      result = create_requester_v2(
        first_name: "St#{hex}", last_name: "St#{hex}",
        primary_email: email, job_title: "T#{hex}",
        work_phone_number: work_phone, mobile_phone_number: mobile_phone,
        address: "A#{hex}", language: 'ar', time_zone: 'American Samoa',
        headers: v2_headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:created)
        expect(result['requester']['primary_email']).to eq(email)
        expect(result['requester']['first_name']).to eq("St#{hex}")
        expect(result['requester']['last_name']).to eq("St#{hex}")
        expect(result['requester']['job_title']).to eq("T#{hex}")
        expect(result['requester']['work_phone_number']).to eq(work_phone)
        expect(result['requester']['mobile_phone_number']).to eq(mobile_phone)
        expect(result['requester']['address']).to eq("A#{hex}")
        expect(result['requester']['language']).to eq('ar')
        expect(result['requester']['time_zone']).to eq('American Samoa')
      end
    end
  end

  describe 'GET /api/v2/requesters/:id' do
    it 'views a requester with all fields', testID: '61649377' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"
      work_phone = Faker::PhoneNumber.phone_number
      mobile_phone = Faker::PhoneNumber.phone_number

      created = create_requester_v2(
        first_name: "St#{hex}", primary_email: email,
        job_title: "T#{hex}", work_phone_number: work_phone,
        mobile_phone_number: mobile_phone, address: "A#{hex}",
        language: 'ar', time_zone: 'American Samoa',
        headers: v2_headers
      )
      expect(response).to have_http_status(:created)
      req_id = created['requester']['id']

      result = get_requester_v2(id: req_id, headers: v2_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['requester']['primary_email']).to eq(email)
        expect(result['requester']['first_name']).to eq("St#{hex}")
        expect(result['requester']['job_title']).to eq("T#{hex}")
        expect(result['requester']['work_phone_number']).to eq(work_phone)
        expect(result['requester']['mobile_phone_number']).to eq(mobile_phone)
        expect(result['requester']['address']).to eq("A#{hex}")
        expect(result['requester']['language']).to eq('ar')
        expect(result['requester']['time_zone']).to eq('American Samoa')
      end
    end
  end

  describe 'GET /api/v2/requesters' do
    it 'lists requesters and finds created requester', testID: '61649378' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"
      work_phone = Faker::PhoneNumber.phone_number
      mobile_phone = Faker::PhoneNumber.phone_number

      create_requester_v2(
        first_name: "St#{hex}", primary_email: email,
        job_title: "T#{hex}", work_phone_number: work_phone,
        mobile_phone_number: mobile_phone, address: "A#{hex}",
        language: 'ar', time_zone: 'American Samoa',
        headers: v2_headers
      )
      expect(response).to have_http_status(:created)

      result = list_requesters_v2(headers: v2_get_headers, email: email)
      requesters = result['requesters'].select { |r| r['primary_email'] == email }
      expect(requesters.length).to eq(1)

      requester = requesters[0]
      aggregate_failures do
        expect(requester['primary_email']).to eq(email)
        expect(requester['first_name']).to eq("St#{hex}")
        expect(requester['job_title']).to eq("T#{hex}")
        expect(requester['work_phone_number']).to eq(work_phone)
        expect(requester['mobile_phone_number']).to eq(mobile_phone)
        expect(requester['address']).to eq("A#{hex}")
        expect(requester['language']).to eq('ar')
        expect(requester['time_zone']).to eq('American Samoa')
      end
    end
  end

  describe 'DELETE /api/v2/requesters/:id/forget' do
    it 'forgets a requester and removes from list', testID: '61649379' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"

      created = create_requester_v2(
        first_name: "St#{hex}", primary_email: email,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created)
      req_id = created['requester']['id']

      forget_requester_v2(id: req_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content)

      result = list_requesters_v2(headers: v2_get_headers, email: email)
      forgotten = result['requesters']&.select { |r| r['primary_email'] == email } || []
      expect(forgotten).to eq([])
    end
  end

  describe 'PUT /api/v2/requesters/:id' do
    it 'updates a requester with new attributes', testID: '61649380' do
      hex = SecureRandom.hex(6)
      email = "st#{hex}@freshservice.com"

      created = create_requester_v2(
        first_name: "St#{hex}", primary_email: email,
        job_title: "T#{hex}", work_phone_number: "P#{hex}",
        mobile_phone_number: "M#{hex}", address: "A#{hex}",
        language: 'ar', time_zone: 'American Samoa',
        headers: v2_headers
      )
      expect(response).to have_http_status(:created)
      req_id = created['requester']['id']

      update_hex = SecureRandom.hex(6)
      update_work_phone = Faker::PhoneNumber.phone_number
      update_mobile_phone = Faker::PhoneNumber.phone_number

      update_requester_v2(
        id: req_id,
        first_name: "At#{update_hex}", job_title: "Tt#{update_hex}",
        work_phone_number: update_work_phone, mobile_phone_number: update_mobile_phone,
        address: "At#{update_hex}", language: 'ca', time_zone: 'Midway Island',
        headers: v2_headers
      )
      expect(response).to have_http_status(:ok)

      result = get_requester_v2(id: req_id, headers: v2_headers)
      requester = result['requester']
      aggregate_failures do
        expect(requester['first_name']).to eq("At#{update_hex}")
        expect(requester['job_title']).to eq("Tt#{update_hex}")
        expect(requester['work_phone_number']).to eq(update_work_phone)
        expect(requester['mobile_phone_number']).to eq(update_mobile_phone)
        expect(requester['address']).to eq("At#{update_hex}")
        expect(requester['language']).to eq('ca')
        expect(requester['time_zone']).to eq('Midway Island')
      end
    end
  end

  # ===========================================================================
  # Department CRUD
  # ===========================================================================

  describe 'POST /api/v2/departments' do
    it 'creates a department with head and prime users', testID: '61649381' do
      hex = SecureRandom.hex(6)

      head_result = create_requester_v2(first_name: "St#{hex}", primary_email: "st#{hex}@freshservice.com",
                                        headers: v2_headers)
      expect(response).to have_http_status(:created)
      head_user_id = head_result['requester']['id']

      prime_result = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                         headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = prime_result['requester']['id']

      dept_name = "SuperNova#{hex}"
      dept_desc = "Test description #{hex}"

      result = create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc,
                                    head_user_id: head_user_id, prime_user_id: prime_user_id)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq(dept_name)
        expect(result['department']['description']).to eq(dept_desc)
        expect(result['department']['head_user_id']).to eq(head_user_id)
        expect(result['department']['prime_user_id']).to eq(prime_user_id)
      end
    end
  end

  describe 'GET /api/v2/departments/:id' do
    it 'views a department with all fields', testID: '61649382' do
      hex = SecureRandom.hex(6)

      head_result = create_requester_v2(first_name: "St#{hex}", primary_email: "st#{hex}@freshservice.com",
                                        headers: v2_headers)
      expect(response).to have_http_status(:created)
      head_user_id = head_result['requester']['id']

      prime_result = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                         headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = prime_result['requester']['id']

      dept_name = "SuperNova+#{hex}"
      dept_desc = "Test description #{hex}"

      created = create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc,
                                     head_user_id: head_user_id, prime_user_id: prime_user_id)
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      result = get_department_v2(id: dept_id, headers: v2_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq(dept_name)
        expect(result['department']['description']).to eq(dept_desc)
        expect(result['department']['head_user_id']).to eq(head_user_id)
        expect(result['department']['prime_user_id']).to eq(prime_user_id)
      end
    end
  end

  describe 'DELETE /api/v2/departments/:id' do
    it 'deletes a department', testID: '61649383' do
      hex = SecureRandom.hex(6)

      head_result = create_requester_v2(first_name: "St#{hex}", primary_email: "st#{hex}@freshservice.com",
                                        headers: v2_headers)
      expect(response).to have_http_status(:created)
      head_user_id = head_result['requester']['id']

      prime_result = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                         headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = prime_result['requester']['id']

      created = create_department_v2(headers: v2_headers, name: "SuperNova#{hex}",
                                     description: "Test description #{hex}",
                                     head_user_id: head_user_id, prime_user_id: prime_user_id)
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      delete_department_v2(id: dept_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe 'PUT /api/v2/departments/:id' do
    it 'updates a department', testID: '61649384' do
      hex = SecureRandom.hex(6)

      head_result = create_requester_v2(first_name: "St#{hex}", primary_email: "st#{hex}@freshservice.com",
                                        headers: v2_headers)
      expect(response).to have_http_status(:created)

      prime_result = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                         headers: v2_headers)
      expect(response).to have_http_status(:created)

      created = create_department_v2(headers: v2_headers, name: "SuperNova#{hex}",
                                     description: "Test description #{hex}",
                                     head_user_id: head_result['requester']['id'],
                                     prime_user_id: prime_result['requester']['id'])
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      update_hex = SecureRandom.hex(6)
      update_department_v2(id: dept_id, headers: v2_headers,
                           name: "update#{update_hex}", description: "update #{update_hex}")
      expect(response).to have_http_status(:ok)

      result = get_department_v2(id: dept_id, headers: v2_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq("update#{update_hex}")
        expect(result['department']['description']).to eq("update #{update_hex}")
      end
    end
  end

  describe 'GET /api/v2/departments' do
    it 'lists departments and finds created department', testID: '61649385' do
      hex = SecureRandom.hex(6)

      head_result = create_requester_v2(first_name: "St#{hex}", primary_email: "st#{hex}@freshservice.com",
                                        headers: v2_headers)
      expect(response).to have_http_status(:created)
      head_user_id = head_result['requester']['id']

      prime_result = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                         headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = prime_result['requester']['id']

      dept_name = "SuperNova#{hex}"
      dept_desc = "Test description #{hex}"

      created = create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc,
                                     head_user_id: head_user_id, prime_user_id: prime_user_id)
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      result = list_departments_v2(headers: v2_get_headers)
      depts = result['departments'].select { |d| d['id'] == dept_id }
      expect(depts.length).to eq(1)

      dept = depts[0]
      aggregate_failures do
        expect(dept['name']).to eq(dept_name)
        expect(dept['description']).to eq(dept_desc)
        expect(dept['head_user_id']).to eq(head_user_id)
        expect(dept['prime_user_id']).to eq(prime_user_id)
      end
    end
  end

  # ===========================================================================
  # Asset CRUD
  # ===========================================================================

  describe 'POST /api/v2/assets' do
    it 'creates an asset with all fields', testID: '61649386' do
      hex = SecureRandom.hex(6)

      dept_result = create_department_v2(headers: v2_headers, name: "SuperNova#{hex}",
                                         description: "Test description #{hex}")
      expect(response).to have_http_status(:ok)
      dept_id = dept_result['department']['id']

      agent_result = create_agent_v2(
        headers: v2_headers,
        email: "st#{hex}@freshservice.com",
        first_name: "St#{hex}",
        occasional: false,
        roles: [{ role_id: @default_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)
      agent_id = agent_result['agent']['id']

      user_req = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@gmail#{hex}.com",
                                     department_ids: [dept_id],
                                     headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = user_req['requester']['id']

      types_result = list_asset_types(per_page: 100, headers: get_headers)
      services_type = types_result['asset_types'].detect { |t| t['name'] == 'Services' }
      expect(services_type).not_to be_nil, 'Services asset type must exist in test DB'

      asset_name = "Asset #{hex}"
      asset_tag = "Asset_Tag_test_#{hex}"

      result = create_asset_v2(
        name: asset_name, asset_type_id: services_type['id'],
        asset_tag: asset_tag, description: 'assert desc',
        assigned_on: (DateTime.now - 1).iso8601,
        agent_id: agent_id, department_id: dept_id,
        location_id: @location.id, user_id: prime_user_id,
        headers: v2_headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['asset']['name']).to eq(asset_name)
        expect(result['asset']['description']).to eq('assert desc')
        expect(result['asset']['user_id']).to eq(prime_user_id)
        expect(result['asset']['agent_id']).to eq(agent_id)
        expect(result['asset']['department_id']).to eq(dept_id)
        expect(result['asset']['asset_type_id']).to eq(services_type['id'])
        expect(result['asset']['location_id']).to eq(@location.id)
      end
    end
  end

  describe 'GET /api/_/asset_types' do
    it 'lists asset types including a custom child type', testID: '61649387' do
      types_result = list_asset_types(per_page: 100, headers: get_headers)
      services_type = types_result['asset_types'].detect { |t| t['name'] == 'Services' }
      expect(services_type).not_to be_nil, 'Services asset type must exist in test DB'

      hex = SecureRandom.hex(6)
      child_name = "custom_hardware #{hex}"
      child_desc = 'Created for Automation'

      create_asset_type(name: child_name, description: child_desc,
                        parent_asset_type_id: services_type['id'], headers: get_headers)
      expect(response).to have_http_status(:created)

      result = list_asset_types(per_page: 100, headers: get_headers)
      list_value = result['asset_types'].select { |t| t['name'] == child_name }
      expect(list_value).not_to eq([])

      aggregate_failures do
        expect(list_value.map { |t| t['name'] }).to match_array([child_name])
        expect(list_value.map { |t| t['description'] }).to match_array([child_desc])
        expect(list_value.map { |t| t['visible'] }).to match_array([true])
      end
    end
  end

  describe 'GET /api/_/asset_types/:id/fields' do
    it 'lists asset type fields for a custom child type', testID: '61649388' do
      ci_type_name = 'Hardware'
      types_result = list_asset_types(per_page: 100, headers: get_headers)
      hardware_type = types_result['asset_types'].detect { |t| t['name'] == ci_type_name }
      expect(hardware_type).not_to be_nil, 'Hardware asset type must exist in test DB'

      hex = SecureRandom.hex(6)
      child_name = "custom_hardware #{hex}"

      created = create_asset_type(name: child_name, description: 'Created for Automation',
                                   parent_asset_type_id: hardware_type['id'], headers: get_headers)
      expect(response).to have_http_status(:created)

      fields_result = list_asset_type_fields(asset_type_id: created['asset_type']['id'], headers: get_headers)
      expected_labels = %w[Product Vendor Cost Warranty]

      hardware_section = fields_result['asset_type_fields']&.detect { |s| s['field_header'] == ci_type_name }
      field_labels = hardware_section ? hardware_section['fields'].map { |f| f['label'] } : []
      expect(field_labels & expected_labels).not_to be_empty
    end
  end

  describe 'GET /api/v2/assets/:id' do
    it 'views an asset with all fields', testID: '61649389' do
      hex = SecureRandom.hex(6)

      dept_result = create_department_v2(headers: v2_headers, name: "SuperNova#{hex}",
                                         description: "Test description #{hex}")
      expect(response).to have_http_status(:ok)
      dept_id = dept_result['department']['id']

      agent_result = create_agent_v2(
        headers: v2_headers,
        email: "st#{hex}@freshservice.com",
        first_name: "St#{hex}",
        occasional: false,
        roles: [{ role_id: @default_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)
      agent_id = agent_result['agent']['id']

      user_req = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                     department_ids: [dept_id],
                                     headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = user_req['requester']['id']

      types_result = list_asset_types(per_page: 100, headers: get_headers)
      services_type = types_result['asset_types'].detect { |t| t['name'] == 'Services' }
      expect(services_type).not_to be_nil

      asset_name = "Asset #{hex}"
      created = create_asset_v2(
        name: asset_name, asset_type_id: services_type['id'],
        asset_tag: "Asset_Tag_test_#{hex}", description: 'assert desc',
        assigned_on: (DateTime.now - 1).iso8601,
        agent_id: agent_id, department_id: dept_id,
        location_id: @location.id, user_id: prime_user_id,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      display_id = created['asset']['display_id']

      result = view_asset_v2(display_id: display_id, headers: v2_get_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['asset']['name']).to eq(asset_name)
        expect(result['asset']['description']).to eq('assert desc')
        expect(result['asset']['user_id']).to eq(prime_user_id)
        expect(result['asset']['agent_id']).to eq(agent_id)
        expect(result['asset']['department_id']).to eq(dept_id)
        expect(result['asset']['asset_type_id']).to eq(services_type['id'])
        expect(result['asset']['location_id']).to eq(@location.id)
      end
    end
  end

  describe 'GET /api/v2/assets (list with type_fields)' do
    it 'lists assets and verifies type_fields', testID: '61649390' do
      hex = SecureRandom.hex(6)

      dept_result = create_department_v2(headers: v2_headers, name: "SuperNova#{hex}",
                                         description: "Test description #{hex}")
      expect(response).to have_http_status(:ok)
      dept_id = dept_result['department']['id']

      agent_result = create_agent_v2(
        headers: v2_headers,
        email: "st#{hex}@freshservice.com",
        first_name: "St#{hex}",
        occasional: false,
        roles: [{ role_id: @default_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)
      agent_id = agent_result['agent']['id']

      user_req = create_requester_v2(first_name: "xt#{hex}", primary_email: "xt#{hex}@freshservice.com",
                                     department_ids: [dept_id],
                                     headers: v2_headers)
      expect(response).to have_http_status(:created)
      prime_user_id = user_req['requester']['id']

      types_result = list_asset_types(per_page: 100, headers: get_headers)
      hardware_type = types_result['asset_types'].detect { |t| t['name'] == 'Hardware' }
      expect(hardware_type).not_to be_nil, 'Hardware asset type must exist in test DB'
      hw_id = hardware_type['id']

      serial_num = hex
      asset_name = "Asset #{hex}"
      type_fields_data = {
        "asset_state_#{hw_id}" => 'In Use',
        "product_#{hw_id}" => @product.id,
        "vendor_#{hw_id}" => @vendor.id,
        "serial_number_#{hw_id}" => serial_num,
        "cost_#{hw_id}" => 10_000
      }

      created = create_asset_v2(
        name: asset_name, asset_type_id: hw_id,
        asset_tag: "Asset_Tag_test_#{hex}", description: 'assert desc',
        assigned_on: (DateTime.now - 1).iso8601,
        agent_id: agent_id, department_id: dept_id,
        location_id: @location.id, user_id: prime_user_id,
        type_fields: type_fields_data,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      display_id = created['asset']['display_id']

      list_result = list_assets_v2(headers: v2_get_headers)
      list_value = list_result['assets'].select { |a| a['name'] == asset_name }
      expect(list_value).not_to eq([])

      asset_detail = view_asset_v2(display_id: display_id, include_param: 'type_fields', headers: v2_get_headers)
      asset_type_fields = asset_detail['asset']['type_fields']

      aggregate_failures do
        expect(asset_type_fields["product_#{hw_id}"]).to eq(type_fields_data["product_#{hw_id}"])
        expect(asset_type_fields["asset_state_#{hw_id}"]).to eq(type_fields_data["asset_state_#{hw_id}"])
        expect(asset_type_fields["vendor_#{hw_id}"]).to eq(type_fields_data["vendor_#{hw_id}"])
        expect(asset_type_fields["serial_number_#{hw_id}"]).to eq(type_fields_data["serial_number_#{hw_id}"])
        expect(asset_type_fields["cost_#{hw_id}"]).to eq(type_fields_data["cost_#{hw_id}"])
        expect(list_value.map { |a| a['description'] }).to match_array(['assert desc'])
        expect(list_value.map { |a| a['user_id'] }).to match_array([prime_user_id])
        expect(list_value.map { |a| a['agent_id'] }).to match_array([agent_id])
        expect(list_value.map { |a| a['department_id'] }).to match_array([dept_id])
        expect(list_value.map { |a| a['location_id'] }).to match_array([@location.id])
      end
    end
  end

  describe 'DELETE /api/v2/assets/:id' do
    it 'deletes an asset', testID: '61649391' do
      hex = SecureRandom.hex(6)

      types_result = list_asset_types(per_page: 100, headers: get_headers)
      services_type = types_result['asset_types'].detect { |t| t['name'] == 'Services' }
      expect(services_type).not_to be_nil

      asset_name = "Asset #{hex}"
      created = create_asset_v2(
        name: asset_name, asset_type_id: services_type['id'],
        asset_tag: "Asset_Tag_test_#{hex}", description: 'assert desc',
        assigned_on: (DateTime.now - 1).iso8601,
        location_id: @location.id,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      display_id = created['asset']['display_id']

      delete_asset_v2(display_id: display_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content), -> { "status=#{response.status} body=#{response.body}" }

      list_result = list_assets_v2(headers: v2_get_headers)
      matching = list_result['assets'].select { |a| a['name'] == asset_name }
      expect(matching).to eq([])
    end
  end

  describe 'PUT /api/v2/assets/:id/restore' do
    it 'restores a deleted asset', testID: '61649392' do
      hex = SecureRandom.hex(6)

      types_result = list_asset_types(per_page: 100, headers: get_headers)
      services_type = types_result['asset_types'].detect { |t| t['name'] == 'Services' }
      expect(services_type).not_to be_nil

      asset_name = "Asset #{hex}"
      created = create_asset_v2(
        name: asset_name, asset_type_id: services_type['id'],
        asset_tag: "Asset_Tag_test_#{hex}", description: 'assert desc',
        assigned_on: (DateTime.now - 1).iso8601,
        location_id: @location.id,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      display_id = created['asset']['display_id']

      delete_asset_v2(display_id: display_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content), -> { "status=#{response.status} body=#{response.body}" }

      restore_asset_v2(display_id: display_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content), -> { "status=#{response.status} body=#{response.body}" }

      list_result = list_assets_v2(headers: v2_get_headers)
      matching = list_result['assets'].select { |a| a['name'] == asset_name }
      expect(matching).not_to eq([])
    end
  end

  # ===========================================================================
  # Relationship Types
  # ===========================================================================

  describe 'GET /api/_/relationship_types' do
    it 'lists relationship types with known upstream and downstream relations', testID: '61649393' do
      get '/api/_/relationship_types', headers: get_headers
      result = parse_response_body

      expect(response).to have_http_status(:ok)

      upstream_relations = result['relationship_types'].map { |rt| rt['upstream_relation'] }
      downstream_relations = result['relationship_types'].map { |rt| rt['downstream_relation'] }

      # Derived from seed_default_relationship_types; update here if seeds change.
      seeded_upstream = ['Used By', 'Impacts', 'Receives Data From']
      seeded_downstream = ['Depends On', 'Impacted By', 'Sends Data To']

      aggregate_failures do
        seeded_upstream.each { |rel| expect(upstream_relations).to include(rel) }
        seeded_downstream.each { |rel| expect(downstream_relations).to include(rel) }
      end
    end
  end
end

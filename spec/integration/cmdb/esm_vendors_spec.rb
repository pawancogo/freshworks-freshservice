# frozen_string_literal: true

RSpec.describe 'API Vendors', type: :request do
  include Integration::Cmdb::VendorApiHelper
  include Integration::Cmdb::ProductApiHelper
  include Integration::Assets::AssetsApiHelper
  include Integration::Assets::AssetTypeApiHelper
  include Integration::ContractApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:read_headers) { headers.except('Content-Type') }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  before do
    @account.make_current
  end

  def vendor_address
    {
      'line1' => 'No 6, Vivekanandhar Theru Dubai kuruku sandhu',
      'city' => 'Dubai Main road',
      'state' => 'Dubai',
      'country' => 'Dubai',
      'zipcode' => '12345'
    }
  end

  # ──────────────────────────────────────────────
  # CREATE
  # ──────────────────────────────────────────────
  describe 'POST /api/v2/vendors' do
    it 'creates a vendor with address', testID: '61643413' do
      vendor_name = "vendor_create_#{SecureRandom.hex(6)}"
      json = create_vendor(
        name: vendor_name,
        description: 'This is a test vendor',
        address: vendor_address,
        headers: headers
      )

      expect(response).to have_http_status(:created), -> { response.body }
      expect(json.dig('vendor', 'name')).to eq(vendor_name)
    end

    it 'returns validation error when name is blank', testID: '61643417' do
      json = create_vendor(name: '', headers: headers)

      expect(response).to have_http_status(:bad_request), -> { response.body }
      error = json['errors'].find { |e| e['field'] == 'name' }
      expect(error).to be_present
      expect(error['message']).to include('mandatory')
    end

    it 'returns validation error when name already exists', testID: '61643418' do
      vendor_name = "vendor_dup_#{SecureRandom.hex(6)}"
      create_vendor(name: vendor_name, headers: headers)
      expect(response).to have_http_status(:created), -> { response.body }

      create_vendor(name: vendor_name, headers: headers)

      expect(response).to have_http_status(:conflict), -> { response.body }
    end
  end

  # ──────────────────────────────────────────────
  # SHOW
  # ──────────────────────────────────────────────
  describe 'GET /api/v2/vendors/:id' do
    it 'returns vendor details', testID: '61643414' do
      vendor_name = "vendor_show_#{SecureRandom.hex(6)}"
      create_json = create_vendor(
        name: vendor_name,
        description: 'This is a test vendor',
        address: vendor_address,
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      json = get_vendor(id: vendor_id, headers: headers)

      expect(response).to have_http_status(:ok), -> { response.body }
      expect(json.dig('vendor', 'name')).to eq(vendor_name)
    end

    it 'returns 404 for invalid vendor ID', testID: '61643419' do
      get_vendor(id: rand(100_000..999_999), headers: headers)

      expect(response).to have_http_status(:not_found), -> { response.body }
    end
  end

  # ──────────────────────────────────────────────
  # UPDATE
  # ──────────────────────────────────────────────
  describe 'PUT /api/v2/vendors/:id' do
    it 'updates a vendor name', testID: '61643415' do
      create_json = create_vendor(
        name: "vendor_upd_orig_#{SecureRandom.hex(6)}",
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      updated_name = "vendor_upd_new_#{SecureRandom.hex(6)}"
      json = update_vendor(id: vendor_id, name: updated_name, headers: headers)

      expect(response).to have_http_status(:ok), -> { response.body }
      expect(json.dig('vendor', 'name')).to eq(updated_name)
    end

    it 'returns validation error when updating name to blank', testID: '61643416' do
      create_json = create_vendor(
        name: "vendor_upd_blank_#{SecureRandom.hex(6)}",
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      json = update_vendor(id: vendor_id, name: '', headers: headers)

      expect(response).to have_http_status(:bad_request), -> { response.body }
      error = json['errors'].find { |e| e['field'] == 'name' }
      expect(error).to be_present
      expect(error['message']).to include('minimum of 1')
    end

    it 'returns validation error when updating to an existing name', testID: '61643420' do
      existing_name = "vendor_existing_#{SecureRandom.hex(6)}"
      create_vendor(name: existing_name, headers: headers)
      expect(response).to have_http_status(:created), -> { response.body }

      create_json = create_vendor(
        name: "vendor_upd_dup_#{SecureRandom.hex(6)}",
        description: 'This is a test vendor',
        address: vendor_address,
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      update_vendor(id: vendor_id, name: existing_name, headers: headers)

      expect(response).to have_http_status(:conflict), -> { response.body }
    end
  end

  # ──────────────────────────────────────────────
  # DELETE
  # ──────────────────────────────────────────────
  describe 'DELETE /api/v2/vendors/:id' do
    it 'deletes a vendor', testID: '61643421' do
      create_json = create_vendor(
        name: "vendor_del_#{SecureRandom.hex(6)}",
        description: 'This is a delete test vendor',
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      delete_vendor(id: vendor_id, headers: headers)

      expect(response).to have_http_status(:no_content), -> { response.body }
    end

    it 'returns error when deleting a vendor associated with a contract', testID: '61643425' do
      vendor_name = "vendor_contract_#{SecureRandom.hex(6)}"
      create_json = create_vendor(
        name: vendor_name,
        description: 'This is a test vendor',
        address: vendor_address,
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      create_contract(
        name: "contract_#{SecureRandom.hex(6)}",
        vendor_id: vendor_id,
        contract_type_id: 2,
        contract_number: "CNTR-#{SecureRandom.hex(6)}",
        approver_id: admin_user.id,
        cost: rand(1..220).round(1),
        start_date: Date.current.to_s,
        end_date: (Date.current + 5).to_s,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created), -> { response.body }

      json = delete_vendor(id: vendor_id, headers: headers)

      expect(response).to have_http_status(:bad_request), -> { response.body }
      error = json['errors'].find { |e| e['field'] == 'base' }
      expect(error).to be_present
      expect(error['message']).to include("Cannot delete vendor #{vendor_name}")
      expect(error['message']).to include('Contracts')
    end

    it 'returns error when deleting a vendor associated with an asset', testID: '61643426' do
      vendor_name = "vendor_asset_#{SecureRandom.hex(6)}"
      create_json = create_vendor(
        name: vendor_name,
        description: 'This is a test vendor',
        address: vendor_address,
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      all_types = list_asset_types(per_page: 100, headers: cookie_headers)
      hardware_type = all_types['asset_types'].find { |at| at['name'] == 'Hardware' }
      hardware_id = hardware_type['id']

      product_json = create_product(
        name: "product_#{SecureRandom.hex(6)}",
        asset_type_id: hardware_id,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      product_id = product_json.dig('product', 'id')

      add_vendor_to_product(
        product_id: product_id,
        vendor_id: vendor_id,
        headers: cookie_headers
      )

      create_asset_v2(
        name: "asset_#{SecureRandom.hex(6)}",
        asset_type_id: hardware_id,
        type_fields: {
          "product_#{hardware_id}" => product_id,
          "vendor_#{hardware_id}" => vendor_id,
          "asset_state_#{hardware_id}" => 'In Use'
        },
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }

      json = delete_vendor(id: vendor_id, headers: headers)

      expect(response).to have_http_status(:bad_request), -> { response.body }
      error = json['errors'].find { |e| e['field'] == 'base' }
      expect(error).to be_present
      expect(error['message']).to include("Cannot delete vendor #{vendor_name}")
      expect(error['message']).to include('Assets')
    end
  end

  # ──────────────────────────────────────────────
  # INDEX
  # ──────────────────────────────────────────────
  describe 'GET /api/v2/vendors' do
    it 'lists all vendors including created ones', testID: '61643422' do
      vendor1_name = "vendor_list1_#{SecureRandom.hex(6)}"
      vendor2_name = "vendor_list2_#{SecureRandom.hex(6)}"
      create_vendor(name: vendor1_name, headers: headers)
      expect(response).to have_http_status(:created), -> { response.body }
      create_vendor(name: vendor2_name, headers: headers)
      expect(response).to have_http_status(:created), -> { response.body }

      json = list_vendors(per_page: 100, headers: headers)

      expect(response).to have_http_status(:ok), -> { response.body }
      vendor_names = json['vendors'].map { |v| v['name'] }
      expect(vendor_names).to include(vendor1_name)
      expect(vendor_names).to include(vendor2_name)
    end

    it 'does not list deleted vendors', testID: '61643423' do
      deleted_name = "vendor_deleted_#{SecureRandom.hex(6)}"
      create_json = create_vendor(name: deleted_name, headers: headers)
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      delete_vendor(id: vendor_id, headers: headers)
      expect(response).to have_http_status(:no_content), -> { response.body }

      json = list_vendors(per_page: 100, headers: headers)

      expect(response).to have_http_status(:ok), -> { response.body }
      vendor_names = json['vendors'].map { |v| v['name'] }
      expect(vendor_names).not_to include(deleted_name)
    end
  end

  # ──────────────────────────────────────────────
  # ACCESS CONTROL
  # ──────────────────────────────────────────────
  describe 'access control' do
    let(:restricted_role_id) do
      json = create_role(
        name: "no_vendor_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: [:manage_tickets],
        headers: cookie_headers
      )
      json.dig('role', 'id')
    end
    let(:restricted_user) do
      agent_json = create_agent!(
        email: "restricted_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Restricted',
        roles: [{ role_id: restricted_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )
      @account.make_current
      User.find(agent_json['id'])
    end
    let(:restricted_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(restricted_user)
      }
    end

    it 'returns 403 for user without manage configuration privilege', testID: '61643424' do
      create_json = create_vendor(
        name: "vendor_acl_#{SecureRandom.hex(6)}",
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { response.body }
      vendor_id = create_json.dig('vendor', 'id')

      json = get_vendor(id: vendor_id, headers: restricted_headers)

      expect(response).to have_http_status(:forbidden), -> { response.body }
      expect(json['code']).to eq('access_denied')
      expect(json['message']).to eq('You are not authorized to perform this action.')
    end
  end

  # ──────────────────────────────────────────────
  # CRUD WITH CONTACT FIELDS
  # ──────────────────────────────────────────────
  describe 'vendor CRUD with contact fields' do
    it 'creates, shows, and updates vendor with contact_name, email, phone, and address', testID: '61643427' do
      vendor_name = "vendor_contact_#{SecureRandom.hex(6)}"
      contact_name = SecureRandom.alphanumeric(10)
      vendor_email = "#{SecureRandom.hex(5)}@yopmail.com"
      vendor_phone = rand(10**9..10**10 - 1).to_s
      address_data = {
        'line1' => 'No 6, Vivekanandhar Theru Dubai kuruku sandhu',
        'city' => 'Dubai Main road',
        'state' => 'Dubai',
        'country' => 'Dubai',
        'zipcode' => '12345'
      }

      json = create_vendor(
        name: vendor_name,
        description: 'This is a test vendor',
        contact_name: contact_name,
        email: vendor_email,
        phone: vendor_phone,
        address: address_data,
        headers: headers
      )

      aggregate_failures 'create response' do
        expect(response).to have_http_status(:created), -> { response.body }
        vendor = json['vendor']
        expect(vendor['name']).to eq(vendor_name)
        expect(vendor['contact_name']).to eq(contact_name)
        expect(vendor['email']).to eq(vendor_email)
        expect(vendor['phone']).to eq(vendor_phone)
        expect(vendor['address']).to include(address_data)
      end

      vendor_id = json.dig('vendor', 'id')

      show_json = get_vendor(id: vendor_id, headers: headers)

      aggregate_failures 'show response' do
        expect(response).to have_http_status(:ok), -> { response.body }
        vendor = show_json['vendor']
        expect(vendor['name']).to eq(vendor_name)
        expect(vendor['contact_name']).to eq(contact_name)
        expect(vendor['email']).to eq(vendor_email)
        expect(vendor['phone']).to eq(vendor_phone)
        expect(vendor['address']).to include(address_data)
      end

      updated_name = "vendor_contact_upd_#{SecureRandom.hex(6)}"
      updated_contact = SecureRandom.alphanumeric(10)
      updated_email = "#{SecureRandom.hex(5)}@yopmail.com"
      updated_phone = rand(10**9..10**10 - 1).to_s
      updated_address = {
        'line1' => 'No 6, Ovvaiyar Theru Main sandhu',
        'city' => 'chennai Main road',
        'state' => 'tamilnadu',
        'country' => 'India',
        'zipcode' => '600000'
      }

      update_json = update_vendor(
        id: vendor_id,
        name: updated_name,
        description: 'This is a test updated vendor',
        contact_name: updated_contact,
        email: updated_email,
        phone: updated_phone,
        address: updated_address,
        headers: headers
      )

      aggregate_failures 'update response' do
        expect(response).to have_http_status(:ok), -> { response.body }
        vendor = update_json['vendor']
        expect(vendor['name']).to eq(updated_name)
        expect(vendor['contact_name']).to eq(updated_contact)
        expect(vendor['email']).to eq(updated_email)
        expect(vendor['phone']).to eq(updated_phone)
        expect(vendor['address']).to include(updated_address)
      end
    end
  end
end

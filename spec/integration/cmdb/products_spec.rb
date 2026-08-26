# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'API Products', type: :request do
  include Integration::Cmdb::ProductApiHelper
  include Integration::Assets::AssetTypeApiHelper
  include Integration::Assets::AssetFieldsApiHelper
  include Integration::Assets::AssetsApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  # Use let (not let_it_be): admin must be resolved after Account.current is set per example.
  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:admin_cookie) { { 'HTTP_COOKIE' => generate_cookie(admin_user) } }
  let(:admin_auth) { { 'Authorization' => generate_authorization_header(admin_user) } }
  let(:all_asset_types) { list_asset_types(per_page: 200, headers: admin_cookie)['asset_types'] }
  let(:laptop_type) { all_asset_types.find { |at| at['name'] == 'Laptop' } }
  let(:computer_type) { all_asset_types.find { |at| at['name'] == 'Computer' } }
  let(:services_type) { all_asset_types.find { |at| at['name'] == 'Services' } }
  let(:consumable_type) { all_asset_types.find { |at| at['name'] == 'Consumable' } }
  let(:hardware_type) { all_asset_types.find { |at| at['name'] == 'Hardware' } }

  # No API endpoint exists for depreciations; FactoryBot is the only option.
  let(:depreciation) do
    @account.make_current
    create(:cmdb_finance_depreciation, account: @account)
  end

  before do
    @account = make_account_current
  end

  # ──────────────────────────────────────────────
  # LIST
  # ──────────────────────────────────────────────
  describe 'GET /api/_/products' do
    it 'lists products available in the account', testID: '61643428' do
      names = Array.new(3) { |i| "list_prod_#{i}_#{SecureRandom.hex(6)}" }
      names.each do |name|
        create_product(name: name, asset_type_id: laptop_type['id'], headers: admin_cookie)
        expect(response).to have_http_status(:created)
      end

      json = list_products(headers: admin_cookie)

      expect(response).to have_http_status(:ok)
      product_names = json['products'].map { |p| p['name'] }
      names.each { |name| expect(product_names).to include(name) }
    end

    context 'with unauthorized user' do
      let(:restricted_role) do
        json = create_role(
          name: "no_product_#{SecureRandom.hex(4)}",
          role_type: 2,
          privileges: [:manage_tickets],
          headers: admin_cookie.merge('Content-Type' => 'application/json')
        )
        json.dig('role', 'id')
      end
      let(:restricted_agent_email) { "restricted_#{SecureRandom.hex(4)}@freshservice.com" }
      let(:restricted_user) do
        create_agent!(
          email: restricted_agent_email,
          first_name: 'Restricted',
          roles: [{ role_id: restricted_role, assignment_scope: 'entire_helpdesk' }],
          headers: admin_cookie.merge('Content-Type' => 'application/json')
        )
        User.find_by!(email: restricted_agent_email)
      end
      let(:restricted_cookie) do
        { 'HTTP_COOKIE' => generate_cookie(restricted_user) }
      end

      it 'returns 403 for user without manage configuration privilege when listing', testID: '61643431' do
        json = list_products(headers: restricted_cookie)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end

      it 'returns 403 for user without privilege when viewing a product', testID: '61643432' do
        create_json = create_product(name: "priv_prod_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
        expect(response).to have_http_status(:created)
        product_id = create_json.dig('product', 'id')

        json = get_product(id: product_id, headers: restricted_cookie)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end

      it 'returns 403 for user without privilege when deleting', testID: '61643436' do
        create_json = create_product(name: "del_priv_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
        expect(response).to have_http_status(:created)
        product_id = create_json.dig('product', 'id')

        json = delete_product(id: product_id, headers: restricted_cookie)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end
  end

  # ──────────────────────────────────────────────
  # SHOW
  # ──────────────────────────────────────────────
  describe 'GET /api/_/products/:id' do
    it 'views a product by ID', testID: '61643429' do
      product_name = "view_prod_#{SecureRandom.hex(6)}"
      create_json = create_product(name: product_name, asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      json = get_product(id: product_id, headers: admin_cookie)

      expect(response).to have_http_status(:ok)
      expect(json.dig('product', 'name')).to eq(product_name)
    end

    it 'returns 404 for invalid product ID', testID: '61643430' do
      get_product(id: rand(100_000..999_999), headers: admin_cookie)

      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────
  # DELETE
  # ──────────────────────────────────────────────
  describe 'DELETE /api/_/products/:id' do
    it 'deletes a product', testID: '61643433' do
      create_json = create_product(name: "del_prod_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      delete_product(id: product_id, headers: admin_cookie)

      expect(response).to have_http_status(:no_content)
    end

    it 'verifies deleted product is not listed', testID: '61643434' do
      del_name = "del_verify_#{SecureRandom.hex(6)}"
      create_json = create_product(name: del_name, asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      delete_product(id: product_id, headers: admin_cookie)
      expect(response).to have_http_status(:no_content)

      json = list_products(headers: admin_cookie)
      expect(response).to have_http_status(:ok)
      product_names = json['products'].map { |p| p['name'] }
      expect(product_names).not_to include(del_name)
    end

    it 'returns 404 when deleting an invalid product ID', testID: '61643435' do
      delete_product(id: rand(100_000..999_999), headers: admin_cookie)

      expect(response).to have_http_status(:not_found)
    end

    it 'returns error when deleting a product associated with an asset', testID: '61643437' do
      product_name = "assoc_prod_#{SecureRandom.hex(6)}"
      create_json = create_product(name: product_name, asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      create_asset_v2(
        name: "asset_#{SecureRandom.hex(6)}",
        asset_type_id: laptop_type['id'],
        type_fields: { "product_#{hardware_type['id']}" => product_id ,
                        "asset_state_#{hardware_type['id']}" => 'In Use' },
        headers: admin_auth
      )
      expect(response).to have_http_status(:created)

      json = delete_product(id: product_id, headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json['errors'].first['message']).to include("Cannot delete product #{product_name} when Assets are associated")
    end
  end

  # ──────────────────────────────────────────────
  # CREATE
  # ──────────────────────────────────────────────
  describe 'POST /api/_/products' do
    it 'creates a product with all fields', testID: '61643438' do
      product_name = "full_prod_#{SecureRandom.hex(6)}"
      product_desc = "Test Description #{SecureRandom.hex(6)}"
      json = create_product(
        name: product_name,
        asset_type_id: laptop_type['id'],
        manufacturer: 'Dell',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        depreciation_type_id: depreciation.id,
        description: product_desc,
        headers: admin_cookie
      )

      expect(response).to have_http_status(:created)
      expect(json.dig('product', 'name')).to eq(product_name)
    end

    it 'returns error when creating with blank name', testID: '61643439' do
      name_json = create_product(
        name: '',
        asset_type_id: laptop_type['id'],
        headers: admin_cookie
      )

      expect(response).to have_http_status(:bad_request)
      expect(name_json.dig('errors', 0, 'field')).to eq('name')

      asset_type_id_json = create_product(
        name: "no_type_#{SecureRandom.hex(6)}",
        asset_type_id: nil,
        headers: admin_cookie
      )

      expect(response).to have_http_status(:bad_request)
      expect(asset_type_id_json.dig('errors', 0, 'field')).to eq('asset_type_id')
      expect(asset_type_id_json.dig('errors', 0, 'message')).to eq('This field cannot be empty')
    end

    it 'returns error when creating with invalid depreciation ID', testID: '61643440' do
      invalid_dep_id = rand(100_000..999_999)
      json = create_product(
        name: "dep_prod_#{SecureRandom.hex(6)}",
        asset_type_id: laptop_type['id'],
        manufacturer: 'Dell',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        depreciation_type_id: invalid_dep_id,
        description: "desc_#{SecureRandom.hex(6)}",
        headers: admin_cookie
      )

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('depreciation_type_id')
      expect(json.dig('errors', 0, 'message')).to eq("There is no depreciation which corresponds to this ID: #{invalid_dep_id}")
    end

    it 'returns error when creating with duplicate name', testID: '61643441' do
      dup_name = "dup_prod_#{SecureRandom.hex(6)}"
      create_product(name: dup_name, asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)

      json = create_product(name: dup_name, asset_type_id: laptop_type['id'], headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Name has already been taken')
    end

    it 'returns error when creating with invalid asset type ID', testID: '61643442' do
      invalid_type_id = rand(100_000..999_999)
      json = create_product(
        name: "inv_type_#{SecureRandom.hex(6)}",
        asset_type_id: invalid_type_id,
        headers: admin_cookie
      )

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq("There is no valid asset type which corresponds to this ID: #{invalid_type_id}")
    end

    it 'returns error when creating with depreciation for non-hardware/consumable asset type', testID: '61643443' do
      json = create_product(
        name: "svc_dep_prod_#{SecureRandom.hex(6)}",
        asset_type_id: services_type['id'],
        manufacturer: 'Dell',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        depreciation_type_id: depreciation.id,
        description: "desc_#{SecureRandom.hex(6)}",
        headers: admin_cookie
      )

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'message')).to eq(
        "The asset type which corresponds to this ID: #{services_type['id']}, is neither hardware nor consumable"
      )
    end

    it 'creates a consumable product with all fields', testID: '61643451' do
      product_name = "consumable_prod_#{SecureRandom.hex(6)}"
      json = create_product(
        name: product_name,
        asset_type_id: consumable_type['id'],
        manufacturer: 'Dell',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        description: "desc_#{SecureRandom.hex(6)}",
        headers: admin_cookie
      )

      expect(response).to have_http_status(:created)
      expect(json.dig('product', 'name')).to eq(product_name)
    end
  end

  # ──────────────────────────────────────────────
  # UPDATE
  # ──────────────────────────────────────────────
  describe 'PUT /api/_/products/:id' do
    it 'updates a product with valid data', testID: '61643444' do
      create_json = create_product(name: "upd_orig_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      updated_name = "upd_new_#{SecureRandom.hex(6)}"
      json = update_product(
        id: product_id,
        name: updated_name,
        asset_type_id: computer_type['id'],
        manufacturer: 'Lenovo',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        depreciation_type_id: depreciation.id,
        description: "desc_#{SecureRandom.hex(6)}",
        headers: admin_cookie
      )

      expect(response).to have_http_status(:ok)
      expect(json.dig('product', 'name')).to eq(updated_name)
    end

    it 'returns error when updating with blank name', testID: '61643445' do
      create_json = create_product(name: "upd_blank_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      json = update_product(id: product_id, name: '', headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Has 0 characters, it should have minimum of 1 characters and can have maximum of 255 characters')

      json = update_product(id: product_id, asset_type_id: nil, headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq('It should not be blank as this is a mandatory field')
    end

    it 'returns error when updating with invalid depreciation ID', testID: '61643446' do
      create_json = create_product(name: "upd_dep_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      invalid_dep_id = rand(100_000..999_999)
      json = update_product(id: product_id, depreciation_type_id: invalid_dep_id, headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('depreciation_type_id')
      expect(json.dig('errors', 0, 'message')).to eq("There is no depreciation which corresponds to this ID: #{invalid_dep_id}")
    end

    it 'returns error when updating with duplicate name', testID: '61643447' do
      existing_name = "existing_prod_#{SecureRandom.hex(6)}"
      create_product(name: existing_name, asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)

      create_json = create_product(name: "upd_dup_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      json = update_product(id: product_id, name: existing_name, headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Name has already been taken')
    end

    it 'returns error when updating with invalid asset type ID', testID: '61643448' do
      create_json = create_product(name: "upd_inv_type_#{SecureRandom.hex(6)}", asset_type_id: laptop_type['id'], headers: admin_cookie)
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      invalid_type_id = rand(100_000..999_999)
      json = update_product(id: product_id, asset_type_id: invalid_type_id, headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq("There is no valid asset type which corresponds to this ID: #{invalid_type_id}")
    end

    it 'returns 404 when updating an invalid product ID', testID: '61643449' do
      update_product(
        id: rand(100_000..999_999),
        name: "upd_404_#{SecureRandom.hex(6)}",
        asset_type_id: computer_type['id'],
        manufacturer: 'Lenovo',
        status: 'In Production',
        mode_of_procurement: 'Lease',
        depreciation_type_id: depreciation.id,
        description: "desc_#{SecureRandom.hex(6)}",
        headers: admin_cookie
      )

      expect(response).to have_http_status(:not_found)
    end

    it 'returns error when updating asset type to non-hardware/consumable for product with depreciation', testID: '61643450' do
      create_json = create_product(
        name: "upd_svc_#{SecureRandom.hex(6)}",
        asset_type_id: laptop_type['id'],
        depreciation_type_id: depreciation.id,
        headers: admin_cookie
      )
      expect(response).to have_http_status(:created)
      product_id = create_json.dig('product', 'id')

      json = update_product(id: product_id, asset_type_id: services_type['id'], headers: admin_cookie)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq(
        "The asset type which corresponds to this ID: #{services_type['id']}, is neither hardware nor consumable"
      )
    end
  end
end

# frozen_string_literal: true

RSpec.describe 'API Locations', type: :request do

  include Integration::Cmdb::LocationApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:default_address) do
    {
      line1: '1250 Bayhill Drive',
      line2: 'Suite 315',
      city: 'San Bruno',
      state: 'California',
      country: 'US',
      zipcode: '94066'
    }
  end

  before do
    @account = make_account_current
    enable_feature(:cmdb)
    headers['Authorization'] = generate_authorization_header(admin_user)
  end

  after do
    make_account_current do
      disable_feature(:cmdb)
    end
  end

  # ── CREATE ────────────────────────────────────────

  describe 'POST /api/v2/locations' do
    it 'creates a location with address', testID: '61643471', severity: 'high' do
      loc_name = "parent_api_#{SecureRandom.hex(6)}"
      json = create_location(name: loc_name, address: default_address)

      expect(response).to have_http_status(:created)
      expect(json.dig('location', 'name')).to eq(loc_name)
    end

    it 'returns error when name is blank', testID: '61643472', severity: 'high' do
      json = create_location(name: '', address: default_address)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('It should not be blank as this is a mandatory field')
    end

    it 'returns error when creating with a duplicate name at the same level', testID: '61643473', severity: 'high' do
      dup_name = "dup_loc_#{SecureRandom.hex(6)}"
      create_location(name: dup_name, address: default_address)
      expect(response).to have_http_status(:created)

      json = create_location(name: dup_name)

      expect(response).to have_http_status(:conflict)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Name has already been taken in this location tree.')
    end

    it 'returns error when creating at depth exceeding 5 levels', testID: '61643474', severity: 'high' do
      level_0_id = create_location(name: "loc_depth_0_#{SecureRandom.hex(4)}").dig('location', 'id')
      level_1_id = create_location(name: "loc_depth_1_#{SecureRandom.hex(4)}", parent_location_id: level_0_id).dig('location', 'id')
      level_2_id = create_location(name: "loc_depth_2_#{SecureRandom.hex(4)}", parent_location_id: level_1_id).dig('location', 'id')
      level_3_id = create_location(name: "loc_depth_3_#{SecureRandom.hex(4)}", parent_location_id: level_2_id).dig('location', 'id')
      level_4_id = create_location(name: "loc_depth_4_#{SecureRandom.hex(4)}", parent_location_id: level_3_id).dig('location', 'id')

      json = create_location(name: "loc_depth_5_#{SecureRandom.hex(4)}", parent_location_id: level_4_id)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('parent_location_id')
      expect(json.dig('errors', 0, 'message')).to eq('Cannot create location. Only 5 levels of location hierarchy are supported.')
    end
  end

  # ── SHOW ──────────────────────────────────────────

  describe 'GET /api/v2/locations/:id' do
    it 'returns location details by ID', testID: '61643475', severity: 'high' do
      loc_name = "viewable_loc_#{SecureRandom.hex(6)}"
      loc_address = {
        line1: '6,Vivekanandar Theru',
        line2: 'Dubai Kuruku Sandhu',
        city: 'Dubai Main Roadu',
        state: 'Dubai',
        country: 'US',
        zipcode: '94066'
      }
      created_id = create_location(name: loc_name, address: loc_address).dig('location', 'id')

      json = view_location(id: created_id)

      expect(response).to have_http_status(:ok)
      expect(json.dig('location', 'name')).to eq(loc_name)
    end

    it 'returns 404 for a non-existent location', testID: '61643476', severity: 'high' do
      view_location(id: rand(100_000_000..999_999_999))

      expect(response).to have_http_status(:not_found)
    end
  end

  # ── DELETE ────────────────────────────────────────

  describe 'DELETE /api/v2/locations/:id' do
    it 'deletes a location', testID: '61643477', severity: 'high' do
      created_id = create_location(name: "deletable_loc_#{SecureRandom.hex(6)}").dig('location', 'id')

      delete_location(id: created_id)

      expect(response).to have_http_status(:no_content)
    end

    it 'returns 404 when deleting a non-existent location', testID: '61643478', severity: 'high' do
      delete_location(id: rand(100_000_000..999_999_999))

      expect(response).to have_http_status(:not_found)
    end
  end

  # ── UPDATE ────────────────────────────────────────

  describe 'PUT /api/v2/locations/:id' do
    it 'updates name and address of a location', testID: '61643479', severity: 'high' do
      created_id = create_location(
        name: "temp_loc_#{SecureRandom.hex(6)}",
        address: {
          line1: '6,Vivekanandar Theru',
          line2: 'Dubai Kuruku Sandhu',
          city: 'Dubai Main Roadu',
          state: 'Dubai',
          country: 'US',
          zipcode: '94066'
        }
      ).dig('location', 'id')

      updated_name = "updated_loc_#{SecureRandom.hex(6)}"
      updated_address = {
        line1: '6,Dubai Kuruku Sandhu',
        line2: '',
        city: 'Dubai Main Roadu',
        state: 'Dubai',
        country: 'US',
        zipcode: '94066'
      }
      json = update_location(id: created_id, name: updated_name, address: updated_address)

      expect(response).to have_http_status(:ok)
      expect(json.dig('location', 'name')).to eq(updated_name)
    end

    it 'returns error when updating name to blank', testID: '61643480', severity: 'high' do
      created_id = create_location(name: "temp_loc_#{SecureRandom.hex(6)}", address: default_address).dig('location', 'id')

      json = update_location(id: created_id, name: '', address: default_address)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('The value provided is of type Null.It should be of type String')
    end

    it 'returns error when updating to a duplicate name at the same level', testID: '61643481', severity: 'high' do
      existing_name = "existing_loc_#{SecureRandom.hex(6)}"
      create_location(name: existing_name, address: default_address)
      expect(response).to have_http_status(:created)

      other_id = create_location(name: "other_loc_#{SecureRandom.hex(6)}", address: default_address).dig('location', 'id')

      json = update_location(id: other_id, name: existing_name)

      expect(response).to have_http_status(:conflict)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Name has already been taken in this location tree.')
    end

    it 'returns error when updating parent of a location that has children', testID: '61643482', severity: 'high' do
      parent_id = create_location(name: "parent_loc_#{SecureRandom.hex(6)}", address: default_address).dig('location', 'id')
      create_location(name: "child_loc_#{SecureRandom.hex(6)}", parent_location_id: parent_id)

      new_parent_id = create_location(name: "new_parent_loc_#{SecureRandom.hex(6)}", address: default_address).dig('location', 'id')

      json = update_location(id: parent_id, parent_location_id: new_parent_id)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'message')).to eq('Parent location can be updated only for locations without child locations.')
    end
  end

  # ── CRUD WITH CONTACT FIELDS ─────────────────────

  describe 'CRUD with contact_name, email, and phone' do
    it 'creates, shows, updates, and lists with contact fields', testID: '61643483', severity: 'high' do
      loc_name = "contact_loc_#{SecureRandom.hex(6)}"
      c_name = SecureRandom.alphanumeric(50)
      c_email = "#{SecureRandom.alphanumeric(20)}@yopmail.com"
      c_phone = SecureRandom.hex(10)
      loc_address = {
        line1: '6,Vivekanandar Theru',
        line2: 'Dubai Kuruku Sandhu',
        city: 'Dubai Main Roadu',
        state: 'Dubai',
        country: 'US',
        zipcode: '94066'
      }

      create_json = create_location(
        name: loc_name,
        contact_name: c_name,
        email: c_email,
        phone: c_phone,
        address: loc_address
      )
      created_id = create_json.dig('location', 'id')

      expect(response).to have_http_status(:created)
      aggregate_failures 'verify create response' do
        expect(create_json.dig('location', 'name')).to eq(loc_name)
        expect(create_json.dig('location', 'contact_name')).to eq(c_name)
        expect(create_json.dig('location', 'email')).to eq(c_email)
        expect(create_json.dig('location', 'phone')).to eq(c_phone)
        expect(create_json.dig('location', 'address')).to eq(loc_address.transform_keys(&:to_s))
      end

      show_json = view_location(id: created_id)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'verify show response' do
        expect(show_json.dig('location', 'name')).to eq(loc_name)
        expect(show_json.dig('location', 'contact_name')).to eq(c_name)
        expect(show_json.dig('location', 'email')).to eq(c_email)
        expect(show_json.dig('location', 'phone')).to eq(c_phone)
      end

      updated_name = "updated_contact_loc_#{SecureRandom.hex(6)}"
      updated_c_name = SecureRandom.alphanumeric(10)
      updated_c_email = "#{SecureRandom.alphanumeric(10)}@yopmail.com"
      updated_c_phone = SecureRandom.hex(5)
      updated_address = {
        line1: '6,Second Theru',
        line2: 'Pondy Kuruku Sandhu',
        city: 'Pondy Main Roadu',
        state: 'Pondy',
        country: 'INDIA',
        zipcode: '605003'
      }

      update_json = update_location(
        id: created_id,
        name: updated_name,
        contact_name: updated_c_name,
        email: updated_c_email,
        phone: updated_c_phone,
        address: updated_address
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'verify update response' do
        expect(update_json.dig('location', 'name')).to eq(updated_name)
        expect(update_json.dig('location', 'contact_name')).to eq(updated_c_name)
        expect(update_json.dig('location', 'email')).to eq(updated_c_email)
        expect(update_json.dig('location', 'phone')).to eq(updated_c_phone)
        expect(update_json.dig('location', 'address')).to eq(updated_address.transform_keys(&:to_s))
      end

      list_json = list_locations(per_page: 100)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'verify list response keys' do
        list_json['locations'].each do |loc|
          expect(loc.keys).to contain_exactly(
            'id', 'name', 'parent_location_id', 'primary_contact_id',
            'contact_name', 'email', 'phone', 'address',
            'created_at', 'updated_at', 'workspace_id'
          )
        end
      end
    end
  end

  # ── FILTER ────────────────────────────────────────

  describe 'GET /api/v2/locations (filter by name)' do
    it 'filters locations by name with a single match', testID: '61643484', severity: 'high' do
      loc_address = { line1: 'Address line1', line2: 'Address line2', city: 'Address city', state: 'Address state', country: 'Address country', zipcode: '1000' }
      locations = Array.new(5) do |i|
        name = "filter_loc_#{i}_#{SecureRandom.hex(4)}"
        id = create_location(name: name, address: loc_address).dig('location', 'id')
        { name: name, id: id }
      end
      query_location = locations.sample

      json = list_locations(query: "name:'#{query_location[:name]}'")

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json['locations'].length).to eq(1)
        expect(json['locations'].first['name']).to eq(query_location[:name])
        expect(json['locations'].first['id']).to eq(query_location[:id])
        expect(json['locations'].first['address']).to eq(loc_address.transform_keys(&:to_s))
      end
    end

    it 'returns all matching locations when multiple share the same name', testID: '61643485', severity: 'high' do
      shared_name = "filter_multi_#{SecureRandom.hex(6)}"
      parent_ids = Array.new(3) do |i|
        create_location(name: "filter_parent_#{i}_#{SecureRandom.hex(4)}").dig('location', 'id')
      end

      child_ids = parent_ids.map do |pid|
        create_location(name: shared_name, parent_location_id: pid).dig('location', 'id')
      end

      json = list_locations(query: "name:'#{shared_name}'")

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json['locations'].length).to eq(3)
        json['locations'].each do |loc|
          expect(loc['name']).to eq(shared_name)
          expect(child_ids).to include(loc['id'])
        end
      end
    end

    it 'returns empty list when no locations match the filter', testID: '61643486', severity: 'high' do
      json = list_locations(query: "name:'no_match_location_name'")

      expect(response).to have_http_status(:ok)
      expect(json['locations'].length).to eq(0)
    end

    it 'returns error for invalid filter format', testID: '61643487', severity: 'high' do
      json = list_locations(query: "invalid:'invalid_location_name'")

      expect(response).to have_http_status(:bad_request)
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'].length).to eq(1)
        expect(json['errors'].first['field']).to eq('query')
        expect(json['errors'].first['message']).to eq("Given query is invalid, expected format \"name:'string'\"")
        expect(json['errors'].first['code']).to eq('invalid_value')
      end
    end
  end
end

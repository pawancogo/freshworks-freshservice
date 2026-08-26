# frozen_string_literal: true

RSpec.describe 'API V2 Requesters', type: :request do
  include Integration::UserManagement::RequesterApiHelper
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::Core::LocationApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }

  let(:auth_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  before { @account.make_current }

  after do
    Account.reset_current_account
  end

  def unique_email(prefix = 'req')
    "#{prefix}-#{SecureRandom.hex(6)}@example.com"
  end

  def random_phone(digits = 8)
    Array.new(digits) { rand(10) }.join
  end

  # ──────────────────────────────────────────────
  # POST /api/v2/requesters
  # ──────────────────────────────────────────────
  describe 'POST /api/v2/requesters' do
    context 'successful creation' do
      it 'creates a requester with all valid fields', testID: '61649046' do
        dept = create_department!(headers: auth_headers, name: "Dept #{SecureRandom.hex(4)}")
        params = {
          first_name: SecureRandom.hex(4),
          last_name: SecureRandom.hex(4),
          job_title: SecureRandom.hex(4),
          primary_email: unique_email,
          secondary_emails: [unique_email('sec')],
          work_phone_number: random_phone,
          mobile_phone_number: random_phone(10),
          department_ids: [dept['id']],
          can_see_all_tickets_from_associated_departments: true,
          reporting_manager_id: nil,
          address: SecureRandom.hex(4),
          external_id: SecureRandom.hex(4),
          time_zone: 'Chennai',
          language: 'en',
          location_id: nil,
          background_information: 'tests'
        }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        requester = json['requester']
        expect(requester['id']).to be_present

        view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
        details = view_json['requester']
        params.each_key do |key|
          expect(details[key.to_s]).to eq(params[key]), "Mismatch on #{key}" unless key == :email
        end
      end

      it 'creates a requester with only mandatory fields', testID: '61649047' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        requester = json['requester']
        expect(requester['id']).to be_present

        view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
        details = view_json['requester']
        expect(details['first_name']).to eq(params[:first_name])
        expect(details['primary_email']).to eq(params[:primary_email])
      end

      it 'creates a requester with first_name and email', testID: '61649048' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['id']).to be_present

        view_json = view_requester_v2(id: json['requester']['id'], headers: auth_headers)
        details = view_json['requester']
        params.each_key do |key|
          expect(details[key.to_s]).to eq(params[key])
        end
      end

      it 'creates a requester with first_name and work_phone_number', testID: '61649049' do
        params = { first_name: SecureRandom.hex(4), work_phone_number: random_phone }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['id']).to be_present
        view_json = view_requester_v2(id: json['requester']['id'], headers: auth_headers)
        details = view_json['requester']
        params.each_key do |key|
          expect(details[key.to_s]).to eq(params[key])
        end
      end

      it 'creates a requester with first_name and mobile_phone_number', testID: '61649050' do
        params = { first_name: SecureRandom.hex(4), mobile_phone_number: random_phone(10) }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['id']).to be_present
        view_json = view_requester_v2(id: json['requester']['id'], headers: auth_headers)
        details = view_json['requester']
        params.each_key do |key|
          expect(details[key.to_s]).to eq(params[key])
        end
      end

      it 'accepts duplicate values in secondary_emails without error', testID: '61649051' do
        sec_email = unique_email('sec')
        params = {
          first_name: SecureRandom.hex(4),
          primary_email: unique_email,
          secondary_emails: [sec_email, sec_email]
        }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['id']).to be_present
        view_json = view_requester_v2(id: json['requester']['id'], headers: auth_headers)
        expect(view_json['requester']['secondary_emails']).to include(sec_email)
      end

      it 'creates a requester with valid time_format 24h', testID: '61649042' do
        params = {
          first_name: SecureRandom.hex(4),
          primary_email: unique_email,
          time_format: '24h'
        }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['time_format']).to eq('24h')
      end
    end

    context 'validation errors on create' do
      it 'returns error when primary and secondary email are the same', testID: '61649052' do
        email = unique_email
        params = {
          first_name: SecureRandom.hex(4),
          primary_email: email,
          secondary_emails: [email]
        }
        create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
      end

      it 'returns error when mandatory contact fields are missing', testID: '61649053' do
        params = { first_name: SecureRandom.hex(4) }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('email')
        expect(json['errors'][0]['message']).to include('One of the following is mandatory: primary_email, work_phone_number, mobile_phone_number')
        expect(json['errors'][0]['code']).to include('missing_field')
      end

      it 'returns error when id is passed on create', testID: '61649054' do
        params = {
          id: '14',
          first_name: SecureRandom.hex(4),
          primary_email: unique_email
        }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('id')
        expect(json['errors'][0]['message']).to include('Unexpected/invalid field in request')
        expect(json['errors'][0]['code']).to include('invalid_field')
      end

      it 'returns error when first_name is empty', testID: '61649055' do
        params = { first_name: '', primary_email: unique_email }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('first_name')
        expect(json['errors'][0]['message']).to include('It should not be blank as this is a mandatory field')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when last_name is null', testID: '61649056' do
        params = { first_name: SecureRandom.hex(4), last_name: nil, primary_email: unique_email }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('last_name')
        expect(json['errors'][0]['message']).to include('The value provided is of type Null.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when job_title is an integer', testID: '61649057' do
        params = { first_name: SecureRandom.hex(4), job_title: 23_424_342, primary_email: unique_email }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('job_title')
        expect(json['errors'][0]['message']).to include('The value provided is of type Integer.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when primary_email is null', testID: '61649058' do
        params = { first_name: SecureRandom.hex(4), primary_email: nil }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('email')
        expect(json['errors'][0]['message']).to include('The value provided is of type Null.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'accepts secondary_emails as null on create', testID: '61649059' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, secondary_emails: nil }
        create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
      end

      it 'returns error when work_phone_number is an array', testID: '61649060' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, work_phone_number: ['test'] }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('work_phone_number')
        expect(json['errors'][0]['message']).to include('The value provided is of type Array.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when mobile_phone_number is an array', testID: '61649061' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, mobile_phone_number: ['test'] }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('mobile_phone_number')
        expect(json['errors'][0]['message']).to include('The value provided is of type Array.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when reporting_manager_id is invalid', testID: '61649062' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, reporting_manager_id: 0 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('reporting_manager_id')
        expect(json['errors'][0]['message']).to include('There is no user who corresponds to this ID: 0')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when address is an integer', testID: '61649063' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, address: 1_231_231_231 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('address')
        expect(json['errors'][0]['message']).to include('The value provided is of type Integer.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when address exceeds 255 characters', testID: '61649064' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, address: 'a' * 256 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('address')
        expect(json['errors'][0]['message']).to eq('Has 256 characters, it can have maximum of 255 characters')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when time_zone is invalid', testID: '61649065' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, time_zone: 0 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('time_zone')
        expect(json['errors'][0]['message']).to include('It should be one of these values:')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when language is invalid', testID: '61649066' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, language: 23_423 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('language')
        expect(json['errors'][0]['message']).to include('It should be one of these values')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when location_id is invalid', testID: '61649067' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, location_id: 0 }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('location_id')
        expect(json['errors'][0]['message']).to include('There is no location which corresponds to this ID: 0')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when time_format is invalid on create', testID: '61649040' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email, time_format: 'random' }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('time_format')
        expect(json['errors'][0]['message']).to include('It should be one of these values:')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when an unknown field is passed on create', testID: '61649096' do
        params = {
          first_name: SecureRandom.hex(4),
          primary_email: unique_email,
          test_field: 12_313
        }
        json = create_requester_v2(headers: auth_headers, **params)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('test_field')
        expect(json['errors'][0]['message']).to include('Unexpected/invalid field in request')
        expect(json['errors'][0]['code']).to include('invalid_field')
      end
    end
  end

  # ──────────────────────────────────────────────
  # GET /api/v2/requesters/:id
  # ──────────────────────────────────────────────
  describe 'GET /api/v2/requesters/:id' do
    it 'returns requester details with all fields', testID: '61649068' do
      dept = create_department!(headers: auth_headers, name: "Dept #{SecureRandom.hex(4)}")
      params = {
        first_name: SecureRandom.hex(4),
        last_name: SecureRandom.hex(4),
        job_title: SecureRandom.hex(4),
        primary_email: unique_email,
        secondary_emails: [unique_email('sec')],
        work_phone_number: random_phone,
        mobile_phone_number: random_phone(10),
        department_ids: [dept['id']],
        reporting_manager_id: nil,
        address: SecureRandom.hex(4),
        time_zone: 'Chennai',
        language: 'en',
        location_id: nil,
        background_information: 'tests'
      }
      created = create_requester_v2!(headers: auth_headers, **params)
      view_json = view_requester_v2(id: created['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      details = view_json['requester']
      params.each_key do |key|
        expect(details[key.to_s]).to eq(params[key]), "Mismatch on #{key}" unless key == :email
      end
    end

    it 'returns 404 for invalid requester id', testID: '61649069' do
      view_requester_v2(id: 0, headers: auth_headers)
      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq('text/html')
    end
  end

  # ──────────────────────────────────────────────
  # GET /api/v2/requesters
  # ──────────────────────────────────────────────
  describe 'GET /api/v2/requesters' do
    it 'lists all requesters with expected fields', testID: '61649070' do
      created_one = create_requester_v2!(headers: auth_headers, primary_email: unique_email('list1'))
      created_two = create_requester_v2!(headers: auth_headers, primary_email: unique_email('list2'))
      json = list_requesters_v2(headers: auth_headers, per_page: 100)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      ids = json['requesters'].map { |r| r['id'] }
      expect(ids).to include(created_one['id'], created_two['id'])
      first_requester = json['requesters'].find { |r| r['id'] == created_one['id'] }
      expected_keys = %w[id first_name last_name primary_email active created_at updated_at custom_fields]
      expected_keys.each do |key|
        expect(first_requester).to have_key(key), "Missing expected key: #{key}"
      end
    end

    it 'filters by email', testID: '61649071' do
      email = unique_email('filter')
      params = { first_name: SecureRandom.hex(4), last_name: SecureRandom.hex(4), primary_email: email }
      created = create_requester_v2!(headers: auth_headers, **params)

      json = list_requesters_v2(headers: auth_headers, email: email)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      found = json['requesters'].find { |r| r['id'] == created['id'] }
      expect(found).to be_present
      params.each_key do |key|
        expect(found[key.to_s]).to eq(params[key])
      end
    end

    it 'returns empty when filtering by non-existent email', testID: '61649072' do
      json = list_requesters_v2(headers: auth_headers, email: 'nonexistent_000000@yopmail.com')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['requesters']).to be_empty
    end

    it 'filters by work_phone_number', testID: '61649073' do
      phone = random_phone
      params = { first_name: SecureRandom.hex(4), primary_email: unique_email, work_phone_number: phone }
      created = create_requester_v2!(headers: auth_headers, **params)

      json = list_requesters_v2(headers: auth_headers, work_phone_number: phone)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      found = json['requesters'].find { |r| r['id'] == created['id'] }
      expect(found).to be_present
      params.each_key do |key|
        expect(found[key.to_s]).to eq(params[key])
      end
    end

    it 'returns empty when filtering by non-existent work_phone_number', testID: '61649074' do
      json = list_requesters_v2(headers: auth_headers, work_phone_number: '000')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['requesters']).to be_empty
    end

    it 'filters by mobile_phone_number', testID: '61649075' do
      phone = random_phone(10)
      params = { first_name: SecureRandom.hex(4), primary_email: unique_email, mobile_phone_number: phone }
      created = create_requester_v2!(headers: auth_headers, **params)

      json = list_requesters_v2(headers: auth_headers, mobile_phone_number: phone)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      found = json['requesters'].find { |r| r['id'] == created['id'] }
      expect(found).to be_present
      params.each_key do |key|
        expect(found[key.to_s]).to eq(params[key])
      end
    end

    it 'returns empty when filtering by non-existent mobile_phone_number', testID: '61649076' do
      json = list_requesters_v2(headers: auth_headers, mobile_phone_number: '000')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['requesters']).to be_empty
    end

    it 'respects per_page and page parameters', testID: '61649077' do
      json = list_requesters_v2(headers: auth_headers, per_page: 5, page: 1)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['requesters'].count).to be <= 5
    end
  end

  # ──────────────────────────────────────────────
  # PUT /api/v2/requesters/:id
  # ──────────────────────────────────────────────
  describe 'PUT /api/v2/requesters/:id' do
    context 'successful updates' do
      it 'updates a requester with all valid fields', testID: '61649080' do
        dept = create_department!(headers: auth_headers, name: "Dept #{SecureRandom.hex(4)}")
        existing = create_requester_v2!(headers: auth_headers)
        params = {
          first_name: SecureRandom.hex(4),
          last_name: SecureRandom.hex(4),
          job_title: SecureRandom.hex(4),
          primary_email: unique_email,
          secondary_emails: [unique_email('sec')],
          work_phone_number: random_phone,
          mobile_phone_number: random_phone(10),
          department_ids: [dept['id']],
          can_see_all_tickets_from_associated_departments: true,
          reporting_manager_id: nil,
          address: SecureRandom.hex(4),
          time_zone: 'Chennai',
          language: 'en',
          location_id: nil,
          background_information: 'tests'
        }
        update_requester_v2(id: existing['id'], headers: auth_headers, **params)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        view_json = view_requester_v2(id: existing['id'], headers: auth_headers)
        details = view_json['requester']
        params.each_key do |key|
          expect(details[key.to_s]).to eq(params[key]), "Mismatch on #{key}"
        end
      end

      it 'updates a requester with only mandatory fields', testID: '61649081' do
        existing = create_requester_v2!(headers: auth_headers)
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email }
        update_requester_v2(id: existing['id'], headers: auth_headers, **params)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        view_json = view_requester_v2(id: existing['id'], headers: auth_headers)
        details = view_json['requester']
        expect(details['first_name']).to eq(params[:first_name])
        expect(details['primary_email']).to eq(params[:primary_email])
      end
    end

    context 'validation errors on update' do
      it 'returns error when mandatory field is set to nil', testID: '61649082' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers, primary_email: nil)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('primary_email')
        expect(json['errors'][0]['message']).to include('One of the following is mandatory: primary_email, work_phone_number, mobile_phone_number')
        expect(json['errors'][0]['code']).to include('missing_field')
      end

      it 'returns error when update is called without an id', testID: '61649083' do
        params = { first_name: SecureRandom.hex(4), primary_email: unique_email }
        body = { api_contact: params }
        put Integration::UserManagement::RequesterApiHelper::RESOURCE_PATH, params: body.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(auth_headers)

        expect(response).to have_http_status(:method_not_allowed)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        json = JSON.parse(response.body)
        expect(json['message']).to include('PUT method is not allowed')
      end

      it 'returns error when first_name is empty on update', testID: '61649084' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: '', primary_email: unique_email)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('first_name')
        expect(json['errors'][0]['message']).to include('It should not be blank as this is a mandatory field')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when last_name is null on update', testID: '61649085' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), last_name: nil, primary_email: unique_email)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('last_name')
        expect(json['errors'][0]['message']).to include('The value provided is of type Null.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when job_title is an integer on update', testID: '61649086' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), job_title: 23_424_342, primary_email: unique_email)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('job_title')
        expect(json['errors'][0]['message']).to include('The value provided is of type Integer.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when primary_email format is invalid on update', testID: '61649087' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers, primary_email: 'fdsfsdfsf')

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('primary_email')
        expect(json['errors'][0]['message']).to include("It should be in the 'valid email address' format")
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'accepts secondary_emails as null on update', testID: '61649088' do
        existing = create_requester_v2!(headers: auth_headers)
        update_requester_v2(id: existing['id'], headers: auth_headers,
                            first_name: SecureRandom.hex(4), primary_email: unique_email, secondary_emails: nil)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
      end

      it 'returns error when work_phone_number is an array on update', testID: '61649089' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, work_phone_number: ['test'])

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('work_phone_number')
        expect(json['errors'][0]['message']).to include('The value provided is of type Array.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when mobile_phone_number is an array on update', testID: '61649090' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, mobile_phone_number: ['test'])

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('mobile_phone_number')
        expect(json['errors'][0]['message']).to include('The value provided is of type Array.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when reporting_manager_id is invalid on update', testID: '61649091' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, reporting_manager_id: 0)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('reporting_manager_id')
        expect(json['errors'][0]['message']).to include('There is no user who corresponds to this ID: 0')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when address is an integer on update', testID: '61649092' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, address: 1_231_231_231)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('address')
        expect(json['errors'][0]['message']).to include('The value provided is of type Integer.It should be of type String')
        expect(json['errors'][0]['code']).to include('datatype_mismatch')
      end

      it 'returns error when time_zone is invalid on update', testID: '61649093' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, time_zone: 0)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('time_zone')
        expect(json['errors'][0]['message']).to include('It should be one of these values:')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when language is invalid on update', testID: '61649094' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, language: 12_312_312)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('language')
        expect(json['errors'][0]['message']).to include('It should be one of these values')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when location_id is invalid on update', testID: '61649095' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, location_id: 0)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to include('location_id')
        expect(json['errors'][0]['message']).to include('There is no location which corresponds to this ID: 0')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when time_format is invalid on update', testID: '61649043' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, time_format: 'random')

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('time_format')
        expect(json['errors'][0]['message']).to include('It should be one of these values:')
        expect(json['errors'][0]['code']).to include('invalid_value')
      end

      it 'returns error when an unknown field is passed on update', testID: '61649097' do
        existing = create_requester_v2!(headers: auth_headers)
        json = update_requester_v2(id: existing['id'], headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email, test_field: 0)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to include('Validation failed')
        expect(json['errors'][0]['field']).to include('test_field')
        expect(json['errors'][0]['message']).to include('Unexpected/invalid field in request')
        expect(json['errors'][0]['code']).to include('invalid_field')
      end
    end
  end

  # ──────────────────────────────────────────────
  # DELETE /api/v2/requesters/:id
  # ──────────────────────────────────────────────
  describe 'DELETE /api/v2/requesters/:id' do
    it 'deletes a requester and returns 204', testID: '61649078' do
      existing = create_requester_v2!(headers: auth_headers)
      delete_requester_v2(id: existing['id'], headers: auth_headers)

      expect(response).to have_http_status(:no_content)
    end

    it 'returns 404 when deleting a non-existent requester', testID: '61649079' do
      delete_requester_v2(id: 0, headers: auth_headers)

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq('text/html')
    end
  end

  # ──────────────────────────────────────────────
  # PUT /api/v2/requesters/:id/convert_to_agent
  # ──────────────────────────────────────────────
  describe 'PUT /api/v2/requesters/:id/convert_to_agent' do
    it 'converts a requester to an agent', testID: '61649098' do
      requester = create_requester_v2!(headers: auth_headers)
      json = convert_requester_to_agent_v2(id: requester['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['agent']['email']).to eq(requester['primary_email'])
      expect(json['agent']['first_name']).to eq(requester['first_name'])
      expect(json['agent']['occasional']).to be(true)
    end

    it 'returns 404 when converting a non-existent requester', testID: '61649099' do
      convert_requester_to_agent_v2(id: 999_999, headers: auth_headers)

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq('text/html')
    end

    it 'returns 404 when converting with nil id', testID: '61649101' do
      convert_requester_to_agent_v2(id: 0, headers: auth_headers)

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq('text/html')
    end
  end

  # ──────────────────────────────────────────────
  # Active / Email swap operations
  # ──────────────────────────────────────────────
  describe 'requester status and email operations' do
    it 'sets active to false after deletion', testID: '61649103' do
      requester = create_requester_v2!(headers: auth_headers)
      delete_requester_v2(id: requester['id'], headers: auth_headers)
      expect(response).to have_http_status(:no_content)

      view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
      expect(view_json['requester']['active']).to be(false)
    end

    it 'swaps primary email to secondary and adds new primary', testID: '61649104' do
      requester = create_requester_v2!(headers: auth_headers)
      original_email = requester['primary_email']
      new_primary = unique_email('newpri')

      update_requester_v2(id: requester['id'], headers: auth_headers,
                          primary_email: new_primary, secondary_emails: [original_email])

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
      details = view_json['requester']
      expect(details['primary_email']).to eq(new_primary)
      expect(details['secondary_emails']).to include(original_email)
    end

    it 'promotes secondary email to primary', testID: '61649105' do
      sec1 = unique_email('sec1')
      sec2 = unique_email('sec2')
      requester = create_requester_v2!(headers: auth_headers,
                                       primary_email: unique_email('pri'),
                                       secondary_emails: [sec1, sec2])

      new_sec = unique_email('newsec')
      update_requester_v2(id: requester['id'], headers: auth_headers,
                          primary_email: sec1, secondary_emails: [new_sec, sec2])

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
      details = view_json['requester']
      expect(details['primary_email']).to eq(sec1)
      expect(details['secondary_emails']).to match_array([new_sec, sec2])
    end
  end

  # ──────────────────────────────────────────────
  # External ID operations
  # ──────────────────────────────────────────────
  describe 'external_id operations' do
    it 'validates external_id on create: valid, >255 chars, nil, integer, NULL string, duplicate', testID: '61649106' do
      valid_ext_id = SecureRandom.hex(5)

      aggregate_failures 'create with valid external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: valid_ext_id)
        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to eq(valid_ext_id)
      end

      aggregate_failures 'create with >255 char external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: 'a' * 256)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'][0]['field']).to eq('external_id')
        expect(json['errors'][0]['message']).to eq('Has 256 characters, it can have maximum of 255 characters')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      aggregate_failures 'create with nil external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: nil)
        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to be_nil
      end

      aggregate_failures 'create with integer external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: 123_234)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'][0]['field']).to eq('external_id')
        expect(json['errors'][0]['message']).to eq('The value provided is of type Integer.It should be of type String')
        expect(json['errors'][0]['code']).to eq('datatype_mismatch')
      end

      aggregate_failures 'create with NULL string external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: 'NULL')
        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to eq('NULL')
      end

      aggregate_failures 'create with duplicate external_id' do
        json = create_requester_v2(headers: auth_headers,
                                   first_name: SecureRandom.hex(4), primary_email: unique_email,
                                   external_id: valid_ext_id)
        expect(response).to have_http_status(:conflict)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'][0]['field']).to eq('external_id')
        expect(json['errors'][0]['message']).to include("A user with the external ID #{valid_ext_id} already exists")
      end
    end

    it 'validates external_id on update: >255 chars, nil, integer, duplicate, valid, same user', testID: '61649107' do
      ext_id = SecureRandom.hex(5)
      requester = create_requester_v2!(headers: auth_headers, external_id: ext_id)
      other_requester = create_requester_v2!(headers: auth_headers)

      aggregate_failures '>255 char external_id update' do
        json = update_requester_v2(id: requester['id'], headers: auth_headers, external_id: 'a' * 256)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to eq('external_id')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      aggregate_failures 'nil external_id update' do
        json = update_requester_v2(id: requester['id'], headers: auth_headers, external_id: nil)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to be_nil
      end

      aggregate_failures 'integer external_id update' do
        json = update_requester_v2(id: requester['id'], headers: auth_headers, external_id: 123_234)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to eq('external_id')
        expect(json['errors'][0]['code']).to eq('datatype_mismatch')
      end

      new_ext_id = SecureRandom.hex(5)
      aggregate_failures 'valid external_id update' do
        json = update_requester_v2(id: requester['id'], headers: auth_headers, external_id: new_ext_id)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to eq(new_ext_id)
      end

      aggregate_failures 'same external_id on same user' do
        json = update_requester_v2(id: requester['id'], headers: auth_headers, external_id: new_ext_id)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['requester']['external_id']).to eq(new_ext_id)
      end

      aggregate_failures 'duplicate external_id on different user' do
        json = update_requester_v2(id: other_requester['id'], headers: auth_headers, external_id: new_ext_id)
        expect(response).to have_http_status(:conflict)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors'][0]['field']).to eq('external_id')
      end
    end

    it 'retains external_id after deactivation and reactivation', testID: '61649108' do
      ext_id = SecureRandom.hex(5)
      requester = create_requester_v2!(headers: auth_headers, external_id: ext_id)

      delete_requester_v2(id: requester['id'], headers: auth_headers)
      expect(response).to have_http_status(:no_content)

      dup_json = create_requester_v2(headers: auth_headers,
                                     first_name: SecureRandom.hex(4), primary_email: unique_email,
                                     external_id: ext_id)
      expect(response).to have_http_status(:conflict)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(dup_json['errors'][0]['field']).to eq('external_id')

      react_json = reactivate_requester_v2(id: requester['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(react_json['requester']['external_id']).to eq(ext_id)
    end

    it 'allows creating a requester with same external_id after forgetting original', testID: '61649109' do
      ext_id = SecureRandom.hex(5)
      requester = create_requester_v2!(headers: auth_headers, external_id: ext_id)

      forget_requester_v2(id: requester['id'], headers: auth_headers)
      expect(response).to have_http_status(:no_content)

      new_json = create_requester_v2(headers: auth_headers,
                                     first_name: SecureRandom.hex(4), primary_email: unique_email,
                                     external_id: ext_id)
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(new_json['requester']['external_id']).to eq(ext_id)
    end
  end

  # ──────────────────────────────────────────────
  # Department name / Location name operations
  # ──────────────────────────────────────────────
  describe 'department_names and location_name operations' do
    it 'creates a requester with department_names and location_name', testID: '61649110' do
      dept = create_department!(headers: auth_headers, name: "Dept #{SecureRandom.hex(4)}")
      location_name = "Loc#{SecureRandom.hex(4)}"
      create_location_v2(name: location_name, headers: auth_headers)
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      params = {
        first_name: SecureRandom.hex(4),
        last_name: SecureRandom.hex(4),
        job_title: SecureRandom.hex(4),
        primary_email: unique_email,
        work_phone_number: random_phone,
        mobile_phone_number: random_phone(10),
        department_names: [dept['name']],
        can_see_all_tickets_from_associated_departments: false,
        reporting_manager_id: nil,
        external_id: SecureRandom.hex(4),
        address: SecureRandom.hex(4),
        time_zone: 'Chennai',
        language: 'en',
        location_name: location_name,
        background_information: 'tests'
      }
      json = create_requester_v2(headers: auth_headers, **params)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      view_json = view_requester_v2(id: json['requester']['id'], headers: auth_headers)
      details = view_json['requester']
      params.each_key do |key|
        expect(details[key.to_s]).to eq(params[key]), "Mismatch on #{key}"
      end
    end

    it 'updates requester with new department_names and location_name (auto-creates entries)', testID: '61649111' do
      requester = create_requester_v2!(headers: auth_headers)
      new_dept_name = "NewDept#{SecureRandom.hex(4)}"
      new_loc_name = "NewLoc#{SecureRandom.hex(4)}"

      update_requester_v2(id: requester['id'], headers: auth_headers,
                          department_names: [new_dept_name], location_name: new_loc_name)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      view_json = view_requester_v2(id: requester['id'], headers: auth_headers)
      details = view_json['requester']
      expect(details['department_names']).to eq([new_dept_name])
      expect(details['location_name']).to eq(new_loc_name)
    end

    it 'returns error when both name and id are passed for department and location', testID: '61649112' do
      dept = create_department!(headers: auth_headers, name: "Dept #{SecureRandom.hex(4)}")
      location = create_location_v2!(name: "Loc#{SecureRandom.hex(4)}", headers: auth_headers)
      location_id = location['id']

      params = {
        first_name: SecureRandom.hex(4),
        primary_email: unique_email,
        location_name: SecureRandom.hex(4),
        location_id: location_id,
        department_names: [dept['name']],
        department_ids: [dept['id']]
      }
      json = create_requester_v2(headers: auth_headers, **params)

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      aggregate_failures do
        expect(json['message']).to include('not allowed')
        expect(json['code']).to include('not_allowed')
      end
    end
  end
end

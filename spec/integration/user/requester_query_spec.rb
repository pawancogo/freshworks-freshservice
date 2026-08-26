# frozen_string_literal: true

RSpec.describe 'API V2 Requesters Query', type: :request do
  include Integration::UserManagement::RequesterApiHelper

  let(:user) { @account.account_managers.first }
  let(:headers) { {} }

  before(:each) do
    @account.make_current
    headers['Authorization'] = generate_authorization_header(user)
  end

  describe 'GET /api/v2/requesters with query parameter' do
    context 'query string validation' do
      it 'returns 400 when query exceeds 512 characters', testID: '61649157' do
        long_query = 'a' * 513
        json = filter_requesters_v2(query: long_query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('it can have maximum of 512 characters')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 for unsupported field in query', testID: '61649158' do
        query = "time_format:'das'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('Unexpected/invalid field in request')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 for invalid key/value format in query', testID: '61649159' do
        query = "language=''"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('Given query is invalid')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 for invalid operator combination in query', testID: '61649160' do
        query = "language:'en' OR AND language:'da'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('Given query is invalid')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end
    end

    context 'integer field type validation' do
      it 'returns 400 when department_id is queried with a string value', testID: '61649178' do
        query = "department_id:'12345'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('It should be a/an Positive Integer')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 when location_id is queried with a string value', testID: '61649189' do
        query = "location_id:'12345'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('It should be a/an Integer')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 when reporting_manager_id is queried with a string value', testID: '61649192' do
        query = "reporting_manager_id:'12345'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('It should be a/an Positive Integer')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end
    end

    context 'date format validation' do
      it 'returns 400 for invalid created_at date format', testID: '61649196' do
        query = "created_at:'24/2/23'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('It should be a valid date')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns 400 for invalid updated_at date format', testID: '61649197' do
        query = "updated_at:'24/2/23'"
        json = filter_requesters_v2(query: query, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(json['errors']).to be_present
        expect(json['errors'][0]['message']).to include('It should be a valid date')
        expect(json['errors'][0]['code']).to eq('invalid_value')
      end
    end

    context 'substring query validation' do
      it 'returns 400 for invalid and malformed substring queries', testID: '61649228' do
        aggregate_failures 'non-allowed attributes' do
          invalid_attr_queries = [
            "~[first_name|[last_name]|primary_email|work_phone_number|mobile_phone_number]:'asd'",
            "~[email]:'test'",
            "~[language]:'en'",
            "~[first_name|email]:'test'",
            "~[first_name|last_name|primary_email|name|work_phone_number|mobile_phone_number|primaryemail]:'+91'",
            "~[first_name||last_name|secondary_emails|work_phone_number|mobile_phone_number]:'asd'"
          ]
          invalid_attr_queries.each do |query|
            json = filter_requesters_v2(query: query, headers: headers)

            expect(response).to have_http_status(:bad_request),
              "Expected 400 for query: #{query}, got #{response.status}"
            expect(response.content_type).to eq('application/json; charset=utf-8')
            expect(json['description']).to eq('Validation failed')
            expect(json['errors'][0]['message']).to eq('[:invalid_field]')
            expect(json['errors'][0]['code']).to eq('invalid_value')
          end
        end

        aggregate_failures 'malformed syntax' do
          malformed_queries = [
            "~first_name|last_name|primary_email|work_phone_number|mobile_phone_number]:'asd'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number:'asd'",
            "~first_name|last_name|primary_email|work_phone_number|mobile_phone_number:'asd'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number]:':'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number]'asd'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number]:asd'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number]:'asd",
            "~[first_name|last_name|primary_email|:work_phone_number|mobile_phone_number]:'asd'",
            "~[first_name|last_name|primary_email|work_phone_number|mobile_phone_number]:'!@\#$%:^&*()'",
          ]
          malformed_queries.each do |query|
            json = filter_requesters_v2(query: query, headers: headers)

            expect(response).to have_http_status(:bad_request),
              "Expected 400 for query: #{query}, got #{response.status}"
            expect(response.content_type).to eq('application/json; charset=utf-8')
            expect(json['description']).to eq('Validation failed')
            expect(json['errors'][0]['message']).to eq('Invalid query format.')
            expect(json['errors'][0]['code']).to eq('invalid_value')
          end
        end
      end
    end
  end
end

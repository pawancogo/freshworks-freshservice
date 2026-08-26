# frozen_string_literal: true

RSpec.describe 'API Central Resync - application_category', type: :request do
  include Integration::Cmdb::CentralSyncSpecHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  before do
    @account.make_current
    host! central_sync_host
  end

  around do |example|
    Sidekiq::Testing.fake! { example.run }
  end

  after do
    Sidekiq::Worker.clear_all
  end

  describe 'POST /api/_/central/sync/application_category' do
    context 'with created_at date range' do
      it 'accepts request and returns job_id', testID: '61644854' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :created_at,
          start_time: 1.hour.ago.utc,
          end_time: Time.current.utc
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:accepted)
          expect(json['job_id']).to be_present
          expect(json['job_id']).to match(/\A[a-zA-Z0-9]+\z/)
        end
      end
    end

    context 'with updated_at date range' do
      it 'accepts request and returns job_id', testID: '61644855' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :updated_at,
          start_time: 1.hour.ago.utc,
          end_time: Time.current.utc
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:accepted)
          expect(json['job_id']).to be_present
          expect(json['job_id']).to match(/\A[a-zA-Z0-9]+\z/)
        end
      end
    end

    context 'with invalid account_id' do
      it 'returns 404', testID: '61644856' do
        payload = { account_id: 999_999_999, meta: 'analytics', id: [1, 2] }
        post_application_category_sync(payload, headers: headers)

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with created_at date range exceeding 24 hours' do
      it 'returns 400 with date range error', testID: '61644857' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :created_at,
          start_time: Time.current.utc - 3.days,
          end_time: Time.current.utc - 1.day
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'message')).to eq('date range should not exceed 24 hours')
        end
      end
    end

    context 'with updated_at date range exceeding 24 hours' do
      it 'returns 400 with date range error', testID: '61644858' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :updated_at,
          start_time: Time.current.utc - 3.days,
          end_time: Time.current.utc - 1.day
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'message')).to eq('date range should not exceed 24 hours')
        end
      end
    end

    context 'with created_at as future date range' do
      it 'returns 400 with end in past error', testID: '61644859' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :created_at,
          start_time: Time.current.utc + 2.days,
          end_time: Time.current.utc + 3.days
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'message')).to eq('end should be in the past')
        end
      end
    end

    context 'with updated_at as future date range' do
      it 'returns 400 with end in past error', testID: '61644860' do
        payload = build_sync_payload(
          account_id: @account.id,
          date_field: :updated_at,
          start_time: Time.current.utc + 2.days,
          end_time: Time.current.utc + 3.days
        )
        json = post_application_category_sync(payload, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'message')).to eq('end should be in the past')
        end
      end
    end
  end
end

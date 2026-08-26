# frozen_string_literal: true

RSpec.describe 'API Audit Log Export', type: :request do
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  before do
    @account.make_current
    # Controller calls FreshpipeServices::BaseService.new.from_consumer_raw — stub instance from .new
    freshpipe = instance_double(FreshpipeServices::BaseService)
    allow(freshpipe).to receive(:from_consumer_raw).and_return({ job_id: 'test-export-job' })
    allow(FreshpipeServices::BaseService).to receive(:new).and_return(freshpipe)
  end

  def restore_test_context
    @account.make_current
  end

  def valid_export_payload(since: 2.days.ago, before_time: 1.day.ago, filters: nil)
    payload = {
      since: since.utc.iso8601,
      before: before_time.utc.iso8601
    }
    payload[:filters] = filters if filters
    payload
  end

  def expect_validation_error(json, field:, message:, code: 'invalid_value')
    error = json['errors'].detect { |e| e['field'] == field }
    expect(error).to be_present, "Expected error on field '#{field}' but got: #{json['errors']}"
    expect(error['message']).to eq(message)
    expect(error['code']).to eq(code)
  end

  describe 'POST /api/v2/audit_log/export' do
    # ════════════════════════════════════════════════════════════════
    #  VALIDATION ERRORS
    # ════════════════════════════════════════════════════════════════

    context 'with invalid date parameters' do
      it 'returns error when since is greater than before', testID: '61654538' do
        payload = {
          since: 1.day.ago.utc.iso8601,
          before: 2.days.ago.utc.iso8601
        }

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(json, field: 'since', message: 'Before should be greater than since')
      end

      it 'returns error when since is older than 6 months', testID: '61654539' do
        payload = {
          since: 220.days.ago.utc.iso8601,
          before: 200.days.ago.utc.iso8601
        }

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(
          json,
          field: 'since',
          message: 'Export data is available only for audit logs from the last 6 months. Please reset filters and try again'
        )
      end

      it 'returns error when date interval exceeds 90 days', testID: '61654540' do
        payload = {
          since: 179.days.ago.utc.iso8601,
          before: 1.day.ago.utc.iso8601
        }

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(
          json,
          field: 'before',
          message: 'Audit Logs of only the last 90 days is available via API. Please modify your request and try again'
        )
      end

      it 'returns error when before date is in the future', testID: '61654541' do
        payload = {
          since: 1.day.ago.utc.iso8601,
          before: 1.day.from_now.utc.iso8601
        }

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(
          json,
          field: 'before',
          message: 'Audit Logs of only the last 90 days is available via API. Please modify your request and try again'
        )
      end

      it 'returns error when before or since is missing', testID: '61654542' do
        aggregate_failures do
          post '/api/v2/audit_log/export',
               params: { since: 1.day.ago.utc.iso8601 }.to_json,
               headers: headers
          expect(response).to have_http_status(:bad_request)
          expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
          json_without_before = JSON.parse(response.body)
          expect_validation_error(
            json_without_before,
            field: 'before',
            message: 'This field cannot be empty',
            code: 'missing_field'
          )

          post '/api/v2/audit_log/export',
               params: { before: 1.day.ago.utc.iso8601 }.to_json,
               headers: headers
          expect(response).to have_http_status(:bad_request)
          expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
          json_without_since = JSON.parse(response.body)
          expect_validation_error(
            json_without_since,
            field: 'since',
            message: 'This field cannot be empty',
            code: 'missing_field'
          )
        end
      end

      it 'returns errors when all mandatory params are missing', testID: '61694627' do
        post '/api/v2/audit_log/export', params: {}.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)

        aggregate_failures do
          expect(json['description']).to eq('Validation failed')
          since_err = json['errors'].find { |e| e['field'] == 'since' }
          before_err = json['errors'].find { |e| e['field'] == 'before' }
          expect(since_err).to be_present
          expect(since_err['message']).to eq('This field cannot be empty')
          expect(since_err['code']).to eq('missing_field')
          expect(before_err).to be_present
          expect(before_err['message']).to eq('This field cannot be empty')
          expect(before_err['code']).to eq('missing_field')
        end
      end
    end

    context 'with invalid filter parameters' do
      it 'returns error for unsupported filter type', testID: '61654543' do
        payload = valid_export_payload(
          since: 5.days.ago,
          before_time: 2.days.ago,
          filters: { type: [SecureRandom.hex(5)] }
        )

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(
          json,
          field: 'filter_type',
          message: 'Unexpected/invalid filter type in request'
        )
      end

      it 'returns error for invalid workflow ID', testID: '61654544' do
        payload = valid_export_payload(
          filters: { type: ['workflow'], workflow_id: rand(900_000..999_999) }
        )

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect_validation_error(
          json,
          field: 'workflow',
          message: 'Workflow ID is invalid'
        )
      end
    end

    # ════════════════════════════════════════════════════════════════
    #  AUTHORIZATION
    # ════════════════════════════════════════════════════════════════

    context 'with unauthorized agent' do
      let(:it_agent_role) { @account.roles.find_by(name: 'IT Agent') }
      let(:restricted_agent_data) do
        agent = create_agent!(
          headers: cookie_headers,
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )
        restore_test_context
        agent
      end
      let(:restricted_user) { User.find(restricted_agent_data['id']) }
      let(:restricted_headers) do
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(restricted_user)
        }
      end

      it 'returns 403 for agent without manage_audit_logs privilege', testID: '61654545' do
        payload = valid_export_payload(since: 5.days.ago, before_time: 2.days.ago)

        post '/api/v2/audit_log/export', params: payload.to_json, headers: restricted_headers

        expect(response).to have_http_status(:forbidden)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    # ════════════════════════════════════════════════════════════════
    #  SUCCESSFUL EXPORT
    #  Email/CSV content assertions from the source are skipped —
    #  they require Gmail + async job infrastructure not available
    #  in request specs. Only the API response is validated.
    # ════════════════════════════════════════════════════════════════

    let(:expected_success_message) do
      I18n.t('admin.audit_logs.export.success', email: admin_user.email)
    end

    context 'with valid date range' do
      it 'exports audit logs and returns success message', testID: '61654546' do
        payload = valid_export_payload

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end
    end

    context 'with actor filter' do
      it 'exports audit logs filtered by performed-by agent', testID: '61654547' do
        payload = valid_export_payload(
          filters: { actor: admin_user.id }
        )

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end
    end

    context 'with type filters' do
      it 'exports audit logs filtered by agent type', testID: '61654548' do
        payload = valid_export_payload(filters: { type: ['agent'] })

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end

      it 'exports audit logs filtered by group type', testID: '61654549' do
        payload = valid_export_payload(filters: { type: ['group'] })

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end

      it 'exports audit logs filtered by change field type', testID: '61654550' do
        payload = valid_export_payload(filters: { type: %w[change_field change_lifecycle] })

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end

      it 'exports audit logs filtered by workflow type', testID: '61654551' do
        payload = valid_export_payload(filters: { type: ['workflow'] })

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end

      it 'exports audit logs filtered by group and agent types', testID: '61654552' do
        payload = valid_export_payload(filters: { type: %w[group agent] })

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end
    end

    context 'with group sub-filter' do
      let(:test_group) do
        ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
        create(:group,
               account: @account,
               workspace_id: ws.display_id,
               name: "auditlog_test_#{SecureRandom.hex(4)}")
      end

      it 'exports audit logs filtered by specific group', testID: '61654553' do
        payload = valid_export_payload(
          filters: { type: ['group'], group_id: test_group.id }
        )

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end
    end

    context 'with requester filter' do
      let(:test_requester) do
        create(:user,
               account: @account,
               name: "req_#{SecureRandom.hex(4)}",
               email: "req_#{SecureRandom.hex(6)}@test.com",
               active: true,
               helpdesk_agent: false)
      end

      it 'exports audit logs filtered by requester', testID: '61668060' do
        payload = valid_export_payload(
          filters: { type: ['requester'], requester_id: test_requester.id }
        )

        post '/api/v2/audit_log/export', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = JSON.parse(response.body)
        expect(json['message']).to eq(expected_success_message)
      end
    end
  end
end

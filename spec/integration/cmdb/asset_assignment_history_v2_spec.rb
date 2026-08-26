# frozen_string_literal: true

RSpec.describe 'ESM Asset and User Assignment History API V2', type: :request do
  include Integration::Assets::AssetAssignmentHistoryPublicApiHelper
  include Integration::Assets::UserAssignmentHistoryPublicApiHelper

  before_all do
    @account = make_account_current
    Features::Feature.where(account_id: @account.id)
                     .where(type: 'MultiplePortalsItsmFeature')
                     .delete_all
    user_source_id = Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID
    field_type = Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source]
    # Unique index is (account_id, field_type, value) — guard on value, not choice_id
    unless Cmdb::ConfigItemSource.unscoped.where(
      account_id: @account.id,
      field_type: field_type,
      value: 'User'
    ).exists?
      Cmdb::ConfigItemSource.create!(
        account_id: @account.id,
        value: 'User',
        choice_id: user_source_id
      )
    end
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:read_headers) { headers.except('CONTENT_TYPE') }

  before do
    @account.make_current
    @account.reset_feature_from_cache_variable
    @account.features.reload
  end

  let(:hardware_ci_type) { @account.ci_types.find_by(label: 'Hardware') }
  let(:services_ci_type) { @account.ci_types.find_by(label: 'Services') }
  let(:cloud_ci_type) { @account.ci_types.find_by(label: 'Cloud') }

  let!(:requester) do
    @account.make_current
    User.create!(
      account_id: @account.id,
      name: "Req #{SecureRandom.hex(4)}",
      email: "req-#{SecureRandom.hex(4)}@example.com",
      user_role: 3,
      active: true,
      language: 'en',
      time_zone: 'Eastern Time (US & Canada)'
    )
  end
  let(:requester_id) { requester.id }
  let(:requester_name) { requester.name }

  let!(:hardware_asset) do
    next unless hardware_ci_type
    @account.make_current
    ci = Cmdb::ConfigItem.new(
      account_id: @account.id,
      name: "Hardware Asset Assignment History #{SecureRandom.hex(4)}",
      ci_type_id: hardware_ci_type.id,
      description: 'Assignment history test',
      impact: 3,
      usage_type: 1,
      user_id: requester_id
    )
    ci.skip_mandatory_check = true
    ci.save!
    ci
  end
  let(:hardware_asset_display_id) { hardware_asset&.display_id }

  let!(:seed_hardware_assignment_histories) do
    next unless hardware_asset && requester && admin_user
    @account.make_current
    account_id = @account.id
    user_source_id = Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID
    base_time = 2.days.ago
    28.times do |i|
      Cmdb::AssetAssignmentHistory.create!(
        account_id: account_id,
        asset_id: hardware_asset.id,
        user_id: requester_id,
        assigned_by: admin_user.id,
        assigned_by_source_id: user_source_id,
        assigned_on: base_time + i.hours
      )
    end
    20.times do |i|
      Cmdb::AssetAssignmentHistory.create!(
        account_id: account_id,
        asset_id: hardware_asset.id,
        user_id: admin_user.id,
        assigned_by: admin_user.id,
        assigned_by_source_id: user_source_id,
        assigned_on: base_time + 30.hours + i.hours
      )
    end
  end

  let!(:service_asset) do
    next unless services_ci_type
    @account.make_current
    ci = Cmdb::ConfigItem.new(
      account_id: @account.id,
      name: "Service Asset Assignment History #{SecureRandom.hex(4)}",
      ci_type_id: services_ci_type.id,
      description: 'Service assignment history test',
      impact: 2,
      user_id: requester_id
    )
    ci.skip_mandatory_check = true
    ci.save!
    ci
  end
  let(:service_asset_display_id) { service_asset&.display_id }

  let!(:cloud_asset) do
    next unless cloud_ci_type
    @account.make_current
    ci = Cmdb::ConfigItem.new(
      account_id: @account.id,
      name: "Cloud Asset Assignment History #{SecureRandom.hex(4)}",
      ci_type_id: cloud_ci_type.id,
      description: 'Cloud no user assignment test',
      impact: 3
    )
    ci.skip_mandatory_check = true
    ci.save!
    ci
  end
  let(:cloud_asset_display_id) { cloud_asset&.display_id }

  def expect_ok_assignment_history_list_json(json, expected_size:, item_field_keys:)
    expect(response).to have_http_status(:ok)
    expect(json['assignment_history']).to be_an(Array)
    expect(json['assignment_history'].size).to eq(expected_size)
    expect(json['assignment_history'].first.keys.sort).to eq(item_field_keys.sort)
    json
  end

  def expect_ok_asset_assignment_history_list(asset_id:, headers:, expected_size:, page: nil, per_page: nil)
    json = list_asset_assignment_history_v2(
      asset_id: asset_id,
      page: page,
      per_page: per_page,
      headers: headers
    )
    expect_ok_assignment_history_list_json(
      json,
      expected_size: expected_size,
      item_field_keys: Integration::Assets::AssetAssignmentHistoryPublicApiHelper::V2_ASSIGNMENT_HISTORY_ITEM_FIELD_KEYS
    )
  end

  def expect_ok_user_assignment_history_list(user_id:, headers:, expected_size:, page: nil, per_page: nil)
    json = list_user_assignment_history_v2(
      user_id: user_id,
      page: page,
      per_page: per_page,
      headers: headers
    )
    expect_ok_assignment_history_list_json(
      json,
      expected_size: expected_size,
      item_field_keys: Integration::Assets::UserAssignmentHistoryPublicApiHelper::V2_ASSIGNMENT_HISTORY_ITEM_FIELD_KEYS
    )
  end

  def expect_ok_single_asset_assignment_history(asset_id:, headers:)
    json = list_asset_assignment_history_v2(asset_id: asset_id, headers: headers)
    expect(response).to have_http_status(:ok)
    expect(json['assignment_history']).to be_an(Array)
    expect(json['assignment_history'].size).to eq(1)
    json
  end

  def expect_assignment_history_row_active_user_sources(record)
    expect(record['unassigned_on']).to be_nil
    expect(record['assigned_by_source']).to eq('User')
    expect(record['unassigned_by_source']).to be_nil
  end

  def expect_used_by_record_user_and_sources(record, requester_id:, requester_name:)
    expect(record['user_id']).to eq(requester_id)
    expect(record['user_name']).to eq(requester_name)
    expect_assignment_history_row_active_user_sources(record)
  end

  def expect_asset_assignment_history_used_by_record(asset_id:, headers:, requester_id:, requester_name:)
    json = expect_ok_single_asset_assignment_history(asset_id: asset_id, headers: headers)
    expect_used_by_record_user_and_sources(
      json['assignment_history'].first,
      requester_id: requester_id,
      requester_name: requester_name
    )
    json
  end

  def expect_ok_empty_asset_assignment_history(asset_id:, headers:)
    json = list_asset_assignment_history_v2(asset_id: asset_id, headers: headers)
    expect(response).to have_http_status(:ok)
    expect(json['assignment_history']).to eq([])
    json
  end

  def expect_ok_nonempty_user_assignment_history(user_id:, headers:)
    json = list_user_assignment_history_v2(user_id: user_id, headers: headers)
    expect(response).to have_http_status(:ok)
    expect(json['assignment_history']).to be_an(Array)
    expect(json['assignment_history'].size).to be >= 1
    json
  end

  def assignment_history_row_for_asset_display_id(json, service_asset_display_id)
    json['assignment_history'].find { |h| h['asset_id'].to_s == service_asset_display_id.to_s }
  end

  def expect_service_asset_row_used_by_fields(record, service_asset_name:)
    expect(record['asset_name']).to eq(service_asset_name)
    expect_assignment_history_row_active_user_sources(record)
  end

  def expect_user_assignment_history_service_asset_row(
    user_id:, headers:, service_asset_display_id:, service_asset_name:
  )
    json = expect_ok_nonempty_user_assignment_history(user_id: user_id, headers: headers)
    record = assignment_history_row_for_asset_display_id(json, service_asset_display_id)
    expect(record).to be_present
    expect_service_asset_row_used_by_fields(record, service_asset_name: service_asset_name)
    json
  end

  def expect_v2_assignment_history_validation_error(json, field:, message:)
    expect(response).to have_http_status(:bad_request)
    expect(json['errors']).to be_an(Array)
    expect(json['errors'].first['field']).to eq(field)
    expect(json['errors'].first['message']).to eq(message)
    json
  end

  def expect_asset_assignment_history_bad_request(asset_id:, headers:, field:, message:)
    json = list_asset_assignment_history_v2(asset_id: asset_id, headers: headers)
    expect_v2_assignment_history_validation_error(json, field: field, message: message)
  end

  def expect_user_assignment_history_bad_request(user_id:, headers:, field:, message:)
    json = list_user_assignment_history_v2(user_id: user_id, headers: headers)
    expect_v2_assignment_history_validation_error(json, field: field, message: message)
  end

  describe 'GET /api/v2/assets/:id/assignment-history (default pagination)' do
    it 'returns 30 results per page with all asset fields by default', testID: '61682592' do
      expect_ok_asset_assignment_history_list(
        asset_id: hardware_asset_display_id,
        headers: read_headers,
        expected_size: 30
      )
    end
  end

  describe 'GET /api/v2/users/:id/assignment-history (default pagination)' do
    it 'returns 30 results per page with all user fields by default', testID: '61682593' do
      expect_ok_user_assignment_history_list(
        user_id: requester_id,
        headers: read_headers,
        expected_size: 30
      )
    end
  end

  describe 'GET /api/v2/assets/:id/assignment-history (page and per_page params)' do
    it 'returns results based on page and per_page params for assets', testID: '61682594' do
      expect_ok_asset_assignment_history_list(
        asset_id: hardware_asset_display_id,
        headers: read_headers,
        expected_size: 10,
        page: 2,
        per_page: 10
      )
    end
  end

  describe 'GET /api/v2/users/:id/assignment-history (page and per_page params)' do
    it 'returns results based on page and per_page params for users', testID: '61682595' do
      expect_ok_user_assignment_history_list(
        user_id: admin_user.id,
        headers: read_headers,
        expected_size: 10,
        page: 2,
        per_page: 10
      )
    end
  end

  describe 'GET /api/v2/assets/:id/assignment-history (used_by present)' do
    it 'returns assignment history for assets when used by value is present', testID: '61682596' do
      expect_asset_assignment_history_used_by_record(
        asset_id: service_asset_display_id,
        headers: read_headers,
        requester_id: requester_id,
        requester_name: requester_name
      )
    end
  end

  describe 'GET /api/v2/assets/:id/assignment-history (used_by not present)' do
    it 'returns empty assignment history when used by value is not present', testID: '61682597' do
      expect_ok_empty_asset_assignment_history(
        asset_id: cloud_asset_display_id,
        headers: read_headers
      )
    end
  end

  describe 'GET /api/v2/users/:id/assignment-history (used_by present in assets)' do
    it 'returns assignment history for users when used by value is present in assets', testID: '61682598' do
      expect_user_assignment_history_service_asset_row(
        user_id: requester_id,
        headers: read_headers,
        service_asset_display_id: service_asset_display_id,
        service_asset_name: service_asset.name
      )
    end
  end

  describe 'GET /api/v2/assets/:id/assignment-history (invalid id)' do
    it 'returns validation error for invalid asset id', testID: '61682599' do
      invalid_asset_display_id = (Cmdb::ConfigItem.maximum(:display_id) || 0) + 1
      expect_asset_assignment_history_bad_request(
        asset_id: invalid_asset_display_id,
        headers: read_headers,
        field: 'asset_id',
        message: "Asset with ID #{invalid_asset_display_id} not found"
      )
    end
  end

  describe 'GET /api/v2/users/:id/assignment-history (invalid id)' do
    it 'returns validation error for invalid user id', testID: '61682600' do
      invalid_user_id = (User.maximum(:id) || 0) + 1
      expect_user_assignment_history_bad_request(
        user_id: invalid_user_id,
        headers: read_headers,
        field: 'user_id',
        message: "User with ID #{invalid_user_id} does not exist"
      )
    end
  end
end

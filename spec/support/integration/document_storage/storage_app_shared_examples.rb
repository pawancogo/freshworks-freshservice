# frozen_string_literal: true

# Shared examples for Document Storage Apps API integration tests.
#
# Use these to validate the same behavior for every storage provider (SharePoint,
# Box, etc.). Include StorageAppsApiHelper and set auth headers; then:
#
#   include_examples 'document storage app index' do
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#   end
#
#   include_examples 'document storage app stats and destroy', storage_provider: provider_name do
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#   end
#
RSpec.shared_examples 'document storage app index' do
  it 'returns 200 and list of storage apps', testID: '-' do
    list_storage_apps(headers: auth_headers)
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to include('application/json')
    body = parse_response_body
    expect(body).to have_key('storage_apps')
    expect(body['storage_apps']).to be_a(Array)
  end

  it 'returns 403 without authentication', testID: '-' do
    list_storage_apps(headers: {})
    expect(response).to have_http_status(:forbidden)
  end
end

RSpec.shared_examples 'document storage app stats and destroy' do |storage_provider:|
  let(:provider_name) { storage_provider }

  it 'returns 200 and stats for valid storage_provider', testID: '-' do
    storage_app_stats(storage_provider: provider_name, headers: auth_headers)
    expect(response).to have_http_status(:ok)
    body = parse_response_body
    expect(body).to have_key('stats')
    expect(body['stats']).to have_key('template_count')
    expect(body['stats']['template_count']).to be_a(Integer)
  end

  it 'returns 400 for invalid storage_provider', testID: '-' do
    storage_app_stats(storage_provider: Integration::DocumentStorage::StorageProviderRegistry.invalid_provider_example, headers: auth_headers)
    expect(response).to have_http_status(:bad_request)
    body = parse_response_body
    expect(body).to have_key('error')
    expect(body['error']).to be_present
  end

  it 'accepts DELETE for valid storage_provider (202 Accepted)', testID: '-' do
    status = disconnect_storage_app(storage_provider: provider_name, headers: auth_headers)
    expect(status).to eq(202)
  end

  it 'returns 400 on DELETE for invalid storage_provider', testID: '-' do
    invalid = Integration::DocumentStorage::StorageProviderRegistry.invalid_provider_example
    path = "/api/v2/storage_apps?storage_provider=#{ERB::Util.url_encode(invalid)}"
    delete path, headers: auth_headers
    expect(response).to have_http_status(:bad_request)
    body = parse_response_body
    expect(body).to have_key('error')
  end
end

# CSV: "Verify dropdown shows only installed and enabled apps" (SharePoint TC-61788219; GDrive FS-355614)
# Index returns get_storage_apps as-is; integration stubs mirror installed rows with installed_app_id set.
# UI treats installed_app_id as the install marker (see StorageUtils#marketplace_installed_storage_apps).
RSpec.shared_examples 'storage apps list includes only installed when stubbed' do
  it 'returns storage_apps where each stubbed entry includes installed_app_id', testID: %w[TC-61788219 TC-61821464] do
    list_storage_apps(headers: auth_headers)
    expect(response).to have_http_status(:ok)
    body = parse_response_body
    expect(body['storage_apps']).to be_a(Array)
    body['storage_apps'].each do |app|
      expect(app).to include('id', 'name', 'installed_app_id')
      expect(app['installed_app_id']).to be_present
    end
  end

  it 'lists catalog-only rows without installed_app_id when the marketplace payload includes them', testID: %w[TC-61788219 TC-61821464] do
    installed_app = { id: 77_001, name: 'Integration Installed', storage_provider_name: 'itest_installed', installed_app_id: 88_001, app_enabled: true }
    catalog_only = { id: 77_002, name: 'Integration Catalog Only', storage_provider_name: 'itest_catalog', installed_app_id: nil, app_enabled: false }
    allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:get_storage_apps).and_return([installed_app, catalog_only])
    list_storage_apps(headers: auth_headers)
    expect(response).to have_http_status(:ok)
    parsed = parse_response_body
    expect(parsed['storage_apps'].map { |a| a['id'] }).to contain_exactly(77_001, 77_002)
    without_install = parsed['storage_apps'].find { |a| a['id'] == 77_002 }
    expect(without_install).to be_present
    expect(without_install['installed_app_id']).to be_blank
    with_install = parsed['storage_apps'].find { |a| a['id'] == 77_001 }
    expect(with_install['installed_app_id']).to be_present
  end
end

# Document template storage path validation.
# Backend coverage: GDrive CSV TC-61821491–96, TC-61821527; SharePoint CSV TC-61788222, 23, 32–35, 43–53.
# PATCH /api/_/ws/:workspace_id/admin/document_templates/:id (private admin API). Requires: workspace_id, template_id, storage_app_id, auth_headers.
RSpec.shared_examples 'document template storage path validation' do
  # Private API uses 400 + bad_request_error JSON for validation failures (see ApiApplicationController#render_errors).
  it 'returns 400 when storage path is empty (storage_app_id set)', testID: %w[TC-61788234 TC-61821494] do
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: '', headers: auth_headers)
    expect(result.status).to eq(:bad_request)
    expect(result.body).to have_key('errors')
    expect(result.body['errors'].to_s).to match(/storage path|blank/i)
  end

  it 'returns 400 when storage path has invalid characters', testID: %w[TC-61788233 TC-61788244 TC-61821495 TC-61821527] do
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: 'Folder/Invalid*Name?', headers: auth_headers)
    expect(result.status).to eq(:bad_request)
    expect(result.body).to have_key('errors')
    expect(result.body['errors'].to_s).to match(/invalid|character|restricted/i)
  end

  it 'returns 400 when storage path has unsupported placeholder', testID: %w[TC-61788235 TC-61788249 TC-61788251 TC-61821496] do
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: 'Docs/{{invalid.placeholder}}', headers: auth_headers)
    expect(result.status).to eq(:bad_request)
    expect(result.body).to have_key('errors')
    expect(result.body['errors'].to_s).to match(/placeholder|unsupported/i)
  end

  it 'returns 200 when storage path is valid static path', testID: %w[TC-61788222 TC-61788245 TC-61788246 TC-61788247 TC-61788248 TC-61821492] do
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: 'Employee Records/ValidFolder', headers: auth_headers)
    expect(result.status).to eq(:ok)
    expect(result.body['document_template']['storage_config']['storage_path']).to eq('Employee Records/ValidFolder')
  end

  it 'returns 200 when storage path has supported placeholder', testID: %w[TC-61788223 TC-61788224 TC-61788226 TC-61788232 TC-61788243 TC-61788250 TC-61821491 TC-61821492] do
    path = 'Employee Records/{{ticket.requester.name}}'
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: path, headers: auth_headers)
    expect(result.status).to eq(:ok)
    expect(result.body['document_template']['storage_config']['storage_path']).to eq(path)
  end

  it 'trims leading and trailing spaces from storage path', testID: %w[TC-61788252 TC-61788253 TC-61821493] do
    result = update_document_template_storage(workspace_id: workspace_id, template_id: template_id, storage_app_id: storage_app_id, storage_path: '  TrimmedFolder  ', headers: auth_headers)
    expect(result.status).to eq(:ok)
    expect(result.body['document_template']['storage_config']['storage_path']).to eq('TrimmedFolder')
  end
end

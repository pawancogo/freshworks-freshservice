# frozen_string_literal: true

require 'integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Integration tests for custom fields on release tasks.
#
# Routes under test:
#   PUT  /api/_/release_task_fields               → update  (create custom fields)
#   GET  /api/v2/release_task_fields              → index   (list task fields)
#   POST /api/v2/releases/:id/tasks               → create  (task with custom fields)
#   PUT  /api/v2/releases/:release_id/tasks/:id   → update  (task with custom fields)
#   GET  /api/v2/releases/:release_id/tasks/:id   → show    (task with custom fields)
#   GET  /api/v2/releases/:release_id/tasks        → index   (tasks with custom fields)
RSpec.describe 'Release Task Custom Fields', type: :request do
  include Itil::ItTaskFieldHelper
  include Integration::Core::ReleasesApiHelper
  include Integration::Core::TaskCustomFieldsApiHelper

  before_all do
    @account = make_account_current
  end

  before { @account.make_current }

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:headers_for_get) { headers.except('CONTENT_TYPE', 'Content-Type') }
  let(:cf_suffix) { SecureRandom.hex(4) }
  let(:cf_defs) { build_custom_field_definitions(cf_suffix) }

  before do
    setup_task_custom_fields!(:release, cf_defs, headers: headers)
    expect(response).to have_http_status(:ok)
  end

  let(:dropdown_choice_id) { fetch_dropdown_choice_id(:release, cf_defs[4][:label], headers: headers_for_get) }

  # ═══════════════════════════════════════════════════════════════════════════
  # Helpers
  # ═══════════════════════════════════════════════════════════════════════════

  def create_parent!
    entity = create_release!(headers: headers,
                             planned_start_date: Time.current.iso8601,
                             planned_end_date: 1.day.from_now.iso8601)
    @account.make_current
    entity
  end

  def create_task(parent_id, body)
    json = create_release_task(release_id: parent_id, body: body, headers: headers)
    @account.make_current
    json
  end

  def update_task(parent_id, task_id, body)
    json = update_release_task(release_id: parent_id, task_id: task_id,
                               body: body, headers: headers)
    @account.make_current
    json
  end

  def view_task(parent_id, task_id)
    json = get_release_task(release_id: parent_id, task_id: task_id, headers: headers_for_get)
    @account.make_current
    json
  end

  def list_tasks(parent_id)
    json = list_release_tasks(release_id: parent_id, headers: headers_for_get)
    @account.make_current
    json
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # CRUD with custom fields
  # ═══════════════════════════════════════════════════════════════════════════

  describe 'POST /api/v2/releases/:id/tasks' do
    it 'creates a release task with all custom field types',
       testID: '61660750' do
      parent = create_parent!
      cf_values = all_custom_field_values(cf_defs, dropdown_choice_id)
      body = task_body(status: 3).merge('custom_fields' => cf_values)

      json = create_task(parent['id'], body)

      aggregate_failures do
        expect(response).to have_http_status(:created)
        verify_custom_fields_match(json.dig('task', 'custom_fields'), cf_values)
      end
    end
  end

  describe 'PUT /api/v2/releases/:release_id/tasks/:id' do
    it 'updates a release task with all custom field types',
       testID: '61660751' do
      parent = create_parent!
      created = create_task(parent['id'], task_body)
      expect(response).to have_http_status(:created)
      task_id = created.dig('task', 'id')

      cf_values = all_custom_field_values(cf_defs, dropdown_choice_id)
      json = update_task(parent['id'], task_id, { 'custom_fields' => cf_values })

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        verify_custom_fields_match(json.dig('task', 'custom_fields'), cf_values)
      end
    end
  end

  describe 'GET /api/v2/releases/:release_id/tasks/:id' do
    it 'returns custom fields on release task view',
       testID: '61660752' do
      parent = create_parent!
      cf_values = all_custom_field_values(cf_defs, dropdown_choice_id)
      created = create_task(parent['id'],
                            task_body(status: 3).merge('custom_fields' => cf_values))
      expect(response).to have_http_status(:created)

      json = view_task(parent['id'], created.dig('task', 'id'))

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        verify_custom_fields_match(
          json.dig('task', 'custom_fields'),
          created.dig('task', 'custom_fields')
        )
      end
    end
  end

  describe 'GET /api/v2/releases/:release_id/tasks' do
    it 'includes custom fields when listing release tasks',
       testID: '61660753' do
      parent = create_parent!

      cf_all = all_custom_field_values(cf_defs, dropdown_choice_id)
      task1 = create_task(parent['id'],
                          task_body(status: 3).merge('custom_fields' => cf_all))
      expect(response).to have_http_status(:created)

      cf_partial = partial_custom_field_values(cf_defs)
      task2 = create_task(parent['id'],
                          task_body(status: 3).merge('custom_fields' => cf_partial))
      expect(response).to have_http_status(:created)

      json = list_tasks(parent['id'])
      expect(response).to have_http_status(:ok)

      tasks = json['tasks']
      first = tasks.detect { |t| t['id'] == task1.dig('task', 'id') }
      second = tasks.detect { |t| t['id'] == task2.dig('task', 'id') }

      aggregate_failures 'first task — all custom fields' do
        verify_custom_fields_match(first['custom_fields'], cf_all)
      end

      aggregate_failures 'second task — partial custom fields with defaults' do
        verify_custom_fields_match(second['custom_fields'],
                                   cf_partial.merge(expected_partial_defaults(cf_defs)))
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Validation — invalid values and mandatory fields
  # ═══════════════════════════════════════════════════════════════════════════

  describe 'custom field validations' do
    it 'rejects invalid dropdown value and enforces required_for_create on release task',
       testID: '61660754' do
      parent = create_parent!
      base_task = create_task(parent['id'], task_body(status: 3))
      expect(response).to have_http_status(:created)
      base_task_id = base_task.dig('task', 'id')

      create_task(parent['id'],
                  task_body(status: 3).merge('custom_fields' => { cf_defs[4][:label] => 99_999 }))

      aggregate_failures 'invalid dropdown choice' do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        error = json['errors'].find { |e| e['field'] == cf_defs[4][:label] }
        expect(error).to be_present
        expect(error['code']).to eq('invalid_value')
      end

      fields = fetch_task_fields_from_api(:release, headers: headers_for_get)
      dd_field = fields.detect { |f| f['label'] == cf_defs[4][:label] }
      dd_field['field_options'] ||= {}
      dd_field['field_options']['required_for_create'] = true
      put_task_custom_fields(:release, fields, headers: headers)
      expect(response).to have_http_status(:ok)

      create_task(parent['id'], task_body(status: 3))

      aggregate_failures 'missing required dropdown on create' do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        error = json['errors'].find { |e| e['field'] == cf_defs[4][:label] }
        expect(error).to be_present
        expect(error['code']).to eq('missing_field')
      end

      update_task(parent['id'], base_task_id, { 'status' => 2 })

      aggregate_failures 'missing required dropdown on update' do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        error = json['errors'].find { |e| e['field'] == cf_defs[4][:label] }
        expect(error).to be_present
        expect(error['code']).to eq('missing_field')
      end
    end

    it 'rejects invalid values for all custom field types on release task',
       testID: '61660755' do
      parent = create_parent!
      body = task_body(status: 1).merge('custom_fields' => invalid_custom_field_values(cf_defs))
      create_task(parent['id'], body)

      aggregate_failures do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'].map { |e| e['field'] }).to contain_exactly(
          *cf_defs[0..6].map { |d| d[:label] }
        )
      end
    end

    it 'validates mandatory custom fields on release task closure',
       testID: '61660756' do
      parent = create_parent!
      pre_task = create_task(parent['id'], task_body(status: 3))
      expect(response).to have_http_status(:created)

      fields = fetch_task_fields_from_api(:release, headers: headers_for_get)
      fields.each do |f|
        next if f['default']
        f['field_options'] ||= {}
        f['field_options']['required_for_closure'] = true
      end
      put_task_custom_fields(:release, fields, headers: headers)
      expect(response).to have_http_status(:ok)

      create_task(parent['id'], task_body(status: 3))

      aggregate_failures 'create — all 8 custom fields missing' do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'].map { |e| e['field'] }).to contain_exactly(*cf_defs.map { |d| d[:label] })
      end

      update_task(parent['id'], pre_task.dig('task', 'id'), { 'status' => 3 })

      aggregate_failures 'update — 7 fields missing (checkbox excluded)' do
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['description']).to eq('Validation failed')
        expected = cf_defs.reject { |d| d[:type] == Integration::Core::TaskCustomFieldsApiHelper::CHECKBOX_FIELD_TYPE }.map { |d| d[:label] }
        expect(json['errors'].map { |e| e['field'] }).to contain_exactly(*expected)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Field type verification
  # ═══════════════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/release_task_fields' do
    it 'returns correct field_type for each custom field',
       testID: '61660757' do
      get '/api/v2/release_task_fields', headers: headers_for_get
      @account.make_current
      json = JSON.parse(response.body)

      custom_fields = json['release_task_fields'].select { |f| f['is_default_field'] == false }
      expect(custom_fields.map { |f| f['field_type'] }.sort).to eq(Integration::Core::TaskCustomFieldsApiHelper::EXPECTED_CUSTOM_FIELD_TYPES)
    end
  end
end

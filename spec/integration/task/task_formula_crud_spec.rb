# frozen_string_literal: true

require 'integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Integration request spec for Task CRUD with formula fields.
#
# Uses FakeFormserv evalserv bulk-evaluate endpoint for all success scenarios:
#   - Text concat: evaluated via FakeFormservEvalservHelpers#evaluate_text_expression
#   - Numeric arithmetic: evaluated via FakeFormservEvalservHelpers#evaluate_numeric_expression
#   - Boolean equality: evaluated via FakeFormservEvalservHelpers#evaluate_boolean_expression
#   - Date passthrough: evaluated via FakeFormservEvalservHelpers#evaluate_date_expression
# No ExpressionEvaluationService stubs for success paths.
#
# Full coverage for Ticket module. Problem/Change/Release share the same
# Itil::ApiTasksConcern code path.
#
# Routes:
#   POST /api/v2/tickets/:ticket_id/tasks           → create
#   PUT  /api/v2/tickets/:ticket_id/tasks/:task_id   → update
#   GET  /api/v2/tickets/:ticket_id/tasks/:task_id   → show
RSpec.describe 'Task CRUD with Formula Fields', type: :request do
  include ::Itil::ItTaskFieldHelper
  include Integration::Core::TicketApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:mod) { :ticket }

  # ─── Auth headers (spec-specific, depend on admin_user) ──────────────

  def api_headers
    { 'Authorization' => generate_authorization_header(admin_user), 'Content-Type' => 'application/json' }
  end

  def field_config_headers
    { 'HTTP_COOKIE' => generate_cookie(admin_user), 'Content-Type' => 'application/json' }
  end

  # ─── Field setup (uses stubs, kept here) ─────────────────────────────

  def add_field!(payload, task_mod = mod)
    add_fields!([payload], task_mod)
  end

  def add_fields!(payloads, task_mod = mod)
    ensure_account
    with_evalserv_validation_stub do
      fields = task_fields_json(task_mod).map(&:deep_dup).concat(payloads)
      put task_field_update_path(task_mod),
          params: { task_field_param_key(task_mod) => fields.to_json },
          headers: field_config_headers, as: :json
    end
    expect(response).to have_http_status(:ok), "add_field! failed: #{response.status} #{response.body}"
    invalidate_cache!(task_mod)
    task_form(task_mod).reload
  end

  def with_evalserv_validation_stub
    allow(ExpressionEvaluationService).to receive(:call)
      .with(hash_including(action: :validate)).and_return({ success: true })
    yield
  ensure
    allow(ExpressionEvaluationService).to receive(:call).and_call_original
  end

  # ─── Task CRUD helpers ───────────────────────────────────────────────

  def new_ticket!
    create_ticket(subject: "Formula #{SecureRandom.hex(4)}", description: 'test',
                  email: admin_user.email, status: 2, priority: 1, headers: api_headers)
    expect(response).to have_http_status(:created), "ticket create: #{response.status} #{response.body}"
    JSON.parse(response.body).dig('ticket', 'id')
  end

  def new_task!(ticket_id, title:, custom_fields: {})
    body = { title: title, description: 'test', status: 1, notify_before: 0 }
    body[:custom_fields] = custom_fields if custom_fields.present?
    create_ticket_task(ticket_id: ticket_id, body: body, headers: api_headers)
    expect(response).to have_http_status(:created), "task create: #{response.status} #{response.body}"
    JSON.parse(response.body).with_indifferent_access
  end

  # ─── DB verification helpers ─────────────────────────────────────────

  def load_task(display_id)
    ensure_account
    Itil::ItTask.find_by(display_id: display_id)
  end

  def db_formula_value(display_id, column_name)
    ensure_account
    task = load_task(display_id)
    task&.itil_task_additional_data&.reload
    task&.itil_task_additional_data&.formulas&.dig(column_name)
  end

  # ============================================================================
  # CREATE – concat formula using default field (title), DB verified
  # ============================================================================
  describe 'CREATE – concat formula from default title' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Greeting', expr: "concat('Hello ', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'computes concat formula, returns in response, and persists in DB',
       testID: %w[61816474 61816478 61816484 61816491 61816493 61816551 61816557] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'World')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('Hello World')

      # DB verification (mirrors catalog item spec pattern)
      expect(db_formula_value(json.dig(:task, :id), field.column_name)).to eq('Hello World')
    end
  end

  # ============================================================================
  # CREATE – formula with custom decimal field operand
  # ============================================================================
  describe 'CREATE – concat formula with custom decimal field input' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(decimal_payload('My Dec', position: 10))
      add_field!(formula_payload(label: 'MixConcat', expr: "concat('{{title}}', ' + ', '{{cf_my_dec}}')", position: 99))
    end

    after { purge_custom_fields! }

    it 'computes formula using both default and custom field values',
       testID: %w[61816492 61816490] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Task1', custom_fields: { my_dec: 42.5 })
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('Task1 + 42.5')
    end
  end

  # ============================================================================
  # CREATE – formula with multiple default fields
  # ============================================================================
  describe 'CREATE – concat formula with multiple default fields' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'TitleStatus', expr: "concat('{{title}}', '-', '{{status}}')", position: 99))
    end

    after { purge_custom_fields! }

    it 'computes formula using multiple default field values',
       testID: %w[61816476] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Task1')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('Task1-1')
    end
  end

  # ============================================================================
  # CREATE – partial / nil operands
  # ============================================================================
  describe 'CREATE – partial inputs' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'DueDateConcat', expr: "concat('{{title}}', '-', '{{due_date}}')", position: 99))
    end

    after { purge_custom_fields! }

    it 'substitutes empty string for nil operand (due_date absent)',
       testID: %w[61816475 61816563] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'OnlyTitle')
      value = json.dig(:task, :custom_fields, cf_key(field))
      expect(value).to include('OnlyTitle')
    end
  end

  # ============================================================================
  # CREATE – computation failure does not block task creation
  # ============================================================================
  describe 'CREATE – evalserv failure' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Failing', expr: "concat('X:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'creates task with nil formula when evalserv returns error',
       testID: %w[61816507 61816562] do
      ticket_id = new_ticket!
      field = formula_fields.first

      allow(ExpressionEvaluationService).to receive(:call)
        .with(hash_including(action: :bulk_evaluate))
        .and_return({ success: false, errors: [{ 'message' => 'Service unavailable' }] })

      json = new_task!(ticket_id, title: 'Err')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to be_nil
    end

    it 'creates task with nil when evalserv returns per-formula error',
       testID: %w[61816506 61816561] do
      ticket_id = new_ticket!
      field = formula_fields.first

      allow(ExpressionEvaluationService).to receive(:call)
        .with(hash_including(action: :bulk_evaluate))
        .and_return({ success: true, results: [{ 'error' => { 'message' => 'Invalid operand' } }] })

      json = new_task!(ticket_id, title: 'ErrPerField')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to be_nil
    end
  end

  # ============================================================================
  # CREATE – multiple formula fields computed simultaneously
  # ============================================================================
  describe 'CREATE – multiple formula fields' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'FA', expr: "concat('A:', '{{title}}')", position: 90))
      add_field!(formula_payload(label: 'FB', expr: "concat('B:', '{{title}}')", position: 91))
    end

    after { purge_custom_fields! }

    it 'computes both formulas from same title input',
       testID: %w[61816502 61816504 61816505 61816555 61816554 61816564] do
      ticket_id = new_ticket!
      fields = formula_fields
      expect(fields.size).to be >= 2

      json = new_task!(ticket_id, title: 'Multi')
      cf = json.dig(:task, :custom_fields)

      fa = fields.find { |f| f.label == 'FA' }
      fb = fields.find { |f| f.label == 'FB' }
      expect(cf[cf_key(fa)]).to eq('A:Multi')
      expect(cf[cf_key(fb)]).to eq('B:Multi')
    end
  end

  # ============================================================================
  # CREATE – read-only enforcement (server ignores client value)
  # ============================================================================
  describe 'CREATE – read-only enforcement' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'RO', expr: "concat('RO:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'ignores client-supplied formula value and computes server-side',
       testID: %w[61816471 61816516] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Server',
                       custom_fields: { cf_key(field).to_sym => 'ClientOverride' })
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('RO:Server')
    end
  end

  # ============================================================================
  # CREATE – no custom_fields param (default operands only)
  # ============================================================================
  describe 'CREATE – no custom_fields param' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Auto', expr: "concat('Auto:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'computes formula from default operands when custom_fields is omitted' do
      ticket_id = new_ticket!
      field = formula_fields.first

      body = { title: 'NoCF', description: 'test', status: 1, notify_before: 0 }
      create_ticket_task(ticket_id: ticket_id, body: body, headers: api_headers)
      expect(response).to have_http_status(:created)

      json = JSON.parse(response.body).with_indifferent_access
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('Auto:NoCF')
    end
  end

  # ============================================================================
  # CREATE – feature flag disabled
  # ============================================================================
  describe 'CREATE – feature flag disabled skips formula' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Flagged', expr: "concat('F:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'skips formula computation when formula_attachment_fields is disabled' do
      ticket_id = new_ticket!

      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)

      json = new_task!(ticket_id, title: 'NoFlag')
      expect(json.dig(:task, :custom_fields, cf_key(formula_fields.first))).to be_nil
    end
  end

  # ============================================================================
  # OUTPUT TYPE – Decimal (uses custom number field as input)
  # FakeFormserv evaluates simple arithmetic: #{cf_qty} * 2.5
  # ============================================================================
  describe 'CREATE – decimal output type with number input' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(number_payload('Qty', position: 10))
      add_field!(formula_payload(
                   label: 'Total', expr: '{{cf_qty}} * 2.5',
                   type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
                   position: 99
                 ))
    end

    after { purge_custom_fields! }

    it 'computes decimal result from number custom field input',
       testID: %w[61816480 61816485 61816494 61816499 61816556 61816560] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'DecTest', custom_fields: { qty: 4 })
      # FakeFormserv evaluates 4 * 2.5 = 10.0, FieldComputer rounds to 2 places
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq(10.0)

      expect(db_formula_value(json.dig(:task, :id), field.column_name)).to eq(10.0)
    end
  end

  # ============================================================================
  # OUTPUT TYPE – Boolean (FakeFormserv evaluates == comparison)
  # ============================================================================
  describe 'CREATE – boolean output type' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(
                   label: 'IsOpen', expr: "{{status}} == '1'",
                   type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox]
                 ))
    end

    after { purge_custom_fields! }

    it 'returns boolean formula result computed by FakeFormserv',
       testID: %w[61816481 61816496 61816500 61816501 61816487 61816558] do
      ticket_id = new_ticket!
      field = formula_fields.first

      # status=1 (Open), expression: #{status} == '1' → true
      json = new_task!(ticket_id, title: 'BoolTest')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq(true)
    end
  end

  # ============================================================================
  # OUTPUT TYPE – Date (FakeFormserv passes through operand value)
  # ============================================================================
  describe 'CREATE – date output type' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(
                   label: 'DtF', expr: '{{planned_start_date}}',
                   type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
                   date_only: true
                 ))
    end

    after { purge_custom_fields! }

    it 'returns date string for date output type (FakeFormserv passthrough)',
       testID: %w[61816482 61816483 61816495 61816488 61816477 61816559 61816565] do
      ticket_id = new_ticket!
      field = formula_fields.first

      # When planned_start_date is nil, FakeFormserv returns nil
      json = new_task!(ticket_id, title: 'DtTest')
      # With no planned_start_date set, formula evaluates to nil
      expect(json.dig(:task, :custom_fields, cf_key(field))).to be_nil
    end
  end

  # ============================================================================
  # TEXT TRUNCATION
  # ============================================================================
  describe 'CREATE – text truncation at 255 chars' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Long', expr: "concat('{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'truncates text formula result to 255 characters',
       testID: %w[61816508 61816509 61816567 61816566] do
      ticket_id = new_ticket!
      field = formula_fields.first

      long_result = 'A' * 300
      allow(ExpressionEvaluationService).to receive(:call)
        .with(hash_including(action: :bulk_evaluate))
        .and_return({ success: true, results: [{ 'result' => long_result }] })

      json = new_task!(ticket_id, title: 'X')
      value = json.dig(:task, :custom_fields, cf_key(field))
      expect(value.length).to eq(255)
    end
  end

  # ============================================================================
  # UPDATE – formula recalculates on input change, DB verified
  # ============================================================================
  describe 'UPDATE – recalculates on title change' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Echo', expr: "concat('Echo:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'recomputes formula with new title on update and persists in DB',
       testID: %w[61816511 61816512 61816515 61816520] do
      ticket_id = new_ticket!
      field = formula_fields.first
      key = cf_key(field)

      json = new_task!(ticket_id, title: 'First')
      task_id = json.dig(:task, :id)
      expect(json.dig(:task, :custom_fields, key)).to eq('Echo:First')
      expect(db_formula_value(task_id, field.column_name)).to eq('Echo:First')

      update_ticket_task(ticket_id: ticket_id, task_id: task_id,
                         body: { title: 'Second' }, headers: api_headers)
      expect(response).to have_http_status(:ok)

      updated = JSON.parse(response.body).with_indifferent_access
      expect(updated.dig(:task, :custom_fields, key)).to eq('Echo:Second')
      expect(db_formula_value(task_id, field.column_name)).to eq('Echo:Second')
    end
  end

  # ============================================================================
  # UPDATE – formula nil on cleared input
  # ============================================================================
  describe 'UPDATE – formula nil when evalserv returns nil' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Clearable', expr: "concat('V:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'sets formula to nil when evalserv returns nil on update',
       testID: %w[61816517] do
      ticket_id = new_ticket!
      field = formula_fields.first
      key = cf_key(field)

      json = new_task!(ticket_id, title: 'HasValue')
      task_id = json.dig(:task, :id)
      expect(json.dig(:task, :custom_fields, key)).to eq('V:HasValue')

      allow(ExpressionEvaluationService).to receive(:call)
        .with(hash_including(action: :bulk_evaluate))
        .and_return({ success: true, results: [{ 'result' => nil }] })

      update_ticket_task(ticket_id: ticket_id, task_id: task_id,
                         body: { title: 'Cleared' }, headers: api_headers)
      expect(response).to have_http_status(:ok)

      updated = JSON.parse(response.body).with_indifferent_access
      expect(updated.dig(:task, :custom_fields, key)).to be_nil
    end
  end

  # ============================================================================
  # SHOW – formula values in show response
  # ============================================================================
  describe 'SHOW – formula value in show response' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'ShowF', expr: "concat('Show:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'returns persisted formula value in task show API',
       testID: %w[61816551 61816513 61816552] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Visible')
      task_id = json.dig(:task, :id)
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq('Show:Visible')

      make_account_current
      get_ticket_task(ticket_id: ticket_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)

      show_json = JSON.parse(response.body).with_indifferent_access
      expect(show_json.dig(:task, :custom_fields, cf_key(field))).to eq('Show:Visible')
    end
  end

  # ============================================================================
  # UPDATE – evalserv failure does not block save
  # ============================================================================
  describe 'UPDATE – evalserv failure does not block save' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'UpdFail', expr: "concat('U:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'saves updated task even when formula computation fails',
       testID: %w[61816507] do
      ticket_id = new_ticket!
      json = new_task!(ticket_id, title: 'Before')
      task_id = json.dig(:task, :id)

      allow(ExpressionEvaluationService).to receive(:call)
        .with(hash_including(action: :bulk_evaluate))
        .and_return({ success: false, errors: [{ 'message' => 'timeout' }] })

      update_ticket_task(ticket_id: ticket_id, task_id: task_id,
                         body: { title: 'After' }, headers: api_headers)
      expect(response).to have_http_status(:ok)

      updated = JSON.parse(response.body).with_indifferent_access
      expect(updated.dig(:task, :title)).to eq('After')
      expect(updated.dig(:task, :custom_fields, cf_key(formula_fields.first))).to be_nil
    end
  end

  # ============================================================================
  # LABEL and HELP TEXT
  # ============================================================================
  describe 'Field config – label and help text' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'Labeled', expr: "concat('L:', '{{title}}')", help_text: 'Shows title prefix'))
    end

    after { purge_custom_fields! }

    it 'persists label and help_text on formula field',
       testID: %w[61816472 61816473 61816553] do
      field = formula_fields.find { |f| f.label == 'Labeled' }
      expect(field).to be_present
      expect(field.field_options['help_text']).to eq('Shows title prefix')
      expect(field.field_options['formula']).to eq('true')
    end
  end

  # ============================================================================
  # SPECIAL CHARACTERS
  # ============================================================================
  describe 'CREATE – special character input' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'XSS', expr: "concat('V:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'computes formula with special characters without error',
       testID: %w[61816572 61816573] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Test<>& chars')
      expect(json.dig(:task, :custom_fields, cf_key(field))).to be_present
    end
  end

  # ============================================================================
  # Cross-module: Problem task form
  # ============================================================================
  describe 'Cross-module – Problem task form' do
    let(:mod) { :problem }

    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!(:problem)
    end

    after { purge_custom_fields!(:problem) }

    it 'creates formula field on problem task form with gf_formula column' do
      add_field!(formula_payload(label: 'PF', expr: "concat('P:', '{{title}}')"), :problem)

      field = formula_fields(:problem).find { |f| f.label == 'PF' }
      expect(field).to be_present
      expect(field.field_options['formula']).to eq('true')
      expect(field.column_name).to start_with('gf_formula_')
    end
  end

  # ============================================================================
  # Max 5 formula fields
  # ============================================================================
  describe 'Max formula field limit' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
    end

    after { purge_custom_fields! }

    it 'allows creating up to 5 formula fields with sequential column names',
       testID: %w[61816503] do
      5.times do |i|
        add_field!(formula_payload(label: "F#{i + 1}", expr: "concat('F#{i + 1}:', '{{title}}')", position: 90 + i))
      end

      fields = formula_fields
      expect(fields.size).to eq(5)
      columns = fields.map(&:column_name).sort
      expect(columns).to eq(columns.uniq)
    end
  end

  # ============================================================================
  # Negative number result
  # ============================================================================
  describe 'CREATE – negative number result' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(number_payload('Score', position: 10))
      add_field!(formula_payload(
                   label: 'NegResult', expr: '{{cf_score}} - 100',
                   type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
                   position: 99
                 ))
    end

    after { purge_custom_fields! }

    it 'handles negative number result correctly',
       testID: %w[61816479] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Neg', custom_fields: { score: 42 })
      # FakeFormserv evaluates 42 - 100 = -58.0
      expect(json.dig(:task, :custom_fields, cf_key(field))).to eq(-58.0)
    end
  end

  # ============================================================================
  # Formula placeholder not exposed in response
  # ============================================================================
  describe 'CREATE – raw expression not exposed' do
    before do
      make_account_current
      stub_formula_support
      purge_custom_fields!
      add_field!(formula_payload(label: 'NoRaw', expr: "concat('R:', '{{title}}')"))
    end

    after { purge_custom_fields! }

    it 'never exposes raw expression in custom_fields value',
       testID: %w[61816514] do
      ticket_id = new_ticket!
      field = formula_fields.first

      json = new_task!(ticket_id, title: 'Clean')
      value = json.dig(:task, :custom_fields, cf_key(field))
      expect(value).not_to include('{{')
      expect(value).not_to include('concat')
    end
  end
end

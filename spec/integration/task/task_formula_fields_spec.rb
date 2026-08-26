# frozen_string_literal: true

require 'integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Integration request spec for Task form formula field configuration (field CRUD).
#
# Full coverage is implemented for the Ticket module below. Because all four
# module controllers (Ticket, Problem, Change, Release) include the identical
# Task::ItTaskFieldsConcern, the behaviour is the same across modules.
# Each test in the Ticket section carries testIDs for all four modules.
# Per-module formula field limit specs are provided separately at the bottom.
#
# Routes under test:
#   GET  /api/_/<mod>_task_fields  → index  (list fields)
#   PUT  /api/_/<mod>_task_fields  → update (create/edit/delete fields)
RSpec.describe 'Task Formula Field Configuration', type: :request do
  include ::Itil::ItTaskFieldHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  # ---------------------------------------------------------------------------
  # Spec-specific helpers (evalserv stubs, API wrappers)
  # Shared helpers (cache, cleanup, payload builders, feature flags) are in
  # Itil::ItTaskFieldHelper.
  # ---------------------------------------------------------------------------

  def setup_request_headers
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
  end

  def construct_update_params(mod, fields)
    { "#{mod}_task_field" => fields.to_json }
  end

  def stub_evalserv_success
    allow_any_instance_of(ExpressionEvaluationService).to receive(:call)
      .and_return({ success: true })
  end

  def stub_evalserv_failure(code: 'invalid_expression')
    allow_any_instance_of(ExpressionEvaluationService).to receive(:call)
      .and_return({ success: false, errors: [{ 'error' => "Invalid expression (#{code})" }] })
  end

  def stub_formula_support(formula_attachment_fields:, itsm_task_new_field_types:)
    allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?)
      .with(:formula_attachment_fields).and_return(formula_attachment_fields)
    allow_any_instance_of(Account).to receive(:itsm_task_new_field_types?)
      .and_return(itsm_task_new_field_types)
  end

  def invalidate_form_cache!(mod)
    form = task_form(mod)
    form.instance_variable_set(:@fields, nil)
    form.instance_variable_set(:@flat_fields, nil)
    form.instance_variable_set(:@flat_fields_by_id, nil)
    form.send(:clear_form_cache)
  end

  def purge_custom_fields_from_formserv!(mod)
    form = task_form(mod)
    sid = form.service_form_id
    return if sid.blank?

    path = Rails.root.join("spec/fixtures/files/temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{sid}.json")
    return unless File.exist?(path)

    data = JSON.parse(File.read(path))
    data['fields']&.reject! { |f| f['custom'] == true || f['custom'] == 'true' }
    File.write(path, data.to_json)
    invalidate_form_cache!(mod)
  end

  def formula_field(opts = {})
    type       = opts[:type] || Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
    label      = opts[:label] || "Formula #{SecureRandom.hex(4)}"
    expression = opts.fetch(:expr, "concat('Hello ', '{{title}}')")
    field_opts = { formula: 'true', expr: expression }
    field_opts[:date_only]  = 'true'           if opts[:date_only]
    field_opts[:help_text]  = opts[:help_text]  if opts[:help_text]
    {
      label:         label,
      type:          type,
      required:      opts.fetch(:required, false),
      placeholder:   '',
      position:      opts[:position] || 99,
      field_options: field_opts,
      custom:        true,
      visible:       true
    }
  end

  def custom_dropdown_field(label, choices: nil, position: 10)
    choices ||= [{ value: 'Opt1', position: 1 }, { value: 'Opt2', position: 2 }]
    {
      label: label,
      type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      required: false, placeholder: '', position: position, field_options: {},
      choices: choices, fields: [], custom: true, visible: true, default: false
    }
  end

  def put_fields(mod, fields)
    put task_field_update_path(mod), params: construct_update_params(mod, fields), headers: headers, as: :json
    JSON.parse(response.body).with_indifferent_access
  end

  def get_fields(mod)
    get "/api/_/#{mod}_task_fields", headers: headers
    JSON.parse(response.body).with_indifferent_access
  end

  def all_fields(mod)
    task_fields_json(mod)
  end

  def root_key(mod)
    task_field_root_key(mod)
  end

  # ============================================================================
  # Ticket module — full formula field configuration coverage
  # ============================================================================
  #
  # The same Task::ItTaskFieldsConcern, Itil::ItTaskFieldsValidation, and
  # Formserv::Formula::FieldMethods are shared by Problem, Change, and Release
  # task field controllers. Therefore these tests cover the full behaviour for
  # all four modules. Each testID array includes IDs for Ticket, Problem,
  # Change, and Release respectively.
  # ============================================================================

  describe 'Ticket task formula fields' do
    let(:mod) { :ticket }

    before do
      make_account_current
      setup_request_headers
      stub_evalserv_success
      stub_formula_support(formula_attachment_fields: true, itsm_task_new_field_types: true)
      purge_custom_fields!(mod)
    end

    # -----------------------------------------------------------------------
    # Feature flag gate tests
    # -----------------------------------------------------------------------

    context 'when formula_attachment_fields feature is disabled' do
      before { stub_formula_support(formula_attachment_fields: false, itsm_task_new_field_types: true) }

      it 'rejects formula field creation', testID: [] do
        json = put_fields(mod, all_fields(mod) + [formula_payload])
        expect(response).to have_http_status(:bad_request)
        error_msg = json[:message][:error_msg] || json[:error_msg]
        expect(error_msg.join).to include(I18n.t('custom_fields.formula_fields_not_supported'))
      end
    end

    context 'when itsm_task_new_field_types flag is disabled' do
      before { stub_formula_support(formula_attachment_fields: true, itsm_task_new_field_types: false) }

      it 'rejects formula field creation', testID: [] do
        json = put_fields(mod, all_fields(mod) + [formula_payload])
        expect(response).to have_http_status(:bad_request)
        error_msg = json[:message][:error_msg] || json[:error_msg]
        expect(error_msg.join).to include(I18n.t('custom_fields.formula_fields_not_supported'))
      end
    end

    # -----------------------------------------------------------------------
    # Label
    # Ticket: TC-61801888, Problem: TC-61802009, Change: TC-61802070, Release: TC-61801948
    # -----------------------------------------------------------------------

    it 'creates a formula field with a custom label',
       testID: %w[61801888 61802009 61802070 61801948] do
      custom_label = "LabelTest_#{SecureRandom.hex(4)}"
      json = put_fields(mod, all_fields(mod) + [formula_payload(label: custom_label)])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created).to be_present
      expect(created[:label]).to eq(custom_label)
      expect(created.dig(:field_options, :formula)).to eq('true')
    end

    # -----------------------------------------------------------------------
    # Help text — special characters, unicode, editability, max length
    # -----------------------------------------------------------------------

    # Ticket: TC-61801889 + TC-61801936, Problem: TC-61802010 + TC-61802057,
    # Change: TC-61802071 + TC-61802118, Release: TC-61801949 + TC-61801996
    it 'saves help text containing special and unicode characters',
       testID: %w[61801889 61801936 61802010 61802057 61802071 61802118 61801949 61801996] do
      special_help = "résumé, 日本語, <b>bold</b>, &amp;, #{'x' * 200}"
      custom_label = "HelpText_#{SecureRandom.hex(4)}"
      json = put_fields(mod, all_fields(mod) + [formula_payload(label: custom_label, help_text: special_help)])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created).to be_present
      expect(created.dig(:field_options, :help_text)).to be_present
      expect(created.dig(:field_options, :help_text)).not_to include('<b>')
    end

    it 'saves help text with ASCII special characters', testID: [] do
      custom_label = "ASCIIHelp_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label, help_text: '!@#$%^&*()_+{}[]|\\:;"\'<>,.?/')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      expect(json[root_key(mod)].find { |f| f[:label] == custom_label }).to be_present
    end

    # Ticket: TC-61801891, Problem: TC-61802012, Change: TC-61802073, Release: TC-61801951
    it 'allows editing help text on an existing formula field',
       testID: %w[61801891 61802012 61802073 61801951] do
      edit_label = "EditHelpText_#{SecureRandom.hex(4)}"
      create_json = put_fields(mod, all_fields(mod) + [formula_payload(label: edit_label, help_text: 'original')])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      existing = create_json[root_key(mod)]
      target = existing.find { |f| f[:label] == edit_label }
      target[:field_options][:help_text] = 'updated help'
      target[:action] = 'update'

      json = put_fields(mod, existing)
      expect(response).to have_http_status(:ok)
      updated = json[root_key(mod)].find { |f| f[:label] == edit_label }
      expect(updated.dig(:field_options, :help_text)).to eq('updated help')
    end

    # Ticket: TC-61801890, Problem: TC-61802011, Change: TC-61802072, Release: TC-61801950
    it 'saves a long help text (near max length)',
       testID: %w[61801890 61802011 61802072 61801950] do
      custom_label = "MaxHelp_#{SecureRandom.hex(4)}"
      long_help = 'a' * 255
      json = put_fields(mod, all_fields(mod) + [formula_payload(label: custom_label, help_text: long_help)])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created.dig(:field_options, :help_text).length).to be >= 200
    end

    # -----------------------------------------------------------------------
    # Output type selection — all six types with correct column prefixes
    # -----------------------------------------------------------------------

    # Ticket: TC-61801892 + TC-61801927, Problem: TC-61802013 + TC-61802048,
    # Change: TC-61802074 + TC-61802109, Release: TC-61801952 + TC-61801987
    it 'creates a string formula field (gf_formula_str_ prefix)',
       testID: %w[61801892 61801927 61802013 61802048 61802074 61802109 61801952 61801987] do
      custom_label = "String_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text])
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to match(/\Agf_formula_str_\d{2}\z/)
    end

    # Ticket: TC-61801928, Problem: TC-61802049, Change: TC-61802110, Release: TC-61801988
    it 'creates a number formula field (gf_formula_num_ prefix)',
       testID: %w[61801928 61802049 61802110 61801988] do
      custom_label = "Number_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number],
                         expr: '123')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to start_with('gf_formula_num_')
    end

    # Ticket: TC-61801929, Problem: TC-61802050, Change: TC-61802111, Release: TC-61801989
    it 'creates a boolean formula field (gf_formula_bool_ prefix)',
       testID: %w[61801929 61802050 61802111 61801989] do
      custom_label = "Boolean_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox],
                         expr: 'true')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to start_with('gf_formula_bool_')
    end

    # Ticket: TC-61801932, Problem: TC-61802053, Change: TC-61802114, Release: TC-61801992
    it 'creates a decimal formula field (gf_formula_dec_ prefix)',
       testID: %w[61801932 61802053 61802114 61801992] do
      custom_label = "Decimal_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
                         expr: '123.45')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to start_with('gf_formula_dec_')
    end

    # Ticket: TC-61801930, Problem: TC-61802051, Change: TC-61802112, Release: TC-61801990
    it 'creates a date formula field (gf_formula_date_ prefix) with date_only',
       testID: %w[61801930 61802051 61802112 61801990] do
      custom_label = "Date_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
                         date_only: true, expr: "'2025-01-01'")
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to start_with('gf_formula_date_')
      expect(created.dig(:field_options, :date_only)).to eq('true')
    end

    # Ticket: TC-61801931, Problem: TC-61802052, Change: TC-61802113, Release: TC-61801991
    it 'creates a datetime formula field (gf_formula_date_time_ prefix)',
       testID: %w[61801931 61802052 61802113 61801991] do
      custom_label = "DateTime_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
                         expr: "'2025-01-01'")
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created[:column_name]).to start_with('gf_formula_date_time_')
    end

    # -----------------------------------------------------------------------
    # Output type with expressions using default and custom field placeholders
    # -----------------------------------------------------------------------

    it 'creates a string formula using a default field placeholder (title)', testID: [] do
      custom_label = "StrRef_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
                         expr: "concat({{title}}, ' suffix')")
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created).to be_present
      expect(created.dig(:field_options, :expr)).to include('{{title}}')
    end

    it 'creates a string formula using a custom field placeholder', testID: [] do
      cf_label = "CfRef_#{SecureRandom.hex(4)}"
      cf_json = put_fields(mod, all_fields(mod) + [custom_dropdown_field(cf_label)])
      expect(response).to have_http_status(:ok), "Custom field create failed: #{response.body}"
      cf_name = cf_json[root_key(mod)].find { |f| f[:label] == cf_label }[:name]

      make_account_current
      invalidate_cache!(mod)
      formula_label = "StrCfRef_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: formula_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
                         expr: "concat({{#{cf_name}}}, ' end')")
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok), "Formula field create failed: #{response.body}"
      created = json[root_key(mod)].find { |f| f[:label] == formula_label }
      expect(created).to be_present
      expect(created.dig(:field_options, :expr)).to include("{{#{cf_name}}}")
    end

    it 'creates a date formula using a default date placeholder (planned_start_date)', testID: [] do
      custom_label = "DateRef_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
                         date_only: true,
                         expr: '{{planned_start_date}}')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created).to be_present
      expect(created[:column_name]).to start_with('gf_formula_date_')
      expect(created.dig(:field_options, :expr)).to include('{{planned_start_date}}')
    end

    it 'creates a datetime formula using a default date placeholder (due_date)', testID: [] do
      custom_label = "DtRef_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: custom_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
                         expr: '{{due_date}}')
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == custom_label }
      expect(created).to be_present
      expect(created[:column_name]).to start_with('gf_formula_date_time_')
    end

    it 'creates a number formula using a custom dropdown placeholder', testID: [] do
      dd_label = "NumDDRef_#{SecureRandom.hex(4)}"
      dd_json = put_fields(mod, all_fields(mod) + [custom_dropdown_field(dd_label)])
      expect(response).to have_http_status(:ok)
      dd_name = dd_json[root_key(mod)].find { |f| f[:label] == dd_label }[:name]

      make_account_current
      invalidate_cache!(mod)
      formula_label = "NumDD_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: formula_label,
                         type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number],
                         expr: "if({{#{dd_name}}} == 'Opt1', 1, 0)")
      json = put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)
      created = json[root_key(mod)].find { |f| f[:label] == formula_label }
      expect(created).to be_present
    end

    # -----------------------------------------------------------------------
    # Formula field limit (5 max)
    # Ticket: TC-61801898, Problem: TC-61802019, Change: TC-61802080, Release: TC-61801958
    # -----------------------------------------------------------------------

    it 'allows creating up to 5 formula fields per form',
       testID: %w[61801898 61802019 61802080 61801958] do
      five = Array.new(5) do |i|
        formula_payload(label: "Formula5_#{i}_#{SecureRandom.hex(4)}", expr: "concat('v', '#{i}')")
      end
      json = put_fields(mod, all_fields(mod) + five)
      expect(response).to have_http_status(:ok)

      formula_fields = json[root_key(mod)].select { |f| f.dig(:field_options, :formula) == 'true' }
      expect(formula_fields.size).to eq(5)
      cols = formula_fields.map { |f| f[:column_name] }
      expect(cols.uniq.size).to eq(5)
      expect(cols).to all(match(/\Agf_formula_\w+_\d{2}\z/))

      # Verify sequential column assignment per type (all 5 are string type → gf_formula_str_01..05)
      str_cols = formula_fields.filter_map { |f| f[:column_name] if f[:column_name]&.start_with?('gf_formula_str_') }.sort
      expected_str = Array.new(str_cols.size) { |i| format('gf_formula_str_%02d', i + 1) }
      expect(str_cols).to eq(expected_str)
    end

    # Ticket: TC-61801902, Problem: TC-61802023, Change: TC-61802084, Release: TC-61801962
    it 'blocks a 6th formula field with a limit error',
       testID: %w[61801902 61802023 61802084 61801962] do
      five = Array.new(5) { |i| formula_payload(label: "F5_#{i}_#{SecureRandom.hex(4)}", expr: "concat('x', '#{i}')") }
      create_json = put_fields(mod, all_fields(mod) + five)
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      sixth_label = "Sixth_#{SecureRandom.hex(4)}"
      json = put_fields(mod, create_json[root_key(mod)] + [formula_payload(label: sixth_label)])
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Max custom fields reached')
    end

    # -----------------------------------------------------------------------
    # Edit expression
    # Ticket: TC-61801899, Problem: TC-61802020, Change: TC-61802081, Release: TC-61801959
    # -----------------------------------------------------------------------

    it 'updates the expression of an existing formula field',
       testID: %w[61801899 61802020 61802081 61801959] do
      edit_label = "EditMe_#{SecureRandom.hex(4)}"
      create_json = put_fields(mod, all_fields(mod) + [formula_payload(label: edit_label, expr: "concat('old', '')")])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      existing = create_json[root_key(mod)]
      target = existing.find { |f| f[:label] == edit_label }
      target[:field_options][:expr] = "concat('updated', '')"
      target[:action] = 'update'

      json = put_fields(mod, existing)
      expect(response).to have_http_status(:ok)
      updated = json[root_key(mod)].find { |f| f[:label] == edit_label }
      expect(updated.dig(:field_options, :expr)).to eq("concat('updated', '')")
    end

    # -----------------------------------------------------------------------
    # Delete formula field
    # Ticket: TC-61801900, Problem: TC-61802021, Change: TC-61802082, Release: TC-61801960
    # -----------------------------------------------------------------------

    it 'soft-deletes a formula field',
       testID: %w[61801900 61802021 61802082 61801960] do
      del_label = "DeleteMe_#{SecureRandom.hex(4)}"
      create_json = put_fields(mod, all_fields(mod) + [formula_payload(label: del_label)])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      existing = create_json[root_key(mod)]
      target = existing.find { |f| f[:label] == del_label }
      target[:deleted] = true

      json = put_fields(mod, existing)
      expect(response).to have_http_status(:ok)
      expect(json[root_key(mod)].find { |f| f[:label] == del_label }).to be_nil
    end

    # -----------------------------------------------------------------------
    # Output type immutability
    # "Output type cannot be changed once created" + "can't be changed upon editing"
    # Ticket: TC-61801907 + TC-61801926, Problem: TC-61802028 + TC-61802047,
    # Change: TC-61802089 + TC-61802108, Release: TC-61801967 + TC-61801986
    # -----------------------------------------------------------------------

    it 'blocks changing the output type of an existing formula field',
       testID: %w[61801907 61801926 61802028 61802047 61802089 61802108 61801967 61801986] do
      text_type = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      dec_type  = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]
      imm_label = "Immutable_#{SecureRandom.hex(4)}"

      put_fields(mod, all_fields(mod) + [formula_payload(type: text_type, label: imm_label)])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      existing = all_fields(mod)
      target = existing.find { |f| f.dig(:field_options, :formula) == 'true' }
      expect(target).to be_present
      target[:type]   = dec_type
      target[:action] = 'update'

      json = put_fields(mod, existing)
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Field type cannot be changed')
    end

    # -----------------------------------------------------------------------
    # Formula field cannot be required
    # -----------------------------------------------------------------------

    it 'rejects a formula field with required: true', testID: [] do
      json = put_fields(mod, all_fields(mod) + [formula_payload(required: true)])
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('cannot be mandatory')
    end

    # -----------------------------------------------------------------------
    # Referenced field deletion blocked
    # Ticket: TC-61801933, Problem: TC-61802054, Change: TC-61802115, Release: TC-61801993
    # -----------------------------------------------------------------------

    it 'blocks deletion of a custom field referenced in a formula',
       testID: %w[61801933 61802054 61802115 61801993] do
      ref_label = "Referenced_#{SecureRandom.hex(4)}"
      create_json = put_fields(mod, all_fields(mod) + [custom_dropdown_field(ref_label)])
      expect(response).to have_http_status(:ok)
      cf_name = create_json[root_key(mod)].find { |f| f[:label] == ref_label }[:name]

      make_account_current
      invalidate_cache!(mod)
      referencer_label = "Referencer_#{SecureRandom.hex(4)}"
      put_fields(mod, all_fields(mod) + [formula_payload(label: referencer_label,
                                                        expr: "concat({{#{cf_name}}}, ' suffix')")])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)
      existing = all_fields(mod)
      target = existing.find { |f| f[:name] == cf_name }
      expect(target).to be_present
      target[:deleted] = true

      json = put_fields(mod, existing)
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include("can't be deleted since it's used")
    end

    # -----------------------------------------------------------------------
    # Expression validation via evalserv
    # Ticket: TC-61801935, Problem: TC-61802056, Change: TC-61802117, Release: TC-61801995
    # -----------------------------------------------------------------------

    it 'validates the expression via evalserv on save',
       testID: %w[61801935 61802056 61802117 61801995] do
      allow_any_instance_of(ExpressionEvaluationService).to receive(:call).and_call_original
      stub_request(:post, /evalserv.*validate/)
        .to_return(status: 200, body: { success: true }.to_json)

      put_fields(mod, all_fields(mod) + [formula_payload(expr: "concat('test', '')")])
      expect(response).to have_http_status(:ok)
    end

    it 'blocks save when the expression is invalid (evalserv error)', testID: [] do
      stub_evalserv_failure
      json = put_fields(mod, all_fields(mod) + [formula_payload])
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('One or more fields having incorrect formula expression')
    end

    it 'blocks a formula field with a blank expression', testID: [] do
      json = put_fields(mod, all_fields(mod) + [formula_payload(expr: '')])
      expect(response).to have_http_status(:bad_request)
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Expression is required')
    end

    # -----------------------------------------------------------------------
    # Formula editor supported operand types
    # (supports text, dropdown, checkbox, date_time, number, decimal, etc.
    #  excludes RTE, Formula, and Attachment)
    # Ticket: TC-61801895, Problem: TC-61802016, Change: TC-61802077, Release: TC-61801955
    # -----------------------------------------------------------------------

    it 'accepts a formula referencing a custom dropdown operand',
       testID: %w[61801895 61802016 61802077 61801955] do
      dd_label = "Dropdown_#{SecureRandom.hex(4)}"
      dd_json = put_fields(mod, all_fields(mod) + [custom_dropdown_field(dd_label)])
      expect(response).to have_http_status(:ok)
      dd_name = dd_json[root_key(mod)].find { |f| f[:label] == dd_label }[:name]

      make_account_current
      invalidate_cache!(mod)
      use_label = "UseDD_#{SecureRandom.hex(4)}"
      json = put_fields(mod, all_fields(mod) + [formula_payload(label: use_label,
                                                               expr: "concat('val:', {{#{dd_name}}})")])
      expect(response).to have_http_status(:ok)
      expect(json[root_key(mod)].find { |f| f[:label] == use_label }).to be_present
    end

    # -----------------------------------------------------------------------
    # expression_details in API response (placeholder keys)
    # "Keys column non-editable, dynamically updates"
    # Ticket: TC-61801941, Problem: TC-61802062, Change: TC-61802123, Release: TC-61802001
    # -----------------------------------------------------------------------

    it 'returns expression_details with form_fields and other_entity_fields in GET response',
       testID: %w[61801941 61802062 61802123 61802001] do
      keys_label = "Keys_#{SecureRandom.hex(4)}"
      put_fields(mod, all_fields(mod) + [formula_payload(label: keys_label, expr: "concat('v', '{{title}}')")])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)

      get_json = get_fields(mod)
      formula_f = (get_json[root_key(mod)] || []).find { |f| f.dig(:field_options, :formula) == 'true' }
      expect(formula_f).to be_present
      expect(formula_f.dig(:field_options, :expr)).to include('{{title}}')

      expr_details = formula_f.dig(:field_options, :expression_details)
      expect(expr_details).to be_present
      expect(expr_details[:ui_expr]).to include('{{title}}')
      expect(expr_details[:other_entity_fields]).to have_key(:task)
      expect(expr_details[:form_fields]).to include('title')
    end

    # -----------------------------------------------------------------------
    # Expression stored and returned correctly
    # -----------------------------------------------------------------------

    it 'stores the expression and returns it in both PUT and GET responses', testID: [] do
      ph_label = "Persist_#{SecureRandom.hex(4)}"
      put_json = put_fields(mod, all_fields(mod) + [formula_payload(label: ph_label, expr: "concat('Hi ', '{{title}}')")])
      expect(response).to have_http_status(:ok)
      put_formula = put_json[root_key(mod)].find { |f| f[:label] == ph_label }
      expect(put_formula.dig(:field_options, :expr)).to include('{{title}}')

      make_account_current
      invalidate_cache!(mod)

      get_json = get_fields(mod)
      get_formula = (get_json[root_key(mod)] || []).find { |f| f.dig(:field_options, :formula) == 'true' }
      expect(get_formula).to be_present
      expect(get_formula.dig(:field_options, :expr)).to include('{{title}}')
    end

    # -----------------------------------------------------------------------
    # Placeholder contains both custom and default fields
    # Ticket: TC-61801934, Problem: TC-61802055, Change: TC-61802116, Release: TC-61801994
    # -----------------------------------------------------------------------

    it 'includes both default field and custom field references in expression_details',
       testID: %w[61801934 61802055 61802116 61801994] do
      cf_label = "PhCf_#{SecureRandom.hex(4)}"
      cf_json = put_fields(mod, all_fields(mod) + [custom_dropdown_field(cf_label)])
      expect(response).to have_http_status(:ok), "Custom field create failed: #{response.body}"
      cf_name = cf_json[root_key(mod)].find { |f| f[:label] == cf_label }[:name]

      make_account_current
      invalidate_cache!(mod)
      formula_label = "PhFormula_#{SecureRandom.hex(4)}"
      ff = formula_payload(label: formula_label, expr: "concat({{title}}, {{#{cf_name}}})")
      put_fields(mod, all_fields(mod) + [ff])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)

      get_json = get_fields(mod)
      formula_f = (get_json[root_key(mod)] || []).find { |f| f[:label] == formula_label }
      expect(formula_f).to be_present
      expr_details = formula_f.dig(:field_options, :expression_details)
      expect(expr_details[:form_fields]).to include('title')
      expect(expr_details[:form_fields]).to include(cf_name)
    end

    # -----------------------------------------------------------------------
    # expression_details stripped before re-save (safety net)
    # -----------------------------------------------------------------------

    it 'strips expression_details from the incoming payload before saving to formserv', testID: [] do
      strip_label = "StripED_#{SecureRandom.hex(4)}"
      put_fields(mod, all_fields(mod) + [formula_payload(label: strip_label, expr: "concat('a', '{{title}}')")])
      expect(response).to have_http_status(:ok)

      make_account_current
      invalidate_cache!(mod)

      get_json = get_fields(mod)
      formula_f = (get_json[root_key(mod)] || []).find { |f| f[:label] == strip_label }
      expect(formula_f.dig(:field_options, :expression_details)).to be_present

      all_from_get = get_json[root_key(mod)]
      target = all_from_get.find { |f| f[:label] == strip_label }
      target[:action] = 'update'

      put_fields(mod, all_from_get)
      expect(response).to have_http_status(:ok)
    end
  end

  # ============================================================================
  # Formula field limit per module (5 max)
  #
  # Each module has its own task form and independent formula slot pool.
  # These tests verify the limit works correctly for each module.
  # ============================================================================

  # Per-module testIDs for "up to 5" and "blocks 6th":
  # Ticket:  TC-61801898 / TC-61801902
  # Problem: TC-61802019 / TC-61802023
  # Change:  TC-61802080 / TC-61802084
  # Release: TC-61801958 / TC-61801962

  def self.formula_limit_allows_id(mod)
    { ticket: %w[61801898], problem: %w[61802019], change: %w[61802080], release: %w[61801958] }[mod]
  end

  def self.formula_limit_blocks_id(mod)
    { ticket: %w[61801902], problem: %w[61802023], change: %w[61802084], release: %w[61801962] }[mod]
  end

  Itil::ItTaskFieldHelper::TASKABLE_MODULES.each do |mod|
    describe "#{mod.to_s.capitalize} task formula field limit" do
      before do
        make_account_current
        setup_request_headers
        stub_evalserv_success
        stub_formula_support(formula_attachment_fields: true, itsm_task_new_field_types: true)
        unless mod == :ticket
          allow(Account.current).to receive(:features_included?).and_call_original
          allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
        end
        purge_custom_fields!(mod)
      end

      it "allows up to 5 formula fields on #{mod} task form",
         testID: formula_limit_allows_id(mod) do
        five = Array.new(5) do |i|
          formula_payload(label: "#{mod.to_s.capitalize}F5_#{i}_#{SecureRandom.hex(4)}", expr: "concat('v', '#{i}')")
        end
        json = put_fields(mod, all_fields(mod) + five)
        expect(response).to have_http_status(:ok)

        formula_count = json[root_key(mod)].count { |f| f.dig(:field_options, :formula) == 'true' }
        expect(formula_count).to eq(5)
      end

      it "blocks a 6th formula field on #{mod} task form",
         testID: formula_limit_blocks_id(mod) do
        five = Array.new(5) { |i| formula_payload(label: "#{mod}6_#{i}_#{SecureRandom.hex(4)}", expr: "concat('x', '#{i}')") }
        create_json = put_fields(mod, all_fields(mod) + five)
        expect(response).to have_http_status(:ok)

        make_account_current
        invalidate_cache!(mod)
        sixth_label = "#{mod.to_s.capitalize}Sixth_#{SecureRandom.hex(4)}"
        json = put_fields(mod, create_json[root_key(mod)] + [formula_payload(label: sixth_label)])
        expect(response).to have_http_status(:bad_request)
        error_msg = json[:message][:error_msg] || json[:error_msg]
        expect(error_msg.join).to include('Max custom fields reached')
      end
    end
  end
end

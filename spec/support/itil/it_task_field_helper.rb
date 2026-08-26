# frozen_string_literal: true

# Helper module for ITIL Task Form Field integration tests.
# Provides common accessors for task form, fields, API paths, root keys,
# field payload builders, cache management, and feature flag helpers
# shared across formula, RTE, attachment, and CRUD task field specs.
module Itil
  module ItTaskFieldHelper
    TASKABLE_MODULES = %i[ticket change problem release].freeze

    # ─── Account ──────────────────────────────────────────────────────────

    def ensure_account
      make_account_current unless Account.current
    end

    # ─── Form accessors ──────────────────────────────────────────────────

    ATTACHMENT_FIELD_TYPE = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]

    def random_task_module
      TASKABLE_MODULES.sample
    end

    def task_form(mod)
      Account.current.send("#{mod}_task_form")
    end

    def task_fields_json(mod)
      form = task_form(mod)
      form.reload
      form.instance_variable_set(:@fields, nil) if form.instance_variable_defined?(:@fields)
      Itil::ItTaskFormFieldBlueprint.render_as_hash(form.active_fields, view: :private_api)
    end

    def task_field_update_path(mod)
      "/api/_/#{mod}_task_fields"
    end

    def task_field_root_key(mod)
      "#{mod}_task_fields"
    end

    # Build attachment field options following construct_field_opts pattern
    def build_attachment_field_opts(opts = {})
      {
        default: false,
        position: opts[:position] || 1,
        deleted: opts[:deleted] || false,
        required: opts[:required] || false,
        label: opts[:label] || "Attachment_#{SecureRandom.hex(4)}",
        placeholder: opts[:placeholder] || '',
        type: ATTACHMENT_FIELD_TYPE,
        choices: [],
        fields: [],
        field_options: {
          required_for_create: opts[:required_for_create] || false,
          required_for_closure: opts[:required_for_closure] || false,
          max_attachment_limit: opts[:max_attachment_limit] || 3,
          allowed_file_types: opts[:allowed_file_types] || '[]'
        },
        custom: true
      }
    end

    # Build custom field hash in the format expected by the API
    def get_task_attachment_field(mod, opts = {})
      {
        "#{mod}_task_field" => [build_attachment_field_opts(opts)].to_json
      }
    end

    def task_attachment_type
      Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
    end

    def task_attachment_field_limit
      Itil::ItTaskFormField::ATTACHMENT_FIELD_LIMIT
    end

    def task_field_param_key(mod)
      "#{mod}_task_field"
    end

    def reset_task_form(mod)
      form = task_form(mod)
      form.destroy if form.present?
      form_name = "#{mod.to_s.titleize} Task Form"
      Account.current.send("build_#{mod}_task_form", name: form_name, fields: FormService::ItTaskFields.get_default_fields).save!
      Account.current.reload
      Account.current.clear_task_fields_from_cache(mod)
    end

    # ─── Cache & cleanup ─────────────────────────────────────────────────

    def invalidate_cache!(task_mod = nil)
      task_mod ||= mod
      ensure_account
      form = task_form(task_mod)
      form.instance_variable_set(:@fields, nil)
      form.instance_variable_set(:@flat_fields, nil)
      form.instance_variable_set(:@flat_fields_by_id, nil)
      form.send(:clear_form_cache)
      Account.current.clear_task_fields_from_cache(task_mod)
      Account.current.reload
    end

    def purge_custom_fields!(task_mod = nil)
      task_mod ||= mod
      ensure_account
      form = task_form(task_mod)
      sid = form.service_form_id
      return if sid.blank?

      path = Rails.root.join("spec/fixtures/files/temp_formserv_#{sid}.json")
      return unless File.exist?(path)

      data = JSON.parse(File.read(path))
      data['fields']&.reject! { |f| f['custom'] == true || f['custom'] == 'true' }
      File.write(path, data.to_json)
      invalidate_cache!(task_mod)
    end

    # ─── Field payload builders ──────────────────────────────────────────

    def formula_payload(label: "Formula #{SecureRandom.hex(4)}", expr: "concat('Hello ', '{{title}}')",
                        type: nil, position: 99, date_only: nil, help_text: nil, required: false)
      type ||= Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      opts = { formula: 'true', expr: expr }
      opts[:date_only] = 'true' if date_only
      opts[:help_text] = help_text if help_text
      { label: label, type: type, required: required, placeholder: '', position: position,
        field_options: opts, custom: true, visible: true }
    end

    def text_payload(label, position: 10)
      custom_field_payload(label, :custom_text, position: position)
    end

    def number_payload(label, position: 10)
      custom_field_payload(label, :custom_big_number, position: position)
    end

    def decimal_payload(label, position: 10)
      custom_field_payload(label, :custom_decimal, position: position)
    end

    def custom_field_payload(label, type_token, position: 10)
      { label: label, type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[type_token],
        required: false, placeholder: '', position: position,
        field_options: {}, choices: [], fields: [], custom: true, visible: true, default: false }
    end

    # ─── RTE field builders ──────────────────────────────────────────────

    def rte_field_type
      Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
    end

    def build_rte_field(position:, label: nil, name: nil, deleted: false)
      {
        label: label || "RTE #{position}",
        name: name || "gf_rte_#{position}",
        position: position,
        type: rte_field_type,
        field_options: {},
        default: false,
        deleted: deleted,
        required: false,
        placeholder: '',
        choices: [],
        fields: [],
        custom: true,
        visible: true
      }
    end

    def build_payload_with_rte_fields(mod, rte_count, label: nil, name_prefix: nil)
      base = task_fields_json(mod).map(&:deep_dup).reject { |f| (f['type'] || f[:type]).to_s == rte_field_type.to_s }
      start_pos = base.size
      rte_count.times do |i|
        opts = { position: start_pos + i }
        opts[:label] = label if label
        opts[:name] = name_prefix ? "#{name_prefix}_#{i}" : "gf_rte_#{i}_#{mod}"
        opts[:name] = name_prefix if name_prefix && rte_count == 1
        base << build_rte_field(**opts)
      end
      base
    end

    # ─── Formula field accessors ─────────────────────────────────────────

    def formula_fields(task_mod = nil)
      task_mod ||= mod
      ensure_account
      task_form(task_mod).custom_fields.select(&:formula_field?)
    end

    def cf_key(field)
      field.name.sub(/^cf_/, '')
    end

    # ─── Feature flag stubs ──────────────────────────────────────────────

    def stub_formula_support(formula_attachment_fields: true, itsm_task_new_field_types: true)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?)
        .with(:formula_attachment_fields).and_return(formula_attachment_fields)
      allow_any_instance_of(Account).to receive(:itsm_task_new_field_types?)
        .and_return(itsm_task_new_field_types)
    end
  end
end

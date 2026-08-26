# frozen_string_literal: true

module Itil
  # Task-specific overrides for Formserv::Formula::FieldMethods.
  module TaskFormulaFieldMethods
    extend ActiveSupport::Concern

    # Task formula column prefixes follow the "gf_formula_<type>_" convention.
    TASK_FORMULA_PREFIXES = {
      'text'      => 'gf_formula_str_',
      'decimal'   => 'gf_formula_dec_',
      'number'    => 'gf_formula_num_',
      'boolean'   => 'gf_formula_bool_',
      'date'      => 'gf_formula_date_',
      'date_time' => 'gf_formula_date_time_'
    }.freeze

    # Matches the trailing zero-padded slot number in task formula column names.
    # Example: "gf_formula_str_01" → captures "01"
    TASK_FORMULA_COLUMN_SLOT_REGEX = /(\d+)$/.freeze

    # rubocop:disable Naming/PredicateName, Cop/CopDisableFinder
    def has_section?
      false
    end
    # rubocop:enable Naming/PredicateName, Cop/CopDisableFinder

    # Override Formserv::Formula::FieldMethods#formula_prefixes_mapping
    def formula_prefixes_mapping
      TASK_FORMULA_PREFIXES
    end

    # Override Formserv::Formula::FieldMethods#generate_formula_column_name.
    # Task format: prefix + zero-padded slot, e.g. "gf_formula_str_01".
    def generate_formula_column_name(prefix, slot_number)
      "#{prefix}#{format('%02d', slot_number)}"
    end

    # Override Formserv::Formula::FieldMethods#formula_column_slot_regex.
    # Used by analyze_formula_fields to extract the occupied slot number from an
    # existing column name so the next available slot can be assigned.
    def formula_column_slot_regex
      TASK_FORMULA_COLUMN_SLOT_REGEX
    end

    # Override Formserv::Formula::FieldMethods#formula_default_operands.
    # Task form exposes task-domain fields (title, due_date, …)
    def formula_default_operands
      self.class::DEFAULT_FORMULA_OPERANDS
    end

    # Override Formserv::Formula::FieldMethods#formula_entity_key.
    # Catalog uses :item, task uses :task.
    def formula_entity_key
      :task
    end

    # Override Formserv::Formula::FieldMethods#process_formula_operands.
    # Task has no support_v2 (strip) mode and no dependent/section fields.
    # All operands — default (title, due_date, …) and custom (cf_*) — are
    # form fields, so they all go into form_fields. other_entity_fields stays empty.
    # The expression is returned as-is (no cf_ stripping, no account_id suffixing).
    def process_formula_operands(expression, operands, strip: true)
      [expression.dup, [], operands.dup]
    end
  end
end

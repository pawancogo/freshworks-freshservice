# frozen_string_literal: true
module Problem
  module ProblemFilterConstants
    include Itil::ItilFilterConstants
    extend self

    def custom_fields_tables_scope_map
      {
        'lf_bigint' => 'itil_problem_additional_data.',
        'string_pr' => 'itil_problem_cust_fields.',
        'datetime_pr' => 'itil_problem_cust_fields.',
        'gf' => 'itil_problem_additional_data.',
      }
    end

    def problem_conditional_fields
      @problem_conditional_fields ||= %w(known_error).freeze
    end

    def default_conditional_fields
      @default_conditional_fields ||= problem_conditional_fields + itil_conditional_fields
    end

    def custom_conditional_field_types
      @custom_conditional_field_types ||= itil_conditional_field_types
    end
  end
end

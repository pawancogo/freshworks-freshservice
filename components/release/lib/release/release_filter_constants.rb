# frozen_string_literal: true
module Release
  module ReleaseFilterConstants
    include Itil::ItilFilterConstants
    extend self

    def custom_fields_tables_scope_map
      {
        'lf_bigint' => 'itil_release_additional_data.',
        'string_re' => 'itil_release_cust_fields.',
        'datetime_re' => 'itil_release_cust_fields.',
        'gf' => 'itil_release_additional_data.',
      }
    end

    def release_conditional_fields
      @release_conditional_fields ||= %w(release_type).freeze
    end

    def default_conditional_fields
      @default_conditional_fields ||= release_conditional_fields + itil_conditional_fields
    end

    def custom_conditional_field_types
      @custom_conditional_field_types ||= itil_conditional_field_types
    end
  end
end

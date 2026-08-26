module LookupFields::LegacyConstants
  extend ActiveSupport::Concern

  def self.included(base)

    assign_legacy_constants(base) if base.const_defined?(:LEGACY_FIELD_TYPES)
    assign_required_constants(base) if base.const_defined?(:CUSTOM_DB_COLUMNS)
  end

  def self.assign_legacy_constants(base)
    lookup_field_types = [[:custom_lookup_bigint, :lf_bigint, 501], [:custom_multi_lookup, :lf_bigint, 502]]

    formserv_legacy_field_types = Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.dup

    lookup_field_types.each do |lookup_field|
      formserv_legacy_field_types.push(lookup_field)
    end

    legacy_field_type_keys_by_token = Hash[*formserv_legacy_field_types.map do |i|
      [i[0], i[2]]
    end.flatten]

    legacy_field_type_tokens_by_key = Hash[*formserv_legacy_field_types.map do |i|
      [i[2], i[0]]
    end.flatten]

    base.send(:remove_const, :LEGACY_FIELD_TYPES)
    base.send(:remove_const, :LEGACY_FIELD_TYPE_TOKENS_BY_KEY)
    base.send(:remove_const, :LEGACY_FIELD_TYPE_KEYS_BY_TOKEN)

    base.const_set(:LEGACY_FIELD_TYPES, formserv_legacy_field_types)
    base.const_set(:LEGACY_FIELD_TYPE_TOKENS_BY_KEY, legacy_field_type_tokens_by_key)
    base.const_set(:LEGACY_FIELD_TYPE_KEYS_BY_TOKEN, legacy_field_type_keys_by_token)
  end

  def self.assign_required_constants(base)
    column_names_by_field_type = base.const_get(:CUSTOM_COLUMN_NAMES_PREFIX_BY_FIELD_TYPE_KEY)
    lookup_hash = {}
    lookup_hash[501] = "lf_bigint_"
    column_names_by_field_type.merge!(lookup_hash)

    column_names_for_lookup_fields = assign_required_columns_for_lookup(base)
    generated_colum_names = base.const_get(:CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY)
    lookup_hash[501] = column_names_for_lookup_fields
    generated_colum_names.merge!(lookup_hash)

    base.send(:remove_const, :CUSTOM_COLUMN_NAMES_PREFIX_BY_FIELD_TYPE_KEY)
    base.send(:remove_const, :CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY)

    base.const_set(:CUSTOM_COLUMN_NAMES_PREFIX_BY_FIELD_TYPE_KEY, column_names_by_field_type)
    base.const_set(:CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY, generated_colum_names)
  end

  def self.assign_required_columns_for_lookup(base)
    custom_db_columns = base.const_get(:CUSTOM_DB_COLUMNS)
    column_limit = custom_db_columns[:lf_bigint][:column_limits]
    (1...column_limit + 1).map do |n|
      "lf_bigint_#{format('%02d', n)}"
    end
  end

end

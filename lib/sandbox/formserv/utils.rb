module Sandbox::Formserv::Utils

  require 'hashdiff'
  include Sandbox::Constants

  def convert_values_to_strings(data, class_name)
    STRINGYFY_COLUMNS[class_name].each do |column_name|
      data[column_name] = data[column_name].to_s
    end
  end

  def stringify_doc_field_placeholders(data)
    data[:configs][:doc_field_mapping]&.stringify_keys! if data[:configs].present?
  end

  def convert_safebuffer_to_string_values(data, class_name)
    SAFEBUFFER_COLUMNS[class_name].each do |column|
      data[:fields].each do |field|
        field[column] = "#{field[column]}" if field.key?(column)
        if field.dig(:field_options,:dependent).to_s.to_bool
          safe_buffer_to_string_column_dependent_field(field,column)
        end
        if field.dig(:field_options,:isSection)
          safe_buffer_to_string_column_section_field(field,column)
        end
      end
    end
  end

  def filter_field_and_choices_columns(data)
    FORMSERV_FILTER_COLUMNS.each { |key| data.delete(key) }

    FORMSERV_FIELD_LEVEL_FILTER_COLUMNS.each do |column|
      data[:fields].each do |field| 
        field.delete(column)
        if field.dig(:field_options,:dependent).to_s.to_bool
          remove_column_dependent_field(field,column)
        end
        if field[:choices].present?
          filter_choice_column(field[:choices])
        end
        if field.dig(:field_options,:isSection)
          remove_column_section_field(field,column)
        end
      end
    end
  end

  def remove_column_dependent_field(dependent_field,removable_column)
    dependent_field.delete(removable_column)
    filter_choice_column(dependent_field[:choices]) if dependent_field[:choices].present?
    return if dependent_field[:fields].blank?
    internal_field = dependent_field[:fields][0]
    remove_column_dependent_field(internal_field,removable_column)
  end

  def remove_column_section_field(section_field,removable_column)
    return if section_field[:fields].blank?
    section_field["fields"].each do |field|
      field.delete(removable_column)
      if field.dig(:field_options,:dependent).to_s.to_bool
        remove_column_dependent_field(field,removable_column)
      end
      if field[:choices].present?
        filter_choice_column(field[:choices])
      end
    end
  end

  def filter_choice_column(field_choices)
    field_choices.each do |choice|
      choice.delete_if  { |key,value| FORMSERV_FIELD_CHOICES_FILTER_COLUMNS.include?(key) }
    end
  end

  def safe_buffer_to_string_column_dependent_field(dependent_field,safe_buffer_column)
    dependent_field[safe_buffer_column] = "#{dependent_field[safe_buffer_column]}" if dependent_field.key?(safe_buffer_column)
    return if dependent_field["fields"].blank?
    internal_field = dependent_field["fields"][0]
    safe_buffer_to_string_column_dependent_field(internal_field,safe_buffer_column)
  end

  def safe_buffer_to_string_column_section_field(section_field,safe_buffer_column)
    return if section_field["fields"].blank?
    section_field["fields"].each do |field|
      if field.dig(:field_options,:dependent).to_s.to_bool
        safe_buffer_to_string_column_dependent_field(field,safe_buffer_column)
      else
        field[safe_buffer_column] = "#{field[safe_buffer_column]}" if field.key?(safe_buffer_column)
      end
    end
  end

  def generate_diff_hash(source_hash, target_hash)
    hash_diff = Hashdiff.diff(source_hash, target_hash)
    hash_diff.each_with_object({}) do |data,hash|
      hash[data[1]] = [data[2],data[3]]
    end
  end

  def compare_fields(prod_fields, sandbox_fields, ancestor_fields)
    decorated_diff = {}
    # make a map out of ids to compare modified fields.
    # also id map can you used to identify added and removed fields.
    prod_fields = prod_fields.each_with_object({}) { |field,hash| hash[field[:id]] = field }
    sandbox_fields = sandbox_fields.each_with_object({}) { |field,hash| hash[field[:id]] = field }
    ancestor_fields = ancestor_fields.each_with_object({}) { |field,hash| hash[field[:id]] = field }
    # check exisiting fields
    field_ids_in_both_accounts = prod_fields.keys & sandbox_fields.keys
    decorated_diff.merge!(compare_common_fields(prod_fields, sandbox_fields, ancestor_fields, field_ids_in_both_accounts)) if field_ids_in_both_accounts.present?

    # check for newly added fields.
    new_field_ids = sandbox_fields.keys - ancestor_fields.keys
    decorated_diff[OPERATION_ADDED] = get_field_names(new_field_ids, sandbox_fields) if new_field_ids.present?

    # check for deleted fields.
    deleted_field_ids = ancestor_fields.keys - sandbox_fields.keys
    deleted_fields = filter_deleted_fields(deleted_field_ids, prod_fields.values, ancestor_fields.values)
    decorated_diff[OPERATION_DELETED] = deleted_fields.map { |field| field[:label] } if deleted_fields.present?

    decorated_diff
  end


  def compare_common_fields(prod_fields, sandbox_fields, ancestor_fields, field_ids_in_both_accounts)
    return fast_compare_common_fields(prod_fields, sandbox_fields, ancestor_fields, field_ids_in_both_accounts) if Account.current.diff_without_lcs?

    decorated_diff = {}
    # need to be part of flag cleanup
    valid_field_options = VALID_FIELD_OPTIONS.dup
    valid_field_options.push(:displayed_to_requester, :requester_can_edit)
    field_ids_in_both_accounts.each do |field_id|
      prod_to_ancestor_diff_data = Hashdiff.diff(ancestor_fields[field_id],prod_fields[field_id])
      sandbox_to_ancestor_diff_data = Hashdiff.diff(ancestor_fields[field_id],sandbox_fields[field_id])
      if sandbox_to_ancestor_diff_data.present?
        sandbox_modified_keys = sandbox_to_ancestor_diff_data.map { |k| k[1] }
        if prod_to_ancestor_diff_data.present?
          prod_modified_keys = prod_to_ancestor_diff_data.map { |k| k[1] }
          operation = (prod_modified_keys & sandbox_modified_keys).present? ? OPERATION_CONFLICT : OPERATION_MODIFIED
        else
          operation = OPERATION_MODIFIED
        end
        operation = transform_git_op(operation)
        decorated_diff[operation] ||= []
        prod_field = prod_fields[field_id]
        sandbox_field = sandbox_fields[field_id]
        is_section = sandbox_field.dig(:field_options,:isSection).present? || prod_field.dig(:field_options,:isSection).present?
        field_options_diff = Hashdiff.diff(prod_field.dig(:field_options),sandbox_field.dig(:field_options))
        field_options_readable_diff = field_options_diff.each_with_object({}) { |data,new_hash| new_hash[data[1]] = [data[2],data[3]] }
        prod_field.merge!(prod_field.delete(:field_options).slice(*valid_field_options)) if prod_field[:field_options].present?
        sandbox_field.merge!(sandbox_field.delete(:field_options).slice(*valid_field_options)) if sandbox_field[:field_options].present?
        diff_data = Hashdiff.best_diff(prod_field,sandbox_field)
        readable_diff = diff_data.each_with_object({}) { |data,new_hash| new_hash[data[1]] = [data[2],data[3]] }
        temp_readable_diff = readable_diff.clone
        if is_section
          section_key_present = false
          temp_readable_diff.each do |k, v| 
            if k.include?("dependent_ids.field")
              section_key_present = true
              readable_diff.delete(k)
              readable_diff[:section] = [false,true]
            end
          end

          unless section_key_present
            section_keys = field_options_readable_diff.keys.select { |k| k.include?("section_info") }
            readable_diff[:section] = [false,true] if section_keys.present?
          end
        end
        # remove choices changes if and just send choices modified [false,true]
        choice_keys = readable_diff.keys.select { |k| k.to_s =~ /choices/ }
        choices_diff = compare_choices(decorated_diff, prod_field: prod_field, sandbox_field: sandbox_field) if compare_at_choice_level?(prod_field) && choice_keys.present?
        if choice_keys.present?
          choice_keys.each { |key| readable_diff.delete(key) }
          readable_diff[:choices] = choices_diff.presence || [false, true]
        end
        condition_keys = field_options_readable_diff.keys.select { |k| k.to_s =~ /conditions/ }
        readable_diff[:lookup_conditions] = [false, true] if condition_keys.present?
        if sandbox_fields[field_id][:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
          if readable_diff.key?("label")
            readable_diff["description"] = readable_diff["label"]
            readable_diff.except!("label")
          end
          decorated_diff[operation] << {
          sandbox_fields[field_id][:content_name] => readable_diff
        }
        else
        decorated_diff[operation] << {
          sandbox_fields[field_id][diff_key_for_field] => readable_diff
        }
        append_to_mapper(sandbox_fields[field_id][diff_key_for_field], sandbox_fields[field_id][:label]) unless :label.eql?(diff_key_for_field)
        end
      end
    end
    decorated_diff
  end

  def compare_choices(decorated_diff, params = {})
    decorated_choices_diff = {}

    prod_choices = params[:prod_field][:choices]
    sandbox_choices = params[:sandbox_field][:choices]

    prod_choices = prod_choices.index_by { |choice| choice[:id] }
    sandbox_choices = sandbox_choices.index_by { |choice| choice[:id] }

    choices_ids_in_both_accounts = prod_choices.keys & sandbox_choices.keys
    decorated_choices_diff.merge!(compare_common_choices(prod_choices, sandbox_choices, choices_ids_in_both_accounts)) if choices_ids_in_both_accounts.present?

    # check for newly added choices.
    new_choices_ids = sandbox_choices.keys - prod_choices.keys
    decorated_choices_diff[OPERATION_ADDED] = get_choice_names(new_choices_ids, sandbox_choices) if new_choices_ids.present?

    # hard delete choices to be handled
    decorated_choices_diff
  end

  def compare_common_choices(prod_choices, sandbox_choices, choices_ids_in_both_accounts)
    decorated_choice_diff = {}
    valid_choice_options = VALID_CHOICE_OPTIONS.dup
    choices_ids_in_both_accounts.each do |choice_id|
      sandbox_to_prod_diff_data = Hashdiff.diff(prod_choices[choice_id], sandbox_choices[choice_id])
      if sandbox_to_prod_diff_data.present?
        operation = transform_git_op(OPERATION_CONFLICT)
        prod_choice = prod_choices[choice_id]
        sandbox_choice = sandbox_choices[choice_id]
        prod_choice.merge!(prod_choice.delete(:choice_options).slice(*valid_choice_options)).except!(:position) if prod_choice[:choice_options].present?
        sandbox_choice.merge!(sandbox_choice.delete(:choice_options).slice(*valid_choice_options)).except!(:position) if sandbox_choice[:choice_options].present?
        diff_data = Hashdiff.best_diff(prod_choice, sandbox_choice)
        readable_diff = diff_data.each_with_object({}) { |data, new_hash| new_hash[data[1]] = [data[2], data[3]] }
        if readable_diff.present?
          decorated_choice_diff[operation] ||= []
          decorated_choice_diff[operation] << {
            sandbox_choices[choice_id][diff_key_for_choice].to_sym => readable_diff
          }
        end
      end
    end
    decorated_choice_diff
  end

  def diff_key_for_choice
    :value
  end

  def diff_key_for_field
    :label
  end

  def append_to_mapper(key, value)
    @mapper_data[field_mapper_key] ||= {}
    @mapper_data[field_mapper_key][key] = value
  end

  def field_mapper_key
    raise NotImplementedError, %(#{self.class} must define field_mapper_key)
  end

  def transform_git_op(operation)
    return operation unless Account.current.v2_prod?
    (operation === OPERATION_MODIFIED) ? OPERATION_CONFLICT : operation
  end

  def fast_compare_common_fields(prod_fields, sandbox_fields, ancestor_fields, field_ids_in_both_accounts)
    decorated_diff = {}

    field_ids_in_both_accounts.each do |field_id|
      prod_field = prod_fields[field_id]
      sandbox_field = sandbox_fields[field_id]
      ancestor_field = ancestor_fields[field_id]

      field_diff_data = field_and_choices_diff_data(prod_field, sandbox_field, ancestor_field)

      if field_diff_data[:sandbox_to_ancestor].present? || field_diff_data[:sandbox_to_ancestor_choice].present?
        operation = common_field_operation(field_diff_data)
        operation = transform_git_op(operation)
        decorated_diff[operation] ||= []

        is_section = sandbox_field.dig(:field_options, :isSection).present? || prod_field.dig(:field_options, :isSection).present?
        field_options_readable_diff = compare_common_field_options(prod_field, sandbox_field)

        diff_data = Hashdiff.best_diff(field_without_choices(prod_field.deep_dup), field_without_choices(sandbox_field.deep_dup))
        readable_diff = diff_data.each_with_object({}) { |data, new_hash| new_hash[data[1]] = [data[2], data[3]] }

        compare_common_section_field(is_section, readable_diff, field_options_readable_diff)

        readable_diff[:choices] = [false, true] if field_diff_data[:sandbox_to_prod_choice].present?

        condition_keys = field_options_readable_diff.keys.select { |k| k.to_s =~ /conditions/ }
        readable_diff[:lookup_conditions] = [false, true] if condition_keys.present?

        compare_common_content_field(sandbox_field, readable_diff, decorated_diff, operation)
      end
    end

    decorated_diff
  end

  def common_field_operation(field_diff_data)
    sandbox_modified_keys = field_diff_data[:sandbox_to_ancestor].map { |k| k[1] }
    sandbox_modified_keys.concat(field_diff_data[:sandbox_to_ancestor_choice])

    if field_diff_data[:prod_to_ancestor].present? || field_diff_data[:prod_to_ancestor_choice].present?
      prod_modified_keys = field_diff_data[:prod_to_ancestor].map { |k| k[1] }
      prod_modified_keys.concat(field_diff_data[:prod_to_ancestor_choice])

      (prod_modified_keys & sandbox_modified_keys).present? ? OPERATION_CONFLICT : OPERATION_MODIFIED
    else
      OPERATION_MODIFIED
    end
  end

  def compare_common_section_field(is_section, readable_diff, field_options_readable_diff)
    return unless is_section

    section_key_present = false
    readable_diff.clone.each do |k, _v|
      if k.include?('dependent_ids.field')
        section_key_present = true
        readable_diff.delete(k)
        readable_diff[:section] = [false, true]
      end
    end

    return if section_key_present

    section_keys = field_options_readable_diff.keys.select { |k| k.include?('section_info') }
    readable_diff[:section] = [false, true] if section_keys.present?
  end

  def compare_common_content_field(sandbox_field, readable_diff, decorated_diff, operation)
    if sandbox_field[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      if readable_diff.key?('label')
        readable_diff['description'] = readable_diff['label']
        readable_diff.except!('label')
      end
      decorated_diff[operation] << {sandbox_field[:content_name] => readable_diff}
    else
      decorated_diff[operation] << {sandbox_field[:label] => readable_diff}
    end
  end

  def compare_common_field_options(prod_field, sandbox_field)
    # need to be part of flag cleanup
    valid_field_options = VALID_FIELD_OPTIONS.dup
    valid_field_options.push(:displayed_to_requester, :requester_can_edit)
    field_options_diff = Hashdiff.diff(prod_field[:field_options], sandbox_field[:field_options])
    field_options_readable_diff = field_options_diff.each_with_object({}) { |data, new_hash| new_hash[data[1]] = [data[2], data[3]] }

    prod_field.merge!(prod_field.delete(:field_options).slice(*valid_field_options)) if prod_field[:field_options].present?
    sandbox_field.merge!(sandbox_field.delete(:field_options).slice(*valid_field_options)) if sandbox_field[:field_options].present?

    field_options_readable_diff
  end

  def get_choice_names(choice_ids, choices)
    choice_map = choices.to_h
    choice_ids.map { |id| choice_map[id].dig(:value) }
  end

  def get_field_names(field_ids, fields)
    added_field_names = []
    fields.each do |field|
      if field_ids.include?(field.first)
        if field[1][:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
          added_field_names << field[1].dig(:field_options, :content_name)
        else
          added_field_names << field[1][:label]
        end
      end
    end
    added_field_names
  end

  def filter_field_keys(fields, class_as_symbol)
    fields.each do |field|
      field.delete_if { |key,value| key.in?(DECORATOR_FORMSERV_FIELDS_FILTER_COLUMNS[class_as_symbol]) }
      if field[:choices].present?
        field[:choices].delete_if { |key, _value|  key.in?(decorator_formserv_choice_level_filter_columns(field)) }
      end
    end
    fields
  end

  def same_schema_property_modified?(prod_data, sandbox_data, ancestor_data)
    prod_schema_data = prod_data.except(:fields)
    sandbox_schema_data = sandbox_data.except(:fields)
    ancestor_schema_data = ancestor_data.except(:fields)

    prod_to_ancestor_diff_data = Hashdiff.diff(ancestor_schema_data, prod_schema_data)
    sandbox_to_ancestor_diff_data = Hashdiff.diff(ancestor_schema_data, sandbox_schema_data)
    sandbot_to_prod_diff_data = Hashdiff.diff(prod_schema_data, sandbox_schema_data)

    if prod_to_ancestor_diff_data && sandbox_to_ancestor_diff_data
      position_field = ["position"]
      modified_fields_in_prod = prod_to_ancestor_diff_data.map { |k| k[1] } - position_field
      modified_fields_in_sandbox = sandbox_to_ancestor_diff_data.map { |k| k[1] } - position_field
      field_values_modified = sandbot_to_prod_diff_data.map { |k| k[1] } - position_field
      return (field_values_modified & (modified_fields_in_prod & modified_fields_in_sandbox) ).present?
    end
    false
  end

  # can be removed after 6 months. #temp_code_for_choice_id
  def filter_choices_keys(fields, class_as_symbol)
    fields.each do |field|
      field.except!(*DECORATOR_FORMSERV_FIELDS_FILTER_COLUMNS[class_as_symbol])
      field[:choices].each { |choice| choice.except!(*DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS) }
      filter_choices_keys(field[:fields], class_as_symbol)
    end
  end

  def filter_deleted_fields(deleted_field_ids, prod_fields, ancestor_fields)
    deleted_fields = []
    deleted_field_ids.each do |deleted_field_id|
      prod_field = prod_fields.detect { |field| ( field[:id] || field["id"] ).eql?(deleted_field_id) }
      ancestor_field = ancestor_fields.detect { |field| ( field[:id] || field["id"] ).eql?(deleted_field_id) }
      if prod_field && ancestor_field
        prod_to_ancestor_diff_data = Hashdiff.diff(ancestor_field, prod_field.deep_symbolize_keys!, use_lcs: !Account.current.diff_without_lcs?)
        if prod_to_ancestor_diff_data.blank?
          deleted_fields << ancestor_field
        end
      else
        deleted_fields << ancestor_field
      end
    end
    deleted_fields
  end

  def validate_field_limit(diff_details, table_association)
    limit_exceeded_field_names = []
    ancestor_fields = diff_details[:ancestor_data][:fields].select { |field| field[:custom].eql?(true) }
    sandbox_fields = diff_details[:sandbox_data][:fields].select { |field| field[:custom].eql?(true) }
    prod_fields = diff_details[:prod_data][:fields].select { |field| field[:custom].eql?(true) }

    has_additional_fields = validate_if_additional_fields_present?(sandbox_fields)

    # take max fields count.
    custom_db_columns = table_association.constantize.const_get(:CUSTOM_DB_COLUMNS)
    max_field_count_map = custom_db_columns.values.each_with_object({}) { |column_map, new_hash| new_hash[column_map[:column_name]] = column_map[:column_limits] }
    if has_additional_fields
      cust_additional_columns = table_association.constantize.const_get(:CUSTOM_ADDITIONAL_DB_COLUMNS)
      cust_additional_columns.values.each { |k, _v| max_field_count_map[k[:column_name]] += k[:column_limits] }
    end

    # take prod fields count.
    prod_field_count_map = prod_fields.each_with_object(Hash.new(0)) { |field, new_hash| new_hash[filter_base_column_name(field[:column_name])] += 1 }
    content_prod_field_count_map = content_prod_fields_count(prod_fields)
    # collect prod and sandbox custom fields.
    prod_field_ids = prod_fields.map { |k| k[:id] }
    sandbox_field_ids = sandbox_fields.map { |k| k[:id] }
    ancestor_field_ids = ancestor_fields.map { |k| k[:id] }

    # remove deleted fields count from prod count.
    deleted_field_ids = (ancestor_field_ids - sandbox_field_ids).compact
    filtered_deleted_field_ids = filter_deleted_fields(deleted_field_ids, prod_fields, ancestor_fields).map { |field| field[:id] }
    if filtered_deleted_field_ids.present?
      prod_fields.each do |field|
        next if filtered_deleted_field_ids.exclude?(field[:id])
        if field[:column_name].present?
        base_column = filter_base_column_name(field[:column_name])
        prod_field_count_map[base_column] -= 1
        end
        content_prod_field_count_map -= 1 if field[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
        content_prod_field_count_map -= 1
      end
    end

    # add create fields to prod count.
    create_field_ids = (sandbox_field_ids - ancestor_field_ids).compact
    if create_field_ids.present?
      sandbox_fields.each do |field|
        next if create_field_ids.exclude?(field[:id])
        if field[:column_name].present?
          base_column = filter_base_column_name(field[:column_name])
          prod_field_count_map[base_column] += 1
          if prod_field_count_map[base_column] > max_field_count_map[base_column]
            limit_exceeded_field_names << field[:label]
          end
        elsif field[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
          content_prod_field_count_map += 1
          if content_prod_field_count_map > Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT
            limit_exceeded_field_names << field.dig(:field_options, :content_name)
          end
        end
      end
    end

    limit_exceeded_field_names
  end

  def content_prod_fields_count(prod_fields)
      content_count = prod_fields.count { |x| x[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] && !x[:deleted] }
      prod_fields.select { |x| x.dig(:field_options, :isSection).present? && !x[:deleted] }.each do |df|
       content_count += df[:fields].count { |f| f[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] }
      end
     content_count
   end

  def validate_field_uniqueness(diff_details)

    prod_fields = diff_details[:prod_data][:fields]
    sandbox_fields = diff_details[:sandbox_data][:fields]
    ancestor_fields = diff_details[:ancestor_data][:fields]


    filtered_fields_in_sandbox = filter_new_fields(sandbox_fields, ancestor_fields)
    filtered_fields_in_sandbox.concat(filter_label_modified_fields(sandbox_fields, ancestor_fields))
    validate_uniqueness_of(:label, prod_fields, filtered_fields_in_sandbox)
  end

  def filter_new_fields(sandbox_fields, ancestor_fields)
    new_fields = []

    ancestor_field_ids = ancestor_fields.map { |field| field[:id] }
    sandbox_fields.each do |sandbox_field|
      new_fields << sandbox_field if ancestor_field_ids.exclude?(sandbox_field[:id])
    end

    new_fields
  end

  def filter_label_modified_fields(fields, ancestor_fields)
    label_modified_fields = []

    ancestor_field_ids = ancestor_fields.map { |field| field[:id] }
    fields.each do |field|
      if ancestor_field_ids.include?(field[:id])
        ancestor_field = ancestor_fields.detect { |ancestor_field| ancestor_field[:id].eql?(field[:id]) }
        label_modified_fields << field unless ancestor_field[:label].eql?(field[:label])
      end
    end

    label_modified_fields
  end

  def validate_uniqueness_of(attribute, prod_fields, created_fields_in_sandbox)
    prod_values = prod_fields.map { |field| field[attribute] }.compact
    sandbox_values = created_fields_in_sandbox.map { |field| field[attribute] }.compact
    prod_values & sandbox_values
  end

  def same_field_property_modified?(prod_data, sandbox_data, ancestor_data)
    return fast_same_field_property_modified?(prod_data, sandbox_data, ancestor_data) if Account.current.diff_without_lcs?

    same_field_property_modified = nil
    ancestor_fields = ancestor_data[:fields].each_with_object({}) { |field,hash| hash[field[:id]] = field }
    sandbox_fields = sandbox_data[:fields].each_with_object({}) { |field,hash| hash[field[:id]] = field }
    prod_fields = prod_data[:fields].each_with_object({}) { |field,hash| hash[field[:id]] = field }
    common_fields = prod_fields.keys & sandbox_fields.keys
    common_fields.each do |field_id|
      
      prod_to_ancestor_diff_data = Hashdiff.diff(ancestor_fields[field_id],prod_fields[field_id])
      sandbox_to_ancestor_diff_data = Hashdiff.diff(ancestor_fields[field_id],sandbox_fields[field_id])
      
      if prod_to_ancestor_diff_data.present? && sandbox_to_ancestor_diff_data.present?

        sandbox_to_prod_diff_data = Hashdiff.diff(prod_fields[field_id], sandbox_fields[field_id])
        modified_fields_in_prod = prod_to_ancestor_diff_data.map { |k| k[1] } - CONFLICT_FILTER_COLUMNS
        modified_fields_in_sandbox = sandbox_to_ancestor_diff_data.map { |k| k[1] } - CONFLICT_FILTER_COLUMNS
        modified_fields_in_both = sandbox_to_prod_diff_data.map { |k| [1] } - CONFLICT_FILTER_COLUMNS
        
        return true if ( modified_fields_in_both & ( modified_fields_in_prod & modified_fields_in_sandbox ) ).present?
      end
    end
    false
  end

  def fast_same_field_property_modified?(prod_data, sandbox_data, ancestor_data)
    ancestor_fields = ancestor_data[:fields].index_by { |field| field[:id] }
    sandbox_fields = sandbox_data[:fields].index_by { |field| field[:id] }
    prod_fields = prod_data[:fields].index_by { |field| field[:id] }

    common_fields = prod_fields.keys & sandbox_fields.keys

    common_fields.each do |field_id|
      field_diff_data = field_and_choices_diff_data(prod_fields[field_id], sandbox_fields[field_id], ancestor_fields[field_id])
      next unless field_modified_in_prod_and_sandbox?(field_diff_data)

      modified_fields_in_prod = field_diff_data[:prod_to_ancestor].map { |k| k[1] } - CONFLICT_FILTER_COLUMNS
      modified_fields_in_prod.concat(field_diff_data[:prod_to_ancestor_choice])

      modified_fields_in_sandbox = field_diff_data[:sandbox_to_ancestor].map { |k| k[1] } - CONFLICT_FILTER_COLUMNS
      modified_fields_in_sandbox.concat(field_diff_data[:sandbox_to_ancestor_choice])

      modified_fields_in_both = field_diff_data[:sandbox_to_prod].map { |_k| [1] } - CONFLICT_FILTER_COLUMNS

      return true if (modified_fields_in_both & (modified_fields_in_prod & modified_fields_in_sandbox)).present?
    end

    false
  end

  def field_modified_in_prod_and_sandbox?(field_diff_data)
    (field_diff_data[:prod_to_ancestor].present? || field_diff_data[:prod_to_ancestor_choice].present?) &&
      (field_diff_data[:sandbox_to_ancestor].present? || field_diff_data[:sandbox_to_ancestor_choice].present?)
  end

  def field_and_choices_diff_data(prod_field, sandbox_field, ancestor_field)
    prod_field_without_choices = field_without_choices(prod_field.deep_dup)
    sandbox_field_without_choices = field_without_choices(sandbox_field.deep_dup)
    ancestor_field_without_choices = field_without_choices(ancestor_field.deep_dup)

    prod_field_choices = prod_field[:choices]
    sandbox_field_choices = sandbox_field[:choices]
    ancestor_field_choices = ancestor_field[:choices]

    {
      prod_to_ancestor: Hashdiff.diff(ancestor_field_without_choices, prod_field_without_choices),
      sandbox_to_ancestor: Hashdiff.diff(ancestor_field_without_choices, sandbox_field_without_choices),
      sandbox_to_prod: Hashdiff.diff(prod_field_without_choices, sandbox_field_without_choices),
      prod_to_ancestor_choice: choices_diff_keys(Hashdiff.diff(ancestor_field_choices, prod_field_choices, use_lcs: false)),
      sandbox_to_ancestor_choice: choices_diff_keys(Hashdiff.diff(ancestor_field_choices, sandbox_field_choices, use_lcs: false)),
      sandbox_to_prod_choice: choices_diff_keys(Hashdiff.diff(prod_field_choices, sandbox_field_choices, use_lcs: false))
    }
  end

  def choices_diff_keys(diff)
    diff.map do |e|
      md = e[1].match(/(?<key>\[\d*\]).*/)
      md ? "choices#{md[:key]}" : e[1]
    end
  end

  def field_without_choices(field)
    field.except!(:choices)
    field[:fields].each do |innerf|
      field_without_choices(innerf)
    end
    field
  end

  def append_prod_account_id(field_name)
    field_name_as_array = field_name.split('_')[0..-2]
    field_name_as_array << Account.current.id
    field_name_as_array.join('_')
  end

  def validate_if_additional_fields_present?(sandbox_fields)
    field_columns = sandbox_fields.map {|field| field[:column_name]}
    (field_columns & Catalog::RequestedItemAdditionalValue.column_names).present?
  end

  def handle_field_name(object_hash, from_acc_id, replace_acc_id)
    object_hash[:fields].each do |field|
      handle_field_name(field, from_acc_id, replace_acc_id) if field[:fields].present?
      field[:name] = transform_name(field[:name], from_acc_id, replace_acc_id)
      handle_bo_lookup_field_conditions(field, from_acc_id, replace_acc_id) if cat_item_bo_lookup_field?(field[:field_options])
    end
  end

  def transform_name(name, from_acc_id, replace_acc_id)
    data_split = name.split('_')
    data_split[-1] = replace_acc_id if data_split[-1].to_i.eql?(from_acc_id)
    data_split.join('_')
  end

  def handle_bo_lookup_field_conditions(field, from_acc_id, to_acc_id)
    conditions_hash = JSON.parse(
      field.dig(:field_options, :conditions)
    )
    conditions_hash.each do |_target, conditions_list|
      conditions_list.each do |condition|
        next unless condition['parent_value'].eql?('item_fields')
        condition['value'] = transform_name(condition['value'], from_acc_id, to_acc_id)
      end
    end
    field[:field_options][:conditions] = conditions_hash.to_json
  end

  def cat_item_bo_lookup_field?(field_options)
    field_options[:bo_id].present? && field_options[:data_source].to_s.start_with?('bo_') && field_options[:conditions].present?
  end

  def compare_at_choice_level?(field = nil)
    false
  end

  def decorator_formserv_choice_level_filter_columns(field = nil)
    DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS
  end
end

# frozen_string_literal: true
module SharedFieldsHelper
  NON_PLACE_HOLDER_FIELD_TYPES = %w(custom_dropdown custom_multi_select_dropdown custom_checkbox custom_date_time custom_static_rich_text custom_attachment)

  private

  def link_shared_field(reference_form, service_item, shared_field)
    field_params = { label: shared_field.label, placeholder: shared_field.placeholder || '', type: shared_field.type, derived: true, reference: { form_id: reference_form.service_form_id, field_id: shared_field.id }, field_options: { **shared_field.field_options } }
    if shared_field.choices.present? && shared_field.choices.size > 0
      choices_list = []
      shared_field.choices.each { |choice| choices_list << { position: choice.position, value: choice.value } }
      field_params[:choices] = choices_list
    end
    service_item.create_field field_params
    service_item.save
  end

  def construct_create_field_params(options = {})
    build_primary_data(options)
    build_field_options(options)
    build_field_specific_data(options)
    options
  end

  def construct_update_field_params(options = {})
    construct_create_field_params(options)
    options.delete(:field_type)
    options
  end

  def build_primary_data(options)
    fetch_workspace_id(options)
    options[:field_type] = options[:field_type].presence || :custom_big_number
    # Unique default avoids duplicate_label flakes vs seeded/reference-form fields (Faker is not unique).
    options[:label] = options[:label].presence || "shared-field-#{SecureRandom.hex(8)}"
    options[:placeholder] = options[:placeholder].presence || Faker::Lorem.sentence(word_count: 4) if NON_PLACE_HOLDER_FIELD_TYPES.include?(options[:field_type])
    options[:required] = options[:required].presence || false
    options[:position] = options[:position].presence || 1
  end

  def fetch_workspace_id(options)
    options[:workspace_id] = (options[:workspace_id].presence || Account.current.workspaces.first.display_id) unless options.delete(:skip_workspace_id)
  end

  def build_field_options(options)
    options[:field_options] = options[:field_options].presence || {}
    field_options_default_hash(options).each do |fo_key, fo_default_value|
      options[:field_options][fo_key] = options[fo_key].present? ? options.delete(fo_key) : fo_default_value
    end
  end

  def field_options_default_hash(options)
    default_fields = {
      visible_in_portal: true,
      visible_in_agent_portal: true,
      displayed_to_requester: true,
      requester_can_edit: true,
      pdf: true,
      visible_in_public: true,
      required_for_create: false,
      required_for_closure: false
    }

    attachment_default_fields = {
      max_attachment_limit: options[:field_options][:max_attachment_limit].presence || 10,
      allowed_file_types: options[:field_options][:allowed_file_types].presence || %w[.pdf .doc .xls]
    }

    rte_default_fields = {
      prepopulation_value: options[:field_options][:prepopulation_value].presence || '{{requester.first_name}}'
    }

    (options[:field_type].to_s == 'custom_attachment') ? default_fields.merge!(attachment_default_fields) : default_fields
    (options[:field_type].to_s == 'custom_rich_text') ? default_fields.merge!(rte_default_fields) : default_fields
    default_fields
  end

  def build_field_specific_data(options)
    send("build_#{options[:field_type]}_data", options) rescue nil
  end

  def build_custom_date_time_data(options)
    options[:field_options][:date_only] = options[:date_only].present? ? options.delete(:date_only) : false
  end

  def build_custom_static_rich_text_data(options)
    options[:field_options][:content_name] = options[:content_name].present? ? options.delete(:content_name) : Faker::Lorem.sentence(word_count: 8)
  end

  def build_custom_dropdown_data(options)
    options[:choices] = options[:choices].presence || build_dropdown_choices
  end
  alias_method :build_custom_multi_select_dropdown_data, :build_custom_dropdown_data

  def build_custom_lookup_bigint_data(options)
    options[:field_options][:data_source] = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]
    options[:field_options][:same_as_agent] = false
    options[:field_options][:conditions] = build_lookup_conditions
  end
  alias_method :build_custom_multi_lookup_data, :build_custom_lookup_bigint_data

  def build_custom_nested_field_data(options)
    options[:field_type] = :nested_field
    options[:field_options][:dependent] = true
    options[:choices] = options.delete(:skip_choices) ? [] : build_nested_level_one_choices
    options[:fields] = options.delete(:skip_fields) ? [] : build_nested_level_fields(options)
  end

  def build_dropdown_choices
    # Position prefix: Faker can repeat words, which fails duplicate-choice validation (400).
    [{ value: "1. #{Faker::Lorem.word}", position: 1 }, { value: "2. #{Faker::Lorem.word}", position: 2 }]
  end

  def build_lookup_conditions
    dept = Account.current.departments.sample
    {
      agent: [{ name: :department_id, operator: :is, value: dept.id, display_name: dept.name }],
      requester: [{ name: :location_id, operator: :is, value: Account.current.cmdb_locations.sample.id }]
    }
  end

  def build_nested_level_one_choices
    [
      { value: 'category 1', position: 1, level: 0, dependent_ids: { choice: ['subcategory 1_1', 'subcategory 2_4', 'subcategory 3_7'] }, data_temp_id: 'category 1_0' },
      { value: 'category 2', position: 9, level: 0, dependent_ids: { choice: ['subcategory 1_9'] } }
    ]
  end

  def build_nested_level_fields(options)
    level_two_field = construct_create_field_params(field_type: :custom_nested_field, skip_fields: true, skip_choices: true, skip_workspace_id: true)
    level_two_field[:choices] = build_nested_level_two_choices
    level_two_field[:fields] = options.delete(:two_levels) ? [] : build_level_three_field
    [level_two_field]
  end

  def build_nested_level_two_choices
    [
      { value: 'subcategory 1', position: 2, level: 1, dependent_ids: { choice: ['item 1_2', 'item 2_3'] }, data_temp_id: 'subcategory 1_1' },
      { value: 'subcategory 2', position: 5, level: 1, dependent_ids: { choice: ['item 1_5', 'item 2_6'] }, data_temp_id: 'subcategory 2_4' },
      { value: 'subcategory 3', position: 8, level: 1, dependent_ids: { choice: [] }, data_temp_id: 'subcategory 3_7' },
      { value: 'subcategory 1', position: 10, level: 1, dependent_ids: { choice: ['item 1_10', 'item 2_11'] }, data_temp_id: 'subcategory 1_9' }
    ]
  end

  def build_level_three_field
    level_three_field = construct_create_field_params(field_type: :custom_nested_field, skip_fields: true, skip_choices: true,  skip_workspace_id: true)
    level_three_field[:choices] = build_nested_level_three_choices
    [level_three_field]
  end

  def build_nested_level_three_choices
    [
      { value: 'item 1', position: 3, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 1_2' },
      { value: 'item 2', position: 4, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 2_3' },
      { value: 'item 1', position: 6, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 1_5' },
      { value: 'item 2', position: 7, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 2_6' },
      { value: 'item 1', position: 11, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 1_10' },
      { value: 'item 2', position: 12, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 2_11' }
    ]
  end

  def build_show_api_response(field, service_form_id)
    rsp_hsh = {
      shared_field: {
        id: field.id,
        position: field.position,
        required: field.required,
        deleted: field.deleted,
        placeholder: field.placeholder,
        field_type: field.field_type,
        field_options: field.field_options,
        name: field.name,
        workspace_id: field.workspace_id,
        account_id: field.account_id,
        created_at: field.created_at,
        updated_at: field.updated_at,
        service_form_id: service_form_id,
        archived: field.archived?
      }
    }
    rsp_hsh[:shared_field][:label] = field.content_field? ? CGI.unescapeHTML(field.label) : field.label
    rsp_hsh[:shared_field][:choices] = fetch_choices_response(field)
    rsp_hsh[:shared_field][:fields] = fetch_fields_response(field, service_form_id)
    rsp_hsh
  end

  def build_linked_service_item_api_response(item)
    {
      id: item.id,
      display_id: item.display_id,
      created_at: item.created_at,
      updated_at: item.updated_at,
      name: item.name,
      service_form_id: item.service_form_id,
      category_id: item.category_id,
      category_name: item.category.name
    }
  end

  def fetch_choices_response(field)
    field.choices.each_with_object([]) do |choice, arr|
      arr << build_field_choice_response(choice)
    end
  end

  def fetch_fields_response(field, service_form_id)
    field.fields.each_with_object([]) do |nes_field, arr|
      arr << build_show_api_response(nes_field, service_form_id)
    end
  end

  def build_field_choice_response(choice)
    {
      id: choice.id,
      position: choice.position,
      value: choice.value,
      dependent_ids: choice.dependent_ids
    }
  end

  def build_business_object_lookup_conditions(business_object)
    {
      agent: [
        {
          name: :custom_object_sample,
          operator: :is,
          value: 'sample_value'
        }
      ]
    }
  end

  def build_simple_choices
    [
      { value: 'Choice 1', position: 1 },
      { value: 'Choice 2', position: 2 }
    ]
  end
end

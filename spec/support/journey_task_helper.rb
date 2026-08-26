# frozen_string_literal: true
module JourneyTaskHelper
  FIELD_TYPES = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN

  def create_custom_field(label:, name:, type:, column_type_blob: false, placeholder: '', default: true, visible: true, fields: [], choices: [], field_options: {})
    {
      label: label,
      custom: true,
      name: name,
      column_type_blob: column_type_blob,
      placeholder: placeholder,
      type: type,
      default: default,
      visible: visible,
      fields: fields,
      choices: choices,
      field_options: field_options
    }
  end

  def faker_word
    Faker::Lorem.word
  end

  def create_field(type, label_prefix, name_prefix, options = {})
    sample = faker_word
    create_custom_field(
      label: "#{label_prefix}#{sample}",
      name: "#{name_prefix}",
      type: type,
      **options
    )
  end

  def create_decimal_field
    create_field(FIELD_TYPES[:custom_decimal], 'decimal', 'cf_decimal')
  end

  def create_number_field
    create_field(FIELD_TYPES[:custom_number], 'number', 'cf_number')
  end

  def create_date_field
    create_field(FIELD_TYPES[:custom_date], 'date', 'cf_date')
  end

  def create_cust_stat_rich_txt_field
    create_field(FIELD_TYPES[:custom_static_rich_text], 'this is a sample label for the static content rich text', 'cf_custom_static_sample_rich_text')
  end

  def create_cust_dropdown
    create_field(FIELD_TYPES[:custom_dropdown], 'dropdown', 'cf_dropdown', choices: [
      { id: 1, value: 'category 1', position: 1, editable: false, custom: false },
      { id: 2, value: 'category 2', position: 1, editable: false, custom: false }
    ])
  end

  def create_checkbox_field
    create_field(FIELD_TYPES[:custom_checkbox], 'checkbox', 'cf_checkbox', column_type_blob: true)
  end

  def create_custom_attachment
    create_field(FIELD_TYPES[:custom_attachment], 'attachment', 'cf_attachment', column_type_blob: true)
  end

  def create_custom_multi_select_checkbox
    create_field(FIELD_TYPES[:custom_multi_select_checkbox], 'multi select checkbox', 'cf_multi_select_checkbox', column_type_blob: true, choices: [
      { id: 1, value: 'category 1', position: 1, editable: false, custom: false },
      { id: 2, value: 'category 2', position: 1, editable: false, custom: false },
      { id: 3, value: 'category 3', position: 1, editable: false, custom: false }
    ])
  end

  def create_custom_text
    create_field(FIELD_TYPES[:custom_text], 'text', 'cf_text', column_type_blob: true)
  end

  def create_custom_paragraph
    create_field(FIELD_TYPES[:custom_paragraph], 'paragraph', 'cf_paragraph', column_type_blob: true)
  end

  def create_custom_paragraph2
    create_field(FIELD_TYPES[:custom_paragraph], 'paragraph', 'cf_paragraph2', column_type_blob: true)
  end

  def create_custom_lookup
    create_field(TaskForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], 'lookup', 'cf_lookup', field_options: { required_for_create: false, required_for_closure: false, data_source: 5 })
  end

  def create_custom_section
    sample = faker_word
    create_custom_field(
      label: "section#{sample}",
      name: 'cf_section',
      type: FIELD_TYPES[:custom_section],
      fields: [create_custom_paragraph2]
    )
  end

  def create_custom_url
    create_field(FIELD_TYPES[:custom_url], 'url', 'cf_url', column_type_blob: true)
  end

  def create_custom_big_number
    create_field(FIELD_TYPES[:custom_big_number], 'big number', 'cf_big_number')
  end

  def create_custom_multi_select_dropdown
    create_field(FIELD_TYPES[:custom_multi_select_dropdown], 'multi select dropdown', 'cf_multi_select_dropdown', column_type_blob: true, choices: [
      { id: 1, value: 'category 1', position: 1, editable: false, custom: false },
      { id: 2, value: 'category 2', position: 1, editable: false, custom: false }
    ])
  end

  def create_custom_multi_lookup
    create_field(FIELD_TYPES[:custom_multi_lookup], 'multi lookup', 'cf_multi_lookup', column_type_blob: true, field_options: { required_for_create: false, required_for_closure: false, data_source: 5 })
  end

  def create_task_form(task_id = 99999)
    journey_task_form = TaskForm.create(active: true, task_id: task_id) # as task_id is required
    journey_task_form.save

    field_creation_methods = [
      :dynamic_section_dropdown_field,
      :create_custom_text,
      :create_cust_dropdown,
      :create_number_field,
      :create_checkbox_field,
      :create_custom_paragraph,
      :create_custom_url,
      :create_decimal_field,
      :create_date_field,
      :create_custom_big_number,
      :create_custom_multi_select_dropdown,
      :create_custom_multi_select_checkbox,
      :create_custom_attachment,
      :create_custom_lookup,
      :create_custom_multi_lookup,
      :create_cust_stat_rich_txt_field,
      :create_custom_section
    ]

    field_creation_methods.each do |method|
      journey_task_form.create_field(send(method))
    end
    journey_task_form
  end

  def popluate_service_item_field_data(field_creation_methods = nil)
    @created_field_ids = []
    item = Catalog::Item.find_by(display_id: 1)

    field_creation_methods ||= [
      :create_custom_text,
      :create_number_field,
      :create_custom_multi_select_dropdown,
      :create_custom_lookup,
      :create_custom_multi_lookup,
    ]

    field_creation_methods.each do |method|
      field = item.create_field(send(method))
      @created_field_ids << field.id
    end
  end

  def cleanup_service_item_field_data
    item = Catalog::Item.find_by(display_id: 1)
    @created_field_ids.each do |id|
      item.delete_field(id)
    end
  end

  # ---------------------------
  # Dynamic section form helpers
  # ---------------------------
  #
  # Build a full formserv-like payload with a dropdown that controls
  # two section children (one required, one optional). Useful to stub
  # TaskForm.fetch_task_form_fields in controller specs.
  #
  # Usage (instance-scoped stub):
  # task_form_cache = Cache::Memcache::TaskForm.new # or however your spec obtains the concrete instance
  # allow(task_form_cache)
  #   .to receive(:fetch_task_form_fields)
  #   .and_return(dynamic_section_form_payload(TASK_FORM))
  #
  # (Alternatively with an instance_double)
  # task_form_cache = instance_double(Cache::Memcache::TaskForm)
  # allow(task_form_cache)
  #   .to receive(:fetch_task_form_fields)
  #   .and_return(dynamic_section_form_payload(TASK_FORM))
  #
  def dynamic_section_form_payload(task_form)
    task_form.create_field(dynamic_section_dropdown_field)
    task_form
  end

  # Returns only the 'fields' wrapper hash. Handy when the stub expects
  # just {'fields' => [...]}
  def dynamic_section_fields_only
    { 'fields' => [dynamic_section_dropdown_field] }
  end

  # Helpers to build the dynamic section dropdown pieces
  def section_info_json
    [
      { 'sectionFields' => ['temp_cb24cb1d-8245-4aa7-9b09-b3d2ce4d13d7'], 'sectionChoices' => ['First choice'] },
      { 'sectionFields' => ['temp_a15374e5-044f-4ff1-9e28-12d1918aa68a'], 'sectionChoices' => ['Second choice'] }
    ].to_json
  end

  def dropdown_required_child_field
    {
      'visible' => true,
      'column_type_blob' => true,
      'label' => 'test',
      'id' => 'temp_cb24cb1d-8245-4aa7-9b09-b3d2ce4d13d7',
      'name' => 'cf_test',
      'column_name' => 'cf_blob12',
      'type' => 1001,
      'custom' => true,
      'required' => true,
      'field_options' => { 'field_name' => 'cf_test' }
    }
  end

  def dropdown_optional_child_field
    {
      'visible' => true,
      'column_type_blob' => true,
      'label' => 'test1',
      'id' => 'temp_a15374e5-044f-4ff1-9e28-12d1918aa68a',
      'name' => 'cf_test1',
      'type' => 1001,
      'custom' => true,
      'column_name' => 'cf_blob13',
      'required' => false,
      'field_options' => { 'field_name' => 'cf_test1' }
    }
  end

  def dropdown_child_fields
    [dropdown_required_child_field, dropdown_optional_child_field]
  end

  def dropdown_choices
    [
      {
        'id' => '1', 'label' => 'First choice', 'value' => 'First choice',
        'dependent_ids' => { 'field' => ['temp_cb24cb1d-8245-4aa7-9b09-b3d2ce4d13d7'] }
      },
      {
        'id' => '2', 'label' => 'Second choice', 'value' => 'Second choice',
        'dependent_ids' => { 'field' => ['temp_a15374e5-044f-4ff1-9e28-12d1918aa68a'] }
      }
    ]
  end

  # Internal: constructs the dropdown field with section_info and children
  def dynamic_section_dropdown_field
    {
      'label' => 'dynamic dropdown',
      'id' => '425f92c2-8b64-449d-a9d6-67e66c7763d8',
      'column_type_blob' => true,
      'form_id' => 'effd0ca6-e416-4ec2-a501-d0f876abf400',
      'name' => 'cf_dropdown_1',
      'type' => 1003,
      'column_name' => 'cf_number01',
      'field_options' => {
        'section_info' => section_info_json,
        'isSection' => 'true',
        'field_name' => 'cf_dropdown_1',
        'option_value_path' => 'id'
      },
      'custom' => true,
      'required' => false,
      'choices' => dropdown_choices,
      'fields' => dropdown_child_fields
    }
  end
end

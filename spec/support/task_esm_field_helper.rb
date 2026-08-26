# frozen_string_literal: true
require Rails.root.join('spec/support/form_field_test_helper.rb')
require Rails.root.join('spec/support/ticket_helper.rb')
%w(problem change release).each { |file_name| require "#{Rails.root}/spec/support/itil/#{file_name}_helper.rb" }

module TaskEsmFieldHelper
  include FormFieldTestHelper
  include Itil::ItilModuleHelper
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper

  def assert_gf_col_for_nil(field_object)
    expect(assert_value_in_db_for_field(field_object, nil, false, get_gf_col_name(field_object.column_name))).to be_truthy
  end

  def create_custom_fields
    [:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
    create_custom_field(:dropdown, { column_name: 'cf_number01', choices: [{ id: '1', position: 1, value: 'first choice' }, { id: '2', position: 2, value: 'first choice' }] })
    create_custom_field(:string, { column_name: 'gf_blob01' })
    create_custom_field(:text, { column_name: 'gf_blob15' })
  end

  def task_form_setup
    form.destroy if form
    task_form = Account.current.safe_send("build_#{module_name}_task_form", { name: form_name, fields: FormService::ItTaskFields.get_default_fields })
    task_form.save!
  end

  def form
    Account.current.safe_send("#{module_name}_task_form")
  end

  def form_name
    "#{module_name} Task Form"
  end

  def module_name
    raise StandardError.new('Undefined module name')
  end

  def get_taskable_type
    case module_name.to_sym
    when :ticket
      Helpdesk::Ticket.name
    when :problem
      Itil::Problem.name
    when :change
      Itil::Change.name
    when :release
      Itil::Release.name
    else
      raise StandardError.new('invalid module_name')
    end
  end

  def create_parent
    case module_name.to_sym
    when :ticket
      create_ticket
    when :problem
      create_problem
    when :change
      create_change
    when :release
      create_release
    else
      raise StandardError.new('invalid taskable_parent_module')
    end
  end

  def field_class
    Itil::ItTaskFormField
  end

  def custom_field_names
    form.custom_fields.map(&:name)
  end

  def get_test_value_for(field, for_db_insertion = false)
    case Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.invert[field.type]
    when :custom_text, :custom_paragraph
      test_val = 'sample string val'
    when :custom_big_number
      test_val = 1001
    when :custom_decimal
      test_val = 11.11
    when :custom_date
      test_val = '2022-11-24T00:00:00+05:30'
      test_val = Time.zone.parse(test_val).to_fs(:db) if for_db_insertion
    when :custom_checkbox
      test_val = for_db_insertion ? 1 : true
    when :custom_dropdown
      test_val = 2
    else
      test_val = nil
    end
    test_val
  end

  def map_of_custom_field_name_to_field
    form.custom_fields.index_by { |field| field.name }
  end

  def map_of_col_name_to_field
    form.custom_fields.index_by { |field| field.column_name }
  end

  def assert_value_in_db_for_field(field, expected_value, check_gf_col_as_well = false, col_name = nil)
    col_name ||= field.column_name
    select = field.column_name.include?('_blob') ? "JSON_UNQUOTE(JSON_EXTRACT (itil_task_text_field_data.blob, '$.#{col_name}'))  from itil_task_text_field_data" : "itil_task_field_data.#{col_name}  from itil_task_field_data"
    sql = 'select ' + select + " where account_id=#{Account.current.id} and it_task_id=#{@task.id}"
    assert_val = get_exec_sql_result(sql).eql?(get_formatted_expected_val_if_field_is_date_or_boolean(field, expected_value))
    assert_val = assert_value_in_db_for_field(field, expected_value, false, get_gf_col_name(col_name)) if assert_val && check_gf_col_as_well
    assert_val
  end

  def assert_value_in_code_for_field(field_object, task)
    expected_val = get_test_value_for(field_object)
    expected_val = get_formatted_expected_val_if_field_is_date_for_code_read(field_object, expected_val)
    actual_val_from_code = task.safe_send(field_object.name)
    actual_val_from_code.eql?(expected_val)
  end

  def get_formatted_expected_val_if_field_is_date_or_boolean(field, expected_value)
    expected_value = Time.zone.parse(expected_value) if Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.invert[field.type].eql?(:custom_date) && expected_value.present?
    expected_value = true.eql?(expected_value) ? 1 : 0 if Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.invert[field.type].eql?(:custom_checkbox)
    expected_value
  end

  def get_formatted_expected_val_if_field_is_date_for_code_read(field, expected_value)
    expected_value = Time.zone.parse(expected_value) if Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.invert[field.type].eql?(:custom_date) && expected_value.present?
    expected_value
  end

  def get_exec_sql_result(sql)
    result = ActiveRecord::Base.connection.execute(sql).first
    result = result.first if result.is_a?(Array)
    result
  end

  def get_blob_and_non_blob_key_value_map
    blob_val_map = Hash.new
    non_blob_val_map = Hash.new
    map_of_col_name_to_field.each do |col_name, field_object|
      val = get_test_value_for(field_object, true)
      col_name = get_gf_col_name(col_name)
      col_name.include?('_blob') ? blob_val_map[col_name] = val : non_blob_val_map[col_name] = val
    end
    [blob_val_map, non_blob_val_map]
  end

  def setup_task_data_using_sql_queries_for(task)
    manually_add_values_in_gf_cols_using_db_query(task)
    task.reload
  end

  def manually_add_values_in_gf_cols_using_db_query(task)
    blob_val_map, non_blob_val_map = get_blob_and_non_blob_key_value_map
    sql_for_field_data = "update itil_task_field_data set #{get_sql_string(non_blob_val_map)} where  it_task_id=#{task.id}"
    ActiveRecord::Base.connection.execute(sql_for_field_data)
    sql_for_text_field_data = "update itil_task_text_field_data set #{get_sql_string('blob' => blob_val_map.to_json)} where  it_task_id=#{task.id}"
    ActiveRecord::Base.connection.execute(sql_for_text_field_data)
  end

  def get_sql_string(map)
    val = String.new
    key_start_delimiter = ' `'
    key_end_delimiter = '`='
    val_start_delimiter = " '"
    val_end_delimiter = "',"
    map.each do |key, array_val|
      val = "#{val}#{key_start_delimiter}#{key}#{key_end_delimiter}#{val_start_delimiter}#{array_val}#{val_end_delimiter}"
    end
    val.chomp(',')
  end

  def get_gf_col_name(cf_col_name)
    cf_col_name.sub('cf_', 'gf_')
  end

  def get_and_assign_custom_values_in_bulk(task)
    custom_field_val_hash = map_of_custom_field_name_to_field.each_with_object(Hash.new({})) { |pair, result| result[pair.first] = get_test_value_for(pair.last) }
    task.send('custom_field=', custom_field_val_hash)
    custom_field_val_hash
  end

  def get_next_form_field
    form.custom_fields.first
  end

  def get_dropdown_form_field
    form.custom_fields.select { |f| f.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.invert[f.type].eql?(:custom_dropdown) }.first
  end
end

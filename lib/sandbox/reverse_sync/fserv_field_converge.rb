class Sandbox::ReverseSync::FservFieldConverge
  attr_accessor :prod_field, :sandbox_field, :form, :position_computer, :operation, :mapper_keys, :model_config

  def initialize(pd_field, sb_field, form, position_computer, model_config)
    @prod_field = pd_field.with_indifferent_access
    @prod_dup_field = @prod_field.deep_dup
    @sandbox_field = sb_field&.with_indifferent_access
    @position_computer = position_computer
    @form = form
    @operation = sandbox_field.blank? ? :create : :update
    @model_config = model_config
    @mapper_keys = []
  end

  def perform
    return if operation.eql?(:create) && skip_field_creation?
    update_sandbox_field
    save_field
    create_mapper_data
  end

  def update_sandbox_field
    prod_field['account_id'] = Account.current.id
    position = position_computer.result.valid?(prod_field['id']) ? position_computer.result.position(prod_field['id']) : sandbox_field.blank? ? position_computer.result.maximum : false
    prod_field['position'] = position if position
    if operation.eql?(:create)
      prod_field['column_name'] = nil
      mapper_keys.concat([:column_name, :name])
    else
      prod_field['column_name'] = sandbox_field['column_name']
      prod_field['placeholder'] = sandbox_field['placeholder'] if form.class.eql?(Itil::ItTaskForm) && !prod_field['custom']
    end
  end

  def save_field
    operation.eql?(:create) ? form.create_field(prod_field, false) : form.update_field(sandbox_field['id'], prod_field, false)
  end

  def skip_field_creation?
    sb_fields_count = 0
    prod_field_db_coltype = field_types_to_db_column_constant.detect { |field_config| field_config[2].eql?(prod_field['type']) }[1]
    matching_field_types_of_db_col = db_col_field_types_map[prod_field_db_coltype]
    form.custom_fields.each { |field| sb_fields_count += 1 if matching_field_types_of_db_col.include?(field.field_type) }
    field_config = field_type_config(prod_field_db_coltype)
    sb_fields_count >= field_config[:column_limits]
  end

  def field_type_config(db_col_type)
    blob_cols = form.class.const_defined?(:CUSTOM_BLOB_DB_COLUMNS) ? form.class::CUSTOM_BLOB_DB_COLUMNS : Hash.new { |h, k| h[k] = [] }
    blob_cols[db_col_type]&.first || form.class::CUSTOM_DB_COLUMNS[db_col_type]
  end

  def db_col_field_types_map
    field_types_to_db_column_constant.each_with_object({}) do |field, hsh|
      hsh[field[1]] ||= []
      hsh[field[1]] << field[0]
    end
  end

  def field_types_to_db_column_constant
    form.class.const_defined?(:FS_CUSTOM_LEGACY_FIELD_TYPES) ? form.class::FS_CUSTOM_LEGACY_FIELD_TYPES : form.class::DEFAULT_LEGACY_FIELD_TYPES
  end

  def create_mapper_data
    return if operation.eql?(:update)
    mapper_keys.each do |attribute|
      mapper_data = model_config.dig(:column_property_mapper, attribute.to_sym)
      form_field_data = form.fields.find { |field| field.id.eql?(prod_field['id']) }
      mapper_params = {
        module_name: mapper_data[:mapper_class],
        mapper_key: mapper_data[:mapper_key],
        sb_record_id: form_field_data.safe_send(attribute),
        prod_record_id: @prod_dup_field[attribute],
        account_id: Account.current.prod_account_id,
        sandbox_account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      }
      SandboxMapping.create(mapper_params) if SandboxMapping.find_by(mapper_params).blank?
    end
  end
end

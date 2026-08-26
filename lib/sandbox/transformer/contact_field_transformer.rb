class Sandbox::Transformer::ContactFieldTransformer

  include Sandbox::Constants
  include Sandbox::ModelConstants

  def transform_data(hash_data, import_mapper_info)
    handle_field_transformation(hash_data) if @mod == CONTACT_FIELD_MODEL && OPERATION_ADDED.eql?(@operation) && !Thread.current[:account_clone]
    transform_display_id(hash_data) if @mod == CONTACT_FIELD_CHOICE_MODEL && OPERATION_ADDED.eql?(@operation) && !Thread.current[:account_clone]
    transform_field_type(hash_data) if Thread.current[:account_clone] && @mod == CONTACT_FIELD_MODEL && OPERATION_ADDED.eql?(@operation)
  end

  def transform_pre_creation_data(hash_data)
    return hash_data if Thread.current[:account_clone]
    hash_data[FIELD_TYPE] = ContactField::FIELD_PROPS[hash_data[FIELD_TYPE]][:type]
    hash_data
  end

  private

  def handle_field_transformation(hash_data)
    return if Thread.current[:v2_diff] || Thread.current[:sandbox_pk_transform]
    compute_user_column
    transform_columns(hash_data)
  end

  def transform_columns(hash_data)
    type = ContactField::CUSTOM_FIELD_PROPS[hash_data[:field_type]][:db_column_type]
    col_name = (@all_column_hash[type] - @field_hash[type]).first
    actual_column_name = hash_data[:column_name]
    unless actual_column_name.eql?(col_name)
      hash_data[:column_name] = col_name
      @import_column_mapper[@mod][actual_column_name.to_sym] = col_name.to_sym
    end
    hash_data[:field_type] = ContactField::CUSTOM_FIELD_PROPS[hash_data[:field_type]][:type]
    @field_hash[type] << col_name
  end

  def compute_user_column
    current_account = Account.current
    field_list = current_account.contact_fields.reload.select{ |cf| cf.custom_field? }
    @field_hash = {}
    @all_column_hash = {}
    ContactField::DB_COLUMNS.each do |k, v|
      @all_column_hash[k] = v[:columns]
      (@field_hash[k] ||= []).concat(field_list.select{|f| f.db_column_type == k}.map(&:column_name))
    end
  end

  def transform_display_id(hash_data)
    return if Account.current.new_choice_display_id_logic?
    prod_redis_key = Redis::RedisKeys.key(:contactfieldchoice_display_id, Account.current.id)
    prod_display_id = RedisDisplayId.increment(prod_redis_key, 1)
    @pl_display_id_mapper[CONTACT_FIELD_CHOICE_MODEL_SYM] ||= {}
    @pl_display_id_mapper[CONTACT_FIELD_CHOICE_MODEL_SYM][hash_data[:display_id]] = prod_display_id
    hash_data[:display_id] = prod_display_id
  end

  def transform_field_type(hash_data)
    if ContactField::CUSTOM_FIELD_PROPS.key?(hash_data[:field_type])
      hash_data[:field_type] = ContactField::CUSTOM_FIELD_PROPS[hash_data[:field_type]][:type]
    else
      hash_data[:field_type] = ContactField::DEFAULT_FIELD_PROPS[hash_data[:field_type]][:type]
    end
    hash_data
  end
end
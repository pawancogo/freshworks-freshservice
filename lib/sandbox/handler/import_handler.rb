module Sandbox::Handler::ImportHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def insert_bulk_records(table_association, table_data)
    klass = get_model_class(table_association)
    Rails.logger.info "model_class: #{klass} => values: #{table_data[table_association][:column_values].inspect}"
    klass.import table_data[table_association][:column_name],table_data[table_association][:column_values], :validate => false, :batch_size => BATCH_SIZE, on_duplicate_key_ignore: true
  end

  def insert_record(model_class, data)
    raise "PK CLASH ERROR: Id found in insert data: #{data} for class: #{model_class}" if data.with_indifferent_access.key?(:id)
    klass = get_model_class(model_class)
    table = Arel::Table.new(klass.table_name.to_sym)
    manager = Arel::InsertManager.new
    manager.into(table)
    arel_values = get_arel_values(data, table, model_class, :add)
    arel_values << [table[:account_id], Account.current.id]
    handle_not_null_columns(model_class, table, arel_values)
    Rails.logger.info "model_class: #{klass} => values: #{arel_values.inspect}"
    manager.insert(arel_values)
    sql = manager.to_sql
    ActiveRecord::Base.connection.insert(sql)
  end

  def delete_records(model, id_list)
    model.where(id: id_list).delete_all
  end

  def delete_matching_records(model, condition)
    model.where(condition).delete_all
  end

  def update_record(table_association, id, data)
    raise "PK CLASH ERROR: Id found in insert data: #{data} for class: #{table_association}" if data.with_indifferent_access.key?(:id)
    klass = get_model_class(table_association)
    table = Arel::Table.new(klass.table_name.to_sym)
    arel_values = get_arel_values(data, table, table_association, :update)
    return unless arel_values.present?
    Rails.logger.info "model_class: #{klass} => values: #{arel_values.inspect}"
    update_manager = Arel::UpdateManager.new
    update_manager.set(arel_values).where(table[:id].eq(id)).table(table)
    ActiveRecord::Base.connection.execute(update_manager.to_sql)
  end


  def handle_not_null_columns(model_class, table, arel_values)
    model_map = MODEL_NOT_NULL_MAP[model_class.to_sym]
    if model_map
      model_map.each do |column|
        arel_values << [table[column], '']
      end
    end
  end

  def get_arel_values(hash_data, table, model_class, type)
    arel_values = []
    object = get_model_class(model_class).new
    hash_data.each { |name, value| arel_values << [table[name], [Hash, ActionController::Parameters].member?(value.class) ? value.to_json : value] }
    time = Time.now
    arel_values << [table[:created_at], time] if type == :add && object.respond_to?(:created_at)
    arel_values << [table[:updated_at], time] if object.respond_to?(:updated_at)
    arel_values
  end

end
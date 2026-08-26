# frozen_string_literal: true

class Sandbox::Validation::CmdbConfigitemHandler
  include Sandbox::Constants
  include Sandbox::Utils
  CONFIG_FIELD_DATA_MOD = %w(cmdb/ci_level_0_field cmdb/ci_level_2_field)

  def perform_validation(model_data, branch_diff)
    @validation_message = {}
    operations = [OPERATION_ADDED, OPERATION_MODIFIED]
    operations.each do |op|
      validate_data(model_data[op], branch_diff, op)
    end
  end

  private

  def validate_data(data, branch_diff, operation)
    data.each do |filename, changes|
      @id = get_id_from_file(filename.to_s)
      config_item = get_config_item(changes, operation)
      next if config_item.ci_type.blank?
      assign_level_data(config_item, branch_diff)
      config_item.trigger_create_validations
      add_to_validation_message(config_item) if config_item.errors.any?
    end
  end

  def get_config_item(data, operation)
    if operation == OPERATION_ADDED
      config_item = scoper.new
      config_item.assign_attributes(data.except(:id))
      config_item
    else
      config_item = scoper.find(@id)
      data.each { |column, value| config_item.safe_send(:write_attribute, column, value[1]) }
      config_item
    end
  end

  def assign_level_data(config_item, branch_diff)
    @ci_table_column_mappings ||= {}
    diff = branch_diff.dup.stringify_keys!
    (CONFIG_FIELD_DATA_MOD & diff.keys).each do |key|
      model_class = get_model_class(key.camelize)
      level_data_item = model_class.new
      diff[key].each do |operation, model_data|
        model_data.each do |file_name, data|
          parent_id = get_parent_id_from_file(file_name.to_s)
          next unless parent_id.eql?(@id)
          id = get_id_from_file(file_name.to_s)
          if operation.eql?(OPERATION_ADDED)
            level_data_item = model_class.new
            level_data_item.assign_attributes(data.except(:id))
          else
            association = key.split('/').last.pluralize
            level_data_item = Account.current.safe_send(association).find_by(id: id)
            data.each { |column, value| level_data_item.safe_send(:write_attribute, column, value[1]) }
          end
          config_item.level_field_attributes = level_data_item
        end
      end
    end
  end

  def scoper
    Account.current.config_items
  end

  def add_to_validation_message(config_item)
    @validation_error = true
    @validation_message[CMDB_CONFIG_ITEM_SYMBOL] ||= {}
    error_key = config_item.errors.keys.first
    error_message = error_key.to_s.eql?('base') ? config_item.errors.values.first&.first : "#{config_item.errors.keys.first} #{config_item.errors.values.first&.first}"
    @validation_message[CMDB_CONFIG_ITEM_SYMBOL][@id] = error_message
    @validation_message[CMDB_CONFIG_ITEM_SYMBOL][config_item.name] ||= {}
    config_item.errors.each { |error_key, error_msg| @validation_message[CMDB_CONFIG_ITEM_SYMBOL][config_item.name].merge!({ error_key => error_msg }) }
  end
end

# frozen_string_literal: true

class Sandbox::ReverseSync::Converge
  attr_accessor :prod_record, :klass, :sandbox_record, :position_mapper, :model_config, :mapper_keys, :import_mapper, :position_computer
  include Sandbox::ReverseSync::Helper

  def initialize(prod_record, position_computer, import_mapper)
    @prod_record = prod_record
    @klass = prod_record.class
    @model_config = RS_MODEL_CONFIG.dig(@klass.name) || {}
    @sandbox_record = find_sandbox_record
    @operation = @sandbox_record.new_record? ? :create : :update
    @position_computer = position_computer
    @import_mapper = import_mapper.with_indifferent_access
  end

  def perform
    update_sandbox_record
    return unless valid_save?
    pre_processor
    save_record
    create_mapper_data
  end

  private

  def update_sandbox_record
    validate_uniq_attributes

    klass.column_names.each do |name|
      next if skippable_attribute?(name) || non_updatable_attribute?(name)
      value = transform_record_value(prod_record, name)
      write_record(sandbox_record, name, value)
    end

    sandbox_record.account_id = Account.current.id
    sandbox_record.shareable_id = Account.current.id if klass.name.eql?('Itil::SharedPicklistValue') && sandbox_record.shareable_type.eql?('Account')
    update_position
    transform_data
  end

  def save_record
    begin
      if model_config.dig(:sneaky_save)
        if sandbox_record.new_record?
          sandbox_record.id = sandbox_record.class.insert(sandbox_record.attributes)
        else
          sandbox_record.update_columns(sandbox_record.changed.index_with { |attr| sandbox_record.send(attr) }) if sandbox_record.changed?
        end
      else
        sandbox_record.save(validate: perform_validation?)
      end
    rescue ActiveRecord::RecordNotUnique => exception
      Rails.logger.info "Sandbox::ReverseSyncWorker RecordNotUnique: account_id: #{Account.current.id} module_name: #{klass.name} prod_record_id: #{prod_record.id} prod_record: #{prod_record.inspect} sandbox_record: #{sandbox_record.inspect}"
      newrelic_begin_rescue { raise exception }
    end
  end

  def create_mapper_data
    return unless @operation.eql?(:create)
    mapper_keys.push(:id)
    mapper_keys.push(:column_name) if prod_record.class.name.eql?("Cmdb::CiTypeField") || prod_record.class.name.eql?("Cmdb::NestedField")
    mapper_keys.each do |key|
      mapper_data = fetch_attr_mapper_data(prod_record, key)
      args = {
        module_name: mapper_data[:mapper_class],
        sb_record_id: custom_mappper_id(sandbox_record, key),
        prod_record_id: custom_mappper_id(prod_record, key),
        account_id: Account.current.prod_account_id,
        workspace_id: Workspace.current.display_id,
        mapper_key: mapper_data[:mapper_key],
        sandbox_account_id: Account.current.id
      }
      SandboxMapping.create(args) if SandboxMapping.find_by(args).blank?
    end
  end

  def custom_mappper_id(record, key)
    return "#{record.ci_type_id}/#{record.read_attribute(key)}" if (record.class.name.eql?("Cmdb::CiTypeField") || record.class.name.eql?("Cmdb::NestedField")) && key.eql?(:column_name)
    record.read_attribute(key)
  end

  def find_sandbox_record
    find_by_params =
      if model_config.dig(:find_by_params).present?
        model_config.dig(:find_by_params).each_with_object({}) do |param, out|
          out[param] = transform_record_value(prod_record, param)
        end
      else
        { id: transform_record_value(prod_record, :id) }
      end

    find_by_params.merge!(account_id: Account.current.id)
    sb_record = Object.const_get(klass.name).find_by(find_by_params)
    sb_record = klass.new if sb_record.blank?
    sb_record
  end

  def validate_uniq_attributes
    @mapper_keys = []
    uniq_attributes = model_config.dig(:uniq_attributes)

    return unless sandbox_record.new_record?

    uniq_attributes.each do |uniq_key|
      query_hsh = {}
      keys = []

      if uniq_key.is_a?(Array)
        uniq_key.each do |key|
          query_hsh.merge!({ key => prod_record.read_attribute(key) })
        end
        keys.concat(uniq_key)
      else
        query_hsh.merge!({ uniq_key => prod_record.read_attribute(uniq_key) })
        keys.push(uniq_key)
      end

      query_hsh.merge!({ account_id: Account.current.id })
      @mapper_keys.concat(keys) if update_uniq_attribute(query_hsh)
    end
  end

  def update_position
    position_config = model_config.dig(:position_config)
    return if position_config.blank? || position_config.dig(:association) || position_computer.blank?

    record_id = sandbox_record.read_attribute(position_config.dig(:read_attribute, :record_id))
    position =
      if position_computer.result.valid?(record_id)
        position_computer.result.position(record_id)
      else
        sandbox_record.new_record? ? position_computer.result.maximum : false
      end

    write_record(sandbox_record, position_config.dig(:read_attribute, :record_pos), position) if position
  end

  def update_uniq_attribute(query_hsh)
    result = Object.const_get(klass.name).where(query_hsh).present?
    query_hsh.delete(:account_id)
    if result
      query_hsh.keys.each { |key| write_record(sandbox_record, key, nil) }
      return true
    end
    query_hsh.keys.each { |key| write_record(sandbox_record, key, prod_record.read_attribute(key)) }
    false
  end

  def skippable_attribute?(name)
    model_config.dig(:skippable_columns)&.include?(name.to_sym) ||
    model_config.dig(:uniq_attributes)&.include?(name.to_sym) ||
    name.to_sym.eql?(:account_id) ||
    Sandbox::ModelConstants::MODEL_FILTER_COLUMNS[@klass.name.to_sym]&.include?(name.to_sym)
  end

  def non_updatable_attribute?(name)
    return false if sandbox_record.new_record? || model_config.dig(:column_property_mapper, name.to_sym, :updatable)
    model_config.dig(:transformable_attributes)&.include?(name.to_sym) || name.eql?('id')
  end

  def pre_processor
    model_config.dig(:before_save_methods).each do |mod_method|
      sandbox_record.safe_send(mod_method)
    end

    model_config.dig(:delete_associated_object).each do |association|
      associated_object = sandbox_record.safe_send(association)
      associated_object.delete if associated_object.present? && sandbox_record.new_record?
    end

    model_config.dig(:set_attribute_value).each do |attribute, value|
      write_record(sandbox_record, attribute, value) if sandbox_record.new_record?
    end
  end

  def valid_save?
    return false if validate_sync_without_parent?
    return model_config.dig(:save_record) if model_config.key?(:save_record)
    sandbox_record.changes.present?
  end

  def transform_data
    return unless model_config.key?(:transformer)
    transformer = Object.const_get("Sandbox::Transformer::#{model_config.dig(:transformer)}").new
    import_mapper.each { |key, value| transformer.instance_variable_set("@#{key}", value.with_indifferent_access) }
    transformer.instance_variable_set('@id', sandbox_record.id)
    transformer.instance_variable_set('@mod', klass.name)
    transformer.instance_variable_set('@prod_record', prod_record)
    operation = sandbox_record.new_record? ? Sandbox::Constants::OPERATION_ADDED : Sandbox::Constants::OPERATION_MODIFIED
    transformer.instance_variable_set('@operation', operation)
    transformer.transform_rs_data(sandbox_record, import_mapper)
  end

  def perform_validation?
    model_config.key?(:perform_validation) ? model_config.dig(:perform_validation) : true
  end

  def validate_sync_without_parent?
    properties = model_config.dig(:validate_sync_without_parent)
    return false if properties.blank?
    query_hsh = {
      id: transform_record_value(sandbox_record, properties[:parent_key]),
      account_id: Account.current.id
    }
    Object.const_get(properties[:parent_class]).find_by(query_hsh).blank?
  end
end

module Sandbox::ReverseSync::Helper
  include Sandbox::ReverseSync::CopyableDataHelper
  include Sandbox::HelperMethods

  def load_ar_data(records, associations)
    records = [records] unless records.respond_to?(:count)
    klass = records.present? && records.first.class
    return unless klass

    records.each do |record|
      associations.each do |association|
        if association.is_a?(Symbol)
          load_ar_data(record.safe_send(association), [])
        elsif association.is_a?(Hash)
          association.each do |k, v|
            load_ar_data(record.safe_send(k), v)
          end
        end
      end
    end
    records.to_a
  end

  def fetch_modified_ids(module_name, transform_to_prod = false)
    modified_ids = fetch_sb_modified_data(module_name).collect(&:sb_record_id)
    modified_ids = modified_ids.map(&:to_i)
    bulk_tranform_value(module_name, modified_ids, transform_to_prod)
  end

  def record_modified?(id, module_name)
    sb_record_id = Account.current.has_sandbox? ? transformed_value(id, module_name, 'import_mapper_info') : id
    find_sb_modified_data(module_name, {sb_record_id: sb_record_id.to_s}).present?
  end

  def find_sb_modified_data(module_name, query_hsh)
    sb_modified_data = fetch_sb_modified_data(module_name)
    sb_modified_data.find do |data|
      data_hsh = data.slice(*query_hsh.keys)
      data_hsh.symbolize_keys.eql?(query_hsh)
    end
  end

  def bulk_tranform_value(module_name, module_ids, transform_to_prod = false, mapper_key = 'import_mapper_info')
    read_attr = transform_to_prod ? :prod_record_id : :sb_record_id
    module_ids = module_ids.map do |id|
      query_hsh = transform_to_prod ? { sb_record_id: id.to_s } : { prod_record_id: id.to_s }
      find_transformed_value(module_name, mapper_key, query_hsh).try(read_attr) || id
    end
    module_ids.collect(&:to_i)
  end

  def find_transformed_value(module_name, mapper_key, query_hsh)
    return if query_hsh.blank?
    transformer_data = fetch_tranformer_data(module_name, mapper_key)

    transformer_data.find do |data|
      data_hsh = data.slice(*query_hsh.keys)
      data_hsh.symbolize_keys.eql?(query_hsh)
    end
  end

  def transformed_value(value, mapper_class, mapper_key, transform_to_prod = false)
    return unless value
    query_hsh = transform_to_prod ? { sb_record_id: value.to_s } : { prod_record_id: value.to_s }
    read_attr = transform_to_prod ? :prod_record_id : :sb_record_id
    find_transformed_value(mapper_class, mapper_key, query_hsh).try(read_attr) || value
  end

  def transform_record_value(record, attr_name, transform_to_prod = false)
    return unless record && attr_name
    return Account.current.id if attr_name.to_sym.eql?(:account_id)

    value = record.read_attribute(attr_name)
    klass_name = record.class.name

    return value unless RS_MODEL_CONFIG.dig(klass_name, :transformable_attributes)&.include?(attr_name.to_sym) || attr_name.to_sym.eql?(:id)
    mapper_data = fetch_attr_mapper_data(record, attr_name.to_sym)

    return value if mapper_data.blank?
    return Account.current.id if mapper_data[:mapper_class].eql?('Account')

    transformed_value(record.read_attribute(attr_name), mapper_data[:mapper_class], mapper_data[:mapper_key], transform_to_prod)
  end

  def fetch_sb_modified_data(module_name)
    module_name = fetch_module_name(module_name)
    @sb_modified_data ||= {}
    @sb_modified_data[module_name] ||= execute_on_sandbox_mapper(:find_arr_list, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, module_name: module_name, prod_record_id: nil })
  end

  def fetch_tranformer_data(module_name, mapper_key)
    module_name = fetch_module_name(module_name)
    @tranformer_data ||= {}
    @tranformer_data[mapper_key] ||= {}
    @tranformer_data[mapper_key][module_name] ||= execute_on_sandbox_mapper(:find_arr_list, {module_name: module_name, mapper_key: mapper_key}, 'sb_record_id = prod_record_id')
  end

  def fetch_module_name(klass_name)
    klass = klass_name.camelize.constantize
    klass_name = Sandbox::Constants::MODULES_NAME_MAPPER.key?(klass.name) ? Sandbox::Constants::MODULES_NAME_MAPPER[klass.name] : klass_name
    Account.current.sandbox_v3? ? klass_name.camelize : klass_name
  end

  def fetch_attr_mapper_data(record, attr_name)
    klass_name = record.class.name
    attr_mapper = RS_MODEL_CONFIG.dig(klass_name, :column_property_mapper)&.dig(attr_name)

    if attr_mapper.blank?
      return {} unless attr_name.eql?(:id)
      mapper_class = record.class.name
      mapper_key = 'import_mapper_info'
    else
      mapper_class = fetch_attr_mapper_class(record, attr_name, attr_mapper)
      mapper_key = attr_mapper[:mapper_key]
    end

    { mapper_key: mapper_key, mapper_class: mapper_class }
  end

  def fetch_attr_mapper_class(record, attr_name, attr_mapper)
    attr_mapper_class = attr_mapper[:mapper_class]
    mapper_class =
      case attr_mapper[:mapper_class_getter_type]
      when :method
        record.safe_send(attr_mapper_class[:method])
      when :parent_object
        record.safe_send(attr_mapper_class[:parent_object]).class.name
      when :parent_mapper_class
        parent_model_name = record.safe_send(attr_mapper_class[:parent_object]).class.name
        RS_MODEL_CONFIG.dig(parent_model_name, :column_property_mapper, attr_name, :mapper_class)
      else
        attr_mapper_class
      end
    mapper_class + attr_mapper[:mapper_class_suffix].to_s
  end

  def write_record(record, attribute, value)
    record.safe_send(:write_attribute, attribute, value)
  end

  def global_only_module?(module_name)
    GLOBAL_ONLY_MODULES.include?(module_name)
  end

  def uniq_key(record)
    klass_name = record.class.name
    position_config = RS_MODEL_CONFIG.dig(klass_name, :position_config)
    return if position_config.blank?
    suffix_key = ''
    position_config[:reorder_scope].each { |attribute| suffix_key += record.read_attribute(attribute).to_s }
    klass_name + suffix_key
  end

  def business_agent_limit_exceeded?(record)
    return false unless record.is_a?(User) && record.business_agent?
    Account.current.subscribed_business_agent_licenses - Account.current.business_agent_count <= 0
  end
end

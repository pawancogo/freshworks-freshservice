module Sandbox::Formserv::ImportHandler

  include Sandbox::Constants
  include Sandbox::Helper::FileHelper
  include Sandbox::Formserv::Utils
  include Sandbox::Utils

  def dump_formserv_object(object, path, file_name, class_name)
    object_as_hash = {}
    if FORMSERV_MODELS_WITH_SCHEMA.include?(class_name)
      mod_filter = MODEL_FILTER_COLUMNS[class_name.to_sym]
      (mod_filter || []).concat(diff_filter(object)) if Thread.current[:v2_diff]
      options = {}
      options[:except] = mod_filter.present? ? mod_filter.concat(FILTER_COLUMNS) : FILTER_COLUMNS
      object_as_hash = object.serializable_hash(options)
      convert_values_to_strings(object_as_hash,class_name)
    end
    # Include form schema.
    object.fields_initialize(false)
    object.include_fields
    object_as_hash.merge!(object.prepare_form_json)
    object_as_hash.deep_symbolize_keys!
    stringify_doc_field_placeholders(object_as_hash)

    convert_safebuffer_to_string_values(object_as_hash, class_name)
    filter_field_and_choices_columns(object_as_hash)
    if Account.current.is_sandbox? && FORMSERV_MODELS_WITH_SCHEMA.include?(class_name)
      handle_field_name(object_as_hash, Account.current.id, Account.current.prod_account_id)
    end

    Thread.current[:sb_acc_available] = @sb_acc_available
    transform_model_data(class_name, object_as_hash, Sandbox::TableInfo::TABLE_DEPENDENCY[class_name], OPERATION_ADDED) if @sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace?
    Thread.current[:sb_acc_available] = nil
    write_to_file(file_name, YAML.dump(object_as_hash), path)
  end

  def diff_filter(object)
    (object.class.method_defined?(:diff_transformable?) && object.diff_transformable?) ? object.dff_ignorable_columns : []
  end

  def import_formserv_table(table_association,path)
    file_regex_path = File.join(path,table_association.underscore,"*.txt")
    absolute_file_paths = Dir[file_regex_path]
    while absolute_file_paths.present?
      file_path = absolute_file_paths.shift
      file_data = YAML.load_file(file_path)
      next if file_data.blank?
      file_data = file_data.with_indifferent_access
      if FORMSERV_MODELS_WITH_SCHEMA.include?(table_association) && !Thread.current[:account_clone]
        sb_acc = Account.current
        handle_field_name(file_data, sb_util_prod_acc_id, sb_acc.id)
      end
      klass_object = ActiveRecord::Base.const_get(table_association).new(file_data)
      klass_object.id = get_id_from_file(file_path)
      if FORMSERV_MODELS_WITH_SCHEMA.include?(table_association)
        response = klass_object.send(:save_to_service)
        Rails.logger.info "Response from formserv is empty for item #{klass_object.name} response #{response.inspect}" and next if response.blank? || response.dig(:item).blank?
        klass_object.service_form_id = response[:item][:docId]
        klass_object.version = response[:item][:version]
        klass_object.class.insert(klass_object.attributes)
      elsif SERVICE_FORM_MODEL.eql?(table_association)
        klass_object.module_id = FormService::Constants::FORM_MODULES[(klass_object.name.split(' ').first.downcase + '_task').to_sym]
        klass_object.save!
      else
        klass_object.save!
      end
    end
  end
end

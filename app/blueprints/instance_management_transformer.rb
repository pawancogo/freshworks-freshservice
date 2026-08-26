# frozen_string_literal: true

class InstanceManagementTransformer < Blueprinter::Transformer
  include ::InstanceManagementClient::DependentConfigurationUtil

  attr_accessor :dependency_hash, :dep_required

  def initialize(options = {})
    @dependency_hash = {}
    @dep_required = options[:dependency]
  end

  def transform(result_hash, object, options = {})
    return result_hash unless dep_required
    result_hash[:dependencies] = dependency_hash[:dependencies]&.uniq
    result_hash.slice!(:dependencies)
    result_hash
  end

  def self.transform_dependency(result_hash, primary_obj, options = {})
    new.transform_dependency(result_hash, primary_obj, options)
  end

  def transform_dependency(result_hash, object, options = {})
    transform(result_hash, object, options)
    dependency_hash[:dependencies]
  end

  # In case of User/Agent delete/forgotten case exist but those should be considered as stale.
  # remove_configuration? method is used to identify such cases and avoid resolve and transform.
  def construct_dependency(model, value = nil, module_type = nil)
    return if model.blank? && value.blank?
    return add_to_skip_resolve_api_name(module_type, value) if model.blank? || model.safe_send(:remove_configuration?)
    return model.safe_send(:entity_api_name) if skip_dependency(model)
    dependency_hash[:dependencies] ||= []
    root = root_model(model)
    return add_to_skip_resolve_api_name(model.safe_send(:configuration_name), model.safe_send(:entity_api_name)) if root.blank?
    model_dep = InstanceManagement::EntityDependencyBlueprint.render_as_hash(root)
    dependency_hash[:dependencies] << model_dep
    model.safe_send(:entity_api_name)
  end

  def construct_remote_dependency_config(field_name, field_value)
    dependency_config_type = InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name.to_sym]&.dup
    return nil if dependency_config_type.blank?

    module_type = dependency_config_type[:module_type]
    entity_type = dependency_config_type[:entity_type]

    construct_remote_dependency(field_value, module_type, entity_type)
  end

  def construct_remote_dependency(field_value, module_type, entity_type, workspace_id: nil)
    Rails.logger.info("[RemoteDependency] Constructing for module_type=#{module_type}, entity_type=#{entity_type}, value=#{field_value}, workspace_id=#{workspace_id}")
    dependency_hash[:dependencies] ||= []

    instance_config = find_or_populate_instance_config(field_value, module_type, entity_type, workspace_id)
    return add_to_skip_resolve_api_name(module_type, field_value) if instance_config.blank?

    model_dep = InstanceManagement::RemoteEntityDependencyBlueprint.render_as_hash(instance_config)
    dependency_hash[:dependencies] << model_dep
    Rails.logger.info("[RemoteDependency] Successfully created dependency: #{instance_config.entity_api_name}")
    { api_name: instance_config.entity_api_name, workspace_api_name: instance_config.workspace_api_name }
  end

  private

  # workspace_id is not used in the local lookup so that existing rows stored against the
  # global workspace (or without a workspace) continue to match; it is only needed by
  # populate_dependent_configuration when we have to ask the remote service for the config.
  def find_or_populate_instance_config(field_value, module_type, entity_type, workspace_id)
    config_condition = {
      entity_type: entity_type,
      module_type: module_type,
      entity_id: field_value
    }

    instance_config = InstanceManagement::InstanceConfiguration.where(config_condition).first
    return instance_config if instance_config.present?

    populate_attrs = config_condition.dup
    populate_attrs[:workspace_id] = workspace_id if workspace_id.present?
    Rails.logger.info("[RemoteDependency] Instance config not found, populating for #{populate_attrs.inspect}")
    populate_dependent_configuration(populate_attrs)
  end

  def add_to_skip_resolve_api_name(module_type, value)
    Workspace.current.skip_resolve_api_name(module_type, value)
    value
  end

  def skip_dependency(model)
    model.respond_to?(:skip_im_dependency, true) ? model.safe_send(:skip_im_dependency) : false
  end

  def root_model(model)
    model.respond_to?(:im_dependency_root) ? model.im_dependency_root : model
  end
end

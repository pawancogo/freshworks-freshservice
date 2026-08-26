class Lego::LegoEntity
  extend Inherits::Entity

  inherits_entity_properties field_class: 'Lego::LegoEntityField'
  include ::InstanceManagement::ConfigurationConcern

  before_save :populate_api_names
  after_save :update_business_object

  def update_business_object
    InstanceManagement::Utils.force_comp_dep { business_object.save } if business_object.present?
  end

  def populate_field_configurations
    return if business_object.blank?
    workspace = Workspace.current || business_object.workspace

    begin
      cur_ws = Workspace.current
      workspace.try(:make_current)

      prev_fields_api_name = workspace.configurations.where(
        parent_entity_api_name: business_object.api_name,
        workspace_api_name: business_object.workspace.api_name,
        parent_module_type: business_object.config_module_type
      ).collect(&:entity_api_name)
      deleted_fields = (prev_fields_api_name - fields.collect(&:api_name)).map { |api_name| Lego::LegoEntityField.new(api_name: api_name) }
      self.class.bulk_handle_configuration(deleted_fields, fields, Lego::LegoEntityField.new.config_module_type)
    ensure
      Workspace.reset_current
      cur_ws.try(:make_current)
    end
  end

  def delete_field_configurations
    self.class.bulk_handle_configuration(fields, [], Lego::LegoEntityField.new.config_module_type)
  end

  def populate_api_names
    return if fields.blank? || business_object.blank?
    fields.each do |field|
      next if field.api_name.present?
      field.api_name = "#{business_object.api_name}#{Itil::BusinessObject::API_NAME_MODULE_SEPARATOR}#{Itil::BusinessObject.api_name_formator(field.name)}"
    end
  end

  def business_object
    @bo ||= (Workspace.current || Account.current).business_objects.find_by(lego_entity_id: id)
  end
end

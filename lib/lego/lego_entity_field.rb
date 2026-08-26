class Lego::LegoEntityField
  extend Inherits::Entity::Field
  inherits_field_properties choice_class: 'Lego::LegoEntityChoice'
  include ::InstanceManagement::ConfigurationConcern

  alias_attribute :api_name, :hint
  alias_attribute :title, :name
  attr_accessor :im_parent

  delegate :workspace_id, :workspace, to: :business_object

  def im_parent
    business_object
  end

  def business_object
    bo_api_name = api_name.split('::')[0]
    @bo ||= Workspace.current.business_objects.find_by(api_name: bo_api_name)
  end

  def config_module_type
    :LegoFieldConfiguration
  end

  def im_visibility
  	false
  end

  def remove_configuration?
    safe_send(:deleted)
  end
end

class ContactFieldChoice < ApplicationRecord
 include Itil::PicklistDisplayid
 include ::InstanceManagementConcerns::SandboxConcern
 include ::InstanceManagementConcerns::ApiNameGenerator
 include ::InstanceManagement::ConfigurationConcern

  self.primary_key = :id
  belongs_to_account
  handle_sandbox_operation parent_module: 'contact_field', parent_column: :contact_field_id
  populate_api_name api_name_generator: ->(instance) { [instance.custom_field.api_name, instance.safe_send(:format_api_name)].compact.join(API_NAME_MODULE_SEPARATOR) }

  stores_custom_field_choice  :custom_field_class => 'ContactField', 
                                :custom_field_id => :contact_field_id

  validates_length_of :value, :in => 1..255

  alias_attribute :title, :value

  def im_visibility
  	false
  end

  def im_parent
  	custom_field
  end
  alias_method :im_dependency_root, :im_parent

  private

  def format_api_name
    self.class.api_name_formator(trim_api_name(value, length: 58))
  end
end

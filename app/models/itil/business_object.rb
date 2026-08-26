# frozen_string_literal: true
class Itil::BusinessObject < ApplicationRecord
  include Itil::BusinessObject::LegoUtil
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Workspace::ModelMethods

  after_destroy :remove_lego_entity
  before_destroy :remove_lego_field_configuration
  after_destroy :handle_lookup_fields
  after_commit :populate_lego_field_api_names, on: [:create, :update]

  self.table_name = 'itil_business_objects'
  self.primary_key = :id
  belongs_to :last_updated_user, class_name: "User", foreign_key: :last_updated_user_id
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  validate :validate_name_uniqueness, if: :should_validate_name_uniqueness?
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }
  alias_attribute :updated_by, :last_updated_user_id

  xss_sanitize only:[:title, :description], plain_sanitizer: [:title, :description]

  def remove_lego_entity
  	delete_lego_entity(lego_entity_id)
  end

  def remove_lego_field_configuration
    InstanceManagement::InstanceConfiguration.remove_child_field_configurations(api_name,
      workspace.try(:api_name),
      config_module_type,
      Lego::LegoEntityField.new.config_module_type)
  end

  def handle_lookup_fields
    nullify_lookup_fields(id)
  end

  def lego_fields
    lego_entity.fields
  end

  def lego_form_options
    lego_entity.form_options
  end

  def lego_entity(reload = false)
    @lego_entity = nil if reload
    @lego_entity ||= load_entity(lego_entity_id)
  end

  def config_module_type
    :BusinessObjectConfiguration
  end

  def blueprinter
    BusinessObjectBlueprint
  end

  def populate_lego_field_api_names
    lego_entity(true).populate_field_configurations
  end

  def format_api_name
    self.class.api_name_formator(trim_api_name(title, length: 178))
  end

  def uniq_item_name?(module_name)
    Sharding.run_on_replica { Workspace.bound_identifier(workspace || Workspace.current).safe_send(module_name).where.not(id: id).exists?(title: title.strip) }
  end

  def should_validate_name_uniqueness?
    title_changed? && !Account.current.old_sandbox?
  end
end

class Itil::SharedPicklistValue < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  self.table_name = "itil_shared_picklist_values"
  include Workspace::ChoiceHelper
  include Itil::PicklistDisplayid
  include DataVersion::Model
  include ::UtilityConcerns::CentralService

  central_publishable central_target: :itil_shared_picklist_value, blueprint: Itil::SharedPicklistValueBlueprint
  validates_presence_of :value
  handle_record_not_unique(index: "index_account_id_shareable_id_shareable_type_value", message: { value: :taken })
  
  belongs_to_account
  belongs_to :shareable, polymorphic: true

  has_many :sub_picklist_values, -> { includes(:item_picklist_values).order(:position) }, as: :shareable, class_name: 'Itil::SharedPicklistValue', dependent: :destroy, inverse_of: :shareable
  has_many :item_picklist_values, -> { order(:position) }, as: :shareable, class_name: 'Itil::SharedPicklistValue', dependent: :destroy, inverse_of: :shareable

  accepts_nested_attributes_for :sub_picklist_values, allow_destroy: true 
  handle_sandbox_operation

  alias_attribute :title, :value
  populate_api_name api_name_generator: ->(instance) { instance.format_api_name }

  DEFAULT_CATEGORY = 1#field_type

  def choices=(c_attr)
    sub_picklist_values.clear
    build_sub_pl(c_attr)
  end

  # used in support Custom Translate by default in CustomLocaleExtractor
  def custom_translatable?
    true
  end

  def translated_value(unescape_html = false)
    unescape_html ? CustomTranslate.unescaped_label(value) : CustomTranslate.label(value)
  end

  def im_visibility
    false
  end

  def im_parent
    shareable.is_a?(Account) ? Helpdesk::TicketField.category_field : shareable
  end

  def im_dependency_root
    Helpdesk::TicketField.category_field
  end

  def format_api_name
    sharable_name = shareable.is_a?(Account) ? nil : shareable&.api_name
    [sharable_name, self.class.api_name_formator(trim_api_name(value, length: 75))].compact.join(API_NAME_MODULE_SEPARATOR)
  end

  def config_module_type
    'ItilSharedPicklistConfiguration'
  end
end

class Helpdesk::PicklistValue < ApplicationRecord
  include Itil::PicklistDisplayid
  include Workspace::ChoiceHelper
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  CHOICE_LENGTH = 120

  belongs_to_account
  self.table_name =  "helpdesk_picklist_values"

  before_validation :strip_value, if: :new_record?

  validates_presence_of :value
  handle_record_not_unique(index: "index_account_id_pickable_type_pickable_id_value", message: { value: :taken })
  validate :choice_length
  
  belongs_to :pickable, polymorphic: true, inverse_of: :picklist_values

  delegate :default?, :custom_translatable?, to: :pickable

  has_many :picklist_values, -> { order(:position) }, as: :pickable, dependent: :destroy, class_name: 'Helpdesk::PicklistValue', inverse_of: :pickable

  has_many :sub_picklist_values, -> { includes(:item_picklist_values).order(:position) }, as: :pickable,
    class_name: 'Helpdesk::PicklistValue', dependent: :destroy, inverse_of: :pickable

  has_many :item_picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Helpdesk::PicklistValue', dependent: :destroy, inverse_of: :pickable

  has_one :section_picklist_mapping, -> { where(picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]) }, 
    class_name: "Helpdesk::SectionPicklistValueMapping", foreign_key: :picklist_id

  has_one :section, class_name: 'Helpdesk::Section', through: :section_picklist_mapping

  accepts_nested_attributes_for :sub_picklist_values, allow_destroy: true
  alias_attribute :title, :value
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  after_save :clear_ticket_type_cache
  handle_sandbox_operation parent_column: :pickable_id

  def choices=(c_attr)
    build_sub_pl(c_attr)
  end

  def admin_pg_array
    [value, value, id, choice_ws_enabled]
  end

  def section_ticket_fields
    section_tkt_fields = []
    unless section.blank?
      picklist_section_fields = section.section_fields.includes(:base_field)
      picklist_section_fields.each do |section_field|
        section_tkt_fields.push(section_field.base_field) if section_field.base_field && !section_field.base_field.archived_field?
      end
    end
    section_tkt_fields
  end

  def audit_changed?
    changed? || previous_changes.present?
  end

  def choices
    sub_picklist_values.collect { |c| [c.value, c.value]}
  end

  def self.with_exclusive_scope(method_scoping = {}, &block) # for account_id in sub_picklist_values query
    with_scope(method_scoping, :overwrite, &block)
  end

  def self.values_by_display_ids(display_ids)
    where(display_id: display_ids, account_id: Account.current.id)
  end

  def translated_value
    CustomTranslate.label(value)
  end

  def parent_module
    pickable_type.underscore
  end

  def im_visibility
    false
  end
  
  def im_parent
    pickable
  end

  def im_dependency_root
    if pickable.is_a?(Helpdesk::TicketField)
      pickable
    else
      pickable.im_dependency_root
    end
  end

  def choice_level(state = 1)
    if pickable.is_a?(Helpdesk::TicketField)
      state
    else
      pickable.choice_level(state + 1)
    end
  end

  private

    def clear_ticket_type_cache
      MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_ticket_types, self.account_id)) if self.pickable.is_a?(Helpdesk::TicketField) && self.pickable.field_type.eql?("default_ticket_type")
    end

    def choice_length
      errors.add(:base, I18n.t('ticket_fields.fields.dropdown_choice_length')) if (new_record? && value.length > CHOICE_LENGTH) || (!new_record? && value_was.length <= CHOICE_LENGTH && value.length > CHOICE_LENGTH)
    end

    def config_module_type
    'TicketPicklistConfiguration'
    end

    def update_dependency_im_configuration
      im_dependency_root.populate_configuration
    end

    def format_api_name
      [pickable&.api_name, self.class.api_name_formator(trim_api_name(value, length: 58))].compact.join(API_NAME_MODULE_SEPARATOR)
    end

    def api_name_scoper
      field_ids = im_dependency_root.class.where(workspace_id: im_dependency_root.workspace_id).collect(&:id)

      choices = Helpdesk::PicklistValue.where(pickable_id: field_ids) # Get initial choices based on field IDs
      return choices if pickable.is_a?(Helpdesk::TicketField) # Return choices if the pickable is a custom field

      sub_choices_ids = choices.ids + field_ids
      sub_choices = Helpdesk::PicklistValue.where(pickable_id: sub_choices_ids) # Get sub-choices based on the initial choices and field IDs
      return sub_choices if choice_level == 2 # Return sub-choices if choice_level is 2

      final_choices_ids = sub_choices.ids + sub_choices_ids
      Helpdesk::PicklistValue.where(pickable_id: final_choices_ids) # Get final choices based on sub-choices, initial choices, and field IDs
    end
end

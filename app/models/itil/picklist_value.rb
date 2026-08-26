class Itil::PicklistValue < ApplicationRecord
  include Itil::PicklistDisplayid
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::ChoiceHelper
  include DataVersion::Model
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include IdGeneratorConcern

  self.table_name = "itil_picklist_values"

  id_generator_options(
    table: 'formserv_field_choice_id_generator',
    mode: :choice,
    redis_key_proc: -> { "#{Redis::RedisKeys.key(:"#{name.parameterize.underscore}_display_id", Account.current.new_choice_display_id_logic? ? (Account.current.is_sandbox? ? Account.current.prod_account_id : Account.current.id) : Account.current.id)}" },
    display_id_column: :display_id,
    enabled: ->(_record) { Account.current.itil_field_id_generator_enabled? }
  )

  before_validation :strip_value, if: :new_record?

  validates_presence_of :value
  validates_uniqueness_of :value, scope: [:account_id, :pickable_id, :pickable_type], if: -> { pickable_id.present? }

  belongs_to_account
  belongs_to :pickable, polymorphic: true, inverse_of: :picklist_values

  has_many :picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Itil::PicklistValue',
    dependent: :destroy, inverse_of: :pickable
  has_many :sub_picklist_values, -> { where("itil_picklist_values.account_id = ?", Account.current.id).includes(:item_picklist_values).order(:position) },
    as: :pickable, class_name: 'Itil::PicklistValue', dependent: :destroy, inverse_of: :pickable
  alias_attribute :picklist_values, :sub_picklist_values
  has_many :item_picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Itil::PicklistValue', dependent: :destroy, inverse_of: :pickable

  accepts_nested_attributes_for :sub_picklist_values, allow_destroy: true

  alias_attribute :title, :value
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  before_destroy :update_change_to_pickable

  handle_sandbox_operation parent_column: :pickable_id

  def choices=(c_attr)
    build_sub_pl(c_attr)
  end

  def admin_pg_array
    [value, value, id, choice_ws_enabled]
  end

  def choices
    sub_picklist_values.collect { |c| [c.value, c.value] }
  end

  def audit_changed?
    changed? || previous_changes.present?
  end

  def translated_value(unescape_html = false)
    unescape_html ? CustomTranslate.unescaped_label(value) : CustomTranslate.label(value)
  end

  # this will be required when move to retaining IDs
  # sub_picklist_values are all in memory anyway
  def nested_audit_changed?
    audit_changed? || sub_picklist_values.any?(&:nested_audit_changed?)
  end

  def self.values_by_display_ids(display_ids)
    where(display_id: display_ids, account_id: Account.current.id)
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
    if pickable.is_a?(Itil::CustomFormField)
      pickable
    else
      pickable.im_dependency_root
    end
  end

  def choice_level(state = 1)
    if pickable.is_a?(Itil::CustomFormField)
      state
    else
      pickable.choice_level(state + 1)
    end
  end

  def virtual_id_supported?
    Account.current.itil_field_id_generator_enabled?
  end

  private

  def update_change_to_pickable
    actual_field = pickable

    while actual_field.is_a?(self.class)
      actual_field = actual_field.pickable
    end

    actual_field.changed_for_audit = true
  end

  def update_version_timestamp
    DataVersion::Account.set(account_id: account_id, entity: pickable.class.name) if DataVersion::Account::PCR_FIELD_VERSION_TYPES_NAME.include?(pickable.class.name)
  end

  def config_module_type
    "#{im_dependency_root.module_name.capitalize}PicklistConfiguration"
  end

  def update_dependency_im_configuration
    im_dependency_root.populate_configuration
  end

  def format_api_name
    [pickable&.api_name, self.class.api_name_formator(trim_api_name(value, length: 58))].compact.join(API_NAME_MODULE_SEPARATOR)
  end

  def api_name_scoper
    field_ids = im_dependency_root.class.where(type: im_dependency_root.type, workspace_id: im_dependency_root.workspace_id).collect(&:id)

    choices = Itil::PicklistValue.where(pickable_id: field_ids) # Get initial choices based on field IDs
    return choices if pickable.is_a?(Itil::CustomFormField) # Return choices if the pickable is a custom field

    sub_choices_ids = choices.ids + field_ids
    sub_choices = Itil::PicklistValue.where(pickable_id: sub_choices_ids) # Get sub-choices based on the initial choices and field IDs
    return sub_choices if choice_level == 2 # Return sub-choices if choice_level is 2

    final_choices_ids = sub_choices.ids + sub_choices_ids
    Itil::PicklistValue.where(pickable_id: final_choices_ids) # Get final choices based on sub-choices, initial choices, and field IDs
  end
end

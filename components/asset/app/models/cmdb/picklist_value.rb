class Cmdb::PicklistValue < ApplicationRecord

  include ::InstanceManagementConcerns::SandboxConcern

  self.table_name = "cmdb_picklist_values"
  CHOICE_COUNT_LIMIT = 10000

  belongs_to_account
  belongs_to :pickable, :polymorphic => true
  has_many :sub_picklist_values, :as => :pickable, :class_name => 'Cmdb::PicklistValue', :dependent => :destroy
  before_validation :normalize_value
  validates_presence_of :value
  validates_uniqueness_of :value, scope: [:account_id, :pickable_id, :pickable_type], if: -> { pickable_id.present? }

  accepts_nested_attributes_for :sub_picklist_values, allow_destroy: true
  validate :pickable_id_choice_limit, on: [:create, :update]
  xss_sanitize only: [:value], plain_sanitizer: [:value]


  handle_sandbox_operation parent_column: :pickable_id

  def choices=(c_attr)
    position = 0
    sub_picklist_values.clear
    c_attr.each do |c|
      position = position + 1
      if c.size > 2 && c[2].is_a?(Array)
        sub_picklist_values.build({value: c[0], choices: c[2], position:  position})
      else
        sub_picklist_values.build({value: c[0], position: position})
      end
    end
  end

  def choices
    sub_picklist_values.collect { |c| [c.value, c.value]}
  end

  def parent_module
    pickable_type.underscore
  end

  def normalize_value
    self.value = value.to_s.strip
  end

  def pickable_id_choice_limit
    Rails.logger.error("#{choice_error_message(pickable.name)} for account id #{Account.current.id}") && errors.add(pickable.name.to_sym, choice_error_message(pickable.name)) if limit_reached?
  end

  def choice_error_message(pickable_name)
    "Cannot add more than #{CHOICE_COUNT_LIMIT} choices for field #{pickable_name}"
  end

  def limit_reached?
    picklist_values_array = picklist_values.to_a
    pickable.present? && pickable.class.name == 'Cmdb::CiTypeField' && (picklist_values_array.size) >= CHOICE_COUNT_LIMIT
  end

  def picklist_values
    return [] if pickable.blank?
    Cmdb::PicklistValue.includes(:pickable).where(pickable_id: pickable.id)
  end
end

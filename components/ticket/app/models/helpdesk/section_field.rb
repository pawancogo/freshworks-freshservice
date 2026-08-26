class Helpdesk::SectionField < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern

  include ::Ticket::TicketField::Memcache
  include DataVersion::Model

  self.primary_key = :id
  self.table_name = "helpdesk_section_fields"

  after_commit :clear_section_fields_cache
  after_commit :update_dependency_im_configuration, on: [:create, :update]

  belongs_to_account
  belongs_to :base_field, :polymorphic => true
  belongs_to :section

  scope :section_fields_with_field_values_mapping, -> { includes([:base_field, { section: [:ticket_parent_field, section_picklist_mappings: :ticket_picklist_value]}]) }

  validates_presence_of :base_field_id, :base_field_type
  handle_sandbox_operation parent_module: 'helpdesk/section', parent_column: :section_id

  def self.active_field_ids
    includes(:base_field).map { |sec_field| sec_field.base_field_id if sec_field.base_field && !sec_field.base_field.archived_field? }.compact
  end

  def self.bo_lookup_field_conditions
    includes(:base_field).each_with_object({}) do |sec_field, condition_hash|
      field = sec_field.base_field
      condition_hash[field.id] = field.lookup_condition_fields if field && !field.archived_field? && field.bo_lookup?
    end
  end

  def self.active_ws_section_fields
    includes(:base_field).each_with_object([]) do |sec_field, arr|
      arr << sec_field if sec_field.base_field&.workspace&.draft_or_active?
    end
  end

  def update_dependency_im_configuration
    base_field&.populate_configuration
    base_field&.section_parent_field&.populate_configuration
  end
end

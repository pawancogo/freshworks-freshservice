class Helpdesk::Section < ApplicationRecord

  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  self.primary_key = :id
  self.table_name = "helpdesk_sections"

  SECTION_TYPES = { ticket: 1, problem: 2, change: 3, release: 4 }.freeze

  xss_sanitize  :only => [:label], :plain_sanitizer => [:label]

  delegate :default?, to: :ticket_parent_field
  
  belongs_to_account
  has_many :section_fields, -> { order(:position) }, dependent: :destroy
  has_many :section_picklist_mappings, class_name: 'Helpdesk::SectionPicklistValueMapping', dependent: :destroy
  belongs_to :ticket_parent_field, class_name: 'Helpdesk::TicketField', foreign_key: :field_id # we should change this later when we support sections for other modules
  
  validates_presence_of :label
  validates_uniqueness_of :label, scope: [:account_id, :field_type], case_sensitive: false
  alias_attribute :title, :label

  accepts_nested_attributes_for :section_picklist_mappings, allow_destroy: true
  accepts_nested_attributes_for :section_fields, allow_destroy: true
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.label) }

  handle_sandbox_operation parent_module: 'helpdesk/ticket_field', parent_column: :field_id

  SECTION_TYPES.each do |k, v|
    scope "#{k}_sections".to_sym, -> { where(field_type: v) }
  end

  RESERVED_LABELS = ['Major incident default fields'].freeze

  validate :validate_label_not_reserved

  # used in support Custom Translate by default in CustomLocaleExtractor
  # As we can add the section only in the custom dropdown field so retuning true
  def custom_translatable?
    true
  end

  # Array of label's can be used to reserve section labels for future purpose.
  def validate_label_not_reserved
    return if Account.current.features.major_incident?
    errors.add(:label, 'is a reserved label and cannot be used.') if RESERVED_LABELS.include?(label)
  end

  def required_section_fields
    section_fields.each_with_object([]) do |field, array|
      array << field.base_field if field.base_field && required_field?(field.base_field) && !field.base_field.archived_field?
    end
  end

  private

  def required_field?(field)
    if field.field_type.eql?('custom_content')
      User.current.customer? ? field.editable_in_portal : field.field_options['visible_to_agents']
    else
      User.current.customer? ? field.required_in_portal : field.required
    end
  end

  def config_module_type
    'HelpdeskSectionConfiguration'
  end
end

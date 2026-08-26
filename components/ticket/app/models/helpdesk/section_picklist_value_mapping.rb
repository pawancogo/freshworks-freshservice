class Helpdesk::SectionPicklistValueMapping < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern

  self.primary_key = :id  

  PICKLIST_TYPE = { helpdesk: 1, itil: 2 }.freeze
            
  belongs_to_account
  belongs_to :section
  # belongs_to :helpdesk_picklist_value,  :class_name => "Helpdesk::PicklistValue", :foreign_key => 'picklist_id'
  belongs_to :ticket_picklist_value, :class_name => "Helpdesk::PicklistValue", :foreign_key => 'picklist_id'

  validates_uniqueness_of :picklist_id, :scope => [:account_id, :picklist_type]
  handle_sandbox_operation parent_module: 'helpdesk/section', parent_column: :section_id

  # Defines a scope for section and picklist type
  # ticket_parent_field may have two instance Helpdesk::TicketField or Itil::CustomFormField
  PICKLIST_TYPE.each do |k, v|
    scope "#{k}_type".to_sym, -> { where(picklist_type: v) }
  end
end

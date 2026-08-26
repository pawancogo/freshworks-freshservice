# frozen_string_literal: false

class AttachmentMapping < ApplicationRecord
  self.primary_key = :id

  belongs_to_account
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', inverse_of: :attachment_mappings
  belongs_to :attachment, class_name: 'Helpdesk::Attachment', inverse_of: :attachment_mapping

  handle_record_not_unique(index: 'index_attachment_mappings_on_acc_ticket_attachment', message: { attachment_id: :taken })
end

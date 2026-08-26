# frozen_string_literal: true

# Represents a STANDALONE_ATTACHMENT_TYPE UserDraft for polymorphic shared attachments.
# This model does not have a dedicated table.
class UserDraft < ApplicationRecord
  has_many :shared_attachments, as: :shared_attachable, class_name: 'Helpdesk::SharedAttachment', dependent: :destroy
end

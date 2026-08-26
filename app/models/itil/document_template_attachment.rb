# frozen_string_literal: false
# This class is added to support sandbox for Document Template
module Itil
  class DocumentTemplateAttachment < Itil::Attachment
    self.table_name = :itil_attachments
  end
end

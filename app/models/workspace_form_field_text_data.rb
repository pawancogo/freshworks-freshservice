# frozen_string_literal: true

# This model Represents the custom field's textual data for Client.
# This can't be interacted directly. It is internally used by the WorkspaceForm.
class WorkspaceFormFieldTextData < ApplicationRecord
  self.table_name = 'workspace_field_text_data'
  self.primary_key = :id

  belongs_to_account


  BLOB_COLUMNS = {
    blob: { limit: 25, column_name: 'cf_blob', start_index: 1 }
  }.freeze

  # This should points parent Workspace model once ITSM adopts formserv based form.
  stores_field_data parent_id: 'workspace_id', parent_class: 'Client', parent_name: 'workspace',
                    form_id: 'workspace_form_id', form_class: 'WorkspaceForm', form_name: 'workspace_form'

  def blob
    read_attribute(:blob) || {}
  end
end

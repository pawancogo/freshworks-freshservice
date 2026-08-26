# frozen_string_literal: true

# This model Represents the custom field's non-text data for Client.
# This can't be interacted directly. It is internally used by the WorkspaceForm.
class WorkspaceFormFieldData < ApplicationRecord
  self.table_name = 'workspace_field_data'
  self.primary_key = :id

  belongs_to_account


  # This should points parent Workspace model once ITSM adopts formserv based form.
  stores_field_data parent_id: 'workspace_id', parent_class: 'Client', parent_name: 'workspace',
                    form_id: 'workspace_form_id', form_class: 'WorkspaceForm', form_name: 'workspace_form'
end

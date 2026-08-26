# frozen_string_literal: true
module Software::SaasActionConstants
  SERVICE_ITEM_FIELD = [requested_item_value_attributes: {}]
  SAAS_ACTION_FIELDS = %w(application_id user_ids aktion)

  SAAS_ACTION_CATEGORY = { name: 'SaaS Management' }.freeze
  SAAS_ACTION_SERVICE_ITEM = {
    name:  'SaaS Action',
    description: 'Request to initiate action on underutilized SaaS Applications',
    short_description: 'Initiate actions on users not fully utilizing SaaS licenses or accessing SaaS Applications'
  }.freeze
  SAAS_ACTION_ITEM_FIELDS = [
    { label: 'Application Name', description: '', field_type: 'custom_text', position: 1, visible_in_portal: 1, required: true },
    { label: 'App Actions', description: '', field_type: 'custom_dropdown', position: 2, choices: ['Deprovision User', 'Notify - Low Usage', 'Notify - Compliance Violation', 'Notify - Deprovision User'], visible_in_portal: 1, required: true },
    { label: 'Reason', description: '', field_type: 'custom_text', position: 3, visible_in_portal: 1 },
    # TO-DO: Config Name & Source fields
  ].deep_freeze
  SAAS_ACTION_SUPPORTED_FIELD_TYPES = %w(custom_text custom_checkbox custom_decimal custom_url custom_paragraph custom_number custom_date)

  class << self
    def saas_action_category
      SAAS_ACTION_CATEGORY.dup.merge(workspace_id: Workspace.primary_workspace.try(:display_id))
    end
  end
end

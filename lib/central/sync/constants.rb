# frozen_string_literal: true
module Central::Sync::Constants
  MAX_IDS_LIMIT = 1000
  MAX_HOURS = 24
  MAX_TIME_RANGE = MAX_HOURS * 60 * 60
  SYNC_MODELS = %w(ticket time_sheet change ticket_status group status approval department task release problem cmdb_location ci_type config_item catalog_category catalog_item category folder article helpdesk_access group_access requester_access tag tag_use survey survey_result ticket_field nested_ticket_field ci_type_field nested_field problem_field change_field release_field ticket_source itil_nested_field agent account user requested_item requested_document catalog_item_form_field cmdb_contract contract_renewal contract_type contract_type_field application vendor contract_static_property time_sheet_form purchase_order purchase_order_item purchase_order_static_property purchase_order_form email_config contact_field application_category application_installation application_source application_user application_user_source application_form application_static_property time_off_request).freeze
  PIPELINE = %w(central sqs all).freeze
  ACROSS_LIMIT_KEY = 'ACROSS_LIMIT'
  MAX_BATCH_LIMIT_KEY = 'MAX_BATCH_LIMIT'
  CURRENT_OBJECTS_KEY = 'CURRENT'
  CUSTOM_FIELD_MODULE_MAPPING = {change: 'Itil::ChangeField', problem: 'Itil::ProblemField', release: 'Itil::ReleaseField' }.stringify_keys.freeze
  RESYNC_META = 'analytics'
end

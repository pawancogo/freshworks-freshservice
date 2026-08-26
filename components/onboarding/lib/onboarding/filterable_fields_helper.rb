# frozen_string_literal: true
module Onboarding::FilterableFieldsHelper
    include FormService::EmpOnboardingConstants
    def format_filterable_fields
      [
        {
          id: 1,
          name: 'requester_id',
          label: I18n.t("js_translations.employee_onboarding.request_fields.initiator"),
          choices: get_choices('requester'),
          field_type: 'default_requester',
          position: 1,
          default_field: true
        },
        {
          id: 2,
          name: 'ticket_id',
          label: I18n.t("js_translations.employee_onboarding.request_fields.parent_ticket_id"),
          choices: get_choices('ticket_id'),
          field_type: 'default_text',
          position: 2,
          default_field: true
        },
        {
          id: 3,
          name: 'status',
          label: I18n.t("js_translations.employee_onboarding.request_fields.request_status"),
          choices: get_choices('status'),
          field_type: 'default_status',
          position: 3,
          default_field: true
        }
      ]
    end
  
    private
  
    def get_choices(name)
      case name
      when 'status' then
        STATUS_BY_KEY.collect { |id, val| { id: id, value: I18n.t("support.employee_onboarding.index.onboarding_ticket_status.#{val}") } }
      else
        []
      end
    end
end

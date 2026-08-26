# frozen_string_literal: true

# rubocop:disable all
module JourneyHelper
  ERROR_RESPONSES = {
    500 => { message: "Internal server error", error_type: "INTERNAL_SERVER_ERROR" },
    403 => { message: "Feature not available", error_type: "FORBIDDEN" },
    401 => { message: "You are not Authorized", error_type: "UNAUTHORIZED" }
  }.freeze

  def handle_response(status_code, data, resource_type)
    return error_response(status_code) unless status_code == 200
    success_response(data, resource_type)
  end

  def error_response(status_code)
    return unless ERROR_RESPONSES[status_code]
    ERROR_RESPONSES[status_code].merge(errors: [])
  end

  def success_response(data, resource_type)
    {
      status: 200,
      message: "#{resource_type.capitalize} loaded successfully",
      response_data: format_response_data(data, resource_type)
    }.with_indifferent_access
  end

  def format_response_data(data, resource_type)
    resource_key = (resource_type == 'journeyConfigs' ? 'journeyConfigs' : 'data')
    {
      "#{resource_key}" => data || send("sample_#{resource_type.underscore}"),
      meta_data: {
        current_page: 1,
        total_pages: 1,
        total_items: (data || send("sample_#{resource_type.underscore}")).size,
        page_size: 50
      }
    }
  end

  def journeys_data(status_code, journey_configs = nil)
    handle_response(status_code, journey_configs, 'journeyConfigs')
  end

  def journeys_ids(status_code, journey_configs = nil)
    handle_response(status_code, journey_configs, 'journeyConfigs')
  end

  def activities_data(status_code, activity_configs = nil)
    handle_response(status_code, activity_configs, 'activities')
  end

  def placeholders_data(status_code, placeholder_configs = nil)
    handle_response(status_code, placeholder_configs, 'placeholders')
  end

  def associated_journey_data(status_code, associated_journeys = nil)
    return error_response(status_code) unless status_code == 200
    {
      status: 200,
      message: "Ticket data loaded successfully"
    }.merge(associated_journeys || sample_associated_journeys).with_indifferent_access
  end

  def sample_journey_configs
    [
      {
        id: 1,
        journey_id: 101,
        account_id: 1,
        name: "L3 Onboarding",
        status: "PUBLISHED",
        journey_type_id: 1,
        journey_type_name: "Employee Onboarding"
      },
      {
        id: 2,
        journey_id: 102,
        account_id: 1,
        name: "L4 Onboarding",
        status: "PUBLISHED",
        journey_type_id: 1,
        journey_type_name: "Employee Onboarding"
      },
      {
        id: 3,
        journey_id: 103,
        account_id: 1,
        name: "L3 Offboarding",
        status: "PUBLISHED",
        journey_type_id: 2,
        journey_type_name: "Employee Offboarding"
      },
      {
        id: 4,
        journey_id: 104,
        account_id: 1,
        name: "L4 Offboarding",
        status: "PUBLISHED",
        journey_type_id: 2,
        journey_type_name: "Employee Offboarding"
      }
    ]
  end

  def sample_activities
    [
      {
        "label": "emp journey 1",
        "id": 1,
        "name": "emp journey 1",
        "type": "INITIATOR_FORM"
      },
      {
        "label": "emp journey 2",
        "id": 2,
        "name": "emp journey 2",
        "type": "INITIATOR_FORM"
      },
      {
        "label": "emp journey 3",
        "id": 3,
        "name": "emp journey 3",
        "type": "INITIATOR_FORM"
      }
    ]
  end

  def sample_placeholders
    [
      {
        "id": "field1",
        "name": "cf_user_name",
        "type": 1001,
        "column_name": "cf_str1",
        "label": "user name",
        "placeholder": "activity_form.activtiy_name.cf_user_name",
        "required": true
      },
      {
        "id": "field2",
        "name": "cf_user_name_1",
        "type": 1001,
        "column_name": "cf_str2",
        "label": "user name 2",
        "placeholder": "initiator_form.cf_user_name_1",
        "required": false
      }
    ]
  end

  def sample_associated_journeys
    {
      "journey_request": {
          "id": 1,
          "journey_config_id": 10,
          "journey_id": 101
      },
      "journey_data": {
        "initiator_form": {
          "cf_field_name": "",
          "cf_requesters": { id: 1, name: "Support" },
          "cf_date_with_time": "2025-01-28T00:00:00+05:30",
          "cf_email": "test.abc@freshworks.com",
          "cf_dropdown_location": "India"
        },
        "activity_name": {
          "cf_checkbox": true,
          "cf_attachments": {
          },
          "cf_lookup_field": {
          }
        }
      }
    }
  end
end
# rubocop:enable all

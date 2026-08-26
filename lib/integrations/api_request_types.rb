# frozen_string_literal: true
module Integrations
  module ApiRequestTypes
    APPS_MIGRATED_TO_INTERNAL_FETCH = ['jira']

    REQUEST_TYPES = {
      jira: {
        fetch_projects: {
          rest_url: 'rest/api/2/project/{{project_key}}',
          method: 'get',
          permitted_keys: %w[project_key]
        },
        fetch_issue: {
          rest_url: 'rest/api/latest/issue/{{issue_id}}',
          method: 'get',
          permitted_keys: %w[issue_id]
        },
        fetch_onprem_fields_of_issue: {
          rest_url: 'rest/api/2/issue/createmeta?expand=projects.issuetypes.fields&projectIds={{project_id}}&issuetypeIds={{issue_type_id}}',
          method: 'get',
          permitted_keys: %w[project_id issue_type_id]
        },
        fetch_cloud_fields_of_issue: {
          rest_url: 'rest/api/2/issue/createmeta/{{project_id}}/issuetypes/{{issue_type_id}}',
          method: 'get',
          permitted_keys: %w[project_id issue_type_id]
        },
        get_assignable_users: {
          rest_url: 'rest/api/2/user/assignable/search?project={{project_key}}&maxResults=1000&{{query_string}}={{search_text}}',
          method: 'get',
          permitted_keys: %w[project_key query_string search_text]
        }
      }
    }
  end
end

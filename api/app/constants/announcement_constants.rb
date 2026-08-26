# frozen_string_literal: true
module AnnouncementConstants
  CREATE_FIELDS = [ :title, :body_html, :visible_from, :visible_till, :visibility,
                    :additional_emails, :send_email, :visible_in_portal, :grouped_visibility_options,
                    :departments, :groups, :agent_groups, :workspace_id,
                    {
                      additional_config: [
                        :email_all_audience,
                        {
                          slack: [:workspace_id, :channel_ids, :send_as, :enabled]
                        }
                      ]
                    }
                  ]
  UPDATE_FIELDS = (CREATE_FIELDS | %w(id resend_email)).freeze
  PRIVATE_API_FIELDS = %w(agent_group_ids department_ids group_ids).freeze

  MSP_CREATE_FIELDS = [ :title, :body_html, :visible_from, :visible_till, :visibility, :visible_to_workspace_ids,
                        :additional_emails, :send_email, :visible_in_portal, :grouped_visibility_options,
                        :groups, :agent_groups, { additional_config: [ :email_all_audience] }
                      ]
  MSP_UPDATE_FIELDS = (MSP_CREATE_FIELDS | %w(id resend_email)).freeze
  MSP_PRIVATE_API_FIELDS = %w(agent_group_ids group_ids).freeze

  CLEAN_PARAMS = {
    visible_from: :planned_start_date,
    visible_till: :planned_end_date,
    additional_emails: :cc_list,
    groups: :group_accessibles,
    departments: :department_accessibles,
    agent_groups: :agent_group_accessibles,
    group_ids: :group_accessibles,
    department_ids: :department_accessibles,
    agent_group_ids: :agent_group_accessibles,
    visible_to_workspace_ids: :workspace_accessibles
  }.deep_freeze

  INDEX_WS_PARAMS = %w(state workspace_id).freeze
  PRIVATE_API_INDEX_PARAMS = (INDEX_WS_PARAMS | %w(include)).freeze
  VALID_INCLUDES = %w(user department group agent_group).freeze

  MSP_VALID_INCLUDES = %w(user group agent_group).freeze
end

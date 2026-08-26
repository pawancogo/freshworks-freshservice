# frozen_string_literal: true
module Helpdesk
  module ApiActivitiesConstants
    INDEX_FIELDS = %w(since_id before_id format version)
    DEFAULT_PAGE_LIMIT = 30

    # NAME                                                    TYPE                            ACTION

    TICKETS_SUMMARY = [
      ['tickets_status_change',                               :property_update,               nil],
      ['tickets_priority_change',                             :property_update,               nil],
      ['tickets_urgency_change',                              :property_update,               nil],
      ['tickets_impact_change',                               :property_update,               nil],
      ['tickets_source_change',                               :property_update,               nil],
      ['tickets_ticket_type_change',                          :property_update,               nil],
      ['tickets_category_change',                             :property_update,               nil],
      ['tickets_sub_category_change',                         :property_update,               nil],
      ['tickets_item_category_change',                        :property_update,               nil],
      ['tickets_assigned_to_nobody',                          :property_update,               :responder_id],
      ['tickets_reassigned',                                  :property_update,               :responder_id],
      ['tickets_assigned',                                    :property_update,               :responder_id],
      ['tickets_group_change',                                :property_update,               :group],
      ['tickets_group_change_none',                           :property_update,               :group],
      ['tickets_department_updated',                          :property_update,               :department],
      ['tickets_due_date_updated',                            :property_update,               :due_by],
      ['tickets_planned_start_date_change',                   :property_update,               :planned_start_date],
      ['tickets_planned_end_date_change',                     :property_update,               :planned_end_date],
      ['tickets_planned_effort_change',                       :property_update,               :planned_effort],
      ['tickets_deleted',                                     :deleted,                       nil],
      ['tickets_schedule_meeting',                            :schedule_meeting,              nil],
      ['tickets_restored',                                    :restored,                      nil],
      ['tickets_timesheet_new',                               :tickets_timesheet,             :timesheet_new],
      ['tickets_timesheet_timer_started',                     :tickets_timesheet,             :timesheet_timer_started],
      ['tickets_timesheet_timer_stopped',                     :tickets_timesheet,             :timesheet_timer_stopped],
      ['tickets_new_ticket',                                  :new_ticket,                    nil],
      ['tickets_conversation_out_email',                      :note,                          :conversation_out_email],
      ['tickets_conversation_out_email_private',              :note,                          :conversation_out_email_private],
      ['tickets_conversation_out_email_private_note_reply',    :note,                         :conversation_out_email_private_note_reply],
      ['tickets_conversation_out_email_private_note_fwd',      :note,                         :conversation_out_email_private_note_fwd],
      ['tickets_conversation_in_email',                       :note,                          :conversation_in_email],
      ['tickets_conversation_note',                           :note,                          :conversation_note],
      ['tickets_conversation_cssurvey',                       :note,                          :conversation_cssurvey],
      ['tickets_execute_scenario',                            :execute_scenario,              nil],
      ['tickets_ticket_merge',                                :ticket_merge_target,           :ticket_merge_target],
      ['tickets_ticket_split',                                :ticket_split_source,           :ticket_split_source],
      ['tickets_logged_user_ticket',                          :logged_user_ticket,            :logged_user],

      ['incident_caused_by_detached_from_change',             :incident_caused_detach,        :itil_comment_content],
      ['incident_caused_by_linked_to_change',                 :incident_caused_link,          :itil_comment_content],
      ['incident_detached_from_problem',                      :incident_detach_problem,       :itil_comment_content],
      ['incident_initiate_detached_from_change',              :incident_initiate_detach,      :itil_comment_content],
      ['incident_initiate_linked_to_change',                  :incident_initiate_link,        :itil_comment_content],
      ['incident_linked_to_problem',                          :incident_link_problem,         :itil_comment_content],
      ['incident_detached_from_project',                      :incident_detach_project,       :activity_data],
      ['incident_linked_to_project',                          :incident_link_project,         :activity_data]
    ]

    REQUESTED_ITEM_SUMMARY = [
      ['requested_item_deleted',                              :requested_item_deleted,        nil],
      ['requested_item_initial',                              :requested_item_initial,        nil],
      ['requested_item_stage',                                :requested_item_stage,          :activity_data]
    ]

    SOLUTIONS_SUMMARY = [
      ['solutions_new_solution',                              :new_solution,                  nil]
    ]

    USER_SUMMARY = [
      ['forget',                                              :user_forget,                   nil],
      ['opt_in_for_analytics',                                :user_analytics_in,             nil],
      ['opt_out_of_analytics',                                :user_analytics_out,            nil]
    ]

    CONFIG_ITEM_SUMMARY = [
      ['config_item_ci_association_associated',               :ci_associated,                 :ci_path],
      ['config_item_ci_association_deleted',                  :association_deleted,           :ci_path],
      ['config_item_ci_association_dissociated',              :ci_dissociated,                :ci_path],
      ['config_item_deleted',                                 :deleted,                       :activity_data],
      ['config_item_department_assigned_to_none',             :department_assigned,           :ci_department],
      ['config_item_department_assigned',                     :department_assigned,           :ci_department],
      ['config_item_department_reassigned',                   :department_reassigned,         :ci_department],
      ['config_item_group_assigned_to_none',                  :group_assigned,                :ci_group],
      ['config_item_group_assigned',                          :group_assigned,                :ci_group],
      ['config_item_group_reassigned',                        :group_assigned,                :ci_group],
      ['config_item_impact_changed',                          :impact_changed,                :activity_data],
      ['config_item_location_assigned_to_none',               :location_assigned,             :activity_data],
      ['config_item_location_assigned',                       :location_assigned,             :activity_data],
      ['config_item_location_reassigned',                     :location_reassigned,           :activity_data],
      ['config_item_new_item',                                :new_item,                      :config_item],
      ['config_item_new_relationship_with_type',              :new_relationship,              :activity_data],
      ['config_item_new_relationship',                        :new_relationship,              :activity_data],
      ['config_item_relationship_deleted_with_type',          :relationship_deleted,          :activity_data],
      ['config_item_relationship_deleted',                    :relationship_deleted,          :activity_data],
      ['config_item_state_changed',                           :state_changed,                 :ci_state],
      ['config_item_user_assigned_to_none',                   :user_assigned,                 :ci_responder],
      ['config_item_user_assigned',                           :user_assigned,                 :ci_responder],
      ['config_item_user_reassigned',                         :user_assigned,                 :ci_responder]
    ]

    CONTRACT_SUMMARY = [
      ['contract_active_delegatee',                           :active_delegatee,              :delegatee],
      ['contract_active',                                     :active,                        :activity_data],
      ['contract_approved_delegatee',                         :approved_delegatee,            :delegatee],
      ['contract_approved_extension',                         :approved_extension,            :activity_data],
      ['contract_approved_renewal',                           :approved_renewal,              :activity_data],
      ['contract_approved',                                   :approved,                      :activity_data],
      ['contract_cancelled',                                  :cancelled,                     :activity_data],
      ['contract_custom_status_custom_status1',               :custom_status1,                nil],
      ['contract_custom_status_custom_status3',               :custom_status3,                nil],
      ['contract_custom_status_custom_status4',               :custom_status4,                nil],
      ['contract_custom_status_custom_status5',               :custom_status5,                nil],
      ['contract_decline_esign',                              :decline_esign,                 :activity_data],
      ['contract_deleted',                                    :deleted,                       :activity_data],
      ['contract_draft',                                      :draft,                         :activity_data],
      ['contract_esigned',                                    :esigned,                       :activity_data],
      ['contract_expired_extension',                          :expired_extension,             :activity_data],
      ['contract_expired_new_item',                           :expired_new_item,              :activity_data],
      ['contract_expired_renewal',                            :expired_renewal,               :activity_data],
      ['contract_expired',                                    :expired,                       :activity_data],
      ['contract_extension',                                  :extension,                     :activity_data],
      ['contract_new_item',                                   :new_item,                      :activity_data],
      ['contract_pending_esign',                              :pending_esign,                 :activity_data],
      ['contract_pending',                                    :pending,                       :activity_data],
      ['contract_rejected_delegatee',                         :rejected_delegatee,            :delegatee],
      ['contract_rejected',                                   :rejected,                      :activity_data],
      ['contract_renewal',                                    :renewal,                       :activity_data],
      ['contract_status_changed',                             :status_changed,                :activity_data],
      ['contract_status_esign',                               :status_esign,                  :activity_data]
    ]

    ANNOUNCEMENT_SUMMARY = [
      ['announcement_delete_topic',                           :delete_topic,                  :activity_data],
      ['announcement_new_topic',                              :new_topic,                     :activity_data]
    ]

    ITIL_NOTE_SUMMARY = [
      ['note_deleted',                                        :itil_note_deleted,             :itil_comment_content],
      ['note',                                                :itil_note_added,               :itil_comment_content]
    ]

    ITIL_TASK_SUMMARY = [
      ['task_assigned_to_nobody',                             :task_assigned_nobody,          :itil_comment_content],
      ['task_assigned',                                       :task_assigned,                 :itil_task_assignment],
      ['task_deleted',                                        :task_deleted,                  :itil_comment_content],
      ['task_restored_short',                                 :task_restored,                 :itil_comment_content],
      ['task_due_date_change',                                :task_due_date_change,          :itil_task_due_date],
      ['task_new_task',                                       :task_new,                      :itil_comment_content],
      ['task_reassigned',                                     :task_reassigned,               :itil_task_assignment],
      ['task_planned_start_date_change',                      :task_planned_start_date_change, :itil_task_planned_attrs],
      ['task_planned_end_date_change',                        :task_planned_end_date_change,  :itil_task_planned_attrs],
      ['task_planned_effort_change',                          :task_planned_effort_change,    :itil_task_planned_attrs],
      ['task_status_change',                                  :task_status_change,            :itil_task_status],
      ['task_group_change',                                   :task_group_change,             :group]
    ]

    CHANGE_SUMMARY = [
      ['changes_timesheet_new',                               :changes_timesheet,             :timesheet_new],
      ['rollout_plan_deleted',                                :rollout_plan_deleted,          nil],
      ['rollout_plan_new_plan',                               :rollout_plan_added,            nil],
      ['backout_plan_deleted',                                :backout_plan_deleted,          nil],
      ['backout_plan_new_plan',                               :backout_plan_added,            nil],
      ['change_impact_deleted',                               :impact_deleted,                nil],
      ['change_impact_new_impact',                            :impact_added,                  nil],
      ['change_reason_deleted',                               :reason_deleted,                nil],
      ['change_reason_new_reason',                            :reason_added,                  nil],
      ['change_assigned_to_nobody',                           :property_update,               :responder_id],
      ['change_assigned',                                     :property_update,               :responder_id],
      ['change_category_change',                              :property_update,               nil],
      ['change_change_type_change',                           :property_update,               nil],
      ['change_deleted',                                      :deleted,                       nil],
      ['change_department_update',                            :property_update,               :department],
      ['change_detached_from_release',                        :change_detach_release,         :itil_comment_content],
      ['change_group_change',                                 :property_update,               :group],
      ['change_group_change_none',                            :property_update,               :group],
      ['change_impact_change',                                :property_update,               nil],
      ['change_item_category_change',                         :property_update,               nil],
      ['change_linked_to_release',                            :change_link_release,           :itil_comment_content],
      ['change_linked_to_problem',                            :change_link_problem,           :itil_comment_content],
      ['change_detached_from_problem',                        :change_detach_problem,         :itil_comment_content],
      ['change_logged_user_change',                           :logged_user_change,            :logged_user],
      ['change_new_change',                                   :new_change,                    nil],
      ['change_planned_end_date_change',                      :property_update,               :date_change],
      ['change_planned_start_date_change',                    :property_update,               :date_change],
      ['change_planned_effort_change',                        :property_update,               :planned_effort],
      ['change_priority_change',                              :property_update,               :nil],
      ['change_reassigned',                                   :property_update,               :responder_id],
      ['change_restored_short',                               :restored,                      nil],
      ['change_risk_type_change',                             :property_update,               nil],
      ['change_status_change',                                :property_update,               nil],
      ['change_sub_category_change',                          :property_update,               nil],
      ['change_detached_from_project',                        :change_detach_project,         :activity_data],
      ['change_linked_to_project',                            :change_link_project,           :activity_data]
    ]

    PROBLEM_SUMMARY = [
      ['problems_timesheet_new',                              :problems_timesheet,            :timesheet_new],
      ['problem_article_deleted',                             :article_deleted,               nil],
      ['problem_article_new_article',                         :article_added,                 nil],
      ['problem_cause_deleted',                               :cause_deleted,                 nil],
      ['problem_cause_new_cause',                             :cause_added,                   nil],
      ['problem_impact_deleted',                              :impact_deleted,                nil],
      ['problem_impact_new_impact',                           :impact_added,                  nil],
      ['problem_symptom_deleted',                             :symptom_deleted,               nil],
      ['problem_symptom_new_symptom',                         :symptom_added,                 nil],
      ['problem_assigned_to_nobody',                          :property_update,               :responder_id],
      ['problem_assigned',                                    :property_update,               :responder_id],
      ['problem_category_change',                             :property_update,               nil],
      ['problem_deleted',                                     :deleted,                       nil],
      ['problem_department_update',                           :property_update,               :department],
      ['problem_detached_from_change',                        :problem_detach_change,         :itil_comment_content],
      ['problem_group_change',                                :property_update,               :group],
      ['problem_group_change_none',                           :property_update,               :group],
      ['problem_item_category_change',                        :property_update,               nil],
      ['problem_linked_to_change',                            :problem_link_change,           :itil_comment_content],
      ['problem_logged_user_problem',                         :logged_user_problem,           :logged_user],
      ['problem_new_problem',                                 :new_problem,                   nil],
      ['problem_priority_change',                             :property_update,               nil],
      ['problem_reassigned',                                  :property_update,               :responder_id],
      ['problem_restored',                                    :restored,                      nil],
      ['problem_status_change',                               :property_update,               nil],
      ['problem_planned_start_date_change',                   :property_update,               :planned_start_date],
      ['problem_planned_end_date_change',                     :property_update,               :planned_end_date],
      ['problem_planned_effort_change',                       :property_update,               :planned_effort],
      ['problem_sub_category_change',                         :property_update,               nil]
    ]

    RELEASE_SUMMARY = [
      ['releases_timesheet_new',                              :releases_timesheet,            :timesheet_new],
      ['build_plan_deleted',                                  :build_plan_deleted,            nil],
      ['build_plan_new_plan',                                 :build_plan_added,              nil],
      ['test_plan_deleted',                                   :test_plan_deleted,             nil],
      ['test_plan_new_plan',                                  :test_plan_added,               nil],
      ['releases_assigned_to_nobody',                         :property_update,               :responder_id],
      ['releases_assigned',                                   :property_update,               :responder_id],
      ['releases_category_change',                            :property_update,               nil],
      ['releases_deleted',                                    :deleted,                       nil],
      ['release_department_update',                           :property_update,               :department],
      ['releases_item_category_change',                       :property_update,               nil],
      ['releases_new_release',                                :new_release,                   nil],
      ['releases_priority_change',                            :property_update,               nil],
      ['releases_reassigned',                                 :property_update,               :responder_id],
      ['releases_restored',                                   :restored,                      nil],
      ['releases_status_change',                              :property_update,               nil],
      ['releases_planned_start_date_change',                  :property_update,               :planned_start_date],
      ['releases_planned_end_date_change',                    :property_update,               :planned_end_date],
      ['releases_planned_effort_change',                      :property_update,               :planned_effort],
      ['releases_sub_category_change',                        :property_update,               nil]
    ]

    PROJECT_SUMMARY = [
      ['projects_clone_project',                              :clone_project,                 :activity_data],
      ['projects_deleted',                                    :deleted,                       :activity_data],
      ['projects_detached_from_change',                       :project_detach_change,         :activity_data],
      ['projects_detached_from_incident',                     :project_detach_incident,       :activity_data],
      ['projects_end_date',                                   :project_end_date_update,       :project_date],
      ['projects_file_added',                                 :file_added,                    :activity_data],
      ['projects_file_removed',                               :file_removed,                  :activity_data],
      ['projects_linked_to_change',                           :project_link_change,           :activity_data],
      ['projects_linked_to_incident',                         :project_link_incident,         :activity_data],
      ['projects_member_added',                               :member_added,                  :activity_data],
      ['projects_member_removed',                             :member_removed,                :project_responder],
      ['projects_new_project',                                :new_project,                   :activity_data],
      ['projects_owner',                                      :project_owner,                 :project_responder],
      ['projects_priority',                                   :project_priority_update,       :activity_data],
      ['projects_restored',                                   :restored,                      :activity_data],
      ['projects_start_date',                                 :project_start_date_update,     :project_date],
      ['projects_status',                                     :project_status_update,         :activity_data],
      ['projects_task_deleted',                               :task_deleted,                  :activity_data],
      ['projects_task_due_date',                              :task_due_date,                 :project_date],
      ['projects_task_file_added',                            :task_file_added,               :activity_data],
      ['projects_task_file_removed',                          :task_file_removed,             :activity_data],
      ['projects_task_initial',                               :task_initial,                  :activity_data],
      ['projects_task_new_comment',                           :task_comment,                  :activity_data],
      ['projects_task_owner',                                 :task_owner,                    :project_responder_noun],
      ['projects_task_predecessor_added',                     :predecessor_add,               :activity_data],
      ['projects_task_predecessor_removed',                   :predecessor_remove,            :activity_data],
      ['projects_task_start_date',                            :task_start_date,               :project_date],
      ['projects_task_status',                                :task_status,                   :activity_data],
      ['projects_task_successor_added',                       :successor_add,                 :activity_data],
      ['projects_task_successor_removed',                     :successor_remove,              :activity_data],
      ['projects_task_title',                                 :task_title,                    :activity_data],
      ['projects_task_watcher_added',                         :watcher_add,                   :project_responder],
      ['projects_task_watcher_removed',                       :watcher_remove,                :project_responder],
      ['projects_time_sheets_deleted',                        :proj_ts_deleted,               :project_timesheet],
      ['projects_time_sheets_initial',                        :proj_ts_initial,               :project_timesheet_info],
      ['projects_time_sheets_time_spent',                     :proj_ts_spent,                 :project_timesheet_spent],
      ['projects_time_sheets_timer_running',                  :proj_ts_running,               :project_timesheet_noun],
      ['projects_title',                                      :project_title,                 :activity_data]
    ]

    SUMMARY_MODULES = %w(TICKETS REQUESTED_ITEM SOLUTIONS USER CONFIG_ITEM CONTRACT ANNOUNCEMENT ITIL_NOTE ITIL_TASK CHANGE PROBLEM RELEASE PROJECT)

    SUMMARY_MAP = SUMMARY_MODULES.each_with_object([]) do |activity_module, array|
      array.concat(const_get("#{activity_module}_SUMMARY"))
    end

    SUMMARY_MAP_TYPE_BY_NAME = Hash[*SUMMARY_MAP.map { |i| [i[0], i[1]] }.flatten]
    SUMMARY_MAP_ACTION_BY_NAME = Hash[*SUMMARY_MAP.map { |i| [i[0], i[2]] }.flatten]

    CONTENT_LESS_TYPES = [:deleted]

    REQUESTED_ITEM_ACTION_TYPES = REQUESTED_ITEM_SUMMARY.map { |item| item[1] }

    ALLOWED_CONTENT_SUFFIX = %w(name type)

    ACTIVITIES_PREFIX = 'activities.'

    DISPLAY_ID_NOTABLES = %w(Helpdesk::Ticket Itil::Change Itil::Problem Itil::Release Cmdb::Contract Cmdb::ConfigItem Itil::ItTask)

    TITLE_IN_DATA_TYPE = %w(Project Itil::ItTask)

    SKIPPED_MODELS = %w(Helpdesk::ArchivedDB::Ticket)
  end
end

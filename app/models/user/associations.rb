class User
  module Associations
     extend ActiveSupport::Concern
  included do
    belongs_to :parent, class_name: 'User', foreign_key: :string_uc04

    has_many :authorizations, dependent: :destroy
    has_many :votes, dependent: :destroy
    has_many :day_pass_usages, dependent: :destroy
    has_many :day_pass_purchases, foreign_key: 'performed_by', dependent: :destroy, inverse_of: :user
    has_custom_fields class_name: 'ContactFieldData', discard_blank: false # coz of schema_less_user_columns

    has_many :user_emails, -> { order("primary_role desc") }, class_name: 'UserEmail', validate: true, dependent: :destroy
    has_many :verified_emails, -> { where(verified: true) }, class_name: 'UserEmail', dependent: :destroy
    has_one :primary_email, -> { where(primary_role: true) }, class_name: 'UserEmail', autosave: true
    has_many :secondary_user_emails, -> { where(primary_role: false) }, class_name: 'UserEmail', inverse_of: :user

    accepts_nested_attributes_for :user_emails, reject_if: proc { |att| att['email'].blank? }, allow_destroy: true

    delegate :email, to: :primary_email, allow_nil: true, prefix: :actual

    has_many :time_sheets , class_name: 'Helpdesk::TimeSheet' , dependent: :destroy

    has_many :email_notification_agents,  dependent: :destroy

    has_many :user_roles, class_name: 'UserRole', inverse_of: :user, autosave: true, after_add: :touch_role_change_for_add,
      after_remove: :touch_role_change_for_remove

    has_many :roles, through: :user_roles

    accepts_nested_attributes_for :user_roles, allow_destroy: true

    has_many :tag_uses, as: :taggable, class_name: 'Helpdesk::TagUse', dependent: :destroy

    has_many :tags, class_name: 'Helpdesk::Tag', through: :tag_uses, dependent: :destroy

    has_many :google_contacts, dependent: :destroy

    has_one :avatar, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy

    accepts_nested_attributes_for :avatar, allow_destroy: true

    has_many :support_scores, dependent: :delete_all

    has_many :user_credentials, class_name: 'Integrations::UserCredential', dependent: :destroy

    # TODO move this to the "HelpdeskUser" model
    # when it is available
    has_many :subscriptions, -> { where(share_type: ::Helpdesk::Subscription::TICKET_SHARED_TYPES[:watcher]) }, class_name: 'Helpdesk::Subscription', dependent: :destroy, inverse_of: :user

    has_many :subscribed_tickets, class_name: 'Helpdesk::Ticket', source: 'ticket', through: :subscriptions

    has_many :reminders, class_name: 'Helpdesk::Reminder', dependent: :destroy

    has_many :tickets , class_name: 'Helpdesk::Ticket' , foreign_key: "requester_id"
    has_many :archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', foreign_key: "requester_id", inverse_of: :user
    has_many :notes, class_name: 'Helpdesk::Note'
    has_many :activities, class_name: 'Helpdesk::Activity', as: :notable

    has_many :open_tickets, -> { where(status: [::Ticket::TicketField::TicketStatus::OPEN, ::Ticket::TicketField::TicketStatus::PENDING]).order("created_at desc") },
             class_name: 'Helpdesk::Ticket' , foreign_key: "requester_id"

    has_one :agent, :class_name => 'Agent', :foreign_key => "user_id", :dependent => :destroy

    # no direct use, need this in account model for pass through.
    has_one :full_time_agent, -> { where(occasional: false) }, :class_name => 'Agent', :foreign_key => "user_id"

    has_many :agent_groups, class_name: 'AgentGroup', foreign_key: "user_id", dependent: :destroy

    has_many :groups, -> { where(type: "Group") }, through: :agent_groups

    has_many :achieved_quests, dependent: :delete_all

    has_many :quests, through: :achieved_quests

    has_many :canned_responses , class_name: 'Admin::CannedResponse'

    # accepts_nested_attributes_for :agent
    accepts_nested_attributes_for :google_contacts  # Added to save the company while importing user from google contacts.

    delegate :available?, :in_round_robin?, to: :agent, allow_nil: true

    # SavageBeast associations moved here
    has_many :posts

    has_many :recent_posts, -> { where(posts: {published: true}).order("created_at desc").limit(10) },
             class_name: 'Post'
    has_many :topics

    has_many :monitorships, dependent: :destroy

    has_many :report_filters, class_name: 'Helpdesk::ReportFilter'
    has_many :data_exports

    has_many :user_accesses, class_name: 'Helpdesk::UserAccess'
    has_many :accesses, through: :group_accesses

    has_many :ticket_personalised_columns_view, -> {
      where(filter_type_id: ::Helpdesk::TicketPersonalisedColumnsView::FILTER_TYPE[:default_ticket_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :journey_request_personalised_columns_view, -> {
        where(filter_type_id: ::Itil::ApiItilConstants::FILTER_TYPE[:default_journey_request_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :journey_request_activity_personalised_columns_view, -> {
      where(filter_type_id: Itil::ApiItilConstants::FILTER_TYPE[:default_journey_request_activity_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :workspace_personalised_columns_view, -> {
      where(filter_type_id: ::ApiWorkspaceConstants::FILTER_TYPE[:default_workspace_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :onboarding_request_personalised_columns_view, -> {
      where(filter_type_id: ::Onboarding::ApiOnboardingConstants::FILTER_TYPE[:default_onboarding_request_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :offboarding_request_personalised_columns_view, -> {
      where(filter_type_id: ::Offboarding::ApiOffboardingConstants::FILTER_TYPE[:default_offboarding_request_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :release_personalised_columns_view, -> {
      where(filter_type_id: ::Itil::ApiItilConstants::FILTER_TYPE[:default_release_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :change_personalised_columns_view, -> {
    where(filter_type_id: ::Itil::ApiItilConstants::FILTER_TYPE[:default_change_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :problem_personalised_columns_view, -> {
    where(filter_type_id: ::Itil::ApiItilConstants::FILTER_TYPE[:default_problem_filter] )}, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user
    has_one :wf_log_personalised_columns_view, -> { where( filter_type_id: ::Workflow::TransactionalViewConstants::FILTER_TYPE_ID ) }, class_name: "Wf::PersonalisedColumnsView"

    has_many :sharer_subscriptions, -> { where(share_type: ::Helpdesk::Subscription::TICKET_SHARED_TYPES[:sharer]) }, class_name: 'Helpdesk::Subscription', dependent: :destroy, inverse_of: :user

    has_many :shared_tickets, class_name: 'Helpdesk::Ticket', source: 'ticket', through: :sharer_subscriptions
    has_many :workspace_privileges, class_name: 'WorkspacePrivilege', dependent: :destroy, inverse_of: :user
    has_many :workspaces, through: :workspace_privileges

    belongs_to :work_schedule, inverse_of: false
    has_one :business_calendar, through: :work_schedule

    has_many :task_personalised_columns_view, -> { where(filter_type_id: ::Task::ApiTasksContants::FILTER_TYPE[:default_task_filter]) }, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :post_incident_report_personalised_columns_view, -> { where(filter_type_id: ::Ticket::PostIncidentReport::TableViewConstants::FILTER_TYPE[:default_post_incident_report_filter]) }, class_name: "Wf::PersonalisedColumnsView", inverse_of: :user

    has_many :watchers, class_name: 'Itil::Watcher', dependent: :destroy, inverse_of: :user

    has_many :post_incident_reports, class_name: 'Helpdesk::PostIncidentReport', foreign_key: :updated_by, inverse_of: :user

    has_many :post_incident_report_templates, class_name: 'Helpdesk::PostIncidentReportTemplate', foreign_key: :created_by, inverse_of: :user

    has_many :language_mappings, class_name: 'MultiLingual::LanguageMapping', foreign_key: :updated_by, inverse_of: :user

    has_many :workspace_users, class_name: 'WorkspaceUser', dependent: :destroy, autosave: true # user.workspace_users returns the workspace_users entry for the user
    has_many :member_workspaces, through: :workspace_users, source: :workspace # user.member_workspaces returns the workspaces associated with the user.

    has_many :workload_configs, class_name: 'UserLoadConfig', inverse_of: :user, dependent: :destroy, autosave: true
    accepts_nested_attributes_for :workload_configs, allow_destroy: true

    # `belongs_to_workspace_ids` returns the display IDs of the workspaces associated with the user. This is what we expose in APIs.
    alias :belongs_to_workspace_ids :member_workspace_ids

    has_many :time_off_requests, class_name: 'TimeOff::Request', inverse_of: :user
    has_many :requested_time_off_requests, class_name: 'TimeOff::Request', foreign_key: :requested_by_id, inverse_of: :requested_by

    has_one :user_portal_mapping, class_name: 'UserPortalMapping', foreign_key: :user_id, dependent: :destroy, inverse_of: :user

    def validate_format_of_custom_dropdown(field, error_label)
      add_error_to_self(field, error_label) unless field.choices_value.include? ::Helpdesk::HtmlSanitizer.clean(send(field.name))
    end
  end
  end
end

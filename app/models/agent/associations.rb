class Agent
  module Associations
    extend ActiveSupport::Concern

    included do
      belongs_to_account
      
      belongs_to :user, class_name: 'User', foreign_key: 'user_id'

      belongs_to :level, class_name: 'ScoreboardLevel', foreign_key: 'scoreboard_level_id'

      # ActiveRecord::HasManyThroughCantAssociateThroughHasOneOrManyReflection: 
      # Cannot modify association 'Agent#agent_groups' because the source reflection class 'Agent' is 
      # associated to 'User' via :has_one.  
      # Changing since got problem when deleting an agent in Rails3
      has_many :agent_groups, class_name: 'AgentGroup', foreign_key: 'user_id', primary_key: "user_id"

      has_many :member_observer_groups, -> { joins(:group).where(groups: {type: "Group"}) }, class_name: 'AgentGroup', foreign_key: 'user_id', primary_key: "user_id"

      has_many :groups, -> { where(type: "Group") }, through: :agent_groups, dependent: :destroy

      # ActiveRecord::HasManyThroughCantAssociateThroughHasOneOrManyReflection: Cannot modify association 
      # 'Agent#time_sheets' because the source reflection class 'Agent' is associated to 'User' via :has_one
      # Same issue as above for both create and delete
      has_many :time_sheets, class_name: 'Helpdesk::TimeSheet', foreign_key: 'user_id', primary_key: "user_id"

      has_many :achieved_quests, foreign_key: 'user_id', primary_key: "user_id", dependent: :delete_all

      has_many :support_scores, foreign_key: 'user_id', primary_key: 'user_id', inverse_of: :agent

      has_many :tickets, class_name: 'Helpdesk::Ticket', foreign_key: 'responder_id', primary_key: "user_id"

      has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :destroy
      has_many :config_items, class_name: "Cmdb::ConfigItem", foreign_key: :agent_id, primary_key: :user_id
      
      has_many :problems, class_name: 'Itil::Problem', foreign_key: 'owner_id', primary_key: "user_id"
      has_many :itil_changes, class_name: 'Itil::Change', foreign_key: 'owner_id', primary_key: "user_id"
      has_many :releases, class_name: 'Itil::Release', foreign_key: 'owner_id', primary_key: "user_id"
      
      has_many :itil_tasks, class_name: 'Itil::ItTask', foreign_key: 'owner_id', primary_key: "user_id"
      has_many :ci_relationships, -> { order(:relationship_id) }, as: :primary, class_name: "Cmdb::CiRelationship", dependent: :destroy
      has_many :reverse_ci_relationships, as: :secondary, class_name: "Cmdb::CiRelationship", dependent: :destroy

      has_many :personalised_columns_views, class_name: "Wf::PersonalisedColumnsView", foreign_key: 'user_id', dependent: :delete_all

      has_many :probes, class_name: "Itil::Probe", foreign_key: :managed_by, primary_key: :user_id, dependent: :nullify

      has_many :shared_dashboards, -> { where(is_shared: true) }, class_name: 'Dashboard::Board', foreign_key: 'user_id', primary_key: 'user_id'
      has_one  :default_dashboard, -> { where(is_shared: false) }, class_name: 'Dashboard::Board', foreign_key: 'user_id', primary_key: 'user_id', dependent: :destroy

      has_many :default_boards, -> { where(type: ['Board::DefaultTicketBoard']) }, class_name: 'Wf::Filter', foreign_key: 'user_id', primary_key: 'user_id', dependent: :delete_all

      has_many :workload_configs, class_name: 'UserLoadConfig', foreign_key: 'user_id', primary_key: 'user_id', dependent: :destroy, inverse_of: :user

      delegate :job_title, :first_name, :last_name, :phone, :mobile, :department_ids, :department_head, :reporting_manager, :reporting_manager_id, :language, :time_zone, :time_format, :location_name, :location_id, :last_active, :description, :last_login_at, :last_request_at, :active, :role_ids, :build_roles_mapping, :address, :external_id, :avatar_url, :vip_user, :business_calendar_id, :business_calendar_id=, :work_schedule_id, :work_schedule_id=, :change_department_head, :workspace_mappings, :api_key_enabled, :belongs_to_workspace_ids, to: :user

      has_many :department_users, class_name: "Itil::DepartmentUser", foreign_key: 'user_id', primary_key: "user_id"

      has_many :workspace_privileges, class_name: 'WorkspacePrivilege', foreign_key: 'user_id', primary_key: "user_id", inverse_of: :agent
      has_many :workspaces, through: :workspace_privileges
      has_many :agent_configs, class_name: '::AgentConfig', dependent: :destroy, inverse_of: :agent
    end
  end
end

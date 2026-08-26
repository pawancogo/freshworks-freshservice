class User
  module ItilAssociations
     extend ActiveSupport::Concern
  included do

  belongs_to :location, class_name: "Cmdb::Location", foreign_key: :location_id
  has_many :department_users, class_name: "Itil::DepartmentUser", dependent: :delete_all
  has_many :departments, class_name: "Itil::Department", through: :department_users
  has_one :ad_user, class_name: "Itil::AdUser", dependent: :destroy

  has_many :ci_relationships, -> { order(:relationship_id) }, as: :primary, 
    class_name: "Cmdb::CiRelationship", dependent: :destroy
  has_many :reverse_ci_relationships, as: :secondary, class_name: "Cmdb::CiRelationship", dependent: :destroy

  has_many :config_items, class_name: "Cmdb::ConfigItem", foreign_key: :user_id, dependent: :nullify
  has_many :application_users, class_name: "Cmdb::ApplicationUser", foreign_key: :user_id, dependent: :destroy
  has_many :applications, through: :application_users
  has_many :managed_config_items, class_name: "Cmdb::ConfigItem", foreign_key: :agent_id, dependent: :nullify

  has_many :approvals, class_name: "Itil::Approval", foreign_key: :member_id
  has_one  :delegation, class_name: "Itil::Delegation", dependent: :destroy
  has_many :delegatee_delegates, -> { select("id, user_id, delegatee_id, account_id") }, 
    class_name: "Itil::Delegation", foreign_key: :delegatee_id, dependent: :destroy

  has_many :requester_group_mappings, class_name: "Itil::RequesterGroupMapping", foreign_key: :requester_id, dependent: :destroy
  has_many :requester_groups, class_name: "Itil::RequesterGroup", through: :requester_group_mappings, foreign_key: :group_id

  has_many :custom_reports, class_name: "Itil::CustomReport", dependent: :destroy

  has_many :probes, class_name: "Itil::Probe"
  delegate :reporting_manager,:reporting_manager_id=,:reporting_manager_id, to: :flexifield, allow_nil: true

  delegate :login_name, to: :ad_user, allow_nil: true

  has_many :scheduled_tasks, class_name: 'Helpdesk::ScheduledTask'

  has_many :purchase_orders, class_name: "Pom::PurchaseOrder"
  end
  end
end
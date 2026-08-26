class Helpdesk::Access < ApplicationRecord
  self.table_name =  "helpdesk_accesses"  
  self.primary_key = :id

  include ::UtilityConcerns::CentralService

  concerned_with :user_access_methods,:group_access_methods
  include ::Helpdesk::Access::UserAccessMethods
  include ::Helpdesk::Access::GroupAccessMethods

  belongs_to_account

  belongs_to :accessible, polymorphic: true


  has_many :group_accesses, class_name: "Helpdesk::GroupAccess", dependent: :destroy
  has_many :groups, through: :group_accesses

  has_many :user_accesses, class_name: "Helpdesk::UserAccess"
  has_many :users, through: :user_accesses

  has_many :requester_group_accesses, -> {
    where(requester_accesses: { permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:requester_group] })
  }, class_name: 'Itil::RequesterAccess', foreign_key: "access_id", dependent: :destroy
  has_many :requester_groups, through: :requester_group_accesses

  has_many :department_accesses, -> { 
    where(requester_accesses: { permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:department] }) 
  }, class_name: "Itil::RequesterAccess", foreign_key: "access_id", dependent: :destroy
  has_many :departments, through: :department_accesses

  has_many :workspace_accesses, -> {
    where(requester_accesses: { permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:workspace] })
  }, class_name: "Itil::RequesterAccess", foreign_key: "access_id", dependent: :destroy
  has_many :workspaces, through: :workspace_accesses

  has_many :applicable_to_workspace_accesses, class_name: 'WorkspaceAccesses', dependent: :destroy, inverse_of: :access
  has_many :applicable_to_workspaces, through: :applicable_to_workspace_accesses, source: :workspace

  central_publishable central_target: :helpdesk_access, blueprint: Helpdesk::AccessBlueprint

  ACCESS_TYPES = [
    [ :all,                     0],
    [ :users,                   1],
    [ :groups,                  2],
    [ :requester_groups,        3],
    [ :departments,             4],
    [ :workspaces,              5]
  ]

  ACCESS_TYPES_KEYS_BY_TOKEN = Hash[ACCESS_TYPES.map { |i| [i[0], i[1]] }]
  ACCESS_TYPES_KEYS_BY_TYPE = Hash[ACCESS_TYPES.map { |i| [i[1], i[0]] }]
  ACCESS_TYPES_KEYS = ACCESS_TYPES.map{|i| i[0].to_s.singularize}
  ACCESS_TYPES_NAME_BY_TOKEN = Hash[ACCESS_TYPES.map { |i| [i[1], i[0].to_s.titleize] }]

  SOLUTION_ACCESSIBLE_TYPES = %w[Solution::FolderAccess Solution::Folder].freeze

  ACCESS_TYPES_KEYS[0..2].product(ACCESS_TYPES_KEYS[0..2]).each do |types|
    define_method("update_#{types[0]}_access_type_to_#{types[1]}") do |new_ids|
      if types[1] == types[0]
        send("update_#{types[0]}_accesses",new_ids)
      else
        send("remove_#{types[0]}_accesses",nil)
        send("create_#{types[1]}_accesses",new_ids)
      end
    end
  end

  #This method is for handling self.alls in the above define_method.
  def alls
    []
  end

  def access_type_name
    ACCESS_TYPES_NAME_BY_TOKEN[access_type]
  end

  def access_type_str
    Helpdesk::Access::ACCESS_TYPES_KEYS[self.access_type]
  end

  def visible_to_me?
    if global_access_type?
      true
    elsif group_access_type?
      agent_groups   = account.agent_groups.where(user_id: User.current.id).pluck(:group_id)
      access_groups = group_accesses.pluck(:group_id)
      (agent_groups & access_groups).any?
    else
      user_accesses.first.user_id == User.current.id
    end
  end

  def visible_to_only_me?
    user_access_type? and user_accesses.first.user_id == User.current.id
  end

  class << self

    def user_conditions(user)
      permissions = {
        :global => "helpdesk_accesses.access_type = #{ACCESS_TYPES_KEYS_BY_TOKEN[:all]}",
        :users => "(helpdesk_accesses.access_type = #{ACCESS_TYPES_KEYS_BY_TOKEN[:users]} AND user_accesses.user_id = #{user.id})",
        :users_via_group => " (helpdesk_accesses.access_type = #{ACCESS_TYPES_KEYS_BY_TOKEN[:groups]} AND agent_groups.user_id = #{user.id})"
      }
    end

    def group_conditions(group)
      permissions = {
        :global => "helpdesk_accesses.access_type = #{ACCESS_TYPES_KEYS_BY_TOKEN[:all]}",
        :groups => "(helpdesk_accesses.access_type = #{ACCESS_TYPES_KEYS_BY_TOKEN[:groups]} AND group_accesses.group_id = #{group.id})"
      }
    end

    def type_conditions(type)
      "helpdesk_accesses.accessible_type = \'#{type}\' "
    end

    def user_accesses_join(type, item)
      "LEFT JOIN user_accesses ON
        helpdesk_accesses.account_id = #{item.account_id} AND
        helpdesk_accesses.accessible_type = \'#{type}\' AND
        helpdesk_accesses.id = user_accesses.access_id AND
        helpdesk_accesses.account_id = user_accesses.account_id"
    end

    def group_accesses_join(type, item)
      "LEFT JOIN group_accesses ON
          helpdesk_accesses.account_id = #{item.account_id} AND
          helpdesk_accesses.accessible_type = \'#{type}\' AND
          helpdesk_accesses.id = group_accesses.access_id AND
          helpdesk_accesses.account_id = group_accesses.account_id"
    end

    def agent_groups_join
      "LEFT JOIN agent_groups ON agent_groups.group_id = group_accesses.group_id AND
          agent_groups.account_id = group_accesses.account_id"
    end

    def all_user_accessible_sql(type,user)
      self.all_user_accessible(type,user).to_sql
    end

    # [GENERAL] - are these being used?
    def shared_accessible_sql(type,user)
      self.send(:construct_finder_sql,:select => "accessible_id, accessible_type, access_type, helpdesk_accesses.account_id",
        :joins => "#{group_accesses_join(type, user)} #{agent_groups_join}",
        :conditions => "#{type_conditions(type)} AND (#{user_conditions(user)[:global]} OR #{user_conditions(user)[:users_via_group]})")
    end

    def only_me_accessible_sql(type,user)
      self.send(:construct_finder_sql,:select => "accessible_id, accessible_type, access_type, helpdesk_accesses.account_id",
        :joins => "#{user_accesses_join(type, user)}",
        :conditions => "#{type_conditions(type)} AND (#{user_conditions(user)[:users]})")
    end
  end

  scope :all_user_accessible, lambda { |type, user|
    select("accessible_id, accessible_type, access_type, helpdesk_accesses.account_id")
    .joins("%s %s %s"%[user_accesses_join(type, user), group_accesses_join(type, user), agent_groups_join])
    .where("%s AND (%s)"%[type_conditions(type), user_conditions(user).values.join(' OR ')])
  }

  scope :user_accessible_items_via_group, lambda { |type, user|
    select("accessible_id, accessible_type, access_type")
    .where("%s AND (%s OR %s)"%[type_conditions(type), user_conditions(user)[:global], user_conditions(user)[:users_via_group]])
    .joins("%s %s"%[group_accesses_join(type, user), agent_groups_join])
  }

  def global_access_type?
    access_type == ACCESS_TYPES_KEYS_BY_TOKEN[:all]
  end

  def group_access_type?
    access_type == ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
  end

  def solution_group_access?
    solutions_accessible_type? && group_access_type?
  end

  def solutions_accessible_type?
    SOLUTION_ACCESSIBLE_TYPES.include?(accessible_type)
  end

  def user_access_type?
    access_type == ACCESS_TYPES_KEYS_BY_TOKEN[:users]
  end

  def no_op(dummy)
  end

  alias_method :create_all_accesses, :no_op
  alias_method :remove_all_accesses, :no_op
  alias_method :update_all_accesses, :no_op
end

class Admin::UserAccess < ApplicationRecord
  self.table_name =  "admin_user_accesses"  
  
  belongs_to_account
  belongs_to :accessible, :polymorphic => true  
  belongs_to :user
  belongs_to :group
  
  VISIBILITY = [
  [ :all_agents,   "All agents",     1 ], 
  [ :group_agents, "Agents in group", 2 ],
  [ :only_me   ,   "Me only",      3 ],
  [ :workspace_agents, 'Agents in workspace', 4],
  [ :multi_workspace_agents, 'Agents in multiple workspaces', 5]
  ]
  
  VISIBILITY_OPTIONS = VISIBILITY.map { |i| [i[1], i[2]] }
  VISIBILITY_NAMES_BY_KEY = Hash[*VISIBILITY.map { |i| [i[2], i[1]] }.flatten] 
  VISIBILITY_KEYS_BY_TOKEN = Hash[*VISIBILITY.map { |i| [i[0], i[2]] }.flatten] 
  
  before_save :check_visibility


  scope :filter_accesses, -> { where(accessible_type: 'Wf::Filter') }
  
  include Itil::SaveModelChanges

  def check_visibility
    self.group_id = nil unless group_agents?
    self.workspace_id = nil unless workspace_agents? || multi_workspace_agents?
    self.visibility = VISIBILITY_KEYS_BY_TOKEN[:only_me] if visibility.blank?
  end

  VISIBILITY_KEYS_BY_TOKEN.each_key do |visibility_key|
    define_method("#{visibility_key}?") do
      visibility == VISIBILITY_KEYS_BY_TOKEN[visibility_key]
    end
  end
end

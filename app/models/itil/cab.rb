class Itil::Cab < Group
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  skip_callback :commit, :after, :update_version_timestamp

  has_many :users, -> { where(deleted: false).order(name: :asc, string_uc02: :asc) }, through: :agent_groups, source: :user

  default_scope { order("name") }

  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  MOB_INDEX_JSON = {
    only: [:created_at, :id, :name],
    tailored_json: true,
    root: false
  }

   def populate_agents(agents_data)
      group_users = self.agent_groups.map(&:user_id)
      agents_data[:agent_list].to_s.split(",").each { |user_id| 
        self.agent_groups.build(:user_id =>user_id) unless user_id.blank? && group_users.include?(user_id) } 
      save!
   end

   def detach_user(user)
        cab_user = agent_groups.find_by(user_id: user)
        cab_user.destroy if cab_user
        handle_configuration_on_update
   end

  def to_mob_json_index(options = {})
    as_json(MOB_INDEX_JSON)
  end

  def config_module_type
    :CabConfiguration
  end

  def blueprinter
    Itil::CabBlueprint
  end
end

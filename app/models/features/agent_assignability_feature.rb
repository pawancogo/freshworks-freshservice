class AgentAssignabilityFeature < Features::Feature
  include ::AclProFeaturesInAllPlans

  after_destroy :convert_observers_to_members

  private

  def convert_observers_to_members
    account.agent_groups.where(observer: true).find_each do |observer_rec|
      observer_rec.update(observer: false)
    end
  end

end
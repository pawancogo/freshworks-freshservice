class ItilModulesFeature < Features::Feature

  after_commit :seed_data, on: [:create]

  include FeatureDependents
  include Reports::Freshvisuals::ConfigPublisher

  private
  
  def seed_data
    return true if self.account.new_signup?
    self.account.make_current
    # Seeding RFC Form Fields initial data
    ActsAsTenant.with_tenant account do
      if account.stateflows.empty?
        SidekiqWorker.enqueue(PopulateWorkspaceData, { account_id: account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: ['10844w_change_management.rb'] })
      end
    end
  end


end
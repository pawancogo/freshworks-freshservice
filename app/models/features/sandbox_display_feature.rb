class SandboxDisplayFeature < Features::Feature

  after_create :create_sandbox_feature
  after_destroy :remove_sandbox_feature

  private

  def create_sandbox_feature
  	account.add_feature(:sandbox) if !Thread.current[:account_clone] && account.subscription.active?
  end
  
  def remove_sandbox_feature
    account.remove_feature(:sandbox) if account.sandbox_feature_enabled?
  end

end
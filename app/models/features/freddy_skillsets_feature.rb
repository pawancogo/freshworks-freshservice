# frozen_string_literal: true
class FreddySkillsetsFeature < Features::Feature
  after_commit :create_skillset_configs, on: :create
  after_commit :destroy_skillset_configs, on: :destroy

  def trigger_post_signup_callbacks
    create_skillset_configs
  end

  private

  def create_skillset_configs
    ::SkillCore::Skillsets::ConfigService.new(account: account).seed_configs
  end

  def destroy_skillset_configs
    ::SkillCore::Skillsets::ConfigService.new(account: account).delete_configs
  end
end

# frozen_string_literal: true
class FreddyInsightsFeature < Features::Feature
  include Reports::Freshvisuals::ConfigPublisher

  after_create :seed_freddy_insights, :enable_freddy_insights_toggle

  private

  def seed_freddy_insights
    Account.current.setup_freddy_insights
  end

  def enable_freddy_insights_toggle
    return unless Account.current.try_higher_plan_enabled?
    config = Account.current.configs.freddy || Account.current.configs.new(config_type: ::Config::TYPES[:freddy])
    freddy_config = config.config || {}
    config.update(config: freddy_config.deep_merge(freddy_insights: true).with_indifferent_access)
  end
end

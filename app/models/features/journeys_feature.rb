# frozen_string_literal: true
class JourneysFeature < Features::Feature
  include Reports::Freshvisuals::ConfigPublisher

  after_commit :seed_data, on: [:create]
  after_commit :process_downgrade, on: [:destroy]

  def trigger_post_signup_callbacks
    seed_data
  end

  private

  def seed_data
    Rails.logger.info('seed_data JourneysFeature')
    SidekiqWorker.enqueue(JourneyFixturesWorker, {})
  end

  def process_downgrade
    Rails.logger.info('process_downgrade JourneysFeature')
    SidekiqWorker.enqueue(JourneyDowngradeWorker, {})
  end
end

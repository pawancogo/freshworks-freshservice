# frozen_string_literal: true

class CollaborationFeature < Features::Feature
  include ::ModelUtilitiesConcerns::ValidationErrors
  validate :supported_pod?, on: :create
  after_commit :enqueue_jobs

  def trigger_post_signup_callbacks
    enqueue_jobs
  end

  private

  def enqueue_jobs
    return if Rails.env.test?
    SidekiqWorker.enqueue(CollabPreEnableWorker, {account_id: account.id})
  end

  def supported_pod?
    errors.add(:base, I18n.t('collaboration.error.feature_not_supported')) if account.deprecated_team_huddle? || PodConfig['CURRENT_POD'] == 'podapsouth1'
  end
end

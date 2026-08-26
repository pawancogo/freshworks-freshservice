# frozen_string_literal: true
class SurveysFeature < Features::Feature
  after_create :create_survey_serv_account

  def trigger_post_signup_callbacks
    create_survey_serv_account
  end

  private

  def create_survey_serv_account
    return unless account.csat_survey_serv?

    # Csat::TenantWorker is responsible for Tenant account creation in survey serv platform
    SidekiqWorker.enqueue(Csat::TenantWorker, action: :account_create)
  end
end

# frozen_string_literal: true

class FrProjectFeature < Features::Feature
  include Itil::OthersRedis

  after_commit :seed_data, :create_fr_account, unless: :new_gen_pm_data_exists?, on: :create

  after_commit :notify_slack_status_to_freshrelease, if: :new_gen_pm_data_exists?, on: :create
  after_commit :destroy_requesters_pm_data, on: :destroy

  # v3 data should be available configs tables

  def trigger_post_signup_callbacks
    new_gen_pm_data_exists? ? notify_slack_status_to_freshrelease : create_fr_account
  end

  private

  def create_fr_account
    SidekiqWorker.enqueue(Freshid::V2::FrAccountCreateByBundle, prepare_fr_account_params)
  end

  def prepare_fr_account_params
    {organisation_id: account.organisation.org_uid, org_domain: account.organisation_domain, account_domain: account.full_domain, account_id: account.id, pod_region: PodConfig['CURRENT_REGION'], user_id: current_user_id, is_upgrade: account_upgrade?}
  end

  def new_gen_pm_data_exists?
    account.fr_app.present?
  end

  def current_user_id
    user = account_upgrade? ? User.current : account.agents.first.user
    return user.id if user&.agent?
    user = account.account_managers.detect(&:active)
    user.id
  end

  def single_access_token
    account_upgrade? ? User.current.single_access_token : account.agents.first.user.single_access_token
  end

  def account_upgrade?
    !Thread.current["plan_change_#{account.id}"].nil?
  end

  def seed_data
    account.make_current unless Account.current == account
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['990_fr_project_email_notifications.rb'])
  end

  def destroy_requesters_pm_data
    revoke_requesters_pm_privileges
    remove_requesters_pm_license_users
  end

  def revoke_requesters_pm_privileges
    requesters = account.users.where(id: BaseRedis.smembers(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id }).map(&:to_i))
    requesters = account.users.select { |user| user.using_requester_pm_license? } unless requesters.present?
    requesters.each do |requester|
      requester.privileges_destroy( true )
    end
  end

  def remove_requesters_pm_license_users
    BaseRedis.remove_key(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id })
  end

  def notify_slack_status_to_freshrelease
    SidekiqWorker.enqueue(ServiceBot::SlackNotifyFreshreleaseWorker, {single_access_token: single_access_token, event: event_name})
  end

  def event_name
    account.installed_app_data(:service_bot_slack) ? 'collab_app_installed' : 'collab_app_uninstalled'
  end
end

# frozen_string_literal: true
class ApiV1DeprecationAdminNotificationWorker < BaseWorker
  sidekiq_options queue: :api_v1_deprecation

  def perform(args)
    account = Account.current
    component_count = process_admin_notification(account)
    return if component_count[:wf] == 0 && component_count[:pc] == 0
    role_ids = account.roles.where(name: ['Account Admin', 'Admin']).map(&:id)
    Rails.logger.info "API_V1_NOTIFICATION: Account id: #{account.id} Role ids: #{role_ids} component count: #{component_count}"
    admin_users = account.users.joins(:user_roles).where('user_roles.role_id in (?)', role_ids)
    admin_users = admin_users.uniq { |u| u.id }
    admin_users.each do |admin|
      if admin.active_user?
        Rails.logger.info "Before sending email: Account Id: #{account.id} User id: #{admin.id} User Email: #{admin.email} User Active: #{admin.active_user?} Agent id: #{admin.agent&.id}"
        Admin::ApiV1DeprecationNotificationMailer.send_with_sidekiq(:notify_admin, admin, component_count)
        Rails.logger.info "Email sent to User id: #{admin.id} User Email: #{admin.email}"
      end
    end
  end

  def process_admin_notification(account)
    wfa_redis_key = Redis::RedisKeys::API_V1_WF_IDS % { account_id: account.id }
    wfa_count = BaseRedis.smembers(wfa_redis_key).length
    pc_count = 0;
    account.portals.ids.each do |id|
      portal_using_v1 = BaseRedis.key_exists?(Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % {account_id: Account.current.id, portal_id: id});
      pc_count += 1 if portal_using_v1
      break if portal_using_v1
    end
    {wf: wfa_count, pc: pc_count}
  end
end

# frozen_string_literal: true
class Freshid::V2::UserTypeUpdate < BaseWorker
  sidekiq_options queue: :freshid_agents_migration, retry: 0, backtrace: true, failures: :exhausted

  def perform(args = {})
    begin
      current_user = Account.current.users.find(args[:update_user_id]).make_current
      uid = current_user.freshid_uuid
      return if uid.nil?
      return if Freshid::V2::Models::User.find_by_id(uid).blank?
      admin_user = Account.current.get_org_admin_user
      return if admin_user.nil?
      admin_user.make_current
      Freshid::V2::Models::User.new(id: uid).update({ employee: current_user.agent? }, Account.current.organisation_domain, true)
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end
end

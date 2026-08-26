# frozen_string_literal: true
class Cmdb::ManagedAssetsCountSync < BaseWorker
  sidekiq_options queue: :assets_count_sync
  MISMATCH_MAIL_RECIPIENTS = %w(vinoth.christofer@freshworks.com Balaguru.thangaraj@freshworks.com karthick.subramanian@freshworks.com)

  def perform(args = {})
    Cmdb::AssetsCounterMismatchReport.new({ email_recipients: MISMATCH_MAIL_RECIPIENTS }).call
  end
end

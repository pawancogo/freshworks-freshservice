# frozen_string_literal: true

class SharepointAsyncExportWorker < BaseWorker
  include Sidekiq::Worker
  sidekiq_options retry: false, backtrace: true, queue: :export_sharepoint_logs
  def perform(params)
    Account.current.users.find_by(id:params[:user_id]).make_current
    Sharepoint::Export::AsyncExport.new(params: params).call
  rescue => e
    Rails.logger.error "SharePoint sync export failed: #{e.message}\n#{e.backtrace.join("\n")}"
    Sharepoint::Export::AsyncExport.new(params: params).send_error_notification_email
    raise e # raise for Sidekiq retry
  end
end

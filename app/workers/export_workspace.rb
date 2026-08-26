# frozen_string_literal: true
class ExportWorkspace < BaseWorker
  sidekiq_options queue: :itilExportQueue, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION

  def perform(args)
    begin
      user = Account.current.users.find(args[:user])
      user.make_current
      if user && user.language
        I18n.locale = user.language
      else
        I18n.locale = Account.current.language
      end
      workspace_export = ::Export::Workspace.new(args, 'workspace')
      workspace_export.export_data
    ensure
      I18n.locale = I18n.default_locale
    end
  end
end

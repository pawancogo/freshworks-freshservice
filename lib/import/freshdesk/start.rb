require 'open-uri'

class Import::Freshdesk::Start < Struct.new(:params)

  include Import::Freshdesk::FileUtil
  include Import::CommonFunctions
  
  attr_accessor :params, :base_dir, :fields_mapping_opted, :alternate_email

  def initialize(parameters = {})
    parameters.symbolize_keys!
    parameters[:freshdesk].symbolize_keys! if parameters[:freshdesk]
    self.params = parameters
    self.fields_mapping_opted = params[:mapping_opted].to_s.to_bool
    self.alternate_email = params[:alternate_email]
    Rails.logger.info "~~~~~ In Freshdesk::Start: #{params}"
  end

  def perform
    begin
      @current_account = Account.current
      disable_notification(@current_account)
      self.base_dir = extract_zip('freshdesk', fields_mapping_opted)
      @current_context = set_current_context_by_id(params[:ws_display_id])
      FsLogger.import("Workspace (#{@current_context.name}) has been selected in this FD import")
      params[:workspace_name] = @current_context.name
      FsLogger.import("Alternate user provided (#{alternate_email}) will be replacing deactivated requesters in this FD import") if alternate_email.present?
      Import::Freshdesk::FdFsCommonMigrations.new(self.params,:freshdesk,base_dir).run_import
      delete_import_files base_dir
      return true
    rescue => e
          NewRelic::Agent.notice_error(e)
          FsLogger.import("Freshdesk Import Failed due to #{e.message},#{e.backtrace.join("\n")}")
          handle_error(e.message,'freshdesk')
          return false
    ensure
        enable_notification(@current_account)
    end
  end
end
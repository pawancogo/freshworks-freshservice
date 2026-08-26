require 'open-uri'
class Import::Freshservice::Start < Struct.new(:params)

  include Import::CommonFunctions
  include Import::Freshservice::EsmFileUtil
  include Import::Freshservice::Problem
  include Import::Freshservice::Change
  include Import::Freshservice::Release
  include Import::Constants
  attr_accessor :params, :username, :password, :current_context, :fields_mapping_opted, :alternate_email
  

  def initialize(parameters={})
    parameters.symbolize_keys!
    parameters[:freshservice].symbolize_keys! if parameters[:freshservice]
    self.username = parameters[:freshservice][:user_name]
    self.password = parameters[:freshservice][:password]
    self.params = parameters
    self.fields_mapping_opted = params[:mapping_opted].to_s.to_bool
    self.alternate_email = params[:alternate_email]
    Rails.logger.info "~~~~~ In Freshservice::Start: #{params}"
  end

  def perform
        @current_account = Account.current
        @current_user = AdminUser.find(params[:admin_user_id])
        set_current_context(params[:workspace_name])
        return if @current_account.blank?
        begin
          @base_dir = params[:workspace_name].present? ? esm_extract_zip(params[:workspace_name])[:base_dir] : extract_zip('freshservice')
          disable_notification(@current_account)
          handle_migration
          delete_import_files @base_dir
        rescue => e
          NewRelic::Agent.notice_error(e)
          FsLogger.import("Freshservice to Freshservice Import  Failed due to #{e.message},#{e.backtrace.join("\n")}")
          handle_error(e.message,'freshservice')
          return true
        ensure
          enable_notification(@current_account)
          Workspace.reset_current
        end
   end


   def handle_migration
    if fs_esm_enabled?('freshservice')
      FsLogger.import("Workspace - #{current_context.name} Import Creation Started")
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'nodes', %w[ticket problems changes releases].to_json)
    end
    
    #we will create custom fields later as api for custom fields is not properly available for itil modules
    #create_custom_fields

    FsLogger.import("Alternate user provided (#{alternate_email}) will be replacing deactivated requesters in this FS import") if alternate_email.present?

    return false unless Import::Freshdesk::FdFsCommonMigrations.new(params, :freshservice, @base_dir).run_import
    current_context.make_current
    # Initialising alternate user
    @alternate_user = Account.current.users.find_by(email: alternate_email)
    read_problem_data
    read_changes_data
    read_releases_data

    import_status_params = { account_id: @current_account.id, current_user_id: @current_user.id , source: 'freshservice'}
    import_status_params.merge!({workspace_ids: [current_context.display_id]}) if fs_esm_enabled?('freshservice') && params[:workspace_name].blank?
    SidekiqWorker.enqueue(Import::Zen::ZendeskImportStatus, import_status_params) if params[:workspace_name].blank?
   end

   def read_problem_data

      @filtered_pbm_groups = get_filter_element(:filtered_pbm_groups, @current_account.id)
      @filtered_pbm_status = get_filter_element(:filtered_pbm_status, @current_account.id)
      @filtered_pbm_category = get_filter_element(:filtered_pbm_category, @current_account.id)

      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'problems', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
      FsLogger.import("Problems Import Creation Started")
      Dir["#{@base_dir}/Problems*.xml"].each do |problem_name|
      filename = problem_name.split("/").last
      file_path = File.join(@base_dir, filename)
        begin

          reader = Nokogiri::XML::Reader(File.open(file_path))
            while reader.read
                  if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "problem"
                    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'total_problems')
                    save_problem(reader.outer_xml, @alternate_user)
                  end
               
            end
        rescue Errno::ENOENT
          handle_format_error('freshservice')
          exit
        end
      end
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'problems', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
      FsLogger.import("Problems Import Creation Completed")
    end

    def read_changes_data

      @filtered_chg_groups = get_filter_element(:filtered_chg_groups, @current_account.id)
      @filtered_chg_status = get_filter_element(:filtered_chg_status, @current_account.id)
      @filtered_chg_category = get_filter_element(:filtered_chg_category, @current_account.id)

      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'changes', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
      FsLogger.import("Changes Import Creation Started")
      Dir["#{@base_dir}/Changes*.xml"].each do |change_name|
      filename = change_name.split("/").last
      file_path = File.join(@base_dir, filename)
        
        begin

          reader = Nokogiri::XML::Reader(File.open(file_path))
            while reader.read
                  if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "change"
                    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'total_changes')
                    save_change(reader.outer_xml, @alternate_user)
                  end
            end
        rescue Errno::ENOENT
          handle_format_error('freshservice')
          exit
        end
      end
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'changes', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
      FsLogger.import("Changes Import Creation Completed")
    end

    def read_releases_data
      @filtered_rel_groups = get_filter_element(:filtered_rel_groups, @current_account.id)  
      @filtered_rel_status = get_filter_element(:filtered_rel_status, @current_account.id)
      @filtered_rel_category = get_filter_element(:filtered_rel_category, @current_account.id)

      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'releases', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
      FsLogger.import("Releases Import Creation Started")
      Dir["#{@base_dir}/Releases*.xml"].each do |release_name|
      filename = release_name.split("/").last
      file_path = File.join(@base_dir, filename)
        
        begin

          reader = Nokogiri::XML::Reader(File.open(file_path))
            while reader.read
                  if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "release"
                    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'total_releases')
                    save_release(reader.outer_xml, @alternate_user)
                  end
            end
        rescue Errno::ENOENT
          handle_format_error('freshservice')
          exit
        end
      end
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'releases', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
      FsLogger.import("Releases Import Creation Completed")
      FsLogger.import("Workspace - #{current_context.name} Import Creation Completed") if fs_esm_enabled?('freshservice')
    end
end

require 'open-uri'
class Import::Freshdesk::FdFsCommonMigrations < Struct.new(:params)

  include Import::Freshdesk::FileUtil
  include Import::Freshdesk::Department
  include Import::Freshdesk::User
  include Import::Freshdesk::Group
  include Import::Freshdesk::FlexiField
  include Import::Freshdesk::Solutions
  include Import::CommonFunctions
  include Import::Constants
  include ::Ticket::TicketField::Memcache
  attr_accessor :params, :api_key, :source, :fields_mapping_opted, :alternate_email
  TICKET_SPLIT_COUNTER = 25

  def initialize(parameters = {}, key, base_dir)
    self.api_key = parameters[key][:api_key]
    self.source = (key == :freshdesk) ? "freshdesk" : "freshservice"
    @base_dir = base_dir
    self.params = parameters
    self.fields_mapping_opted = params[:mapping_opted].to_s.to_bool
    self.alternate_email = params[:alternate_email]
    Rails.logger.info "~~~~~ ~#{params} ~~~ ~#{params.inspect}"
  end

  def run_import
    @current_account = Account.current
    @current_user = AdminUser.find(params[:admin_user_id])
    return if @current_account.blank?
    begin
      @current_context = set_current_context(params[:workspace_name])
      handle_migration
      return true
    rescue => e
      NewRelic::Agent.notice_error(e)
      FsLogger.import("#{source} Import Failed due to #{e.message},#{e.backtrace.join("\n")}")
      handle_error(e.message, source)
      return false
    ensure
      Workspace.reset_current
    end
   end

  def handle_migration
    read_data_dept

    # Already FS import has the below  enqueue process.Restricting to avoid duplicate email after import completion.
    unless source.eql?("freshservice".freeze)
      SidekiqWorker.enqueue_at(10.minutes.from_now, Import::Zen::ZendeskImportStatus,
                                    { account_id: @current_account.id,
                                     current_user_id: @current_user.id ,
                                     source: source.to_sym })
    end
  end

  def read_data_dept
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'department', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("Department Import Creation Started")
    @dept_hash = Hash.new
    dept_file_name = "Companies*.xml"
    Dir.glob("#{@base_dir}/**").each do |file_path|
     file_name = file_path.split('/').last
     dept_file_name = "Departments*.xml" if file_name.include?("Departments")
    end
    Dir["#{@base_dir}/#{dept_file_name}"].each do |company_filename|
      filename = company_filename.split("/").last
      file_path = File.join(@base_dir, filename)
      begin
        reader = Nokogiri::XML::Reader(File.open(file_path))
        while reader.read
          if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and %w(company department).include?(reader.name)
            BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'total_departments')
            key, value = send("save_departments", reader.outer_xml)
            @dept_hash[key] = value
          end
        end
      rescue => e
        handle_error(e.message, source)
        return
      end
    end
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'department', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
    FsLogger.import("Department Import Creation completed")
    read_data_users
  end
      
  def read_data_users
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'user', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("User Import Creation Started")
    @user_hash = Hash.new
    Dir["#{@base_dir}/Users*.xml"] .each do |user_file_name|
      filename =  user_file_name.split("/").last
      file_path = File.join(@base_dir,filename)  
      agent_role = @current_account.roles.agent_role.id
      agent_limit = @current_account.subscription_from_cache.agent_limit.to_i
      @full_time_agents_count = @current_account.full_time_agents.count

      begin
        reader = Nokogiri::XML::Reader(File.open(file_path))
        while reader.read
          if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "user"
          BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'total_users')
          key, value = send("save_user", reader.outer_xml, @dept_hash, agent_role, agent_limit)
          @user_hash[key] = value
          end
        end
      rescue => e
        handle_error(e.message, source)
        return
      end
    end
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'user', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
    FsLogger.import("User Import Creation completed")
    read_data_groups
  end

  def read_data_groups
    @current_context = set_current_context(params[:workspace_name])
    @filtered_grp_groups = get_filter_element(:filtered_grp_groups, @current_account.id)

    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'group', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("Groups Import Creation Started")
    @group_hash = Hash.new
    Dir["#{@base_dir}/Groups*.xml"].each do |group_name|
      filename = group_name.split("/").last
      file_path = File.join(@base_dir, filename)

      begin
        reader = Nokogiri::XML::Reader(File.open(file_path))
        while reader.read
          if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "group"
            BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'total_groups')
            key, value = send("save_group", reader.outer_xml, @user_hash)
            @group_hash[key] = value unless key.nil?
          end
        end
      rescue => e
        handle_error(e.message, source)
        return
      end
    end
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'group', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
    FsLogger.import("Groups Import Creation completed")
    skip_fields_creation? ? read_data_tickets : read_custom_fields
  end

  def read_custom_fields
    @current_context = set_current_context(params[:workspace_name])
    BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash, 'ticket_fields', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("Ticket Fields Import Creation started")
    file_path = File.join(@base_dir, "ticket_fields.xml")

    begin
      position = 100 # Assuming max of 100 fields, hence setting this range for freshdesk
      reader = Nokogiri::XML::Reader(File.open(file_path))
      while reader.read
        if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "helpdesk-ticket-field"
          BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'total_cust_fields')
          safe_send("save_custom_fields", reader.outer_xml, position, @current_context.name)
          position += 1
        end
      end
    rescue => e
      handle_error(e.message, source)
      return
    end
    clear_cache
    BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash, 'ticket_fields', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
    FsLogger.import("Ticket Fields Import Creation completed")
    read_data_tickets
  end

  def read_data_tickets
    @current_context = set_current_context(params[:workspace_name])
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'ticket', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("Ticket Import Creation started")
    initialize_import_status('tickets')
    initialize_import_status('attachments')
    set_status_hash
    file_name_file_counter_mapping = {}
    ticket_counter = 0
    Dir.chdir @base_dir
    Dir.glob("*Ticket*") do |filename|
      begin
        file_path = File.join(@base_dir, filename)
        # upload all file chunks first.
        reader = Nokogiri::XML::Reader(File.open(file_path))
        file_counter = ticket_split_counter = 0
        ticket_xml = "<freshdesk-ticket>"
        while reader.read
          if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and (reader.name == "helpdesk-ticket" or reader.name == "ticket")
            ticket_xml << reader.outer_xml
            ticket_split_counter += 1
            ticket_counter += 1
          end
          if ticket_split_counter == TICKET_SPLIT_COUNTER
            ticket_xml << "</freshdesk-ticket>"
            CloudAdapter::Storage.store(get_s3_upload_path(file_counter, filename), ticket_xml, S3_CONFIG[:itil_bucket])
            file_counter += 1
            ticket_split_counter = 0
            ticket_xml = "<freshdesk-ticket>"
          end
        end
        unless ticket_xml.eql?("<freshdesk-ticket>")
          # upload parts which are less than 25
          ticket_xml << "</freshdesk-ticket>"
          CloudAdapter::Storage.store(get_s3_upload_path(file_counter, filename), ticket_xml, S3_CONFIG[:itil_bucket])
        else
          file_counter -= 1
        end
        file_name_file_counter_mapping[filename] = file_counter
      rescue Errno::ENOENT
        handle_format_error(source)
        exit
      end
    end
    enqueue_ticket_jobs(file_name_file_counter_mapping)

    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'total_tickets', ticket_counter)
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'ticket', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
    FsLogger.import("Ticket Import Enqueue of jobs completed")
    read_data_solutions
  ensure
    Dir.chdir Rails.root
  end

  def enqueue_ticket_jobs(file_name_file_counter_mapping)
    # reading all files
    file_name_file_counter_mapping.each do |filename, counter|
      for file_counter in 0..counter
        ticket_params = {
          file_path: get_s3_upload_path(file_counter, filename),
          account_id: @current_account.id,
          api_key: api_key,
          source: source,
          fields_mapping_opted: fields_mapping_opted,
          alternate_email: alternate_email
        }
        ticket_params[:workspace_name] = params[:workspace_name] if fs_esm_enabled?(source) || freshdesk?
        SidekiqWorker.enqueue(Import::Freshdesk::FreshdeskTicketImport, ticket_params)
      end
    end
  end

  def read_data_solutions
    @current_context = set_current_context(params[:workspace_name])
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'solution', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("Solution Import Creation Started")
    Dir["#{@base_dir}/Solutions*.xml"].each do |solution_name|
    filename = solution_name.split("/").last
    file_path = File.join(@base_dir, filename)
    alternate_user = Account.current.users.find_by(email: alternate_email)

      begin
      
        reader = Nokogiri::XML::Reader(File.open(file_path))
          while reader.read
                
               
                if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == "solution-category"
                  BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'total_solutions')
                  send("save_solution_folder", reader.outer_xml, alternate_user)
                end
             
          end
      rescue Errno::ENOENT
        handle_format_error(source)
        exit
      end
      end
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), 'solution', Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
      FsLogger.import("Solution Import Creation Completed")
  end


  private

  def freshdesk?
    source == 'freshdesk'
  end

  def freshservice?
    source == 'freshservice'
  end

  def skip_fields_creation?
    Rails.logger.info "~~~ skip_fields_creation?:- #{source} - #{fields_mapping_opted}"
    return true if freshservice? # No fields for FS-FS

    if fields_mapping_opted # Creation not required since existing destination fields will be used
      FsLogger.import('Ticket Custom Fields Creation skipped')
      return true
    end
    false
  end
   
   def set_status_hash
      status_hash = Hash.new 
      @current_account.ticket_statuses.each {|status| status_hash[status.name] = status.status_id}
      BaseRedis::SpamWatcher.save_full_hash_in_key(IMPORT_TICKET_STATUS_HASH % {:account_id => @current_account.id},status_hash)
      BaseRedis::SpamWatcher.set_expiry(IMPORT_TICKET_STATUS_HASH % {:account_id => @current_account.id},172800)
   end

   def get_s3_upload_path(file_counter, filename)
    fs_esm_enabled?(source) ?
    "migrations/#{@current_account.id}/#{@current_context.name}/#{file_counter}_#{filename}" :
    "migrations/#{@current_account.id}/#{file_counter}_#{filename}"
   end

   def initialize_import_status(node)
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), "total_#{node}", 0)
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), "#{node}_completed", 0)
    BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), "#{node}_queued", 0)
   end
end

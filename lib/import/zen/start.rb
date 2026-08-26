
class Import::Zen::Start < Struct.new(:params)

  include Import::Zen::FlexiField
  include Import::Zen::Ticket
  include Import::Zen::User
  include Import::Zen::FileUtil
  include Import::Zen::Group
  include Import::Zen::Forum
  include Import::Zen::Organization
  include Import::CommonFunctions
  include Import::Zen::Redis
  include Import::CustomField
  include Import::Constants
  include ::Ticket::TicketField::Memcache

  OBJECT_FILE_MAP = { organization: "organizations.xml" , user: "users.xml" , group: "groups.xml" , ticket: "tickets.xml" ,
                     record: "ticket_fields.json", category: "categories.xml", entry: "entries.xml", forum: "forums.xml" }
  # As we have removed forum as part of rails 4, so remvoing category method to skip forum category creation
  # Since we are converting forums as solution folder , entry as solution articles during zendesk to freshservice import, below code is needed.
  SUB_FUNCTION_MAP = { customers: [:organization, :user, :group], tickets: [:record, :ticket], forums: [:forum, :entry] }

  SPLIT_TICKET_COUNTER = 25
 
  
  attr_accessor :params, :username, :password, :fields_mapping_opted, :alternate_email

  def initialize(parameters = {})
    parameters.symbolize_keys!
    parameters[:zendesk].symbolize_keys! if parameters[:zendesk]
    self.params = parameters
    self.username = parameters[:zendesk][:user_name] # username required for api_key auth in Zen
    self.password = parameters[:zendesk][:api_key] # password is replaced by API-key
    self.fields_mapping_opted = params[:mapping_opted].to_s.to_bool
    self.alternate_email = params[:alternate_email]
  end

  def perform
    @current_account = Account.current
    @current_user = AdminUser.find(params[:admin_user_id])  
    return if @current_account.blank?
    begin
      # Workspace.primary_workspace.make_current
      @current_context = set_current_context_by_id(params[:ws_display_id])
      FsLogger.import("Workspace (#{@current_context.name}) has been selected in this ZD import")
      @base_dir = extract_zendesk_zip(params[:zendesk][:url], username, password)
      disable_notification(@current_account)
      @full_time_agents_count = @current_account.full_time_agents.count
      @agent_limit = @current_account.subscription_from_cache.agent_limit.to_i
      create_zendesk_import_id_field if @current_account.import_set_zendesk_ticket_id?
      FsLogger.import("Alternate email provided (#{alternate_email}) will be replacing deactivated requesters in this ZD import") if alternate_email.present?
      handle_migration(params[:zendesk][:files] , @base_dir)
      enable_notification(@current_account)
      delete_import_files @base_dir
    rescue => e
      NewRelic::Agent.notice_error(e)
      handle_error(e.message)
      true
    ensure
      Workspace.reset_current
      enable_notification(@current_account)
    end
  end
   
  def handle_migration(file_list, base_dir)
    import_list = file_list.reject(&:blank?)
    import_list = import_list.unshift("customers").uniq
    # we have planned to skip announcements and posts as part of zendesk to freshservice import till there is any specific requirement from customer
    import_list.delete_if {|record| record == "forums"} if !(solution_import?)
    BaseRedis::SpamWatcher.initialize_node_keys('attachments')
    import_list.each do |object|
      Import::Zen::Start::SUB_FUNCTION_MAP[object.to_sym].each do |func|
        if func != :record
          send('read_data', func.to_s)
        else
          next if fields_mapping_opted
          @current_context = set_current_context_by_id(params[:ws_display_id])
          file_path = File.join(@base_dir, Import::Zen::Start::OBJECT_FILE_MAP[func.to_sym])
          save_zd_custom_fields(file_path, @current_context.name)
        end
      end
    end
    clear_cache

    SidekiqWorker.enqueue_at(10.minutes.from_now, Import::Zen::ZendeskImportStatus, 
      { account_id: @current_account.id, current_user_id: @current_user.id, source: :zendesk })
  end
 
  def read_data(obj_node)
    @current_context = set_current_context_by_id(params[:ws_display_id])
    BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash, obj_node, Admin::DataImport::ZEN_IMPORT_STATUS[:started])
    FsLogger.import("#{obj_node} Import Creation started")
    BaseRedis::SpamWatcher.initialize_node_keys 'tickets' if obj_node.eql?("ticket")
    file_path = File.join(@base_dir , Import::Zen::Start::OBJECT_FILE_MAP[obj_node.to_sym])
    file_name_file_counter_mapping = {}
    file_counter =  ticket_split_counter = ticket_counter =  0
    ticket_xml = "<zendesk-ticket>"
    begin
      reader = Nokogiri::XML::Reader(File.open(file_path))
      while reader.read
        if reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT and reader.name == obj_node
          if obj_node.eql?("ticket")
            ticket_xml << reader.outer_xml
            ticket_split_counter += 1
            ticket_counter += 1
          end

          if ticket_split_counter == Import::Zen::Start::SPLIT_TICKET_COUNTER
            ticket_xml << "</zendesk-ticket>"
            CloudAdapter::Storage.store("migrations/#{@current_account.id}/#{file_counter}_#{Import::Zen::Start::OBJECT_FILE_MAP[obj_node.to_sym]}", ticket_xml, S3_CONFIG[:itil_bucket])
            file_counter += 1
            ticket_split_counter = 0
            ticket_xml = "<zendesk-ticket>"
          end

          unless obj_node.eql?('ticket')
            if SUB_FUNCTION_MAP[:customers].include?(obj_node.to_sym)
              send("save_#{obj_node}", reader.outer_xml)
            else
              send("save_#{obj_node}", reader.outer_xml, @current_context.name)
            end
          end
        end
      end

      unless ticket_xml.eql?("<zendesk-ticket>")
        #upload parts which are less than 25
        ticket_xml << "</zendesk-ticket>"
        CloudAdapter::Storage.store("migrations/#{@current_account.id}/#{file_counter}_#{Import::Zen::Start::OBJECT_FILE_MAP[obj_node.to_sym]}", ticket_xml, S3_CONFIG[:itil_bucket])
      else
        file_counter -= 1
      end
      if obj_node.eql?("ticket")
        file_name_file_counter_mapping[Import::Zen::Start::OBJECT_FILE_MAP[obj_node.to_sym]] = file_counter
        BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_tickets',ticket_counter)
      end
      BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,obj_node, Admin::DataImport::ZEN_IMPORT_STATUS[:completed])
      FsLogger.import("#{obj_node} Import Creation completed")
    rescue Errno::ENOENT
      handle_format_error
      exit
    end
    #add to resque here
    if obj_node.eql?("ticket")
      file_name_file_counter_mapping.each do |filename,counter|
        for file_counter in 0..counter
          file_path = "migrations/#{@current_account.id}/#{file_counter}_#{filename}"
          SidekiqWorker.enqueue(Import::Zen::ZendeskTicketImport, {
                                                                      file_path: file_path,
                                                                      account_id: @current_account.id,
                                                                      username: username,
                                                                      password: password,
                                                                      fields_mapping_opted: fields_mapping_opted,
                                                                      alternate_email: alternate_email,
                                                                      workspace_name: @current_context.name
                                                                    })
        end
      end
    end
  end

private

  def create_zendesk_import_id_field
    return if FlexifieldDefEntry.find_by(flexifield_alias: "zendesk_ticket_id_#{@current_account.id}")
    field_prop = {
      type: "number",
      field_type: "custom_number",
      label: "Zendesk Ticket Id",
      required: false,
      visible_in_portal: true,
      editable_in_portal: false,
      required_in_portal: false,
      position: 100,
      description: "Zendesk Ticket Id"
    }
    create_field(field_prop, @current_account)
  end

  def solution_import?
    params[:zendesk][:files].include?("solution")
  end

end
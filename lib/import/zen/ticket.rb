require 'open-uri'
module Import::Zen::Ticket
   
  ZENDESK_TICKET_STATUS = { 1 => 2, 2 => 3, 3 => 4, 4 => 5, 6 => 3 }
  ZENDESK_TICKET_TYPES = {}
  ZENDESK_TICKET_TYPES.default = "Incident"

  class Attachment < Import::FdSax
    element :url
    element :filename
  end
  
 class CustomField < Import::FdSax
    element "ticket-field-id" , :as => :field_id
    element :value 
 end

  class Comment < Import::FdSax
    element 'author-id', as: :user_id
    element 'created-at', as: :created_at
    element 'updated-at', as: :updated_at
    element 'is-public' , as: :public
    element :value, as: :body
    element :source
    elements :attachment, as: :attachments, class: Attachment
  end

 class TicketProp < Import::FdSax
    element "nice-id", :as => :display_id
    element :subject
    element :description
    element :frDueBy
    element "status-id" , :as => :status 
    element "created-at", :as => :created_at
    element "assignee-id", :as => :responder_id
    element "assigned-at" , :as => :assigned_at
    element "initially-assigned-at" , :as => :first_assigned_at
    element "solved-at" , :as => :resolved_at
    element "status-updated-at" , :as => :status_upated_at    
    element "due-date", :as => :due_by
    element "resolution-time" , :as => :resolution_time
    element "requester-id", :as => :requester_id
    element "priority-id" , :as => :priority_id
    element "ticket-type-id", :as => :ticket_type
    element "group-id" , :as => :group_id
    element "updated-at" , :as => :updated_at
    element "current-tags",  :as => :tags
    elements :comment , :as => :comments , :class =>Comment
    elements "ticket-field-entry" , :as => :custom_fields , :class => CustomField
    elements :attachment , :as => :attachments , :class => Attachment
    element "current-collaborators",  as: :cc_emails
 end

  def save_ticket(file_path, fields_mapping_opted = false, alternate_email = nil, workspace_name = '')
    s3_file_url = CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:itil_bucket], expires_in: 1.hour.to_i)
    @current_context = set_current_context(workspace_name)
    process_ticket_data(s3_file_url, fields_mapping_opted, alternate_email)
    CloudAdapter::Storage.delete(file_path, S3_CONFIG[:itil_bucket])
  end

  def process_ticket_data(s3_file_url, fields_mapping_opted, alternate_email)
    begin
      RequestStore.store[:bulk_tag_update] = true
      reader = Nokogiri::XML::Reader(URI.open(s3_file_url))
      while reader.read
        next unless (reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT) && (reader.name == 'ticket')
        process_ticket_element(reader.outer_xml, fields_mapping_opted, alternate_email)
      end
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  def process_ticket_element(ticket_xml, fields_mapping_opted, alternate_email)
    begin
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'tickets_queued')
      ticket_prop = TicketProp.parse(ticket_xml)

      status = ZENDESK_TICKET_STATUS[ticket_prop.status.to_i]
      ticket_type = ZENDESK_TICKET_TYPES[ticket_prop.ticket_type.to_i]
      custom_hash = fetch_custom_hash(fields_mapping_opted, ticket_prop.custom_fields)
      custom_hash.merge!("zendesk_ticket_id_#{@current_account.id}" => ticket_prop.display_id) if @current_account.import_set_zendesk_ticket_id?
      params = { ticket_prop: ticket_prop, status: status, ticket_type: ticket_type, custom_hash: custom_hash, source: 'zendesk', alternate_email: alternate_email, workspace_name: @current_context.name }
      Import::Imports::Tickets.new(params).perform
    rescue => e
      FsLogger.import("Zendesk Ticket Import Failure due to #{e.message}")
      NewRelic::Agent.notice_error(e, { ticket_xml: ticket_xml, custom_hash: custom_hash })
    end
  end

  def fetch_custom_hash(fields_mapping_opted, custom_fields = {})
    return if custom_fields.empty?
    custom_hash = {}
    ticket_fields = @current_context.ticket_fields.all_custom_fields
    if fields_mapping_opted
      zen_fs_mapping = fetch_zen_fs_mapping
      custom_fields.each do |custom_field|
        fs_field_names = zen_fs_mapping[custom_field.field_id.to_s].to_a
        ticket_fields.where(name: fs_field_names).each do |fs_field|
          field_val = fs_field.multi_select_field? ? custom_field.value.split(' ') : custom_field.value
          custom_hash.store(fs_field.name, field_val)
        end
      end
    else
      custom_fields.each do |custom_field|
        tkt_field = ticket_fields.find_by(import_id: custom_field.field_id.to_i)
        next if tkt_field.nil?
        field_val = tkt_field.multi_select_field? ? custom_field.value.split(' ') : custom_field.value
        custom_hash.store(tkt_field.name , field_val)
      end
    end
    custom_hash
  end

  def fetch_zen_fs_mapping
    fs_zen_mapping = BaseRedis::SpamWatcher.get_full_hash(Redis::RedisKeys.key(:zendesk_field_mapping, Account.current.id))&.to_hash || {}
    return {} if fs_zen_mapping.empty?
    fs_zen_mapping = fs_zen_mapping.reject { |_, fs_name| fs_name.empty? } # for empty mappings
    zen_fs_mapping = Hash.new { |hash, key| hash[key] = [] }
    fs_zen_mapping.each { |fs_name, zen_id| zen_fs_mapping[zen_id] << fs_name } # { zen_id_1 => [fs_name_1, fs_name_2], zen_id_2 => [fs_name_3] }
    zen_fs_mapping
  end

  def set_current_context(workspace_name)
    @current_context ||= begin
      Account.current.workspaces_from_cache_by_name.fetch(workspace_name, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
    end
  end
end

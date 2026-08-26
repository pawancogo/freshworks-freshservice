require 'open-uri'
module Import::Freshdesk::Ticket

  class Attachment < Import::FdSax
    element "attachment_url", as: :url
    element "content-file-name", as: :filename
  end
  
  class CustomField < Import::FdSax
    element "ticket-field-id", as: :field_id
    element :value 
  end
  
  class Comment < Import::FdSax
    element :id
    element "user-id", as: :user_id
    element "created-at", as: :created_at
    element "updated-at", as: :updated_at
    element :private, as: :public
    element :deleted
    element :source
    element "body-html", as: :body
    elements "helpdesk-attachment", as: :attachments, class: Attachment
    elements "attachment", as: :attachments, class: Attachment
  end

  class Tag < Import::FdSax
    element :name
  end
  
  class TicketProp < Import::FdSax
    element "created-at", :as => :created_at
    element :deleted
    element "description-html", :as => :description
    element "display-id", :as => :display_id
    element "due-by", :as => :due_by
    element "group-id" , :as => :group_id
    element "priority" , :as => :priority_id
    element "requester-id", :as => :requester_id
    element "responder-id", :as => :responder_id
    element :source
    element :spam
    element :status 
    element "department-name", :as => :department_name
    element :subject
    element "ticket-type", :as => :ticket_type
    element "updated-at" , :as => :updated_at
    element "status-name", :as => :status_name
    element :frDueBy
    element :category
    element 'sub-category', :as => :sub_category
    element 'item-category', :as => :item_category
    element 'workspace-id', as: :workspace_id
    elements "helpdesk-note" , as: :comments , class: Comment
    elements "note" , as: :comments , class: Comment
    element "custom_field" , as: :custom_fields
    elements "helpdesk-attachment", as: :attachments , class: Attachment
    elements "attachment", as: :attachments , class: Attachment
    elements "tag", as: :tags, class: Tag
  end

  def save_ticket(file_path, source = 'freshdesk', fields_mapping_opted = false, alternate_email = nil, workspace_name = '')
    s3_file_url = CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:itil_bucket], expires_in: 1.hour.to_i)
    s3_file_url = file_path if file_path == 'spec/fixtures/files/imports/freshdesk_ticket.xml'
    @current_context = set_current_context(workspace_name)
    process_ticket_data(s3_file_url, source, fields_mapping_opted, alternate_email)
    CloudAdapter::Storage.delete(file_path, S3_CONFIG[:itil_bucket])
  end

  def process_ticket_data(s3_file_url, source, fields_mapping_opted, alternate_email)
    begin
      RequestStore.store[:bulk_tag_update] = true
      reader = Nokogiri::XML::Reader(URI.open(s3_file_url))
      while reader.read
        next unless (reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT) && (reader.name == "helpdesk-ticket" or reader.name == "ticket")
        BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'tickets_queued')
        process_ticket_element(reader.outer_xml, source, fields_mapping_opted, alternate_email)
      end
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  def process_ticket_element(ticket_xml, source, fields_mapping_opted, alternate_email)
    begin
      @ticket_prop = TicketProp.parse(ticket_xml)
      status_hash = BaseRedis::SpamWatcher.get_full_hash(Import::Constants::IMPORT_TICKET_STATUS_HASH % { account_id: @current_account.id })
      status = status_hash[@ticket_prop.status_name].to_i
      cf_hash = (source == 'freshservice') ? Hash.from_xml((ticket_xml.match %r{(<custom_field>.*</custom_field>)}m).captures[0]) : fetch_fd_custom_field_hash(ticket_xml)

      custom_hash = fetch_custom_hash(fields_mapping_opted, source, cf_hash["custom_field"])
      Rails.logger.info "~~~ custom_hash:-#{fields_mapping_opted} - #{custom_hash}"

      custom_hash["custom_ticket_type_#{@current_account.id}"] ||= @ticket_prop.ticket_type unless source.eql?('freshservice')
      custom_hash.symbolize_keys!
      ticket_type = ['Incident', 'Service Request'].include?(@ticket_prop.ticket_type) ? @ticket_prop.ticket_type : 'Incident'
      params = { ticket_prop: @ticket_prop, status: status, ticket_type: ticket_type, custom_hash: custom_hash, source: source, alternate_email: alternate_email }
      params.merge!({ workspace_name: @current_context.name }) if fs_esm_enabled?(source) || (source == 'freshdesk')
      Import::Imports::Tickets.new(params).perform
    rescue => e
      NewRelic::Agent.notice_error(e, { ticket_xml: ticket_xml, custom_hash: custom_hash })
      FsLogger.import("#{source.upcase} Ticket Import Failure due to #{e.message}, #{e.backtrace} for ticket: #{@ticket_prop&.display_id}")
    end
  end

  def fetch_custom_hash(fields_mapping_opted, source, custom_fields = {})
    return {} if custom_fields.empty?
    custom_hash = {}
    if fields_mapping_opted
      mapping = fetch_mapping(source)
      Rails.logger.info "~~~ f-mapping:- #{mapping}"
      custom_hash = perform_fields_mapping(mapping, source, custom_fields)
    else
      Rails.logger.info "~~~ Inside else:- #{fields_mapping_opted}"
      unless custom_fields == "\n    " # no custom fields case
        custom_fields.each do |k, v|
          fd_id = (k.match(/(\d*$)/)).captures[0]
          fs_tag = k.sub(fd_id, @current_account.id.to_s)
          custom_hash[fs_tag] = v # hash of freshservice custom field tag => custom field value
        end
      end
    end
    Rails.logger.info "~~~ custom_hash--: #{custom_hash}"
    custom_hash
  end

  def perform_fields_mapping(mapping, source, custom_fields)
    custom_hash = {}
    ticket_fields, nested_fields = get_fields(source)
    unless custom_fields == "\n    " # no custom fields case
      custom_fields.each do |key, val| # cf_reference_number_3029194 => 4321
        Rails.logger.info "~~~ cf: #{[key, val]}"
        key = key.sub(/_[^_]+$/, '') if source == 'freshservice'
        dest_field_names = mapping.delete(key.to_s).to_a # using & removing the custom fields
        ticket_fields.where(name: dest_field_names).each { |dest_field| custom_hash[dest_field.name] = val }
        nested_fields.where(name: dest_field_names).each { |nf| custom_hash[nf.name] = val }
      end
    end
    Rails.logger.info "~~~ remaining default fields: #{mapping}"
    mapping.each do |src_fld, dest_fld|
      ticket_fields.where(name: dest_fld.to_a).each { |dest_field| custom_hash[dest_field.name] = @ticket_prop.send(src_fld) rescue nil }
    end
    custom_hash
  end

  def get_fields(source)
    @global_worskapce = @current_account.global_workspace_from_cache
    ticket_fields = @current_account.ticket_fields.all_custom_fields
    nested_fields = @current_account.nested_ticket_fields
    if source == 'freshdesk'
      ws_condition = { workspace_id: [@current_context.display_id, @global_worskapce.display_id] }
      ticket_fields = ticket_fields.where(ws_condition)
      nested_fields = nested_fields.where(ws_condition)
    end
    return ticket_fields, nested_fields
  end

  def fetch_fd_custom_field_hash(ticket_xml)
    custom_fields = ticket_xml.scan(%r{<custom_field>(.*?)</custom_field>}m)
    last_custom_field_content = custom_fields.last[0] # FD ticket_xml has custom_fields for both requester & ticket
    return Hash.from_xml("<custom_field>#{last_custom_field_content}</custom_field>")
  end

  def fetch_mapping(source)
    key = Redis::RedisKeys.key(:"#{source}_field_mapping", Account.current.id)
    mapping = BaseRedis::SpamWatcher.get_full_hash(key)&.to_hash
    Rails.logger.info "~~~ mapping:- #{mapping}"
    return {} if mapping.nil?
    mapping = mapping.reject { |_, src_fld_name| src_fld_name.empty? } # for empty mapping
    rev_mapping = Hash.new { |hash, key| hash[key] = [] }
    mapping.each { |dest_fld, source_fld| rev_mapping[source_fld] << dest_fld }
    rev_mapping
  end

  def set_current_context(workspace_name)
    @current_context ||= begin
      Account.current.workspaces_from_cache_by_name.fetch(workspace_name, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
    end
  end
end

# encoding: utf-8
module Mobile::Actions::Ticket
  
  include ActionView::Helpers::DateHelper
  include LookupFields::HandlerMethods
  
  NOTES_OPTION = {
      :only => [ :created_at, :user_id, :id, :private, :deleted ],
      :include => {
        :user => {
          :only => [ :name, :email, :id ],
          :methods => [ :avatar_url, :is_agent, :is_customer ]
        },
        :attachments => {
          :only => [ :content_file_name, :id, :content_content_type, :content_file_size ]
        }
      },
      :methods => [ :body_mobile, :source_name, :formatted_created_at ]
  }

  JSON_INCLUDE = {
    :responder => {
      :only => [ :name, :email, :id ],
      :methods => [ :avatar_url ]
    },
    :requester => {
      :only => [ :name, :email, :id, :is_agent, :is_customer  ],
      :methods => [ :avatar_url, :is_customer ]
    },
    :attachments => {
      :only => [ :content_file_name, :id, :content_content_type, :content_file_size ]
    }
  }

  VIEW_TABS = [
    "related_tickets",
    "activities",
    "cis"
  ]
  
  #used in public approval json
  PUBLIC_APPROVABLE_DETAIL = {
    :only    => [ :id, :display_id, :subject, :priority, :created_at, :updated_at],
    :methods => [ :formatted_created_at, :status_name, :priority_name,
                    :human_display_id,:description_html,:service_requested_items],
    :include => {
                  :requester => {
                    :only => [ :name, :id],
                    :methods => [ :avatar_url] 
                  }
                }                                      
  } 

  MOB_JSON_APPROVAL_LIST = {
    only: [ :id, :display_id, :subject, :priority],
    methods: [ :human_display_id,:first_requested_item_name,:requested_items_count],
    include: {
      requester: {
        only: [ :name, :id],
        methods: [ :avatar_url] 
      }
    },
    tailored_json: true
  }

  PUBLIC_APPROVABLE_MOB_JSON = {
    only: [:display_id],
    methods: [ :human_display_id, :service_requested_items, :collect_attachments ],
    include: {
      requester: {
        only: [ :name, :id],
        methods: [ :avatar_url]
      },
      attachments: {
        only: [ :content_file_name, :id, :content_content_type, :content_file_size ]
      }
    },
  }.deep_freeze

    MOB_ESM_JSON_INDEX = {
    only: [ :id, :display_id, :workspace_id, :subject, :priority, :status, :created_at, :updated_at, :ticket_type],
    methods: [ :ticket_subject_style, :ticket_sla_status, :ticket_sla_status_type, :status_name, :priority_name, :source_name, :requester_name,
                  :responder_name, :need_attention, :pretty_updated_date , :ticket_current_state, :human_display_id],
    include: {
      requester: {
        only: [:id, :name , :deleted]
      }
    },
    tailored_json: true,
    root: 'helpdesk_ticket'
  }

  MOB_JSON_SEARCH = { 
    :only => [ :id,:display_id,:subject,:priority],
    :methods => [ :ticket_subject_style,:ticket_sla_status, :status_name, :requester_name,:human_display_id,:description],
    :tailored_json => true,
    :root => 'helpdesk_ticket'
  }

  MOB_JSON_MERGE_SEARCH = { 
    :only => [ :id, :display_id, :subject, :created_at ],
    :methods => [ :requester_name,:human_display_id],
    :tailored_json => true
  }

  def to_mob_public_json
    json_inlcude = {
      :requester => {
        :only => [ :name ]
      },
      :attachments => {
        :only => [ :content_file_name, :id, :content_content_type, :content_file_size ]
      }
    }
    options = {
      :only => [ :id, :display_id, :subject, :description_html,:status, :priority,
                 :deleted, :ticket_type, :created_at, :updated_at ],
      :methods => [:status_name, :priority_name, :requester_name, :responder_name, 
        :source_name, :is_closed, :formatted_created_at, :human_display_id, :description, :description_html,:is_service_request],
      :tailored_json => true,
      :root => 'helpdesk_ticket',
      :include => json_inlcude,
    }
    result = as_json(options,false)
  end

  def to_mob_json(only_public_notes=false, include_notes=true,helpdesk_agent=true)

    @is_agent = helpdesk_agent
    json_inlcude = {
      :responder => {
        :only => [ :name, :email, :id ],
        :methods => [ :avatar_url ]
      },
      :requester => {
        only: [ :name, :email, :id, :is_agent, :is_customer, :deleted ],
        :methods => [ :avatar_url, :is_customer ]
      },
      :attachments => {
        :only => [ :content_file_name, :id, :content_content_type, :content_file_size ]
      }
    }
    if only_public_notes
     json_inlcude[:public_notes] = Mobile::Actions::Ticket::NOTES_OPTION 
    elsif include_notes
     json_inlcude[:notes] = Mobile::Actions::Ticket::NOTES_OPTION
    end
    ticket_fields = [ :id, :display_id, :subject, :description_html, :status, :priority, :deleted, :spam, :cc_email, :due_by, :ticket_type, :created_at, :updated_at]
    ticket_fields << :workspace_id if Workspace.multi_workspace_mode?
    options = {
      :methods => ticket_methods(helpdesk_agent),
      :include => json_inlcude,
      :tailored_json => true,
      root: 'helpdesk_ticket',
      only: ticket_fields
    }

    result = as_json(options,false)

    unless helpdesk_agent
      result["helpdesk_ticket"]["conversation_count"] = result["helpdesk_ticket"].delete("conversation_count_for_requester")
    end

    result
  end
  
  # can these be moved to constants?
	def to_mob_json_index
    as_json(MOB_ESM_JSON_INDEX, false)
  end
  
	def to_mob_json_search
    cloned_mob_json_search = MOB_JSON_SEARCH.clone
    cloned_mob_json_search[:only] << :workspace_id
    as_json(cloned_mob_json_search, false)
  end

  def to_mob_json_merge_search    
    as_json(MOB_JSON_MERGE_SEARCH)   
  end

  def to_mob_json_approval_list
    as_json(MOB_JSON_APPROVAL_LIST)
  end

  def formatted_created_at(format = "%B %e %Y @ %I:%M %p")
    format = format.gsub(/.\b[%Yy]/, "") if (created_at.year == Time.now.year)
    created_at.strftime(format)
  end

  def pretty_updated_date
    distance_of_time_in_words_to_now(updated_at) + " ago"
  end

  def ticket_current_state
    ticket_current_state = self.ticket_states.current_state
    t("ticket.ticket_user_list_status_"+ticket_current_state,:time_ago => time_ago_in_words(self.ticket_states.send(ticket_current_state)))
  end

  def ticket_sla_status
    closed_status = account.onhold_and_closed_statuses_from_cache
    sla_status(self,closed_status);
  end

  def ticket_sla_status_type
    account.onhold_and_closed_statuses_from_cache.include?(self.status)
  end
  
  def ticket_subject_style
    closed_status = account.onhold_and_closed_statuses_from_cache
    subject_style(self,closed_status)
  end

  def public_url
    return "" unless self.account.features_included?(:public_ticket_url)
    access_token = self.access_token.blank? ? self.get_access_token : self.access_token
    Rails.application.routes.url_helpers.public_ticket_url(access_token,:host => self.portal_host, :protocol=> self.url_protocol)
  end

  def ticket_methods(helpdesk_agent)
    tick_methods = [ :status_name, :priority_name, :requester_name, :responder_name, 
      :source_name, :is_closed, :to_emails, :selected_reply_email, :from_email,
      :formatted_created_at, :ticket_sla_status, :ticket_sla_status_type,
      :human_display_id, :public_url, :service_requested_items, :description, :description_html, :is_service_request, :oncall_ticket, :acknowledged_by_id]
    tick_methods.concat([:approval_status, :approval_status_name]) if self.service_request?
    if helpdesk_agent
      tick_methods << :conversation_count
    else
      tick_methods << :conversation_count_for_requester
    end
    tick_methods
  end

  def is_service_request
    self.service_request?
  end

  def service_requested_items        
    all_item_fields=[]
    if self.service_request?      
      if @is_agent
        requested_items = requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).includes([{item: [:icon , portal_visible_fields: [:nested_fields]]}, :requested_item_value])
      else 
        requested_items = account.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).includes([{item: [:icon , portal_visible_fields: [:nested_fields]]}, :requested_item_value])
        .where(service_request_id: self.related_ticket_ids)      
      end

      requested_items.each do |requested_item|  
        item = {}
        fields = []     
        item[:name] = requested_item.item.name
        item[:quantity] = requested_item.quantity
        item[:quantity_visibility] = requested_item.item.quantity_visibility
        item[:stage] = requested_item.stage
        item[:stage_name] = requested_item.stage_name
        item[:cost] = requested_item.item.cost_in_dollars
        item[:cost_with_currency] = (requested_item.item.cost_in_dollars == nil || self.account.currency_symbol == nil) ? "null" : "#{self.account.currency_symbol} #{requested_item.item.cost_in_dollars}"
        item[:cost_visibility] = requested_item.item.cost_visibility
        item[:description] = requested_item.item.description
        item[:short_description] = requested_item.item.short_description
        item[:icon_url] = requested_item.item.icon_url
        
        if @is_agent
          item_fields = requested_item.item.agent_fields
        else  
          item_fields = requested_item.item.requester_fields
        end  
        item_fields.each do |item_field|               
          fields << fetch_item_fields(item_field, requested_item)
          if item_field.has_section?
            item_value = requested_item.requested_item_value.send(item_field.column_name)
            sec_field_ids = item_field.fetch_opted_choice(item_value) if item_value
            next unless sec_field_ids.present?
            section_fields = @is_agent ? :sec_fields : :portal_sec_fields
            item_field.send(section_fields).each do |s_field|
              next unless s_field.id.in?(sec_field_ids)
              fields << fetch_item_fields(s_field, requested_item)
            end
          end
        end  
        item[:fields] = fields
        all_item_fields.push(item)
      end
    end

    all_item_fields    
  end 

  def fetch_item_fields item_field, requested_item
    field = {}
    field[:col_type] = item_field.col_type
    field[:label] = CGI.unescapeHTML(item_field.label) if item_field.label.present?
    field[:date_only] = item_field.is_date_only? if item_field.service_field_type == :custom_date_time

    if item_field.lookup_field?
      lf_object_id = requested_item.lookup_field_value&.send(item_field.column_name)
      lf_value = item_field.bo_lookup? ? Object.new.extend(LookupFields::BoLookupHelper).bo_source_values(item_field.bo_id, lf_object_id) : LookupFields::ViewHandler.get_datasource_value(item_field.data_source, lf_object_id)
      field_value = lf_value if lf_value
    elsif item_field.content_field?
      field_value = CGI.unescapeHTML(item_field.label) if item_field.label.present?
    elsif item_field.dependent?
      field[:nested_levels] = item_field.nested_level_json
      field_value = {}
      item_field.nested_level_json.each do |ff|
        field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = requested_item.requested_item_value.send(ff[:column_name])
      end
      field_value.merge!({category_val: requested_item.requested_item_value.send(item_field.column_name)})
    elsif item_field.multi_select_field?
      field_value = requested_item.msf_data(item_field, :value)
    else
      # RTE, formula, attachment, date, and standard fields use same source as web approval page
      field_value = requested_item.fetch_field_value_for_approvals(item_field)
    end    
    field[:field_value] = field_value
    field
  end

  def first_requested_item_name            
    self.requested_catalog_items.first.item.name  if self.requested_catalog_items && self.requested_catalog_items.first && self.requested_catalog_items.first.item
  end

  def requested_items_count
    self.requested_catalog_items.count if self.requested_catalog_items && self.requested_catalog_items
  end

  def requested_items?
    requested_items_count > 0
  end

  def collect_attachments
   [attachments, requested_item_attachments].flatten.compact.map do |attachment|
      {
        content_file_name: attachment.content_file_name,
        id: attachment.id,
        content_content_type: attachment.content_content_type,
        content_file_size: attachment.content_file_size
      }
    end
  end
end

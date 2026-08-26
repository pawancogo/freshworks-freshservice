 module AttachmentHelper


  def attachment_container(attachment, show_delete, page, note_id=nil)
    unless attachment.empty?
      output = ""
      output << %(<div class="attachment_wrapper mb20">)
      output << %(<ul class="attachment_list">)

      attachment.each do |attached|
        output << attachment_list(attached, show_delete, page, note_id)
      end

      output << %(</ul>)
      output << %(</div>)
      output.html_safe
    end
  end

  def attachment_list(attached, show_delete, page, note_id)
    unless attached.new_record?
      output = ""
      if show_delete
        output << %(<li class="attachment list_element" id="#{ dom_id(attached) }">)
      else
        output << %(<li class="attachment list_element #{ dom_id(attached) }">)
      end    
      output << %(<div>)

      if show_delete     
        if (page == "article")
          output << attachment_delete_link(helpdesk_attachment_path(attached))
        elsif (page == "cloud_file")
          output << attachment_delete_link(helpdesk_cloud_file_path(attached))
        elsif %w[ticket ticket_template change_template custom_attachment_approval_page].include? page
          output << attachment_delete_link(attachment_unlink_path(attached, note_id))
        elsif (page == "itil_attachment") #Added for ITIL 
          output << attachment_delete_link(itil_attachment_path(attached))
        else
          output << %(<span>)
          output << link_to("",'javascript:void(0)',:class => "delete mr10 #{ page }", :id =>"#{attached.id.to_s}")
          output << %(</span>)
        end
      end

      output << attached_icon(attached, page)

      output << %(<div class="attach_content">)
      
      if(page == "cloud_file")
        filename = attached.filename || URI::DEFAULT_PARSER.unescape(attached.url.split('/')[-1])
        output << link_to( h(filename.truncate(15)), attached.url , :target => "_blank", :title => h(filename))
        output << %(<span class="file-size cloud-file"></span>)
      else
        size = number_to_human_size attached.content_file_size
        attach_link = attached
        if for_public
          attach_link = helpdesk_attachment_path(attached, access_token: (params[:id] || params[:ticket_id]))
        elsif for_approval_public_page
          attach_link = helpdesk_attachment_path(attached, approval_token: params[:value])
        end
        output << content_tag( :div,link_to(h(attached.content_file_name.truncate(23)), attach_link, :target => "_blank", :title => h(attached.content_file_name)),:class => "ellipsis") 
        output << %(<span class="file-size">#{size}</span>)
      end

      output << %(</div>)
      output << %(</div>)
      output << %(</li>)
      output.html_safe
    end
  end

  def attached_icon(attached, page)
    output = ""
    if (page == "cloud_file".freeze)
        output << content_tag(:div, '', :class => "file-types-#{attached.provider}")
    else
      extname = attached.get_attachment_name.split('.')[-1] || ""
      if(extname.present? && extname.size <= 4 )
        output << content_tag( :div, content_tag( :span, extname ,:class => "file-type"), :class => 'attachment-type')
      else
        output << content_tag( :div, content_tag( :span ), :class => 'attachment-type')
      end
    end
    output.html_safe
  end

  def attachment_delete_link path_url
    link_to "", path_url, method: 'delete', class: "delete mr10", data: { confirm: t('attachment_delete') }, remote: true
  end

  def attachment_unlink_path(attachment, note_id = nil)
    (attachment.attachable_type != "Account" or note_id.blank?) ?
            helpdesk_attachment_path(attachment) :
            unlink_shared_helpdesk_attachment_path(attachment, {:note_id => note_id})
  end

  def fd_attachment_list(attached, note_id)
    output = ""
    output << %(<li class="attachment list_element" id="#{ note_id }">)
    output << %(<div>)
    extname = attached['name'].split('.')[-1] || ""
    if(extname.present? && extname.size <= 4 )
      output << content_tag( :div, content_tag( :span, extname, class: "file-type"), class: 'attachment-type')
    else
      output << content_tag( :div, content_tag( :span ), class: 'attachment-type')
    end
    size = number_to_human_size attached['size']
    output << %(<div class="attach_content">)
    output << content_tag( :div, link_to(h(attached['name'].truncate(23)), attached['attachment_url'], target: "_blank", rel: "noreferrer noopener", title: h(attached['name'])), class:  "ellipsis")
    output << %(<span class="file-size">#{size}</span>)
    output << %(</div>)
    output << %(</div>)
    output << %(</li>)
    output.html_safe
  end

  def delete_note_attachment?(object)
    privilege?(:edit_note, object, options: { workspace_id: object.notable.workspace_id }) || (privilege?(:edit_note_own) && current_user && current_user.owns_object?(object))
  end

  def delete_ticket_attachment(object)
    privilege?(:edit_ticket_properties, object)
  end

  private

    def for_public
      false
    end

    def for_approval_public_page
      false
    end
end

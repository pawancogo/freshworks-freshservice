class Helpdesk::AttachmentDrop < BaseDrop
  
  include ActionView::Helpers::NumberHelper
  include Rails.application.routes.url_helpers
    
  def initialize(source)
    super source
  end
  
  def url
    helpdesk_attachment_path(source)
  end

  def thumbnail
    if source.image?
      attachment_image_path(id: source.id, style: "thumb")
    else
      "#{asset_host_url}/assets/portal/file-type/def.png"
    end
  end

  def extension
    source.content_file_name.split('.')[-1]
  end

  def filename
    source.content_file_name
  end

  def size
    number_to_human_size source.content_file_size
  end

  def is_image?
    source.image?
  end

  def delete_url
    helpdesk_attachment_path(source)
  end

  def active
    # TODO: remove during esm_doc_list_view_m1 cleanup
    if Account.current.esm_doc_list_view_m1? && source.attachable_type.eql?('Catalog::RequestedDocument')
      source.attachable&.active
    else
      source.attachable.requested_document&.active
    end
  end

  def last_modified_at
    # TODO: remove during esm_doc_list_view_m1 cleanup
    if Account.current.esm_doc_list_view_m1? && source.attachable_type.eql?('Catalog::RequestedDocument')
      in_user_time_zone(source.attachable&.updated_at, :short_day_with_week)
    else
      in_user_time_zone(source.attachable.requested_document&.updated_at, :short_day_with_week)
    end
  end

  def requested_item_name
    # TODO: remove during esm_doc_list_view_m1 cleanup
    if Account.current.esm_doc_list_view_m1? && source.attachable_type.eql?('Catalog::RequestedDocument')
      source.attachable&.requested_item&.item&.name
    else
      source.attachable.requested_document&.requested_item&.item&.name
    end
  end
end
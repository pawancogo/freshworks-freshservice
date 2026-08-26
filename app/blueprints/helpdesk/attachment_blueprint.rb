class Helpdesk::AttachmentBlueprint < ApplicationBlueprint
  view :associated_skeleton do

    fields :description, :attachable_id, :attachable_type
    
    field :content_file_name, name: :name
    field :attachment_url_for_api, name: :attachment_url, if: ->(obj, _options) { obj.accessible? }
    field :content_content_type, name: :content_type
    field :content_file_size, name: :size
  end

  view :public_api do
    excludes :description, :attachable_id, :attachable_type
    field :canonical_url, if: ->(obj, _options) { obj.accessible? }
    field :accessible?, name: :has_access
  end

  view :private_api do
    include_view :public_api
    field :attachment_path, name: :canonical_path
    field :attachable_type, name: :attachable_type
    field :attachable_id, name: :parent_id
    include_view :requested_document_meta
    field :attachment_url_for_api, name: :attachment_url, if: ->(obj, _options) { obj.accessible? }
    field :accessible?, name: :has_access
    field :is_restricted, if: -> (_field, obj, _options) {
      if Account.current&.esm_doc_list_view_m1?
        obj.attachable_type.eql?('Catalog::RequestedDocument') ||
          (obj.attachable_type.eql?('Helpdesk::Note') && obj.attachable.document?)
      else
        obj.attachable_type.eql?('Helpdesk::Note') && obj.attachable.document?
      end
    } do |obj|
      obj.requested_document_restricted?
    end
    field(:uploaded_by) { |obj| obj.user&.name || I18n.t('uploaded_by.not_available') }
  end

  view :support do
    fields :id, :content_file_name, :content_content_type, :content_file_size

    field :attachment_path, if: ->(obj, _options) { obj.accessible_in_portal? }
    field :accessible_in_portal?, name: :has_access

    include_view :requested_document_meta
  end

  view :support_edit_info do
    include_view :private_api
    field :accessible_in_portal?, name: :has_access
  end

  view :requested_document_meta do
    field :active, if: -> (_field, obj, _options) { obj.doc_generator_attachment? } do |obj|
      if obj.attachable_type.eql?('Catalog::RequestedDocument')
        obj.attachable.active
      else
        obj.attachable.requested_document&.active
      end
    end
    field :last_modified_at, if: -> (_field, obj, _options) { obj.doc_generator_attachment? } do |obj|
      if obj.attachable_type.eql?('Catalog::RequestedDocument')
        obj.attachable.updated_at
      else
        obj.attachable.requested_document&.updated_at
      end
    end
    field :requested_item_name, if: -> (_field, obj, _options) { obj.doc_generator_attachment? } do |obj|
      if obj.attachable_type.eql?('Catalog::RequestedDocument')
        obj.attachable.requested_item&.item&.name
      else
        obj.attachable.requested_document&.requested_item&.item&.name
      end
    end
    field :storage_meta, if: -> (_field, obj, _options) {
      return false unless obj.doc_generator_attachment?
      if obj.attachable_type.eql?('Catalog::RequestedDocument')
        obj.attachable.storage_configured?
      else
        obj.attachable.requested_document.storage_configured?
      end
    } do |obj|
      if obj.attachable_type.eql?('Catalog::RequestedDocument')
        obj.attachable.storage_meta_api
      else
        obj.attachable.requested_document.storage_meta_api
      end
    end
  end

  view :association_summary do
    include_view :public_api
    field :attachment_path, name: :canonical_path
  end

  view :associated_attachments do
    field :id
    include_view :associated_skeleton
    excludes :description, :attachable_id, :attachable_type
  end

  view :export do
    fields :content_file_name, :content_content_type, :content_file_size
    field(:content_path) { |attachment| attachment.content.expiring_url(7.days.to_i) }
  end

  view :inline_export do
    fields :id, :content_file_name, :content_content_type, :content_file_size, :description, :attachable_type
    field(:content_remote_url) { |attachment| attachment.content.expiring_url(7.days.to_i) }
  end

  view :requested_document_attachment do
    fields :id
    field :content_file_name, name: :name
    field :content_content_type, name: :content_type
    field :content_file_size, name: :size
    field(:expiring_url) { |obj| obj.attachment_url_for_api(true, expires_in: 15.minutes.to_i) }
  end

  view :requester_timeline_api do
    field :content_file_name, name: :name
    field :canonical_url, if: ->(obj, _options) { obj.accessible? }
    field :attachment_url_for_api, name: :attachment_url, if: ->(obj, _options) { obj.accessible? }
    field(:canonical_path) { |obj| obj.attachment_path }
  end

  view :custom_attachment_field_changes do
    fields :id, :created_at, :updated_at
    field :content_file_name, name: :name
    field :content_file_size, name: :size
    field :content_content_type, name: :content_type
  end

  view :custom_attachment_field do
    include_view :custom_attachment_field_changes
    field :attachable_type
    field :attachable_id, name: :parent_id
    field :accessible?, name: :has_access
    field :attachment_path, name: :canonical_path
  end

  view :custom_attachment_field_with_url do
    include_view :custom_attachment_field
    field :attachment_url_for_api, name: :attachment_url, if: ->(obj, _options) { obj.accessible? }
  end

  view :custom_attachment_field_support do
    fields :id, :content_file_name, :content_content_type, :content_file_size
    field :attachment_path, if: ->(obj, _options) { obj.accessible_in_portal? }
    field :accessible_in_portal?, name: :has_access
  end
end

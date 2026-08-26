# frozen_string_literal: true
class RequestedDocumentBlueprint < ApplicationBlueprint
  view :requested_documents do
    fields :id, :created_at
    association :attachment, blueprint: ::Helpdesk::AttachmentBlueprint, view: :private_api
    association :requested_item, blueprint: Ticket::RequestedItemBlueprint, view: :requested_ticket_skeleton, name: :service_request
  end

  view :basic do
    fields :id
  end

  view :basic_info do
    fields :id, :status, :cancelled_at, :expired_at, :esign_app_id
    association :cancelled_by, blueprint: UserBlueprint, view: :summary
  end

  view :private_list_api do
    include_view :basic_info
    field :esign_provider_name
    association :requested_item, blueprint: Ticket::RequestedItemBlueprint, view: :basic_with_item_info
  end

  view :public_api_index do
    include_view :basic
    fields :status, :active, :requested_item_id, :created_at, :updated_at
    field :version_id, name: :version
    field :user_id, name: :requester_id
    field :template_id, name: :document_template_id
    field(:ticket_id) { |obj| obj.requested_item.service_request.display_id }
    association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :requested_document_attachment
    field :storage_meta_hash, name: :storage_meta, if: -> (obj, options) { options[:storage_meta] && obj.storage_app_id.present? }
    association :user, blueprint: UserBlueprint, view: :primary_contact_details, name: :requester, if: -> (_obj, options) { options[:requester] }
  end

  view :private_api do
    include_view :basic_info
    fields :presigned_url, :resolved_properties, :version_id
  end

  view :marketplace_send_for_esign do
    field :id, name: :fs_document_id
    field :requested_item_id, name: :fs_requested_item_id
    field(:fs_ticket_id) { |obj| obj.requested_item.service_request.display_id }
    field(:fs_document_s3_url) { |obj| obj.presigned_url }
  end

  view :active_requested_document do
    include_view :basic_info
    field(:error_code) { |obj| obj.signature_meta.dig('error_code') }
    field :requested_item_id
    field(:meta) { |obj| JSON.parse(BaseRedis.get_key(ESignature::Utils.esign_code(obj.requested_item)) || '{}') }
  end

  view :standard do
    [:name, :active, :restricted, :requested_item_id, :user_id, :owner_id, :group_id, :workspace_id, :created_at, :updated_at, :signed_at, :generated_at, :esign_app].each do |attr|
      field attr, if: ->(_, _) { Account.current.esm_doc_list_view? }
    end
    field :status_hash, name: :status, if: ->(_, _) { Account.current.esm_doc_list_view? }
  end

  view :associated_skeleton do
    include_view :basic
    include_view :standard
    fields :created_at, :updated_at, :active, :requested_item_id, :user_id # esm_doc_list_view? cleanup: remove the line
  end

  view :skeleton do
    include_view :associated_skeleton
    field :esign_provider_name, name: :esign_app_name
    field(:ticket_id) { |obj| obj.requested_item&.service_request&.display_id }
    field :template_id, name: :document_template_id
    field :version_id, name: :version
  end

  view :list_view do
    fields :id, :name, :created_at, :updated_at, :generated_at, :workspace_id, :canonical_url, :restricted

    association :user, blueprint: ::UserBlueprint, view: :support, name: :requester
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :basic
    association :requested_item, blueprint: ::Ticket::RequestedItemBlueprint, view: :requested_ticket_skeleton, name: :service_request
    association :document_template, blueprint: ::DocumentGenerator::TemplateBlueprint, view: :summary
  end

  view :central_skeleton do
    include_view :skeleton
    field :status_hash, name: :status # esm_doc_list_view? cleanup: remove the line
    field :storage_meta_hash, name: :storage_meta, if: -> (_field, obj, _options) { obj.storage_app_id.present? }
    field :custom_fields_hash, name: :custom_fields, if: ->(_, _) { Account.current.esm_doc_list_view? }
  end

  view :central_heavy_fields do
    include_view :central_skeleton
  end

  view :central_associations do
    association :attachment, blueprint: ::Helpdesk::AttachmentBlueprint, view: :requested_document_attachment
    association :user, blueprint: ::UserBlueprint, view: :basic, name: :requester, if: ->(_, _) { Account.current.esm_doc_list_view? }
    association :owner, blueprint: ::UserBlueprint, view: :basic, if: ->(_, _) { Account.current.esm_doc_list_view? }
    association :document_template, blueprint: ::DocumentGenerator::TemplateBlueprint, view: :summary, if: ->(_, _) { Account.current.esm_doc_list_view? }
  end

  view :note_conversation_base do
    field :id
    field :name do |obj|
      obj.attachment&.content_file_name
    end
    field :active
    field :requested_item_name do |obj|
      obj.requested_item&.item&.name
    end
    field :is_restricted do |obj|
      obj.attachment&.requested_document_restricted? || false
    end
    field :last_modified_at do |obj|
      obj.updated_at
    end
    field :storage_meta, if: -> (_field, obj, _options) {
      obj.storage_configured?
    } do |obj|
      obj.storage_meta_api
    end
  end

  view :note_conversation_api do
    include_view :note_conversation_base
    association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
  end

  view :requester_timeline do
    fields :id, :active
    field :status_hash, name: :status
    association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :requester_timeline_api
    association :owner, blueprint: UserBlueprint, view: :basic, name: :generated_by
  end

  view :note_conversation_public_attachments do
    include_view :note_conversation_base
    association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end
end

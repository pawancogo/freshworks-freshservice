# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  edit_service_catalog do
    resource :"document_generator/template", only: [:index, :show, :create, :update, :destroy, :extract_placeholders, :preview, :preview_progress, :download_sample_file, :e_sign_consumption, :fetch_usage_widget, :fetch_catalog_items, :esign_settings, :get_esign_settings, :storage_app_placeholder], visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create], visible_to: [:business_agent]
  end

  admin_tasks do
    resource :"document_generator/requested_document", only: [:update_status, :update_storage_status]
    resource :'e_signature/esign_app', only: [:destroy, :stats]
    resource :'document_generator/storage_app', only: [:stats, :destroy]
  end

  helpdesk_actions do
    resource :'e_signature/esign_app', only: [:index], visible_to: [:business_agent]
    resource :'document_generator/storage_app', only: [:index], visible_to: [:business_agent]
    resource :'document_generator/template', only: [:auto_suggest, :fields], visible_to: [:business_agent]
  end

  generate_view_docs do
    resource :"document_generator/requested_document", only: [:index], visible_to: [:business_agent]
  end

  view_requested_document do
    resource :'ticket/requested_item', only: [:active_requested_document, :active_requested_documents, :document_fulfillment_settings], visible_to: [:business_agent]
    resource :"document_generator/requested_document", only: [:index, :show, :signature_requests, :filter, :bulk_download], visible_to: [:business_agent]
    resource :"search/v2/spotlight", only: [:requested_documents], visible_to: [:business_agent]
  end

  generate_requested_document do
    resource :'ticket/requested_item', only: [:template_properties, :fetch_draft_document, :document_preview, :fetch_update_preview, :generate_document], visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create, :remind], visible_to: [:business_agent]
    resource :"document_generator/requested_document", only: [:update, :cancel], visible_to: [:business_agent]
  end

  view_requested_document_restricted do
    resource :'ticket/requested_item', only: [:active_requested_document, :active_requested_documents, :document_fulfillment_settings], visible_to: [:business_agent]
    resource :"document_generator/requested_document", only: [:index, :show, :signature_requests, :filter, :bulk_download], visible_to: [:business_agent]
    resource :"search/v2/spotlight", only: [:requested_documents], visible_to: [:business_agent]
  end

  generate_requested_document_restricted do
    resource :'ticket/requested_item', only: [:template_properties, :fetch_draft_document, :document_preview, :fetch_update_preview, :generate_document], visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create, :remind], visible_to: [:business_agent]
    resource :"document_generator/requested_document", only: [:update, :cancel], visible_to: [:business_agent]
  end

  delete_requested_document do
    resource :"document_generator/requested_document", only: [:destroy, :bulk_destroy], visible_to: [:business_agent]
  end

  delete_requested_document_restricted do
    resource :"document_generator/requested_document", only: [:destroy, :bulk_destroy], visible_to: [:business_agent]
  end
end

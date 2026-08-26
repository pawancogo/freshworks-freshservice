# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  edit_service_catalog do
    resource :"service_catalog/service_item", only: [:create, :update]
    resource :"service_catalog/shared_field", only: [:index, :show, :linked_forms, :consolidated_forms], visible_to: [:business_agent]
  end

  delete_service_catalog do
    resource :"service_catalog/service_item", only: [:destroy]
  end

  create_shared_fields do
    resource :"service_catalog/shared_field", only: [:create, :index, :show, :link, :linked_forms], visible_to: [:business_agent]
  end

  edit_shared_fields do
    resource :"service_catalog/shared_field", only: [:update, :index, :show, :link, :unlink, :linked_forms, :archive_multiple, :unarchive_multiple, :archive, :unarchive], visible_to: [:business_agent]
  end

  delete_shared_fields do
    resource :"service_catalog/shared_field", only: [:index, :show, :destroy, :destroy_multiple, :linked_forms], visible_to: [:business_agent]
  end
end

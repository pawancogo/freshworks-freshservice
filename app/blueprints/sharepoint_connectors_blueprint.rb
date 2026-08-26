class SharepointConnectorsBlueprint < ApplicationBlueprint
  view :index do
    fields :id, :tenant_id, :domain
    field :selected_sites, name: :site_ids
  end
  view :sites do
    field :identifier, name: :id
    fields :display_name, :url
    field(:sharepoint_connector_id) do |site, options|
      options[:sharepoint_connector_id]
    end 
  end

  # sharepoint /sites api
  # view :sites do
  #   field :webUrl, name: :id
  #   field :webUrl, name: :url
  #   field :displayName, name: :display_name
  #   field(:sharepoint_connector_id) do |site, options|
  #     options[:sharepoint_connector_id]
  #   end 
  # end
end

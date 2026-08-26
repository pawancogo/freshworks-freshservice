# frozen_string_literal: true

module Entity
  class EntityBlueprint < ApplicationBlueprint
    view :basic do
      fields :name, :status
      field :display_id, name: :id
    end

    view :skeleton do
      fields :description, :created_by, :created_at, :updated_at, :logo_id, :logo_icon, :language, :timezone, :email_domains
      field :logo_url, name: :entity_logo
    end

    view :default do
      include_view :basic
      include_view :skeleton
      field :subscribed_workspace_ids, name: :workspace_ids
    end

    view :index do
      include_view :default
    end

    view :details do
      include_view :index
    end

    view :autocomplete do
      include_view :basic

      field :logo_url, name: :entity_logo
      fields :logo_id, :logo_icon
      exclude :workspace_ids
    end
  end
end

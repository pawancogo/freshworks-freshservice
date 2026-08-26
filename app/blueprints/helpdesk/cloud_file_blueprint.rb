# frozen_string_literal: true
class Helpdesk::CloudFileBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    field :application_id
    field :url, name: :attachment_url
    field :filename, name: :name
    field :provider
  end

  view :public_api do
    excludes :application_id
    field :accessible?, name: :has_access
  end

  view :private_api do
  	include_view :associated_skeleton
  	fields :created_at, :updated_at
    field :accessible?, name: :has_access
  end
end

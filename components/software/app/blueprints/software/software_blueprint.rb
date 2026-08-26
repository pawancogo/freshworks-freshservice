# frozen_string_literal: true
class Software::SoftwareBlueprint < ApplicationBlueprint
  view :public_index do
    fields :id, :name, :publisher_name, :description, :category
    field :logo_url do |software|
      software.cdn_logo_url
    end
  end

  # To be used for pushing central specific payload
  view :central_skeleton do
    excludes :created_at, :updated_at
    fields :id, :name, :alternate_names, :description, :category, :publisher_name, :is_suite
    field :account_id do
      0
    end
  end
end

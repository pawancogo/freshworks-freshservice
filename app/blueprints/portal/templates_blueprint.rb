# frozen_string_literal: true

class Portal::TemplatesBlueprint < ApplicationBlueprint
  view :support do
    fields :header, :footer
    field :layout, name: :page_layout
  end
  view :portal_designer_migration do
    fields :preferences, :custom_css, :footer, :layout, :head
  end
end

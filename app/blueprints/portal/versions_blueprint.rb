# frozen_string_literal: true

class Portal::VersionsBlueprint < ApplicationBlueprint
  view :show do
    field :msp_enabled do |version, _options|
      version.account.msp_enabled?
    end
    field :id do |version, options|
      options[:id] || version.id
    end
    fields :portal_id, :updated_at, :description, :title
    field :content_with_fallback, name: :content
    association :published_by, blueprint: UserBlueprint, view: :summary
    field :draft do |version, _options|
      version.id.blank?
    end
    association :portal, blueprint: PortalBlueprint, view: :versioning
    field :modified_pages
    field(:support_v1) { !Account.current.support_v2? }
    field(:try_portal_designer_erm) { Account.current.try_portal_designer_erm? }
  end

  view :layout do
    field :header_with_published_fallback, name: :header
    field :footer_with_published_fallback, name: :footer
    field :layout_with_published_fallback, name: :page_layout
  end
end

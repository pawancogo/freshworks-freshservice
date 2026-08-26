# frozen_string_literal: true
module Solution
  class ArticleVersionBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :id, :article_id, :name, :status
      association :created_by, blueprint: UserBlueprint, view: :support
      association :updated_by, blueprint: UserBlueprint, view: :support
      field :restored_from do |version|
        ArticleVersionBlueprint.render_as_json(version.restored_from, view: :public) if version.restored_from
      end
      field :published_version_id, if: ->(_, options) { options[:published_ids].present? } do |version, options|
        options[:published_ids][version.id]
      end
    end

    view :show do
      include_view :skeleton
      fields :title, :description
      field :attachments do |version|
        Helpdesk::AttachmentBlueprint.render_as_json(version.attachments, view: :private_api)
      end
      field :cloud_attachments, name: :cloud_files do |version|
        Helpdesk::CloudFileBlueprint.render_as_json(version.cloud_attachments, view: :private_api)
      end
    end

    view :public do
      fields :id, :name
    end
  end
end

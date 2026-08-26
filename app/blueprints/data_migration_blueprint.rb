# frozen_string_literal: true
class DataMigrationBlueprint < ApplicationBlueprint
  include DataMigrationConstants

  view :skeleton do
    fields :status, :source_workspace_id, :target_workspace_id

    field :total_count do |obj|
      obj.total_count || 0
    end

    field :moved_count do |obj|
      obj.moved_count || 0
    end

    field :created_by do |obj|
      obj.created_by&.id
    end

    field :filters do |obj|
      obj.humanize_filters || []
    end

    field :url do |obj|
      obj.attachments.detect { |att| SUPPORTED_MODULES.map { |t| t.pluralize }.include?(att.description) }&.attachment_url_for_api
    end

    field :module do |obj|
      MIGRATION_TYPE.key(obj.migration_type).to_s.capitalize
    end
  end
end

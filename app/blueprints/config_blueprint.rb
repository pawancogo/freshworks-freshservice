# frozen_string_literal: true

class ConfigBlueprint < ApplicationBlueprint
  # Used for IM
  view :config_export do
    fields :config, :config_type
    transform ConfigTransformer
  end

  view :skillset_config do
    field :published_exists do |obj|
      obj && obj.config[:published_exists]
    end

    field :ticket do |obj|
      obj && obj.config[:ticket]
    end

    field :draft_exists do
      ::Workspace.current.skillsets.draft.exists?
    end

    field :last_modified_at do |obj|
      next unless obj
      obj.config[:published_exists] ? obj.config[:last_published_at] : obj.config[:last_modified_at]
    end
  end

  # To be used for pushing central specific payload
  view :central_heavy_fields do
    fields :config, :config_type, :workspace_id
    field :config_type_name do |obj|
      Config::TYPES_BY_TOKEN[obj.config_type]
    end
    field( :bundle_id ) { Account.current.freshid_bundle_id }
    field(:fr_account_id) { Account.current.fr_app.nil? ? nil : Account.current.fr_app.configs[:inputs][:fr_account_id] }
  end
end

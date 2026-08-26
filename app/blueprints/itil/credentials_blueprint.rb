# frozen_string_literal: true
class Itil::CredentialsBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :workspace_id, :credential_type, :last_updated_by, :created_by
    field :request_type, if: ->(obj, _options) { obj.oauth2? } do |obj, _options|
      obj.credential_data['credentials']['req_type']
    end
    field :grant_type, if: ->(obj, _options) { obj.oauth2? } do |obj, _options|
      obj.credential_data['credentials']['grant_type']
    end
    field :scope, if: ->(obj, _options) { obj.oauth2? } do |obj, _options|
      obj.credential_data['credentials']['scope']
    end
    field :app_name, if: ->(obj, _options) { obj.oauth2? } do |obj, _options|
      obj.credential_data['credentials']['app_name']
    end
  end

  view :central_associations do
    association :last_updated_user, blueprint: UserBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :private_api_show do
    fields :id, :created_at, :updated_at, :name, :active
    field :workspace_id
    field :credential_type, name: :credential_type_value do |obj, _option|
      Itil::CredentialsConstants::TYPES[obj.credential_type]
    end
    field :credential_data do |obj, _option|
      obj.decrypted_cred_data&.dig('credentials') || {}
    end
    field :credential_type, name: :credential_type_id
    association :last_updated_user, blueprint: UserBlueprint, view: :basic
  end

  view :config_export do
    fields :name, :credential_type, :active
    field(:credential_data) { |cred| cred.read_attribute(:credential_data) }
    field(:oauth_token) { |cred| cred.oauth_token || {} }
  end

  view :channel_api_show do
    include_view :private_api_show
    field :credential_data do |obj, _option|
      obj.credential_data_decrypted&.dig('credentials') || {}
    end
    field :access_token
  end

  view :private_api_list do
    fields :name, :active, :id, :created_at, :updated_at
    field :credential_type, name: :credential_type_id
  end
end

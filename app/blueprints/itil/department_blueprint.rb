# frozen_string_literal: true
class Itil::DepartmentBlueprint < ApplicationBlueprint
  view :basic do
    field(:name) { |dept| CGI.unescapeHTML(dept.name) }
  end

  view :associated_skeleton do
    fields :head_id, :head_name, :prime_user_id, :prime_user_name
    field :domains do |obj|
      obj.department_domains.map(&:name).join(', ')
    end
  end

  view :central_skeleton do
    fields :api_name, :created_by, :updated_by
    field :workspace_id
    field :workspace_name do |department|
      department.workspace_name
    end
    field :workspace_status do |department|
      department.workspace_status
    end
  end

  view :central_heavy_fields do
    field(:description) { |dept| dept.description.present? ? CGI.unescapeHTML(dept.description) : dept.description }
    field :custom_field_hash, name: :custom_fields
  end

  view :central_associations do
    association :head, blueprint: UserBlueprint, view: :associated_skeleton
    association :prime_user, blueprint: UserBlueprint, view: :associated_skeleton
    field :domains do |obj|
      obj.department_domains.map(&:name).join(', ')
    end
  end

  view :public_api do
    exclude :head_id
    field :head_id, name: :head_user_id, account_mode: :itsm
    field :head_name, account_mode: :itsm
    field :prime_user_id, name: :prime_user_id, account_mode: :itsm
    field :prime_user_name, account_mode: :itsm
    field :workspace_id
    field :domains, account_mode: :itsm do |obj|
      obj.department_domains.map(&:name)
    end
    field :custom_fields
  end

  view :support do
    field :id
    field(:name) { |dept| CGI.unescapeHTML(dept.name) }
  end

  view :choices do
    field :id
    field :name, name: :value do |dept|
      CGI.unescapeHTML(dept.name)
    end
  end

  view :department_head do
    association :head, blueprint: UserBlueprint, view: :summary
  end

  view :private_api_show do
    include_view :support
    fields :created_at, :updated_at, :description
    field :head_name, account_mode: :itsm
    field :prime_user_id, account_mode: :itsm
    field :prime_user_name, account_mode: :itsm
    field :head_id, name: :head_user_id, account_mode: :itsm
    field :custom_field, name: :custom_fields
    field :domains, name: :domain_names, account_mode: :itsm do |obj|
      obj.department_domains.map(&:name).join(',')
    end
  end

  view :config_export do
    fields :name, :description, :domain_names, :custom_field
    field :invalid_domains_present?, name: :skip_domain_validation
    field :head do |department|
      department.head&.api_name
    end

    field :prime_user do |department|
      department.prime_user&.api_name
    end

    field :members do |department|
      department.users.map(&:api_name)
    end
  end

  view :config_dependencies do
    association :head, blueprint: InstanceManagement::EntityDependencyBlueprint do |dep, _options|
      dep.head&.im_dependency_root
    end

    association :prime_user, blueprint: InstanceManagement::EntityDependencyBlueprint do |dep, _options|
      dep.prime_user&.im_dependency_root
    end

    transform InstanceManagement::DependencyTransformer
  end

  view :autocomplete do
    field :id
    field :name, name: :value
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :autocomplete, if: ->(_field_name, _department, options = {}) { options.fetch(:include_workspace, true) }
  end

  view :entity_meta_data do
    fields :id, :name
    field :workspace, if: ->(_department, options) { options[:include_workspace_data] } do |department, _options|
      WorkspaceBlueprint.render_as_hash(department.workspace, view: :autocomplete)
    end
  end
end

# frozen_string_literal: true
class Asset::RelationshipBlueprint < ApplicationBlueprint
  view :private_api_index do
    field :nodes
    field :edges
  end

  view :public_api_index do
    include_view :basic
    field :relationship_id, name: :relationship_type_id
    field :primary_id, extractor: RelationshipExtractor
    field :primary_type do |relationship|
      Asset::RelationshipConstants::NODE_MODULE_NAME_BY_KLASS[relationship.primary_type.constantize]&.to_s&.singularize
    end
    field :secondary_id, extractor: RelationshipExtractor
    field :secondary_type do |relationship|
      Asset::RelationshipConstants::NODE_MODULE_NAME_BY_KLASS[relationship.secondary_type.constantize]&.to_s&.singularize
    end
    fields :created_at, :updated_at
  end

  view :associated_skeleton do
    fields :relationship_id, :primary_id, :primary_type, :secondary_id, :secondary_type, :is_manual
  end

  view :central_associations do
    association :relationship, blueprint: Cmdb::RelationshipTypeBlueprint, view: :associated_skeleton
    association :primary, blueprint: ->(primary) { get_central_association_blueprint(primary.class.to_s) }, view: :associated_skeleton do |obj|
      (obj.primary_type == 'Agent') ? obj.primary.user : (obj.primary_type == 'Cmdb::Application') ? Cmdb::Application.unscoped.find_by(account_id: Account.current.id, id: obj.primary_id) : obj.primary # Agent payload in central push is in the format of user payload.
    end
    association :secondary, blueprint: ->(secondary) { get_central_association_blueprint(secondary.class.to_s) }, view: :associated_skeleton do |obj|
      (obj.secondary_type == 'Agent') ? obj.secondary.user : (obj.secondary_type == 'Cmdb::Application') ? Cmdb::Application.unscoped.find_by(account_id: Account.current.id, id: obj.secondary_id) : obj.secondary
    end
    transform Asset::RelationshipCentralAssociationTransformer
  end

  def self.get_central_association_blueprint(association_type)
    case association_type
    when 'User', 'Agent'
      UserBlueprint
    when 'Itil::Department'
      Itil::DepartmentBlueprint
    when 'Cmdb::ConfigItem'
      Asset::ConfigItemBlueprint
    when 'Cmdb::Application'
      Software::ApplicationBlueprint
    end
  end
end

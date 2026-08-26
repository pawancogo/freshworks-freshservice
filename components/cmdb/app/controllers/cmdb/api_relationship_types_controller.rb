# frozen_string_literal: true
class Cmdb::ApiRelationshipTypesController < Cmdb::ApplicationController
  around_replica_for(actions: %i[index])

  def index
    super
    render_view(Cmdb::RelationshipTypeBlueprint, @items, 200, { view: :public_api_index , root: :relationship_types})
  end

  private

  def scoper
    current_account.relationship_types
  end

  def feature_name
    FeatureConstants::CMDB
  end

  def validate_filter_params
    permittable_params = ApiConstants::DEFAULT_INDEX_FIELDS - %w(order_by order_type)
    params.permit(permittable_params)
    filter = FilterValidation.new(params, nil, true)
    render_errors(filter.errors, filter.error_options) unless filter.valid?
  end
end

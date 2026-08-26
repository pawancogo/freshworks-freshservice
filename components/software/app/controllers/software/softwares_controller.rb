# frozen_string_literal: true
class Software::SoftwaresController < Software::ApplicationController
  include Software::SoftwareSearch
  include Software::RequireFeatureChecksConcern

  ALLOWED_INDEX_FIELDS = %w(directory_ref_ids q qf)

  def index
    super
    render_view(Software::SoftwareBlueprint, @items, 200, {view: :public_index, root: :software})
  end

  private

  def feature_name
    [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
  end

  def scoper
    Directory::Software
  end

  def load_objects
    @items = params.key?(:directory_ref_ids) ? scoper.where(id: params[:directory_ref_ids]) : directory_es_search(params[:q])
  end

  # Validations
  def validate_filter_params
    params.permit(ALLOWED_INDEX_FIELDS, ApiConstants::DEFAULT_INDEX_FIELDS)
    @software_filter = Software::SoftwareFilterValidation.new(params)
    render_errors(@software_filter.errors, @software_filter.error_options) unless @software_filter.valid?
  end
end

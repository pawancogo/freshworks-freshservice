# frozen_string_literal: true
class Software::ApplicationSpendsController < Software::ApplicationController
  before_action :load_application
  before_action :load_object, only: [:update, :destroy, :show]
  before_action :permit_params, :validate_params, only: [:create, :update]
  before_action :build_object, only: [:create]

  def index
    super
    render_view(Software::ApplicationSpendBlueprint, @items, 200, {view: :public_api, root: :spends})
  end

  def create
    if @item.save
      render_view(Software::ApplicationSpendBlueprint, @item, 201, { view: :public_api, root: :spend })
    else
      render_custom_errors
    end
  end

  def update
    if @item.update(params[cname])
      render_view(Software::ApplicationSpendBlueprint, @item, 200, { view: :public_api, root: :spend })
    else
      render_custom_errors
    end
  end

  def show
    render_view(Software::ApplicationSpendBlueprint, @item, 200, {view: :public_api, root: :spend})
  end

  private

  def load_application
    @application = Cmdb::Application.find_by(id: params[:application_id])
    log_and_render_404(params[:application_id]) unless @application
  end

  def scoper
    @application.spends
  end

  def validate_filter_params
    params.permit(Software::ApplicationSpendConstants::PARENT_RESOURCE, ApiConstants::DEFAULT_INDEX_FIELDS)
    @filter = Software::ApplicationSpendFilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def paginate_items(items)
    super(items.order(order_clause))
  end

  def order_clause
    order_by = params[:order_by] || Software::ApplicationSpendConstants::DEFAULT_ORDER_BY
    order_by = Software::ApplicationSpendConstants::API_FIELD_MAPPING.invert[order_by.to_sym] || order_by
    order_type = params[:order_type] || Software::ApplicationSpendConstants::DEFAULT_ORDER_TYPE
    { order_by => order_type }
  end

  def permit_params
    ParamsHelper.assign_and_clean_params(Software::ApplicationSpendConstants::API_FIELD_MAPPING.invert, params[cname])
    super
  end

  def accessible_permit_keys
    Software::ApplicationSpendConstants::PARENT_RESOURCE + Software::ApplicationSpendConstants::DEFAULT_FIELDS
  end

  def validate_params
    asset_filter = Software::ApplicationSpendFilterValidation.new(params, @item)
    render_custom_errors(asset_filter, true) unless asset_filter.valid?
  end

  def feature_name
    [:cmdb, :finance]
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(Software::ApplicationSpendConstants::API_FIELD_MAPPING, item)
  end

  def error_options_mappings
    Software::ApplicationSpendConstants::API_FIELD_MAPPING
  end
end

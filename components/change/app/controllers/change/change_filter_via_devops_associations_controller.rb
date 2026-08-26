# frozen_string_literal: true

module Change
  class ChangeFilterViaDevopsAssociationsController < Change::ChangesController
    def index
      response_from_devops = DevopsPlatform::DevopsService.new(:search_business_entities, nil, params.merge(entity_type)).call rescue {}
      items = (response_from_devops.present? && response_from_devops['ids'].present?) ?
                paginate_items(item_filter.preload(default_includes).where(id: response_from_devops['ids'])) : []
      render_data_from_items(items)
    end

    private

    PERMITTED_PARAMS = ApiConstants::DEFAULT_SEARCH_FIELDS + ApiConstants::DEFAULT_INDEX_FIELDS + Itil::ChangeConstants::ALLOWED_DEVOPS_FILTERS + Itil::ApiItilConstants::WORKSPACE_FIELD + %w(type)

    def validate_filter_params(additional_fields = nil)
      params.permit(*PERMITTED_PARAMS, change: {})
      @validator = FilterViaDevopsAssociationValidation.new(params, nil, true)
      render_errors(@validator.errors, @validator.error_options) unless @validator.valid?
      init_filter
    end

    def init_filter
      @filter = ItilFilterValidation.new(params)
    end

    def entity_type
      { entity_type: :search_business_entities }
    end

    def render_data_from_items(items)
      render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, items, 200, render_index_view)
    end
  end
end

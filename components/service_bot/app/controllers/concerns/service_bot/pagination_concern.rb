# frozen_string_literal: true

module ServiceBot::PaginationConcern
  extend ActiveSupport::Concern
  def validate_filter_params(additional_fields = [])
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *additional_fields)
    @filter = ServiceBot::FilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end
end

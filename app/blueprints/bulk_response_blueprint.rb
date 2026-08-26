# frozen_string_literal: true
class BulkResponseBlueprint < ApplicationBlueprint
  view :error do
    field :status do |obj|
      ErrorHelper.find_http_error_code(ErrorHelper.format_error(obj.errors))
    end
    field :errors do |obj|
      ErrorHelper.build_error_response(ErrorHelper.format_error(obj.errors))
    end
    include_view :data
  end

  view :success do
    field :status do |_|
      HTTP::Status::OK
    end
    include_view :data
  end

  view :data do
    field :data do |obj, options|
      options.dig(:blueprint, :class).render_as_hash(obj, options[:blueprint][:options].dup) rescue {}
    end
  end
end

# frozen_string_literal: true

module ErrorConcern
  extend ActiveSupport::Concern

  def route_not_found
    path = request.env['PATH_INFO']
    Rails.logger.error("API 404 Error. Path: #{path} Params: #{params.inspect}")
    allows = ActionDispatch::Routing::HTTP_METHODS.select do |verb|
      begin
        match = Rails.application.routes.recognize_path(path, method: verb)
        match[:action] != 'route_not_found'
      rescue ActionController::RoutingError
        false
      end
    end.map(&:upcase)
    if allows.blank?
      Rails.application.config.custom_engines.each do |engine_name|
        allows = ActionDispatch::Routing::HTTP_METHODS.select do |verb|
          match = engine_name.routes.recognize_path(path, method: verb) rescue false
          match && match[:action] != 'route_not_found'
        end.map(&:upcase)
        break if allows.present?
      end
    end
    if allows.present? # route is present, but method is not allowed.
      render_405_error(allows)
    else # route not present.
      head 404
    end
  end

  private

  def render_base_error(code, status, params_hash = {})
    @error = BaseError.new(code, params_hash)
    log_error_response @error
    render '/base_error', status: status
  end

  def render_405_error(allowed_methods)
    methods = allowed_methods.join(', ')
    render_base_error(:method_not_allowed, 405, methods: methods, fired_method: request.method)
    response.headers['Allow'] = methods
  end

  def log_error_response(errors)
    # to get printed in the hash format, we have this manipulation.
    hash_format = errors.is_a?(Array) ? errors.map(&:instance_values) : errors.instance_values
    Rails.logger.error "API V2 Error Response : #{hash_format.inspect}"
  end
end
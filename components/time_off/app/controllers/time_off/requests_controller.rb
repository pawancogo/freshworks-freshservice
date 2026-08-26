# frozen_string_literal: true
module TimeOff
  class RequestsController < TimeOff::ApplicationController
    around_replica_for actions: %i[index show]
    before_action do |c|
      c.requires_temp_feature(:itsm_agent_availability)
    end

    def index
      super
      render_time_off_request(200, @items)
    rescue => error
      log_exception(error, 'INDEX')
    end

    def load_objects(items = scoper.order_by_start_date)
      super(items)
    rescue => error
      log_exception(error, 'LOAD_OBJECTS')
    end

    def create
      process_time_off_request(:create)
    rescue => error
      log_exception(error, 'CREATE')
    end

    def update
      process_time_off_request(:update)
    rescue => error
      log_exception(error, 'UPDATE')
    end

    def show
      render_time_off_request(200)
    rescue => error
      log_exception(error, 'SHOW')
    end

    private

    def request_time_off_service
      @_request_time_off_service ||= TimeOff::RequestsService.new(params[cname].to_h, User.current, @item)
    end

    def process_time_off_request(action)
      result = request_time_off_service.process_request(action)
      if result[:success]
        render_time_off_request(201, result[:item])
      else
        render_custom_errors(result[:item], true)
      end
    end

    def scoper
      TimeOff::Request.timeoff_requests_by_current_user
    end

    def accessible_permit_keys
      [:user_id, :start_date, :end_date]
    end

    def render_time_off_request(status = 201, item = @item, view = :private_api, meta_data = {})
      render_view(blueprint, item, status, { view: view, root: index? ? 'time_off_requests' : 'time_off_request' }.merge(meta_data))
    end

    alias :render_201_with_location :render_time_off_request

    def blueprint
      TimeOff::RequestBlueprint
    end

    def self.wrap_params
      [:request, exclude: [], format: [:json]]
    end

    def access_control_service
      @_access_control_service ||= TimeOff::AccessControlService.new(User.current, params)
    end

    def allowed_to_access?
      access_control_service.allowed_to_access?
    end

    def log_exception(error, action)
      AgentAvailability::Logger.error(
        tag: 'TIME-OFF-AVAILABILITY-UPDATE',
        message: "Error in #{action} action for user: #{User.current&.id}, account: #{Account.current&.id}",
        exception: error
      )
      render_request_error(:internal_error, 500)
    end

    wrap_parameters(*wrap_params)
  end
end

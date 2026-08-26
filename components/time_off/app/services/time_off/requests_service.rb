# frozen_string_literal: true
module TimeOff
  class RequestsService
    attr_reader :params, :current_user, :item
    def initialize(params, current_user, item = nil)
      @params = params
      @current_user = current_user
      @item = item || TimeOff::Request.new
    end

    def process_request(action)
      set_user_request_params
      result = validate_item(action)
      result[:success] ? save_item : result
    end

    private

    def set_user_request_params
      params[:requested_by_id] = current_user.id
      params[:user_id] ||= current_user.id
    end

    def validate_item(action)
      validation = TimeOff::RequestValidation.new(params)
      return failure(validation) if validation.invalid?
      item.assign_attributes(params)
      delegator = TimeOff::RequestDelegator.new(item)
      return failure(delegator) unless delegator.valid?(action)
      success
    end

    def failure(object)
      { success: false, item: object }
    end

    def success(object = nil)
      { success: true, item: object }
    end

    def save_item
      if item.save
        success(item)
      else
        failure(item)
      end
    end
  end
end

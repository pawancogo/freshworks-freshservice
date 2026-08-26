# frozen_string_literal: true
module TimeOff
  class AccessControlService
    attr_reader :current_user, :params

    def initialize(current_user, params)
      @current_user = current_user
      @params = params
    end

    def allowed_to_access?
      return true unless params[:user_id]
      request_for_someone_else_privilege
    end

    private

    def request_for_someone_else_privilege
      current_user.privilege?(:request_for_absence_for_someone_else)
    end
  end
end

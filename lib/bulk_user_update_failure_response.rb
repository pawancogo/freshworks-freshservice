# frozen_string_literal: true
module BulkUserUpdateFailureResponse
  extend self

  def get_failed_agents_hash(action, args = {})
    safe_send("#{action}_format", args)
  end

  def get_bulk_error_response(failed_ids)
    response = failed_ids.each_with_object([]) do |(error_code, value), result|
      next if value[:ids].empty?
      error_hash = {}
      error_hash[:ids] = value[:ids]
      error_hash[:code] = error_code
      error_hash[:message] = ErrorConstants::ERROR_MESSAGES[error_code] if ErrorConstants::ERROR_MESSAGES.key?(error_code)
      result.push(error_hash)
    end
    { errors: response }
  end

  private

  def bulk_update_format(args)
    {
      update_failed: {
        ids: []
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end
end

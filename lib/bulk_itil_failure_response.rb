# frozen_string_literal: true
module BulkItilFailureResponse
  extend self

  def get_failed_items_hash(action, args = {})
    return access_denied_format(args) unless respond_to?("#{action}_format", true)
    safe_send("#{action}_format", args)
  end

  def get_bulk_error_response(failed_items)
    response = failed_items.each_with_object([]) do |(error_code, value), result|
      next if value[:ids].empty?
      error_hash = {}
      error_hash[:ids] = value[:ids]
      error_hash[:code] = error_code
      error_hash[:message] = ErrorConstants::ERROR_MESSAGES[error_code]
      error_hash[:failed_count] = value[:ids].size
      result.push(error_hash)
    end
    { errors: response }
  end

  private

  def assign_multiple_format(args)
    {
      violated_business_rules: {
        ids: []
      },
      violated_agent_groups_items: {
        ids: []
      },
      workspace_configurations_violated: {
        ids: []
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end
  alias_method :pick_up_format, :assign_multiple_format

  def restore_multiple_format(args)
    {
      failed_items: {
        ids: args[:failed_ids]
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end

  def restore_multiple_format_move(args)
    key = if args[:entity_type] == 'itil_changes'
      :move_business_rules_violated
    elsif args[:entity_type] == 'problems'
      :move_business_rules_violated_problem
    else
      :failed_items
    end
    {
      key => {
        ids: args[:failed_ids]
      },
      move_access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end

  alias_method :delete_multiple_format, :restore_multiple_format
  alias_method :move_ws_format, :restore_multiple_format_move

  def access_denied_format(args)
    {
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end
end

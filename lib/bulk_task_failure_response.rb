# frozen_string_literal: true
module BulkTaskFailureResponse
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
      error_hash[:message] = ErrorConstants::ERROR_MESSAGES[error_code] if ErrorConstants::ERROR_MESSAGES.key?(error_code)
      result.push(error_hash)
    end
    { errors: response }
  end

  private

  def access_denied_format(args)
    {
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end

  def update_multiple_format(args)
    {
      violated_business_rules: {
        ids: []
      },
      mandatory_field_missing: {
        ids: []
      },
      violated_workspace_items: {
        ids: []
      },
      violated_agent_groups_items: {
        ids: []
      },
      violated_business_agent: {
        ids: []
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      },
      closed_ticket: {
          ids: []
      },
      closed_problem: {
        ids: []
      },
      closed_release: {
        ids: []
      },
      closed_change: {
        ids: []
      },
      deleted_parent: {
        ids: []
      },
      invalid_statuses: {
        ids: []
      },
      task_sequencing_status_failure: {
        ids: []
      },
      task_sequencing_blocked_status: {
        ids: []
      }
    }
  end

  [:restore, :delete].each do |action|
    define_method("#{action}_multiple_format") do |args|
      {
        violated_business_rules: {
          ids: []
        },
        access_denied: {
          ids: args[:unprivileged_ids]
        },
        closed_ticket: {
          ids: []
        },
        closed_problem: {
          ids: []
        },
        closed_release: {
          ids: []
        },
        closed_change: {
          ids: []
        },
        deleted_parent: {
          ids: []
        }
      }
    end
  end
end

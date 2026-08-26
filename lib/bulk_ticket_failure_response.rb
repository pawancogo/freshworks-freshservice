# frozen_string_literal: true
module BulkTicketFailureResponse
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
      error_hash[:description] = value[:description] unless value[:description].nil?
      result.push(error_hash)
    end
    { errors: response }
  end

  private

  def close_multiple_format(args)
    {
      mandatory_field_missing: {
        ids: []
      },
      violated_closure_rules: {
        ids: []
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      },
      violated_business_rules: {
        ids: []
      }
    }
  end

  def close_format(args)
    {
      mandatory_field_missing: {
        ids: []
      },
      violated_closure_rules: {
        ids: [],
        description: {}
      },
      violated_business_rules: {
        ids: [],
        description: []
      }
    }
  end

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
      },
      violated_business_agent_ws: {
        ids: []
      }
    }
  end
  alias_method :pick_up_format, :assign_multiple_format

  def update_multiple_format(args)
    {
      mandatory_field_missing: {
        ids: []
      },
      violated_closure_rules: {
        ids: []
      },
      workspace_configurations_violated: {
        ids: []
      },
      violated_business_rules: {
        ids: []
      },
      violated_agent_groups_items: {
        ids: []
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      },
      violated_business_agent_ws: {
        ids: []
      },
      violated_department_client: {
        ids: Set.new
      },
      violated_custom_field_client: {
        ids: Set.new,
        description: {}
      }
    }
  end

  def restore_multiple_format(args)
    {
      failed_items: {
        ids: args[:failed_ids].nil? ? [] : args[:failed_ids]
      },
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end

  alias_method :delete_multiple_format, :restore_multiple_format

  def associate_child_tickets_format(args)
    {
      related_ticket_association_exists: {
        ids: args[:failed_ids].nil? ? [] : args[:failed_ids]
      },
      access_denied: {
        ids: args[:unprivileged_ids].nil? ? [] : args[:unprivileged_ids]
      }
    }
  end

  def associate_problem_incidents_format(args)
    {
      incident_association_exists: {
        ids: args[:associated_ids] || []
      },
      access_denied: {
        ids: args[:inaccessible_ids] || []
      }
    }
  end

  def access_denied_format(args)
    {
      access_denied: {
        ids: args[:unprivileged_ids]
      }
    }
  end
end

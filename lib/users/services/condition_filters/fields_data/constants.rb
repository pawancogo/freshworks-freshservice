# frozen_string_literal: true
module Users
  module Services
    module ConditionFilters
      module FieldsData
        module Constants
          USER_WHITELISTED_FIELDS = %w[description address department reporting_manager]
          USER_ASSOCIATION_FIELDS = %i[role_ids group_ids requester_group_ids department_ids reporting_manager_id]
          MSP_SUPPORTED_USER_ASSOCIATION_FIELDS = %i[requester_group_ids department_ids]
        end
      end
    end
  end
end

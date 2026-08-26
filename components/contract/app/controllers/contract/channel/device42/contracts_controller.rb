# frozen_string_literal: true
module Contract
  module Channel
    module Device42
      class ContractsController < Contract::ContractsController
        include CommonConcern
        skip_before_action :check_workspace_privilege
      end
    end
  end
end

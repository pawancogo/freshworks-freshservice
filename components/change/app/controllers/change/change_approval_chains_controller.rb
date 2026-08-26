# frozen_string_literal: true

module Change
  class ChangeApprovalChainsController < ::Itil::ApiApprovalChainsController
    include Change::ChangeApprovalControllerConcern

    private

    def validate_filter_params
      super(%w(change_id))
    end
  end
end

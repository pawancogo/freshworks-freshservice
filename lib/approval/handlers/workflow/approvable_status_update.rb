# frozen_string_literal: true

module Approval
  module Handlers
    module Workflow
      class ApprovableStatusUpdate < ApplicationService
        attr_accessor :params, :parent_obj, :options, :client
        def initialize(params:, parent_obj:, options: {}, client:)
          @params = params
          @parent_obj = parent_obj
          @options = options
          @client = client
        end

        def call
          client.workflow_approvable_status_update(request_params)
        end

        private

        def request_params
          {
            approval_status: params[:approval_status],
            approvable_info: {
              id: parent_obj.id,
              type: parent_obj.class.to_s,
              responder_id: parent_obj.try(:responder_id),
              display_id: parent_obj.try(:display_id),
              workspace_id: parent_obj.try(:workspace_id),
              group_id: parent_obj.try(:group_id),
              onboarding: parent_obj.try(:onboarding?)
            }
          }
        end
      end
    end
  end
end

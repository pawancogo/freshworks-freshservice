# frozen_string_literal: true
module Support
  module V2
    class ApprovalDelegationController < BaseController
      before_action { check_feature :delegate_approvals }
      before_action :validate_params, only: [:create, :update]
      before_action :set_delegation, only: [:show, :create, :update, :destroy]

      # GET /support/v2/profile/approval_delegation
      # Fetches the current user's approval delegation details.
      def show
        render_response(payload: DelegateApprovalBlueprint.render_as_hash(@delegation, { root: :delegation }))
      end

      # POST /support/v2/profile/approval_delegation
      # Creates a new approval delegation for the current user.
      def create
        # Error for duplicate handled in set_delegation
        delegation_obj = current_user.create_delegation(delegator.as_hash)
        render_response(
          payload: DelegateApprovalBlueprint.render_as_hash(delegation_obj, { root: :delegation }),
          status: :created
        )
      end

      # PUT /support/v2/profile/approval_delegation
      # Updates the existing approval delegation for the current user.
      def update
        # Error for not found handled in set_delegation
        if @delegation.update(delegator.as_hash)
          render_response(payload: DelegateApprovalBlueprint.render_as_hash(@delegation, { root: :delegation }))
        else
          errors = format_validation_errors(@delegation.errors)
          render_response(payload: errors, status: :unprocessable_entity)
        end
      end

      # DELETE /support/v2/profile/approval_delegation
      # Deletes the current user's approval delegation.
      def destroy
        # Error for not found handled in set_delegation
        if @delegation.destroy
          render_response(payload: {}, status: :no_content)
        else
          errors = format_validation_errors(@delegation.errors)
          render_response(payload: errors, status: :unprocessable_entity)
        end
      end

      private

      def set_delegation
        @delegation = current_user.delegation
        case action_name
        when 'create'
          if @delegation.present?
            errors = { code: :duplicate_value, message: I18n.t('errors.messages.duplicate_value') }
            render_response(payload: errors, status: :conflict) and return
          end
        when 'update', 'destroy'
          if @delegation.nil?
            errors = { code: :item_not_found, message: I18n.t('errors.messages.item_not_found') }
            render_response(payload: errors, status: :not_found) and return
          end
        when 'show'
          render_response(payload: { delegation: nil }) and return if @delegation.nil?
        end
      end

      def validate_params
        return if delegator.valid?
        errors = format_validation_errors(delegator.errors)
        render_response(payload: errors, status: :unprocessable_entity)

      end

      def format_validation_errors(errors)
        formatted_errors = []

        errors.each do |error|
          field = error.attribute
          message = error.message
          code = 'invalid_value' # Default code

          # Add the error to the formatted array
          formatted_errors << {
            field: field.to_s,
            message: message,
            code: code
          }
        end

        {
          description: 'Validation failed',
          errors: formatted_errors
        }
      end

      def delegator
        @delegator ||= begin
          permitted_params = params.require(:approval_delegation).permit(:delegatee_id, :start_date, :end_date, :notes)
          ApprovalDelegateDelegator.new(permitted_params.merge(user_id: current_user.id))
        end
      end
    end
  end
end

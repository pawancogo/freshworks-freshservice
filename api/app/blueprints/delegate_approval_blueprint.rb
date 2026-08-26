# frozen_string_literal: true

class DelegateApprovalBlueprint < ApplicationBlueprint
  identifier :id

  # Basic fields
  fields :id , :user_id, :delegatee_id, :notes, :account_id, :start_date, :end_date

  # Define delegatee as a field with conditional logic
  field :delegatee do |delegate|
    {
      id: delegate.delegatee.id,
      name: delegate.delegatee.name,
      email: delegate.delegatee.email
    }
  end
end

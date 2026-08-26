# frozen_string_literal: true
class DeleteDelegateeAssociations < BaseWorker
  sidekiq_options queue: :delegate

  def perform(args)
    @delegation_params = args
    delete_onboarding_delegatees
    delete_offboarding_delegatees
  end

  private

  def delete_onboarding_delegatees
    onboarding_requests.find_each { |request| delete_delegate_id(request) }
  end

  def delete_offboarding_delegatees
    offboarding_requests.find_each { |request| delete_delegate_id(request) }
  end

  def delete_delegate_id(request)
    request.request_data[:actors].each do |_actor_id, actor_data|
      actor_data_value = actor_data['value'].is_a?(Integer) ? actor_data['value'] : scoper.find_by(email: actor_data['value'])&.id
      next unless actor_data.key?('delegatee_id') && actor_data['delegatee_id'].present? && actor_data_value == @delegation_params[:user_id]
      actor_data['delegatee_id'] = nil
      request.save
    end
  end

  def onboarding_requests
    Account.current.employee_onboardings
  end

  def offboarding_requests
    Account.current.offboarding_requests
  end

  def scoper
    Account.current.users
  end
end

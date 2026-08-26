# frozen_string_literal: true
# rubocop:disable Metrics/ClassLength
class Contract::ContractService
  include Contract::ContractServiceHelper

  def self.submit_for_approval(contract, payload)
    service = Contract::ContractService.new
    service.submit_contract_for_approval(contract)
  end

  def self.approve(contract, payload)
    service = Contract::ContractService.new
    service.approver_action(contract, :approve, payload)
  end

  def self.reject(contract, payload)
    # payload is the request parameter
    service = Contract::ContractService.new
    service.approver_action(contract, :reject, payload)
  end

  def submit_contract_for_approval(contract)
    if !contract.current_data.approver_id?
      contract.errors.add(:base, 'Contracts without approver cannot be submitted for approval.')
      build_response(false, contract, true)
    elsif contract.current_data.draft?
      contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
      if contract.save
        response_payload = {}
        build_response(true, response_payload, false)
      else
        contract.errors.add(:base, "Unable to submit for approval #{contract.errors}")
        build_response(false, contract, false)
      end
    else
      contract.errors.add(:base, "#{contract.name.camelize}'s current status modified. Contracts in draft status alone can be submitted for approval.")
      build_response(false, contract, true)
    end
  end

  def approver_action(contract, action, payload)
    if contract.current_data.pending?
      if action == :approve
        action_status = contract.approve
      elsif action == :reject
        response = Contract::ContractValidation::Reject.new(payload)
        return build_response(false, response, true) unless response.valid?
        action_status = contract.reject(payload[:reason_to_reject])
      end

      errors = contract.current_data
      response_payload = action_status ? {} : errors
      build_response(action_status, response_payload, false)
    else
      contract.errors.add(:base, 'Contracts can be approved or rejected only if they are in Pending status.')
      build_response(false, contract, false)
    end
  end
end

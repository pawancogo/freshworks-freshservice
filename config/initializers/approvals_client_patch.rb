# frozen_string_literal: true

module ApprovalsClientPatch
  def invoke_request
    circuit.run do
      super
    end
  end

  private

  def circuit
    Circuitbox.circuit(:approvals_service, CircuitConstants.get_config[:approvals_service])
  end
end

Approvals::RequestHandler.prepend(ApprovalsClientPatch)

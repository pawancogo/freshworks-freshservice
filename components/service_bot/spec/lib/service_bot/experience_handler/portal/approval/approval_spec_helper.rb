# frozen_string_literal: true

module ApprovalSpecHelper
  def approval_params
    {
      action_id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
      data: {
        approvals: {
          id: 123,
          remark: 'Test remark'
        }
      },
      metadata: {
        conversation_id: 'conv-123',
        trace_id: 'trace-456'
      }
    }
  end

  def reject_approval_params
    {
      action_id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT',
      data: {
        approvals: {
          id: 123,
          remark: 'Test reject remark'
        }
      },
      metadata: {
        conversation_id: 'conv-123',
        trace_id: 'trace-456'
      }
    }
  end

  def mock_approval_service_success
    instance_double('ApprovalServiceResponse', success?: true)
  end

  def mock_approval_service_failure
    instance_double('ApprovalServiceResponse', success?: false)
  end

  def mock_approval_response(error_message = 'test error')
    instance_double('ApprovalResponse', response: { errors: [{ message: error_message }] })
  end

  def mock_approval_already_completed_response
    instance_double('ApprovalResponse', response: { errors: [{ message: 'approval_already_completed' }] })
  end

  def mock_success_response
    instance_double('Response', call: { success: true })
  end

  def mock_failure_response
    instance_double('Response', call: { success: false })
  end

  def stub_approval_dependencies
    allow(::Approval::ApprovalActionService).to receive(:call)
    allow(ServiceBot::Approval::ServiceHandler).to receive(:new)
      .and_return(instance_double('ServiceHandler', approval: instance_double('Approval')))
  end

  def stub_response_classes
    allow(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new)
  end
end

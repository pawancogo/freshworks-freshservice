# frozen_string_literal: true

module Workflow
  # The ModuleFactory class is responsible for providing the appropriate
  # transformer/handler class based on the specified module type.
  class ModuleFactory
    # Returns the appropriate email transformer class for the given module type.
    #
    # @param module_type [Symbol] the type of the module for which an email transformer is needed.
    # @return [Class] the corresponding email transformer class.
    #
    # @example
    #   transformer_class = Workflow::ModuleFactory.get_email_transformer(:ticket)
    #
    # @note
    #   The method returns a specific transformer class based on the module type:
    #   - :ticket returns Workflow::TicketSendEmailTransformer.
    #   - :change returns Workflow::ChangeSendEmailTransformer.
    #   - Any other value returns Workflow::BaseSendEmailTransformer.
    def self.get_email_transformer(module_type)
      case module_type
      when :ticket
        module_class = Workflow::TicketSendEmailTransformer
      when :change
        module_class = Workflow::ChangeSendEmailTransformer
      else
        module_class = Workflow::BaseSendEmailTransformer
      end
      return module_class
    end

    def self.get_approval_class(act_on)
      act_on.class.eql?(Helpdesk::Ticket) ? WorkflowNodes::Action::SendApprovalMail::TicketSendApproval : WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval
    end

    def self.get_composite_workflow(workflow)
      case workflow.workflow_type
      when Workflow::TYPES[:subflow]
        Workflow::Subflow.new(workflow)
      when  Workflow::TYPES[:loop_block]
        Workflow::Loop.new(workflow)
      else
        Workflow::EventWorkflow.new(workflow)
      end
    end
  end
end

# frozen_string_literal: true

module Va
  module Evaluators
    class ObjectTypeRegistry
      EVALUATOR_MAP = {
        requesters: RequesterEvaluator,
        agents: AgentEvaluator,
        groups: GroupEvaluator,
        departments: DepartmentEvaluator,
        service_items: ServiceItemEvaluator,
        locations: LocationEvaluator,
        cabs: CabEvaluator,
        ticket_fields: TicketFieldEvaluator,
        problem_fields: ProblemFieldEvaluator,
        change_fields: ChangeFieldEvaluator,
        release_fields: ReleaseFieldEvaluator,
        task_fields: TaskFieldEvaluator,
        service_request_fields: ServiceRequestFieldEvaluator,
        custom_objects: CustomObjectEvaluator,
        assets: AssetEvaluator,
        parser: ::Workflow::Evaluators::ParserEvaluator,
        reader: ::Workflow::Evaluators::ReaderEvaluator,
        tickets: TicketEvaluator,
        problems: ProblemEvaluator,
        changes: ChangeEvaluator,
        releases: ReleaseEvaluator,
        tasks: TaskEvaluator,
        all_users: AllUsersEvaluator,
        sr_lookup_fields: ServiceRequestFieldEvaluator
      }.freeze

      def self.evaluator_for(object_type, flow_root = nil, workflow = nil, evaluate_on = nil, doer = nil, execution_job_id = nil, original_evaluate_on = nil)
        Rails.logger.info "[OBJECT_TYPE_REGISTRY] evaluating for object_type: #{object_type}"
        raise NoMethodError, "undefined method 'to_sym' for nil" if object_type.nil?
        raise RuntimeError, "No evaluator found for object type: #{object_type}" if object_type.blank?
        klass = EVALUATOR_MAP[sym_type(object_type)]
        raise RuntimeError, "No evaluator found for object type: #{object_type}" if klass.nil?
        klass.new(flow_root, workflow, evaluate_on, doer, execution_job_id, original_evaluate_on)
      end

      def self.sym_type(object_type)
        if object_type.is_a?(Symbol)
          object_type
        elsif object_type.respond_to?(:to_sym)
          object_type.to_sym
        else
          raise NoMethodError, "undefined method 'to_sym' for an instance of #{object_type.class}"
        end
      end
    end
  end
end

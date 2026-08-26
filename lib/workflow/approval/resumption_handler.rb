# frozen_string_literal: true

module Workflow
  module Approval
    class ResumptionHandler
      include Workflow::ApprovalSetsHelper

      attr_accessor :approval_chain, :wf_jid_approval_sets_mapping, :act_on, :resumption_status, :current_approval_user, :sf_jid_approval_sets_mapping, :iteration_jid_approval_sets_mapping, :itr_approval_sets_ids

      def initialize(act_on, approval_chain, current_approval_user)
        @approval_chain = approval_chain.deep_symbolize_keys
        @act_on = act_on
        # the following hash holds the approval_set objects that were created during a specific workflow execution
        @wf_jid_approval_sets_mapping = map_wf_jid_to_approval_sets
        @sf_jid_approval_sets_mapping = map_sf_jid_to_approval_sets if Account.current.er_subflows?
        @iteration_jid_approval_sets_mapping = map_iteration_jid_to_approval_sets if Account.current.er_wf_loop_node?
        @resumption_status = ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:requested]
        @current_approval_user = current_approval_user
      end

      def process_resumption_event
        begin
          Rails.logger.info("[WORKFLOW_RESUMPTION] Processing Workflow Resumption for acc: #{Account.current.id}, entity_id: #{act_on.id}, approval_chain: #{approval_chain.inspect}")
          validate_and_trigger_resumption
          validate_and_trigger_subflow_resumption if sf_jid_approval_sets_mapping.present?
          validate_and_trigger_loop_resumption if iteration_jid_approval_sets_mapping.present?
        rescue => e
          NewRelic::Agent.notice_error(e)
          Rails.logger.error("[WORKFLOW_RESUMPTION] Error while processing workflow resumption. acc: #{Account.current.id}, act_on: #{act_on.id} exception: #{e.message} backtrace: #{e.backtrace}")
        end
      end

      private

      ##### ****** ResumptionHandler Utils starts here ******* #####

      def map_wf_jid_to_approval_sets
        wf_jid_approval_sets_mapping = approval_chain[:approval_sets].each_with_object({}) do |set, mapping|
          next if Account.current.er_subflows? && set.dig(:additional_data, :workflow, :subflow_node_id).present?

          next if set[:wf_event_id].nil? || set[:wf_jid].nil?
          mapping[set[:wf_jid]] ||= {}
          mapping[set[:wf_jid]][set[:wf_event_id]] ||= []
          mapping[set[:wf_jid]][set[:wf_event_id]] << set
        end
        Rails.logger.info("[WORKFLOW_RESUMPTION] wf_jid_approval_sets_mapping: #{wf_jid_approval_sets_mapping.inspect}")
        wf_jid_approval_sets_mapping
      end

      def validate_and_trigger_resumption
        wf_jid_approval_sets_mapping.each do |wf_jid, hidden_event_approval_sets|
          hidden_event_approval_sets.each do |hidden_event_id, approval_sets|
            hidden_event = fetch_hidden_event(hidden_event_id)
            next if hidden_event_deleted?(hidden_event, hidden_event_id, approval_sets, wf_jid)
            next if valid_idempotent_request(wf_jid, hidden_event_id).nil?
            transform_approval_sets_status(approval_sets)
            next unless can_resume_workflow?(wf_jid, hidden_event, approval_sets)
            next unless delete_gating_key(wf_jid, hidden_event_id)
            enqueue_approval_workflow(wf_jid, hidden_event_id, approval_set_ids_from_payload(approval_sets))
          end
        end
      end

=begin
  wf_jid: {
    subflow_node_id_1: {
      wf_event_id_1: [ obj1, obj2 ]
    },
    subflow_node_id_2: {
      wf_event_id_1: [ obj1, obj2 ]
    }
  }
  wf_jid_2: {
    subflow_node_id_1: {
      wf_event_id_1: [ obj1, obj2 ]
    },
    subflow_node_id_2: {
      wf_event_id_1: [ obj1, obj2 ]
    }
  }
=end
      def map_sf_jid_to_approval_sets
        sf_jid_approval_sets_mapping = approval_chain[:approval_sets].each_with_object({}) do |set, mapping|
          # Skip unless ALL THREE values are present
          next unless set[:wf_event_id].present? && set[:wf_jid].present? && set.dig(:additional_data, :workflow, :subflow_node_id).present? && set.dig(:additional_data, :workflow, :current_iteration).blank?

          subflow_node_id = set.dig(:additional_data, :workflow, :subflow_node_id)
          mapping[set[:wf_jid]] ||= {}
          mapping[set[:wf_jid]][subflow_node_id] ||= {}
          mapping[set[:wf_jid]][subflow_node_id][set[:wf_event_id]] ||= []
          mapping[set[:wf_jid]][subflow_node_id][set[:wf_event_id]] << set
        end
        Rails.logger.info("[WORKFLOW_RESUMPTION] sf_jid_approval_sets_mapping: #{sf_jid_approval_sets_mapping.inspect}")
        sf_jid_approval_sets_mapping
      end

      # Builds a mapping of approval sets by wf_jid, loop_node_id, current_iteration, and optionally subflow_node_id.
      #
      # If subflow_node_id is present in the workflow hash, the mapping will be:
      #   mapping[wf_jid][loop_node_id][current_iteration][subflow_node_id][wf_event_id] << set
      # Otherwise:
      #   mapping[wf_jid][loop_node_id][current_iteration][wf_event_id] << set
      #
      # @return [Hash] Nested mapping of approval sets for iteration-based workflows
      def map_iteration_jid_to_approval_sets
        @itr_approval_sets_ids ||= {}

        valid_sets = approval_chain[:approval_sets].select do |set|
          set[:wf_event_id].present? &&
          set[:wf_jid].present? &&
          set.dig(:additional_data, :workflow, :loop_node_id).present? &&
          set.dig(:additional_data, :workflow, :current_iteration).present?
        end

        sorted_sets = valid_sets.sort_by do |set|
          set.dig(:additional_data, :workflow, :current_iteration).to_i
        end

        iteration_jid_approval_sets_mapping = sorted_sets.each_with_object({}) do |set, mapping|
          loop_node_id = set.dig(:additional_data, :workflow, :loop_node_id)
          current_iteration = set.dig(:additional_data, :workflow, :current_iteration)
          subflow_node_id = set.dig(:additional_data, :workflow, :subflow_node_id)

          mapping[set[:wf_jid]] ||= {}
          mapping[set[:wf_jid]][loop_node_id] ||= {}
          mapping[set[:wf_jid]][loop_node_id][current_iteration] ||= {}

          if subflow_node_id.present? && subflow_node_id != 0
            mapping[set[:wf_jid]][loop_node_id][current_iteration][subflow_node_id] ||= {}
            mapping[set[:wf_jid]][loop_node_id][current_iteration][subflow_node_id][set[:wf_event_id]] ||= []
            mapping[set[:wf_jid]][loop_node_id][current_iteration][subflow_node_id][set[:wf_event_id]] << set
          else
            mapping[set[:wf_jid]][loop_node_id][current_iteration][set[:wf_event_id]] ||= []
            mapping[set[:wf_jid]][loop_node_id][current_iteration][set[:wf_event_id]] << set
          end
          @itr_approval_sets_ids[set[:wf_event_id]] ||= []
          @itr_approval_sets_ids[set[:wf_event_id]] << set[:id]
        end
        Rails.logger.info("[WORKFLOW_RESUMPTION] itr_jid_approval_sets_mapping: #{iteration_jid_approval_sets_mapping.inspect}, itr_approval_sets_ids:: #{itr_approval_sets_ids.inspect}")
        iteration_jid_approval_sets_mapping
      end

      def validate_and_trigger_subflow_resumption
        Rails.logger.info "[WORKFLOW_RESUMPTION] validate_and_trigger_subflow_resumption"

        sf_jid_approval_sets_mapping.each do |wf_jid, subflow_node_id_approval_sets_mapping|
          subflow_node_id_approval_sets_mapping.each do |subflow_node_id, hidden_event_approval_sets|
            hidden_event_approval_sets.each do |hidden_event_id, approval_sets|
              hidden_event = fetch_hidden_event(hidden_event_id)
              next if hidden_event_deleted?(hidden_event, hidden_event_id, approval_sets, wf_jid, subflow_node_id: subflow_node_id)

              next if valid_sf_idempotent_request(wf_jid, hidden_event_id, subflow_node_id).nil?
              transform_approval_sets_status(approval_sets)
              next unless can_resume_workflow?(wf_jid, hidden_event, approval_sets, subflow_node_id: subflow_node_id)
              next unless delete_gating_key(wf_jid, hidden_event_id, subflow_node_id: subflow_node_id)
              enqueue_approval_workflow(wf_jid, hidden_event_id, approval_set_ids_from_payload(approval_sets), subflow_node_id: subflow_node_id)
            end
          end
        end
      end

=begin
  wf_jid: {
    subflow_node_id_1: {
      iteration_value: {
        wf_event_id_1: [ obj1, obj2 ]
      }
    },
    subflow_node_id_2: {
      iteration_value: {
        wf_event_id_1: [ obj1, obj2 ]
      }
    }
  }
  wf_jid_2: {
    subflow_node_id_1: {
      iteration_value: {
        wf_event_id_1: [ obj1, obj2 ]
      }
    },
    subflow_node_id_2: {
      iteration_value: {
        wf_event_id_1: [ obj1, obj2 ]
      }
    }
  }
=end
      # Triggers loop resumption for approval sets, handling both cases:
      # - With subflow_node_id: mapping[wf_jid][loop_node_id][current_iteration][subflow_node_id][wf_event_id] => [sets]
      # - Without subflow_node_id: mapping[wf_jid][loop_node_id][current_iteration][wf_event_id] => [sets]
      #
      # Iterates through the mapping and enqueues approval workflows as appropriate.
      def validate_and_trigger_loop_resumption
        Rails.logger.info "[WORKFLOW_RESUMPTION] validate_and_trigger_loop_resumption"

        iteration_jid_approval_sets_mapping.each do |wf_jid, loop_block_mapping|
          loop_block_mapping.each do |loop_node_id, iteration_mapping|
            iteration_mapping.each do |current_iteration, hidden_event_approval_sets|
              # If subflow_node_id is present, hidden_event_approval_sets is a Hash of subflow_node_id => { event_id => sets }
              if hidden_event_approval_sets.values.first.is_a?(Hash)
                hidden_event_approval_sets.each do |subflow_node_id, event_approval_sets|
                  event_approval_sets.each do |hidden_event_id, approval_sets|
                    hidden_event = fetch_hidden_event(hidden_event_id)
                    next if hidden_event_deleted?(hidden_event, hidden_event_id, approval_sets, wf_jid, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration)

                    next if valid_loop_idempotent_request(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration).nil?
                    transform_approval_sets_status(approval_sets)
                    next unless can_resume_workflow?(wf_jid, hidden_event, approval_sets, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration)
                    next unless delete_gating_key(wf_jid, hidden_event_id, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration)
                    enqueue_approval_workflow(wf_jid, hidden_event_id, approval_set_ids_from_payload(approval_sets), subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration, total_iteration: total_iteration_from_payload(current_iteration, subflow_node_id, loop_node_id), next_iteration: next_iteration_from_payload(current_iteration, subflow_node_id, loop_node_id, hidden_event_id, approval_sets))
                  end
                end
              else
                # No subflow_node_id, process as before
                hidden_event_approval_sets.each do |hidden_event_id, approval_sets|
                  hidden_event = fetch_hidden_event(hidden_event_id)
                  next if hidden_event_deleted?(hidden_event, hidden_event_id, approval_sets, wf_jid, loop_node_id: loop_node_id, current_iteration: current_iteration)

                  next if valid_loop_idempotent_request(wf_jid, hidden_event_id, nil, loop_node_id, current_iteration).nil?
                  transform_approval_sets_status(approval_sets)
                  next unless can_resume_workflow?(wf_jid, hidden_event, approval_sets, loop_node_id: loop_node_id, current_iteration: current_iteration)
                  next unless delete_gating_key(wf_jid, hidden_event_id, loop_node_id: loop_node_id, current_iteration: current_iteration)
                  enqueue_approval_workflow(wf_jid, hidden_event_id, approval_set_ids_from_payload(approval_sets), loop_node_id: loop_node_id, current_iteration: current_iteration, total_iteration: total_iteration_from_payload(current_iteration, nil, loop_node_id), next_iteration: next_iteration_from_payload(current_iteration, nil, loop_node_id, hidden_event_id, approval_sets))
                end
              end
            end
          end
        end
      end

      def fetch_hidden_event(hidden_event_id)
        hidden_event = Workflow::WorkflowEvent.find_by(id: hidden_event_id, account_id: Account.current.id)
        Rails.logger.error("[WORKFLOW_RESUMPTION] Hidden event with id: #{hidden_event_id} not present") if hidden_event.nil?
        hidden_event
      end

      def delete_gating_key(wf_jid, hidden_event_id, subflow_node_id: nil, loop_node_id: nil, current_iteration: nil)
        if Account.current.er_subflows? && subflow_node_id.present? && subflow_node_id != 0 && current_iteration.blank?
          val = delete_sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        elsif Account.current.er_wf_loop_node? && loop_node_id.present? && current_iteration.present?
          val = delete_loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        else
          val = delete_idempotency_key(wf_jid, hidden_event_id)
        end
        return true if val == 1
        Rails.logger.info("[WORKFLOW_RESUMPTION] Workflow not resuming. for account_id: #{Account.current.id}, entity_id: #{act_on.id} msg: WF_EXECUTION_LOCK key already deleted")
        false
      end

      def transform_approval_sets_status(approval_sets)
        approval_sets.each do |approval_set|
          if approval_set[:status] == ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:peer_responded]
            approval_set[:transformed_approval_status] = approval_chain[:status]
          else
            approval_set[:transformed_approval_status] = approval_set[:status]
          end
        end
      end

      def can_resume_workflow?(wf_jid, hidden_event, approval_sets, subflow_node_id: nil, loop_node_id: nil, current_iteration: nil)
        can_resume = false
        proceed_when = hidden_event.data[:proceed_when] || Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone]
        approval_sets_workflow_resumption_status = workflow_approval_sets_status(@approval_chain[:status], proceed_when, approval_sets)
        if approval_sets_workflow_resumption_status.in?(Itil::Approval::APPROVED_OR_REJECTED)
          can_resume = true
          @resumption_status = approval_sets_workflow_resumption_status
        elsif approval_sets_workflow_resumption_status == ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:cancelled]
          Rails.logger.info("[WORKFLOW_RESUMPTION] Workflow not resuming for account_id: #{Account.current.id} entity_id: #{act_on.id} workflow_id: #{hidden_event.workflow_id} event_id: #{hidden_event.id} msg: Approval sets are in cancelled state")
          delete_hidden_event_reference(hidden_event.id, approval_sets, wf_jid, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration)
        else
          Rails.logger.info("[WORKFLOW_RESUMPTION] Workflow not resuming for account_id: #{Account.current.id} entity_id: #{act_on.id} workflow_id: #{hidden_event.workflow_id} event_id: #{hidden_event.id} msg: workflows approval sets overall status in requested state")
        end
        can_resume
      end

      def current_user_id
        return User.current.id if User.current.present?
        # when Workflow::Callback::Processor::Approval is enqueued, the used_id should not be a System user. It should always be an agent/requester. Adding OR operator for precaution
        @current_approval_user || Account.current.system_user_from_cache&.id
      end

      def approval_set_ids_from_payload(approval_sets_in_payload)
        approval_sets_in_payload.map { |approval_set| approval_set[:id] }
      end

      def next_iteration_from_payload(current_iteration, subflow_node_id, loop_node_id, hidden_event_id, approval_sets)
        return false if approval_chain[:approval_sets].blank?
        # Find all sets with the same loop_node_id and subflow_node_id
        relevant_sets = approval_chain[:approval_sets].select do |set|
          set.dig(:additional_data, :workflow, :loop_node_id).to_i == loop_node_id.to_i
        end

        approval_set_ids = approval_sets.map { |approval_set| approval_set[:id] }

        Rails.logger.info("itr_approval_sets_ids:: #{itr_approval_sets_ids.inspect}, approval_set_ids:: #{approval_set_ids.inspect}")

        pending_approval_sets = itr_approval_sets_ids[hidden_event_id] - approval_set_ids

        @itr_approval_sets_ids[hidden_event_id] = pending_approval_sets

        Rails.logger.info("after removing processed value itr_approval_sets_ids:: #{itr_approval_sets_ids.inspect}, approval_set_ids:: #{approval_set_ids.inspect}")

        # Return false only if all relevant statuses are 1 or 5, else true
        return false if relevant_sets.all? { |set| Itil::Approval::APPROVED_OR_REJECTED_OR_PEER_RESPONDED.include?(set[:status].to_i) } && itr_approval_sets_ids.dig(hidden_event_id).blank?
        true
      end

      def total_iteration_from_payload(current_iteration, subflow_node_id, loop_node_id)
        return 0 if approval_chain[:approval_sets].blank?
        set = approval_chain[:approval_sets].find do |s|
          s.dig(:additional_data, :workflow, :loop_node_id).to_i == loop_node_id.to_i &&
            s.dig(:additional_data, :workflow, :subflow_node_id).to_i == subflow_node_id.to_i &&
            s.dig(:additional_data, :workflow, :current_iteration).to_i == current_iteration.to_i
        end
        set ? set.dig(:additional_data, :workflow, :total_iteration).to_i : 0
      end

      def hidden_event_deleted?(hidden_event, hidden_event_id, approval_sets, wf_jid, subflow_node_id: nil, loop_node_id: nil, current_iteration: nil)
        hidden_event_deleted = hidden_event.nil? ? true : hidden_event.deleted
        return false unless hidden_event_deleted
        delete_hidden_event_reference(hidden_event_id, approval_sets, wf_jid, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration)
        true
      end

      def delete_hidden_event_reference(hidden_event_id, approval_sets, wf_jid, subflow_node_id: nil, loop_node_id: nil, current_iteration: nil)
        if Account.current.er_subflows? && subflow_node_id.present? && subflow_node_id != 0 && current_iteration.blank?
          delete_sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        elsif Account.current.er_wf_loop_node? && subflow_node_id.present? && subflow_node_id != 0 && current_iteration.present?
          delete_loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        else
          delete_idempotency_key(wf_jid, hidden_event_id)
        end
        params = { filter_attributes: { id: approval_set_ids_from_payload(approval_sets) }, values_to_update: { wf_event_id: nil, wf_jid: nil, additional_data: nil } }
        clear_wf_event_from_approval_sets(params)
      end
      ##### ****** ResumptionHandler Utils ends here ******* #####

      ##### ****** Approval Event Resumption Job starts here ******* #####

      def enqueue_approval_workflow(wf_jid, wf_event_id, approval_sets_ids_from_payload, subflow_node_id: nil, loop_node_id: nil, current_iteration: nil, next_iteration: nil, total_iteration: nil)
        params = approval_execution_job_params(wf_event_id, wf_jid, approval_sets_ids_from_payload, subflow_node_id: subflow_node_id, loop_node_id: loop_node_id, current_iteration: current_iteration, next_iteration: next_iteration, total_iteration: total_iteration)
        jid = LoadBalancedSidekiqWorker.enqueue(Workflow::Callback::Processor::Approval, params)
        Rails.logger.info("[WORKFLOW_RESUMPTION] Enqueued approval job: #{jid}")
      end

      def approval_execution_job_params(wf_event_id, wf_jid, approval_sets_ids_in_redis, subflow_node_id: nil,  loop_node_id: nil, current_iteration: nil, next_iteration: nil, total_iteration: nil)
        {
          acts_as_tenant: true,
          user_id: current_user_id,
          account_id: Account.current.id,
          mod_type: approval_chain[:approvable_type],
          entity_id: approval_chain[:approvable_id],
          wf_event_id: wf_event_id,
          wf_jid: wf_jid,
          approval_sets_resumption_status: resumption_status,
          hidden_event_approval_set_ids: approval_sets_ids_in_redis,
          subflow_node_id: subflow_node_id,
          loop_node_id: loop_node_id,
          current_iteration: current_iteration,
          next_iteration: next_iteration,
          total_iteration: total_iteration
        }
      end

      ##### ****** Approval Event Resumption Job ends here ******* #####

      ##### ****** Idempotency Method(s) starts here ******* #####

      def idempotency_key(wf_jid, hidden_event_id)
        ::Itil::RedisKeys::WF_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: act_on.class.name.demodulize.downcase,
          mod_id: act_on.display_id,
          wf_jid: wf_jid,
          event_id: hidden_event_id
        }
      end

      def valid_idempotent_request(wf_jid, hidden_event_id)
        @valid_idempotent_request ||= {}
        @valid_idempotent_request["#{wf_jid}::#{hidden_event_id}"] ||= begin
          redis_key = idempotency_key(wf_jid, hidden_event_id)
          BaseRedis.get_key(redis_key)
        end
      end

      def valid_sf_idempotent_request(wf_jid, hidden_event_id, subflow_node_id)
        redis_key = sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        BaseRedis.get_key(redis_key)
      end

      def valid_loop_idempotent_request(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        redis_key = loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        BaseRedis.get_key(redis_key)
      end

      def sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: act_on.class.name.demodulize.downcase,
          mod_id: act_on.display_id,
          wf_jid: wf_jid,
          event_id: hidden_event_id,
          subflow_node_id: subflow_node_id
        }
      end

      def loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        ::Itil::RedisKeys::LOOP_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: act_on.class.name.demodulize.downcase,
          mod_id: act_on.display_id,
          wf_jid: wf_jid,
          event_id: hidden_event_id,
          loop_node_id: loop_node_id,
          current_iteration: current_iteration,
          subflow_node_id: subflow_node_id
        }
      end

      def delete_idempotency_key(wf_jid, hidden_event_id)
        redis_key = idempotency_key(wf_jid, hidden_event_id)
        BaseRedis.remove_key(redis_key)
      end

      def delete_sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        redis_key = sf_idempotency_key(wf_jid, hidden_event_id, subflow_node_id)
        BaseRedis.remove_key(redis_key)
      end

      def delete_loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        redis_key = loop_idempotency_key(wf_jid, hidden_event_id, subflow_node_id, loop_node_id, current_iteration)
        BaseRedis.remove_key(redis_key)
      end
      ##### ****** Idempotency Method(s) ends here ******* #####
    end
  end
end

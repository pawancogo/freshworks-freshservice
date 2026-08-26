# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class BaseSendApproval
        attr_reader :name, :value, :approval_type, :approval_group_name, :meta, :approver_values

        def initialize(params, evaluate_on)
          @name = params[:name]
          @approval_type = params[:approval_type]
          @approval_group_name = params[:approval_group_name]
          @approver_values = []
        end

        def collect_approver_data
          begin
            Rails.logger.info "[APPROVAL_CLASS] #{JSON.parse(to_json)}"
            values.approval_value.each do |item|
              approver_values << fetch_values(item.type, item.value)
            end
            Rails.logger.info "[APPROVAL_CLASS] #{approver_values}"
            approver_values.flatten.filter_map { |data| data.to_i unless data.nil? }.uniq
          rescue => e
            Rails.logger.info "[APPROVAL_CLASS] [EXCEPTION] #{e.message}"
            Rails.logger.info "[APPROVAL_CLASS] [EXCEPTION] #{e.backtrace}"
          end
        end
      end
    end
  end
end

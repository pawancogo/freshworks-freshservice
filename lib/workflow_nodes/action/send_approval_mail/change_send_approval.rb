# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class ChangeSendApproval < BaseSendApproval
        attr_reader :values, :meta
        def initialize(params, evaluate_on)
          super(params, evaluate_on)
          @values = ChangeApprovalValue.new(params[:value])
          @meta = Meta::ChangeMeta.new(params[:meta], evaluate_on)
        end

        private

        def fetch_values(type, value_info)
          case type.to_sym
          when :user_data, :const_users
            value_info
          when :cab_agents
            meta.cab_data.include?(value_info) ? value_info : nil
          when :readers
            key1, key2 = value_info.split('.', 2).map(&:to_sym)
            meta.readers.reader_info[key1][key2].value
          when :loop_block
            key1, key2 = value_info.split('.', 2).map(&:to_sym)
            meta.loop_data.loop_info[key1][key2].value
          when :lookup_data
            meta.lookup_data.lookup_info[value_info.to_sym].value
          else
            Rails.logger.info "[SEND_APPROVAL_MAIL] [FETCH_VALUES] Unsupported type #{type}"
            raise 'Invalid type'
          end
        end
      end
    end
  end
end

# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class TicketSendApproval < BaseSendApproval
        attr_reader :values, :meta
        def initialize(params, evaluate_on)
          super(params, evaluate_on)
          @values = TicketApprovalValue.new(params[:value])
          @meta = Meta::TicketMeta.new(params[:meta], evaluate_on)
        end

        def fetch_values(type, value_info)
          case type.to_sym
          when :user_data, :const_users
            value_info
          when :readers
            key1, key2 = value_info.split('.', 2).map(&:to_sym)
            meta.readers.reader_info[key1][key2].value
          when :loop_data
            key1, key2 = value_info.split('.', 2).map(&:to_sym)
            meta.loop_data.loop_info[key1][key2].value
          when :lookup_data
            meta.lookup_data.lookup_info[value_info.to_sym].value
          when :sr_lookup_fields
            key1, key2 = value_info.split('.', 2).map(&:to_sym)
            meta.sr_lookup_fields.sr_lookup_info[key1][key2].value
          else
            Rails.logger.info "[SEND_APPROVAL_MAIL] [FETCH_VALUES] Unsupported type #{type}"
          end
        end
      end
    end
  end
end

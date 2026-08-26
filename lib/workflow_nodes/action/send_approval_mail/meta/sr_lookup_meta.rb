# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class SrLookupMeta
          attr_reader :sr_lookup_info
          def initialize(params, evaluate_on)
            @sr_lookup_info = {}
            evaluate_on = get_evaluate_on(evaluate_on)
            params.each do |key, value|
              @sr_lookup_info[key] = {}
              req_item = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: key.to_s)
              value.each do |c_key, c_value|
                if req_item.blank?
                  c_value[:value] = nil
                else
                  value_hash = req_item.lookup_ids_hash
                  c_value[:value] = value_hash[c_value[:value]]
                end
                @sr_lookup_info[key][c_key] = SrLookupInfo.new(c_value)
              end
            end
          end

          def get_evaluate_on(evaluate_on)
            evaluate_on.is_a?(Itil::ItTask) ? evaluate_on.taskable : evaluate_on
          end
        end

        class SrLookupInfo
          attr_reader :name, :value
          def initialize(params)
            @name = params[:name]
            @value = params[:value]
          end
        end
      end
    end
  end
end

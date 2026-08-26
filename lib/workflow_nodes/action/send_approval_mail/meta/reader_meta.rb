# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class ReaderInfo
          attr_reader :id, :node_id, :value, :name, :parent
          def initialize(params)
            @id = params[:id]
            @node_id = params[:node_id]
            @value = params[:value]
            @name = params[:name]
            @parent = params[:parent]
          end
        end

        class ReaderMeta
          attr_reader :reader_info

          def initialize(params)
            @reader_info = {}
            params.each do |key, value|
              @reader_info[key] = {}
              value.each do |c_key, c_value|
                @reader_info[key][c_key] = ReaderInfo.new(c_value)
              end
            end
          end
        end
      end
    end
  end
end

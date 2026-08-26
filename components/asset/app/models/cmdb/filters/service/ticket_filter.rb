# frozen_string_literal: true
module Cmdb
  module Filters
    module Service
      class TicketFilter < ::Helpdesk::Filters::CustomTicketFilter
        def definition
          super
          @definition[:updated_at] = { get_op_list(:created_at).to_sym => :created_at  , :name => :updated_at, :container => :created_at,
                                       :operator => get_op_list(:created_at) }
          @definition
        end
      end
    end
  end
end

# frozen_string_literal: true
module Task
  class TaskFilterBlueprint < ::Ticket::TicketFilterBlueprint
    view :default_filter_view do
      include_view :basic
      field :default
      field :query_hash do |obj|
        Task::Filters::CustomTaskFilter.get_query_hash(obj[:id])
      end
    end
  end
end

# frozen_string_literal: true

class Ticket::TicketFilterBlueprint < ApplicationBlueprint
  view :basic do
    field :id
    field :name do |obj|
      CGI.unescapeHTML(obj[:name])
    end
  end

  view :skeleton do
    field :default do |_obj|
      false
    end
    field :visibility do |obj|
      obj.accessible.visibility
    end
    field :user_id do |obj|
      obj.accessible.user_id
    end
    field :group_id do |obj|
      obj.accessible.group_id
    end
    field :query_hash do |obj|
      obj.data[:data_hash]
    end
    field :advanced_query_hash do |obj|
      obj.data[:advanced_data_hash]
    end
    field :advanced do |obj|
      obj.data[:advanced_data_hash].present?
    end
    field :order_by do |obj|
      obj.data[:wf_order]
    end
    field :order_type do |obj|
      obj.data[:wf_order_type]
    end
    field :per_page do |obj|
      obj.data[:wf_per_page]
    end
    field :workspace_id, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
  end

  # in the case of default filter view the object is a hash and not a Helpdesk::Filters::CustomTicketFilter
  view :default_filter_view do
    include_view :basic
    field :default
    field :hidden, if: ->(_field_name, obj, _options) { obj[:hidden] }
    field :query_hash do |obj|
      Helpdesk::Filters::CustomTicketFilter.get_query_hash(obj[:id])
    end
    field :order_by, default: 'created_at'
    field :order_type, default: 'desc'
    field :advanced, default: false
  end
end

# frozen_string_literal: true
module Itil
  class FilterBlueprint < ApplicationBlueprint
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
      field :order_by, default: 'created_at'
      field :order_type, default: 'desc'
    end

    # provides response for unsaved filter in problem and change
    view :unsaved_filter do
      fields :filter_name, :page, :total_entries, :workspace_id
      field :order_by do |obj|
        obj[:wf_order]
      end
      field :order_type do |obj|
        obj[:wf_order_type]
      end
      field :query_hash do |_obj, options|
        options[:query_hash]
      end
      field :meta, if: ->(_obj, options) { options[:hash_meta].present? } do |_obj, options|
        options[:hash_meta]
      end
    end
  end
end

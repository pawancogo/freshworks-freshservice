# frozen_string_literal: true
module Offboarding
  class OffboardingFilterBlueprint < ApplicationBlueprint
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
      field :name do |obj|
        CGI.unescapeHTML(obj.name)
      end
      field :visibility do |obj|
        obj.accessible.visibility
      end
      field :user_id do |obj|
        obj.accessible.user_id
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
      # field :workspace_id, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
    end

    view :default_filter_view do
      include_view :basic
      field :default
      field :query_hash do |obj|
        Offboarding::Filters::CustomRequestFilter.get_query_hash(obj[:id])
      end
    end
  end
end

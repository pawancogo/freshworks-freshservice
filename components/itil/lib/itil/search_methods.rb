# frozen_string_literal: true

module Itil
  module SearchMethods
    include Itil::Permissions

    private

    def construct_es_params
      super.tap do |es_params|
        es_params[:size]                = @size
        es_params[:from]                = @offset
        es_params.merge!(get_itil_es_param_for_mod(cname))
      end
    end

    def search_items
      search(esv2_agent_models) do |results|
        @items = results
      end
    end
  end
end

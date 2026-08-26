# frozen_string_literal: true

module Ticket
  module ItilCommonMethods
    private

    def feature_name
      :itil_modules
    end

    def build_index_response
      meta = { has_next: response.headers['Link'].present? } if index?
      options = {view: :api_association, root: root, meta: meta, unescape_html: ember_source?}
      @response_data = SideLoader.new(blueprint: blueprint, object: @items, blueprint_options: options, load_options: [requester_sideload]).render
    end

    def requester_sideload
      SideLoadOption.new(:requester, UserBlueprint, :summary, :requesters)
    end

    def check_user_privilege
      render_request_error(:access_denied, 403) unless current_user.privilege?(user_privilege)
    end

    def filter_list?
      @filter_list ||= filter_name.eql?(Itil::ApiItilConstants::LIST)
    end

    def filter_name
      filter_value = params[Itil::ApiChildObjectConstants::FILTER]
      filter_value.nil? ? Itil::ApiItilConstants::ASSOCIATED : filter_value
    end

    def load_objects
      filter_list? ? load_all_items : load_associated_items
      super(@items)
    end
  end
end

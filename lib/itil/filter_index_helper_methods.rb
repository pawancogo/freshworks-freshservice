# frozen_string_literal: true

module Itil
  module FilterIndexHelperMethods
    def filtered_index
      return render_count if private_api? && count_only?
      super
    end

    private

    def render_count
      render_data({ count: fetch_data_for_table_ui })
    end
  end
end

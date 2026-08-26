# frozen_string_literal: true
module Cmdb
  module Channel
    module Device42
      class ApiVendorsController < Cmdb::ApiVendorsController
        include CommonConcern

        def create
          @item.skip_mandatory_field_check = true
          super
        end
      end
    end
  end
end

# frozen_string_literal: true
module Support
  module Guests
    class CatalogItemsController < ::Support::V2::Catalog::ItemsController
      include UserFromToken
      def current_user
        if request.referer&.include?('token=')
          set_user_from_token(request.referer.partition('token=').last)
        else
          super
        end
      end
    end
  end
end

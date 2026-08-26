# frozen_string_literal: true
module Itil
  module ApiTimestampFieldsConcern
    extend ActiveSupport::Concern

    def build_created_at_if_updated_at_given
      @item.created_at = @item.updated_at if @item.created_at.blank? && @item.updated_at.present?
    end
  end
end

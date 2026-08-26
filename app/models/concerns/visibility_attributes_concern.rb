# frozen_string_literal: true

module VisibilityAttributesConcern
  extend ActiveSupport::Concern

  private

  def permitted_visibility_attributes
    return {} if visibility.blank?

    visibility.is_a?(ActionController::Parameters) ?
      visibility.except(:account_id).permit! :
      visibility.except(:account_id)
  end
end

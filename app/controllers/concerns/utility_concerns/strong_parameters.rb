# frozen_string_literal: true
module UtilityConcerns
  module StrongParameters
  extend ActiveSupport::Concern

  included do
    # Redefine below method in your controllers to check strong parameters
    before_action :permit_params, if: :allowed_permit_action?
  end

  private

  # If allowed permit action is present, alter permitted params for strong params
  def allowed_permit_action?
    create? || update?
  end

  def permit_params
    return unless defined?(accessible_permit_keys)
    return unless params[permit_cname].class.eql?(ActionController::Parameters)
    params[permit_cname] = params[permit_cname].except(*accessible_except_keys).permit(*accessible_permit_keys)
  end

  def permit_cname
    cname
  end

  def accessible_except_keys
    # This method will be used to except keys for strong parameters permit validation
  end

  # This method should be used only for permitting when allowed permitters are passed.
  def permit_hash(hash = {})
    ActionController::Parameters.new(hash).permit!
  end
  end
end

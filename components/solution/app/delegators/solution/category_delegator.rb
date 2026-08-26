# frozen_string_literal: true

class Solution::CategoryDelegator < BaseDelegator
  validate :validate_portal_ids
  validate :add_main_portal, on: :update
  validate :remove_duplicate_main_portal, on: :create
  
  def initialize(params)
      @visible_in_portals = params[:portal_ids]
      @main_portal_id = Account.current.main_portal_from_cache.id
  end

  def validate_portal_ids
    return unless @visible_in_portals.present? && @visible_in_portals.is_a?(Array)
    portals_ids = Account.current.portals.where(id: @visible_in_portals).pluck(:id)
    invalid_ids = @visible_in_portals - portals_ids
    errors.add(:visible_in_portals, "invalid portal ids : #{invalid_ids}") if invalid_ids.present?
  end

  def add_main_portal
    return if @visible_in_portals.include?(@main_portal_id)
    @visible_in_portals << @main_portal_id
  end

  def remove_duplicate_main_portal
    return unless @visible_in_portals.include?(@main_portal_id)
    @visible_in_portals.delete(@main_portal_id)
  end
end


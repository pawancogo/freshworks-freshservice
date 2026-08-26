# frozen_string_literal: true

module NewGenPmUserMethods
  private

  def remove_pm_license_from_cache
    @item.remove_pm_license_from_cache = true if @item.pm_access?
  end
end

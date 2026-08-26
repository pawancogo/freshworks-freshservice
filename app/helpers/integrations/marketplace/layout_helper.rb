# frozen_string_literal: true

module Integrations::Marketplace::LayoutHelper
  include Integrations::Constants

  def choose_layout
    current_account.freshid_org_v2_enabled? ? MKP_APPLICATION_LAYOUT : APPLICATION_LAYOUT
  end
end

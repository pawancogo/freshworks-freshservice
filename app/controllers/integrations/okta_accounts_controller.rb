# frozen_string_literal: true
class Integrations::OktaAccountsController < Integrations::CloudServiceAccountsController
  include Integrations::Constants
  def choose_layout
    APPLICATION_LAYOUT
  end
end

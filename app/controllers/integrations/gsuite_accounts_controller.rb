# frozen_string_literal: true
class Integrations::GsuiteAccountsController < Integrations::CloudServiceAccountsController
  include Integrations::Constants
  def choose_layout
    APPLICATION_LAYOUT
  end
end

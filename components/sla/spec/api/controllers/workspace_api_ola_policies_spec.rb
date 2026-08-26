# frozen_string_literal: true

require_relative '../../spec_helper'
RSpec.describe ApiOlaPoliciesController, type: :controller, v2_controller: true do
  routes { Sla::Engine.routes }

  before do
    setup
    Account.current.features.customer_olas.create
    Account.current.ola_policies.destroy_all
    @account.reload.make_current

    allow_any_instance_of(Workspace::Path::WebPath).to(receive(:matches?).and_return(true))
  end
  after do
    Account.current.ola_policies.destroy_all

  end
  private
  def wrap_cname(params)
    { @controller.send("nscname") => params }
  end
end

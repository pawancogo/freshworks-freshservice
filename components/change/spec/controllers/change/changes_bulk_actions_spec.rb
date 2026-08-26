# frozen_string_literal: true
require_relative('../../../spec/spec_helper')
require Rails.root.join('components/change/app/controllers/change/changes_controller.rb')
require Rails.root.join('components/change/spec/helpers/change/changes_test_helper.rb')

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Itil::ChangeHelper)
  include(Change::ChangesTestHelper)
  include ::WorkspacesHelper
  before do
    setup
  end

  setup :activate_authlogic

  def create_entity(params = {}, group = nil)
    create_change(params, group)
  end

  it_behaves_like 'advanced_filters_v2 bulk actions', module_name: 'change'
end

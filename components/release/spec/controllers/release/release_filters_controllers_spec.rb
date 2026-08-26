# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Release::ReleaseFiltersController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

  include Itil::ItilModuleHelper
  include Itil::FilterHelper
  include Itil::AdminHelper
  include Release::Filter

  def wrap_cname(params)
    { release_filter: params }
  end

  before(:each) do
    setup
  end

  it_behaves_like 'module_filter_actions', module_name: 'release'

  private

  def module_type
    'release'
  end

  def default_filters_by_module
    Release::Filter::DEFAULT_VISIBLE_FILTERS
  end
end

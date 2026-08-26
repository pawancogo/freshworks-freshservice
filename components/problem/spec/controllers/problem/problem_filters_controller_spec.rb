# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::ProblemFiltersController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ItilModuleHelper
  include Itil::FilterHelper
  include Itil::AdminHelper
  include Problem::Filter

  def wrap_cname(params)
    { problem_filter: params }
  end

  before(:each) do
    setup
  end

  it_behaves_like 'module_filter_actions', module_name: 'problem'

  private

  def module_type
    'problem'
  end

  def default_filters_by_module
    Problem::Filter::DEFAULT_VISIBLE_FILTERS
  end
end

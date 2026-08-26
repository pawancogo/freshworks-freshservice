# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.to_s.concat('/spec/lib/shared_examples/itam_placeholders_drop.rb')

describe ::Problem::ProblemDrop, type: :service do
  include Itil::ProblemHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
    login_admin
  end

  it_should_behave_like 'ItamPlaceholdersDrop', {module_name: 'problem'}

end

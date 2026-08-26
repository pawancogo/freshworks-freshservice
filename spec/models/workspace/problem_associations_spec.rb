# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace, type: :model do
  describe 'problem associations' do
    it do
      is_expected.to have_one(:workspace_problem_form)
        .class_name('Itil::WorkspaceProblemForm')
        .with_foreign_key(:workspace_id)
        .with_primary_key(:display_id)
        .inverse_of(:workspace)
        .dependent(:destroy)
    end
  end
end

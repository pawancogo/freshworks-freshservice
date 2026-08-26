# frozen_string_literal: true
require 'rails_helper'
require 'spec_helper'

RSpec.describe InstanceManagement::InstanceConfiguration, type: :model, instance_management: true do
  describe 'associations' do
    it { should belong_to(:account) }

    it 'get all associations' do
      Workspace.find_by(display_id: 1).make_current
      expect(Workspace.current.all_configurations).not_to be_nil
    end
  end
end

# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::ConfigSetItem, type: :model, instance_management: true do
  describe 'associations' do
    it { should belong_to(:account).class_name('Account') }
    it { should belong_to(:config_set).class_name('InstanceManagement::ConfigSet').inverse_of(:config_set_items) }
  end

  describe 'enums' do
    it { should define_enum_for(:action_type).with_values(evaluating: 0, addition: 1, updation: 2, deletion: 3) }
  end
end

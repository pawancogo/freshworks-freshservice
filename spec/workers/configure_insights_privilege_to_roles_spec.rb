# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ConfigureInsightsPrivilegeToRoles do
  describe '#perform' do
    it 'calls InsightsPrivilegeMigration' do
      migration_instance = instance_double(InsightsPrivilegeMigration)
      expect(InsightsPrivilegeMigration).to receive(:new).and_return(migration_instance)
      expect(migration_instance).to receive(:call)
      ConfigureInsightsPrivilegeToRoles.new.perform
    end
  end
end

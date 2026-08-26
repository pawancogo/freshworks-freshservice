# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe SlaPolicyDecorator do

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  describe 'pluralize_conditions' do
    it 'when conditions is nil' do
      expect(SlaPolicyDecorator.pluralize_conditions(nil)).to eq({})
    end

    it 'should conditions is not empty' do
      expect(SlaPolicyDecorator.pluralize_conditions({id: [1]}).keys).to eq(['ids'])
    end

  end
end

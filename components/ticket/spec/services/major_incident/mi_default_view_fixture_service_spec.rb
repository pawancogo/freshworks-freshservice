# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiDefaultViewFixtureService do

  let(:it_workspace) { @account.workspaces.create({ name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:it], primary: true }) }
  let(:non_it_workspace) { @account.workspaces.create({ name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr], primary: false }) }

  describe '#call' do

    it 'will not seed default views for non it workspaces' do
      expect(@account.ticket_filters.where(name: "#{non_it_workspace.name} Major Incidents").count).to be_eql(0)
      described_class.new.call
      expect(@account.ticket_filters.where(name: "#{non_it_workspace.name} Major Incidents").count).to be_eql(0)
    end

  end
end

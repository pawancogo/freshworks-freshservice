# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::Email::Msp::DomainUtil do
  include WorkspaceTestHelper

  let(:workspace_vs_domains) do
    [
      { ws_name: 'MSP Client', domains: ['msp_client.com'] },
      { ws_name: 'Mercury', domains: ['mercury.com', 'mercury_planet.com'] },
      { ws_name: 'Venus', domains: ['venus.com'] },
      { ws_name: 'Earth', domains: ['earth.com'] },
      { ws_name: 'Mars', domains: ['mars.com'] },
    ]
  end

  describe do
    context 'when account mode is MSP', account_mode: :msp do
      subject { described_class.new }
      before(:each) do
        create_catch_all_workspace # for msp
        create_workspaces
        create_ws_permissible_domains
      end

      # context 'when all workspaces have atleast one permissible domains' do
      #   it 'returns true for all_workspaces_have_permissible_domains?' do
      #     expect(subject.all_workspaces_have_permissible_domains?).to be_truthy
      #     expect(subject.exactly_one_workspace_without_permissible_domain?).to be_falsey
      #     expect(subject.more_than_one_workspace_without_permissible_domain?).to be_falsey
      #   end
      # end

      # context 'when exactly one workspace exists without any permissible domain' do
      #   before do
      #     destroy_permissible_domain('Mars')
      #   end
      #
      #   it 'returns true for exactly_one_workspace_without_permissible_domain?' do
      #     expect(subject.all_workspaces_have_permissible_domains?).to be_falsey
      #     expect(subject.exactly_one_workspace_without_permissible_domain?).to be_truthy
      #     expect(subject.more_than_one_workspace_without_permissible_domain?).to be_falsey
      #     expect(subject.exactly_one_workspace_without_permissible_domain.name).to eql('Mars')
      #   end
      # end

      context 'when more than one workspaces exists without any permissible domain' do
        before do
          destroy_permissible_domain('Venus')
          destroy_permissible_domain('Mars')
        end

        it 'returns true for exactly_one_workspace_without_permissible_domain?' do
          expect(subject.all_workspaces_have_permissible_domains?).to be_falsey
          expect(subject.exactly_one_workspace_without_permissible_domain?).to be_falsey
          expect(subject.exactly_one_workspace_without_permissible_domain).to be_nil
          expect(subject.more_than_one_workspace_without_permissible_domain?).to be_truthy
        end
      end
    end
  end

  private

  def create_workspaces
    %w(Mercury Venus Earth Mars).each { |i| create_workspace({ name: i }) }
  end

  def create_catch_all_workspace
    create_workspace({ name: 'MSP Client' })
  end

  def create_ws_permissible_domains
    workspace_vs_domains.each do |item|
      workspace = Workspace.find_by(name: item[:ws_name])
      return unless workspace
      workspace.clear_helpdesk_permissible_domains_from_cache

      item[:domains].each do |domain|
        domain_record = Account.current.helpdesk_permissible_domains.new
        domain_record.workspace_id = workspace.display_id
        domain_record.domain = domain
        domain_record.save!
      end
    end
  end

  def destroy_permissible_domain(ws_name)
    workspace = Workspace.find_by(name: ws_name)
    workspace.helpdesk_permissible_domains.destroy_all
  end
end

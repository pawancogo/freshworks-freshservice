# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::WfFilter, type: :model do
  include ClientHelper

  describe 'ITSM cases' do
    context 'seed' do
      before(:each) do
        destroy_all_ticket_views
      end

      shared_examples 'seeds ticket filters for template' do |template_type, count|
        it "seeds ticket filters for #{template_type} template" do
          Workspace.primary_workspace.make_current
          allow_any_instance_of(Workspace).to receive(:template_type_name).and_return(template_type)

          described_class.call
          Account.current.reload

          expect(Account.current.ticket_filters.count).to eql(count)
        end
      end

      include_examples 'seeds ticket filters for template', :it, 4
      include_examples 'seeds ticket filters for template', :hr, 1
      include_examples 'seeds ticket filters for template', :facilities, 1
      include_examples 'seeds ticket filters for template', :finance, 1
      include_examples 'seeds ticket filters for template', :finance, 1
      include_examples 'seeds ticket filters for template', :legal, 1

      context 'when workspace it_like_template and returns false' do
        before { allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(false) }

        include_examples 'seeds ticket filters for template', :blank_template, 1
        include_examples 'seeds ticket filters for template', :all_purpose, 1
      end

      context 'when workspace it_like_template and returns true' do
        before { allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(true) }

        include_examples 'seeds ticket filters for template', :blank_template, 4
        include_examples 'seeds ticket filters for template', :all_purpose, 4
      end
    end
  end

  describe 'MSP cases' do
    context 'seed', account_mode: :msp do
      before(:each) do
        destroy_all_ticket_views
      end

      it 'calls the seed method of the subclass' do
        Workspace.primary_workspace.make_current
        described_class.call
        Account.current.reload
        expect(Account.current.ticket_filters.count).to be(1)
      end
    end
  end

  private

  def destroy_all_ticket_views
    Account.current.ticket_filters.destroy_all
  end
end

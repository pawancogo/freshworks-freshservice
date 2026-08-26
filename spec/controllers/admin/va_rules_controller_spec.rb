# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::VaRulesController, type: :controller do
  include AutomationsHelper

  context 'custom status filters' do
    it 'adds the custom status created to the filter array' do
      custom_status_name = Faker::Lorem.unique.word.downcase
      create_ticket_custom_status(custom_status_name)
      result = controller.send(:add_custom_time_status_filters, Array.new)
      expect(result.length).to eq(1)
      expect(result.pluck(:value)).to include("Hours since #{custom_status_name}")
    end

    it 'adds all the custom status created to the filter array' do
      10.times { create_ticket_custom_status(Faker::Lorem.unique.word.downcase) }
      result = controller.send(:add_custom_time_status_filters, Array.new)
      expect(result.length).to eq(10)
    end

    # it 'validate account level cache is being utilized' do
    #   custom_status_name = Faker::Lorem.unique.word.downcase
    #   create_ticket_custom_status(custom_status_name)
    #   account_cache_key = "v2/ACCOUNT_STATUSES:#{@account.id}"
    #   account_cache_value = Helpdesk::TicketStatus.where(account_id: @account.id).ticket_statuses.visible.to_a
    #   $memcache.set(account_cache_key, account_cache_value, 2.months.to_i, false)
    #   custom_status_name_2 = Faker::Lorem.unique.word.downcase
    #   create_ticket_custom_status(custom_status_name_2)
    #   workspace_cache_value = Helpdesk::TicketStatus.where(account_id: @account.id).ticket_statuses.visible.to_a
    #   @account.workspaces.each do |workspace|
    #     workspace_cache_key = "v2/ACCOUNT_STATUSES:#{@account.id}:#{workspace.id}"
    #     $memcache.set(workspace_cache_key, workspace_cache_value, 2.months.to_ic, false)
    #   end
    #   result = controller.send(:add_custom_time_status_filters, Array.new)
    #   expect(result.length).to eq(1)
    # end
  end
end

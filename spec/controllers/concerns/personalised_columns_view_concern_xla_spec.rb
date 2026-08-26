# frozen_string_literal: true

require 'spec_helper'

# Focused coverage for the XLA preload branch inside
# PersonalisedColumnsViewConcern#get_search_preload_association (line 237):
#
#   preload_associations << :xla_detail if params[:include].include?('xla_score') &&
#                                          Account.current.itsm_ticket_xla_policy?
#
# This concern is included in several controllers (tickets, changes, problems,
# etc.). The existing controller specs do not exercise all four combinations of
# the guard, so we drive the concern directly via a thin stub controller class
# to keep the assertions deterministic and fast.
class PersonalisedColumnsViewXlaTestController < ApplicationController
  include PersonalisedColumnsViewConcern

  attr_accessor :params
end

RSpec.describe PersonalisedColumnsViewConcern, type: :controller do
  subject(:controller_instance) { PersonalisedColumnsViewXlaTestController.new }

  before { @account.make_current }

  def preload_associations_for(include_xla_score:)
    controller_instance.params = ActionController::Parameters.new(
      include: include_xla_score ? %w[stats xla_score] : %w[stats]
    )
    controller_instance.send(:get_search_preload_association)
  end

  describe '#get_search_preload_association xla_detail branch' do
    context 'when xla_score is in include and itsm_ticket_xla_policy? is true (1,1)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(true) }

      it 'adds :xla_detail to the preload associations' do
        expect(preload_associations_for(include_xla_score: true)).to include(:xla_detail)
      end
    end

    context 'when xla_score is NOT in include but itsm_ticket_xla_policy? is true (0,1)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(true) }

      it 'does not add :xla_detail to the preload associations' do
        expect(preload_associations_for(include_xla_score: false)).not_to include(:xla_detail)
      end
    end

    context 'when xla_score is in include but itsm_ticket_xla_policy? is false (1,0)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(false) }

      it 'does not add :xla_detail to the preload associations' do
        expect(preload_associations_for(include_xla_score: true)).not_to include(:xla_detail)
      end
    end

    context 'when xla_score is NOT in include and itsm_ticket_xla_policy? is false (0,0)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(false) }

      it 'does not add :xla_detail to the preload associations' do
        expect(preload_associations_for(include_xla_score: false)).not_to include(:xla_detail)
      end
    end
  end
end

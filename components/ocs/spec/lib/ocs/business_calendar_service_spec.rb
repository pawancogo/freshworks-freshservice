# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ocs::BusinessCalendarService, type: :serviceobject do
  let(:account) do
    @account.make_current
  end

  describe "#process" do
    context "when processing a schedule" do

      context "when business_calendar is present" do
        it "adds the calendar to the schedule" do
          params = { schedule_id: 1, business_calendar_id: 1 }
          args = { schedule_id: 1, account_id: @account.id, business_calendar: {} }
          expect(BusinessCalendar).to receive(:find).with(params[:business_calendar_id]).and_return({})
          expect(BusinessCalendarBlueprint).to receive(:render_as_hash).with({}, view: :public_api).and_return({})
          expect(Oncall::Api::Schedule).to receive(:add_calendar).with(args).once
          described_class.new(params).process
        end
      end
    end

    context "when processing an action" do
      context "when action is :update" do
        it "updates the business calendar" do
          params = { business_calendar_id: 1, action: :update }
          expect(BusinessCalendar).to receive(:find).with(params[:business_calendar_id]).and_return({})
          expect(BusinessCalendarBlueprint).to receive(:render_as_hash).with({}, view: :public_api).and_return({})
          expect(Oncall::Api::BusinessCalendar).to receive(:update).once.and_return(true)
          result = described_class.new(params).process
          expect(result).to eq(true)
        end
      end

      context "when action is :delete" do
        it "deletes the business calendar" do
          params = { business_calendar_id: 1, action: :destroy }
          expect(Oncall::Api::BusinessCalendar).to receive(:delete).once.and_return(true)
          result = described_class.new(params).process
          expect(result).to eq(true)
        end
      end
    end
  end
end

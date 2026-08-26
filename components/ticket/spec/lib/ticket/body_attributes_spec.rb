# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::BodyAttributes do

  describe 'Ticket Body Attributes' do

    it 'Should load both the data if params contains both description and description_html' do
      params = {}
      params[:description] = Faker::Lorem.characters(number: 10)
      params[:description_html] =  "<b> #{Faker::Lorem.characters(number: 10)} </b>"
      response = described_class.construct(params)
      expect(response[:ticket_body_attributes][:description]).to eq(params[:description])
      expect(response[:ticket_body_attributes][:description_html]).to eq(params[:description_html])
    end

    it 'Should keep everything in description_html if description is present' do
      params = {}
      params[:description] = Faker::Lorem.characters(number: 10)
      response = described_class.construct(params)
      expect(response[:ticket_body_attributes][:description_html]).to eq(params[:description])
    end

    it 'Should keep everything in description_html if description_html is present' do
      params = {}
      params[:description_html] =  "<b> #{Faker::Lorem.characters(number: 10)} </b>"
      response = described_class.construct(params)
      expect(response[:ticket_body_attributes][:description_html]).to eq(params[:description_html])
    end

    it 'Should return empty hash without altering if ticket_body_attributes is already present' do
      params = {ticket_body_attributes: {description_html:  "<b> #{Faker::Lorem.characters(number: 10)} </b>"}}
      response = described_class.construct(params)
      expect(response).to eq({})
    end
  end
end

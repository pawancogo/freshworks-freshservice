require_relative '../../spec_helper'

RSpec.describe TicketFieldsController do
  include TicketHelper
  include Ticket::TicketFieldsHelper

  setup :activate_authlogic

  before do
    @account.reload
    login_admin
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.map{|f_d| f_d.delete(:level_three_present)}
  end

  it "should not allow duplicate custom field" do
    @request.env['HTTP_REFERER'] = '/ticket_fields'
    label = 'Paragraph'
    (1..2).each do |num_field|
      @default_fields.push({:type => "paragraph", 
                            :field_type => "custom_paragraph", 
                            :label => label, 
                            :label_in_portal => label, 
                            :description => "", 
                            :active => true, 
                            :required => false, 
                            :required_for_closure => false, 
                            :visible_in_portal => true, 
                            :editable_in_portal => true, 
                            :required_in_portal => false, 
                            :id => nil, 
                            :choices => [], 
                            :levels => [], 
                            :action => "create"})
    end
    put :update, params: { :jsonData => @default_fields.to_json }
    expect(flash[:error]).to match("#{label} : has already been taken")
  end

  it "should throw not allowed to create more than 10 checkbox error" do
    @request.env['HTTP_REFERER'] = '/ticket_fields'
    (1..11).each do |num_field|
      @default_fields.push({:type => "checkbox", 
                            :field_type => "custom_checkbox", 
                            :label => "CB_#{num_field}", 
                            :label_in_portal => "CB_#{num_field}", 
                            :description => "", 
                            :active => true, 
                            :required => false, 
                            :required_for_closure => false, 
                            :visible_in_portal => true, 
                            :editable_in_portal => true, 
                            :required_in_portal => false, 
                            :id => nil, 
                            :choices => [], 
                            :levels => [], 
                            :action => "create"})
    end
    put :update, params: { jsonData: fix_fields_sequence(@default_fields).to_json }
    expect(flash[:error]).to match(SpecConstants::FIELD_LIMIT_ERROR)
  end
  

  it "should throw not allowed to create more than 50 content field error" do
    @request.env['HTTP_REFERER'] = '/ticket_fields'
    (1..51).each do |num_field|
      @default_fields.push({ type: "content",
                             field_type: "custom_content",
                             label: "CF_#{num_field}",
                             label_in_portal: "CF_#{num_field}",
                             description: "",
                             active: true,
                             required: false,
                             required_for_closure: false,
                             visible_in_portal: true,
                             editable_in_portal: true,
                             required_in_portal: false,
                             id: nil,
                             choices: [],
                             levels: [],
                             field_options: { content_details: "This is content", visible_to_agents: false },
                             action: "create"})
    end
    put :update, params: { jsonData: @default_fields.to_json }
    expect(flash[:error]).to match(SpecConstants::FIELD_LIMIT_CONTENT_ERROR)
    Account.current.ticket_fields.custom_content_fields.destroy_all
  end
end

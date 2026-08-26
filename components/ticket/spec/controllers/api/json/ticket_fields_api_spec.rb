require_relative '../../../spec_helper'

describe TicketFieldsController do
	include TicketHelper
	include Ticket::TicketFieldsSpecHelper
	include APIAuthHelper
	include WorkspaceHelper

	before do
		@account.reload
		request.host = @account.full_domain
		http_login(@agent)
	end

	it "should list all the ticket_fields" do
        get :index, :format => 'json'
        result = parse_json(response)
        # Sorting both results to compare irrespective of order
        expected = (response.status == 200) && ((result.first["ticket_field"].keys - APIHelper::TICKET_FIELDS_ATTRIBS).empty?)
        expected.should be(true)
	end

	it 'should test category_picklist_json in field template methods' do
    form_template_helper = Object.new.extend(Itil::FieldTemplateHelperMethods)
    result = form_template_helper.send(:category_picklist_json)
		expect(JSON.parse(result).present?).to eq(true)
		allow_any_instance_of(Account).to receive(:ticket_fields_from_cache).and_return([])
		result = form_template_helper.send(:category_picklist_json)
		expect(JSON.parse(result).blank?).to eq(true)
  end

	it  'should test workspace form field helper methods' do
		custom_field = create_custom_field_ticket('date', :date)
		Workspace::WsFormFieldHelper.create_workspace_field_mapping(custom_field)
		expect(custom_field.workspace_field_mappings.present?).to eq(true)
		Workspace::WsFormFieldHelper.create_workspace_field_mapping(custom_field)
		expect(custom_field.workspace_field_mappings.present?).to eq(true)
	ensure
		custom_field.destroy!
	end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::FormTemplatesHelper, type: :helper do
  setup :activate_authlogic

  let(:current_account) { Account.current }
  let(:ticket_form) { double('ticket_form') }

  before do
    login_admin
    allow(helper).to receive(:current_account).and_return(current_account)
    allow(helper).to receive(:privilege?).and_return(true)
    allow(current_account).to receive(:features_included?).with(:cmdb).and_return(true)
  end

  describe '#ci_fields' do
    context 'when cmdb feature and view_ci privilege are present' do
      before do
        allow(helper).to receive(:privilege?).with(:view_ci).and_return(true)
      end

      context 'when itam_powered_from_d42? is true' do
        before do
          allow(helper).to receive(:itam_powered_from_d42?).and_return(true)
          allow(helper).to receive(:render).and_return('')
          helper.instance_variable_set(:@ticket, double('ticket'))
        end

        it 'appends CMDB hidden input and renders D42 partial when itam_powered_from_d42?' do
          result = helper.ci_fields(ticket_form)

          expect(result).to include("itil_form_template_cmdb_requests_attributes_item_ids")
          expect(helper).to have_received(:render).with(
            partial: 'itil/shared/list_cmdb_items_d42',
            locals: hash_including(entity_type: 'ticket', selector_id: 'd42-association-modal-container-ticket-template')
          )
        end

        it 'renders the D42 list_cmdb_items_d42 partial and returns html_safe fields' do
          result = helper.ci_fields(ticket_form)

          expect(helper).to have_received(:render).with(
            partial: 'itil/shared/list_cmdb_items_d42',
            locals: {
              entity: helper.instance_variable_get(:@ticket),
              entity_type: 'ticket',
              selector_id: 'd42-association-modal-container-ticket-template'
            }
          )
          expect(result).to include("add_ci")
          expect(result).to include("itil_form_template_cmdb_requests_attributes_item_ids")
          expect(result).to be_html_safe
        end
      end

      context 'when itam_powered_from_d42? is false' do
        before do
          allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
          allow(helper).to receive(:render).and_return('')
        end

        it 'renders the list_cmdb_items partial' do
          result = helper.ci_fields(ticket_form)

          expect(helper).to have_received(:render).with(partial: 'itil/ticket_templates/list_cmdb_items')
          expect(result).to include("add_ci")
          expect(result).to be_html_safe
        end
      end
    end

    context 'when cmdb feature is not included' do
      before do
        allow(current_account).to receive(:features_included?).with(:cmdb).and_return(false)
      end

      it 'returns nil' do
        expect(helper.ci_fields(ticket_form)).to be_nil
      end
    end

    context 'when view_ci privilege is not present' do
      before do
        allow(helper).to receive(:privilege?).with(:view_ci).and_return(false)
      end

      it 'returns nil' do
        expect(helper.ci_fields(ticket_form)).to be_nil
      end
    end
  end
end

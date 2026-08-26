# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Itil::StateTransitionUtils do
  include Itil::ChangeHelper

  setup :activate_authlogic
  before(:each) { log_in(@agent) }

  describe '#validate' do
    context 'when validate method is called for empty description field' do
      it 'should raise error' do
        test_change = create_change
        test_change.update({ change_body_attributes: { description: '', description_html: '' }})
        test_change.save
        test_change.reload
        criteria = { name: 'description', value: '', operator: 'is_not' }.with_indifferent_access
        allow(test_change).to receive(:deleted_custom_field).and_return(false)
        expect(test_change).to receive(:handle_errors)
        test_change.validate(criteria)
      end
    end

    context 'when validate method is called for description field containing only img element and no text' do
      it 'should not raise error' do
        test_change = create_change
        test_change.update({ change_body_attributes: { description: '', description_html: '<div><img src="https://dummyimage.com"></div>' }})
        test_change.save
        test_change.reload
        criteria = { name: 'description', value: '', operator: 'is_not' }.with_indifferent_access
        allow(test_change).to receive(:deleted_custom_field).and_return(false)
        expect(test_change).not_to receive(:handle_errors)
        test_change.validate(criteria)
      end
    end

    context 'when validate method is called for description field containing parital img element and no text' do
      it 'should raise error if < is missing' do
        test_change = create_change
        test_change.update({ change_body_attributes: { description: '', description_html: '<div><img src="https://dummyimage.com"</div>' }})
        test_change.save
        test_change.reload
        criteria = { name: 'description', value: '', operator: 'is_not' }.with_indifferent_access
        allow(test_change).to receive(:deleted_custom_field).and_return(false)
        expect(test_change).to receive(:handle_errors)
        test_change.validate(criteria)
      end

      it 'should raise error if src is missing' do
        test_change = create_change
        test_change.update({ change_body_attributes: { description: '', description_html: '<div><img ></div>' }})
        test_change.save
        test_change.reload
        criteria = { name: 'description', value: '', operator: 'is_not' }.with_indifferent_access
        allow(test_change).to receive(:deleted_custom_field).and_return(false)
        expect(test_change).to receive(:handle_errors)
        test_change.validate(criteria)
      end
    end
  end
end

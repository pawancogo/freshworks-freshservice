# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::AdminHelper
  include Itil::PersonalisedViewHelper
  include WorkspaceHelper

  before(:each) do
    setup
  end

  def setup
    super
    @account.features.default_category.create unless @account.features_included?(:default_category)
  end

  describe 'Problem personalised columns cases' do
    it_behaves_like 'personalised_columns', module_name: :problem, type: 'PROBLEM'
  end

  private

  def cname
    'problem'
  end

  def get_params
    { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 3, status: 4, category: 5, sub_category: 6, item_category: 7 }}
  end

  def more_valid_columns
    db1, db2, db3, db4, db5, db6, db7, db8, db9 = (1..9).each_with_object([]) { |_n, array| array << create_custom_field(cname, { field_type: 'custom_dropdown' }) }
    {
      priority: 8, assigned_to: 9, created_at_date: 10, due_date: 11, "#{db1.label}_#{@account.id}": 12, "#{db2.label}_#{@account.id}": 13,
      "#{db3.label}_#{@account.id}": 14, "#{db4.label}_#{@account.id}": 15, "#{db5.label}_#{@account.id}": 16, "#{db6.label}_#{@account.id}": 17,
      "#{db7.label}_#{@account.id}": 18, "#{db8.label}_#{@account.id}": 19, "#{db9.label}_#{@account.id}": 20
    }
  end

  def enable_ember_and_custom_field_translations
    @account.features.custom_translations.create
    set_authorization_nil
  end

  def disable_ember_and_custom_field_translations
    @account.features.custom_translations.destroy
  end
end

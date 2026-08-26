# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Release::PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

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

  describe 'Release personalised columns cases' do
    it_behaves_like 'personalised_columns', module_name: :release, type: 'RELEASE'
  end

  private

  def cname
    'release'
  end

  def get_params
    { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 3, status: 4, category: 5, sub_category: 6, item_category: 7 }}
  end

  def more_valid_columns
    db1, db2, db3, db4, db5, db6, db7 = (1..7).each_with_object([]) { |_n, array| array << create_custom_field(cname, { field_type: 'custom_dropdown' }) }
    {
        priority: 8, assigned_to: 9, created_at_date: 10, release_type: 11, planned_start_date: 12, planned_end_date: 13, "#{db1.label}_#{@account.id}": 14,
        "#{db2.label}_#{@account.id}": 15, "#{db3.label}_#{@account.id}": 16, "#{db4.label}_#{@account.id}": 17, "#{db5.label}_#{@account.id}": 18,
        "#{db6.label}_#{@account.id}": 19, "#{db7.label}_#{@account.id}": 20
    }
  end

  def additional_columns_for_filters_v2
    %w(updated_at_date)
  end

  def enable_ember_and_custom_field_translations
    @account.features.custom_translations.create
    set_authorization_nil
  end

  def disable_ember_and_custom_field_translations
    @account.features.custom_translations.destroy
  end
end

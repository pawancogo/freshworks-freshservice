# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::MlTicketFieldSuggester do
  include TicketHelper
  include GroupHelper

  before_all do
    @options = {}
    @predection = {show_predicted: true, fields: {category: 'Merged Tickets', group_id: '10000167936'}}
    @options[:fields] = %w(group_id category sub_category item_category urgency priority impact)
    @choices = {'Merged Tickets' => {'Active Directory (AD) Domain Services' => ['Other support']}}
    ml_hash = {}
    ml_hash[:category] = Hash[response: 'Merged Tickets', conf: 'high']
    ml_hash[:impact] = Hash[response: 'Medium', conf: 'high']
    ml_hash[:sub_category] = Hash[response: 'Active Directory (AD) Domain Services', conf: 'med']
    ml_hash[:priority] = Hash[response: 'High', conf: 'high']
    ml_hash[:group_id] = Hash[response: '10000167936', conf: 'high']
    ml_hash[:urgency] = Hash[response: 'Low', conf: 'high']
    ml_hash[:item_category] = Hash[response: 'Other support', conf: 'high']
    @ml_response = ml_hash.to_json
    fields = %w(group_id category sub_category item_category urgency priority impact)
    @account.features.ml_tfs.create
    Config.ml_tfs = ({fields: fields.dup, eligible_fields: fields.dup, threshold: 'high', enabled: true})
    @test_config_item = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
    @subscription_plan_id = @account.subscription.subscription_plan_id
    @account.subscription.subscription_plan_id = 6
    @account.subscription.save!
    @account.reload
  end

  before(:each) do
    @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
    @options[:ticket_id] = @test_ticket.id
    @account.reload
    @account.reset_feature_from_cache_variable
  end

  after(:each) do
    destroy_priority_matrix
    if @account.auto_ticket_impact_switch_enabled?
      @account.features.auto_ticket_impact_switch.destroy
    end
  end

  def destroy_priority_matrix
    return unless @account.priority_matrix_feature_enabled?
    @account.features.priority_matrix.destroy
    @account.priority_matrix.enabled = false
    @account.save(validate: false)
  end

  describe 'predictive intelligence' do
    it 'it should persist suggestion for all the fields' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      expected_value[:fields][:impact] = '2'
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      obj = Helpdesk::MlTicketFieldSuggester.new(@options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)
    end

    it 'it should persist suggestion for all the fields excluding priority' do
      expected_value = @predection.deep_dup
      expected_value[:fields][:impact] = '2'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      @account.features.priority_matrix.create
      @account.priority_matrix.enabled = true
      @account.save!
      @account.reload
      obj = Helpdesk::MlTicketFieldSuggester.new(@options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)
    end

    it 'it should persist suggestion for all the fields excluding impact' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      @account.features.auto_ticket_impact_switch.create
      @test_ticket.update({'cmdb_requests_attributes' => {'item_ids' => @test_config_item.id.to_s}})
      obj = Helpdesk::MlTicketFieldSuggester.new(@options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)

    end

    it 'it should persist suggestion for all the fields excluding non eligible field(priority)' do
      expected_value = @predection.deep_dup
      eligible_options = @options.deep_dup
      eligible_options[:fields].delete('priority')
      expected_value[:fields][:impact] = '2'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      obj = Helpdesk::MlTicketFieldSuggester.new(eligible_options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)

    end

    it 'it should persist suggestion for all the fields excluding non eligible field(impact)' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      eligible_options = @options.deep_dup
      eligible_options[:fields].delete('impact')
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      obj = Helpdesk::MlTicketFieldSuggester.new(eligible_options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)

    end

    it 'it should persist suggestion for all the fields excluding non eligible field(urgency)' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      eligible_options = @options.deep_dup
      eligible_options[:fields].delete('urgency')
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:impact] = '2'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      obj = Helpdesk::MlTicketFieldSuggester.new(eligible_options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)

    end

    it 'it should not  persist suggestion for impact if auto_impact_field_is_enabled and  asset is  attached' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      eligible_options = @options.deep_dup
      eligible_options[:fields].delete('urgency')
      expected_value[:fields][:priority] = '3'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      @test_ticket.update({'cmdb_requests_attributes' => {'item_ids' => @test_config_item.id.to_s}})
      @account.reset_feature_from_cache_variable
      @account.features.auto_ticket_impact_switch.create
      obj = Helpdesk::MlTicketFieldSuggester.new(eligible_options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:current_account).and_return(@account)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)
    end

    it 'it should persist suggestion for impact if auto_impact_field is enabled and  asset is not  attached' do
      destroy_priority_matrix
      @test_ticket.cmdb_requests.destroy_all
      expected_value = @predection.deep_dup
      eligible_options = @options.deep_dup
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:impact] = '2'
      expected_value[:fields][:urgency] = '1'
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      obj = Helpdesk::MlTicketFieldSuggester.new(eligible_options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)

    end

    it 'it should persist suggestion  priority, urgency, impact if suscription is  forest2018' do
      destroy_priority_matrix
      expected_value = @predection.deep_dup
      expected_value[:fields][:priority] = '3'
      expected_value[:fields][:impact] = '2'
      expected_value[:fields][:urgency] = '1'
      subscription_id = @account.subscription.subscription_plan_id
      @account.subscription.subscription_plan_id = 10
      @account.subscription.save!
      @account.make_current
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      @account.instance_variable_set(:@subscription_from_cache, nil)
      obj = Helpdesk::MlTicketFieldSuggester.new(@options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)
      @account.subscription.subscription_plan_id = subscription_id
      @account.subscription.save!
      @account.make_current

    end

    it 'it should persist suggestion  priority, urgency, impact if suscription is not forest' do
      expected_value = @predection.deep_dup
      subscription_id = @account.subscription.subscription_plan_id
      @account.subscription.subscription_plan_id = 2
      @account.subscription.save!
      @account.make_current
      expected_value[:fields] = expected_value[:fields].transform_keys(&:to_s)
      @account.instance_variable_set(:@subscription_from_cache, nil)
      obj = Helpdesk::MlTicketFieldSuggester.new(@options)
      allow(obj).to receive(:predict_api_hit).and_return(@ml_response)
      allow(obj).to receive(:choices).and_return(@choices)
      obj.perform_predict_api
      @test_ticket.reload
      expect(@test_ticket.ml_tfs_attributes).to be_eql(expected_value)
      @account.subscription.subscription_plan_id = subscription_id
      @account.subscription.save!
      @account.make_current

    end

    it 'Should not enqueue ML TFS Predict api when the subject and description of ticket are blank' do
      begin
        ticket = create_ticket({ subject: '', description: '' })
        Sidekiq::Worker.clear_all
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        Sidekiq::Testing.inline! do
          Helpdesk::MlTicketFieldSuggester.enqueue(ticket)
        end
        expect(Sidekiq::Worker.jobs).to be_empty
      end
    end

  end

end

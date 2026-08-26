# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ::InstanceManagementConcerns::ApiNameGenerator, type: :model do

  class TestModel < Workspace
  end

  class TestModel2 < Group
  end

  let(:model) { TestModel.new(name: 'Api test workspace', template_type: 3, primary: 0, state: 1, display_id: Faker::Number.number(digits: 2)) }

  def init_model(workspace_id)
    group = TestModel2.new(name: 'test_group', workspace_id: workspace_id)
    group.account_id = @account.id
    group
  end

  before { @agent.make_current }
  before_all do
    @account.make_current
    @agent.make_current
  end

  it 'should create api name' do
    allow(TestModel).to receive(:where).and_return(TestModel)
    allow(TestModel).to receive(:exists?).and_return(false)
    model.account_id = @account.id
    model.save
    expect(model.api_name).to eq(model.name.parameterize('_'))
  ensure
    model&.destroy
  end

  it 'should create add count if api_name already exists' do
    model2 = nil
    model3 = nil
    allow(TestModel).to receive(:where).and_return(TestModel)
    allow(TestModel).to receive(:exists?).and_return(false)
    model_name = 'Api test workspace'
    # Use unique display_ids to avoid (account_id, display_id) collision so all three records persist and callbacks run
    model.display_id = 90_001
    model.account_id = @account.id
    model.save
    allow(TestModel).to receive_message_chain(:order, :limit, :pluck).and_return([])
    model.update(name: 'Api name updated')
    allow(TestModel).to receive(:exists?).and_return(true)
    model2 = TestModel.new(name: model_name, template_type: 3, primary: 0, state: 1, display_id: 90_002)
    model2.account_id = @account.id
    model2.save
    allow(TestModel).to receive_message_chain(:order, :limit, :pluck).and_return([model2.api_name])
    model2.update(name: 'Api name updated 1')
    model3 = TestModel.new(name: model_name, template_type: 3, primary: 0, state: 1, display_id: 90_003)
    model3.account_id = @account.id
    expect(model3.save).to be(true), "model3.save failed: #{model3.errors.full_messages.join(', ')}"
    expect(model2.api_name).to eq("#{model_name.parameterize('_')}__1")
    expect(model2.created_by).to eq(@agent.id)
    expect(model2.updated_by).to eq(@agent.id)
    expect(model3.api_name).to eq("#{model_name.parameterize('_')}__2")
    ensure
      model&.destroy
      model2&.destroy
      model3&.destroy
  end

  it 'should check uniqueness on workspace context' do
    allow(TestModel).to receive(:where).and_return(TestModel)
    allow(TestModel2).to receive(:exists?).and_return(false)
    Workspace.find_by(display_id: 1).make_current
    obj1 = init_model(1)
    obj1.save
    Workspace.find_by(display_id: 2).make_current
    obj2 = init_model(2)
    obj2.type = 'Itil::Cab'
    obj2.save
    expect(obj1.api_name).to eq(obj2.api_name)
  ensure
    obj1&.destroy
    obj2&.destroy
  end

  it 'should add a count if name exists - workspace context' do
    allow(TestModel2).to receive(:where).and_return(TestModel2)
    allow(TestModel2).to receive(:exists?).and_return(false)
    Workspace.find_by(display_id: 2).make_current
    obj1 = init_model(2)
    obj1.save
    allow(TestModel2).to receive(:exists?).and_return(true)
    allow(TestModel2).to receive_message_chain(:order, :limit, :pluck).and_return([obj1.api_name])
    obj2 = init_model(2)
    obj_name = obj2.name.parameterize('_')
    obj2.type = 'Itil::Cab'
    obj2.save
    expect(obj2.api_name).to eq("#{obj_name}__1")
  ensure
    obj1&.destroy
    obj2&.destroy
  end

  it 'should return if the attributes are defined in model itself' do
    allow(TestModel).to receive(:where).and_return(TestModel)
    allow(TestModel).to receive(:exists?).and_return(false)
    model.account_id = 1
    model.api_name = model.name.parameterize('_')
    model.created_by = @agent.id
    model.updated_by = @agent.id
    model.save
    expect(model.api_name).not_to be_nil
  ensure
    model&.destroy
  end

  it 'should return when user is not present' do
    allow(User).to receive(:current).and_return(nil)
    allow(TestModel).to receive(:exists?).and_return(true)
    allow(TestModel).to receive_message_chain(:order, :limit, :pluck).and_return([])
    model.account_id = 1
    allow(TestModel).to receive(:where).and_return(TestModel)
    model.save
    expect(model.api_name).not_to be_nil
  end

  it 'should generate api name for non english lang' do
    model = TestModel.new(name: '国家发展和改革委员会', template_type: 3, primary: 0, state: 1, display_id: Faker::Number.number(digits: 2), account_id: @account.id )
    model.save
    expect(model.api_name).to eq('国家发展和改革委员会')
  end

  it 'should generate api_name for special character' do
    model_name = "_______----test $ $ @ !  /  ( ) .    % _ 'name $ 5^ & * !@$%^&*()_-+=][}{;#:/.,/.,?><~.....>>>,,,"
    model = TestModel.new(name: model_name.dup, template_type: 3, primary: 0, state: 1, display_id: Faker::Number.number(digits: 2), account_id: @account.id )
    model.save
    expect(model.api_name).to eq(model_name.parameterize('_'))
  end

  it 'should generate api_name for - character' do
    model_name = 'test - testing'
    model = TestModel.new(name: model_name.dup, template_type: 3, primary: 0, state: 1, display_id: Faker::Number.number(digits: 2), account_id: @account.id )
    model.save
    expect(model.api_name).to eq(model_name.parameterize('_'))
  end
end

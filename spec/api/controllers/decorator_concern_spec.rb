require 'spec_helper'
class DecoratedController < ApiApplicationController
  include ActionController::Renderers::All
  include DecoratorConcern
  decorate_views decorate_objects: [:test_method], decorate_object: [:test_method_two]

  def test_method
    @items = Helpdesk::Ticket.first(2)
    @json_response = { message: @items }
    render '/json_response'
  end

  def test_method_two
    @item = Helpdesk::Ticket.first
    @json_response = { message: @item }
    render '/json_response'
  end
end
class DecoratedDecorator
  def initialize(*_args)
    # do nothing
  end
end
RSpec.describe DecoratedController, type: :controller, v2_controller: true do
  before { setup }
  
  it "decorate objects custom method" do
    response = ActionDispatch::TestResponse.new
    @controller.response = response
    allow(@controller).to receive(:action_name).and_return("test_method")
    expect(@controller).to receive(:decorate_object).never
    actual = @controller.send(:test_method)
  end
  it "decorate object custom method" do
    response = ActionDispatch::TestResponse.new
    @controller.response = response
    allow(@controller).to(receive(:action_name).and_return("test_method_two"))
    expect(@controller).to receive(:decorate_object).once
    @controller.send(:test_method_two)
  end
  it "decorate object custom method decorator options nil case" do
    response = ActionDispatch::TestResponse.new
    @controller.response = response
    allow(@controller).to(receive(:action_name).and_return("test_method_two"))
    allow(@controller).to(receive(:decorator_options).and_return(nil))
    actual = @controller.send(:test_method_two)
    expect(Helpdesk::Ticket).to(eq(actual[:message].class))


  end

end

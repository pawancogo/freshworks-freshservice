require 'spec_helper'

RSpec.describe Widgets::FeedbackWidgetsController do
  include IntegrationsHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  describe "#new" do

    it "renders the widgets new html template" do
      stub_feedback_widget
      get 'new', { :format => 'html' }
      expect(response).to be_successful
      response.should render_template "widgets/feedback_widgets/new"
      unstub_feedback_widget
    end

    it "renders the widgets form with sanitized params" do
      stub_feedback_widget
      params_hash = { helpdesk_ticket: {description: '"><input autofocus onfocus=alert(document.cookie)>'}}
      get :new, format: :html, params: params_hash
      expect(response).to be_successful
      response.should render_template "widgets/feedback_widgets/new"
      unstub_feedback_widget
    end

    context 'when feedback widget is disabled' do
      it 'forbids the request' do
        stub_feedback_widget
        allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(false)
        get 'new', format: 'html'
        expect(response).to have_http_status(:ok)
        expect(response).to render_template('widgets/feedback_widgets/forbidden')
        unstub_feedback_widget
      end
    end
  end

  describe "#thanks" do
    
    it "renders the thanks template" do
      now = (Time.now.to_f*1000).to_i
      get 'thanks', params: widget_params(now)
      expect(response).to be_successful
      response.should render_template "widgets/feedback_widgets/thanks"
    end

  end
  
  describe "#create" do
    
    context "when valid params" do
      it 'creates new ticket' do
        now = (Time.now.to_f*1000).to_i
        post :create, params: widget_params(now)
        @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
        response.should render_template "widgets/feedback_widgets/thanks"
      end
    end
    
    context "when ticket creation fails" do
      it "redirects to feedback_widgets/new" do
        get 'new'
        now = (Time.now.to_f*1000).to_i
        allow_any_instance_of(Widgets::FeedbackWidgetsController).to receive(:create_the_ticket).and_return(false)
        post :create, params: widget_params(now)
        response.should render_template "widgets/feedback_widgets/new"
      end
    end
    
    context "when requester is not logged-in" do
      before_all do
        @account.features.restricted_helpdesk.create
        @account.features.helpdesk_restriction_toggle.create
        @account.helpdesk_permissible_domains.new(domain: "yopmail.com").save
      end
      
      context "when email with invalid domain is given" do
        it "ticket is not created" do
          now = (Time.now.to_f*1000).to_i
          UserSession.find.destroy
          params = widget_params(now)
          params["helpdesk_ticket"]["email"] =""
          post :create, params: params
          expect(response).to have_http_status(302)
        end
      end
      
      context "when email with valid domain is given" do
        it 'creates new ticket' do
          UserSession.find.destroy
          now = (Time.now.to_f*1000).to_i
          params = widget_params(now)
          params["helpdesk_ticket"]["email"] = "test123@yopmail.com"
          post :create, params: params
          expect(response).to render_template("widgets/feedback_widgets/thanks")
        end
      end
    end
    
    context "when requester is logged-in" do
      before_all do
        @user = create_dummy_customer
      end
      it 'creates new ticket' do
        log_in(@user)
        now = (Time.now.to_f*1000).to_i
        post :create, params: widget_params(now)
        expect(response).to render_template("widgets/feedback_widgets/thanks")
      end
    end

  end
  
  it 'should attach screenshot with file extension' do
    now = (Time.now.to_f*1000).to_i
    params = widget_params(now)
    params["screenshot"] = { "data": "iVBORw0K", 
                            "name": "Screen Shot_"}
    post :create, params: params
    assigns[:ticket].reload.attachments.first.content_content_type.should =~ /png/i
  end

private

  def stub_feedback_widget
    allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(true)
  end

  def unstub_feedback_widget
    allow_any_instance_of(Account).to receive(:feedback_widget_enabled?).and_return(false)
  end
end

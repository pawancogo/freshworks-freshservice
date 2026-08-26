require 'spec_helper'
# to do cases: 
# support controllers - unset current user to execute else case in scoper method.

describe Support::AnnouncementsController do
	include Itil::AnnouncementHelper

	setup :activate_authlogic

	let(:announcements) { generate_announcements_with_grouped_visibility(5) }
	let(:public_announcements) { generate_announcements(5,1) }
  before_all do
		@account.make_current
  end

	describe "Logged in User" do
		before_all { @user = add_new_user(@account, {active: true}) }
		before(:each){ log_in(@user) }

		describe "Index Announcements" do
			it "should render index with the users' announcements" do
				get :index, params: { :page => 1 }
				response.should render_template 'support/announcements/index'
				support_announcements_scoper(@user).paginate( :page => 1, :per_page => 10 ).each do |announcement|
					expect(response).to be_successful_with_body(/#{announcement.title}/)
				end
			end
		end
		describe "Announcement show" do
			it "should show announcement page for visible announcement" do
				generate_announcements(1, 1)
				announcement = support_announcements_scoper(@user).first
				get :show, params: { :id => announcement.id }
				response.should render_template 'support/announcements/show'
				expect(response).to be_successful_with_body(/#{announcement.title}/)
			end
		end
		describe "Access denied"
			it "should show Access Denied flash when visibility is for Agents" do
				new_announcement = generate_announcements(1,1)
				new_announcement.visibility = Itil::Announcement::VISIBILITY_BY_SYMBOL[:agents_only]
				new_announcement.save
				get :show, params: { :id => new_announcement.id }
				flash = I18n.t('flash.general.access_denied')
				request.flash[:notice].should =~ /#{flash}/
				response.should redirect_to support_announcements_path
			end
	end

	describe "Logged in Agent" do
		before(:each){ log_in(@agent) }

		describe "Announcement show" do
			it "should show redirect to agent announcement page if user is an agent" do
				announcement = public_announcements.first
				get :show, params: { :id => announcement.id }
				response.should redirect_to itil_announcement_path(announcement.id)
			end
		end
	end

	describe "Not logged in User" do
		describe "Index Announcements" do
			it "should render index with public announcements" do
				get :index, params: { :page => 1 }
				response.should render_template 'support/announcements/index'
				support_announcements_scoper.paginate( :page => 1, :per_page => 10 ).each do |announcement|
					expect(response).to be_successful_with_body(/#{announcement.title}/)
				end
			end
		end
		describe "Announcement show" do
			it "should show announcement page for public announcement" do
				announcement = public_announcements.first
				get :show, params: { :id => announcement.id }
				response.should render_template 'support/announcements/show'
				expect(response).to be_successful_with_body(/#{announcement.title}/)
			end
			it "should redirect to login page when announcement is not visible to public" do
				allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(nil)
				new_announcement = generate_announcements(1,1)
				new_announcement.visibility = Itil::Announcement::VISIBILITY_BY_SYMBOL[:agents_only]
				new_announcement.save
				get :show, params: { :id => new_announcement.id }
				flash = I18n.t('flash.general.need_login')
				request.flash[:notice].should =~ /#{flash}/
				response.should redirect_to login_url
			end
		end
	end
end
require 'spec_helper'
RSpec.describe MetalApiController do
  it "included modules" do
    metal_modules = [ActionController::Head, ActionController::Helpers, ActionController::Redirecting, ActionController::Rendering, ActionController::RackDelegation, ActionController::Caching, Rails.application.routes.url_helpers, ActiveSupport::Rescuable, ActionController::MimeResponds, ActionController::ImplicitRender, ActionController::StrongParameters, ActionController::Cookies, ActionController::HttpAuthentication::Basic::ControllerMethods, AbstractController::Callbacks, ActionController::Rescue, ActionController::ParamsWrapper, ActionController::Instrumentation, NewRelic::Agent::Instrumentation::Rails3::Errors, NewRelic::Agent::Instrumentation::Rails3::ActionController, NewRelic::Agent::Instrumentation::ControllerInstrumentation]
    expect((metal_modules - MetalApiController.included_modules).empty?).to(eq(true))
  end
  it "included view paths" do
    expect(MetalApiController.view_paths.paths.map do |x|
      x.instance_variable_get("@path")
    end.include?("#{Rails.root}/api/app/views")).to(eq(true))
  end
  it "extended modules" do
    expect(class << MetalApiController
      (self)
    end.included_modules.include?(MetalCompatibility)).to(eq(true))
  end
end

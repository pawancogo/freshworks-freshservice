# use FreshdeskBuilder as default form builder

Rails.application.reloader.to_prepare do
  ActionView::Base.default_form_builder = FormBuilders::FreshdeskBuilder
end

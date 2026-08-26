# frozen_string_literal: true
require 'spec_helper'

RSpec.describe LayoutCustomizationFeature do
  include PortalVersionsHelpers

  context '#create' do
    context 'when portal designer is enabled' do
      context 'when colors and fonts are customized' do
      end

      context 'when portal custom_css is customized' do
        it 'does not migrate portal custom_css to portal designer' do
          stub_feature
          @agent.make_current
          @account.reload.features.layout_customization.destroy
          custom_css = "h1{ color: '#FFFFFF'}"
          update_legacy_custom_css(custom_css)
          @account.reload
          @account.features.layout_customization.create
          expect(@account.reload.main_portal.current_version.custom_css).not_to eq(custom_css)
          @account.reload.features.layout_customization.destroy
          unstub_feature
        end
      end

      context 'when portal version save raise StandardError' do
        it 'does not migrate preference data to portal designer' do
          stub_feature
          @agent.make_current
          @account.features.layout_customization.destroy
          current_version_bg_color = "##{SecureRandom.hex(3)}"
          update_designer_preferences(current_version_bg_color)
          bg_color = "##{SecureRandom.hex(3)}"
          update_legacy_preferences(bg_color)
          allow_any_instance_of(Portal::Version).to receive(:save).and_raise(StandardError)
          @account.reload
          @account.features.layout_customization.create
          expect(@account.reload.main_portal.current_version.preferences[:bg_color]).to eq(current_version_bg_color)
          @account.features.layout_customization.destroy
          unstub_feature
        end
      end
    end

    context 'when portal designer is disabled' do
      context 'when preferences are customized' do
        it 'migrate preferences data to legacy customization' do
          unstub_feature
          @agent.make_current
          @account.features.layout_customization.destroy
          bg_color = "##{SecureRandom.hex(3)}"
          update_legacy_preferences(bg_color)
          @account.reload
          @account.features.layout_customization.create
          expect(@account.reload.main_portal.template.reload.preferences[:bg_color]).to eq(bg_color)
          @account.features.layout_customization.destroy
        end
      end
    end
  end

  context '#destroy' do
    context 'when portal designer is enabled' do

      context 'when colors and fonts are customized' do
        it 'migrate colors and fonts data to legacy customization' do
          stub_feature
          @agent.make_current
          @account.features.layout_customization.create
          bg_color = "##{SecureRandom.hex(3)}"
          update_designer_preferences(bg_color)
          @account.reload
          @account.features.layout_customization.destroy
          expect(@account.reload.main_portal.template.reload.preferences[:bg_color]).to eq(bg_color)
          unstub_feature
        end
      end

      context 'when portal custom_css is customized' do
        it 'does not migrate portal custom_css to legacy customization' do
          stub_feature
          @agent.make_current
          @account.features.layout_customization.create
          @account.main_portal.template.reset_to_default
          @account.main_portal.versions.new(content: {template: { custom_css: '.h1{ color: "#ffffff"}' }}).publish!
          @account.features.layout_customization.destroy
          expect(@account.main_portal.template.custom_css).to eq(nil)
          unstub_feature
        end
      end

      context 'when there is no customization' do
        it 'sets to default value' do
          stub_feature
          @agent.make_current
          @account.features.layout_customization.create
          @account.main_portal.template.reset_to_default
          @account.reload.main_portal.current_version.reset_to_default!
          @account.features.layout_customization.destroy
          expect(@account.reload.main_portal.template.preferences.to_json).to eq(Portal::Template::DEFAULT_PREFERENCES[:v2].to_json)
          unstub_feature
        end
      end

      context 'when portal template preference save raise StandardError' do
        it 'does not migrate preference data to legacy customization' do
          stub_feature
          @agent.make_current
          @account.features.layout_customization.destroy
          bg_color = "##{SecureRandom.hex(3)}"
          update_legacy_preferences(bg_color)
          current_version_bg_color = "##{SecureRandom.hex(3)}"
          update_designer_preferences(current_version_bg_color)
          allow_any_instance_of(Portal::Template).to receive(:save).and_raise(StandardError)
          @account.reload
          @account.features.layout_customization.create
          expect(@account.reload.main_portal.template.preferences[:bg_color]).to eq(bg_color)
          @account.features.layout_customization.destroy
          unstub_feature
        end
      end

    end

    context 'when portal designer is disabled' do
      context 'when preferences are customized' do
        it 'migrate preferences data to legacy customization' do
          unstub_feature
          @agent.make_current
          @account.features.layout_customization.create
          bg_color = "##{SecureRandom.hex(3)}"
          update_legacy_preferences(bg_color)
          @account.features.layout_customization.destroy
          expect(@account.reload.main_portal.template.preferences[:bg_color]).to eq(bg_color)
        end
      end
    end
  end

  private

  def update_legacy_preferences(bg_color)
    template = @account.main_portal.template
    template['preferences'].merge!({bg_color: bg_color})
    template.save
  end

  def update_legacy_custom_css(custom_css)
    template = @account.main_portal.template
    template.custom_css = custom_css
    template.save
  end

  def update_designer_preferences(bg_color)
    @account.main_portal.versions.new(content: {template: {preferences: {bg_color: bg_color }}, pages: {}}).publish!
  end

  def stub_feature
    stub_support_v2_rspec
    stub_portal_designer_feature_rspec
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
  end

  def unstub_feature
    stub_disable_portal_designer_rspec
    stub_disable_support_v2_rspec
    allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
  end

end

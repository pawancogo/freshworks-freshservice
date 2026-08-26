# frozen_string_literal: true
RSpec.shared_examples 'ITAM associations' do |entity_type|
  before_all do
    @account.enable_itam_powered_from_device42!
  end

  %w(asset device resource business_service).each do |category|
    landing_page_endpoint = Itam::AuthGateway::Device42Core::Constants::LANDING_PAGE_ENDPOINTS[category]
    item_data = { id: 1, name: "#{category.humanize} 1" }

    context "#{category.humanize} activities" do
      let(:link) { "<a target='_blank' href='#{landing_page_endpoint}/#{item_data[:id]}'>#{item_data[:name]}</a>" }

      it "should transform when an #{category.humanize} is added to a #{entity_type}" do
        response = public_send("construct_#{entity_type}_activity_response", content(category, 'added', item_data), 'update')
        transformed_content = I18n.t("common_activities.#{category}.added", link: link)
        transformed?(response, transformed_content)
      end

      it "should transform when an #{category.humanize} is removed from a #{entity_type}" do
        response = public_send("construct_#{entity_type}_activity_response", content(category, 'removed', item_data), 'update')
        transformed_content = I18n.t("common_activities.#{category}.removed", link: link)
        transformed?(response, transformed_content)
      end
    end
  end

  def content(category, action, item_data = {})
    {
      "#{category}": {
        "#{action}": item_data
      }
    }.with_indifferent_access
  end
end
